class_name BotaoDeCategoria
extends Button
## Botão de categoria da lateral da Feirinha: ícone 3D à esquerda e o nome ao
## lado. Creme quando neutro; verde-floresta com aro dourado aceso quando
## `selecionado`.

var selecionado := false:
	set(valor):
		if selecionado == valor:
			return
		selecionado = valor
		_aplicar()

var _figura: TextureRect
var _rotulo: Label


func _init(icone: Texture2D = null, texto: String = "", tamanho: Vector2 = Vector2(198.0, 62.0)) -> void:
	custom_minimum_size = tamanho
	var linha := HBoxContainer.new()
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_theme_constant_override("separation", 8)
	add_child(linha)
	linha.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	linha.offset_left = 12.0
	linha.offset_right = -8.0
	_figura = Pecas.imagem(icone, tamanho.y * 0.86)
	_figura.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(_figura)
	_rotulo = Pecas.rotulo(texto, 18)
	_rotulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rotulo.clip_text = true
	linha.add_child(_rotulo)
	Pecas.dar_vida(self)
	_aplicar()


func _aplicar() -> void:
	for estado: String in ["normal", "hover", "pressed"]:
		var material := MaterialDeUI.ferramenta_selecionada(estado) if selecionado else MaterialDeUI.ferramenta(estado)
		material.raio = 16.0
		if selecionado:
			material.halo_tamanho = 9.0
		add_theme_stylebox_override(estado, material)
	var foco := StyleBoxFlat.new()
	foco.draw_center = false
	foco.border_color = Tokens.FOCO_NO_ESCURO if selecionado else Tokens.FOCO_NO_CLARO
	foco.set_border_width_all(3)
	foco.set_corner_radius_all(20)
	foco.set_expand_margin_all(4.0)
	add_theme_stylebox_override("focus", foco)
	if _rotulo != null:
		_rotulo.add_theme_color_override("font_color", Tokens.TEXTO_NO_ESCURO if selecionado else Tokens.TEXTO_NO_CLARO)
