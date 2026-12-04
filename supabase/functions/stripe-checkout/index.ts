// Cria a sessão de pagamento do Stripe (Checkout) para um pacote de Gemas ou
// uma assinatura. O preço vem do banco (data/monetizacao.json publicado),
// nunca do cliente. Nada é creditado aqui: o crédito sai do stripe-webhook.
//
// Segredos: STRIPE_SECRET_KEY, LOJA_VOLTAR_PARA (endereço do jogo na Web).

import { CORS, json } from "../_shared/base.ts";
import { formularioDoCheckout } from "../_shared/stripe.ts";
import { chamarBanco, jogadorDoPedido, segredo } from "../_shared/supabase.ts";

declare const Deno: { serve(f: (pedido: Request) => Promise<Response> | Response): void };

Deno.serve(async (pedido) => {
	if (pedido.method === "OPTIONS") return new Response("ok", { headers: CORS });
	if (pedido.method !== "POST") return json({ ok: false, motivo: "metodo" }, 405, CORS);
	if (!segredo("STRIPE_SECRET_KEY") || !segredo("LOJA_VOLTAR_PARA")) {
		return json({ ok: false, motivo: "stripe_nao_configurado" }, 200, CORS);
	}
	const jogador = await jogadorDoPedido(pedido);
	if (!jogador) return json({ ok: false, motivo: "sem_sessao" }, 401, CORS);
	const corpo = await pedido.json().catch(() => ({}));
	const idDoProduto = String(corpo?.produto ?? "");
	const produto = await chamarBanco({ funcao: "produto_a_venda", parametros: { p_jogador: jogador, p_produto: idDoProduto } });
	if (!produto.ok) return json(produto, 200, CORS);
	const resposta = await fetch("https://api.stripe.com/v1/checkout/sessions", {
		method: "POST",
		headers: {
			Authorization: `Bearer ${segredo("STRIPE_SECRET_KEY")}`,
			"Content-Type": "application/x-www-form-urlencoded",
		},
		body: formularioDoCheckout(produto, idDoProduto, jogador, segredo("LOJA_VOLTAR_PARA")),
	});
	const sessao = await resposta.json();
	if (!resposta.ok || !sessao.url) {
		console.error("stripe-checkout: o Stripe recusou", resposta.status, sessao?.error?.message);
		return json({ ok: false, motivo: "stripe_recusou" }, 200, CORS);
	}
	return json({ ok: true, url: sessao.url }, 200, CORS);
});
