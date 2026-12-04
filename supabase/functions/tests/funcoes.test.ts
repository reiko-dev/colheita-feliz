// Testes das partes puras das funções: assinaturas e tradução dos avisos.
// Rodar: node --test supabase/functions/tests/

import assert from "node:assert/strict";
import { createHmac, generateKeyPairSync, sign } from "node:crypto";
import { test } from "node:test";

import { avisoDoAdmobConfere, chamadaDoAvisoDoAdmob } from "../_shared/admob.ts";
import {
	chamadaDaAssinaturaDoPlay, chamadaDaCompraDeProduto, lerAvisoDoPlay,
} from "../_shared/google_play.ts";
import { assinaturaStripeConfere, chamadasDoAvisoStripe, formularioDoCheckout } from "../_shared/stripe.ts";

const JOGADOR = "11111111-2222-4333-8444-555555555555";
const ANUNCIO = "aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee";

test("Stripe: a assinatura do aviso confere só com o segredo e o corpo certos", async () => {
	const corpo = JSON.stringify({ id: "evt_1", type: "x" });
	const t = 1_800_000_000;
	const v1 = createHmac("sha256", "whsec_teste").update(`${t}.${corpo}`).digest("hex");
	const cabecalho = `t=${t},v1=${v1},v0=lixo`;
	assert.equal(await assinaturaStripeConfere(corpo, cabecalho, "whsec_teste", t + 10), true);
	assert.equal(await assinaturaStripeConfere(corpo + " ", cabecalho, "whsec_teste", t + 10), false, "corpo mexido");
	assert.equal(await assinaturaStripeConfere(corpo, cabecalho, "whsec_outro", t + 10), false, "segredo errado");
	assert.equal(await assinaturaStripeConfere(corpo, cabecalho, "whsec_teste", t + 301), false, "aviso velho");
	assert.equal(await assinaturaStripeConfere(corpo, "", "whsec_teste", t), false, "sem cabeçalho");
	assert.equal(await assinaturaStripeConfere(corpo, cabecalho, "", t), false, "sem segredo configurado");
});

test("Stripe: pacote pago vira um crédito com o pagamento como referência", () => {
	const aviso = {
		id: "evt_1", type: "checkout.session.completed",
		data: { object: { mode: "payment", payment_status: "paid", payment_intent: "pi_1", metadata: { jogador: JOGADOR, produto: "gemas_p" } } },
	};
	assert.deepEqual(chamadasDoAvisoStripe(aviso), [{
		funcao: "pagamento_de_pacote",
		parametros: { p_canal: "stripe", p_evento: "evt_1", p_jogador: JOGADOR, p_pacote: "gemas_p", p_referencia: "pi_1" },
	}]);
	aviso.data.object.payment_status = "unpaid";
	assert.deepEqual(chamadasDoAvisoStripe(aviso), [], "boleto ainda não pago não credita");
	aviso.data.object.payment_status = "paid";
	aviso.data.object.mode = "subscription";
	assert.deepEqual(chamadasDoAvisoStripe(aviso), [], "assinatura não é creditada pelo checkout");
});

test("Stripe: os estados da assinatura", () => {
	const base = { id: "sub_1", metadata: { jogador: JOGADOR, plano: "ouro", periodo: "anual" } };
	const de = (tipo: string, objeto: Record<string, unknown>) =>
		chamadasDoAvisoStripe({ id: "evt_2", type: tipo, data: { object: { ...base, ...objeto } } })[0]?.parametros;
	const ativa = de("customer.subscription.created", { status: "active", items: { data: [{ current_period_end: 1_800_000_000 }] } });
	assert.equal(ativa?.p_estado, "ativo");
	assert.equal(ativa?.p_plano, "ouro");
	assert.equal(ativa?.p_periodo, "anual");
	assert.equal(ativa?.p_referencia, "sub_1");
	assert.equal(ativa?.p_vale_ate, new Date(1_800_000_000_000).toISOString());
	assert.equal(de("customer.subscription.updated", { status: "active", current_period_end: 1_800_000_000 })?.p_vale_ate,
		new Date(1_800_000_000_000).toISOString(), "versão antiga da API");
	assert.equal(de("customer.subscription.updated", { status: "active", cancel_at_period_end: true })?.p_estado, "cancelado");
	assert.equal(de("customer.subscription.updated", { status: "past_due" })?.p_estado, "inadimplente");
	assert.equal(de("customer.subscription.updated", { status: "canceled" })?.p_estado, "expirado");
	assert.equal(de("customer.subscription.deleted", { status: "active" })?.p_estado, "expirado");
	assert.equal(de("customer.subscription.created", { status: "incomplete" }), undefined, "sem pagamento, nada muda");
});

