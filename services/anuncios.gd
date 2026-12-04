class_name Anuncios
extends Node
## Por onde o jogo mostra um anúncio premiado. Só mostra quando alguém chama
## `mostrar`, e quem chama é o botão que o jogador tocou: o jogo nunca abre
## anúncio sozinho.
##
## O provedor de cada plataforma vem do servidor (data/monetizacao.json):
## - "simulado": um aviso na tela com contagem, identificado como teste. Não
##   é anúncio de verdade e não gera receita. É o que vale até a conta do
##   AdMob existir (ver docs/SIMULADO.md).
## - outro nome (por exemplo "admob"): precisa de um adaptador registrado com
##   `registrar`. O adaptador é um objeto com `mostrar(anuncio, jogador)`,
##   corrotina que devolve {"ok": bool}. Com provedor de verdade, quem
##   confirma que o jogador assistiu é o provedor, direto com o servidor
##   (supabase/functions/admob-ssv); o jogo só espera.

const SIMULADO := "simulado"

## {"web": ..., "android": ..., "ios": ...}, como o servidor manda.
var provedores: Dictionary = {}
var duracao_do_simulado_s := 5.0
var _adaptadores: Dictionary = {}


func registrar(nome: String, adaptador: Object) -> void:
	_adaptadores[nome] = adaptador


func plataforma() -> String:
	if OS.has_feature("web"):
		return "web"
	if OS.has_feature("android"):
		return "android"
	if OS.has_feature("ios"):
		return "ios"
	return "pc"


## O provedor desta plataforma. No computador (desenvolvimento) é o simulado.
func provedor() -> String:
	return String(provedores.get(plataforma(), SIMULADO))


## Mostra o anúncio do pedido `anuncio`. `palco` é quem desenha o anúncio
## simulado (a janela da roleta). Devolve:
## - {"ok": true, "simulado": bool}: o jogador assistiu até o fim.
## - {"ok": false, "motivo": "anuncio_indisponivel" | "anuncio_nao_concluido"}.
func mostrar(anuncio: String, jogador: String, palco: Object) -> Dictionary:
	var nome := provedor()
	if nome == SIMULADO:
		if palco == null or not palco.has_method("mostrar_anuncio_simulado"):
			return {"ok": false, "motivo": "anuncio_indisponivel"}
		var terminou: bool = await palco.mostrar_anuncio_simulado(duracao_do_simulado_s)
		return {"ok": true, "simulado": true} if terminou else {"ok": false, "motivo": "anuncio_nao_concluido"}
	var adaptador: Object = _adaptadores.get(nome)
	if adaptador == null or not adaptador.has_method("mostrar"):
		return {"ok": false, "motivo": "anuncio_indisponivel"}
	var resultado: Variant = await adaptador.mostrar(anuncio, jogador)
	if typeof(resultado) == TYPE_DICTIONARY and bool(resultado.get("ok", false)):
		return {"ok": true, "simulado": false}
	return {"ok": false, "motivo": "anuncio_nao_concluido"}
