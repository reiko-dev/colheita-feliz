// AdMob: conferir o aviso de anúncio assistido até o fim (SSV, "server-side
// verification"). O Google assina o endereço do aviso com ECDSA P-256 e
// SHA-256; as chaves públicas ficam em CHAVES_DO_ADMOB. Funções puras,
// testadas em tests/.

import { type Chamada, deBase64 } from "./base.ts";

export const CHAVES_DO_ADMOB = "https://www.gstatic.com/admob/reward/verifier-keys.json";

export type ChaveDoAdmob = { keyId: number | string; base64: string };

// A assinatura chega em DER (duas partes, r e s); o WebCrypto quer as duas
// lado a lado, com 32 bytes cada.
export function derParaBruta(der: Uint8Array): Uint8Array | null {
	let i = 0;
	if (der[i++] !== 0x30) return null;
	if (der[i] & 0x80) i += 1 + (der[i] & 0x7f); else i += 1;
	const bruta = new Uint8Array(64);
	for (let parte = 0; parte < 2; parte++) {
		if (der[i++] !== 0x02) return null;
		const tamanho = der[i++];
		if (tamanho === undefined || i + tamanho > der.length) return null;
		let valor = der.subarray(i, i + tamanho);
		i += tamanho;
		while (valor.length > 32 && valor[0] === 0) valor = valor.subarray(1);
		if (valor.length > 32) return null;
		bruta.set(valor, parte * 32 + (32 - valor.length));
	}
	return bruta;
}

// Confere a assinatura do aviso. `consulta` é o texto depois do "?" do
// endereço, do jeito que chegou. O que foi assinado é tudo antes de
// "&signature=". Devolve os parâmetros se a assinatura confere, senão null.
export async function avisoDoAdmobConfere(
	consulta: string, chaves: ChaveDoAdmob[],
): Promise<URLSearchParams | null> {
	const corte = consulta.indexOf("&signature=");
	if (corte < 0) return null;
	const assinado = consulta.slice(0, corte);
	const parametros = new URLSearchParams(consulta);
	const idDaChave = parametros.get("key_id") ?? "";
	const chave = chaves.find((c) => String(c.keyId) === idDaChave);
	const assinatura = derParaBruta(deBase64(parametros.get("signature") ?? ""));
	if (!chave || !assinatura) return null;
	try {
		const publica = await crypto.subtle.importKey(
			"spki", deBase64(chave.base64), { name: "ECDSA", namedCurve: "P-256" }, false, ["verify"]);
		const confere = await crypto.subtle.verify(
			{ name: "ECDSA", hash: "SHA-256" }, publica, assinatura, new TextEncoder().encode(assinado));
		return confere ? parametros : null;
	} catch (_erro) {
		return null;
	}
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

// O jogo manda o id do pedido em custom_data e o id do jogador em user_id.
// Sem eles (o teste do painel do AdMob, por exemplo) não há o que confirmar.
export function chamadaDoAvisoDoAdmob(parametros: URLSearchParams): Chamada | null {
	const anuncio = parametros.get("custom_data") ?? "";
	const jogador = parametros.get("user_id") ?? "";
	const transacao = parametros.get("transaction_id") ?? "";
	if (!UUID.test(anuncio) || !UUID.test(jogador) || !transacao) return null;
	return {
		funcao: "confirmar_anuncio",
		parametros: { p_anuncio: anuncio, p_jogador: jogador, p_provedor: "admob", p_transacao: transacao },
	};
}
