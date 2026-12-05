extends Node3D
## Sala de testes de animações do fazendeiro.
##
## Abre o fazendeiro sozinho num chão com grade, com câmera livre e controles
## para tocar, pausar, avançar quadro a quadro e mudar a velocidade de cada
## animação. Serve para achar problemas e dizer exatamente onde estão
## ("clipe enxada, quadro 120, vista de lado").
##
## Dois modos:
## - Clipe do modelo: toca o clipe do GLB do Tripo como ele é, sem as poses
##   feitas no Godot. Dá para escolher a ferramenta que fica na mão.
## - Ação do jogo: chama `Farmer.trabalhar()` como a fazenda chama, com a
##   ferramenta e as poses do Godot (golpe de enxada, rega) por cima.
##
## Abrir no Mac: `godot --path . res://game/testes/sala_de_animacoes.tscn`
## ou, no editor, abrir a cena e apertar F6.

## Os clipes do Tripo foram feitos a 24 quadros por segundo: os números de
## quadro daqui batem com os do Blender e do Tripo.
const QUADROS_POR_SEGUNDO := 24.0
const ALVO_PADRAO := Vector3(0.0, 0.75, 0.0)
const DISTANCIA_PADRAO := 4.2

## Ações do modo "Ação do jogo": rótulo -> tipo de ordem de `Farmer.trabalhar`.
## "parado" e "andando" não são ordens: são tratados à parte.
const ACOES := [
	["Parado", "parado"],
	["Andando (no lugar)", "andando"],
	["Preparar a terra (enxada)", "colocar_terra"],
	["Plantar (semente)", "plantar"],
	["Colher (foice)", "colher"],
	["Regar / ajudar amigo", "ajudar"],
	["Mover / excluir (carregar)", "mover"],
]
const FERRAMENTAS := ["nenhuma", "enxada", "foice", "semente", "regador"]

## Vistas prontas: rótulo, giro (graus, 0 = de frente) e inclinação (graus).
const VISTAS := [
	["1 Frente", 0.0, 8.0],
	["2 Lado dir.", 90.0, 8.0],
	["3 Costas", 180.0, 8.0],
	["4 Lado esq.", -90.0, 8.0],
	["5 Cima", 0.0, 85.0],
	["6 Jogo", 45.0, 50.0],
]

var _fazendeiro: Farmer
var _tocador: AnimationPlayer
var _esqueleto: Skeleton3D
var _camera: Camera3D
var _ossos_malha: ImmediateMesh
var _ossos_no: MeshInstance3D
var _grade: Node3D

# Câmera
var _giro := deg_to_rad(30.0)
var _inclinacao := deg_to_rad(15.0)
var _distancia := DISTANCIA_PADRAO
var _alvo := ALVO_PADRAO
var _arrastando := 0  # 0 nada, 1 orbitar, 2 arrastar a vista

# Animação
var _modo_clipe := true
var _selecionado := ""
var _pausado := false
var _velocidade := 1.0
var _passos_pendentes := 0
var _ultimo_tick := 0

# Interface
var _lista: ItemList
var _modo: OptionButton
var _ferramenta: OptionButton
var _linha_ferramenta: Control
var _botao_tocar: Button
var _linha_do_tempo: HSlider
var _rotulo_tempo: Label
var _rotulo_velocidade: Label
var _barra_velocidade: HSlider
var _rotulo_info: Label
var _arrastando_tempo := false
var _check_laco: CheckBox
var _check_ossos: CheckBox
var _check_orto: CheckBox


func _ready() -> void:
	_montar_mundo()
	_montar_interface()
	_preencher_lista()
	_aplicar_vista(1)
	_ultimo_tick = Time.get_ticks_usec()


# --- Mundo ---

