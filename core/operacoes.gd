class_name Operacoes
extends RefCounted
## As operações da fazenda no formato que vai para o servidor:
## {"id", "tipo", "dados"}. Os tipos e os campos de "dados" são os mesmos de
## `aplicar_operacao` no banco (ver docs/PLANO-1B.md).
##
## `aplicar` executa uma operação numa Farm. O jogo usa para refazer, em cima
## do estado que veio do servidor, o que ainda está na fila.

const COLOCAR_TERRA := "colocar_terra"
const ARAR := "arar"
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
const COMPRAR_CASA := "comprar_casa"
const COMPRAR_OBJETO := "comprar_objeto"
const COLOCAR_OBJETO := "colocar_objeto"
const MOVER_OBJETO := "mover_objeto"
const GUARDAR_OBJETO := "guardar_objeto"
const COLETAR_PRODUCAO := "coletar_producao"
const COMPRAR_FERRAMENTA := "comprar_ferramenta"
const RESGATAR_MISSAO := "resgatar_missao"
const RESGATAR_CONQUISTA := "resgatar_conquista"
const INICIAR_OBRA := "iniciar_obra"
const ENTREGAR_MATERIAL := "entregar_material"
const COMPRAR_MATERIAL := "comprar_material"
const COLOCAR_CERCA := "colocar_cerca"
const MOVER_CERCA := "mover_cerca"
const GUARDAR_CERCA := "guardar_cerca"
const GUARDAR_NO_ABRIGO := "guardar_no_abrigo"
const SOLTAR_DO_ABRIGO := "soltar_do_abrigo"
const ESCOVAR_ABRIGO := "escovar_abrigo"
const MELHORAR_ABRIGO := "melhorar_abrigo"


## {"x", "y"} de uma casa, para o campo "dados".
static func casa(c: Vector2i) -> Dictionary:
	return {"x": c.x, "y": c.y}


static func aplicar(fazenda: Farm, tipo: String, dados: Dictionary, agora: float, id_op: String = "") -> Dictionary:
	var c := Vector2i(int(dados.get("x", 0)), int(dados.get("y", 0)))
	var cultura := String(dados.get("cultura", ""))
	var para := Vector2i(int(dados.get("para_x", 0)), int(dados.get("para_y", 0)))
	# As missões viram pelo relógio de quem aplica (no jogo online, o do servidor).
	fazenda.renovar_missoes(agora)
	match tipo:
		COLOCAR_TERRA:
			return fazenda.colocar_terra(c, agora, id_op)
		ARAR:
			return fazenda.arar(c, agora, id_op)
		MOVER_TILE:
			return fazenda.mover_tile(c, para)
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
		COMPRAR_CASA:
			return fazenda.comprar_casa(c, agora, id_op)
		COMPRAR_OBJETO:
			return fazenda.comprar_objeto(String(dados.get("objeto", "")), agora, id_op)
		COLOCAR_OBJETO:
			return fazenda.colocar_objeto(String(dados.get("objeto", "")), c, int(dados.get("rot", 0)), agora)
		MOVER_OBJETO:
			return fazenda.mover_objeto(c, para, int(dados.get("rot", 0)))
		GUARDAR_OBJETO:
			return fazenda.guardar_objeto(c)
		COLETAR_PRODUCAO:
			return fazenda.coletar_producao(c, agora, id_op)
		COMPRAR_FERRAMENTA:
			return fazenda.comprar_ferramenta(String(dados.get("ferramenta", "")), agora, id_op)
		RESGATAR_MISSAO:
			return fazenda.resgatar_missao(String(dados.get("periodo", "")), String(dados.get("missao", "")), agora, id_op)
		RESGATAR_CONQUISTA:
			return fazenda.resgatar_conquista(String(dados.get("conquista", "")), agora, id_op)
		INICIAR_OBRA:
			return fazenda.iniciar_obra(String(dados.get("objeto", "")), c, int(dados.get("rot", 0)), agora, id_op)
		ENTREGAR_MATERIAL:
			return fazenda.entregar_material(c, agora, id_op, int(dados.get("etapa", -1)))
		COLOCAR_CERCA:
			return fazenda.colocar_cerca(String(dados.get("objeto", "")), c, int(dados.get("eixo", 0)), agora)
		MOVER_CERCA:
			return fazenda.mover_cerca(Vector3i(c.x, c.y, int(dados.get("eixo", 0))), para, int(dados.get("para_eixo", 0)))
		GUARDAR_CERCA:
			return fazenda.guardar_cerca(Vector3i(c.x, c.y, int(dados.get("eixo", 0))))
		COMPRAR_MATERIAL:
			return fazenda.comprar_material(String(dados.get("material", "")), int(dados.get("quantidade", 0)), agora, id_op)
		GUARDAR_NO_ABRIGO:
			return fazenda.guardar_no_abrigo(c, Vector2i(int(dados.get("abrigo_x", 0)), int(dados.get("abrigo_y", 0))))
		SOLTAR_DO_ABRIGO:
			return fazenda.soltar_do_abrigo(c, int(dados.get("indice", -1)))
		ESCOVAR_ABRIGO:
			return fazenda.escovar_abrigo(c, agora, id_op)
		MELHORAR_ABRIGO:
			return fazenda.melhorar_abrigo(c, agora, id_op)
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
		_quantidades(fazenda.get("guardados", {})),
		_quantidades(fazenda.get("materiais", {})),
		_lista(fazenda.get("ferramentas", [])),
		_missoes(fazenda.get("missoes", {})),
		_quantidades(fazenda.get("conquistas", {})),
		",".join(terrenos),
		"%d,%d,%d" % [int(deposito.get("nivel", 1)), int(deposito.get("x", 0)), int(deposito.get("y", 0))],
		_objetos(fazenda.get("objetos", [])),
		_cercas(fazenda.get("cercas", [])),
		";".join(casas),
	])


