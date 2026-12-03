class_name Operacoes
extends RefCounted
## As operações da fazenda no formato que vai para o servidor:
## {"id", "tipo", "dados"}. Os tipos e os campos de "dados" são os mesmos de
## `aplicar_operacao` no banco (ver docs/PLANO-1B.md).
##
## `aplicar` executa uma operação numa Farm. O jogo usa para refazer, em cima
## do estado que veio do servidor, o que ainda está na fila.

const COLOCAR_TERRA := "colocar_terra"
const MOVER_TILE := "mover_tile"
const REMOVER_TILE := "remover_tile"
const MOVER_DEPOSITO := "mover_deposito"
const COMPRAR_SEMENTE := "comprar_semente"
const PLANTAR := "plantar"
const COLHER := "colher"
const VENDER := "vender"
const VENDER_TUDO := "vender_tudo"
const COMPRAR_TERRENO := "comprar_terreno"
const MELHORAR_DEPOSITO := "melhorar_deposito"


## {"x", "y"} de uma casa, para o campo "dados".
static func casa(c: Vector2i) -> Dictionary:
	return {"x": c.x, "y": c.y}


static func aplicar(fazenda: Farm, tipo: String, dados: Dictionary, agora: float, id_op: String = "") -> Dictionary:
	var c := Vector2i(int(dados.get("x", 0)), int(dados.get("y", 0)))
	var cultura := String(dados.get("cultura", ""))
	match tipo:
		COLOCAR_TERRA:
			return fazenda.colocar_terra(c, agora, id_op)
		MOVER_TILE:
			return fazenda.mover_tile(c, Vector2i(int(dados.get("para_x", 0)), int(dados.get("para_y", 0))))
		REMOVER_TILE:
			return fazenda.remover_tile(c)
		MOVER_DEPOSITO:
			return fazenda.mover_deposito(c)
		COMPRAR_SEMENTE:
			return fazenda.comprar_semente(cultura, int(dados.get("quantidade", 0)), agora, id_op)
		PLANTAR:
			return fazenda.plantar(c, cultura, agora, id_op)
		COLHER:
			return fazenda.colher(c, agora, id_op)
		VENDER:
			return fazenda.vender(cultura, int(dados.get("quantidade", 0)), agora, id_op)
		VENDER_TUDO:
			return fazenda.vender_tudo(agora, id_op)
		COMPRAR_TERRENO:
			return fazenda.comprar_terreno(String(dados.get("terreno", "")), agora, id_op)
		MELHORAR_DEPOSITO:
			return fazenda.melhorar_deposito(agora, id_op)
	return {"ok": false, "motivo": "operacao_desconhecida"}


## Texto que resume o que importa de uma fazenda (formato de
## Farm.para_dicionario). Duas fazendas com o mesmo resumo estão iguais para o
## jogador. O instante de cada plantio fica de fora: o do servidor e o previsto
## no aparelho diferem por frações de segundo.
static func resumo(fazenda: Dictionary) -> String:
	var casas: Array = []
	var lista: Variant = fazenda.get("casas", [])
	if typeof(lista) == TYPE_ARRAY:
		for item: Variant in lista:
			if typeof(item) == TYPE_DICTIONARY:
				casas.append("%d,%d,%s" % [int(item.get("x", 0)), int(item.get("y", 0)), String(item.get("cultura", ""))])
	casas.sort()
	var terrenos: Array = []
	var ids: Variant = fazenda.get("terrenos", [])
	if typeof(ids) == TYPE_ARRAY:
		for id: Variant in ids:
			terrenos.append(String(id))
	var deposito: Variant = fazenda.get("deposito", {})
	if typeof(deposito) != TYPE_DICTIONARY:
		deposito = {}
	return "|".join([
		str(int(fazenda.get("moedas", 0))),
		str(int(fazenda.get("gemas", 0))),
		str(int(fazenda.get("nivel", 1))),
		str(int(fazenda.get("xp", 0))),
		_quantidades(fazenda.get("sementes", {})),
		_quantidades(fazenda.get("colheita", {})),
		",".join(terrenos),
		"%d,%d,%d" % [int(deposito.get("nivel", 1)), int(deposito.get("x", 0)), int(deposito.get("y", 0))],
		";".join(casas),
	])


## "alface=2,milho=4", só com o que é maior que zero, em ordem.
static func _quantidades(origem: Variant) -> String:
	var partes: Array = []
	if typeof(origem) == TYPE_DICTIONARY:
		for chave: Variant in (origem as Dictionary):
			if int(origem[chave]) > 0:
				partes.append("%s=%d" % [String(chave), int(origem[chave])])
	partes.sort()
	return ",".join(partes)