func _montar_mundo() -> void:
	var ambiente := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.80, 0.86, 0.78)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.82, 0.78)
	env.ambient_light_energy = 0.9
	ambiente.environment = env
	add_child(ambiente)

	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-55.0, 35.0, 0.0)
	sol.light_color = Color(1.0, 0.95, 0.85)
	sol.shadow_enabled = true
	add_child(sol)

	var chao := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(12.0, 12.0)
	chao.mesh = plano
	var cor_chao := StandardMaterial3D.new()
	cor_chao.albedo_color = Color(0.72, 0.82, 0.52)
	chao.material_override = cor_chao
	add_child(chao)

	_grade = _criar_grade()
	add_child(_grade)

	_fazendeiro = Farmer.new()
	add_child(_fazendeiro)
	_tocador = _fazendeiro.get("_tocador") as AnimationPlayer
	_esqueleto = _fazendeiro.find_child("Skeleton3D", true, false) as Skeleton3D

	_ossos_malha = ImmediateMesh.new()
	_ossos_no = MeshInstance3D.new()
	_ossos_no.mesh = _ossos_malha
	var cor_ossos := StandardMaterial3D.new()
	cor_ossos.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cor_ossos.no_depth_test = true
	cor_ossos.vertex_color_use_as_albedo = true
	_ossos_no.material_override = cor_ossos
	_ossos_no.visible = false
	add_child(_ossos_no)

	_camera = Camera3D.new()
	_camera.fov = 35.0
	add_child(_camera)


## Linhas a cada 0,5 m, com os eixos coloridos: vermelho é x, azul é z (a
## frente do fazendeiro).
func _criar_grade() -> Node3D:
	var malha := ImmediateMesh.new()
	var no := MeshInstance3D.new()
	no.mesh = malha
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	no.material_override = material
	malha.surface_begin(Mesh.PRIMITIVE_LINES)
	var meio := 6.0
	var y := 0.005
	for i in range(-12, 13):
		var p := i * 0.5
		var cor := Color(0.45, 0.55, 0.35) if i % 2 == 0 else Color(0.6, 0.7, 0.45)
		for linha in [[Vector3(p, y, -meio), Vector3(p, y, meio)], [Vector3(-meio, y, p), Vector3(meio, y, p)]]:
			var c := cor
			if i == 0:
				c = Color(0.2, 0.35, 0.9) if linha[0].x == 0.0 else Color(0.9, 0.25, 0.2)
			malha.surface_set_color(c)
			malha.surface_add_vertex(linha[0])
			malha.surface_set_color(c)
			malha.surface_add_vertex(linha[1])
	malha.surface_end()
	return no


# --- Interface ---

