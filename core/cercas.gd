class_name Cercas
extends RefCounted
## Regras puras das cercas que o jogador põe no terreno. Sem nós.
##
## Uma cerca não ocupa casas: corre pelas ARESTAS da grade fina (0,5 m). Ela é
## guardada pelo nó de início e pelo eixo, numa chave Vector3i(x, y, eixo):
## eixo 0 corre para +x, eixo 1 para +y. A peça cobre `comprimento` arestas
## (4 = 2 m, o lado de um canteiro).
##
## Uma aresta também é um Vector3i(x, y, eixo): a de eixo 0 vai do nó (x, y)
## ao (x + 1, y) e separa as unidades (x, y - 1) e (x, y); a de eixo 1 vai do
## nó (x, y) ao (x, y + 1) e separa (x - 1, y) e (x, y).
##
## Encaixes, postes compartilhados e o desenho saem só das posições guardadas:
## nada de conexão é salvo (ver CercasDoTerreno).

const SEM_CERCA := Vector3i(-2147483647, -2147483647, -1)
const COMPRIMENTO_PADRAO := 4


## As regras de um item de data/construcoes.json com "tipo": "cerca".
## "cerca": {"modelo", "conexao", "comprimento", "colisao", "postes_a_cada"}.
## `conexao` diz quem divide poste com quem (por padrão, o próprio modelo).
static func regras(dados: Dictionary) -> Dictionary:
	var cerca: Variant = dados.get("cerca", {})
	if typeof(cerca) != TYPE_DICTIONARY:
		cerca = {}
	var modelo := String((cerca as Dictionary).get("modelo", "branca"))
	return {
		"modelo": modelo,
		"conexao": String((cerca as Dictionary).get("conexao", modelo)),
		"comprimento": maxi(1, int((cerca as Dictionary).get("comprimento", COMPRIMENTO_PADRAO))),
		"colisao": bool((cerca as Dictionary).get("colisao", true)),
		"postes_a_cada": maxi(1, int((cerca as Dictionary).get("postes_a_cada", 1))),
	}


## As arestas da peça com início e eixo em `chave`.
static func arestas(chave: Vector3i, comprimento: int) -> Array[Vector3i]:
	var lista: Array[Vector3i] = []
	for i in comprimento:
		lista.append(Vector3i(chave.x + i, chave.y, 0) if chave.z == 0 else Vector3i(chave.x, chave.y + i, 1))
	return lista


## Os nós da peça, do início ao fim (comprimento + 1 nós).
static func nos(chave: Vector3i, comprimento: int) -> Array[Vector2i]:
	var lista: Array[Vector2i] = []
	for i in comprimento + 1:
		lista.append(Vector2i(chave.x + i, chave.y) if chave.z == 0 else Vector2i(chave.x, chave.y + i))
	return lista


## Os dois nós da aresta.
static func pontas_da_aresta(aresta: Vector3i) -> Array[Vector2i]:
	var inicio := Vector2i(aresta.x, aresta.y)
	return [inicio, inicio + (Vector2i(1, 0) if aresta.z == 0 else Vector2i(0, 1))]


## As duas unidades que a aresta separa.
static func unidades_da_aresta(aresta: Vector3i) -> Array[Vector2i]:
	if aresta.z == 0:
		return [Vector2i(aresta.x, aresta.y - 1), Vector2i(aresta.x, aresta.y)]
	return [Vector2i(aresta.x - 1, aresta.y), Vector2i(aresta.x, aresta.y)]


## As (até) quatro arestas que saem do nó.
static func arestas_do_no(no: Vector2i) -> Array[Vector3i]:
	return [
		Vector3i(no.x, no.y, 0), Vector3i(no.x - 1, no.y, 0),
		Vector3i(no.x, no.y, 1), Vector3i(no.x, no.y - 1, 1),
	]


## A aresta entre duas unidades vizinhas (lado a lado), ou SEM_CERCA.
static func aresta_entre(a: Vector2i, b: Vector2i) -> Vector3i:
	var d := b - a
	if d == Vector2i(1, 0):
		return Vector3i(b.x, b.y, 1)
	if d == Vector2i(-1, 0):
		return Vector3i(a.x, a.y, 1)
	if d == Vector2i(0, 1):
		return Vector3i(b.x, b.y, 0)
	if d == Vector2i(0, -1):
		return Vector3i(a.x, a.y, 0)
	return SEM_CERCA


