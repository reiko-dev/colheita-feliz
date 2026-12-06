extends Node3D
## Cena de teste do crescimento do milho, com controle manual da animação.
##
## Monta tudo por código para ser fácil de ler e de mexer: chão contínuo com
## tiles conectados, luz de fim de tarde, câmera isométrica e um painel de
## controle. O crescimento é função de um relógio só, então dá para tocar,
## pausar, arrastar a linha do tempo para a frente e para trás, pular de fase,
## colher, mudar a velocidade e o vento.
##
## Atalhos: Espaço toca ou pausa, setas pulam de fase, C colhe, R reinicia.
## Para gravar a demonstração sem mexer em nada, rode com `-- --demo`: liga o
## ciclo automático e os canteiros defasados.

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

## O campo começa vazio por este tempo, para o plantio aparecer.
const ESPERA_INICIAL := 0.3
## Diferença de plantio entre plantas vizinhas: a troca de fase corre em onda.
const ATRASO_POR_PLANTA := 0.05
## Diferença de plantio entre canteiros, quando estão defasados.
const ATRASO_POR_TILE := 2.2
const FOLGA_NO_FIM := 0.6
const ESPERA_MADURA := 4.0
const ESPERA_VAZIA := 1.4

var _cultura: Dictionary = {}
var _duracao := 15.0
var _inicios_das_fases: Array = []

var _plantas: Array[CropPlant] = []
var _plantar_em: Array[float] = []
var _colher_em: Array[float] = []
var _colhida: Array[bool] = []

# Relógio do crescimento (linha do tempo) e relógio real (esperas e ondas).
var _relogio := 0.0
var _fim_da_linha := 1.0
var _tempo_real := 0.0
var _tocando := true
var _velocidade := 1.0
var _ciclo_automatico := false
var _defasar := false
var _auto_colher_em := -1.0
var _auto_reiniciar_em := -1.0
var _maduras := 0
var _demonstracao := false

var _botao_tocar: Button
var _botao_colher: Button
var _linha_do_tempo: HSlider
var _rotulo_estado: Label
var _rotulo_velocidade: Label
var _rotulo_vento: Label


func _ready() -> void:
	if "--demo" in OS.get_cmdline_user_args():
		# Demonstração para gravar: roda sozinha e ignora mouse e teclado.
		_ciclo_automatico = true
		_defasar = true
		_demonstracao = true
		get_viewport().gui_disable_input = true

	var culturas := _carregar_culturas()
	_cultura = culturas.get("milho", {})
	_duracao = float(_cultura.get("tempo_crescimento_s", 15.0))
	for fase: Dictionary in _cultura.get("fases", []):
		_inicios_das_fases.append(float(fase.get("inicio", 0.0)))

	_montar_ambiente()
	_montar_chao()
	_montar_plantas()
	_montar_camera()
	_montar_controles()
	_recalcular_plantio()
	_definir_vento(1.0)
	_ao_mudar_modo_do_vento(true)


func _process(delta: float) -> void:
	_tempo_real += delta
	if _tocando:
		_relogio = minf(_relogio + delta * _velocidade, _fim_da_linha)
		if _relogio >= _fim_da_linha and not _ciclo_automatico:
			# Fim da linha do tempo: para e espera a próxima ordem.
			_tocando = false

	_maduras = 0
	var colhidas := 0
	for i in _plantas.size():
		var planta := _plantas[i]
		if _relogio < _plantar_em[i]:
			if planta.estado != CropPlant.Estado.VAZIA:
				planta.limpar()
		elif not _colhida[i] and planta.estado == CropPlant.Estado.VAZIA:
			planta.plantar(_plantar_em[i])

		if _colher_em[i] >= 0.0 and _tempo_real >= _colher_em[i]:
			_colher_em[i] = -1.0
			planta.colher()

		planta.atualizar(_relogio, delta)
		if planta.estado == CropPlant.Estado.MADURA:
			_maduras += 1
		if _colhida[i]:
			colhidas += 1

	if _ciclo_automatico and _tocando:
		_conduzir_ciclo(colhidas)
	_atualizar_controles()


func _unhandled_key_input(evento: InputEvent) -> void:
	var tecla := evento as InputEventKey
	if _demonstracao or tecla == null or not tecla.pressed or tecla.echo:
		return
	match tecla.keycode:
		KEY_SPACE:
			_alternar_tocar()
		KEY_RIGHT:
			_pular_fase(1)
		KEY_LEFT:
			_pular_fase(-1)
		KEY_C:
			_colher_maduras()
		KEY_R:
			_reiniciar()
		_:
			return
	get_viewport().set_input_as_handled()


