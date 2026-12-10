extends SceneTree
## Folha de fotos de um modelo antes e depois de um conserto, lado a lado.
##
## Lê os dois GLBs direto do disco (não precisa importar), então serve para
## conferir o resultado de tools/modelos/consertar_malha.py antes de trocar o
## arquivo do jogo.
##
## Linhas da folha: antes com textura, depois com textura, antes em
## diagnóstico, depois em diagnóstico. No diagnóstico as faces de trás saem em
## rosa, as arestas de borda em vermelho e as arestas com 3+ faces em amarelo,
## por cima de tudo. Colunas: 6 voltas, de cima e de baixo.
##
## Com `--focos=<json>` (lista de {centro:[x,y,z], normal:[x,y,z], raio, rotulo})
## faz uma segunda folha com cada ponto de perto, visto de fora, nas mesmas
## quatro linhas.
##
## Uso (precisa de janela; na nuvem, com xvfb-run):
##   godot --path . -s tools/modelos/fotos_antes_depois.gd -- \
##       --antes=<a.glb> --depois=<b.glb> --saida=<folha.png> [--focos=<f.json>]

const LADO := 384
const SHADER_DIAGNOSTICO: Shader = preload("res://game/testes/laboratorio/lab_diagnostico.gdshader")
const SHADER_LINHAS: Shader = preload("res://game/testes/laboratorio/lab_linhas_atraves.gdshader")

var _antes := ""
var _depois := ""
var _saida := "/tmp/folha.png"
var _focos := ""
var _vp: SubViewport
var _camera: Camera3D


func _initialize() -> void:
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--antes="):
			_antes = argumento.trim_prefix("--antes=")
		elif argumento.begins_with("--depois="):
			_depois = argumento.trim_prefix("--depois=")
		elif argumento.begins_with("--saida="):
			_saida = argumento.trim_prefix("--saida=")
		elif argumento.begins_with("--focos="):
			_focos = argumento.trim_prefix("--focos=")
	_rodar.call_deferred()


func _carregar(caminho: String) -> Node3D:
	var documento := GLTFDocument.new()
	var estado := GLTFState.new()
	if documento.append_from_file(caminho, estado) != OK:
		push_error("Não consegui ler %s" % caminho)
		return Node3D.new()
	return documento.generate_scene(estado) as Node3D


func _montar_palco() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(LADO, LADO)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(_vp)
	var mundo := WorldEnvironment.new()
	var ambiente := Environment.new()
	ambiente.background_mode = Environment.BG_COLOR
	ambiente.background_color = Color(0.82, 0.86, 0.9)
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.ambient_light_color = Color.WHITE
	ambiente.ambient_light_energy = 0.6
	mundo.environment = ambiente
	_vp.add_child(mundo)
	var luz := DirectionalLight3D.new()
	luz.rotation_degrees = Vector3(-50, 35, 0)
	_vp.add_child(luz)
	_camera = Camera3D.new()
	_camera.fov = 35.0
	_vp.add_child(_camera)
	_camera.current = true


func _diagnostico(modelo: Node3D, ligar: bool) -> void:
	for no in AnaliseDeMalha.nos_de_malha(modelo):
		if no.name.begins_with("Lab"):
			continue
		if not ligar:
			no.material_override = null
			for filho in no.get_children():
				if filho.name.begins_with("Lab"):
					filho.visible = false
			continue
		var material := ShaderMaterial.new()
		material.shader = SHADER_DIAGNOSTICO
		material.set_shader_parameter("modo", 5)
		material.set_shader_parameter("marcar_costas", true)
		var original := no.mesh.surface_get_material(0)
		if original is BaseMaterial3D:
			material.set_shader_parameter("textura", (original as BaseMaterial3D).albedo_texture)
		no.material_override = material
		var linhas := no.get_node_or_null("LabBordas") as MeshInstance3D
		if linhas == null:
			linhas = MeshInstance3D.new()
			linhas.name = "LabBordas"
			var pontos := PackedVector3Array()
			var cores := PackedColorArray()
			for s in no.mesh.get_surface_count():
				var dados := AnaliseDeMalha.superficie(no.mesh, s, true)
				var posicoes: PackedVector3Array = dados["posicoes"]
				for grupo in [["linhas_estranhas", Color(1, 0.85, 0)], ["linhas_borda", Color(1, 0.05, 0.05)]]:
					var indices: PackedInt32Array = dados[grupo[0]]
					for k in indices.size():
						pontos.append(posicoes[indices[k]])
						cores.append(grupo[1])
			if not pontos.is_empty():
				var arrays := []
				arrays.resize(Mesh.ARRAY_MAX)
				arrays[Mesh.ARRAY_VERTEX] = pontos
				arrays[Mesh.ARRAY_COLOR] = cores
				var malha := ArrayMesh.new()
				malha.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
				linhas.mesh = malha
			var material_linhas := ShaderMaterial.new()
			material_linhas.shader = SHADER_LINHAS
			linhas.material_override = material_linhas
			no.add_child(linhas)
		linhas.visible = true


