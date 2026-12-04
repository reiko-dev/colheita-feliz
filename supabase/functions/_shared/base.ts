// Apoio comum das funções: codificação e respostas. Sem dependências, para
// rodar igual no Deno (Supabase) e no Node (testes).

export function hex(bytes: ArrayBuffer | Uint8Array): string {
	const b = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes);
	return Array.from(b, (x) => x.toString(16).padStart(2, "0")).join("");
}

export function deBase64(texto: string): Uint8Array {
	const padrao = texto.replace(/-/g, "+").replace(/_/g, "/");
	const cheio = padrao + "=".repeat((4 - (padrao.length % 4)) % 4);
	return Uint8Array.from(atob(cheio), (c) => c.charCodeAt(0));
}

export function paraBase64Url(dados: Uint8Array | string): string {
	const bytes = typeof dados === "string" ? new TextEncoder().encode(dados) : dados;
	let texto = "";
	for (const b of bytes) texto += String.fromCharCode(b);
	return btoa(texto).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

// Compara sem revelar pelo tempo onde os textos diferem.
export function iguais(a: string, b: string): boolean {
	if (a.length !== b.length) return false;
	let diferenca = 0;
	for (let i = 0; i < a.length; i++) diferenca |= a.charCodeAt(i) ^ b.charCodeAt(i);
	return diferenca === 0;
}

export function json(corpo: unknown, codigo = 200, cabecalhos: Record<string, string> = {}): Response {
	return new Response(JSON.stringify(corpo), {
		status: codigo,
		headers: { "Content-Type": "application/json", ...cabecalhos },
	});
}

export const CORS: Record<string, string> = {
	"Access-Control-Allow-Origin": "*",
	"Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
	"Access-Control-Allow-Methods": "POST, OPTIONS",
};

// Uma chamada ao banco: qual função e com quais parâmetros.
export type Chamada = { funcao: string; parametros: Record<string, unknown> };
