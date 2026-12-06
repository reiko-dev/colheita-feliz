class_name LojaFeirinha
extends Control
## A loja do jogo, no estilo "Feirinha": toldo listrado, abas, filtros, grade
## de cards e um painel com as fases da cultura, a quantidade e o Comprar.
##
## Não conhece as regras: recebe os itens e o saldo, e avisa a compra por sinal.
## Cada item é um dicionário:
##   id, nome, categoria, disponivel (bool), preco, tempo_s, colheita,
##   fases (nomes, na ordem).
## Item que não está disponível aparece trancado, como "Em breve".
##
## As outras abas recebem itens genéricos por `definir_itens`:
##   id, nome, categoria, descricao, preco, nivel_minimo, foto (Texture2D ou
##   nulo), numeros ([[título, valor], ...]), botao ({"texto", "ativo"}) e,
##   se houver, segundo_botao ({"texto"}), modelo (caminho do GLB) e altura.
##
## O painel da direita mostra o item em 3D (Vitrine3D): a semente cresce pelas
## fases em loop, e o que tem modelo gira devagar. Sem modelo, fica a foto.

signal pediu_compra(cultura: String, quantidade: int)
## Compra de um item que não é semente (construção, decoração, expansão, ferramenta).
signal pediu_item(aba: String, id: String)
## Segundo botão do item: pôr no terreno o que está guardado.
signal pediu_colocar(id: String)
signal fechou

const LARGURA := 1140.0
const ALTURA := 670.0
const ALTURA_DO_TOLDO := 58.0
const FAIXAS_DO_TOLDO := 19
const COLUNAS := 4
const QUANTIDADE_MAXIMA := 99
const ATALHOS_DE_QUANTIDADE: Array[int] = [1, 5, 10]

var _abas: Array = ["Sementes"]
var _filtros: Array = ["Todas"]
var _itens: Array = []
## Itens das outras abas: nome da aba -> Array.
var _itens_por_aba: Dictionary = {}
## Item escolhido em cada aba que não é a de sementes.
var _selecionados: Dictionary = {}
# id -> Array de Texture2D, uma por fase.
var _miniaturas: Dictionary = {}
var _moedas := 0
var _gemas := 0
var _nivel := 1
var _aba := "Sementes"
var _filtro := "Todas"
var _selecionado := ""
var _quantidade := 1

var _rotulo_moedas: Label
var _rotulo_gemas: Label
var _linha_de_abas: HBoxContainer
var _linha_de_filtros: HBoxContainer
var _grade: GridContainer
var _rolagem: ScrollContainer
var _vazio: Label
var _detalhe: VBoxContainer
## Um palco 3D só, que passa de painel em painel quando o detalhe é refeito.
var _vitrine: Vitrine3D
## Rótulos das fases sob a planta; o da fase que está na tela fica aceso.
var _rotulos_das_fases: Array[PanelContainer] = []


## Faixas e ondas do toldo. As duas faixas das pontas são da cor de base, que
## já vem com os cantos redondos do painel.
class Toldo:
	extends Control

	func _draw() -> void:
		var largura := size.x
		var altura := LojaFeirinha.ALTURA_DO_TOLDO
		var faixa := largura / float(LojaFeirinha.FAIXAS_DO_TOLDO)
		var onda := 15.0
		draw_style_box(_base(), Rect2(0.0, 0.0, largura, altura))
		for i in LojaFeirinha.FAIXAS_DO_TOLDO:
			var clara := i % 2 == 1
			var cor := Estilo.TOLDO_CLARO if clara else Estilo.CORAL
			var x := faixa * i
			if clara:
				draw_rect(Rect2(x, 0.0, faixa, altura), cor)
			# A onda de baixo de cada faixa.
			var pontos := PackedVector2Array()
			for passo in 25:
				var angulo := PI * passo / 24.0
				pontos.append(Vector2(x + faixa * 0.5 - cos(angulo) * faixa * 0.5, altura - 0.5 + sin(angulo) * onda))
			draw_colored_polygon(pontos, cor)
			# O contorno suavizado tira o serrilhado da curva.
			draw_polyline(pontos, cor, 1.5, true)

	func _base() -> StyleBoxFlat:
		var base := StyleBoxFlat.new()
		base.bg_color = Estilo.CORAL
		base.corner_radius_top_left = 28
		base.corner_radius_top_right = 28
		return base


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# O véu fecha a loja quando o toque cai fora dela.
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

	var painel := Panel.new()
	painel.name = "Painel"
	painel.custom_minimum_size = Vector2(LARGURA, ALTURA)
	painel.add_theme_stylebox_override("panel", Estilo.caixa(Estilo.CREME, 28, 6))
	centro.add_child(painel)

	var toldo := Toldo.new()
	toldo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	painel.add_child(toldo)
	toldo.position = Vector2.ZERO
	toldo.size = Vector2(LARGURA, ALTURA_DO_TOLDO + 16.0)

	_montar_cabecalho(painel)

	var corpo := VBoxContainer.new()
	corpo.add_theme_constant_override("separation", 0)
	painel.add_child(corpo)
	corpo.position = Vector2(28.0, ALTURA_DO_TOLDO + 30.0)
	corpo.size = Vector2(LARGURA - 56.0, ALTURA - ALTURA_DO_TOLDO - 30.0 - 30.0)

	_linha_de_abas = HBoxContainer.new()
	_linha_de_abas.add_theme_constant_override("separation", 6)
	corpo.add_child(_linha_de_abas)
	var linha_das_abas := ColorRect.new()
	linha_das_abas.color = Estilo.VERDE
	linha_das_abas.custom_minimum_size.y = 4.0
	corpo.add_child(linha_das_abas)

	var respiro := Control.new()
	respiro.custom_minimum_size.y = 14.0
	corpo.add_child(respiro)

	var colunas := HBoxContainer.new()
	colunas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	colunas.add_theme_constant_override("separation", 20)
	corpo.add_child(colunas)

	var esquerda := VBoxContainer.new()
	esquerda.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	esquerda.add_theme_constant_override("separation", 14)
	colunas.add_child(esquerda)
	_linha_de_filtros = HBoxContainer.new()
	_linha_de_filtros.add_theme_constant_override("separation", 8)
	esquerda.add_child(_linha_de_filtros)
	_rolagem = ScrollContainer.new()
	_rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	esquerda.add_child(_rolagem)
	_grade = GridContainer.new()
	_grade.columns = COLUNAS
	_grade.add_theme_constant_override("h_separation", 12)
	_grade.add_theme_constant_override("v_separation", 12)
	_rolagem.add_child(_grade)
	_vazio = Estilo.rotulo("", 18, Estilo.CINZA)
	_vazio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vazio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_vazio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vazio.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_vazio.visible = false
	esquerda.add_child(_vazio)

	var painel_do_detalhe := Estilo.painel(
		Estilo.com_margem(Estilo.caixa_com_borda(Color.WHITE, 22, Estilo.BORDA, 3), 16.0, 16.0)
	)
	painel_do_detalhe.custom_minimum_size.x = 330.0
	colunas.add_child(painel_do_detalhe)
	_detalhe = VBoxContainer.new()
	_detalhe.add_theme_constant_override("separation", 8)
	painel_do_detalhe.add_child(_detalhe)

	_vitrine = Vitrine3D.new()
	_vitrine.name = "Vitrine3D"
	_vitrine.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vitrine.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_vitrine.fase_mudou.connect(_acender_fase)