test("Stripe: reembolso total desfaz, parcial não", () => {
	const de = (refunded: boolean) => chamadasDoAvisoStripe({
		id: "evt_3", type: "charge.refunded", data: { object: { refunded, payment_intent: "pi_1" } },
	});
	assert.deepEqual(de(true), [{ funcao: "pagamento_desfeito", parametros: { p_canal: "stripe", p_evento: "evt_3", p_referencia: "pi_1" } }]);
	assert.deepEqual(de(false), []);
	assert.deepEqual(chamadasDoAvisoStripe({ id: "evt_4", type: "invoice.paid", data: { object: {} } }), [], "aviso que o jogo não usa");
});

test("Stripe: o formulário do checkout leva o preço do banco e o jogador", () => {
	const pacote = formularioDoCheckout({ tipo: "pacote", nome: "Saquinho de Gemas", preco_centavos: 490, moeda: "brl" }, "gemas_p", JOGADOR, "https://jogo.exemplo/");
	assert.equal(pacote.get("mode"), "payment");
	assert.equal(pacote.get("line_items[0][price_data][unit_amount]"), "490");
	assert.equal(pacote.get("metadata[jogador]"), JOGADOR);
	assert.equal(pacote.get("success_url"), "https://jogo.exemplo/?compra=ok");
	const plano = formularioDoCheckout(
		{ tipo: "assinatura", nome: "Assinatura Ouro", preco_centavos: 9990, moeda: "brl", meses: 6, plano: "ouro", periodo: "semestral" },
		"assinatura:ouro:semestral", JOGADOR, "https://jogo.exemplo/?a=1");
	assert.equal(plano.get("mode"), "subscription");
	assert.equal(plano.get("line_items[0][price_data][recurring][interval_count]"), "6");
	assert.equal(plano.get("subscription_data[metadata][plano]"), "ouro");
	assert.equal(plano.get("cancel_url"), "https://jogo.exemplo/?a=1&compra=cancelada");
});

test("AdMob: só o aviso assinado pelo Google confirma o anúncio", async () => {
	const { publicKey, privateKey } = generateKeyPairSync("ec", { namedCurve: "P-256" });
	const chaves = [{ keyId: 1234, base64: publicKey.export({ type: "spki", format: "der" }).toString("base64") }];
	const assinado = `ad_network=5450213213286189855&ad_unit=123&custom_data=${ANUNCIO}&reward_amount=1&reward_item=giro&timestamp=1800000000000&transaction_id=tx-abc&user_id=${JOGADOR}`;
	const assinatura = sign("sha256", Buffer.from(assinado), privateKey).toString("base64url");
	const consulta = `${assinado}&signature=${assinatura}&key_id=1234`;
	const parametros = await avisoDoAdmobConfere(consulta, chaves);
	assert.ok(parametros, "a assinatura verdadeira confere");
	assert.deepEqual(chamadaDoAvisoDoAdmob(parametros), {
		funcao: "confirmar_anuncio",
		parametros: { p_anuncio: ANUNCIO, p_jogador: JOGADOR, p_provedor: "admob", p_transacao: "tx-abc" },
	});
	assert.equal(await avisoDoAdmobConfere(consulta.replace("tx-abc", "tx-abd"), chaves), null, "endereço mexido");
	assert.equal(await avisoDoAdmobConfere(consulta.replace("key_id=1234", "key_id=9"), chaves), null, "chave desconhecida");
	assert.equal(await avisoDoAdmobConfere(assinado, chaves), null, "sem assinatura");
	const outra = generateKeyPairSync("ec", { namedCurve: "P-256" });
	const falsa = sign("sha256", Buffer.from(assinado), outra.privateKey).toString("base64url");
	assert.equal(await avisoDoAdmobConfere(`${assinado}&signature=${falsa}&key_id=1234`, chaves), null, "assinado por outra chave");
	// Repete com várias assinaturas: o tamanho de r e s varia.
	for (let i = 0; i < 20; i++) {
		const a = sign("sha256", Buffer.from(assinado), privateKey).toString("base64url");
		assert.ok(await avisoDoAdmobConfere(`${assinado}&signature=${a}&key_id=1234`, chaves));
	}
	assert.equal(chamadaDoAvisoDoAdmob(new URLSearchParams("transaction_id=tx&user_id=fulano")), null, "teste do painel não confirma nada");
});

