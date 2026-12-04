// O jogo no Android chama aqui depois de uma compra no Google Play, com o
// token da compra. A função pergunta ao Google se a compra é verdadeira e de
// quem é, e repassa ao banco. O jogo só finaliza (consome ou reconhece) a
// compra depois de "ok".
//
// Segredos: GOOGLE_PLAY_CONTA_DE_SERVICO (JSON da conta de serviço com acesso
// ao Play Console) e GOOGLE_PLAY_PACOTE (por exemplo com.kepzen.colheitafeliz).

import { CORS, json } from "../_shared/base.ts";
import {
	chamadaDaAssinaturaDoPlay, chamadaDaCompraDeProduto, lerAssinatura, lerCompraDeProduto, tokenDoGoogle,
} from "../_shared/google_play.ts";
import { chamarBanco, jogadorDoPedido, segredo } from "../_shared/supabase.ts";

declare const Deno: { serve(f: (pedido: Request) => Promise<Response> | Response): void };

Deno.serve(async (pedido) => {
	if (pedido.method === "OPTIONS") return new Response("ok", { headers: CORS });
	if (pedido.method !== "POST") return json({ ok: false, motivo: "metodo" }, 405, CORS);
	const pacoteDoApp = segredo("GOOGLE_PLAY_PACOTE");
	if (!segredo("GOOGLE_PLAY_CONTA_DE_SERVICO") || !pacoteDoApp) {
		return json({ ok: false, motivo: "google_play_nao_configurado" }, 200, CORS);
	}
	const jogador = await jogadorDoPedido(pedido);
	if (!jogador) return json({ ok: false, motivo: "sem_sessao" }, 401, CORS);
	const corpo = await pedido.json().catch(() => ({}));
	const produto = String(corpo?.produto ?? "");
	const tokenDaCompra = String(corpo?.token ?? "");
	if (!produto || !tokenDaCompra) return json({ ok: false, motivo: "dados_invalidos" }, 200, CORS);
	try {
		const token = await tokenDoGoogle(JSON.parse(segredo("GOOGLE_PLAY_CONTA_DE_SERVICO")));
		const chamada = produto.startsWith("assinatura_")
			? chamadaDaAssinaturaDoPlay(
				(await lerAssinatura(pacoteDoApp, tokenDaCompra, token)) ?? {}, tokenDaCompra, `compra:${tokenDaCompra.slice(0, 48)}`, jogador)
			: chamadaDaCompraDeProduto(
				(await lerCompraDeProduto(pacoteDoApp, produto, tokenDaCompra, token)) ?? {}, produto, tokenDaCompra, jogador);
		if (!chamada) return json({ ok: false, motivo: "compra_nao_confirmada" }, 200, CORS);
		return json(await chamarBanco(chamada), 200, CORS);
	} catch (erro) {
		console.error("google-play:", erro);
		return json({ ok: false, motivo: "tente_de_novo" }, 200, CORS);
	}
});