# --- O que a cena manda ---

## `dados` vem de data/loja.json (abas, aba_inicial, filtros) e `itens` é a
## lista de sementes já com preço, tempo e colheita.
func configurar(dados: Dictionary, itens: Array) -> void:
	_abas = dados.get("abas", ["Sementes"])
	_filtros = dados.get("filtros", ["Todas"])
	_aba = String(dados.get("aba_inicial", "Sementes"))
	_filtro = String(_filtros[0]) if not _filtros.is_empty() else "Todas"
	_itens = itens
	_selecionado = ""
	for item: Dictionary in _itens:
		if item.get("disponivel", false):
			_selecionado = String(item["id"])
			break
	_reconstruir()


## Troca os itens de uma aba que não é a de sementes.
func definir_itens(aba: String, itens: Array) -> void:
	_itens_por_aba[aba] = itens
	if visible and aba == _aba:
		_montar_grade()
		_montar_detalhe()


func mostrar_aba(nome: String) -> void:
	_ao_escolher_aba(nome)


func aba() -> String:
	return _aba


## Ids dos itens da aba, na ordem. Para os testes.
func ids_da_aba(nome: String) -> Array:
	var ids: Array = []
	for item: Dictionary in (_itens if nome == "Sementes" else _itens_por_aba.get(nome, [])):
		ids.append(String(item.get("id", "")))
	return ids


func definir_miniaturas(id: String, texturas: Array) -> void:
	_miniaturas[id] = texturas
	_reconstruir()


func atualizar_saldo(moedas: int, gemas: int = 0, nivel: int = 1) -> void:
	var mudou_de_nivel := nivel != _nivel
	_moedas = moedas
	_gemas = gemas
	_nivel = nivel
	_rotulo_moedas.text = str(moedas)
	_rotulo_gemas.text = str(gemas)
	if mudou_de_nivel:
		_reconstruir()
	elif visible:
		_montar_detalhe()


func abrir() -> void:
	_quantidade = 1
	_reconstruir()
	visible = true


func fechar() -> void:
	if not visible:
		return
	visible = false
	fechou.emit()


func aberta() -> bool:
	return visible


func selecionar(id: String) -> void:
	if _aba != "Sementes":
		_selecionados[_aba] = id
		_reconstruir()
		return
	_selecionado = id
	_quantidade = 1
	_reconstruir()


func definir_quantidade(quantidade: int) -> void:
	_quantidade = clampi(quantidade, 1, QUANTIDADE_MAXIMA)
	_montar_detalhe()


## O máximo de unidades da semente escolhida que as moedas pagam, até o teto
## da loja. Zero se não dá para pagar nem uma.
func quantidade_maxima() -> int:
	var item := _item(_selecionado)
	var preco := int(item.get("preco", 0))
	if item.is_empty() or preco <= 0:
		return QUANTIDADE_MAXIMA
	return mini(QUANTIDADE_MAXIMA, _moedas / preco)


## Mesmo efeito de tocar em Máx.
func escolher_maximo() -> void:
	definir_quantidade(maxi(1, quantidade_maxima()))


