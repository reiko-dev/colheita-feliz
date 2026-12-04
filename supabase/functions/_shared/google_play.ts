// Google Play: conferir uma compra com a API do Google e traduzir o que ela
// diz numa chamada ao banco. A tradução é pura e testada em tests/.
//
// Convenção dos produtos no Play Console:
//   pacote de Gemas ....... produto "gemas_p" (o mesmo id de data/monetizacao.json)
//   assinatura ............ produto "assinatura_<plano>", plano base "<periodo>"
// O jogo manda o id do jogador como "obfuscatedAccountId" na compra; é por
// ele que o servidor sabe de quem é o pagamento.

import { type Chamada, deBase64, paraBase64Url } from "./base.ts";

// deno-lint-ignore no-explicit-any
type Objeto = Record<string, any>;

const API = "https://androidpublisher.googleapis.com/androidpublisher/v3/applications";

// Troca a conta de serviço por um token de acesso à API do Play.
export async function tokenDoGoogle(contaDeServico: Objeto, agoraS = Math.floor(Date.now() / 1000)): Promise<string> {
	const cabecalho = paraBase64Url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
	const corpo = paraBase64Url(JSON.stringify({
		iss: contaDeServico.client_email,
		scope: "https://www.googleapis.com/auth/androidpublisher",
		aud: "https://oauth2.googleapis.com/token",
		iat: agoraS,
		exp: agoraS + 600,
	}));
	const pem = String(contaDeServico.private_key).replace(/-----[A-Z ]+-----/g, "").replace(/\s+/g, "");
	const chave = await crypto.subtle.importKey(
		"pkcs8", deBase64(pem), { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
	const assinatura = new Uint8Array(await crypto.subtle.sign(
		"RSASSA-PKCS1-v1_5", chave, new TextEncoder().encode(`${cabecalho}.${corpo}`)));
	const resposta = await fetch("https://oauth2.googleapis.com/token", {
		method: "POST",
		headers: { "Content-Type": "application/x-www-form-urlencoded" },
		body: new URLSearchParams({
			grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
			assertion: `${cabecalho}.${corpo}.${paraBase64Url(assinatura)}`,
		}),
	});
	if (!resposta.ok) throw new Error(`o Google recusou a conta de serviço: ${resposta.status}`);
	return (await resposta.json()).access_token;
}

async function ler(endereco: string, token: string): Promise<Objeto | null> {
	const resposta = await fetch(endereco, { headers: { Authorization: `Bearer ${token}` } });
	if (resposta.status === 400 || resposta.status === 404 || resposta.status === 410) return null;
	if (!resposta.ok) throw new Error(`a API do Play respondeu ${resposta.status}`);
	return await resposta.json();
}

export function lerCompraDeProduto(pacoteDoApp: string, produto: string, tokenDaCompra: string, token: string) {
	return ler(`${API}/${pacoteDoApp}/purchases/products/${encodeURIComponent(produto)}/tokens/${encodeURIComponent(tokenDaCompra)}`, token);
}

export function lerAssinatura(pacoteDoApp: string, tokenDaCompra: string, token: string) {
	return ler(`${API}/${pacoteDoApp}/purchases/subscriptionsv2/tokens/${encodeURIComponent(tokenDaCompra)}`, token);
}

// Compra avulsa (pacote de Gemas) lida da API. null = ainda não está paga.
export function chamadaDaCompraDeProduto(
	compra: Objeto, produto: string, tokenDaCompra: string, jogadorEsperado = "",
): Chamada | null {
	// 0 = paga, 1 = cancelada, 2 = pendente.
	if (compra?.purchaseState !== 0) return null;
	const jogador = String(compra.obfuscatedExternalAccountId ?? "");
	if (!jogador || (jogadorEsperado && jogador !== jogadorEsperado)) return null;
	return {
		funcao: "pagamento_de_pacote",
		parametros: {
			p_canal: "google_play", p_evento: `compra:${compra.orderId ?? tokenDaCompra}`,
			p_jogador: jogador, p_pacote: produto, p_referencia: tokenDaCompra,
		},
	};
}

export function estadoDaAssinaturaDoPlay(estado: string): string | null {
	switch (estado) {
		case "SUBSCRIPTION_STATE_ACTIVE":
			return "ativo";
		case "SUBSCRIPTION_STATE_CANCELED":
			// Cancelada: vale até o fim do período pago.
			return "cancelado";
		case "SUBSCRIPTION_STATE_IN_GRACE_PERIOD":
			return "ativo";
		case "SUBSCRIPTION_STATE_ON_HOLD":
		case "SUBSCRIPTION_STATE_PAUSED":
			return "inadimplente";
		case "SUBSCRIPTION_STATE_EXPIRED":
			return "expirado";
		default:
			// PENDING: o primeiro pagamento ainda não entrou.
			return null;
	}
}

// Assinatura lida da API (purchases.subscriptionsv2). `evento` identifica o
// aviso que trouxe a novidade, para o banco não tratar duas vezes.
export function chamadaDaAssinaturaDoPlay(
	assinatura: Objeto, tokenDaCompra: string, evento: string, jogadorEsperado = "",
): Chamada | null {
	const estado = estadoDaAssinaturaDoPlay(String(assinatura?.subscriptionState ?? ""));
	const item: Objeto = assinatura?.lineItems?.[0] ?? {};
	if (estado === null) return null;
	const jogador = String(assinatura?.externalAccountIdentifiers?.obfuscatedExternalAccountId ?? "");
	if (jogadorEsperado && jogador !== jogadorEsperado) return null;
	const produto = String(item.productId ?? "");
	return {
		funcao: "pagamento_de_assinatura",
		parametros: {
			p_canal: "google_play", p_evento: evento, p_jogador: jogador || null,
			p_plano: produto.startsWith("assinatura_") ? produto.slice("assinatura_".length) : "",
			p_periodo: String(item.offerDetails?.basePlanId ?? ""),
			p_referencia: tokenDaCompra, p_estado: estado,
			p_vale_ate: estado === "expirado" || estado === "inadimplente" ? null : (item.expiryTime ?? null),
		},
	};
}

export type AvisoDoPlay =
	| { tipo: "assinatura"; token: string; evento: string }
	| { tipo: "produto"; token: string; produto: string; evento: string }
	| { tipo: "desfeito"; token: string; evento: string }
	| { tipo: "nada" };

// Lê o aviso em tempo real do Play (RTDN), que chega pelo Pub/Sub.
export function lerAvisoDoPlay(corpo: Objeto, pacoteDoApp: string): AvisoDoPlay {
	const mensagem: Objeto = corpo?.message ?? {};
	let dados: Objeto;
	try {
		dados = JSON.parse(new TextDecoder().decode(deBase64(String(mensagem.data ?? ""))));
	} catch (_erro) {
		return { tipo: "nada" };
	}
	const evento = `rtdn:${mensagem.messageId ?? mensagem.message_id ?? ""}`;
	if (evento === "rtdn:" || (pacoteDoApp && dados.packageName !== pacoteDoApp)) return { tipo: "nada" };
	if (dados.voidedPurchaseNotification?.purchaseToken) {
		return { tipo: "desfeito", token: String(dados.voidedPurchaseNotification.purchaseToken), evento };
	}
	if (dados.subscriptionNotification?.purchaseToken) {
		return { tipo: "assinatura", token: String(dados.subscriptionNotification.purchaseToken), evento };
	}
	// 1 = compra avulsa paga (inclusive a que estava pendente).
	if (dados.oneTimeProductNotification?.purchaseToken && dados.oneTimeProductNotification.notificationType === 1) {
		return {
			tipo: "produto", token: String(dados.oneTimeProductNotification.purchaseToken),
			produto: String(dados.oneTimeProductNotification.sku ?? ""), evento,
		};
	}
	return { tipo: "nada" };
}
