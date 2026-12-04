// Conversa com o banco do jogo a partir das funções. As regras ficam todas
// no banco (supabase/migrations); aqui só se confere quem chama e se repassa.

import { type Chamada } from "./base.ts";

declare const Deno: { env: { get(nome: string): string | undefined } };

export function segredo(nome: string): string {
	return Deno.env.get(nome) ?? "";
}

// Chama uma função do banco com a chave de serviço. Devolve o JSON da função
// ou lança, se o banco não respondeu (aí quem avisou deve tentar de novo).
export async function chamarBanco(chamada: Chamada): Promise<Record<string, unknown>> {
	const chave = segredo("SUPABASE_SERVICE_ROLE_KEY");
	const resposta = await fetch(`${segredo("SUPABASE_URL")}/rest/v1/rpc/${chamada.funcao}`, {
		method: "POST",
		headers: { apikey: chave, Authorization: `Bearer ${chave}`, "Content-Type": "application/json" },
		body: JSON.stringify(chamada.parametros),
	});
	if (!resposta.ok) {
		throw new Error(`banco respondeu ${resposta.status} em ${chamada.funcao}: ${await resposta.text()}`);
	}
	return await resposta.json();
}

// O id do jogador dono do token do pedido, ou "" se o token não vale.
export async function jogadorDoPedido(pedido: Request): Promise<string> {
	const autorizacao = pedido.headers.get("Authorization") ?? "";
	if (!autorizacao.startsWith("Bearer ")) return "";
	const resposta = await fetch(`${segredo("SUPABASE_URL")}/auth/v1/user`, {
		headers: { apikey: segredo("SUPABASE_ANON_KEY"), Authorization: autorizacao },
	});
	if (!resposta.ok) return "";
	const usuario = await resposta.json();
	return typeof usuario?.id === "string" ? usuario.id : "";
}
