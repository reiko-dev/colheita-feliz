class_name CardDeItem
extends Button
## Card de item da loja: ícone 3D, nome e cápsula de preço. Todos do mesmo
## tamanho; o escolhido ganha aro verde sem mudar de altura, e o trancado ganha
## um cadeado sobre o ícone e diz o motivo, sem passar da largura do card.

var escolhido := false:
	set(valor):
		escolhido = valor
		_aplicar()

var _figura: TextureRect
var _base: TextureRect


func _init(icone: Texture2D = null, nome: String = "", valor: String = "", moeda: Texture2D = null, motivo_da_tranca: String = "", lado: Vector2 = Vector2(163.0, 199.0)) -> void:
	custom_minimum_size = lado
	var coluna := VBoxContainer.new()
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.alignment = BoxContainer.ALIGNMENT_CENTER
	coluna.add_theme_constant_override("separation", 2)
	add_child(coluna)
	coluna.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	# O produto fica num nicho; com `definir_base`, assenta numa tábua de madeira.
	var nicho := Control.new()
	nicho.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nicho.custom_minimum_size = Vector2(lado.y * 0.48, lado.y * 0.48)
	nicho.size_flags_vertical = Control.SIZE_EXPAND_FILL
	coluna.add_child(nicho)
	_base = Pecas.imagem(null, 0.0)
	_base.visible = false
	nicho.add_child(_base)
	_figura = Pecas.imagem(icone, 0.0)
	nicho.add_child(_figura)
	_figura.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rotulo := Pecas.rotulo(nome, Tokens.LETRA_ITEM if lado.x >= 150.0 else 18)
	rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if lado.x < 150.0 and nome.length() > 9:
		# Nome comprido em card estreito: letra menor, em até duas linhas.
		rotulo.add_theme_font_size_override("font_size", 14)
		rotulo.add_theme_constant_override("line_spacing", -3)
		rotulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rotulo.max_lines_visible = 2
		rotulo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	else:
		rotulo.clip_text = true
	coluna.add_child(rotulo)
	if motivo_da_tranca != "":
		# Indisponível: o ícone fica com a cor cheia e ganha um cadeado dourado
		# no canto; embaixo, o motivo numa pílula do tamanho da de preço.
		var selo := Pecas.painel(MaterialDeUI.preco().com_margem(5.0, 5.0))
		selo.name = "Cadeado"
		selo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		selo.add_child(Pecas.imagem(Estilo.icone("cadeado"), 22.0 if lado.x >= 150.0 else 18.0))
		nicho.add_child(selo)
		selo.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE)
		selo.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		selo.position.x -= 2.0
		var faixa := Pecas.painel(MaterialDeUI.rebaixo(100.0).com_margem(8.0, 3.0))
		faixa.name = "Tranca"
		faixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
		faixa.custom_minimum_size.x = lado.x * 0.72
		faixa.clip_contents = true
		var motivo := Pecas.rotulo(motivo_da_tranca, Tokens.LETRA_CORPO if lado.x >= 150.0 else 15, Tokens.TEXTO_NO_CLARO)
		motivo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		motivo.clip_text = true
		motivo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		motivo.size_flags_vertical = Control.SIZE_EXPAND_FILL
		motivo.custom_minimum_size.x = 0.0
		faixa.add_child(motivo)
		# Uma pílula de preço invisível embaixo dá a mesma altura dos outros
		# cards, para o nome não descer.
		var lugar := MarginContainer.new()
		lugar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lugar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var molde := Pecas.preco("0", moeda, Tokens.LETRA_PRECO if lado.x >= 150.0 else 20)
		molde.modulate.a = 0.0
		lugar.add_child(molde)
		lugar.add_child(faixa)
		coluna.add_child(lugar)
	else:
		var pilula := Pecas.preco(valor, moeda, Tokens.LETRA_PRECO if lado.x >= 150.0 else 20)
		pilula.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pilula.custom_minimum_size.x = lado.x * 0.72
		coluna.add_child(pilula)
	Pecas.dar_vida(self)
	_aplicar()


## Tábua (ou outro apoio) desenhada embaixo do produto, como na banca da feira.
func definir_base(textura: Texture2D) -> void:
	_base.texture = textura
	_base.visible = textura != null
	_base.anchor_left = 0.12
	_base.anchor_right = 0.88
	_base.anchor_top = 0.62
	_base.anchor_bottom = 1.04
	_base.offset_left = 0.0
	_base.offset_right = 0.0
	_base.offset_top = 0.0
	_base.offset_bottom = 0.0
	# O produto sobe um pouco para pousar no meio da tábua.
	_figura.anchor_bottom = 0.9 if textura != null else 1.0


func _aplicar() -> void:
	for estado: String in ["normal", "hover", "pressed"]:
		var material := MaterialDeUI.card_escolhido() if escolhido else MaterialDeUI.card()
		if estado == "hover" and not escolhido:
			material.cores = [Color("f9e8cc"), Color("eedabb")]
		add_theme_stylebox_override(estado, material)
