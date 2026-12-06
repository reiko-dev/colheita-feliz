class_name JanelaDeposito
extends Control
## Janela do depósito: o que está guardado, quanto cabe, quanto vale, a venda
## por produto e em lote, e o histórico das últimas transações.
##
## Não conhece as regras: mostra o que a cena manda e avisa o que o jogador
## pediu, por sinais.

signal pediu_venda(cultura: String, quantidade: int)
signal pediu_venda_total
signal pediu_melhoria
signal fechou

const LARGURA := 860.0
const ALTURA := 600.0
const LINHAS_DO_HISTORICO := 30

## Um item por produto: {id, nome, quantidade, preco, foto (Texture2D ou nulo)}.
var _itens: Array = []
var _capacidade := 0
var _historico: Array = []
## Nível do depósito e a próxima melhoria: {nivel, nivel_maximo, proxima, tem_moedas}.
var _melhoria: Dictionary = {}
## Quantidade escolhida para vender, por produto.
var _quantidades: Dictionary = {}
var _aba := "produtos"
var _materiais := ""

var _rotulo_da_ocupacao: Label
var _barra_da_ocupacao: ProgressBar
var _botao_produtos: Button
var _botao_historico: Button
var _lista: VBoxContainer
var _rodape: HBoxContainer
var _rolagem: ScrollContainer
var _faixa_da_melhoria: HBoxContainer


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# O véu fecha a janela quando o toque cai fora dela.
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
	painel.custom_minimum_size = Vector2(LARGURA, ALTURA)
	centro.add_child(painel)

	var corpo := VBoxContainer.new()
	corpo.add_theme_constant_override("separation", 12)
	painel.add_child(corpo)

	# Cabeçalho: título, ocupação e fechar.
	var cabecalho := HBoxContainer.new()
	cabecalho.add_theme_constant_override("separation", 14)
	corpo.add_child(cabecalho)
	cabecalho.add_child(Estilo.imagem(Estilo.icone("deposito"), 46.0))
	cabecalho.add_child(Estilo.rotulo(Textos.t("deposito.titulo"), 28, Estilo.MARROM_ESCURO, true))
	var ocupacao := VBoxContainer.new()
	ocupacao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ocupacao.alignment = BoxContainer.ALIGNMENT_CENTER
	ocupacao.add_theme_constant_override("separation", 2)
	cabecalho.add_child(ocupacao)
	_rotulo_da_ocupacao = Estilo.rotulo("", 15, Estilo.MARROM, true)
	_rotulo_da_ocupacao.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ocupacao.add_child(_rotulo_da_ocupacao)
	_barra_da_ocupacao = ProgressBar.new()
	_barra_da_ocupacao.show_percentage = false
	_barra_da_ocupacao.custom_minimum_size.y = 12.0
	_barra_da_ocupacao.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_barra_da_ocupacao.add_theme_stylebox_override("background", Estilo.caixa(Estilo.CREME_ESCURO, 6))
	ocupacao.add_child(_barra_da_ocupacao)
	var fechar_botao := BotaoDeIcone.new("fechar", "", 46.0, 24.0)
	fechar_botao.tooltip_text = Textos.t("comum.fechar")
	fechar_botao.pressed.connect(fechar)
	cabecalho.add_child(fechar_botao)

	# Nível da construção e o botão de melhorar.
	_faixa_da_melhoria = HBoxContainer.new()
	_faixa_da_melhoria.add_theme_constant_override("separation", 12)
	corpo.add_child(_faixa_da_melhoria)

	# Abas.
	var abas := HBoxContainer.new()
	abas.add_theme_constant_override("separation", 8)
	corpo.add_child(abas)
	_botao_produtos = _criar_aba(Textos.t("deposito.aba_produtos"), "produtos")
	abas.add_child(_botao_produtos)
	_botao_historico = _criar_aba(Textos.t("deposito.aba_historico"), "historico")
	abas.add_child(_botao_historico)

	_rolagem = ScrollContainer.new()
	_rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	corpo.add_child(_rolagem)
	_lista = VBoxContainer.new()
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_theme_constant_override("separation", 8)
	_rolagem.add_child(_lista)

	_rodape = HBoxContainer.new()
	_rodape.add_theme_constant_override("separation", 12)
	corpo.add_child(_rodape)


# --- O que a cena manda ---

