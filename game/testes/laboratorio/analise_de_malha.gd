class_name AnaliseDeMalha
extends RefCounted
## Números de uma malha para o laboratório de modelos: contagens, buracos,
## arestas estranhas, triângulos degenerados e pedaços soltos.
##
## As contas são feitas com os vértices "soldados" pela posição: o GLB duplica
## vértices nas costuras de UV e de normal, e sem soldar toda costura pareceria
## um buraco. Uma aresta usada por um triângulo só é borda; usada por três ou
## mais é não manifold. Cada uma dessas tem um caso que é defeito e um que não:
##   borda    - buraco (a peça é fechada e falta um pedaço) ou beirada (a peça é
##              aberta de propósito: folha, palha, pano);
##   3+ faces - embolada (faces grudadas de qualquer jeito) ou encosto (duas
##              superfícies bem formadas que se tocam numa aresta: inofensivo).
## Só buraco e embolada viram aviso.

## Metas de triângulos por modelo, as mesmas da redução do PR 41.
const META_CULTURA := 3000
const META_OBJETO := 5000
## Duas posições a menos de 0,01 mm (na unidade do arquivo) são o mesmo ponto.
const PRECISAO_DA_SOLDA := 100000.0
## Pedaço solto com menos triângulos que isto é pequeno: "farelo" (lixo do
## gerador) se for aberto, detalhe solto se for fechado.
const FARELO := 20
## Pedaço com mais arestas de borda que 6% dos triângulos é aberto de propósito.
## É a mesma régua de tools/modelos/consertar_malha.py.
const ABERTO := 0.06


