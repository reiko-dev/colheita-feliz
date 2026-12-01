extends Node3D
## Cena de teste do crescimento do milho.
##
## Monta tudo por código para ser fácil de ler e de mexer: chão contínuo com
## tiles conectados, luz de fim de tarde, câmera isométrica e um ciclo que se
## repete sozinho: planta, cresce pelas três fases, amadurece, colhe e replanta.
## O relógio soma o delta de cada quadro, então a gravação com --write-movie
## sai igual em qualquer máquina.

const CAMINHO_CULTURAS := "res://data/culturas.json"
const SHADER_CHAO: Shader = preload("res://shaders/solo_e_grama.gdshader")

const TAMANHO_TILE := 2.0
const PLANTAS_POR_LADO := 3
## Tiles comprados, em coordenadas da grade. O formato em L mostra a conexão.
const TILES: Array[Vector2i] = [
	Vector2i(0, 0), Vector2i(1, 0),
	Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1),
]
const TEXELS_POR_TILE := 2
const MARGEM_DA_MASCARA := 2

const ATRASO_POR_TILE := 2.2
const ESPERA_MADURA := 4.0
const ESPERA_VAZIA := 1.4

var _relogio := 0.0
var _cultura: Dictionary = {}
var _plantas: Array[CropPlant] = []
var _plantar_em: Array[float] = []
var _colher_em: Array[float] = []
var _rotulo: Label


func _ready() -> void:
	var culturas := _carregar_culturas()
	_cultura = culturas.get("milho", {})
	_montar_ambiente()
	_montar_chao()
	_montar_plantas()
	_montar_camera()
	_montar_hud()


func _process(delta: float) -> void:
	_relogio += delta
	for i in _plantas.size():
		var planta := _plantas[i]
		match planta.estado:
			CropPlant.Estado.VAZIA:
				if _relogio >= _plantar_em[i]:
					planta.plantar(_relogio)
			CropPlant.Estado.MADURA:
				if _colher_em[i] < 0.0:
					_colher_em[i] = _relogio + ESPERA_MADURA + _atraso_da_planta(i)
				elif _relogio >= _colher_em[i]:
					_colher_em[i] = -1.0
					planta.colher()
		planta.atualizar(_relogio, delta)
	_atualizar_hud()


func _ao_colher(planta: CropPlant) -> void:
	var i := _plantas.find(planta)
	if i >= 0:
		_plantar_em[i] = _relogio + ESPERA_VAZIA


func _carregar_culturas() -> Dictionary:
	var texto := FileAccess.get_file_as_string(CAMINHO_CULTURAS)
	var dados: Variant = JSON.parse_string(texto)
	if typeof(dados) != TYPE_DICTIONARY:
		push_error("Não consegui ler %s" % CAMINHO_CULTURAS)
		return {}
	return dados


func _montar_ambiente() -> void:
	var ambiente := Environment.new()
	ambiente.background_mode = Environment.BG_COLOR
	ambiente.background_color = Color(0.99, 0.86, 0.66)
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.ambient_light_color = Color(0.62, 0.68, 0.92)
	ambiente.ambient_light_energy = 0.5
	ambiente.tonemap_mode = Environment.TONE_MAPPER_FILMIC

	var mundo := WorldEnvironment.new()
	mundo.name = "Ambiente"
	mundo.environment = ambiente
	add_child(mundo)

	var sol := DirectionalLight3D.new()
	sol.name = "Sol"
	sol.light_color = Color(1.0, 0.92, 0.78)
	sol.light_energy = 1.15
	sol.shadow_enabled = true
	sol.shadow_bias = 0.06
	sol.shadow_normal_bias = 1.2
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sol.directional_shadow_max_distance = 40.0
	sol.rotation_degrees = Vector3(-42.0, -55.0, 0.0)
	add_child(sol)


func _limites_da_grade() -> Rect2i:
	var limites := Rect2i(TILES[0], Vector2i.ONE)
	for tile in TILES:
		limites = limites.expand(tile).expand(tile + Vector2i.ONE)
	return limites


