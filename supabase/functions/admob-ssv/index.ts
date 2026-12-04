// Recebe do AdMob o aviso de que o jogador assistiu o anúncio até o fim
// (SSV). Confere a assinatura do Google e confirma o pedido no banco; só
// então o jogo consegue receber o prêmio.
//
// Publicar com --no-verify-jwt (quem chama é o Google). No painel do AdMob,
// o endereço desta função entra em "Verificação do lado do servidor" do
// bloco de anúncio premiado.

import { json } from "../_shared/base.ts";
import { avisoDoAdmobConfere, type ChaveDoAdmob, chamadaDoAvisoDoAdmob, CHAVES_DO_ADMOB } from "../_shared/admob.ts";
import { chamarBanco } from "../_shared/supabase.ts";

declare const Deno: { serve(f: (pedido: Request) => Promise<Response> | Response): void };

let chaves: ChaveDoAdmob[] = [];
let chavesLidasEm = 0;

async function lerChaves(forcar = false): Promise<ChaveDoAdmob[]> {
	// As chaves mudam de tempos em tempos: guarda por um dia.
	if (!forcar && chaves.length > 0 && Date.now() - chavesLidasEm < 24 * 3600 * 1000) return chaves;
	const resposta = await fetch(CHAVES_DO_ADMOB);
	if (!resposta.ok) throw new Error(`chaves do AdMob: ${resposta.status}`);
	chaves = (await resposta.json()).keys ?? [];
	chavesLidasEm = Date.now();
	return chaves;
}

Deno.serve(async (pedido) => {
	if (pedido.method !== "GET") return json({ ok: false }, 405);
	const consulta = new URL(pedido.url).search.slice(1);
	try {
		let parametros = await avisoDoAdmobConfere(consulta, await lerChaves());
		if (!parametros) parametros = await avisoDoAdmobConfere(consulta, await lerChaves(true));
		if (!parametros) return json({ ok: false, motivo: "assinatura_invalida" }, 400);
		const chamada = chamadaDoAvisoDoAdmob(parametros);
		if (chamada) {
			const resultado = await chamarBanco(chamada);
			if (!resultado.ok) console.error("admob-ssv: recusado", resultado.motivo);
		}
	} catch (erro) {
		// 500 faz o AdMob tentar de novo.
		console.error("admob-ssv:", erro);
		return json({ ok: false }, 500);
	}
	return json({ ok: true });
});
