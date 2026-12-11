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
## é o formato que o motor pede. De perto nada muda (ver GRADES).

## Cada versão: o lado do cubinho (fração da maior medida da malha) e a
## altura máxima, em pontos da tela, que a planta pode ter para a versão
## entrar no nível alto de qualidade. O estrago da redução depende do tamanho
## do cubinho perto do tamanho da planta, então as versões grossas só entram
## com a planta bem pequena na tela. (Entrando cedo demais, a meio zoom a
## planta aparecia amassada e com a textura trocada.)
const GRADES := [[0.035, 48.0], [0.06, 36.0], [0.1, 28.0], [0.17, 20.0], [0.3, 12.0], [0.5, 7.0]]
## Uma versão só vale se tiver no máximo esta fração da anterior.
const GANHO_MINIMO := 0.75
## Os canais e marcas de formato que a refação preserva (0xFF << 35 é a
## versão do formato, que o motor grava em toda superfície).
const FORMATO_CONHECIDO := Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT \
		| Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_TEX_UV2 | Mesh.ARRAY_FORMAT_INDEX \
		| Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES | (0xFF << 35)


func _post_import(cena: Node) -> Object:
	_tratar(cena)
	return cena


func _tratar(no: Node) -> void:
	if no is MeshInstance3D:
		var instancia := no as MeshInstance3D
		var malha := instancia.mesh as ArrayMesh
		if malha != null and instancia.skin == null and malha.get_blend_shape_count() == 0:
			# A cor média da planta, para a peça que a representa de bem longe.
			var cor: Variant = cor_media(malha)
			if cor != null:
				instancia.set_meta("cor_de_longe", cor)
			instancia.mesh = refazer(malha)
	for filho in no.get_children():
		_tratar(filho)


## Média da cor da textura nos pontos em que os vértices a usam (já com a
## saturação e o ganho de planta_toon), ou null se a malha não tem textura.
static func cor_media(malha: ArrayMesh) -> Variant:
	var soma := Vector3.ZERO
	var quantos := 0
	for s in malha.get_surface_count():
		var material := malha.surface_get_material(s) as BaseMaterial3D
		if material == null or material.albedo_texture == null:
			continue
		var imagem := material.albedo_texture.get_image()
		if imagem == null:
			continue
		if imagem.is_compressed():
			imagem.decompress()
		var uvs: Variant = malha.surface_get_arrays(s)[Mesh.ARRAY_TEX_UV]
		if uvs == null:
			continue
		var tamanho := imagem.get_size()
		for uv: Vector2 in uvs:
			var ponto := imagem.get_pixel(clampi(int(fposmod(uv.x, 1.0) * tamanho.x), 0, tamanho.x - 1), clampi(int(fposmod(uv.y, 1.0) * tamanho.y), 0, tamanho.y - 1))
			soma += Vector3(ponto.r, ponto.g, ponto.b)
			quantos += 1
	if quantos == 0:
		return null
	var media := soma / float(quantos)
	var cor := Color(media.x, media.y, media.z)
	var cinza := cor.get_luminance()
	return Color(
		clampf(lerpf(cinza, cor.r, 1.3) * 1.05, 0.0, 1.0),
		clampf(lerpf(cinza, cor.g, 1.3) * 1.05, 0.0, 1.0),
		clampf(lerpf(cinza, cor.b, 1.3) * 1.05, 0.0, 1.0))


## Devolve uma malha igual, com as versões de longe acrescentadas.
static func refazer(malha: ArrayMesh) -> ArrayMesh:
	# Formato que este script não conhece (canais personalizados, oito pesos
	# por vértice, malha sem índices...): a malha fica como o motor a fez,
	# em vez de ser refeita perdendo alguma coisa.
	for s in malha.get_surface_count():
		if malha.surface_get_format(s) & ~FORMATO_CONHECIDO != 0:
			return malha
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
			versoes = _versoes(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_INDEX], _versoes_do_motor(malha, s), maior, true)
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
static func _versoes(vertices: PackedVector3Array, indices: PackedInt32Array, do_motor: Array, maior: float, por_ilha: bool = false) -> Dictionary:
	var ilhas := ilhas_de(vertices.size(), indices) if por_ilha else PackedInt32Array()
	var candidatas: Array = do_motor.duplicate()
	for grade: Array in GRADES:
		# O motor troca quando o erro declarado fica menor que um ponto da
		# tela (vezes o limiar do nível de qualidade).
		candidatas.append([maior / float(grade[1]), agrupar(vertices, indices, maior * float(grade[0]), ilhas)])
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
## repetidos. Com `ilhas` (ver `ilhas_de`), o vértice só se junta com os da
## mesma ilha de textura: um triângulo com pontas em ilhas diferentes pintaria
## o que há entre elas no desenho da textura (o morango virava uma mancha
## marrom).
static func agrupar(vertices: PackedVector3Array, indices: PackedInt32Array, cubinho: float, ilhas: PackedInt32Array = PackedInt32Array()) -> PackedInt32Array:
	var chaves: Array = []
	chaves.resize(vertices.size())
	var somas := {}
	var com_ilhas := ilhas.size() == vertices.size()
	for i in vertices.size():
		var p := vertices[i] / cubinho
		var chave := Vector4i(int(floor(p.x)), int(floor(p.y)), int(floor(p.z)), ilhas[i] if com_ilhas else 0)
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
		var chave: Vector4i = chaves[i]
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
		var marca := Vector3i(ordem[0], ordem[1], ordem[2])
		if vistos.has(marca):
			continue
		vistos[marca] = true
		saida.append(a)
		saida.append(b)
		saida.append(c)
	return saida


## O número da ilha de cada vértice: vértices ligados por triângulos estão na
## mesma ilha. O motor separa os vértices nas costuras da textura, então cada
## ilha é um pedaço contínuo do desenho da textura.
static func ilhas_de(quantos: int, indices: PackedInt32Array) -> PackedInt32Array:
	var pai := PackedInt32Array()
	pai.resize(quantos)
	for i in quantos:
		pai[i] = i
	for t in range(0, indices.size() - 2, 3):
		for par: Array in [[indices[t], indices[t + 1]], [indices[t + 1], indices[t + 2]]]:
			var x: int = par[0]
			while pai[x] != x:
				pai[x] = pai[pai[x]]
				x = pai[x]
			var y: int = par[1]
			while pai[y] != y:
				pai[y] = pai[pai[y]]
				y = pai[y]
			if x != y:
				pai[y] = x
	for i in quantos:
		var x := i
		while pai[x] != x:
			x = pai[x]
		pai[i] = x
	return pai