func vitrine() -> Vitrine3D:
	return _vitrine


func quantidade() -> int:
	return _quantidade


## Mesmo efeito de tocar em Comprar. A demonstração usa isso.
func confirmar_compra() -> void:
	if _aba != "Sementes":
		var escolhido := _item_generico()
		var botao: Dictionary = escolhido.get("botao", {})
		if not escolhido.is_empty() and bool(botao.get("ativo", false)) and not _falta_nivel(escolhido):
			pediu_item.emit(_aba, String(escolhido["id"]))
		return
	var item := _item(_selecionado)
	if item.is_empty() or not item.get("disponivel", false) or _falta_nivel(item):
		return
	pediu_compra.emit(_selecionado, _quantidade)


# --- Montagem ---

func _montar_cabecalho(painel: Control) -> void:
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 10)
	painel.add_child(linha)
	linha.position = Vector2(24.0, 8.0)
	linha.size = Vector2(LARGURA - 48.0, 46.0)

	var titulo := _pilula()
	linha.add_child(titulo)
	var linha_do_titulo := HBoxContainer.new()
	linha_do_titulo.add_theme_constant_override("separation", 10)
	titulo.add_child(linha_do_titulo)
	var selo := Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.VERDE, 17), 4.0, 4.0))
	selo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	selo.add_child(Estilo.imagem(Estilo.icone("plantar"), 26.0))
	linha_do_titulo.add_child(selo)
	linha_do_titulo.add_child(Estilo.rotulo(Textos.t("loja.titulo"), 26, Estilo.MARROM, true))

	var espaco := Control.new()
	espaco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha.add_child(espaco)

	_rotulo_moedas = _saldo(linha, "moeda", Textos.t("comum.moedinhas"))
	_rotulo_gemas = _saldo(linha, "gema", Textos.t("comum.gemas"))

	var fechar_botao := BotaoDeIcone.new("fechar", "", 46.0, 24.0)
	fechar_botao.tooltip_text = Textos.t("comum.fechar")
	fechar_botao.pressed.connect(fechar)
	linha.add_child(fechar_botao)


func _pilula() -> PanelContainer:
	var estilo := Estilo.caixa(Estilo.CREME, 23, 3)
	estilo.content_margin_left = 8.0
	estilo.content_margin_right = 20.0
	estilo.content_margin_top = 4.0
	estilo.content_margin_bottom = 7.0
	return Estilo.painel(estilo)


func _saldo(pai: Control, nome_do_icone: String, dica: String) -> Label:
	var caixa := _pilula()
	caixa.tooltip_text = dica
	caixa.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pai.add_child(caixa)
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 8)
	caixa.add_child(linha)
	linha.add_child(Estilo.imagem(Estilo.icone(nome_do_icone), 28.0))
	var rotulo := Estilo.rotulo("0", 20, Estilo.MARROM, true)
	linha.add_child(rotulo)
	return rotulo


func _reconstruir() -> void:
	_montar_abas()
	_montar_filtros()
	_montar_grade()
	_montar_detalhe()


func _esvaziar(no: Node) -> void:
	for filho in no.get_children():
		no.remove_child(filho)
		filho.queue_free()


func _montar_abas() -> void:
	_esvaziar(_linha_de_abas)
	for nome: String in _abas:
		var ativa := nome == _aba
		var botao := Button.new()
		botao.text = nome
		botao.focus_mode = Control.FOCUS_NONE
		botao.custom_minimum_size = Vector2(0.0, 42.0)
		botao.add_theme_font_override("font", Estilo.fonte_forte())
		botao.add_theme_font_size_override("font_size", 16)
		var cor_do_texto := Color.WHITE if ativa else Estilo.MARROM
		for estado: String in ["font_color", "font_hover_color", "font_pressed_color"]:
			botao.add_theme_color_override(estado, cor_do_texto)
		var estilo := _estilo_da_aba(Estilo.VERDE if ativa else Estilo.CREME_ESCURO)
		botao.add_theme_stylebox_override("normal", estilo)
		botao.add_theme_stylebox_override("pressed", estilo)
		botao.add_theme_stylebox_override("hover", _estilo_da_aba(Estilo.VERDE if ativa else Estilo.BORDA))
		botao.pressed.connect(_ao_escolher_aba.bind(nome))
		_linha_de_abas.add_child(botao)


func _estilo_da_aba(cor: Color) -> StyleBoxFlat:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = cor
	estilo.corner_radius_top_left = 14
	estilo.corner_radius_top_right = 14
	estilo.content_margin_left = 16.0
	estilo.content_margin_right = 16.0
	return estilo


