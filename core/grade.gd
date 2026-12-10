class_name Grade
extends RefCounted
## A grade fina do chão. Regras puras, sem nós.
##
## O território (terrenos, casas compradas, estágios, preço) continua contado
## em casas de 2 m. Tudo o que fica em cima do chão (canteiros, construções,
## decorações, depósito) é posicionado em unidades de 0,5 m: uma casa tem 4×4
## unidades. Um canteiro tem o tamanho de uma casa (4×4 unidades), mas o canto
## dele pode cair em qualquer unidade.
##
## Até a grade fina, tudo era contado em casas ("grade 1"). Saves, filas de
## operações e o banco daquela época passam por `converter_*`, que multiplica as
## posições por 4. A conta é exata: um canto de casa vira um canto de unidade.

const UNIDADES_POR_CASA := 4
const METROS_POR_UNIDADE := 0.5
## A versão da grade que este jogo fala com o servidor.
const PROTOCOLO := 2
## As operações cujo x/y é de casa (território) e não muda com a grade.
const OPERACOES_EM_CASAS: Array[String] = ["comprar_casa"]
## Campos de posição de uma operação.
const CAMPOS_DE_POSICAO: Array[String] = ["x", "y", "para_x", "para_y"]


## A casa que contém a unidade. Funciona com números negativos.
static func casa_da_unidade(unidade: Vector2i, unidades_por_casa: int = UNIDADES_POR_CASA) -> Vector2i:
	return Vector2i(floori(float(unidade.x) / unidades_por_casa), floori(float(unidade.y) / unidades_por_casa))


## A unidade do canto (menor x, menor y) da casa.
static func unidade_da_casa(casa: Vector2i, unidades_por_casa: int = UNIDADES_POR_CASA) -> Vector2i:
	return casa * unidades_por_casa


## As casas que um retângulo de unidades toca.
static func casas_do_retangulo(retangulo: Rect2i, unidades_por_casa: int = UNIDADES_POR_CASA) -> Rect2i:
	var inicio := casa_da_unidade(retangulo.position, unidades_por_casa)
	var fim := casa_da_unidade(retangulo.end - Vector2i.ONE, unidades_por_casa)
	return Rect2i(inicio, fim - inicio + Vector2i.ONE)


## O canto está no passo: x e y são múltiplos de `passo`.
static func no_passo(canto: Vector2i, passo: int) -> bool:
	if passo <= 1:
		return true
	return posmod(canto.x, passo) == 0 and posmod(canto.y, passo) == 0


## O canto do passo mais perto de `canto`.
static func ao_passo(canto: Vector2i, passo: int) -> Vector2i:
	if passo <= 1:
		return canto
	return Vector2i(roundi(float(canto.x) / passo) * passo, roundi(float(canto.y) / passo) * passo)


## Os dados de uma operação da grade 1 (casas) passados para a grade 2
## (unidades). Só as posições mudam; a compra de casa continua em casas.
static func converter_dados_da_operacao(tipo: String, dados: Dictionary) -> Dictionary:
	var novos := dados.duplicate(true)
	if tipo in OPERACOES_EM_CASAS:
		return novos
	for campo in CAMPOS_DE_POSICAO:
		if novos.has(campo) and _numero(novos[campo]):
			novos[campo] = int(novos[campo]) * UNIDADES_POR_CASA
	return novos


## Uma fazenda no formato de Farm.para_dicionario feita na grade 1, passada
## para a grade 2: canteiros, depósito e construções ×4. Terrenos e histórico
## não mudam (são do território, em casas).
static func converter_fazenda(fazenda: Dictionary) -> Dictionary:
	var nova := fazenda.duplicate(true)
	var casas: Variant = nova.get("casas")
	if typeof(casas) == TYPE_ARRAY:
		for item: Variant in casas:
			_vezes_quatro(item)
	var deposito: Variant = nova.get("deposito")
	if typeof(deposito) == TYPE_DICTIONARY:
		_vezes_quatro(deposito)
	var objetos: Variant = nova.get("objetos")
	if typeof(objetos) == TYPE_ARRAY:
		for item: Variant in objetos:
			_vezes_quatro(item)
	return nova


static func _vezes_quatro(item: Variant) -> void:
	if typeof(item) != TYPE_DICTIONARY:
		return
	for campo: String in ["x", "y"]:
		if (item as Dictionary).has(campo) and _numero(item[campo]):
			item[campo] = int(item[campo]) * UNIDADES_POR_CASA


static func _numero(valor: Variant) -> bool:
	return typeof(valor) == TYPE_INT or typeof(valor) == TYPE_FLOAT
