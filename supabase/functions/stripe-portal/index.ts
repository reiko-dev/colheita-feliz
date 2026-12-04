// Abre o portal do Stripe para o jogador cuidar da própria assinatura
// (cancelar, trocar o cartão). O cancelamento volta pelo stripe-webhook.
//
// Segredos: STRIPE_SECRET_KEY, LOJA_VOLTAR_PARA.

import { CORS, json } from "../_shared/base.ts";
import { jogadorDoPedido, segredo } from "../_shared/supabase.ts";

declare const Deno: { serve(f: (pedido: Request) => Promise<Response> | Response): void };

Deno.serve(async (pedido) => {
	if (pedido.method === "OPTIONS") return new Response("ok", { headers: CORS });
	if (pedido.method !== "POST") return json({ ok: false, motivo: "metodo" }, 405, CORS);
	const chaveDoStripe = segredo("STRIPE_SECRET_KEY");
	if (!chaveDoStripe || !segredo("LOJA_VOLTAR_PARA")) return json({ ok: false, motivo: "stripe_nao_configurado" }, 200, CORS);
	const jogador = await jogadorDoPedido(pedido);
	if (!jogador) return json({ ok: false, motivo: "sem_sessao" }, 401, CORS);
	// A assinatura do Stripe mais recente deste jogador.
	const chave = segredo("SUPABASE_SERVICE_ROLE_KEY");
	const consulta = new URLSearchParams({
		select: "referencia", jogador_id: `eq.${jogador}`, canal: "eq.stripe", tipo: "eq.assinatura",
		order: "criado_em.desc", limit: "1",
	});
	const direitos = await fetch(`${segredo("SUPABASE_URL")}/rest/v1/direitos?${consulta}`, {
		headers: { apikey: chave, Authorization: `Bearer ${chave}` },
	});
	const linhas = direitos.ok ? await direitos.json() : [];
	if (!Array.isArray(linhas) || linhas.length === 0) return json({ ok: false, motivo: "sem_assinatura" }, 200, CORS);
	const cabecalhos = { Authorization: `Bearer ${chaveDoStripe}`, "Content-Type": "application/x-www-form-urlencoded" };
	const assinatura = await (await fetch(
		`https://api.stripe.com/v1/subscriptions/${encodeURIComponent(linhas[0].referencia)}`, { headers: cabecalhos })).json();
	if (typeof assinatura?.customer !== "string") return json({ ok: false, motivo: "stripe_recusou" }, 200, CORS);
	const portal = await (await fetch("https://api.stripe.com/v1/billing_portal/sessions", {
		method: "POST", headers: cabecalhos,
		body: new URLSearchParams({ customer: assinatura.customer, return_url: segredo("LOJA_VOLTAR_PARA") }),
	})).json();
	if (!portal?.url) return json({ ok: false, motivo: "stripe_recusou" }, 200, CORS);
	return json({ ok: true, url: portal.url }, 200, CORS);
});