func _montar_filtros() -> void:
	_esvaziar(_linha_de_filtros)
	_linha_de_filtros.visible = _aba == "Sementes"
	for nome: String in _filtros:
		var ativo := nome == _filtro
		var botao := Button.new()
		botao.text = nome
		botao.focus_mode = Control.FOCUS_NONE
		botao.custom_minimum_size = Vector2(0.0, 34.0)
		botao.add_theme_font_size_override("font_size", 15)
		var cor_do_texto := Estilo.TOLDO_CLARO if ativo else Estilo.CINZA
		for estado: String in ["font_color", "font_hover_color", "font_pressed_color"]:
			botao.add_theme_color_override(estado, cor_do_texto)
		var estilo: StyleBoxFlat
		if ativo:
			estilo = Estilo.caixa(Estilo.MARROM, 17)
		else:
			estilo = Estilo.caixa_com_borda(Color.WHITE, 17, Color("e6dcc4"), 2)
		Estilo.com_margem(estilo, 16.0, 4.0)
		for estado: String in ["normal", "hover", "pressed"]:
			botao.add_theme_stylebox_override(estado, estilo)
		botao.pressed.connect(_ao_escolher_filtro.bind(nome))
		_linha_de_filtros.add_child(botao)


func _montar_grade() -> void:
	_esvaziar(_grade)
	if _aba != "Sementes":
		var genericos: Array = _itens_por_aba.get(_aba, [])
		_rolagem.visible = not genericos.is_empty()
		_vazio.visible = genericos.is_empty()
		_vazio.text = Textos.t("loja.aba_vazia")
		if not genericos.is_empty() and _item_generico().is_empty():
			_selecionados[_aba] = String(genericos[0].get("id", ""))
		for item: Dictionary in genericos:
			_grade.add_child(_criar_card_generico(item))
		return
	var visiveis := _itens.filter(
		func(item: Dictionary) -> bool: return _filtro == "Todas" or item.get("categoria", "") == _filtro
	)
	_rolagem.visible = not visiveis.is_empty()
	_vazio.visible = visiveis.is_empty()
	_vazio.text = Textos.t("loja.filtro_vazio", _filtro.to_lower())
	for item: Dictionary in visiveis:
		_grade.add_child(_criar_card(item))


func _criar_card(item: Dictionary) -> Control:
	var id := String(item["id"])
	var disponivel: bool = item.get("disponivel", false)
	var escolhido := id == _selecionado

	var botao := Button.new()
	botao.focus_mode = Control.FOCUS_NONE
	botao.custom_minimum_size = Vector2(172.0, 204.0)
	var borda := Estilo.VERDE if escolhido else Estilo.BORDA
	var estilo := Estilo.caixa_com_borda(Color.WHITE, 18, borda, 3)
	for estado: String in ["normal", "pressed"]:
		botao.add_theme_stylebox_override(estado, estilo)
	botao.add_theme_stylebox_override(
		"hover", Estilo.caixa_com_borda(Color.WHITE, 18, Estilo.VERDE if escolhido else Estilo.AREIA, 3)
	)
	botao.pressed.connect(selecionar.bind(id))

	var margem := MarginContainer.new()
	margem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for lado: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margem.add_theme_constant_override(lado, 10)
	botao.add_child(margem)
	margem.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var coluna := VBoxContainer.new()
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.add_theme_constant_override("separation", 5)
	margem.add_child(coluna)

	# Miniatura: a planta madura, ou o saquinho de semente enquanto não tem foto.
	var moldura := Estilo.painel(Estilo.caixa(Color("f3e9cf"), 14))
	moldura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	moldura.custom_minimum_size.y = 100.0
	coluna.add_child(moldura)
	var figura := Estilo.imagem(_miniatura(id, -1), 92.0)
	var falta_nivel := disponivel and _falta_nivel(item)
	if not disponivel or falta_nivel:
		figura.modulate = Color(1.0, 1.0, 1.0, 0.55)
	moldura.add_child(figura)
	if not disponivel or falta_nivel:
		var tranca := Estilo.painel(Estilo.caixa(Color(0.16, 0.14, 0.09, 0.55), 14))
		tranca.mouse_filter = Control.MOUSE_FILTER_IGNORE
		moldura.add_child(tranca)
		var coluna_da_tranca := VBoxContainer.new()
		coluna_da_tranca.mouse_filter = Control.MOUSE_FILTER_IGNORE
		coluna_da_tranca.alignment = BoxContainer.ALIGNMENT_CENTER
		coluna_da_tranca.add_theme_constant_override("separation", 2)
		tranca.add_child(coluna_da_tranca)
		var cadeado := Estilo.imagem(Estilo.icone("cadeado"), 36.0)
		cadeado.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		coluna_da_tranca.add_child(cadeado)
		var em_breve := Estilo.rotulo(Textos.t("loja.nivel_minimo", int(item.get("nivel_minimo", 1))) if falta_nivel else Textos.t("comum.em_breve"), 14, Color.WHITE, true)
		em_breve.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		coluna_da_tranca.add_child(em_breve)

	coluna.add_child(Estilo.rotulo(String(item.get("nome", id)), 17, Estilo.MARROM_ESCURO, true))

	var linha := HBoxContainer.new()
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_theme_constant_override("separation", 5)
	coluna.add_child(linha)
	if disponivel:
		linha.add_child(Estilo.imagem(Estilo.icone("relogio"), 18.0))
		linha.add_child(Estilo.rotulo(_tempo_por_extenso(float(item.get("tempo_s", 0.0))), 14, Estilo.CINZA))
		var espaco := Control.new()
		espaco.custom_minimum_size.x = 6.0
		linha.add_child(espaco)
		linha.add_child(Estilo.imagem(_miniatura(id, -1), 18.0))
		linha.add_child(Estilo.rotulo(Textos.t("loja.colhe", int(item.get("colheita", 0))), 14, Estilo.CINZA))
	else:
		linha.add_child(Estilo.rotulo(String(item.get("categoria", "")), 14, Estilo.CINZA))

	var rodape := Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.PALHA, 10), 10.0, 4.0))
	rodape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.add_child(rodape)
	var linha_do_rodape := HBoxContainer.new()
	linha_do_rodape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha_do_rodape.alignment = BoxContainer.ALIGNMENT_END
	linha_do_rodape.add_theme_constant_override("separation", 5)
	rodape.add_child(linha_do_rodape)
	if disponivel:
		linha_do_rodape.add_child(Estilo.imagem(Estilo.icone("moeda"), 20.0))
		linha_do_rodape.add_child(Estilo.rotulo(str(int(item.get("preco", 0))), 17, Estilo.MARROM, true))
	else:
		linha_do_rodape.add_child(Estilo.rotulo(Textos.t("loja.sem_preco"), 14, Estilo.CINZA))
	return botao


