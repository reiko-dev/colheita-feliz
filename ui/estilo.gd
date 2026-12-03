class_name Estilo
extends RefCounted
## Cores e peças visuais da interface, no estilo "Feirinha": creme, marrom,
## verde e coral, com cantos bem redondos e um lábio embaixo dos botões.
## Os ícones saem de assets/ui/icones (ver assets/MANIFESTO.md).

const CREME := Color("fbf6ea")
const CREME_ESCURO := Color("f0e5cb")
const PALHA := Color("f6eedb")
const AREIA := Color("d9c79d")
const BORDA := Color("efe4c9")
const MARROM := Color("7a4a2a")
const MARROM_ESCURO := Color("4a2e1a")
const CINZA := Color("6b604a")
const VERDE := Color("3f8a24")
const VERDE_ESCURO := Color("2a5e17")
const VERDE_CLARO := Color("e5f3d8")
const VERDE_TEXTO := Color("2f6e1a")
const GRAMA := Color("bfe3a0")
const CORAL := Color("e0664c")
const CORAL_ESCURO := Color("b94a34")
const SOL := Color("f6c244")
const SOL_ESCURO := Color("c98f1a")
const TOLDO_CLARO := Color("fff4e0")
const VEU := Color(0.13, 0.18, 0.09, 0.62)

const CAMINHO_DOS_ICONES := "res://assets/ui/icones/%s.png"

static var _fonte_forte: FontVariation
static var _icones: Dictionary = {}


static func icone(nome: String) -> Texture2D:
	if not _icones.has(nome):
		_icones[nome] = load(CAMINHO_DOS_ICONES % nome) as Texture2D
	return _icones[nome]


## A fonte padrão engrossada, para títulos e botões.
static func fonte_forte() -> Font:
	if _fonte_forte == null:
		_fonte_forte = FontVariation.new()
		_fonte_forte.base_font = ThemeDB.fallback_font
		_fonte_forte.variation_embolden = 0.85
	return _fonte_forte


## Caixa de cantos redondos. `labio` é a faixa mais escura embaixo, em pixels.
static func caixa(cor: Color, raio: int, labio: int = 0, cor_do_labio: Color = AREIA) -> StyleBoxFlat:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = cor
	estilo.set_corner_radius_all(raio)
	estilo.anti_aliasing_size = 1.2
	if labio > 0:
		estilo.border_color = cor_do_labio
		estilo.border_width_bottom = labio
	return estilo


## Caixa com contorno por igual, sem lábio.
static func caixa_com_borda(cor: Color, raio: int, cor_da_borda: Color, largura: int) -> StyleBoxFlat:
	var estilo := caixa(cor, raio)
	estilo.border_color = cor_da_borda
	estilo.set_border_width_all(largura)
	return estilo


static func com_margem(estilo: StyleBoxFlat, horizontal: float, vertical: float) -> StyleBoxFlat:
	estilo.content_margin_left = horizontal
	estilo.content_margin_right = horizontal
	estilo.content_margin_top = vertical
	estilo.content_margin_bottom = vertical
	return estilo


static func painel(estilo: StyleBox) -> PanelContainer:
	var caixa_do_painel := PanelContainer.new()
	caixa_do_painel.add_theme_stylebox_override("panel", estilo)
	return caixa_do_painel


static func rotulo(texto: String, tamanho: int, cor: Color = MARROM, forte: bool = false) -> Label:
	var novo := Label.new()
	novo.text = texto
	novo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	novo.add_theme_font_size_override("font_size", tamanho)
	novo.add_theme_color_override("font_color", cor)
	if forte:
		novo.add_theme_font_override("font", fonte_forte())
	return novo


static func imagem(textura: Texture2D, lado: float) -> TextureRect:
	var figura := TextureRect.new()
	figura.texture = textura
	figura.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	figura.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	figura.custom_minimum_size = Vector2(lado, lado)
	figura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return figura


## Botão de texto com lábio. `cor` é o fundo e `cor_do_labio` a faixa de baixo.
static func botao_de_texto(texto: String, cor: Color, cor_do_labio: Color, cor_do_texto: Color) -> Button:
	var botao := Button.new()
	botao.text = texto
	botao.focus_mode = Control.FOCUS_NONE
	botao.custom_minimum_size = Vector2(0.0, 46.0)
	botao.add_theme_font_override("font", fonte_forte())
	botao.add_theme_font_size_override("font_size", 18)
	for estado: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		botao.add_theme_color_override(estado, cor_do_texto)
	botao.add_theme_color_override("font_disabled_color", CINZA)
	botao.add_theme_stylebox_override("normal", com_margem(caixa(cor, 14, 4, cor_do_labio), 20.0, 8.0))
	botao.add_theme_stylebox_override("hover", com_margem(caixa(cor.lightened(0.06), 14, 4, cor_do_labio), 20.0, 8.0))
	botao.add_theme_stylebox_override("pressed", com_margem(caixa(cor.darkened(0.08), 14, 2, cor_do_labio), 20.0, 8.0))
	botao.add_theme_stylebox_override("disabled", com_margem(caixa(Color("e9e1cc"), 14), 20.0, 8.0))
	return botao
