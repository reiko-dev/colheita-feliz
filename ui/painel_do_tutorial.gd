class_name PainelDoTutorial
extends PanelContainer
## Pílula no alto da tela enquanto o tutorial está valendo: "Primeiros
## passos", quantos já foram, uma barrinha e o botão de pular.
##
## Quem aponta o próximo passo é o balão da dica (FarmHud.mostrar_dica). O
## painel também mostra, quando a cena manda, uma frase do passo que não tem
## lugar para apontar (por exemplo, "chegue ao nível 2").

signal pediu_pular

var _rotulo_do_progresso: Label
var _barra: ProgressBar
var _frase: Label
var _botao_pular: Button


func _init() -> void:
	add_theme_stylebox_override("panel", Estilo.com_margem(Estilo.caixa(Estilo.CREME, 20, 3), 16.0, 8.0))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 14)
	grow_horizontal = Control.GROW_DIRECTION_BOTH

	var coluna := VBoxContainer.new()
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.add_theme_constant_override("separation", 4)
	add_child(coluna)

	var linha := HBoxContainer.new()
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_theme_constant_override("separation", 10)
	coluna.add_child(linha)
	linha.add_child(Estilo.imagem(Estilo.icone("estrela"), 26.0))
	linha.add_child(Estilo.rotulo(Textos.t("tutorial.titulo"), 16, Estilo.MARROM_ESCURO, true))
	_rotulo_do_progresso = Estilo.rotulo("", 15, Estilo.CINZA, true)
	linha.add_child(_rotulo_do_progresso)
	_botao_pular = Button.new()
	_botao_pular.name = "Pular"
	_botao_pular.text = Textos.t("tutorial.pular")
	_botao_pular.flat = true
	_botao_pular.focus_mode = Control.FOCUS_NONE
	_botao_pular.add_theme_font_override("font", Estilo.fonte_forte())
	_botao_pular.add_theme_font_size_override("font_size", 14)
	for estado: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		_botao_pular.add_theme_color_override(estado, Estilo.CORAL_ESCURO)
	_botao_pular.pressed.connect(func() -> void: pediu_pular.emit())
	linha.add_child(_botao_pular)

	_barra = ProgressBar.new()
	_barra.show_percentage = false
	_barra.custom_minimum_size = Vector2(240.0, 8.0)
	_barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_barra.add_theme_stylebox_override("background", Estilo.caixa(Estilo.CREME_ESCURO, 4))
	_barra.add_theme_stylebox_override("fill", Estilo.caixa(Estilo.VERDE, 4))
	coluna.add_child(_barra)

	_frase = Estilo.rotulo("", 15, Estilo.MARROM)
	_frase.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_frase.custom_minimum_size.x = 300.0
	_frase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_frase.visible = false
	coluna.add_child(_frase)


func mostrar(feitos: int, total: int, frase: String = "") -> void:
	visible = true
	_rotulo_do_progresso.text = Textos.t("tutorial.progresso", [feitos, total])
	_barra.max_value = maxf(1.0, total)
	_barra.value = feitos
	_frase.text = frase
	_frase.visible = frase != ""
	# O painel encolhe quando a frase some.
	size = get_combined_minimum_size()
	position.x = (get_parent_area_size().x - size.x) * 0.5


## Troca só a frase do painel (o que fazer no passo da vez).
func definir_frase(frase: String) -> void:
	if _frase.text == frase and _frase.visible == (frase != ""):
		return
	_frase.text = frase
	_frase.visible = frase != ""
	size = get_combined_minimum_size()
	position.x = (get_parent_area_size().x - size.x) * 0.5


func esconder() -> void:
	visible = false


func frase() -> String:
	return _frase.text if visible and _frase.visible else ""


func progresso_mostrado() -> String:
	return _rotulo_do_progresso.text if visible else ""
