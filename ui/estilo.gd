class_name Estilo
extends RefCounted
## Cores e peças visuais das janelas que ainda não migraram para o design
## system Modern Organic (`Tokens`, `MaterialDeUI`, `Pecas`). A paleta e a
## fonte já são as novas; as peças novas nascem em ui/components.
## Os ícones saem de assets/ui/icones (ver assets/MANIFESTO.md).

const CREME := Color("f4e0c1")
const CREME_ESCURO := Color("e8d1b2")
const PALHA := Color("eed2b5")
const AREIA := Color("c9ab82")
const BORDA := Color("e0c098")
const MARROM := Color("5c391c")
const MARROM_ESCURO := Color("492b14")
const CINZA := Color("6d5036")
const VERDE := Color("326b32")
const VERDE_ESCURO := Color("234929")
const VERDE_CLARO := Color("dbe8c4")
const VERDE_TEXTO := Color("2c5f2d")
const GRAMA := Color("bfe3a0")
const CORAL := Color("e83a35")
const CORAL_ESCURO := Color("a8231f")
const SOL := Color("f7cb70")
const SOL_ESCURO := Color("c9952a")
const TOLDO_CLARO := Color("fff6e7")
const VEU := Color(0.13, 0.18, 0.09, 0.62)

const CAMINHO_DOS_ICONES := "res://assets/ui/icones/%s.png"

static var _icones: Dictionary = {}


static func icone(nome: String) -> Texture2D:
	if not _icones.has(nome):
		_icones[nome] = load(CAMINHO_DOS_ICONES % nome) as Texture2D
	return _icones[nome]


## A fonte dos títulos e botões: Nunito em peso 800.
static func fonte_forte() -> Font:
	return Tokens.fonte(Tokens.PESO_EXTRA)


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


## Botão de texto. A cor escolhe o material: verde é a ação principal,
## coral é a ação sem volta e o resto é botão secundário creme.
static func botao_de_texto(texto: String, cor: Color, _cor_do_labio: Color, cor_do_texto: Color) -> Button:
	var botao := Button.new()
	botao.text = texto
	botao.focus_mode = Control.FOCUS_NONE
	botao.custom_minimum_size = Vector2(0.0, 46.0)
	botao.add_theme_font_override("font", fonte_forte())
	botao.add_theme_font_size_override("font_size", 18)
	var tipo := "secundario"
	if cor.is_equal_approx(VERDE) or cor.is_equal_approx(VERDE_ESCURO):
		tipo = "acao"
	elif cor.is_equal_approx(CORAL) or cor.is_equal_approx(CORAL_ESCURO):
		tipo = "perigo"
	var cor_final := cor_do_texto if tipo == "secundario" or tipo == "ouro" else Tokens.TEXTO_NO_ESCURO
	if cor.is_equal_approx(SOL):
		tipo = "ouro"
		cor_final = Tokens.TEXTO_NO_CLARO
	for estado: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		botao.add_theme_color_override(estado, cor_final)
	botao.add_theme_color_override("font_disabled_color", Color("8f8674"))
	for estado: String in ["normal", "hover", "pressed", "disabled"]:
		botao.add_theme_stylebox_override(estado, material_de_botao(tipo, estado))
	Pecas.dar_vida(botao)
	return botao


## O material de um botão de texto, por tipo ("acao", "perigo", "ouro" ou
## "secundario") e estado.
static func material_de_botao(tipo: String, estado: String) -> StyleBox:
	var material: MaterialDeUI
	match tipo:
		"acao":
			material = MaterialDeUI.acao(estado)
		"perigo":
			material = MaterialDeUI.perigo(estado if estado != "disabled" else "normal")
		"ouro":
			material = MaterialDeUI.preco()
		_:
			material = MaterialDeUI.secundario(estado)
	return material.com_margem(20.0, 6.0)
