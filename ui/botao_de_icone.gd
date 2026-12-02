class_name BotaoDeIcone
extends Button
## Botão quadrado com um ícone e, se quiser, um nome embaixo. Fica verde quando
## `ativo` está ligado: é assim que a barra mostra a ferramenta em uso.

var ativo := false:
	set(valor):
		ativo = valor
		_aplicar_estilo()

var _rotulo: Label
var _raio := 18


func _init(nome_do_icone: String = "", texto: String = "", lado: float = 72.0, lado_do_icone: float = 40.0) -> void:
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(lado, lado)
	_raio = roundi(lado * 0.26)

	var coluna := VBoxContainer.new()
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.alignment = BoxContainer.ALIGNMENT_CENTER
	coluna.add_theme_constant_override("separation", 0)
	add_child(coluna)
	coluna.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	coluna.offset_bottom = -4.0

	if nome_do_icone != "":
		var figura := Estilo.imagem(Estilo.icone(nome_do_icone), lado_do_icone)
		figura.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		coluna.add_child(figura)
	if texto != "":
		_rotulo = Estilo.rotulo(texto, 13, Estilo.MARROM, true)
		_rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		coluna.add_child(_rotulo)
	_aplicar_estilo()


func _aplicar_estilo() -> void:
	var cor := Estilo.VERDE if ativo else Estilo.CREME
	var labio := Estilo.VERDE_ESCURO if ativo else Estilo.AREIA
	add_theme_stylebox_override("normal", Estilo.caixa(cor, _raio, 4, labio))
	add_theme_stylebox_override("hover", Estilo.caixa(cor.lightened(0.08) if ativo else Color.WHITE, _raio, 4, labio))
	add_theme_stylebox_override("pressed", Estilo.caixa(cor.darkened(0.06), _raio, 2, labio))
	add_theme_stylebox_override("disabled", Estilo.caixa(Estilo.CREME_ESCURO, _raio, 4, labio))
	if _rotulo != null:
		_rotulo.add_theme_color_override("font_color", Color.WHITE if ativo else Estilo.MARROM)
