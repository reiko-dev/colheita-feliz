class_name BotaoDeFerramenta
extends Button
## Botão da barra de ferramentas: ícone 3D em cima, nome embaixo. Creme quando
## neutro; verde-floresta com aro dourado quando `selecionado`. O selo vermelho
## do canto só aparece com um número de verdade (`definir_selo`).

var selecionado := false:
	set(valor):
		if selecionado == valor:
			return
		selecionado = valor
		_aplicar()

var _figura: TextureRect
var _rotulo: Label
var _selo: PanelContainer
var _lado := Tokens.LADO_DA_FERRAMENTA


func _init(icone: Texture2D = null, texto: String = "", lado: float = Tokens.LADO_DA_FERRAMENTA) -> void:
	_lado = lado
	custom_minimum_size = Vector2(lado, lado)
	var coluna := VBoxContainer.new()
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.alignment = BoxContainer.ALIGNMENT_CENTER
	coluna.add_theme_constant_override("separation", roundi(lado * -0.02))
	add_child(coluna)
	coluna.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	coluna.offset_top = lado * 0.05
	coluna.offset_bottom = -lado * 0.07
	_figura = Pecas.imagem(icone, lado * 0.56)
	_figura.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	coluna.add_child(_figura)
	_rotulo = Pecas.rotulo(texto, roundi(Tokens.LETRA_FERRAMENTA * lado / Tokens.LADO_DA_FERRAMENTA))
	_rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rotulo.visible = texto != ""
	coluna.add_child(_rotulo)
	Pecas.dar_vida(self)
	_aplicar()


func definir_figura(textura: Texture2D) -> void:
	_figura.texture = textura


func figura() -> Texture2D:
	return _figura.texture


func definir_texto(texto: String) -> void:
	_rotulo.text = texto
	_rotulo.visible = texto != ""


## Número no canto de cima à direita. Zero ou menos esconde o selo.
func definir_selo(quantos: int) -> void:
	if quantos <= 0:
		if _selo != null:
			_selo.visible = false
		return
	if _selo == null:
		_selo = Pecas.selo("")
		add_child(_selo)
	(_selo.get_node("Valor") as Label).text = str(quantos)
	_selo.visible = true
	_selo.reset_size()
	_selo.position = Vector2(_lado - _selo.size.x * 0.72, -_selo.size.y * 0.28)
	# Pulso curto para avisar que o número mudou.
	if is_inside_tree():
		_selo.pivot_offset = _selo.size * 0.5
		var tween := _selo.create_tween()
		tween.tween_property(_selo, "scale", Vector2.ONE * 1.15, Tokens.TEMPO_SELO * 0.5).set_trans(Tween.TRANS_SINE)
		tween.tween_property(_selo, "scale", Vector2.ONE, Tokens.TEMPO_SELO * 0.5).set_trans(Tween.TRANS_SINE)


func selo_mostrado() -> int:
	return int((_selo.get_node("Valor") as Label).text) if _selo != null and _selo.visible else 0


func _aplicar() -> void:
	var raio := Tokens.RAIO_FERRAMENTA * _lado / Tokens.LADO_DA_FERRAMENTA
	for estado: String in ["normal", "hover", "pressed", "disabled"]:
		var material := MaterialDeUI.ferramenta_selecionada(estado) if selecionado else MaterialDeUI.ferramenta(estado)
		material.raio = raio
		add_theme_stylebox_override(estado, material)
	var foco := StyleBoxFlat.new()
	foco.draw_center = false
	foco.border_color = Tokens.FOCO_NO_CLARO if not selecionado else Tokens.FOCO_NO_ESCURO
	foco.set_border_width_all(3)
	foco.set_corner_radius_all(roundi(raio) + 4)
	foco.set_expand_margin_all(4.0)
	add_theme_stylebox_override("focus", foco)
	if _rotulo != null:
		_rotulo.add_theme_color_override("font_color", Tokens.TEXTO_NO_ESCURO if selecionado else Tokens.TEXTO_NO_CLARO)
	if _figura != null:
		_figura.modulate = Color(1, 1, 1, 0.45) if disabled else Color.WHITE