## Quantos campos do fim do resumo descrevem o que está no chão: terrenos,
## celeiro, construções, cercas e tiles.
const CAMPOS_DO_TERRENO := 5


## Só a parte do resumo que descreve o que está no chão.
static func resumo_do_terreno(fazenda: Dictionary) -> String:
	return "|".join(resumo(fazenda).split("|").slice(-CAMPOS_DO_TERRENO))


static func _lista(origem: Variant) -> String:
	var partes: Array = []
	if typeof(origem) == TYPE_ARRAY:
		for item: Variant in origem:
			partes.append(String(item))
	partes.sort()
	return ",".join(partes)


## Cada construção como "tipo,x,y,rot". O instante da produção fica de fora,
## como o do plantio. Prédio em obra leva também a etapa e o que já recebeu.
static func _objetos(origem: Variant) -> String:
	var partes: Array = []
	if typeof(origem) == TYPE_ARRAY:
		for item: Variant in origem:
			if typeof(item) == TYPE_DICTIONARY:
				var parte := "%s,%d,%d,%d" % [String(item.get("tipo", "")), int(item.get("x", 0)), int(item.get("y", 0)), int(item.get("rot", 0))]
				var obra: Variant = item.get("obra")
				if typeof(obra) == TYPE_DICTIONARY:
					parte += ",obra%d:%s" % [int(obra.get("etapa", 0)), _quantidades(obra.get("entregue", {})).replace(",", "+")]
				# Abrigo: o nível e os animais lá dentro, na ordem. Nível 1 vazio
				# é o mesmo que não ter os campos (o servidor só grava ao mudar).
				var tipos: Array = []
				var lista_de_animais: Variant = item.get("animais", [])
				if typeof(lista_de_animais) == TYPE_ARRAY:
					for animal: Variant in lista_de_animais:
						if typeof(animal) == TYPE_DICTIONARY:
							tipos.append(String(animal.get("tipo", "")))
				if int(item.get("nivel", 1)) > 1 or not tipos.is_empty():
					parte += ",nivel%d:%s" % [int(item.get("nivel", 1)), "+".join(tipos)]
				partes.append(parte)
	partes.sort()
	return ";".join(partes)


## Cada cerca como "tipo,x,y,eixo".
static func _cercas(origem: Variant) -> String:
	var partes: Array = []
	if typeof(origem) == TYPE_ARRAY:
		for item: Variant in origem:
			if typeof(item) == TYPE_DICTIONARY:
				partes.append("%s,%d,%d,%d" % [String(item.get("tipo", "")), int(item.get("x", 0)), int(item.get("y", 0)), int(item.get("eixo", 0))])
	partes.sort()
	return ";".join(partes)


## Cada período como "tipo:numero:id=alvo/inicio/resgatada,...".
static func _missoes(origem: Variant) -> String:
	var partes: Array = []
	if typeof(origem) != TYPE_DICTIONARY:
		return ""
	for tipo in Missoes.TIPOS:
		var periodo: Variant = (origem as Dictionary).get(tipo)
		if typeof(periodo) != TYPE_DICTIONARY:
			continue
		var itens: Array = []
		for missao: Variant in periodo.get("lista", []):
			if typeof(missao) == TYPE_DICTIONARY:
				itens.append("%s=%d/%d/%d" % [String(missao.get("id", "")), int(missao.get("alvo", 0)), int(missao.get("inicio", 0)), int(bool(missao.get("resgatada", false)))])
		partes.append("%s:%d:%s" % [tipo, int(periodo.get("periodo", 0)), ",".join(itens)])
	return ";".join(partes)


## "alface=2,milho=4", só com o que é maior que zero, em ordem.
static func _quantidades(origem: Variant) -> String:
	var partes: Array = []
	if typeof(origem) == TYPE_DICTIONARY:
		for chave: Variant in (origem as Dictionary):
			if int(origem[chave]) > 0:
				partes.append("%s=%d" % [String(chave), int(origem[chave])])
	partes.sort()
	return ",".join(partes)