## Analisa uma superfície. `com_arestas` devolve também as listas de arestas
## (pares de índices em `vertices`) para desenhar o arame.
static func superficie(malha: Mesh, indice: int, com_arestas: bool = false) -> Dictionary:
	var arrays := malha.surface_get_arrays(indice)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if indices.is_empty():
		indices.resize(vertices.size())
		for i in vertices.size():
			indices[i] = i
	var normais = arrays[Mesh.ARRAY_NORMAL]
	var cores = arrays[Mesh.ARRAY_COLOR]
	var uvs = arrays[Mesh.ARRAY_TEX_UV]
	var uvs2 = arrays[Mesh.ARRAY_TEX_UV2]
	var ossos = arrays[Mesh.ARRAY_BONES]

	# Solda pela posição.
	var id_da_posicao := {}
	var soldado := PackedInt32Array()
	soldado.resize(vertices.size())
	for i in vertices.size():
		var p := vertices[i] * PRECISAO_DA_SOLDA
		var chave := Vector3i(roundi(p.x), roundi(p.y), roundi(p.z))
		if not id_da_posicao.has(chave):
			id_da_posicao[chave] = id_da_posicao.size()
		soldado[i] = id_da_posicao[chave]
	var unicos := id_da_posicao.size()

	# Arestas, degenerados e pedaços soltos (união e busca nos soldados).
	var uso_da_aresta := {}
	# Sentido em que cada face percorre a aresta: +1 do menor para o maior
	# índice, -1 ao contrário. Em superfície bem formada, soma zero.
	var saldo_da_aresta := {}
	var exemplo_da_aresta := {}
	var degenerados := 0
	# Array comum (passa por referência para _achar e _unir).
	var pai: Array[int] = []
	pai.resize(unicos)
	for i in unicos:
		pai[i] = i
	var triangulos := indices.size() / 3
	for t in triangulos:
		var a := indices[t * 3]
		var b := indices[t * 3 + 1]
		var c := indices[t * 3 + 2]
		var sa := soldado[a]
		var sb := soldado[b]
		var sc := soldado[c]
		var area := (vertices[b] - vertices[a]).cross(vertices[c] - vertices[a]).length()
		if sa == sb or sb == sc or sa == sc or area < 1e-12:
			degenerados += 1
		for par in [[sa, sb, a, b], [sb, sc, b, c], [sc, sa, c, a]]:
			var x: int = par[0]
			var y: int = par[1]
			if x == y:
				continue
			var chave: int = mini(x, y) * unicos + maxi(x, y)
			uso_da_aresta[chave] = int(uso_da_aresta.get(chave, 0)) + 1
			saldo_da_aresta[chave] = int(saldo_da_aresta.get(chave, 0)) + (1 if x < y else -1)
			if com_arestas and not exemplo_da_aresta.has(chave):
				exemplo_da_aresta[chave] = Vector2i(par[2], par[3])
		_unir(pai, sa, sb)
		_unir(pai, sb, sc)

	# Tamanho de cada pedaço solto, em triângulos, e quanta borda ele tem.
	var por_pedaco := {}
	for t in triangulos:
		var raiz := _achar(pai, soldado[indices[t * 3]])
		por_pedaco[raiz] = int(por_pedaco.get(raiz, 0)) + 1
	var borda_do_pedaco := {}
	for chave in uso_da_aresta:
		if int(uso_da_aresta[chave]) == 1:
			var raiz := _achar(pai, int(chave) / unicos)
			borda_do_pedaco[raiz] = int(borda_do_pedaco.get(raiz, 0)) + 1
	# Pedaço pequeno e aberto é farelo (resto do gerador). Pequeno e fechado
	# costuma ser detalhe de verdade: bico, prego, pedrinha.
	var farelos := 0
	var detalhes := 0
	for raiz in por_pedaco:
		if int(por_pedaco[raiz]) < FARELO:
			if int(borda_do_pedaco.get(raiz, 0)) > 0:
				farelos += 1
			else:
				detalhes += 1

	var buraco := 0
	var beirada := 0
	var embolada := 0
	var encosto := 0
	var linhas_normais := PackedInt32Array()
	var linhas_borda := PackedInt32Array()
	var linhas_beirada := PackedInt32Array()
	var linhas_estranhas := PackedInt32Array()
	var linhas_encosto := PackedInt32Array()
	for chave in uso_da_aresta:
		var usos: int = uso_da_aresta[chave]
		var destino := linhas_normais
		if usos == 1:
			var raiz := _achar(pai, int(chave) / unicos)
			if float(borda_do_pedaco[raiz]) > ABERTO * float(por_pedaco[raiz]):
				beirada += 1
				destino = linhas_beirada
			else:
				buraco += 1
				destino = linhas_borda
		elif usos > 2:
			if usos % 2 == 0 and int(saldo_da_aresta[chave]) == 0:
				encosto += 1
				destino = linhas_encosto
			else:
				embolada += 1
				destino = linhas_estranhas
		if com_arestas:
			var par: Vector2i = exemplo_da_aresta[chave]
			destino.append(par.x)
			destino.append(par.y)

	var resultado := {
		"vertices": vertices.size(),
		"vertices_unicos": unicos,
		"triangulos": triangulos,
		"arestas": uso_da_aresta.size(),
		"arestas_de_borda": buraco + beirada,
		"arestas_de_buraco": buraco,
		"arestas_de_beirada": beirada,
		"arestas_nao_manifold": embolada + encosto,
		"arestas_emboladas": embolada,
		"arestas_de_encosto": encosto,
		"degenerados": degenerados,
		"pedacos": por_pedaco.size(),
		"farelos": farelos,
		"detalhes_soltos": detalhes,
		"tem_normais": normais != null and (normais as PackedVector3Array).size() > 0,
		"tem_cor": cores != null and (cores as PackedColorArray).size() > 0,
		"tem_uv": uvs != null and (uvs as PackedVector2Array).size() > 0,
		"tem_uv2": uvs2 != null and (uvs2 as PackedVector2Array).size() > 0,
		"tem_ossos": ossos != null and ossos.size() > 0,
	}
	if com_arestas:
		resultado["posicoes"] = vertices
		resultado["normais"] = normais if normais != null else PackedVector3Array()
		resultado["linhas_normais"] = linhas_normais
		resultado["linhas_borda"] = linhas_borda
		resultado["linhas_beirada"] = linhas_beirada
		resultado["linhas_estranhas"] = linhas_estranhas
		resultado["linhas_encosto"] = linhas_encosto
	return resultado


