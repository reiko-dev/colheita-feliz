// Recebe os avisos do Stripe. Confere a assinatura do aviso e repassa ao
// banco, que credita uma vez só por aviso e por pagamento.
//
// Segredo: STRIPE_WEBHOOK_SECRET. Publicar com --no-verify-jwt (quem chama é
// o Stripe, sem token do jogo). Avisos a ligar no painel do Stripe:
// checkout.session.completed, checkout.session.async_payment_succeeded,
// customer.subscription.created/updated/deleted, charge.refunded,
// charge.dispute.created.

import { json } from "../_shared/base.ts";
import { assinaturaStripeConfere, chamadasDoAvisoStripe } from "../_shared/stripe.ts";
import { chamarBanco, segredo } from "../_shared/supabase.ts";

declare const Deno: { serve(f: (pedido: Request) => Promise<Response> | Response): void };

Deno.serve(async (pedido) => {
	if (pedido.method !== "POST") return json({ ok: false }, 405);
	const corpo = await pedido.text();
	const confere = await assinaturaStripeConfere(
		corpo, pedido.headers.get("Stripe-Signature") ?? "", segredo("STRIPE_WEBHOOK_SECRET"));
	if (!confere) return json({ ok: false, motivo: "assinatura_invalida" }, 400);
	let aviso: Record<string, unknown>;
	try {
		aviso = JSON.parse(corpo);
	} catch (_erro) {
		return json({ ok: false, motivo: "corpo_invalido" }, 400);
	}
	try {
		for (const chamada of chamadasDoAvisoStripe(aviso)) {
			const resultado = await chamarBanco(chamada);
			if (!resultado.ok) {
				// Recusa do banco é definitiva (produto ou jogador desconhecido):
				// responde 200 para o Stripe não insistir, e fica no log.
				console.error("stripe-webhook: recusado", aviso.id, aviso.type, resultado.motivo);
			}
		}
	} catch (erro) {
		// O banco não respondeu: 500 faz o Stripe tentar de novo mais tarde.
		console.error("stripe-webhook:", erro);
		return json({ ok: false }, 500);
	}
	return json({ ok: true });
});
