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
var _coluna: VBoxContainer
var _figura: TextureRect


func _init(nome_do_icone: String = "", texto: String = "", lado: float = 72.0, lado_do_icone: float = 40.0) -> void:
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(lado, lado)
	_raio = roundi(lado * 0.26)

	var coluna := VBoxContainer.new()
	_coluna = coluna
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.alignment = BoxContainer.ALIGNMENT_CENTER
	coluna.add_theme_constant_override("separation", 0)
	add_child(coluna)
	coluna.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	coluna.offset_bottom = -4.0

	if nome_do_icone != "":
		_figura = Estilo.imagem(Estilo.icone(nome_do_icone), lado_do_icone)
		_figura.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		coluna.add_child(_figura)
	if texto != "":
		_rotulo = Estilo.rotulo(texto, 13, Estilo.MARROM, true)
		_rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		coluna.add_child(_rotulo)
	_aplicar_estilo()


## Troca a figura do botão (ou põe uma, se ele nasceu sem ícone).
func definir_figura(textura: Texture2D, lado: float) -> void:
	if _figura == null:
		_figura = Estilo.imagem(textura, lado)
		_figura.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_coluna.add_child(_figura)
		_coluna.move_child(_figura, 0)
		return
	_figura.texture = textura


## A figura que o botão mostra, ou nulo se ele não tem.
func figura() -> Texture2D:
	return _figura.texture if _figura != null else null


func definir_texto(texto: String) -> void:
	if _rotulo != null:
		_rotulo.text = texto


func _aplicar_estilo() -> void:
	var cor := Estilo.VERDE if ativo else Estilo.CREME
	var labio := Estilo.VERDE_ESCURO if ativo else Estilo.AREIA
	add_theme_stylebox_override("normal", Estilo.caixa(cor, _raio, 4, labio))
	add_theme_stylebox_override("hover", Estilo.caixa(cor.lightened(0.08) if ativo else Color.WHITE, _raio, 4, labio))
	add_theme_stylebox_override("pressed", Estilo.caixa(cor.darkened(0.06), _raio, 2, labio))
	add_theme_stylebox_override("disabled", Estilo.caixa(Estilo.CREME_ESCURO, _raio, 4, labio))
	if _rotulo != null:
		_rotulo.add_theme_color_override("font_color", Color.WHITE if ativo else Estilo.MARROM)