## Soma as superfícies de todas as malhas de uma cena instanciada.
static func modelo(raiz: Node) -> Dictionary:
	var total := {
		"malhas": 0, "superficies": 0, "vertices": 0, "vertices_unicos": 0,
		"triangulos": 0, "arestas_de_borda": 0, "arestas_nao_manifold": 0,
		"arestas_de_buraco": 0, "arestas_de_beirada": 0, "arestas_emboladas": 0, "arestas_de_encosto": 0,
		"degenerados": 0, "pedacos": 0, "farelos": 0, "detalhes_soltos": 0,
		"tem_cor": false, "tem_uv": false, "tem_uv2": false, "tem_normais": false,
		"materiais": [], "texturas": [], "ossos": 0, "animacoes": [],
	}
	for no in nos_de_malha(raiz):
		var malha := no.mesh
		total["malhas"] += 1
		for s in malha.get_surface_count():
			var dados := superficie(malha, s)
			total["superficies"] += 1
			for campo in ["vertices", "vertices_unicos", "triangulos", "arestas_de_borda",
					"arestas_nao_manifold", "arestas_de_buraco", "arestas_de_beirada",
					"arestas_emboladas", "arestas_de_encosto", "degenerados", "pedacos", "farelos",
					"detalhes_soltos"]:
				total[campo] += int(dados[campo])
			for campo in ["tem_cor", "tem_uv", "tem_uv2", "tem_normais"]:
				total[campo] = total[campo] or dados[campo]
			var material := no.get_active_material(s)
			var nome_material := "(sem material)"
			if material != null:
				nome_material = material.resource_name if material.resource_name != "" else material.get_class()
				if nome_material.length() > 24:
					nome_material = nome_material.left(22) + "…"
				var textura: Texture2D = null
				if material is BaseMaterial3D:
					textura = (material as BaseMaterial3D).albedo_texture
				if textura != null:
					var descricao := "%d x %d" % [textura.get_width(), textura.get_height()]
					if not (total["texturas"] as Array).has(descricao):
						(total["texturas"] as Array).append(descricao)
			if not (total["materiais"] as Array).has(nome_material):
				(total["materiais"] as Array).append(nome_material)
	for esqueleto in raiz.find_children("*", "Skeleton3D", true, false):
		total["ossos"] += (esqueleto as Skeleton3D).get_bone_count()
	for tocador in raiz.find_children("*", "AnimationPlayer", true, false):
		for nome in (tocador as AnimationPlayer).get_animation_list():
			if nome != "RESET":
				(total["animacoes"] as Array).append(nome)
	return total


## O que aparece na malha e não é defeito: beirada de peça aberta e encosto.
static func observacoes(dados: Dictionary) -> PackedStringArray:
	var lista := PackedStringArray()
	if int(dados["arestas_de_beirada"]) > 0:
		lista.append("%d arestas de beirada (peça aberta de propósito: folha, palha, pano)" % dados["arestas_de_beirada"])
	if int(dados["arestas_de_encosto"]) > 0:
		lista.append("%d arestas de encosto (duas superfícies que se tocam)" % dados["arestas_de_encosto"])
	if int(dados.get("detalhes_soltos", 0)) > 0:
		lista.append("%d pedaços soltos pequenos e fechados (detalhe como bico ou prego)" % dados["detalhes_soltos"])
	return lista


## Avisos legíveis para o painel. `meta` 0 = sem meta de triângulos.
static func avisos(dados: Dictionary, meta: int) -> PackedStringArray:
	var lista := PackedStringArray()
	if meta > 0 and int(dados["triangulos"]) > meta:
		lista.append("%d triângulos, acima da meta de %d" % [dados["triangulos"], meta])
	if int(dados["arestas_de_buraco"]) > 0:
		lista.append("%d arestas de buraco (borda em peça fechada)" % dados["arestas_de_buraco"])
	if int(dados["arestas_emboladas"]) > 0:
		lista.append("%d arestas emboladas (3+ faces grudadas)" % dados["arestas_emboladas"])
	if int(dados["degenerados"]) > 0:
		lista.append("%d triângulos degenerados (área zero)" % dados["degenerados"])
	if int(dados["farelos"]) > 0:
		lista.append("%d pedaços soltos pequenos e abertos (farelo, menos de %d triângulos)" % [dados["farelos"], FARELO])
	if not dados["tem_uv"]:
		lista.append("sem UV (a textura não tem onde cair)")
	if not dados["tem_normais"]:
		lista.append("sem normais")
	return lista


static func nos_de_malha(raiz: Node) -> Array[MeshInstance3D]:
	var lista: Array[MeshInstance3D] = []
	if raiz is MeshInstance3D and (raiz as MeshInstance3D).mesh != null:
		lista.append(raiz as MeshInstance3D)
	for filho in raiz.get_children():
		lista.append_array(nos_de_malha(filho))
	return lista


static func _achar(pai: Array[int], i: int) -> int:
	while pai[i] != i:
		pai[i] = pai[pai[i]]
		i = pai[i]
	return i


static func _unir(pai: Array[int], a: int, b: int) -> void:
	var ra := _achar(pai, a)
	var rb := _achar(pai, b)
	if ra != rb:
		pai[ra] = rb