## Verdadeiro se alguma aresta de `arestas` (aresta -> qualquer coisa) passa
## por dentro do retângulo de unidades (não conta a borda dele).
static func corta_retangulo(retangulo: Rect2i, arestas: Dictionary) -> bool:
	if retangulo.size.x <= 0 or retangulo.size.y <= 0:
		return false
	var de := retangulo.position
	var ate := retangulo.end
	# Poucas cercas: olha cada aresta. Muitas: olha só as de dentro.
	var de_dentro := (retangulo.size.x - 1) * retangulo.size.y + (retangulo.size.y - 1) * retangulo.size.x
	if arestas.size() <= de_dentro:
		for aresta: Vector3i in arestas:
			if aresta.z == 0:
				if aresta.y > de.y and aresta.y < ate.y and aresta.x >= de.x and aresta.x < ate.x:
					return true
			elif aresta.x > de.x and aresta.x < ate.x and aresta.y >= de.y and aresta.y < ate.y:
				return true
		return false
	for x in range(de.x, ate.x):
		for y in range(de.y + 1, ate.y):
			if arestas.has(Vector3i(x, y, 0)):
				return true
	for x in range(de.x + 1, ate.x):
		for y in range(de.y, ate.y):
			if arestas.has(Vector3i(x, y, 1)):
				return true
	return false


## Ordem estável das chaves (linha, coluna, eixo).
static func antes(a: Vector3i, b: Vector3i) -> bool:
	if a.y != b.y:
		return a.y < b.y
	if a.x != b.x:
		return a.x < b.x
	return a.z < b.z


## Onde os postes ficam: nó -> conexão. Um nó ganha poste se alguma peça tem
## poste ali (as pontas e, com `postes_a_cada`, os do meio). Peças da mesma
## conexão que se encontram dividem o mesmo poste: o nó entra uma vez só.
## `pecas` é [{"chave": Vector3i, "regras": Dictionary}].
static func postes(pecas: Array) -> Dictionary:
	var resultado := {}
	for peca: Dictionary in pecas:
		var regra: Dictionary = peca["regras"]
		var comprimento := int(regra["comprimento"])
		var lista := nos(peca["chave"], comprimento)
		var passo := int(regra["postes_a_cada"])
		for i in lista.size():
			if i == 0 or i == comprimento or i % passo == 0:
				if not resultado.has(lista[i]):
					resultado[lista[i]] = String(regra["conexao"])
	return resultado


## Os vãos entre postes: trechos retos de arestas da mesma conexão, cortados
## em cada nó que tem poste. [{"de": Vector2i, "ate": Vector2i, "eixo",
## "conexao", "modelo"}]. Assim as travessas ficam contínuas de poste a poste,
## mesmo quando o vão junta pedaços de peças diferentes.
static func vaos(pecas: Array, com_poste: Dictionary) -> Array:
	# aresta -> [conexao, modelo]
	var dono := {}
	for peca: Dictionary in pecas:
		var regra: Dictionary = peca["regras"]
		for aresta in arestas(peca["chave"], int(regra["comprimento"])):
			dono[aresta] = [String(regra["conexao"]), String(regra["modelo"])]
	var lista: Array = []
	var vistas := {}
	for aresta: Vector3i in dono:
		if vistas.has(aresta):
			continue
		# Volta até o começo do vão: o nó de início tem poste ou é o fim da linha.
		var inicio := aresta
		while not com_poste.has(Vector2i(inicio.x, inicio.y)):
			var anterior := inicio - (Vector3i(1, 0, 0) if inicio.z == 0 else Vector3i(0, 1, 0))
			if not dono.has(anterior) or dono[anterior] != dono[aresta]:
				break
			inicio = anterior
		var atual := inicio
		var fim_no := Vector2i(atual.x, atual.y)
		while true:
			vistas[atual] = true
			fim_no = pontas_da_aresta(atual)[1]
			if com_poste.has(fim_no):
				break
			var seguinte := atual + (Vector3i(1, 0, 0) if atual.z == 0 else Vector3i(0, 1, 0))
			if not dono.has(seguinte) or dono[seguinte] != dono[aresta] or vistas.has(seguinte):
				break
			atual = seguinte
		lista.append({
			"de": Vector2i(inicio.x, inicio.y), "ate": fim_no, "eixo": aresta.z,
			"conexao": String(dono[aresta][0]), "modelo": String(dono[aresta][1]),
		})
	return lista
