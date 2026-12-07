extends SceneTree
## Confere se o celeiro cabe nas casas que ocupa, em todos os níveis do
## depósito: a caixa do modelo, vista de cima, não pode passar do retângulo
## de 2 x 2 casas (nem ficar muito menor que ele).
##
## Uso, depois de importar o projeto uma vez:
##   godot --headless --path . -s tests/cena_celeiro.gd
## Com `-- --fotos=<pasta>` (e sem --headless) salva, para cada nível, uma
## foto de cima e uma na câmera do jogo, com as casas vizinhas marcadas.
## Sai com código 1 se alguma verificação falhar.

const TAMANHO_DA_CASA := 2.0
## Quanto o modelo pode ficar aquém do terreno, em metros por lado, antes de
## parecer que não usa as casas que ocupa.
const FOLGA_MAXIMA := 0.6

var _total := 0
var _falhas := 0
var _fotos := ""


func _init() -> void:
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--fotos="):
			_fotos = argumento.trim_prefix("--fotos=")
	_rodar()


func _conferir(condicao: bool, descricao: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		printerr("FALHOU: %s" % descricao)


func _rodar() -> void:
	await process_frame
	var config: Dictionary = (Regras.jogo().get("economia", {}) as Dictionary).get("deposito", {})
	var tamanho: Array = config.get("tamanho", [2, 2])
	var casas := Vector2i(int(tamanho[0]), int(tamanho[1]))
	var lado := Vector2(casas) * TAMANHO_DA_CASA
	var niveis: int = (config.get("niveis", []) as Array).size()
	_conferir(niveis >= 1, "o depósito tem níveis")

	var mundo := Node3D.new()
	root.add_child(mundo)
	if _fotos != "":
		_montar_cenario(mundo, casas)

	var celeiro := Celeiro.new(lado)
	mundo.add_child(celeiro)
	var ultimo_modelo := -1
	for nivel in range(1, niveis + 1):
		celeiro.definir_nivel(nivel)
		await process_frame
		var caixa := _caixa_no_mundo(celeiro)
		var metade := lado * 0.5
		var tol := 0.001
		var dentro := caixa.position.x >= -metade.x - tol and caixa.end.x <= metade.x + tol \
			and caixa.position.z >= -metade.y - tol and caixa.end.z <= metade.y + tol
		print("nível %d: x %.2f..%.2f  z %.2f..%.2f  altura %.2f (terreno ±%.2f)" % [
			nivel, caixa.position.x, caixa.end.x, caixa.position.z, caixa.end.z, caixa.size.y, metade.x])
		_conferir(dentro, "nível %d: o celeiro não passa das %d x %d casas" % [nivel, casas.x, casas.y])
		var usa_x := caixa.size.x >= lado.x - 2.0 * FOLGA_MAXIMA
		var usa_z := caixa.size.z >= lado.y - 2.0 * FOLGA_MAXIMA
		_conferir(usa_x or usa_z, "nível %d: o celeiro usa as casas que ocupa" % nivel)
		_conferir(absf(celeiro.altura() - caixa.size.y) < 0.05, "nível %d: altura() bate com o modelo" % nivel)
		var modelo := Celeiro._modelo_do_nivel(nivel)
		if _fotos != "" and modelo != ultimo_modelo:
			await _fotografar(mundo, nivel, lado)
		ultimo_modelo = modelo

	mundo.queue_free()
	if _fotos != "":
		await _fotos_no_quintal()

	print("cena_celeiro: %d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)


## Caixa (no mundo) de todas as malhas do celeiro.
func _caixa_no_mundo(no: Node3D) -> AABB:
	var caixa := AABB()
	var primeiro := true
	for malha in no.find_children("*", "MeshInstance3D", true, false):
		var m := malha as MeshInstance3D
		var transformacao := m.global_transform
		for superficie in m.mesh.get_surface_count():
			var vertices: PackedVector3Array = m.mesh.surface_get_arrays(superficie)[Mesh.ARRAY_VERTEX]
			for vertice in vertices:
				var ponto := transformacao * vertice
				if primeiro:
					caixa = AABB(ponto, Vector3.ZERO)
					primeiro = false
				else:
					caixa = caixa.expand(ponto)
	return caixa


## Chão quadriculado, com as casas do celeiro em bege e as vizinhas em verde,
## para ver se o prédio invade as vizinhas.
func _montar_cenario(mundo: Node3D, casas: Vector2i) -> void:
	var luz := DirectionalLight3D.new()
	luz.rotation_degrees = Vector3(-55, -35, 0)
	luz.shadow_enabled = true
	mundo.add_child(luz)
	var ambiente := WorldEnvironment.new()
	ambiente.environment = Environment.new()
	ambiente.environment.background_mode = Environment.BG_COLOR
	ambiente.environment.background_color = Color(0.62, 0.78, 0.9)
	ambiente.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.environment.ambient_light_color = Color(0.45, 0.45, 0.45)
	mundo.add_child(ambiente)

	var inicio := -Vector2(casas) * 0.5 - Vector2(2, 2)
	for i in casas.x + 4:
		for j in casas.y + 4:
			var casa := Vector2i(int(inicio.x) + i, int(inicio.y) + j)
			var do_celeiro := casa.x >= -casas.x / 2 and casa.x < casas.x - casas.x / 2 \
				and casa.y >= -casas.y / 2 and casa.y < casas.y - casas.y / 2
			var placa := MeshInstance3D.new()
			var caixa := BoxMesh.new()
			caixa.size = Vector3(TAMANHO_DA_CASA - 0.06, 0.04, TAMANHO_DA_CASA - 0.06)
			placa.mesh = caixa
			var material := StandardMaterial3D.new()
			var par := (casa.x + casa.y) % 2 == 0
			if do_celeiro:
				material.albedo_color = Color(0.86, 0.74, 0.52) if par else Color(0.8, 0.68, 0.46)
			else:
				material.albedo_color = Color(0.42, 0.66, 0.3) if par else Color(0.36, 0.6, 0.26)
			placa.material_override = material
			placa.position = Vector3((casa.x + 0.5) * TAMANHO_DA_CASA, -0.02, (casa.y + 0.5) * TAMANHO_DA_CASA)
			mundo.add_child(placa)


func _fotografar(mundo: Node3D, nivel: int, lado: Vector2) -> void:
	var camera := Camera3D.new()
	mundo.add_child(camera)
	camera.current = true
	# De cima, ortogonal: mostra a pegada no chão sem perspectiva.
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = lado.x * 2.6
	camera.position = Vector3(0, 30, 0)
	camera.rotation_degrees = Vector3(-90, 0, 0)
	await _salvar("nivel-%d-de-cima" % nivel)
	# Na inclinação da câmera do jogo.
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 40.0
	camera.position = Vector3(9.5, 11.5, 13.0)
	camera.look_at(Vector3(0, 1.0, 0))
	await _salvar("nivel-%d-no-jogo" % nivel)
	camera.queue_free()


func _salvar(nome: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_fotos, nome])


## O celeiro no quintal de verdade, cercado de tiles com terra, em cada
## modelo (níveis 1, 2 e 4).
func _fotos_no_quintal() -> void:
	const SAVE := "user://teste_cena_celeiro.json"
	LocalSaveRepository.new(SAVE).apagar()
	var cena: Node = (load("res://game/testes/teste_inicio.tscn") as PackedScene).instantiate()
	cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE]))
	root.add_child(cena)
	await create_timer(1.0).timeout
	var fazenda: Farm = cena.get("_fazenda")
	var deposito := fazenda.retangulo_do_deposito()
	for x in range(deposito.position.x - 1, deposito.end.x + 1):
		for y in range(deposito.position.y - 1, deposito.end.y + 1):
			var casa := Vector2i(x, y)
			if not deposito.has_point(casa):
				cena.call("_pedir", "colocar_terra", casa)
	var limite := Time.get_ticks_msec() + 40000
	while cena.call("_ocupado") and Time.get_ticks_msec() < limite:
		await process_frame
	var celeiro: Celeiro = cena.get("_celeiro")
	for nivel in [1, 2, 4]:
		fazenda.nivel_do_deposito = nivel
		celeiro.definir_nivel(nivel)
		await create_timer(1.0).timeout
		await _salvar("quintal-nivel-%d" % nivel)
	cena.queue_free()
	LocalSaveRepository.new(SAVE).apagar()