test("Google Play: compra de pacote só vale paga e do próprio jogador", () => {
	const compra = { purchaseState: 0, orderId: "GPA.1", obfuscatedExternalAccountId: JOGADOR };
	assert.deepEqual(chamadaDaCompraDeProduto(compra, "gemas_m", "tok-1", JOGADOR), {
		funcao: "pagamento_de_pacote",
		parametros: { p_canal: "google_play", p_evento: "compra:GPA.1", p_jogador: JOGADOR, p_pacote: "gemas_m", p_referencia: "tok-1" },
	});
	assert.equal(chamadaDaCompraDeProduto({ ...compra, purchaseState: 2 }, "gemas_m", "tok-1", JOGADOR), null, "pendente");
	assert.equal(chamadaDaCompraDeProduto(compra, "gemas_m", "tok-1", ANUNCIO), null, "compra de outra conta");
	assert.equal(chamadaDaCompraDeProduto({}, "gemas_m", "tok-1", JOGADOR), null, "compra que o Google não conhece");
});

test("Google Play: os estados da assinatura", () => {
	const assinatura = (estado: string) => ({
		subscriptionState: estado,
		externalAccountIdentifiers: { obfuscatedExternalAccountId: JOGADOR },
		lineItems: [{ productId: "assinatura_platina", expiryTime: "2027-01-01T00:00:00Z", offerDetails: { basePlanId: "mensal" } }],
	});
	const ativa = chamadaDaAssinaturaDoPlay(assinatura("SUBSCRIPTION_STATE_ACTIVE"), "tok-s", "rtdn:1")?.parametros;
	assert.deepEqual(ativa, {
		p_canal: "google_play", p_evento: "rtdn:1", p_jogador: JOGADOR, p_plano: "platina", p_periodo: "mensal",
		p_referencia: "tok-s", p_estado: "ativo", p_vale_ate: "2027-01-01T00:00:00Z",
	});
	const de = (estado: string) => chamadaDaAssinaturaDoPlay(assinatura(estado), "tok-s", "rtdn:1")?.parametros.p_estado;
	assert.equal(de("SUBSCRIPTION_STATE_CANCELED"), "cancelado");
	assert.equal(de("SUBSCRIPTION_STATE_ON_HOLD"), "inadimplente");
	assert.equal(de("SUBSCRIPTION_STATE_EXPIRED"), "expirado");
	assert.equal(de("SUBSCRIPTION_STATE_PENDING"), undefined);
	assert.equal(chamadaDaAssinaturaDoPlay(assinatura("SUBSCRIPTION_STATE_ACTIVE"), "tok-s", "c", ANUNCIO), null, "assinatura de outra conta");
});

test("Google Play: leitura do aviso em tempo real", () => {
	const aviso = (dados: unknown, id = "m1") => ({ message: { messageId: id, data: Buffer.from(JSON.stringify(dados)).toString("base64") } });
	const app = "com.exemplo.jogo";
	assert.deepEqual(lerAvisoDoPlay(aviso({ packageName: app, subscriptionNotification: { purchaseToken: "tok-s", notificationType: 2 } }), app),
		{ tipo: "assinatura", token: "tok-s", evento: "rtdn:m1" });
	assert.deepEqual(lerAvisoDoPlay(aviso({ packageName: app, voidedPurchaseNotification: { purchaseToken: "tok-1" } }), app),
		{ tipo: "desfeito", token: "tok-1", evento: "rtdn:m1" });
	assert.deepEqual(lerAvisoDoPlay(aviso({ packageName: app, oneTimeProductNotification: { purchaseToken: "tok-1", sku: "gemas_p", notificationType: 1 } }), app),
		{ tipo: "produto", token: "tok-1", produto: "gemas_p", evento: "rtdn:m1" });
	assert.deepEqual(lerAvisoDoPlay(aviso({ packageName: "outro.app", subscriptionNotification: { purchaseToken: "t" } }), app), { tipo: "nada" });
	assert.deepEqual(lerAvisoDoPlay(aviso({ packageName: app, testNotification: {} }), app), { tipo: "nada" });
	assert.deepEqual(lerAvisoDoPlay({ message: { messageId: "m", data: "%%%" } }, app), { tipo: "nada" });
});