func _criar_card_generico(item: Dictionary) -> Control:
	var id := String(item["id"])
	var escolhido := id == String(_selecionados.get(_aba, ""))
	var trancado := _falta_nivel(item)

	var botao := Button.new()
	botao.name = "Card_" + id
	botao.focus_mode = Control.FOCUS_NONE
	botao.custom_minimum_size = Vector2(172.0, 204.0)
	var borda := Estilo.VERDE if escolhido else Estilo.BORDA
	var estilo := Estilo.caixa_com_borda(Color.WHITE, 18, borda, 3)
	for estado: String in ["normal", "pressed"]:
		botao.add_theme_stylebox_override(estado, estilo)
	botao.add_theme_stylebox_override(
		"hover", Estilo.caixa_com_borda(Color.WHITE, 18, Estilo.VERDE if escolhido else Estilo.AREIA, 3)
	)
	botao.pressed.connect(selecionar.bind(id))

	var margem := MarginContainer.new()
	margem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for lado: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margem.add_theme_constant_override(lado, 10)
	botao.add_child(margem)
	margem.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var coluna := VBoxContainer.new()
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.add_theme_constant_override("separation", 5)
	margem.add_child(coluna)

	var moldura := Estilo.painel(Estilo.caixa(Color("f3e9cf"), 14))
	moldura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	moldura.custom_minimum_size.y = 100.0
	coluna.add_child(moldura)
	var figura := Estilo.imagem(_foto_generica(item), 92.0)
	if trancado:
		figura.modulate = Color(1.0, 1.0, 1.0, 0.55)
	moldura.add_child(figura)
	if trancado:
		var tranca := Estilo.painel(Estilo.caixa(Color(0.16, 0.14, 0.09, 0.55), 14))
		tranca.mouse_filter = Control.MOUSE_FILTER_IGNORE
		moldura.add_child(tranca)
		var coluna_da_tranca := VBoxContainer.new()
		coluna_da_tranca.mouse_filter = Control.MOUSE_FILTER_IGNORE
		coluna_da_tranca.alignment = BoxContainer.ALIGNMENT_CENTER
		coluna_da_tranca.add_theme_constant_override("separation", 2)
		tranca.add_child(coluna_da_tranca)
		var cadeado := Estilo.imagem(Estilo.icone("cadeado"), 36.0)
		cadeado.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		coluna_da_tranca.add_child(cadeado)
		var nivel := Estilo.rotulo(Textos.t("loja.nivel_minimo", int(item.get("nivel_minimo", 1))), 14, Color.WHITE, true)
		nivel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		coluna_da_tranca.add_child(nivel)

	var nome := Estilo.rotulo(String(item.get("nome", id)), 16, Estilo.MARROM_ESCURO, true)
	nome.clip_text = true
	coluna.add_child(nome)
	var categoria := Estilo.rotulo(String(item.get("selo", item.get("categoria", ""))), 14, Estilo.CINZA)
	categoria.clip_text = true
	coluna.add_child(categoria)

	var rodape := Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.PALHA, 10), 10.0, 4.0))
	rodape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.add_child(rodape)
	var linha_do_rodape := HBoxContainer.new()
	linha_do_rodape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha_do_rodape.alignment = BoxContainer.ALIGNMENT_END
	linha_do_rodape.add_theme_constant_override("separation", 5)
	rodape.add_child(linha_do_rodape)
	if int(item.get("preco", -1)) >= 0:
		linha_do_rodape.add_child(Estilo.imagem(Estilo.icone("moeda"), 20.0))
		linha_do_rodape.add_child(Estilo.rotulo(str(int(item.get("preco", 0))), 17, Estilo.MARROM, true))
	else:
		linha_do_rodape.add_child(Estilo.rotulo(String(item.get("rodape", "")), 14, Estilo.CINZA))
	return botao


