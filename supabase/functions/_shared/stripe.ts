// Stripe: conferir a assinatura do aviso (webhook) e traduzir cada aviso
// numa chamada ao banco. Funções puras, testadas em tests/.

import { type Chamada, hex, iguais } from "./base.ts";

// Confere o cabeçalho "Stripe-Signature" (t=...,v1=...): HMAC-SHA256 de
// "<t>.<corpo>" com o segredo do endpoint, e o aviso não pode ser velho.
export async function assinaturaStripeConfere(
	corpo: string,
	cabecalho: string,
	segredoDoEndpoint: string,
	agoraS: number = Date.now() / 1000,
	toleranciaS = 300,
): Promise<boolean> {
	if (!segredoDoEndpoint || !cabecalho) return false;
	let instante = "";
	const assinaturas: string[] = [];
	for (const parte of cabecalho.split(",")) {
		const [chave, valor] = parte.trim().split("=", 2);
		if (chave === "t") instante = valor ?? "";
		if (chave === "v1" && valor) assinaturas.push(valor);
	}
	if (!/^\d+$/.test(instante) || assinaturas.length === 0) return false;
	if (Math.abs(agoraS - Number(instante)) > toleranciaS) return false;
	const chave = await crypto.subtle.importKey(
		"raw", new TextEncoder().encode(segredoDoEndpoint), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
	const esperada = hex(await crypto.subtle.sign("HMAC", chave, new TextEncoder().encode(`${instante}.${corpo}`)));
	return assinaturas.some((a) => iguais(a, esperada));
}

// deno-lint-ignore no-explicit-any
type Objeto = Record<string, any>;

function instante(segundos: unknown): string | null {
	return typeof segundos === "number" && segundos > 0 ? new Date(segundos * 1000).toISOString() : null;
}

// Fim do período pago. Nas versões novas da API ele fica em cada item da
// assinatura; nas antigas, na própria assinatura.
function fimDoPeriodo(assinatura: Objeto): string | null {
	const doItem = assinatura?.items?.data?.[0]?.current_period_end;
	return instante(doItem ?? assinatura?.current_period_end);
}

// Estado do jogo para o estado do Stripe. null = aviso que não muda nada.
export function estadoDaAssinaturaStripe(assinatura: Objeto, apagada = false): string | null {
	if (apagada) return "expirado";
	switch (assinatura?.status) {
		case "active":
		case "trialing":
			return assinatura.cancel_at_period_end || assinatura.cancel_at ? "cancelado" : "ativo";
		case "past_due":
		case "unpaid":
		case "paused":
			return "inadimplente";
		case "canceled":
		case "incomplete_expired":
			return "expirado";
		default:
			// "incomplete": o primeiro pagamento ainda não entrou.
			return null;
	}
}

// Traduz um aviso do Stripe nas chamadas ao banco. Lista vazia = ignorar.
export function chamadasDoAvisoStripe(aviso: Objeto): Chamada[] {
	const objeto: Objeto = aviso?.data?.object ?? {};
	const dados: Objeto = objeto.metadata ?? {};
	switch (aviso?.type) {
		case "checkout.session.completed":
		case "checkout.session.async_payment_succeeded":
			// Só pacotes passam por aqui. A assinatura chega pelos avisos dela.
			if (objeto.mode !== "payment" || objeto.payment_status !== "paid") return [];
			if (!dados.jogador || !dados.produto || !objeto.payment_intent) return [];
			return [{
				funcao: "pagamento_de_pacote",
				parametros: {
					p_canal: "stripe", p_evento: aviso.id, p_jogador: dados.jogador,
					p_pacote: dados.produto, p_referencia: String(objeto.payment_intent),
				},
			}];
		case "customer.subscription.created":
		case "customer.subscription.updated":
		case "customer.subscription.deleted": {
			const estado = estadoDaAssinaturaStripe(objeto, aviso.type.endsWith(".deleted"));
			if (estado === null || !objeto.id) return [];
			return [{
				funcao: "pagamento_de_assinatura",
				parametros: {
					p_canal: "stripe", p_evento: aviso.id, p_jogador: dados.jogador ?? null,
					p_plano: dados.plano ?? "", p_periodo: dados.periodo ?? "",
					p_referencia: String(objeto.id), p_estado: estado,
					p_vale_ate: estado === "expirado" || estado === "inadimplente" ? null : fimDoPeriodo(objeto),
				},
			}];
		}
		case "charge.refunded":
			// Só reembolso total desfaz o pacote.
			if (!objeto.refunded || !objeto.payment_intent) return [];
			return [{
				funcao: "pagamento_desfeito",
				parametros: { p_canal: "stripe", p_evento: aviso.id, p_referencia: String(objeto.payment_intent) },
			}];
		case "charge.dispute.created":
			if (!objeto.payment_intent) return [];
			return [{
				funcao: "pagamento_desfeito",
				parametros: { p_canal: "stripe", p_evento: aviso.id, p_referencia: String(objeto.payment_intent) },
			}];
		default:
			return [];
	}
}

// Campos do formulário que criam a sessão de pagamento (Checkout) de um
// produto que o banco confirmou estar à venda (public.produto_a_venda).
export function formularioDoCheckout(
	produto: Objeto, idDoProduto: string, jogador: string, voltarPara: string,
): URLSearchParams {
	const f = new URLSearchParams();
	const assinatura = produto.tipo === "assinatura";
	f.set("mode", assinatura ? "subscription" : "payment");
	f.set("client_reference_id", jogador);
	f.set("success_url", `${voltarPara}${voltarPara.includes("?") ? "&" : "?"}compra=ok`);
	f.set("cancel_url", `${voltarPara}${voltarPara.includes("?") ? "&" : "?"}compra=cancelada`);
	f.set("locale", "pt-BR");
	f.set("line_items[0][quantity]", "1");
	f.set("line_items[0][price_data][currency]", String(produto.moeda ?? "brl"));
	f.set("line_items[0][price_data][unit_amount]", String(produto.preco_centavos));
	f.set("line_items[0][price_data][product_data][name]", String(produto.nome));
	const dados: Record<string, string> = { jogador, produto: idDoProduto };
	if (assinatura) {
		f.set("line_items[0][price_data][recurring][interval]", "month");
		f.set("line_items[0][price_data][recurring][interval_count]", String(produto.meses ?? 1));
		dados.plano = String(produto.plano);
		dados.periodo = String(produto.periodo);
		for (const [k, v] of Object.entries(dados)) f.set(`subscription_data[metadata][${k}]`, v);
	} else {
		for (const [k, v] of Object.entries(dados)) f.set(`payment_intent_data[metadata][${k}]`, v);
	}
	for (const [k, v] of Object.entries(dados)) f.set(`metadata[${k}]`, v);
	return f;
}
