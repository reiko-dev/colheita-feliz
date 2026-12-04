class_name JanelaBase
extends Control
## Base das janelas da Fase 3 (roleta, rankings, Season e loja de Gemas): véu,
## painel creme, cabeçalho com ícone, título e fechar. Quem herda põe o
## conteúdo em `_corpo`.
##
## As janelas não conhecem regras nem servidor: mostram o que a cena manda e
## avisam por sinal o que o jogador pediu.

signal fechou

## Nomes para escrever prêmios: {"cultura:milho": "Milho", "objeto:lamparina":
## "Lamparina"}. A cena preenche uma vez.
static var nomes: Dictionary = {}

var _corpo: VBoxContainer
var _cabecalho: HBoxContainer
var _titulo: Label


func _init(nome_do_icone: String = "estrela", titulo: String = "", largura: float = 820.0, altura: float = 600.0) -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var veu := ColorRect.new()
	veu.name = "Veu"
	veu.color = Estilo.VEU
	veu.mouse_filter = Control.MOUSE_FILTER_STOP
	veu.gui_input.connect(_ao_tocar_no_veu)
	add_child(veu)
	veu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var centro := CenterContainer.new()
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var painel := Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.CREME, 28, 6), 26.0, 20.0))
	painel.name = "Painel"
	painel.custom_minimum_size = Vector2(largura, altura)
	centro.add_child(painel)

	_corpo = VBoxContainer.new()
	_corpo.add_theme_constant_override("separation", 12)
	painel.add_child(_corpo)

	_cabecalho = HBoxContainer.new()
	_cabecalho.add_theme_constant_override("separation", 14)
	_corpo.add_child(_cabecalho)
	_cabecalho.add_child(Estilo.imagem(Estilo.icone(nome_do_icone), 46.0))
	_titulo = Estilo.rotulo(titulo, 28, Estilo.MARROM_ESCURO, true)
	_titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cabecalho.add_child(_titulo)
	var fechar_botao := BotaoDeIcone.new("fechar", "", 46.0, 24.0)
	fechar_botao.name = "Fechar"
	fechar_botao.tooltip_text = Textos.t("comum.fechar")
	fechar_botao.pressed.connect(fechar)
	_cabecalho.add_child(fechar_botao)


func abrir() -> void:
	visible = true


func fechar() -> void:
	if not visible or not _pode_fechar():
		return
	visible = false
	fechou.emit()


func aberta() -> bool:
	return visible


## Quem herda pode segurar a janela aberta (durante um anúncio, por exemplo).
func _pode_fechar() -> bool:
	return true


func _ao_tocar_no_veu(evento: InputEvent) -> void:
	var botao := evento as InputEventMouseButton
	if botao != null and botao.pressed and botao.button_index == MOUSE_BUTTON_LEFT:
		fechar()


# --- Peças ---

static func limpar(caixa: Node) -> void:
	for filho in caixa.get_children():
		caixa.remove_child(filho)
		filho.queue_free()


## Uma lista com rolagem, dentro de `pai`.
static func lista_com_rolagem(pai: Control) -> VBoxContainer:
	var rolagem := ScrollContainer.new()
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pai.add_child(rolagem)
	var lista := VBoxContainer.new()
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista.add_theme_constant_override("separation", 8)
	rolagem.add_child(lista)
	return lista


## Botão de aba em pílula: verde quando é a aba atual.
static func aba(texto: String, ativa: bool, largura: float = 120.0) -> Button:
	var botao := Button.new()
	botao.text = texto
	botao.focus_mode = Control.FOCUS_NONE
	botao.custom_minimum_size = Vector2(largura, 40.0)
	botao.add_theme_font_override("font", Estilo.fonte_forte())
	botao.add_theme_font_size_override("font_size", 16)
	var cor := Estilo.VERDE if ativa else Estilo.CREME_ESCURO
	for estado: String in ["normal", "hover", "pressed"]:
		botao.add_theme_stylebox_override(estado, Estilo.com_margem(Estilo.caixa(cor, 14), 12.0, 4.0))
	for estado: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		botao.add_theme_color_override(estado, Color.WHITE if ativa else Estilo.MARROM)
	return botao


static func aviso(texto: String, altura: float = 120.0) -> Label:
	var rotulo := Estilo.rotulo(texto, 17, Estilo.CINZA)
	rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rotulo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rotulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rotulo.custom_minimum_size.y = altura
	return rotulo