func _caixa(modelo: Node3D) -> AABB:
	var caixa := AABB()
	var primeira := true
	for no in AnaliseDeMalha.nos_de_malha(modelo):
		if no.name.begins_with("Lab"):
			continue
		var b: AABB = no.global_transform * no.get_aabb()
		caixa = b if primeira else caixa.merge(b)
		primeira = false
	return caixa


func _foto(modelos: Array, mostrar: int, alvo: Vector3, direcao: Vector3, distancia: float) -> Image:
	for i in modelos.size():
		(modelos[i] as Node3D).visible = i == mostrar
	_camera.position = alvo + direcao.normalized() * distancia
	_camera.near = clampf(distancia * 0.01, 0.0005, 0.05)
	var cima := Vector3.UP if absf(direcao.normalized().y) < 0.95 else Vector3.FORWARD
	_camera.look_at(alvo, cima)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var imagem := _vp.get_texture().get_image()
	imagem.convert(Image.FORMAT_RGB8)
	return imagem


func _rodar() -> void:
	_montar_palco()
	var modelos := [_carregar(_antes), _carregar(_depois)]
	for modelo in modelos:
		_vp.add_child(modelo)
	await process_frame
	var caixa := _caixa(modelos[0]).merge(_caixa(modelos[1]))
	var centro := caixa.get_center()
	var raio := caixa.size.length() * 0.5
	var distancia := raio / tan(deg_to_rad(_camera.fov * 0.5)) * 1.02
	var direcoes: Array[Vector3] = []
	for angulo in [0, 60, 120, 180, 240, 300]:
		var r := deg_to_rad(float(angulo))
		direcoes.append(Vector3(sin(r), 0.42 if angulo % 120 == 0 else 0.05, cos(r)))
	direcoes.append(Vector3(0.05, 1.0, 0.05))
	direcoes.append(Vector3(0.05, -1.0, 0.05))

	var folha := Image.create(LADO * direcoes.size(), LADO * 4, false, Image.FORMAT_RGB8)
	for linha in 4:
		var qual := linha % 2
		_diagnostico(modelos[0], linha >= 2)
		_diagnostico(modelos[1], linha >= 2)
		for coluna in direcoes.size():
			var imagem: Image = await _foto(modelos, qual, centro, direcoes[coluna], distancia)
			folha.blit_rect(imagem, Rect2i(0, 0, LADO, LADO), Vector2i(coluna * LADO, linha * LADO))
	folha.save_png(_saida)
	print("folha ", _saida)

	if _focos != "":
		var focos = JSON.parse_string(FileAccess.get_file_as_string(_focos))
		if focos is Array and not (focos as Array).is_empty():
			var colunas := mini((focos as Array).size(), 8)
			var linhas_de_focos := ceili(float((focos as Array).size()) / colunas)
			var perto := Image.create(LADO * colunas, LADO * 4 * linhas_de_focos, false, Image.FORMAT_RGB8)
			for i in (focos as Array).size():
				var foco: Dictionary = focos[i]
				var alvo := Vector3(foco["centro"][0], foco["centro"][1], foco["centro"][2])
				# Olha de fora para dentro: do centro do modelo para o ponto.
				var olhar := alvo - centro
				if olhar.length() < raio * 0.02:
					olhar = Vector3(foco["normal"][0], foco["normal"][1], foco["normal"][2])
				olhar = olhar.normalized()
				var lado := olhar.cross(Vector3.UP)
				if lado.length() < 0.1:
					lado = Vector3.RIGHT
				olhar = (olhar + lado.normalized() * 0.3).normalized()
				var longe := maxf(float(foco["raio"]) * 3.2, raio * 0.05) / tan(deg_to_rad(_camera.fov * 0.5))
				var x := (i % colunas) * LADO
				var y := (i / colunas) * LADO * 4
				# Antes e depois com textura, antes e depois em diagnóstico.
				for linha in 4:
					_diagnostico(modelos[0], linha >= 2)
					_diagnostico(modelos[1], linha >= 2)
					perto.blit_rect(await _foto(modelos, linha % 2, alvo, olhar, longe), Rect2i(0, 0, LADO, LADO), Vector2i(x, y + linha * LADO))
			perto.save_png(_saida.get_basename() + "_de_perto.png")
			print("de perto ", _saida.get_basename() + "_de_perto.png")
	quit()