# --- Controle da animação ---

func _alternar_tocar() -> void:
	if not _tocando and _relogio >= _fim_da_linha:
		# Tocar no fim da linha recomeça o ciclo.
		_definir_relogio(0.0)
	_tocando = not _tocando


func _reiniciar() -> void:
	_definir_relogio(0.0)
	_tocando = true


## Leva o relógio para `instante`. Qualquer colheita feita ou pendente é desfeita,
## porque o que aparece passa a ser só o que a linha do tempo diz.
func _definir_relogio(instante: float) -> void:
	_relogio = clampf(instante, 0.0, _fim_da_linha)
	_auto_colher_em = -1.0
	_auto_reiniciar_em = -1.0
	for i in _plantas.size():
		_colhida[i] = false
		_colher_em[i] = -1.0
		if _plantas[i].estado == CropPlant.Estado.COLHENDO:
			_plantas[i].limpar()


## Instantes em que o primeiro canteiro inteiro entra em cada fase.
func _instantes_das_fases() -> Array[float]:
	var ultimo_do_canteiro := ESPERA_INICIAL \
			+ float(PLANTAS_POR_LADO * PLANTAS_POR_LADO - 1) * ATRASO_POR_PLANTA
	var instantes: Array[float] = []
	for inicio: float in _inicios_das_fases:
		instantes.append(ultimo_do_canteiro + inicio * _duracao + 0.03)
	return instantes


## Pula para a fase seguinte (+1) ou anterior (-1) e pausa, para dar tempo de olhar.
func _pular_fase(sentido: int) -> void:
	var instantes := _instantes_das_fases()
	var destino := _fim_da_linha if sentido > 0 else 0.0
	if sentido > 0:
		for instante in instantes:
			if instante > _relogio + 0.05:
				destino = instante
				break
	else:
		for i in range(instantes.size() - 1, -1, -1):
			if instantes[i] < _relogio - 0.05:
				destino = instantes[i]
				break
	_definir_relogio(destino)
	_tocando = false


## Colhe o que estiver maduro, em onda.
func _colher_maduras() -> void:
	var ordem := 0
	for i in _plantas.size():
		if _plantas[i].estado == CropPlant.Estado.MADURA and _colher_em[i] < 0.0:
			_colher_em[i] = _tempo_real + float(ordem) * 0.04
			ordem += 1


func _ao_colher(planta: CropPlant) -> void:
	var i := _plantas.find(planta)
	if i >= 0:
		_colhida[i] = true


## Ciclo automático: espera o campo todo amadurecer, colhe, espera e recomeça.
func _conduzir_ciclo(colhidas: int) -> void:
	var total := _plantas.size()
	if total == 0:
		return
	if colhidas == total:
		if _auto_reiniciar_em < 0.0:
			_auto_reiniciar_em = _tempo_real + ESPERA_VAZIA
		elif _tempo_real >= _auto_reiniciar_em:
			_definir_relogio(0.0)
	elif _maduras == total:
		if _auto_colher_em < 0.0:
			_auto_colher_em = _tempo_real + ESPERA_MADURA
		elif _tempo_real >= _auto_colher_em:
			_auto_colher_em = -1.0
			_colher_maduras()


func _recalcular_plantio() -> void:
	var por_canteiro := PLANTAS_POR_LADO * PLANTAS_POR_LADO
	var ultimo := 0.0
	for i in _plantas.size():
		var instante := ESPERA_INICIAL + float(i % por_canteiro) * ATRASO_POR_PLANTA
		if _defasar:
			@warning_ignore("integer_division")
			instante += float(i / por_canteiro) * ATRASO_POR_TILE
		_plantar_em[i] = instante
		ultimo = maxf(ultimo, instante)
	_fim_da_linha = ultimo + _duracao + FOLGA_NO_FIM
	if _linha_do_tempo != null:
		_linha_do_tempo.max_value = _fim_da_linha
	_definir_relogio(_relogio)
	for planta in _plantas:
		planta.limpar()


func _definir_vento(intensidade: float) -> void:
	_parametro_do_vento("vento_intensidade", intensidade)
	if _rotulo_vento != null:
		_rotulo_vento.text = _numero(intensidade) + "×"


func _numero(valor: float) -> String:
	return ("%.1f" % valor).replace(".", ",")


# --- Montagem da cena ---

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