func _montar_detalhe_generico() -> void:
	var item := _item_generico()
	if item.is_empty():
		var aviso := Estilo.rotulo(Textos.t("loja.escolha_item"), 17, Estilo.CINZA)
		aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		aviso.size_flags_vertical = Control.SIZE_EXPAND_FILL
		aviso.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_detalhe.add_child(aviso)
		return
	var palco := Estilo.painel(Estilo.caixa(Estilo.GRAMA, 16))
	# Item com lista (obra) tem mais texto: o palco encolhe para caber.
	palco.custom_minimum_size.y = 170.0 if (item.get("lista", []) as Array).is_empty() else 118.0
	_detalhe.add_child(palco)
	var modelo := String(item.get("modelo", ""))
	if modelo != "" and ResourceLoader.exists(modelo):
		_vitrine.mostrar_modelo(modelo, float(item.get("altura", 1.0)))
		palco.add_child(_vitrine)
	else:
		palco.add_child(Estilo.imagem(_foto_generica(item), 150.0))

	var etiqueta := Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.CREME_ESCURO, 12), 10.0, 2.0))
	etiqueta.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	etiqueta.add_child(Estilo.rotulo(String(item.get("categoria", "")), 13, Estilo.MARROM, true))
	_detalhe.add_child(etiqueta)
	var nome := Estilo.rotulo(String(item.get("nome", "")), 24, Estilo.MARROM_ESCURO, true)
	nome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detalhe.add_child(nome)
	var descricao := Estilo.rotulo(String(item.get("descricao", "")), 15, Estilo.CINZA)
	descricao.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detalhe.add_child(descricao)

	var numeros: Array = item.get("numeros", [])
	if not numeros.is_empty():
		var linha := HBoxContainer.new()
		linha.add_theme_constant_override("separation", 8)
		_detalhe.add_child(linha)
		for i in numeros.size():
			var par: Array = numeros[i]
			_numero(linha, String(par[0]), String(par[1]), i == numeros.size() - 1)

	# Lista curta debaixo dos números: os materiais de cada etapa de uma obra.
	var lista: Array = item.get("lista", [])
	if not lista.is_empty():
		var quadro := Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.PALHA, 12), 10.0, 6.0))
		quadro.name = "Lista"
		_detalhe.add_child(quadro)
		var coluna := VBoxContainer.new()
		coluna.add_theme_constant_override("separation", 1)
		quadro.add_child(coluna)
		coluna.add_child(Estilo.rotulo(String(item.get("lista_titulo", "")), 13, Estilo.MARROM, true))
		for texto: Variant in lista:
			var linha_da_lista := Estilo.rotulo(String(texto), 13, Estilo.MARROM_ESCURO)
			linha_da_lista.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			coluna.add_child(linha_da_lista)

	var espaco := Control.new()
	espaco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detalhe.add_child(espaco)

	var segundo: Dictionary = item.get("segundo_botao", {})
	if not segundo.is_empty():
		var colocar := Estilo.botao_de_texto(String(segundo.get("texto", "")), Estilo.SOL, Estilo.SOL_ESCURO, Estilo.MARROM_ESCURO)
		colocar.name = "Colocar"
		colocar.pressed.connect(colocar_selecionado)
		_detalhe.add_child(colocar)

	var botao: Dictionary = item.get("botao", {})
	var comprar := Estilo.botao_de_texto(String(botao.get("texto", "")), Estilo.VERDE, Estilo.VERDE_ESCURO, Color.WHITE)
	comprar.name = "Comprar"
	comprar.custom_minimum_size.y = 52.0
	if _falta_nivel(item):
		comprar.text = Textos.t("loja.libera_no_nivel", int(item.get("nivel_minimo", 1)))
		comprar.disabled = true
	elif not bool(botao.get("ativo", false)):
		comprar.disabled = true
	elif bool(botao.get("moeda", false)):
		comprar.icon = Estilo.icone("moeda")
		comprar.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		comprar.add_theme_constant_override("icon_max_width", 26)
		comprar.alignment = HORIZONTAL_ALIGNMENT_CENTER
	comprar.pressed.connect(confirmar_compra)
	_detalhe.add_child(comprar)


## Mesmo efeito de tocar no segundo botão do item escolhido.
func colocar_selecionado() -> void:
	var item := _item_generico()
	if not item.is_empty() and not (item.get("segundo_botao", {}) as Dictionary).is_empty():
		pediu_colocar.emit(String(item["id"]))


func _item_generico() -> Dictionary:
	var id := String(_selecionados.get(_aba, ""))
	for item: Dictionary in _itens_por_aba.get(_aba, []):
		if String(item.get("id", "")) == id:
			return item
	return {}


func _foto_generica(item: Dictionary) -> Texture2D:
	var foto: Variant = item.get("foto")
	if foto is Texture2D:
		return foto
	var fotos: Array = _miniaturas.get(String(item.get("id", "")), [])
	if not fotos.is_empty():
		return fotos[fotos.size() - 1]
	return Estilo.icone(String(item.get("icone", "loja")))