func _montar_interface() -> void:
	var camada := CanvasLayer.new()
	add_child(camada)

	var painel := PanelContainer.new()
	painel.position = Vector2(12, 12)
	painel.custom_minimum_size = Vector2(320, 0)
	camada.add_child(painel)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 6)
	painel.add_child(coluna)

	var titulo := Label.new()
	titulo.text = "Sala de animações"
	titulo.add_theme_font_size_override("font_size", 20)
	coluna.add_child(titulo)

	_modo = OptionButton.new()
	_modo.add_item("Clipe do modelo (Tripo, cru)")
	_modo.add_item("Ação do jogo (com ferramenta e poses)")
	_modo.item_selected.connect(func(i: int) -> void:
		_modo_clipe = i == 0
		_linha_ferramenta.visible = _modo_clipe
		_preencher_lista())
	coluna.add_child(_modo)

	_lista = ItemList.new()
	_lista.custom_minimum_size = Vector2(0, 190)
	_lista.focus_mode = Control.FOCUS_NONE
	_lista.item_selected.connect(func(i: int) -> void: _escolher(String(_lista.get_item_metadata(i))))
	coluna.add_child(_lista)

	var linha_f := HBoxContainer.new()
	_linha_ferramenta = linha_f
	var rotulo_f := Label.new()
	rotulo_f.text = "Na mão:"
	linha_f.add_child(rotulo_f)
	_ferramenta = OptionButton.new()
	_ferramenta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for nome: String in FERRAMENTAS:
		_ferramenta.add_item(nome)
	_ferramenta.item_selected.connect(func(_i: int) -> void: _mostrar_ferramenta_do_modo_clipe())
	linha_f.add_child(_ferramenta)
	coluna.add_child(linha_f)

	coluna.add_child(HSeparator.new())

	var botoes := HBoxContainer.new()
	coluna.add_child(botoes)
	for dados in [["|<", func() -> void: _ir_para(0.0)], ["<", func() -> void: _passo(-1)],
			["Pausar", func() -> void: _alternar_pausa()], [">", func() -> void: _passo(1)],
			[">|", func() -> void: _ir_para(_duracao())]]:
		var b := Button.new()
		b.text = dados[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(dados[1])
		b.focus_mode = Control.FOCUS_NONE
		botoes.add_child(b)
		if dados[0] == "Pausar":
			_botao_tocar = b

	_linha_do_tempo = HSlider.new()
	_linha_do_tempo.step = 1.0 / QUADROS_POR_SEGUNDO
	_linha_do_tempo.focus_mode = Control.FOCUS_NONE
	_linha_do_tempo.drag_started.connect(func() -> void: _arrastando_tempo = true)
	_linha_do_tempo.drag_ended.connect(func(_m: bool) -> void: _arrastando_tempo = false)
	_linha_do_tempo.value_changed.connect(func(v: float) -> void:
		if _arrastando_tempo:
			_pausar(true)
			_ir_para(v))
	coluna.add_child(_linha_do_tempo)

	_rotulo_tempo = Label.new()
	coluna.add_child(_rotulo_tempo)

	var linha_v := HBoxContainer.new()
	coluna.add_child(linha_v)
	_rotulo_velocidade = Label.new()
	_rotulo_velocidade.custom_minimum_size = Vector2(110, 0)
	linha_v.add_child(_rotulo_velocidade)
	_barra_velocidade = HSlider.new()
	_barra_velocidade.min_value = 0.05
	_barra_velocidade.max_value = 2.0
	_barra_velocidade.step = 0.05
	_barra_velocidade.value = 1.0
	_barra_velocidade.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_barra_velocidade.focus_mode = Control.FOCUS_NONE
	_barra_velocidade.value_changed.connect(func(v: float) -> void: _mudar_velocidade(v))
	linha_v.add_child(_barra_velocidade)
	var atalhos_v := HBoxContainer.new()
	coluna.add_child(atalhos_v)
	for v: float in [0.1, 0.25, 0.5, 1.0]:
		var b := Button.new()
		b.text = "%sx" % str(v)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void: _barra_velocidade.value = v)
		atalhos_v.add_child(b)

	_check_laco = _criar_check(coluna, "Repetir em laço", true, func(_l: bool) -> void: _aplicar_laco())
	_check_ossos = _criar_check(coluna, "Mostrar esqueleto (O)", false, func(l: bool) -> void: _ossos_no.visible = l)
	_criar_check(coluna, "Mostrar grade (G)", true, func(l: bool) -> void: _grade.visible = l)
	_check_orto = _criar_check(coluna, "Câmera sem perspectiva (P)", false, func(l: bool) -> void:
		_camera.projection = Camera3D.PROJECTION_ORTHOGONAL if l else Camera3D.PROJECTION_PERSPECTIVE)

	coluna.add_child(HSeparator.new())
	var vistas := GridContainer.new()
	vistas.columns = 3
	coluna.add_child(vistas)
	for i in VISTAS.size():
		var b := Button.new()
		b.text = String(VISTAS[i][0])
		b.focus_mode = Control.FOCUS_NONE
		var indice := i + 1
		b.pressed.connect(func() -> void: _aplicar_vista(indice))
		vistas.add_child(b)

	# Ajuda e informação no canto de baixo.
	var ajuda := Label.new()
	ajuda.text = "Câmera: arrastar com o botão esquerdo gira · botão direito ou do meio (ou Shift) arrasta · roda dá zoom · 1 a 6 vistas · F centraliza\nAnimação: Espaço pausa · ← → quadro a quadro · ↑ ↓ troca o item da lista · [ ] velocidade · Home início"
	ajuda.anchor_top = 1.0
	ajuda.anchor_bottom = 1.0
	ajuda.anchor_right = 1.0
	ajuda.offset_left = 420
	ajuda.offset_right = -12
	ajuda.offset_top = -64
	ajuda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ajuda.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ajuda.offset_bottom = -8
	ajuda.add_theme_color_override("font_color", Color(0.15, 0.18, 0.12))
	camada.add_child(ajuda)

	_rotulo_info = Label.new()
	_rotulo_info.anchor_left = 1.0
	_rotulo_info.anchor_right = 1.0
	_rotulo_info.offset_left = -420
	_rotulo_info.offset_top = 12
	_rotulo_info.offset_right = -12
	_rotulo_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_rotulo_info.add_theme_font_size_override("font_size", 18)
	_rotulo_info.add_theme_color_override("font_color", Color(0.12, 0.14, 0.1))
	camada.add_child(_rotulo_info)

	_mudar_velocidade(1.0)