func _centro_da_grade() -> Vector2:
	var limites := _limites_da_grade()
	return (Vector2(limites.position) + Vector2(limites.size) * 0.5) * TAMANHO_TILE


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
	var centro := _centro_da_grade()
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
				_plantar_em.append(0.0)
				_colher_em.append(-1.0)
				_colhida.append(false)


func _montar_camera() -> void:
	var centro := _centro_da_grade()
	# O alvo fica um pouco à frente do campo para sobrar espaço para o painel.
	var alvo := Vector3(centro.x + 0.55, 0.5, centro.y + 0.55)

	var inclinacao := deg_to_rad(50.0)
	var giro := deg_to_rad(45.0)
	var distancia := 13.5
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


# --- Painel de controle ---

func _montar_controles() -> void:
	var camada := CanvasLayer.new()
	camada.name = "Controles"
	add_child(camada)

	var titulo := Label.new()
	titulo.position = Vector2(24.0, 16.0)
	titulo.text = "Teste de crescimento: milho\nEspaço toca ou pausa · setas pulam de fase · C colhe · R reinicia"
	titulo.add_theme_font_size_override("font_size", 17)
	titulo.add_theme_color_override("font_color", Color(0.25, 0.16, 0.10))
	titulo.add_theme_color_override("font_outline_color", Color(1.0, 0.97, 0.90))
	titulo.add_theme_constant_override("outline_size", 6)
	camada.add_child(titulo)

	var margem := MarginContainer.new()
	margem.add_theme_constant_override("margin_left", 20)
	margem.add_theme_constant_override("margin_right", 20)
	margem.add_theme_constant_override("margin_bottom", 16)
	camada.add_child(margem)
	margem.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	margem.grow_vertical = Control.GROW_DIRECTION_BEGIN

	var fundo := StyleBoxFlat.new()
	fundo.bg_color = Color(0.17, 0.11, 0.08, 0.86)
	fundo.set_corner_radius_all(14)
	fundo.content_margin_left = 18.0
	fundo.content_margin_right = 18.0
	fundo.content_margin_top = 12.0
	fundo.content_margin_bottom = 12.0

	var painel := PanelContainer.new()
	painel.add_theme_stylebox_override("panel", fundo)
	margem.add_child(painel)

	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 8)
	painel.add_child(coluna)

	# Linha 1: botões e estado.
	var linha_botoes := HBoxContainer.new()
	linha_botoes.add_theme_constant_override("separation", 8)
	coluna.add_child(linha_botoes)
	_botao_tocar = _criar_botao(linha_botoes, "Pausar", _alternar_tocar)
	_botao_tocar.custom_minimum_size.x = 92.0
	_criar_botao(linha_botoes, "Reiniciar", _reiniciar)
	_criar_botao(linha_botoes, "Fase anterior", _pular_fase.bind(-1))
	_criar_botao(linha_botoes, "Próxima fase", _pular_fase.bind(1))
	_botao_colher = _criar_botao(linha_botoes, "Colher", _colher_maduras)
	_rotulo_estado = Label.new()
	_rotulo_estado.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rotulo_estado.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	linha_botoes.add_child(_rotulo_estado)

	# Linha 2: linha do tempo do crescimento.
	var linha_tempo := HBoxContainer.new()
	linha_tempo.add_theme_constant_override("separation", 10)
	coluna.add_child(linha_tempo)
	_criar_rotulo(linha_tempo, "Crescimento")
	_linha_do_tempo = _criar_slider(linha_tempo, 0.0, 1.0, 0.01, 0.0, _ao_arrastar_linha)
	_linha_do_tempo.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	# Linha 3: velocidade, vento e modos.
	var linha_ajustes := HBoxContainer.new()
	linha_ajustes.add_theme_constant_override("separation", 10)
	coluna.add_child(linha_ajustes)
	_criar_rotulo(linha_ajustes, "Velocidade")
	var velocidade := _criar_slider(linha_ajustes, 0.1, 4.0, 0.1, _velocidade, _ao_mudar_velocidade)
	velocidade.custom_minimum_size.x = 120.0
	_rotulo_velocidade = _criar_rotulo(linha_ajustes, _numero(_velocidade) + "×")
	_rotulo_velocidade.custom_minimum_size.x = 44.0
	_criar_rotulo(linha_ajustes, "Vento")
	var vento := _criar_slider(linha_ajustes, 0.0, 3.0, 0.1, 1.0, _definir_vento)
	vento.custom_minimum_size.x = 120.0
	_rotulo_vento = _criar_rotulo(linha_ajustes, "1,0×")
	_rotulo_vento.custom_minimum_size.x = 44.0
	var espaco := Control.new()
	espaco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha_ajustes.add_child(espaco)
	_criar_chave(linha_ajustes, "Vento só nas folhas", true, _ao_mudar_modo_do_vento)
	_criar_chave(linha_ajustes, "Ciclo automático", _ciclo_automatico, _ao_mudar_ciclo)
	_criar_chave(linha_ajustes, "Canteiros defasados", _defasar, _ao_mudar_defasagem)