## Faixa de aviso de modo de teste: sempre que algo na tela é simulado.
static func faixa_de_teste(texto: String) -> PanelContainer:
	var faixa := Estilo.painel(Estilo.com_margem(Estilo.caixa_com_borda(Color("fff1c9"), 12, Estilo.SOL_ESCURO, 2), 14.0, 6.0))
	faixa.name = "FaixaDeTeste"
	var rotulo := Estilo.rotulo(texto, 14, Estilo.MARROM_ESCURO, true)
	rotulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	faixa.add_child(rotulo)
	return faixa


static func caixa_de_linha(apagada: bool = false, destaque: bool = false) -> PanelContainer:
	var cor := Estilo.CREME_ESCURO if apagada else (Estilo.VERDE_CLARO if destaque else Estilo.PALHA)
	return Estilo.painel(Estilo.com_margem(Estilo.caixa(cor, 14), 16.0, 10.0))


static func barra(valor: float, maximo: float) -> ProgressBar:
	var nova := ProgressBar.new()
	nova.show_percentage = false
	nova.custom_minimum_size = Vector2(0.0, 12.0)
	nova.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nova.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nova.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nova.max_value = maxf(1.0, maximo)
	nova.value = valor
	nova.add_theme_stylebox_override("background", Estilo.caixa(Estilo.CREME_ESCURO, 6))
	nova.add_theme_stylebox_override("fill", Estilo.caixa(Estilo.VERDE, 6))
	return nova


static func tempo_por_extenso(segundos: float) -> String:
	if segundos < 60.0:
		return Textos.t("formas.segundos", maxi(1, ceili(segundos)))
	if segundos < 3600.0:
		return Textos.t("formas.minutos_curto", ceili(segundos / 60.0))
	if segundos < 86400.0 * 2.0:
		return Textos.t("formas.horas", ceili(segundos / 3600.0))
	return Textos.t("formas.dias", ceili(segundos / 86400.0))


## Número com ponto de milhar: 1234567 vira "1.234.567".
static func numero(valor: int) -> String:
	var texto := str(absi(valor))
	var partes: Array[String] = []
	while texto.length() > 3:
		partes.push_front(texto.right(3))
		texto = texto.left(texto.length() - 3)
	partes.push_front(texto)
	return ("-" if valor < 0 else "") + ".".join(partes)


## Preço em reais: 490 vira "R$ 4,90".
static func preco(centavos: int) -> String:
	@warning_ignore("integer_division")
	return "R$ %s,%02d" % [numero(centavos / 100), centavos % 100]


## Um conjunto de prêmios por extenso: "50 moedas, 2 Gemas e 3 sementes de milho".
static func itens_por_extenso(itens: Variant) -> String:
	if typeof(itens) != TYPE_DICTIONARY:
		return ""
	var dados: Dictionary = itens
	var partes: Array[String] = []
	var moedas := int(dados.get("moedas", 0))
	if moedas > 0:
		partes.append(Textos.t("formas.moeda_um") if moedas == 1 else Textos.t("formas.moeda_varias", moedas))
	var gemas := int(dados.get("gemas", 0))
	if gemas > 0:
		partes.append(Textos.t("premios.gema_um") if gemas == 1 else Textos.t("premios.gema_varias", gemas))
	var xp := int(dados.get("xp", 0))
	if xp > 0:
		partes.append(Textos.t("premios.xp", xp))
	var da_melhor := int(dados.get("sementes_da_melhor", 0))
	if da_melhor > 0:
		partes.append(Textos.t("premios.semente_da_melhor_um") if da_melhor == 1 else Textos.t("premios.sementes_da_melhor", da_melhor))
	var sementes: Variant = dados.get("sementes", {})
	if typeof(sementes) == TYPE_DICTIONARY:
		for cultura: String in sementes:
			partes.append(Textos.t("premios.sementes", [int(sementes[cultura]), String(nomes.get("cultura:" + cultura, cultura)).to_lower()]))
	var objetos: Variant = dados.get("objetos", {})
	if typeof(objetos) == TYPE_DICTIONARY:
		for objeto: String in objetos:
			partes.append(Textos.t("premios.objeto", [int(objetos[objeto]), String(nomes.get("objeto:" + objeto, objeto)).to_lower()]))
	var titulo := String(dados.get("titulo", ""))
	if titulo != "":
		partes.append(Textos.t("premios.titulo", titulo.replace("%s", "…")))
	if partes.is_empty():
		return ""
	if partes.size() == 1:
		return partes[0]
	return Textos.t("premios.e", [", ".join(partes.slice(0, -1)), partes[-1]])