## `itens`: um por produto guardado ou conhecido, {id, nome, quantidade, preco,
## foto}. `capacidade` 0 quer dizer sem limite. `historico`: transações de
## Farm.historico, da mais antiga para a mais nova, com "nome" já resolvido.
## "8 tábuas, 6 pregos": os materiais de obra do jogador. Eles não ocupam
## lugar no depósito.
func definir_materiais(texto: String) -> void:
	_materiais = texto


func texto_dos_materiais() -> String:
	return _materiais


func atualizar(itens: Array, capacidade: int, historico: Array, melhoria: Dictionary = {}) -> void:
	_melhoria = melhoria
	_itens = itens
	_capacidade = capacidade
	_historico = historico
	for item: Dictionary in _itens:
		var id := String(item["id"])
		var guardado := int(item.get("quantidade", 0))
		# A escolha acompanha o que existe: começa em tudo e nunca passa do guardado.
		if not _quantidades.has(id) or int(_quantidades[id]) > guardado or int(_quantidades[id]) <= 0:
			_quantidades[id] = guardado
	if visible:
		_reconstruir()


func abrir() -> void:
	_aba = "produtos"
	for item: Dictionary in _itens:
		_quantidades[String(item["id"])] = int(item.get("quantidade", 0))
	visible = true
	_reconstruir()


func fechar() -> void:
	if not visible:
		return
	visible = false
	fechou.emit()


func aberta() -> bool:
	return visible


## Mesmo efeito de tocar em "Vender tudo". A demonstração usa isso.
func vender_tudo() -> void:
	pediu_venda_total.emit()


## Mesmo efeito de tocar em "Melhorar".
func melhorar() -> void:
	pediu_melhoria.emit()


## Mesmo efeito de tocar em "Vender" na linha do produto.
func vender(cultura: String) -> void:
	var quantidade := int(_quantidades.get(cultura, 0))
	if quantidade > 0:
		pediu_venda.emit(cultura, quantidade)


func mostrar_aba(nome: String) -> void:
	_aba = nome
	_reconstruir()


## Centro da janela na tela, de onde as moedas da venda saem voando.
func ponto_central() -> Vector2:
	return get_global_rect().get_center()


# --- Montagem ---

func _criar_aba(texto: String, nome: String) -> Button:
	var botao := Button.new()
	botao.text = texto
	botao.focus_mode = Control.FOCUS_NONE
	botao.custom_minimum_size = Vector2(130.0, 40.0)
	botao.add_theme_font_override("font", Estilo.fonte_forte())
	botao.add_theme_font_size_override("font_size", 16)
	botao.pressed.connect(mostrar_aba.bind(nome))
	return botao


func _pintar_aba(botao: Button, ativa: bool) -> void:
	var cor := Estilo.VERDE if ativa else Estilo.CREME_ESCURO
	var cor_do_texto := Color.WHITE if ativa else Estilo.MARROM
	for estado: String in ["normal", "hover", "pressed"]:
		botao.add_theme_stylebox_override(estado, Estilo.caixa(cor, 14))
	for estado: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		botao.add_theme_color_override(estado, cor_do_texto)