func _criar_botao(pai: Control, texto: String, acao: Callable) -> Button:
	var botao := Button.new()
	botao.text = texto
	botao.focus_mode = Control.FOCUS_NONE
	botao.pressed.connect(acao)
	pai.add_child(botao)
	return botao


func _criar_rotulo(pai: Control, texto: String) -> Label:
	var rotulo := Label.new()
	rotulo.text = texto
	pai.add_child(rotulo)
	return rotulo


func _criar_slider(
	pai: Control, minimo: float, maximo: float, passo: float, valor: float, acao: Callable
) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = minimo
	slider.max_value = maximo
	slider.step = passo
	slider.value = valor
	slider.focus_mode = Control.FOCUS_NONE
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(acao)
	pai.add_child(slider)
	return slider


func _criar_chave(pai: Control, texto: String, ligada: bool, acao: Callable) -> CheckButton:
	var chave := CheckButton.new()
	chave.text = texto
	chave.button_pressed = ligada
	chave.focus_mode = Control.FOCUS_NONE
	chave.toggled.connect(acao)
	pai.add_child(chave)
	return chave


func _ao_arrastar_linha(valor: float) -> void:
	# Arrastar a linha do tempo pausa: quem manda é a mão.
	_definir_relogio(valor)
	_tocando = false


func _ao_mudar_velocidade(valor: float) -> void:
	_velocidade = valor
	_rotulo_velocidade.text = _numero(valor) + "×"


func _ao_mudar_modo_do_vento(ligado: bool) -> void:
	# Desligado, volta o balanço antigo do pé inteiro, para comparar.
	_parametro_do_vento("vento_so_folhas", 1.0 if ligado else 0.0)


## O vento não é global de shader (o driver da Adreno 830 trava com global
## uniform): o valor vai para cada material que tem o parâmetro.
func _parametro_do_vento(nome: String, valor: float) -> void:
	for no in find_children("*", "GeometryInstance3D", true, false):
		var geo := no as GeometryInstance3D
		var materiais: Array = [geo.material_override]
		if geo is MeshInstance3D:
			var malha := geo as MeshInstance3D
			for i in malha.get_surface_override_material_count():
				materiais.append(malha.get_surface_override_material(i))
		for material in materiais:
			var sm := material as ShaderMaterial
			if sm != null and sm.shader != null and _tem_parametro(sm.shader, nome):
				sm.set_shader_parameter(nome, valor)


func _tem_parametro(shader: Shader, nome: String) -> bool:
	for u in shader.get_shader_uniform_list():
		if u["name"] == nome:
			return true
	return false


func _ao_mudar_ciclo(ligado: bool) -> void:
	_ciclo_automatico = ligado
	_auto_colher_em = -1.0
	_auto_reiniciar_em = -1.0
	if ligado:
		_tocando = true


func _ao_mudar_defasagem(ligado: bool) -> void:
	_defasar = ligado
	_recalcular_plantio()


func _atualizar_controles() -> void:
	if _linha_do_tempo == null:
		return
	_linha_do_tempo.set_value_no_signal(_relogio)
	_botao_tocar.text = "Pausar" if _tocando else "Tocar"
	_botao_colher.disabled = _maduras == 0

	var texto := "campo vazio"
	if not _plantas.is_empty():
		var planta := _plantas[0]
		match planta.estado:
			CropPlant.Estado.CRESCENDO:
				texto = "%s, %d%%" % [planta.nome_da_fase().to_lower(), int(planta.progresso() * 100.0)]
			CropPlant.Estado.MADURA:
				texto = "maduro, pronto para colher"
			CropPlant.Estado.COLHENDO:
				texto = "colhendo"
			_:
				texto = "colhido" if _colhida[0] else "vazio"
		if _defasar:
			texto = "canteiro 1: " + texto
	_rotulo_estado.text = "%s s de %s s · %s" % [_numero(_relogio), _numero(_fim_da_linha), texto]
