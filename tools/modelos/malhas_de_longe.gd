@tool
extends EditorScenePostImport
## Roda na importação de cada GLB de cultura (ver `import_script/path` no
## arquivo .import) e acrescenta à malha versões bem leves para a câmera
## afastada.
##
## O motor já cria versões simplificadas sozinho, mas em planta de folha fina
## ele trava cedo: o trigo maduro parava em 1.902 triângulos por pé, e uma
## fazenda cheia de trigo desenhava dezenas de milhões de triângulos por
## quadro. Aqui a redução é por grade: os vértices que caem no mesmo cubinho
## viram um só (o mais perto do meio do cubinho) e os triângulos que somem
## saem da lista. Nenhum vértice é criado, só a lista de triângulos muda, que
## é o formato que o motor pede. De perto nada muda: cada versão só entra
## quando o cubinho dela fica menor que um ponto da tela.

## Lado do cubinho de cada versão, como fração da maior medida da malha.
const GRADES := [0.035, 0.06, 0.1, 0.17, 0.3, 0.5]
## Uma versão só vale se tiver no máximo esta fração da anterior.
const GANHO_MINIMO := 0.75
## O erro que a versão declara ao motor, como fração do lado do cubinho.
const ERRO_POR_CUBINHO := 0.2


func _post_import(cena: Node) -> Object:
	_tratar(cena)
	return cena


func _tratar(no: Node) -> void:
	if no is MeshInstance3D:
		var instancia := no as MeshInstance3D
		var malha := instancia.mesh as ArrayMesh
		if malha != null and instancia.skin == null and malha.get_blend_shape_count() == 0:
			instancia.mesh = refazer(malha)
	for filho in no.get_children():
		_tratar(filho)


## Devolve uma malha igual, com as versões de longe acrescentadas.
static func refazer(malha: ArrayMesh) -> ArrayMesh:
	var nova := ArrayMesh.new()
	var sombra := ArrayMesh.new()
	var maior := malha.get_aabb().get_longest_axis_size()
	for s in malha.get_surface_count():
		var tipo := malha.surface_get_primitive_type(s)
		var arrays := malha.surface_get_arrays(s)
		var formato := malha.surface_get_format(s)
		var com_versoes: bool = tipo == Mesh.PRIMITIVE_TRIANGLES and arrays[Mesh.ARRAY_INDEX] != null and maior > 0.0
		var versoes := {}
		if com_versoes:
			versoes = _versoes(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_INDEX], _versoes_do_motor(malha, s), maior)
		nova.add_surface_from_arrays(tipo, arrays, [], versoes, formato & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		nova.surface_set_material(s, malha.surface_get_material(s))
		nova.surface_set_name(s, malha.surface_get_name(s))
		if com_versoes:
			# A malha da sombra só tem posições, com os vértices iguais
			# soldados. É feita daqui (a do motor não devolve os vértices
			# quando a malha é comprimida).
			var so_posicoes := _soldar(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_INDEX])
			sombra.add_surface_from_arrays(tipo, so_posicoes, [], _versoes(so_posicoes[Mesh.ARRAY_VERTEX], so_posicoes[Mesh.ARRAY_INDEX], [], maior))
	if sombra.get_surface_count() == malha.get_surface_count():
		nova.shadow_mesh = sombra
	else:
		nova.shadow_mesh = malha.shadow_mesh
	nova.resource_name = malha.resource_name
	return nova


static func _soldar(vertices: PackedVector3Array, indices: PackedInt32Array) -> Array:
	var novo_de := {}
	var pontos := PackedVector3Array()
	var lista := PackedInt32Array()
	lista.resize(indices.size())
	for i in indices.size():
		var ponto := vertices[indices[i]]
		if not novo_de.has(ponto):
			novo_de[ponto] = pontos.size()
			pontos.append(ponto)
		lista[i] = novo_de[ponto]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pontos
	arrays[Mesh.ARRAY_INDEX] = lista
	return arrays


static func _versoes_do_motor(malha: ArrayMesh, s: int) -> Array:
	var saida: Array = []
	var muitos := malha.surface_get_array_len(s) > 65536
	var dados := RenderingServer.mesh_get_surface(malha.get_rid(), s)
	for versao: Dictionary in dados.get("lods", []):
		var bytes: PackedByteArray = versao["index_data"]
		var lista := PackedInt32Array()
		if muitos:
			lista = bytes.to_int32_array()
		else:
			lista.resize(bytes.size() / 2)
			for i in lista.size():
				lista[i] = bytes.decode_u16(i * 2)
		saida.append([float(versao["edge_length"]), lista])
	return saida


## Junta as versões que o motor criou com as de grade e fica só com as que
## valem a pena: erro crescente e cada uma bem menor que a anterior.
static func _versoes(vertices: PackedVector3Array, indices: PackedInt32Array, do_motor: Array, maior: float) -> Dictionary:
	var candidatas: Array = do_motor.duplicate()
	for fracao: float in GRADES:
		var cubinho := maior * fracao
		candidatas.append([cubinho * ERRO_POR_CUBINHO, agrupar(vertices, indices, cubinho)])
	candidatas.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var versoes := {}
	var anterior := indices.size()
	for candidata: Array in candidatas:
		var lista: PackedInt32Array = candidata[1]
		if lista.size() < 3 or float(lista.size()) > float(anterior) * GANHO_MINIMO:
			continue
		versoes[candidata[0]] = lista
		anterior = lista.size()
	return versoes


## Redução por grade: devolve a lista de triângulos com cada vértice trocado
## pelo representante do cubinho dele, sem os triângulos que sumiram nem os
## repetidos.
static func agrupar(vertices: PackedVector3Array, indices: PackedInt32Array, cubinho: float) -> PackedInt32Array:
	var chaves := PackedInt64Array()
	chaves.resize(vertices.size())
	var somas := {}
	for i in vertices.size():
		var p := vertices[i] / cubinho
		var chave := (int(floor(p.x)) + 524288) | ((int(floor(p.y)) + 524288) << 20) | ((int(floor(p.z)) + 524288) << 40)
		chaves[i] = chave
		if somas.has(chave):
			var soma: Array = somas[chave]
			soma[0] += vertices[i]
			soma[1] += 1
		else:
			somas[chave] = [vertices[i], 1]
	var representante := {}
	var distancia := {}
	for i in vertices.size():
		var chave := chaves[i]
		var soma: Array = somas[chave]
		var d := vertices[i].distance_squared_to(soma[0] / float(soma[1]))
		if not representante.has(chave) or d < float(distancia[chave]):
			representante[chave] = i
			distancia[chave] = d
	var saida := PackedInt32Array()
	var vistos := {}
	for t in range(0, indices.size() - 2, 3):
		var a: int = representante[chaves[indices[t]]]
		var b: int = representante[chaves[indices[t + 1]]]
		var c: int = representante[chaves[indices[t + 2]]]
		if a == b or b == c or a == c:
			continue
		var ordem := [a, b, c]
		ordem.sort()
		var marca: int = ordem[0] | (ordem[1] << 21) | (ordem[2] << 42)
		if vistos.has(marca):
			continue
		vistos[marca] = true
		saida.append(a)
		saida.append(b)
		saida.append(c)
	return saida