func _reconstruir() -> void:
	var guardado := 0
	var valor := 0
	for item: Dictionary in _itens:
		guardado += int(item.get("quantidade", 0))
		valor += int(item.get("quantidade", 0)) * int(item.get("preco", 0))
	if _capacidade > 0:
		_rotulo_da_ocupacao.text = Textos.t("deposito.ocupacao", [guardado, _capacidade])
		_barra_da_ocupacao.max_value = _capacidade
		_barra_da_ocupacao.value = guardado
		var cheio := guardado >= _capacidade
		_barra_da_ocupacao.add_theme_stylebox_override("fill", Estilo.caixa(Estilo.CORAL if cheio else Estilo.VERDE, 6))
	else:
		_rotulo_da_ocupacao.text = Textos.t("deposito.ocupacao_sem_limite", guardado)
		_barra_da_ocupacao.max_value = 1
		_barra_da_ocupacao.value = 0
	_pintar_aba(_botao_produtos, _aba == "produtos")
	_pintar_aba(_botao_historico, _aba == "historico")

	_montar_melhoria()
	for filho in _lista.get_children():
		_lista.remove_child(filho)
		filho.queue_free()
	for filho in _rodape.get_children():
		_rodape.remove_child(filho)
		filho.queue_free()

	if _aba == "historico":
		_montar_historico()
		return

	var tem_produto := false
	for item: Dictionary in _itens:
		if int(item.get("quantidade", 0)) > 0:
			tem_produto = true
			_lista.add_child(_criar_linha(item))
	if not tem_produto:
		var vazio := Estilo.rotulo(Textos.t("deposito.vazio"), 18, Estilo.CINZA)
		vazio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vazio.custom_minimum_size.y = 220.0
		vazio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_lista.add_child(vazio)

	var materiais := Estilo.rotulo(
		Textos.t("deposito.materiais", _materiais) if _materiais != "" else Textos.t("deposito.sem_materiais"), 14, Estilo.MARROM)
	materiais.name = "Materiais"
	materiais.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lista.add_child(materiais)

	var estimativa := VBoxContainer.new()
	estimativa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	estimativa.add_theme_constant_override("separation", 0)
	_rodape.add_child(estimativa)
	estimativa.add_child(Estilo.rotulo(Textos.t("deposito.valor_estimado"), 13, Estilo.CINZA))
	var linha_do_valor := HBoxContainer.new()
	linha_do_valor.add_theme_constant_override("separation", 6)
	estimativa.add_child(linha_do_valor)
	linha_do_valor.add_child(Estilo.imagem(Estilo.icone("moeda"), 24.0))
	linha_do_valor.add_child(Estilo.rotulo(str(valor), 22, Estilo.MARROM_ESCURO, true))
	var tudo := Estilo.botao_de_texto(Textos.t("deposito.vender_tudo", valor), Estilo.VERDE, Estilo.VERDE_ESCURO, Color.WHITE)
	tudo.name = "VenderTudo"
	tudo.custom_minimum_size = Vector2(250.0, 52.0)
	tudo.disabled = not tem_produto
	if not tem_produto:
		tudo.text = Textos.t("deposito.nada_para_vender")
	tudo.pressed.connect(vender_tudo)
	_rodape.add_child(tudo)


## Linha de um produto: foto, nome, quanto tem, quanto vale, a quantidade a
## vender (menos, número, mais, tudo) e o botão Vender.
func _criar_linha(item: Dictionary) -> Control:
	var id := String(item["id"])
	var guardado := int(item.get("quantidade", 0))
	var preco := int(item.get("preco", 0))
	var escolhido := clampi(int(_quantidades.get(id, guardado)), 1, guardado)
	_quantidades[id] = escolhido

	var caixa := Estilo.painel(Estilo.com_margem(Estilo.caixa_com_borda(Color.WHITE, 18, Estilo.BORDA, 3), 14.0, 10.0))
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 12)
	caixa.add_child(linha)

	var moldura := Estilo.painel(Estilo.caixa(Color("f3e9cf"), 14))
	var foto: Texture2D = item.get("foto")
	moldura.add_child(Estilo.imagem(foto if foto != null else Estilo.icone("semente"), 60.0))
	linha.add_child(moldura)

	var textos := VBoxContainer.new()
	textos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	textos.alignment = BoxContainer.ALIGNMENT_CENTER
	textos.add_theme_constant_override("separation", 0)
	linha.add_child(textos)
	textos.add_child(Estilo.rotulo(Textos.t("deposito.produto_quantidade", [String(item.get("nome", id)), guardado]), 19, Estilo.MARROM_ESCURO, true))
	textos.add_child(Estilo.rotulo(Textos.t("deposito.produto_preco", [preco, preco * guardado]), 14, Estilo.CINZA))

	var menos := BotaoDeIcone.new("menos", "", 44.0, 22.0)
	menos.tooltip_text = Textos.t("deposito.vender_menos")
	menos.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	menos.pressed.connect(_mudar_quantidade.bind(id, escolhido - 1))
	linha.add_child(menos)
	var numero := Estilo.rotulo(str(escolhido), 22, Estilo.MARROM_ESCURO, true)
	numero.custom_minimum_size.x = 40.0
	numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	linha.add_child(numero)
	var mais := BotaoDeIcone.new("mais", "", 44.0, 22.0)
	mais.tooltip_text = Textos.t("deposito.vender_mais")
	mais.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mais.pressed.connect(_mudar_quantidade.bind(id, escolhido + 1))
	linha.add_child(mais)

	var vender_botao := Estilo.botao_de_texto(Textos.t("deposito.vender_por", preco * escolhido), Estilo.VERDE, Estilo.VERDE_ESCURO, Color.WHITE)
	vender_botao.name = "Vender_" + id
	vender_botao.custom_minimum_size = Vector2(170.0, 46.0)
	vender_botao.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vender_botao.pressed.connect(vender.bind(id))
	linha.add_child(vender_botao)
	return caixa


