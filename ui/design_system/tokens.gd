class_name Tokens
extends RefCounted
## Tokens do tema "Modern Organic - Soft Matte & Gold Accents" (direção de arte
## em docs/ui/COLHEITA_ART_DIRECTION_UI.md). Tudo o que é cor, tamanho de
## letra, raio, espaço e tempo de animação da interface sai daqui.
##
## A direção de arte mede em 1920 x 1080. O jogo desenha a interface em
## 1280 x 720 lógicos (o Godot estica para a janela), então as medidas daqui já
## estão em pixels lógicos: `px(188)` devolve o tamanho do documento convertido.

# --- Superfícies e texto ---
const CREME := Color("e4c59c")
const CREME_TOPO := Color("eed2b5")
const CREME_BASE := Color("e0c098")
const CARD := Color("f1dbb9")
const CARD_TOPO := Color("f4e0c1")
const CARD_BASE := Color("e8d1b2")
const CREME_SOMBRA := Color("b99b73")
const BRILHO := Color("fff2d9")
const FLORESTA := Color("304b36")
const FLORESTA_TOPO := Color("3e5038")
const FLORESTA_BASE := Color("243d2a")
const HUD := Color("313b1f")
const HUD_TOPO := Color("394425")
const HUD_BASE := Color("29321e")
const TEXTO_NO_CLARO := Color("492b14")
const TEXTO_NO_ESCURO := Color("fff6e7")
const TEXTO_FRACO_NO_CLARO := Color("6d5036")
const TEXTO_FRACO_NO_ESCURO := Color("e4d8bf")

# --- Ação, moedas e estados ---
const ACAO_TOPO := Color("579440")
const ACAO_MEIO := Color("326b32")
const ACAO_BASE := Color("234929")
const SELECIONADO := Color("39563a")
const SELECIONADO_ARO := Color("ffe5a0")
const XP := Color("88d82f")
const XP_TRILHO := Color("283521")
const OURO := Color("d6a344")
const OURO_BRILHO := Color("ffe5a0")
const OURO_SOMBRA := Color("a6752c")
const PRECO_TOPO := Color("f7cb70")
const PRECO_BASE := Color("edb64d")
const MOEDA := Color("f6c344")
const GEMA := Color("20cdbd")
const PERIGO := Color("e83a35")
const PERIGO_ESCURO := Color("a8231f")
const SUCESSO := Color("326b32")
const AVISO := Color("d29b35")
const INFO := Color("397d87")
const FOCO_NO_ESCURO := Color("ffe5a0")
const FOCO_NO_CLARO := Color("355d37")
## Sombra quente das peças: nunca preto puro.
const SOMBRA := Color("49351e")
## Véu atrás das janelas: no máximo 12%, para a fazenda continuar à vista.
const VEU := Color(0.16, 0.11, 0.05, 0.12)

## Aro metálico (Gold Bevel), de cima para baixo.
const OURO_CORES: Array[Color] = [Color("fff2c3"), Color("e7c47a"), Color("d6a344"), Color("a6752c"), Color("f3d18c")]
const OURO_PARADAS: Array[float] = [0.0, 0.25, 0.55, 0.8, 1.0]

# --- Letras (pixels lógicos, já convertidos de 1080p) ---
const LETRA_TITULO_DE_JANELA := 37
const LETRA_SECAO := 24
const LETRA_CTA := 30
const LETRA_ITEM := 22
const LETRA_PRECO := 25
const LETRA_CONTADOR := 24
const LETRA_NIVEL := 23
const LETRA_FERRAMENTA := 20
const LETRA_CORPO := 16
const LETRA_LEGENDA := 14
const LETRA_SELO := 18

const PESO_MEDIO := 500
const PESO_SEMI := 600
const PESO_FORTE := 700
const PESO_EXTRA := 800

# --- Raios, espaços e medidas ---
const RAIO_PAINEL := 29.0
const RAIO_CARD := 20.0
const RAIO_FERRAMENTA := 21.0
## Raio de cápsula: metade da altura, seja ela qual for.
const CAPSULA := -1.0
const ESPACOS: Array[int] = [4, 8, 12, 16, 24, 32, 48, 64]
const LADO_DA_FERRAMENTA := 125.0
const ALTURA_DO_CTA := 66.0
const ALTURA_DA_PLACA := 66.0
const ALTURA_DO_CONTADOR := 44.0
const LADO_DO_SELO := 34.0

# --- Movimento (segundos) ---
const TEMPO_HOVER := 0.12
const TEMPO_APERTO := 0.08
const TEMPO_SOLTURA := 0.15
const TEMPO_SELECAO := 0.16
const TEMPO_ABRIR := 0.22
const TEMPO_FECHAR := 0.16
const TEMPO_XP := 0.4
const TEMPO_CONTADOR := 0.5
const TEMPO_SELO := 0.25
const ESCALA_HOVER := 1.02
const ESCALA_APERTO := 0.97

const CAMINHO_DA_FONTE := "res://assets/ui/fontes/Nunito.ttf"
const CAMINHO_DOS_ICONES_3D := "res://assets/ui/icones3d/%s.png"

static var _fontes: Dictionary = {}
static var _icones: Dictionary = {}


## Converte uma medida da direção de arte (1920 x 1080) para pixels lógicos.
static func px(medida_em_1080: float) -> float:
	return medida_em_1080 * 2.0 / 3.0


## A Nunito no peso pedido (500, 600, 700 ou 800), com números tabulares.
static func fonte(peso: int = PESO_EXTRA) -> Font:
	if not _fontes.has(peso):
		var variacao := FontVariation.new()
		variacao.base_font = load(CAMINHO_DA_FONTE) as Font
		var servidor := TextServerManager.get_primary_interface()
		variacao.variation_opentype = {servidor.name_to_tag("wght"): peso}
		variacao.opentype_features = {servidor.name_to_tag("tnum"): 1}
		_fontes[peso] = variacao
	return _fontes[peso]


## Ícone 3D pré-renderizado (assets/ui/icones3d), ou nulo se não existe.
static func icone_3d(nome: String) -> Texture2D:
	if not _icones.has(nome):
		var caminho := CAMINHO_DOS_ICONES_3D % nome
		_icones[nome] = load(caminho) as Texture2D if ResourceLoader.exists(caminho) else null
	return _icones[nome]


## Ícone de produto de cada cultura (a espiga, a cenoura), no estilo da
## interface. Cultura sem ícone devolve nulo e quem chama usa a foto do modelo.
const ICONES_DAS_CULTURAS := {
	"milho": "crop_corn", "alface": "crop_lettuce", "rabanete": "crop_radish", "cenoura": "crop_carrot",
	"tomate": "crop_tomato", "batata": "crop_potato", "morango": "crop_strawberry", "trigo": "crop_wheat",
	"abobora": "crop_pumpkin", "arroz": "crop_rice",
}


static func icone_de_cultura(id: String) -> Texture2D:
	return icone_3d(String(ICONES_DAS_CULTURAS.get(id, "")))