func _montar_detalhe() -> void:
	# O palco 3D sai antes de o painel ser desfeito; volta se o item tiver modelo.
	if _vitrine.get_parent() != null:
		_vitrine.get_parent().remove_child(_vitrine)
	_rotulos_das_fases.clear()
	_esvaziar(_detalhe)
	if _aba != "Sementes":
		_montar_detalhe_generico()
		return
	var item := _item(_selecionado)
	if item.is_empty():
		var aviso := Estilo.rotulo(Textos.t("loja.escolha"), 17, Estilo.CINZA)
		aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		aviso.size_flags_vertical = Control.SIZE_EXPAND_FILL
		aviso.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_detalhe.add_child(aviso)
		return

	var id := String(item["id"])
	var disponivel: bool = item.get("disponivel", false)

	var palco := Estilo.painel(Estilo.caixa(Estilo.GRAMA, 16))
	palco.custom_minimum_size.y = 190.0
	_detalhe.add_child(palco)
	var fases: Array = item.get("fases", [])
	if disponivel and not (Regras.culturas().get(id, {}) as Dictionary).is_empty():
		_vitrine.mostrar_cultura(id)
		# Os nomes das fases ficam no pé do palco, sob a planta, e acendem
		# conforme ela cresce.
		var sobre := VBoxContainer.new()
		sobre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sobre.add_theme_constant_override("separation", 2)
		palco.add_child(sobre)
		sobre.add_child(_vitrine)
		var linha_das_fases := HBoxContainer.new()
		linha_das_fases.mouse_filter = Control.MOUSE_FILTER_IGNORE
		linha_das_fases.alignment = BoxContainer.ALIGNMENT_CENTER
		linha_das_fases.add_theme_constant_override("separation", 6)
		sobre.add_child(linha_das_fases)
		for i in fases.size():
			var pilula := Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.PALHA, 11), 10.0, 1.0))
			pilula.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pilula.add_child(Estilo.rotulo(String(fases[i]), 13, Estilo.CINZA, true))
			linha_das_fases.add_child(pilula)
			_rotulos_das_fases.append(pilula)
		var rodape := Control.new()
		rodape.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rodape.custom_minimum_size.y = 8.0
		sobre.add_child(rodape)
		_acender_fase(_vitrine.fase())
	else:
		palco.add_child(Estilo.imagem(_miniatura(id, -1), 150.0))

	var etiqueta := Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.CREME_ESCURO, 12), 10.0, 2.0))
	etiqueta.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	etiqueta.add_child(Estilo.rotulo(String(item.get("categoria", "")), 13, Estilo.MARROM, true))
	_detalhe.add_child(etiqueta)
	_detalhe.add_child(Estilo.rotulo(String(item.get("nome", id)), 24, Estilo.MARROM_ESCURO, true))

	if not disponivel:
		var texto := Estilo.rotulo(Textos.t("loja.indisponivel"), 16, Estilo.CINZA)
		texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texto.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_detalhe.add_child(texto)
		var trancado := Estilo.botao_de_texto(Textos.t("comum.em_breve"), Estilo.CREME_ESCURO, Estilo.AREIA, Estilo.CINZA)
		trancado.disabled = true
		_detalhe.add_child(trancado)
		return

	var preco := int(item.get("preco", 0))
	var numeros := HBoxContainer.new()
	numeros.add_theme_constant_override("separation", 8)
	_detalhe.add_child(numeros)
	_numero(numeros, Textos.t("loja.cresce_em"), _tempo_por_extenso(float(item.get("tempo_s", 0.0))), false)
	_numero(numeros, Textos.t("loja.colhe_titulo"), Textos.t("loja.por_tile", int(item.get("colheita", 0))), false)
	_numero(numeros, Textos.t("loja.xp"), "+%d" % int(item.get("xp", 0)), false)
	# Moeda em ícone, não por extenso: com preço de três dígitos a linha não cabe.
	_numero(numeros, Textos.t("loja.cada_uma"), str(preco), true, "moeda")

	var espaco := Control.new()
	espaco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detalhe.add_child(espaco)

	# Quantidade: menos, número, mais e os atalhos.
	var linha_da_quantidade := HBoxContainer.new()
	linha_da_quantidade.add_theme_constant_override("separation", 4)
	_detalhe.add_child(linha_da_quantidade)
	var menos := BotaoDeIcone.new("menos", "", 36.0, 20.0)
	menos.tooltip_text = Textos.t("loja.menos")
	menos.pressed.connect(func() -> void: definir_quantidade(_quantidade - 1))
	linha_da_quantidade.add_child(menos)
	var numero := Estilo.rotulo(str(_quantidade), 22, Estilo.MARROM_ESCURO, true)
	numero.custom_minimum_size.x = 34.0
	numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	linha_da_quantidade.add_child(numero)
	var mais := BotaoDeIcone.new("mais", "", 36.0, 20.0)
	mais.tooltip_text = Textos.t("loja.mais")
	mais.pressed.connect(func() -> void: definir_quantidade(_quantidade + 1))
	linha_da_quantidade.add_child(mais)
	var meio := Control.new()
	meio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha_da_quantidade.add_child(meio)
	var maximo := quantidade_maxima()
	for atalho in ATALHOS_DE_QUANTIDADE:
		var botao := _atalho(Textos.t("loja.atalho", atalho), atalho == _quantidade, false)
		botao.pressed.connect(definir_quantidade.bind(atalho))
		linha_da_quantidade.add_child(botao)
	# Máx: o máximo que as moedas pagam. Sem moedas nem para uma, fica apagado.
	var botao_maximo := _atalho(Textos.t("loja.maximo"), maximo > 1 and _quantidade == maximo and not ATALHOS_DE_QUANTIDADE.has(maximo), maximo < 1)
	botao_maximo.name = "Maximo"
	botao_maximo.tooltip_text = Textos.t("loja.maximo_dica", maximo) if maximo >= 1 else Textos.t("loja.maximo_sem_moedas")
	botao_maximo.pressed.connect(escolher_maximo)
	linha_da_quantidade.add_child(botao_maximo)

	var total := preco * _quantidade
	var comprar := Estilo.botao_de_texto("", Estilo.VERDE, Estilo.VERDE_ESCURO, Color.WHITE)
	comprar.custom_minimum_size.y = 52.0
	if _falta_nivel(item):
		comprar.text = Textos.t("loja.libera_no_nivel", int(item.get("nivel_minimo", 1)))
		comprar.disabled = true
	elif total > _moedas:
		comprar.text = Textos.t("loja.faltam", _moedas_por_extenso(total - _moedas))
		comprar.disabled = true
	else:
		comprar.text = Textos.t("loja.comprar_por", total)
		comprar.icon = Estilo.icone("moeda")
		comprar.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		comprar.add_theme_constant_override("icon_max_width", 26)
		comprar.alignment = HORIZONTAL_ALIGNMENT_CENTER
	comprar.pressed.connect(confirmar_compra)
	_detalhe.add_child(comprar)