func _montar_chao() -> void:
	var limites := _limites_da_grade()
	var canto := limites.position - Vector2i(MARGEM_DA_MASCARA, MARGEM_DA_MASCARA)
	var tiles_na_mascara := limites.size + Vector2i(MARGEM_DA_MASCARA, MARGEM_DA_MASCARA) * 2

	var imagem := Image.create_empty(
		tiles_na_mascara.x * TEXELS_POR_TILE,
		tiles_na_mascara.y * TEXELS_POR_TILE,
		false,
		Image.FORMAT_R8
	)
	imagem.fill(Color(0.0, 0.0, 0.0))
	for tile in TILES:
		var base := (tile - canto) * TEXELS_POR_TILE
		for dx in TEXELS_POR_TILE:
			for dy in TEXELS_POR_TILE:
				imagem.set_pixel(base.x + dx, base.y + dy, Color(1.0, 0.0, 0.0))

	var material := ShaderMaterial.new()
	material.shader = SHADER_CHAO
	material.set_shader_parameter("mascara_solo", ImageTexture.create_from_image(imagem))
	material.set_shader_parameter("origem_grade", Vector2(canto) * TAMANHO_TILE)
	material.set_shader_parameter("tamanho_grade", Vector2(tiles_na_mascara) * TAMANHO_TILE)
	var passo := TAMANHO_TILE / float(PLANTAS_POR_LADO)
	material.set_shader_parameter("passo_sulco", passo)
	material.set_shader_parameter("deslocamento_sulco", passo * 0.5)

	var plano := PlaneMesh.new()
	plano.size = Vector2(80.0, 80.0)

	var chao := MeshInstance3D.new()
	chao.name = "Chao"
	chao.mesh = plano
	chao.material_override = material
	chao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var centro := (Vector2(limites.position) + Vector2(limites.size) * 0.5) * TAMANHO_TILE
	chao.position = Vector3(centro.x, 0.0, centro.y)
	add_child(chao)


func _montar_plantas() -> void:
	if _cultura.is_empty():
		return
	var raiz := Node3D.new()
	raiz.name = "Plantas"
	add_child(raiz)

	var gerador := RandomNumberGenerator.new()
	gerador.seed = 20261201

	for indice_tile in TILES.size():
		var tile := TILES[indice_tile]
		for linha in PLANTAS_POR_LADO:
			for coluna in PLANTAS_POR_LADO:
				var planta := CropPlant.new()
				planta.name = "Milho_%d_%d_%d" % [indice_tile, linha, coluna]
				planta.position = Vector3(
					(tile.x + (coluna + 0.5) / float(PLANTAS_POR_LADO)) * TAMANHO_TILE
							+ gerador.randf_range(-0.05, 0.05),
					0.0,
					(tile.y + (linha + 0.5) / float(PLANTAS_POR_LADO)) * TAMANHO_TILE
				)
				planta.rotation.y = gerador.randf_range(0.0, TAU)
				planta.configurar(_cultura)
				planta.colhida.connect(_ao_colher)
				raiz.add_child(planta)

				_plantas.append(planta)
				_plantar_em.append(
					0.4 + indice_tile * ATRASO_POR_TILE
					+ (linha * PLANTAS_POR_LADO + coluna) * 0.07
				)
				_colher_em.append(-1.0)


func _atraso_da_planta(indice: int) -> float:
	return float(indice % (PLANTAS_POR_LADO * PLANTAS_POR_LADO)) * 0.07


func _montar_camera() -> void:
	var limites := _limites_da_grade()
	var centro := (Vector2(limites.position) + Vector2(limites.size) * 0.5) * TAMANHO_TILE
	var alvo := Vector3(centro.x, 0.45, centro.y)

	var inclinacao := deg_to_rad(50.0)
	var giro := deg_to_rad(45.0)
	var distancia := 12.5
	var direcao := Vector3(
		cos(inclinacao) * sin(giro),
		sin(inclinacao),
		cos(inclinacao) * cos(giro)
	)

	var camera := Camera3D.new()
	camera.name = "Camera"
	camera.fov = 30.0
	camera.near = 0.5
	camera.far = 120.0
	add_child(camera)
	camera.look_at_from_position(alvo + direcao * distancia, alvo, Vector3.UP)
	camera.make_current()


func _montar_hud() -> void:
	var camada := CanvasLayer.new()
	camada.name = "HUD"
	add_child(camada)

	_rotulo = Label.new()
	_rotulo.position = Vector2(24.0, 18.0)
	_rotulo.add_theme_font_size_override("font_size", 20)
	_rotulo.add_theme_color_override("font_color", Color(0.25, 0.16, 0.10))
	_rotulo.add_theme_color_override("font_outline_color", Color(1.0, 0.97, 0.90))
	_rotulo.add_theme_constant_override("outline_size", 6)
	camada.add_child(_rotulo)


func _atualizar_hud() -> void:
	if _rotulo == null:
		return
	var linhas := PackedStringArray()
	var tempo := float(_cultura.get("tempo_crescimento_s", 0.0))
	linhas.append("Teste de crescimento: milho (%d s do plantio à colheita)" % int(round(tempo)))
	var por_canteiro := PLANTAS_POR_LADO * PLANTAS_POR_LADO
	for indice_tile in TILES.size():
		var planta := _plantas[indice_tile * por_canteiro]
		var texto := "vazio"
		match planta.estado:
			CropPlant.Estado.CRESCENDO:
				texto = "%s, %d%%" % [planta.nome_da_fase().to_lower(), int(planta.progresso() * 100.0)]
			CropPlant.Estado.MADURA:
				texto = "maduro, pronto para colher"
			CropPlant.Estado.COLHENDO:
				texto = "colhendo"
		linhas.append("Canteiro %d: %s" % [indice_tile + 1, texto])
	_rotulo.text = "\n".join(linhas)
