// Recebe os avisos em tempo real do Google Play (renovação, cancelamento,
// expiração, reembolso), que chegam pelo Pub/Sub. O aviso só diz "algo
// mudou nesta compra": a função lê o estado na API do Google e repassa ao
// banco.
//
// Segredos: os do google-play e GOOGLE_PLAY_RTDN_TOKEN, um texto longo que
// vai no endereço da assinatura do Pub/Sub (?token=...). Publicar com
// --no-verify-jwt.

import { iguais, json } from "../_shared/base.ts";
import {
	chamadaDaAssinaturaDoPlay, chamadaDaCompraDeProduto, lerAssinatura, lerAvisoDoPlay, lerCompraDeProduto, tokenDoGoogle,
} from "../_shared/google_play.ts";
import { chamarBanco, segredo } from "../_shared/supabase.ts";
import { type Chamada } from "../_shared/base.ts";

declare const Deno: { serve(f: (pedido: Request) => Promise<Response> | Response): void };

Deno.serve(async (pedido) => {
	if (pedido.method !== "POST") return json({ ok: false }, 405);
	const esperado = segredo("GOOGLE_PLAY_RTDN_TOKEN");
	const recebido = new URL(pedido.url).searchParams.get("token") ?? "";
	if (!esperado || !iguais(recebido, esperado)) return json({ ok: false }, 401);
	const pacoteDoApp = segredo("GOOGLE_PLAY_PACOTE");
	const aviso = lerAvisoDoPlay(await pedido.json().catch(() => ({})), pacoteDoApp);
	if (aviso.tipo === "nada") return json({ ok: true });
	try {
		let chamada: Chamada | null = null;
		if (aviso.tipo === "desfeito") {
			chamada = { funcao: "pagamento_desfeito", parametros: { p_canal: "google_play", p_evento: aviso.evento, p_referencia: aviso.token } };
		} else {
			const token = await tokenDoGoogle(JSON.parse(segredo("GOOGLE_PLAY_CONTA_DE_SERVICO")));
			if (aviso.tipo === "assinatura") {
				chamada = chamadaDaAssinaturaDoPlay((await lerAssinatura(pacoteDoApp, aviso.token, token)) ?? {}, aviso.token, aviso.evento);
			} else {
				chamada = chamadaDaCompraDeProduto(
					(await lerCompraDeProduto(pacoteDoApp, aviso.produto, aviso.token, token)) ?? {}, aviso.produto, aviso.token);
			}
		}
		if (chamada) {
			const resultado = await chamarBanco(chamada);
			if (!resultado.ok) console.error("google-play-rtdn: recusado", aviso.evento, resultado.motivo);
		}
	} catch (erro) {
		// Sem 2xx, o Pub/Sub entrega de novo.
		console.error("google-play-rtdn:", erro);
		return json({ ok: false }, 500);
	}
	return json({ ok: true });
});
