class_name CartaoFlutuante
extends Control
## Base dos avisos que ficam por cima do jogo (sessão de convidado, tela de
## saída): véu que desfoca a fazenda e um cartão creme no centro. Quem herda
## põe o conteúdo em `_corpo`.

const SHADER_DO_VEU := preload("res://shaders/veu_desfocado.gdshader")

var _corpo: VBoxContainer
var _painel: PanelContainer


func _init(largura: float = 460.0) -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# O véu segura os toques: o jogo de trás não reage enquanto o cartão está aberto.
	var veu := ColorRect.new()
	veu.name = "Veu"
	veu.color = Estilo.VEU
	var material_do_veu := ShaderMaterial.new()
	material_do_veu.shader = SHADER_DO_VEU
	veu.material = material_do_veu
	veu.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(veu)
	veu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var centro := CenterContainer.new()
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var estilo := Estilo.com_margem(Estilo.caixa(Estilo.CREME, 28, 3, Estilo.BORDA), 32.0, 30.0)
	estilo.shadow_color = Color(0.12, 0.16, 0.07, 0.32)
	estilo.shadow_size = 28
	estilo.shadow_offset = Vector2(0.0, 12.0)
	_painel = Estilo.painel(estilo)
	_painel.name = "Painel"
	_painel.custom_minimum_size.x = largura
	centro.add_child(_painel)

	_corpo = VBoxContainer.new()
	_corpo.add_theme_constant_override("separation", 20)
	_painel.add_child(_corpo)


func aberta() -> bool:
	return visible


# --- Peças ---

## Quadrado arredondado com um ícone, como o selo no alto do cartão.
static func selo(nome_do_icone: String, cor: Color, lado: float = 52.0, cor_do_labio: Color = Color.TRANSPARENT) -> PanelContainer:
	var estilo := Estilo.caixa(cor, roundi(lado * 0.34), 3 if cor_do_labio.a > 0.0 else 0, cor_do_labio)
	var caixa := Estilo.painel(Estilo.com_margem(estilo, lado * 0.17, lado * 0.17))
	caixa.custom_minimum_size = Vector2(lado, lado)
	caixa.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	caixa.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	caixa.add_child(Estilo.imagem(Estilo.icone(nome_do_icone), lado * 0.66))
	return caixa


## Etiqueta em pílula, com letras espaçadas.
static func etiqueta(texto: String) -> PanelContainer:
	var caixa := Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.CREME_ESCURO, 14), 12.0, 5.0))
	caixa.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var rotulo := Estilo.rotulo(texto.to_upper(), 13, Color("6b4a1e"), true)
	caixa.add_child(rotulo)
	return caixa


static func titulo(texto: String, tamanho: int = 28) -> Label:
	var rotulo := Estilo.rotulo(texto, tamanho, Estilo.MARROM_ESCURO, true)
	rotulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return rotulo


static func paragrafo(texto: String, tamanho: int = 17) -> Label:
	var rotulo := Estilo.rotulo(texto, tamanho, Color("5c523f"))
	rotulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rotulo.add_theme_constant_override("line_spacing", 4)
	return rotulo


static func botao_principal(texto: String) -> Button:
	var botao := Estilo.botao_de_texto(texto, Estilo.VERDE_TEXTO, Color("1f4c10"), Color.WHITE)
	botao.custom_minimum_size.y = 54.0
	for estado: String in ["normal", "hover", "pressed"]:
		(botao.get_theme_stylebox(estado) as StyleBoxFlat).set_corner_radius_all(16)
	return botao


## Botão só com contorno, para a segunda escolha.
static func botao_de_contorno(texto: String) -> Button:
	var botao := Estilo.botao_de_texto(texto, Color.TRANSPARENT, Estilo.AREIA, Estilo.MARROM_ESCURO)
	botao.custom_minimum_size.y = 50.0
	botao.add_theme_font_size_override("font_size", 17)
	botao.add_theme_stylebox_override("normal", Estilo.com_margem(Estilo.caixa_com_borda(Color(1, 1, 1, 0), 16, Estilo.AREIA, 2), 20.0, 8.0))
	botao.add_theme_stylebox_override("hover", Estilo.com_margem(Estilo.caixa_com_borda(Estilo.PALHA, 16, Estilo.AREIA, 2), 20.0, 8.0))
	botao.add_theme_stylebox_override("pressed", Estilo.com_margem(Estilo.caixa_com_borda(Estilo.CREME_ESCURO, 16, Estilo.AREIA, 2), 20.0, 8.0))
	return botao


## Texto que se toca, sem caixa.
static func botao_de_texto_solto(texto: String) -> Button:
	var botao := Button.new()
	botao.text = texto
	botao.flat = true
	botao.focus_mode = Control.FOCUS_NONE
	botao.custom_minimum_size.y = 44.0
	botao.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	botao.add_theme_font_override("font", Estilo.fonte_forte())
	botao.add_theme_font_size_override("font_size", 16)
	botao.add_theme_color_override("font_color", Estilo.MARROM)
	botao.add_theme_color_override("font_hover_color", Estilo.MARROM_ESCURO)
	botao.add_theme_color_override("font_pressed_color", Estilo.MARROM_ESCURO)
	for estado: String in ["normal", "hover", "pressed", "focus"]:
		botao.add_theme_stylebox_override(estado, StyleBoxEmpty.new())
	return botao