func _criar_check(pai: Control, texto: String, ligado: bool, ao_mudar: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = texto
	c.button_pressed = ligado
	c.focus_mode = Control.FOCUS_NONE
	c.toggled.connect(ao_mudar)
	pai.add_child(c)
	return c


func _preencher_lista() -> void:
	_lista.clear()
	if _modo_clipe:
		var nomes := _tocador.get_animation_list() if _tocador != null else PackedStringArray()
		for nome in nomes:
			if nome == "RESET":
				continue
			var quadros := roundi(_tocador.get_animation(nome).length * QUADROS_POR_SEGUNDO)
			var i := _lista.add_item("%s  (%d quadros)" % [nome, quadros])
			_lista.set_item_metadata(i, nome)
	else:
		for acao in ACOES:
			var i := _lista.add_item(String(acao[0]))
			_lista.set_item_metadata(i, String(acao[1]))
	if _lista.item_count > 0:
		_lista.select(0)
		_escolher(String(_lista.get_item_metadata(0)))


# --- Animação ---

func _escolher(nome: String) -> void:
	_selecionado = nome
	if _modo_clipe:
		# Sem o _process do Farmer, ninguém troca o clipe por cima.
		_fazendeiro.set_process(false)
		_fazendeiro.trabalhando = false
		_fazendeiro.direcao_manual = Vector3.ZERO
		_tocador.play(nome, 0.0, 1.0)
		_tocador.seek(0.0, true)
		_mostrar_ferramenta_do_modo_clipe()
	else:
		_fazendeiro.set_process(true)
		_fazendeiro.direcao_manual = Vector3.ZERO
		match nome:
			"parado":
				_fazendeiro.trabalhando = false
			"andando":
				_fazendeiro.trabalhando = false
				_fazendeiro.direcao_manual = Vector3(0.0, 0.0, 1.0)
			_:
				_fazendeiro.trabalhar(nome)
	_aplicar_laco()
	_pausar(_pausado)


func _mostrar_ferramenta_do_modo_clipe() -> void:
	if not _modo_clipe:
		return
	var nome: String = FERRAMENTAS[_ferramenta.selected]
	_fazendeiro.call("_mostrar_ferramenta", "" if nome == "nenhuma" else nome)


func _aplicar_laco() -> void:
	if _tocador == null or _tocador.current_animation == "":
		return
	var clipe := _tocador.get_animation(_tocador.current_animation)
	clipe.loop_mode = Animation.LOOP_LINEAR if _check_laco.button_pressed else Animation.LOOP_NONE


func _duracao() -> float:
	if _tocador == null or _tocador.current_animation == "":
		return 0.0
	return _tocador.current_animation_length


## A velocidade e a pausa valem para tudo (Engine.time_scale), inclusive as
## poses feitas no Godot, que têm relógio próprio.
func _mudar_velocidade(v: float) -> void:
	_velocidade = v
	_rotulo_velocidade.text = "Velocidade %.2fx" % v
	if not _pausado:
		Engine.time_scale = v


func _pausar(pausado: bool) -> void:
	_pausado = pausado
	Engine.time_scale = 0.0 if pausado else _velocidade
	_botao_tocar.text = "Tocar" if pausado else "Pausar"


func _alternar_pausa() -> void:
	_pausar(not _pausado)


## Anda `quadros` quadros (de 1/24 s). Pausa antes.
func _passo(quadros: int) -> void:
	_pausar(true)
	if quadros > 0:
		# Para a frente, deixa o jogo correr um quadro: assim as poses do Godot
		# também andam.
		_passos_pendentes += quadros
	else:
		_ir_para(_tocador.current_animation_position + quadros / QUADROS_POR_SEGUNDO)


func _ir_para(segundos: float) -> void:
	if _tocador == null or _tocador.current_animation == "":
		return
	_tocador.seek(clampf(segundos, 0.0, _duracao()), true)


func _process(_delta: float) -> void:
	var agora := Time.get_ticks_usec()
	var real := maxf((agora - _ultimo_tick) / 1000000.0, 0.001)
	_ultimo_tick = agora

	# Quadro a quadro para a frente: um quadro de jogo com 1/24 s de tempo.
	if _passos_pendentes > 0:
		Engine.time_scale = (1.0 / QUADROS_POR_SEGUNDO) / real
		_passos_pendentes -= 1
	elif _pausado:
		Engine.time_scale = 0.0

	# Andar no lugar: o nó não sai do centro.
	_fazendeiro.position = Vector3.ZERO
	if not _modo_clipe and _selecionado == "andando":
		_fazendeiro.rotation.y = 0.0

	_atualizar_camera()
	_desenhar_ossos()
	_atualizar_rotulos()


func _atualizar_rotulos() -> void:
	var posicao := _tocador.current_animation_position if _tocador != null and _tocador.current_animation != "" else 0.0
	var duracao := _duracao()
	if not _arrastando_tempo:
		_linha_do_tempo.max_value = maxf(duracao, 0.01)
		_linha_do_tempo.set_value_no_signal(posicao)
	var quadro := floori(posicao * QUADROS_POR_SEGUNDO)
	var total := roundi(duracao * QUADROS_POR_SEGUNDO)
	_rotulo_tempo.text = "%.2f s de %.2f s · quadro %d de %d" % [posicao, duracao, quadro, total]

	var texto := "Clipe: %s · quadro %d" % [_tocador.current_animation, quadro]
	if not _modo_clipe:
		texto = "Ação: %s\n%s" % [_selecionado, texto]
		var golpe := _fazendeiro.find_child("GolpeDeEnxada", true, false) as GolpeDeEnxada
		var rega := _fazendeiro.find_child("PoseDeRegar", true, false) as PoseDeRegar
		if golpe != null and golpe.peso() > 0.01:
			texto += "\n+ pose do Godot: golpe de enxada (%.0f%%)" % (golpe.peso() * 100.0)
		if rega != null and rega.peso() > 0.01:
			texto += "\n+ pose do Godot: rega (%.0f%%)" % (rega.peso() * 100.0)
	texto += "\nVista: giro %d° · inclinação %d°" % [roundi(rad_to_deg(wrapf(_giro, -PI, PI))), roundi(rad_to_deg(_inclinacao))]
	if _pausado:
		texto += "\nPAUSADO"
	_rotulo_info.text = texto


# --- Esqueleto ---

func _desenhar_ossos() -> void:
	if not _ossos_no.visible or _esqueleto == null:
		return
	_ossos_malha.clear_surfaces()
	_ossos_malha.surface_begin(Mesh.PRIMITIVE_LINES)
	var base := _esqueleto.global_transform
	for osso in _esqueleto.get_bone_count():
		var pai := _esqueleto.get_bone_parent(osso)
		if pai < 0:
			continue
		var nome := _esqueleto.get_bone_name(osso)
		var cor := Color(1.0, 0.85, 0.1)
		if nome.contains("Left"):
			cor = Color(0.2, 0.6, 1.0)
		elif nome.contains("Right"):
			cor = Color(1.0, 0.3, 0.3)
		_ossos_malha.surface_set_color(cor)
		_ossos_malha.surface_add_vertex(base * _esqueleto.get_bone_global_pose(pai).origin)
		_ossos_malha.surface_set_color(cor)
		_ossos_malha.surface_add_vertex(base * _esqueleto.get_bone_global_pose(osso).origin)
	_ossos_malha.surface_end()


# --- Câmera ---

func _aplicar_vista(numero: int) -> void:
	var vista: Array = VISTAS[clampi(numero - 1, 0, VISTAS.size() - 1)]
	_giro = deg_to_rad(float(vista[1]))
	_inclinacao = deg_to_rad(float(vista[2]))
	_alvo = ALVO_PADRAO
	_distancia = DISTANCIA_PADRAO if numero != 6 else 7.0


func _atualizar_camera() -> void:
	var direcao := Vector3(cos(_inclinacao) * sin(_giro), sin(_inclinacao), cos(_inclinacao) * cos(_giro))
	_camera.position = _alvo + direcao * _distancia
	_camera.look_at(_alvo, Vector3.UP if absf(_inclinacao) < deg_to_rad(89.0) else Vector3.FORWARD)
	_camera.size = _distancia * 0.62


func _unhandled_input(evento: InputEvent) -> void:
	if evento is InputEventMouseButton:
		var botao := evento as InputEventMouseButton
		if botao.button_index == MOUSE_BUTTON_WHEEL_UP and botao.pressed:
			_distancia = maxf(0.6, _distancia * 0.9)
		elif botao.button_index == MOUSE_BUTTON_WHEEL_DOWN and botao.pressed:
			_distancia = minf(20.0, _distancia * 1.1)
		elif botao.button_index == MOUSE_BUTTON_LEFT:
			_arrastando = (2 if botao.shift_pressed else 1) if botao.pressed else 0
		elif botao.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_arrastando = 2 if botao.pressed else 0
	elif evento is InputEventMouseMotion and _arrastando != 0:
		var movimento := (evento as InputEventMouseMotion).relative
		if _arrastando == 1:
			_giro -= movimento.x * 0.008
			_inclinacao = clampf(_inclinacao + movimento.y * 0.006, deg_to_rad(-30.0), deg_to_rad(89.0))
		else:
			var direita := _camera.global_transform.basis.x
			var cima := _camera.global_transform.basis.y
			_alvo += (-direita * movimento.x + cima * movimento.y) * _distancia * 0.0015
	elif evento is InputEventMagnifyGesture:
		_distancia = clampf(_distancia / (evento as InputEventMagnifyGesture).factor, 0.6, 20.0)
	elif evento is InputEventPanGesture:
		var delta := (evento as InputEventPanGesture).delta
		_giro -= delta.x * 0.03
		_inclinacao = clampf(_inclinacao + delta.y * 0.02, deg_to_rad(-30.0), deg_to_rad(89.0))
	elif evento is InputEventKey and evento.pressed and not evento.echo:
		_tecla((evento as InputEventKey).keycode)
	elif evento is InputEventKey and evento.pressed and evento.echo:
		var codigo := (evento as InputEventKey).keycode
		if codigo in [KEY_LEFT, KEY_RIGHT]:
			_tecla(codigo)


func _tecla(codigo: Key) -> void:
	match codigo:
		KEY_SPACE:
			_alternar_pausa()
		KEY_RIGHT:
			_passo(1)
		KEY_LEFT:
			_passo(-1)
		KEY_HOME:
			_ir_para(0.0)
		KEY_UP, KEY_DOWN:
			if _lista.item_count == 0:
				return
			var atual := _lista.get_selected_items()[0] if _lista.is_anything_selected() else 0
			var novo := wrapi(atual + (1 if codigo == KEY_DOWN else -1), 0, _lista.item_count)
			_lista.select(novo)
			_escolher(String(_lista.get_item_metadata(novo)))
		KEY_BRACKETLEFT:
			_barra_velocidade.value -= 0.1
		KEY_BRACKETRIGHT:
			_barra_velocidade.value += 0.1
		KEY_F:
			_alvo = ALVO_PADRAO
			_distancia = DISTANCIA_PADRAO
		KEY_O:
			_check_ossos.button_pressed = not _check_ossos.button_pressed
		KEY_G:
			_grade.visible = not _grade.visible
		KEY_P:
			_check_orto.button_pressed = not _check_orto.button_pressed
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6:
			_aplicar_vista(codigo - KEY_0)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