## Faixa com o nível do depósito e o que a próxima melhoria custa e entrega.
func _montar_melhoria() -> void:
	for filho in _faixa_da_melhoria.get_children():
		_faixa_da_melhoria.remove_child(filho)
		filho.queue_free()
	_faixa_da_melhoria.visible = not _melhoria.is_empty()
	if _melhoria.is_empty():
		return
	var nivel := int(_melhoria.get("nivel", 1))
	var maximo := int(_melhoria.get("nivel_maximo", 1))
	var proxima: Dictionary = _melhoria.get("proxima", {})
	var textos := VBoxContainer.new()
	textos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	textos.alignment = BoxContainer.ALIGNMENT_CENTER
	textos.add_theme_constant_override("separation", 0)
	_faixa_da_melhoria.add_child(textos)
	textos.add_child(Estilo.rotulo(Textos.t("deposito.nivel", [nivel, maximo]), 18, Estilo.MARROM_ESCURO, true))
	if proxima.is_empty():
		textos.add_child(Estilo.rotulo(Textos.t("deposito.nivel_maximo"), 14, Estilo.CINZA))
		return
	textos.add_child(Estilo.rotulo(Textos.t("deposito.proximo_nivel", [int(proxima["nivel"]), int(proxima["capacidade"])]), 14, Estilo.CINZA))
	var botao := Estilo.botao_de_texto(Textos.t("deposito.melhorar_por", int(proxima["moedas"])), Estilo.SOL, Estilo.SOL_ESCURO, Estilo.MARROM_ESCURO)
	botao.name = "Melhorar"
	botao.icon = Estilo.icone("moeda")
	botao.expand_icon = true
	botao.custom_minimum_size = Vector2(230.0, 46.0)
	botao.disabled = not bool(_melhoria.get("tem_moedas", false))
	botao.tooltip_text = Textos.t("deposito.melhorar_sem_moedas") if botao.disabled else Textos.t("deposito.melhorar_dica")
	botao.pressed.connect(melhorar)
	_faixa_da_melhoria.add_child(botao)


func _mudar_quantidade(id: String, quantidade: int) -> void:
	var guardado := 0
	for item: Dictionary in _itens:
		if String(item["id"]) == id:
			guardado = int(item.get("quantidade", 0))
	_quantidades[id] = clampi(quantidade, 1, maxi(1, guardado))
	_reconstruir()


func _montar_historico() -> void:
	if _historico.is_empty():
		var vazio := Estilo.rotulo(Textos.t("deposito.historico_vazio"), 18, Estilo.CINZA)
		vazio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vazio.custom_minimum_size.y = 220.0
		vazio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		vazio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_lista.add_child(vazio)
		return
	var primeira := maxi(0, _historico.size() - LINHAS_DO_HISTORICO)
	for i in range(_historico.size() - 1, primeira - 1, -1):
		var transacao: Dictionary = _historico[i]
		var caixa := Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.PALHA, 12), 14.0, 7.0))
		var linha := HBoxContainer.new()
		linha.add_theme_constant_override("separation", 10)
		caixa.add_child(linha)
		var texto := Estilo.rotulo(String(transacao.get("texto", "")), 16, Estilo.MARROM_ESCURO)
		texto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		linha.add_child(texto)
		var moedas := int(transacao.get("moedas", 0))
		if moedas != 0:
			linha.add_child(Estilo.imagem(Estilo.icone("moeda"), 20.0))
			var cor := Estilo.VERDE_TEXTO if moedas > 0 else Estilo.CORAL_ESCURO
			linha.add_child(Estilo.rotulo("%+d" % moedas, 16, cor, true))
		_lista.add_child(caixa)


func _ao_tocar_no_veu(evento: InputEvent) -> void:
	var botao := evento as InputEventMouseButton
	if botao != null and botao.pressed and botao.button_index == MOUSE_BUTTON_LEFT:
		fechar()