func _atalho(texto: String, ativo: bool, apagado: bool) -> Button:
	var botao := Button.new()
	botao.text = texto
	botao.focus_mode = Control.FOCUS_NONE
	botao.disabled = apagado
	botao.custom_minimum_size = Vector2(38.0, 36.0)
	botao.add_theme_font_size_override("font_size", 14)
	var cor_do_texto := Color.WHITE if ativo else Estilo.MARROM
	for estado: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		botao.add_theme_color_override(estado, cor_do_texto)
	botao.add_theme_color_override("font_disabled_color", Estilo.CINZA)
	var estilo := Estilo.com_margem(Estilo.caixa(Estilo.MARROM if ativo else Estilo.CREME_ESCURO, 12), 7.0, 2.0)
	for estado: String in ["normal", "hover", "pressed", "disabled"]:
		botao.add_theme_stylebox_override(estado, estilo)
	return botao


## Acende o rótulo da fase que a planta está mostrando.
func _acender_fase(indice: int) -> void:
	for i in _rotulos_das_fases.size():
		var pilula := _rotulos_das_fases[i]
		if not is_instance_valid(pilula):
			continue
		var acesa := i == indice
		pilula.add_theme_stylebox_override(
			"panel", Estilo.com_margem(Estilo.caixa(Estilo.VERDE if acesa else Estilo.PALHA, 11), 10.0, 1.0)
		)
		var rotulo := pilula.get_child(0) as Label
		rotulo.add_theme_color_override("font_color", Color.WHITE if acesa else Estilo.CINZA)


func _numero(pai: Control, titulo: String, valor: String, destaque: bool, icone: String = "") -> void:
	var caixa := Estilo.painel(
		Estilo.com_margem(Estilo.caixa(Estilo.VERDE_CLARO if destaque else Estilo.PALHA, 12), 8.0, 6.0)
	)
	caixa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pai.add_child(caixa)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 0)
	caixa.add_child(coluna)
	coluna.add_child(Estilo.rotulo(titulo, 12, Estilo.CINZA))
	var rotulo := Estilo.rotulo(valor, 15, Estilo.VERDE_TEXTO if destaque else Estilo.MARROM_ESCURO, true)
	if icone == "":
		coluna.add_child(rotulo)
		return
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 4)
	coluna.add_child(linha)
	var figura := Estilo.imagem(Estilo.icone(icone), 17.0)
	figura.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(figura)
	linha.add_child(rotulo)


# --- Apoio ---

## Verdadeiro se a semente pede um nível maior que o do jogador.
func _falta_nivel(item: Dictionary) -> bool:
	return int(item.get("nivel_minimo", 1)) > _nivel


func _item(id: String) -> Dictionary:
	for item: Dictionary in _itens:
		if item.get("id", "") == id:
			return item
	return {}


## Foto da fase `indice` do item, ou a da última fase se o índice for negativo.
## Enquanto a foto não chega, vale o saquinho de semente.
func _miniatura(id: String, indice: int) -> Texture2D:
	var fotos: Array = _miniaturas.get(id, [])
	if fotos.is_empty():
		return Estilo.icone("semente")
	if indice < 0 or indice >= fotos.size():
		return fotos[fotos.size() - 1]
	return fotos[indice]


func _tempo_por_extenso(segundos: float) -> String:
	if segundos < 60.0:
		return Textos.t("formas.segundos", roundi(segundos))
	if segundos < 3600.0:
		return Textos.t("formas.minutos_curto", roundi(segundos / 60.0))
	return Textos.t("formas.horas", roundi(segundos / 3600.0))


func _moedas_por_extenso(valor: int) -> String:
	return Textos.t("formas.moeda_um") if valor == 1 else Textos.t("formas.moeda_varias", valor)


func _ao_escolher_aba(nome: String) -> void:
	_aba = nome
	_reconstruir()


func _ao_escolher_filtro(nome: String) -> void:
	_filtro = nome
	_reconstruir()


func _ao_tocar_no_veu(evento: InputEvent) -> void:
	var botao := evento as InputEventMouseButton
	if botao != null and not botao.pressed and botao.button_index == MOUSE_BUTTON_LEFT:
		fechar()
