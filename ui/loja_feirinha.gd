class_name LojaFeirinha
extends Control
## A loja do jogo, a "Feirinha", no visual Modern Organic: toldo listrado verde
## e creme, placa com folhas, categorias em botões na lateral, grade de cards
## com páginas e, à direita, o detalhe do item com palco, quantidade e Comprar.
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
## O palco mostra o item em 3D (Vitrine3D): a semente cresce pelas fases em
## loop, e o que tem modelo gira devagar. Sem modelo, fica a foto.

signal pediu_compra(cultura: String, quantidade: int)
## Compra de um item que não é semente (construção, decoração, expansão, ferramenta).
signal pediu_item(aba: String, id: String)
## Segundo botão do item: pôr no terreno o que está guardado.
signal pediu_colocar(id: String)
signal fechou

const LARGURA := 1084.0
## Altura da janela, sem contar o toldo.
const ALTURA := 530.0
const COLUNAS := 4
const LINHAS := 2
const QUANTIDADE_MAXIMA := 999
## Cada atalho SOMA à quantidade que já está escolhida (3 e "+5" dá 8).
const ATALHOS_DE_QUANTIDADE: Array[int] = [5, 10, 100]

## O toldo é uma arte de 1600 px de pano com uma folga transparente em volta.
const PANO_DO_TOLDO := 1600.0
const FOLGA_DO_TOLDO := 28.0
## Quanto o toldo passa de cada lado da janela e quanto cai por cima dela.
const SOBRA_DO_TOLDO := 12.0
const QUEDA_DO_TOLDO := 10.0
const LARGURA_DA_PLACA := 352.0
const ARTES := "res://assets/ui/feirinha/%s.png"
const ICONES_DAS_ABAS := {
	"Sementes": "tool_plant",
	"Construções": "cat_buildings",
	"Materiais": "cat_materials",
	"Decoração": "cat_decor",
	"Expansões": "cat_expansions",
	"Ferramentas": "cat_tools",
}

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
## Página da grade em cada aba.
var _paginas: Dictionary = {}

var _moldura: Control
var _painel: PanelContainer
var _lateral: VBoxContainer
var _linha_de_filtros: HBoxContainer
var _grade: GridContainer
var _vazio: Label
var _linha_das_paginas: HBoxContainer
var _detalhe: VBoxContainer
## Um palco 3D só, que passa de painel em painel quando o detalhe é refeito.
var _vitrine: Vitrine3D
## Rótulos das fases sob a planta; o da fase que está na tela fica aceso.
var _rotulos_das_fases: Array[PanelContainer] = []


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# O véu fecha a loja quando o toque cai fora dela.
	var veu := ColorRect.new()
	veu.name = "Veu"
	veu.color = Tokens.VEU
	veu.mouse_filter = Control.MOUSE_FILTER_STOP
	veu.gui_input.connect(_ao_tocar_no_veu)
	add_child(veu)
	veu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var toldo := _arte("shop_awning")
	var escala := (LARGURA + SOBRA_DO_TOLDO * 2.0) / PANO_DO_TOLDO
	var borda := FOLGA_DO_TOLDO * escala
	var altura_da_arte := (toldo.get_height() if toldo != null else 216) * escala
	# O que se vê do toldo, do alto até a barra de baixo.
	var altura_do_toldo := altura_da_arte - borda * 2.0
	# A janela sobe por trás do toldo: começa `QUEDA_DO_TOLDO` acima do pé dele.
	var alto_da_janela := altura_do_toldo - QUEDA_DO_TOLDO

	# Fica um pouco abaixo do meio, para o toldo não cobrir os contadores do alto.
	var centro := CenterContainer.new()
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centro.offset_top = 52.0
	_moldura = Control.new()
	_moldura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_moldura.custom_minimum_size = Vector2(LARGURA, alto_da_janela + ALTURA)
	centro.add_child(_moldura)

	_painel = Pecas.painel(MaterialDeUI.painel().com_margens(14.0, 12.0 + QUEDA_DO_TOLDO, 12.0, 14.0))
	_painel.name = "Painel"
	_painel.mouse_filter = Control.MOUSE_FILTER_STOP
	_moldura.add_child(_painel)
	_painel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_painel.offset_top = alto_da_janela

	var colunas := HBoxContainer.new()
	colunas.add_theme_constant_override("separation", 10)
	_painel.add_child(colunas)

	# Lateral: as categorias, uma embaixo da outra, cada uma com o seu ícone.
	_lateral = VBoxContainer.new()
	_lateral.custom_minimum_size.x = 200.0
	_lateral.add_theme_constant_override("separation", 9)
	colunas.add_child(_lateral)

	# Meio: filtros, grade de cards e páginas, dentro de um quadro próprio.
	var quadro := Pecas.painel(MaterialDeUI.card().com_margens(12.0, 12.0, 12.0, 10.0))
	quadro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	colunas.add_child(quadro)
	var meio := VBoxContainer.new()
	meio.add_theme_constant_override("separation", 8)
	quadro.add_child(meio)
	_linha_de_filtros = HBoxContainer.new()
	_linha_de_filtros.add_theme_constant_override("separation", 8)
	meio.add_child(_linha_de_filtros)
	_grade = GridContainer.new()
	_grade.columns = COLUNAS
	_grade.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grade.add_theme_constant_override("h_separation", 8)
	_grade.add_theme_constant_override("v_separation", 8)
	meio.add_child(_grade)
	_vazio = Pecas.rotulo("", 18, Tokens.TEXTO_FRACO_NO_CLARO, Tokens.PESO_SEMI)
	_vazio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vazio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_vazio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vazio.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_vazio.visible = false
	meio.add_child(_vazio)
	_linha_das_paginas = HBoxContainer.new()
	_linha_das_paginas.alignment = BoxContainer.ALIGNMENT_CENTER
	_linha_das_paginas.custom_minimum_size.y = 44.0
	_linha_das_paginas.add_theme_constant_override("separation", 18)
	meio.add_child(_linha_das_paginas)

	# Direita: o detalhe do item escolhido.
	var painel_do_detalhe := Pecas.painel(MaterialDeUI.card().com_margens(13.0, 13.0, 13.0, 14.0))
	painel_do_detalhe.custom_minimum_size.x = 358.0
	colunas.add_child(painel_do_detalhe)
	_detalhe = VBoxContainer.new()
	_detalhe.add_theme_constant_override("separation", 7)
	painel_do_detalhe.add_child(_detalhe)

	_vitrine = Vitrine3D.new()
	_vitrine.name = "Vitrine3D"
	_vitrine.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vitrine.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_vitrine.fase_mudou.connect(_acender_fase)

	# O toldo cai por cima do alto da janela e passa um pouco de cada lado.
	if toldo != null:
		var pano := Pecas.imagem(toldo, 0.0)
		pano.stretch_mode = TextureRect.STRETCH_SCALE
		_moldura.add_child(pano)
		pano.anchor_right = 1.0
		pano.offset_left = -SOBRA_DO_TOLDO - borda
		pano.offset_right = SOBRA_DO_TOLDO + borda
		pano.offset_top = -borda
		pano.offset_bottom = altura_da_arte - borda

	# Placa do título com folhas: um maço de cada lado e uma folha junto ao nome.
	var meio_do_toldo := altura_do_toldo * 0.5 - 8.0
	var enfeites := Control.new()
	enfeites.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_moldura.add_child(enfeites)
	enfeites.anchor_left = 0.5
	enfeites.anchor_right = 0.5
	enfeites.offset_top = meio_do_toldo
	enfeites.offset_bottom = meio_do_toldo
	var maco := _arte("leaf_cluster")
	if maco != null:
		_solta(enfeites, maco, Vector2(-LARGURA_DA_PLACA * 0.5 - 40.0, -32.0), 64.0, false)
		_solta(enfeites, maco, Vector2(LARGURA_DA_PLACA * 0.5 - 24.0, -32.0), 64.0, true)
	var placa := PlacaDeTitulo.new(Textos.t("loja.titulo"), false, LARGURA_DA_PLACA)
	placa.custom_minimum_size.y = 76.0
	enfeites.add_child(placa)
	placa.position = Vector2(-LARGURA_DA_PLACA * 0.5, -38.0)
	placa.size = Vector2(LARGURA_DA_PLACA, 76.0)
	var folha := _arte("leaf_single")
	if folha != null:
		_solta(enfeites, folha, Vector2(-140.0, -17.0), 34.0, false)
		_solta(enfeites, folha, Vector2(106.0, -17.0), 34.0, true)

	var fechar_botao := BotaoFechar.new(48.0)
	fechar_botao.name = "Fechar"
	fechar_botao.tooltip_text = Textos.t("comum.fechar")
	fechar_botao.pressed.connect(fechar)
	_moldura.add_child(fechar_botao)
	fechar_botao.anchor_left = 1.0
	fechar_botao.anchor_right = 1.0
	fechar_botao.offset_left = -58.0
	fechar_botao.offset_right = -10.0
	fechar_botao.offset_top = meio_do_toldo - 24.0
	fechar_botao.offset_bottom = meio_do_toldo + 24.0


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
	if mudou_de_nivel:
		_reconstruir()
	elif visible:
		_montar_detalhe()


func abrir() -> void:
	_quantidade = 1
	_mostrar_a_pagina_de(_selecionado if _aba == "Sementes" else String(_selecionados.get(_aba, "")))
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
		_mostrar_a_pagina_de(id)
		_reconstruir()
		return
	_selecionado = id
	_quantidade = 1
	_mostrar_a_pagina_de(id)
	_reconstruir()


func definir_quantidade(quantidade: int) -> void:
	_quantidade = clampi(quantidade, 1, QUANTIDADE_MAXIMA)
	_montar_detalhe()


## Mesmo efeito de tocar num atalho: soma à quantidade que já está escolhida.
func somar_quantidade(quanto: int) -> void:
	definir_quantidade(_quantidade + quanto)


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

## Arte própria da Feirinha (toldo, palco, folhas). Sem o arquivo, a peça não
## aparece.
func _arte(nome: String) -> Texture2D:
	var caminho := ARTES % nome
	return load(caminho) as Texture2D if ResourceLoader.exists(caminho) else null


func _solta(pai: Control, textura: Texture2D, posicao: Vector2, lado: float, espelhada: bool) -> void:
	var figura := Pecas.imagem(textura, 0.0)
	figura.flip_h = espelhada
	pai.add_child(figura)
	figura.position = posicao
	figura.size = Vector2(lado, lado)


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
	_esvaziar(_lateral)
	var respiro := Control.new()
	respiro.custom_minimum_size.y = 6.0
	_lateral.add_child(respiro)
	for nome: String in _abas:
		var figura := Tokens.icone_3d(String(ICONES_DAS_ABAS.get(nome, "hud_market")))
		if figura == null:
			figura = _arte(String(ICONES_DAS_ABAS.get(nome, "")))
		var botao := BotaoDeCategoria.new(figura, nome)
		botao.name = "Aba_" + nome
		botao.focus_mode = Control.FOCUS_NONE
		botao.selecionado = nome == _aba
		botao.pressed.connect(_ao_escolher_aba.bind(nome))
		_lateral.add_child(botao)
	var enfeite := Pecas.imagem(_arte("leaf_flourish"), 0.0)
	enfeite.size_flags_vertical = Control.SIZE_EXPAND_FILL
	enfeite.custom_minimum_size = Vector2(150.0, 30.0)
	_lateral.add_child(enfeite)


func _montar_filtros() -> void:
	_esvaziar(_linha_de_filtros)
	_linha_de_filtros.visible = _aba == "Sementes"
	for nome: String in _filtros:
		var botao := Pecas.pilula(nome, nome == _filtro, 34.0)
		botao.focus_mode = Control.FOCUS_NONE
		botao.pressed.connect(_ao_escolher_filtro.bind(nome))
		_linha_de_filtros.add_child(botao)
	var ramo := Pecas.imagem(_arte("leaf_sprig"), 34.0)
	ramo.custom_minimum_size.x = 70.0
	ramo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	ramo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_linha_de_filtros.add_child(ramo)


## Os itens que a grade mostra agora, em todas as páginas.
func _itens_da_grade() -> Array:
	if _aba != "Sementes":
		return _itens_por_aba.get(_aba, [])
	return _itens.filter(
		func(item: Dictionary) -> bool: return _filtro == "Todas" or item.get("categoria", "") == _filtro
	)


func _por_pagina() -> int:
	return COLUNAS * LINHAS


func _quantas_paginas() -> int:
	return maxi(1, ceili(_itens_da_grade().size() / float(_por_pagina())))


func _pagina() -> int:
	return clampi(int(_paginas.get(_aba, 0)), 0, _quantas_paginas() - 1)


## Página da grade, a partir de 0. Para os testes.
func pagina() -> int:
	return _pagina()


func ir_para_a_pagina(numero: int) -> void:
	_paginas[_aba] = clampi(numero, 0, _quantas_paginas() - 1)
	_montar_grade()


## Leva a grade para a página onde está o item.
func _mostrar_a_pagina_de(id: String) -> void:
	var itens := _itens_da_grade()
	for i in itens.size():
		if String((itens[i] as Dictionary).get("id", "")) == id:
			_paginas[_aba] = i / _por_pagina()
			return


func _montar_grade() -> void:
	_esvaziar(_grade)
	var itens := _itens_da_grade()
	_grade.visible = not itens.is_empty()
	_vazio.visible = itens.is_empty()
	if _aba != "Sementes":
		_vazio.text = Textos.t("loja.aba_vazia")
		if not itens.is_empty() and _item_generico().is_empty():
			_selecionados[_aba] = String(itens[0].get("id", ""))
	else:
		_vazio.text = Textos.t("loja.filtro_vazio", _filtro.to_lower())
	var primeira := _pagina() * _por_pagina()
	for i in range(primeira, mini(primeira + _por_pagina(), itens.size())):
		var item: Dictionary = itens[i]
		_grade.add_child(_criar_card(item) if _aba == "Sementes" else _criar_card_generico(item))
	# Com menos cards que colunas, lugares vazios seguram a largura dos outros.
	for i in range(_grade.get_child_count(), COLUNAS):
		var lugar := Control.new()
		lugar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lugar.custom_minimum_size.x = 113.0
		lugar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_grade.add_child(lugar)
	_montar_paginas()


func _montar_paginas() -> void:
	_esvaziar(_linha_das_paginas)
	var ramo := _arte("leaf_sprig")
	var ramo_esquerdo := Pecas.imagem(ramo, 44.0)
	ramo_esquerdo.custom_minimum_size.x = 84.0
	ramo_esquerdo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	ramo_esquerdo.flip_h = true
	_linha_das_paginas.add_child(ramo_esquerdo)
	var quantas := _quantas_paginas()
	if quantas > 1:
		var atual := _pagina()
		var anterior := _seta(false, atual > 0)
		anterior.name = "PaginaAnterior"
		anterior.tooltip_text = Textos.t("loja.pagina_anterior")
		anterior.pressed.connect(func() -> void: ir_para_a_pagina(_pagina() - 1))
		_linha_das_paginas.add_child(anterior)
		var numero := Pecas.rotulo(Textos.t("loja.pagina", [atual + 1, quantas]), 20)
		numero.custom_minimum_size.x = 64.0
		numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_linha_das_paginas.add_child(numero)
		var proxima := _seta(true, atual < quantas - 1)
		proxima.name = "ProximaPagina"
		proxima.tooltip_text = Textos.t("loja.proxima_pagina")
		proxima.pressed.connect(func() -> void: ir_para_a_pagina(_pagina() + 1))
		_linha_das_paginas.add_child(proxima)
	var ramo_direito := Pecas.imagem(ramo, 44.0)
	ramo_direito.custom_minimum_size.x = 84.0
	ramo_direito.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_linha_das_paginas.add_child(ramo_direito)


## Botão redondo de virar página, com a seta desenhada.
func _seta(para_a_direita: bool, ativa: bool) -> Button:
	var botao := Button.new()
	botao.focus_mode = Control.FOCUS_NONE
	botao.disabled = not ativa
	botao.custom_minimum_size = Vector2(44.0, 44.0)
	for estado: String in ["normal", "hover", "pressed", "disabled"]:
		var material := MaterialDeUI.ferramenta("normal" if estado == "disabled" else estado)
		material.raio = Tokens.CAPSULA
		botao.add_theme_stylebox_override(estado, material)
	if not ativa:
		botao.modulate = Color(1.0, 1.0, 1.0, 0.45)
	Pecas.dar_vida(botao)
	var lado := 1.0 if para_a_direita else -1.0
	botao.draw.connect(func() -> void:
		var centro := botao.size * 0.5 + Vector2(lado * 1.5, 0.0)
		var pontos := PackedVector2Array([centro + Vector2(-4.5 * lado, -7.5), centro + Vector2(3.5 * lado, 0.0), centro + Vector2(-4.5 * lado, 7.5)])
		botao.draw_polyline(pontos, Tokens.TEXTO_NO_CLARO, 3.4, true))
	return botao


## O card de um item, já ligado à escolha. O escolhido ganha a folhinha no canto.
func _card(id: String, figura: Texture2D, nome: String, valor: String, com_moeda: bool, motivo: String, escolhido: bool) -> CardDeItem:
	var card := CardDeItem.new(figura, nome, valor, _moeda() if com_moeda else null, motivo, Vector2(113.0, 184.0))
	card.name = "Card_" + id
	card.focus_mode = Control.FOCUS_NONE
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.escolhido = escolhido
	card.pressed.connect(selecionar.bind(id))
	var folha := _arte("leaf_single")
	if escolhido and folha != null:
		var marca := Pecas.imagem(folha, 34.0)
		card.add_child(marca)
		marca.position = Vector2(-9.0, -11.0)
		marca.size = Vector2(34.0, 34.0)
	return card


func _moeda() -> Texture2D:
	var moeda := Tokens.icone_3d("currency_gold")
	return moeda if moeda != null else Estilo.icone("moeda")


func _criar_card(item: Dictionary) -> Control:
	var id := String(item["id"])
	var disponivel: bool = item.get("disponivel", false)
	var motivo := ""
	if not disponivel:
		motivo = Textos.t("comum.em_breve")
	elif _falta_nivel(item):
		motivo = Textos.t("loja.nivel_minimo", int(item.get("nivel_minimo", 1)))
	var card := _card(id, _foto_da_semente(id), String(item.get("nome", id)), str(int(item.get("preco", 0))), true, motivo, id == _selecionado)
	if disponivel:
		card.tooltip_text = "%s · %s" % [_tempo_por_extenso(float(item.get("tempo_s", 0.0))), Textos.t("loja.colhe", int(item.get("colheita", 0)))]
	return card


func _criar_card_generico(item: Dictionary) -> Control:
	var id := String(item["id"])
	var motivo := Textos.t("loja.nivel_minimo", int(item.get("nivel_minimo", 1))) if _falta_nivel(item) else ""
	var tem_preco := int(item.get("preco", -1)) >= 0
	var valor := str(int(item.get("preco", 0))) if tem_preco else String(item.get("rodape", ""))
	var card := _card(id, _foto_generica(item), String(item.get("nome", id)), valor, tem_preco, motivo, id == String(_selecionados.get(_aba, "")))
	# "Você tem 2", "Você já tem": uma etiqueta no alto do card.
	var selo := String(item.get("selo", ""))
	if selo != "":
		card.tooltip_text = selo
		var etiqueta := Pecas.painel(MaterialDeUI.dica().com_margem(7.0, 1.0))
		etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
		etiqueta.add_child(Pecas.rotulo_no_escuro(selo, 11, Tokens.PESO_FORTE))
		card.add_child(etiqueta)
		etiqueta.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE)
		etiqueta.offset_top = 5.0
		etiqueta.offset_bottom = 5.0
	return card


# --- O detalhe ---

func _aviso_no_detalhe(texto: String) -> void:
	var aviso := Pecas.rotulo(texto, 17, Tokens.TEXTO_FRACO_NO_CLARO, Tokens.PESO_SEMI)
	aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aviso.size_flags_vertical = Control.SIZE_EXPAND_FILL
	aviso.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detalhe.add_child(aviso)


## O palco do item: a banca da feira ao fundo e, por cima, o que o item mostrar.
func _palco(altura: float, cresce: bool) -> Control:
	var palco := Control.new()
	palco.custom_minimum_size.y = altura
	if cresce:
		palco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detalhe.add_child(palco)
	var cenario := _arte("shop_stage_2")
	if cenario != null:
		var fundo := Pecas.imagem(cenario, 0.0)
		fundo.stretch_mode = TextureRect.STRETCH_SCALE
		palco.add_child(fundo)
		fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		var liso := Pecas.painel(MaterialDeUI.rebaixo(16.0, Color("f0dcae")))
		palco.add_child(liso)
		liso.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return palco


func _foto_no_palco(palco: Control, textura: Texture2D) -> void:
	var produto := Pecas.imagem(textura, 0.0)
	palco.add_child(produto)
	produto.anchor_left = 0.24
	produto.anchor_right = 0.76
	produto.anchor_top = 0.03
	produto.anchor_bottom = 0.93


## Categoria com a folhinha e, embaixo, o nome entre dois fios dourados.
func _categoria_e_nome(categoria: String, nome: String) -> void:
	var linha_da_categoria := HBoxContainer.new()
	linha_da_categoria.alignment = BoxContainer.ALIGNMENT_CENTER
	linha_da_categoria.add_theme_constant_override("separation", 5)
	var folha := _arte("leaf_single")
	if folha != null:
		linha_da_categoria.add_child(Pecas.imagem(folha, 20.0))
	linha_da_categoria.add_child(Pecas.rotulo(categoria, 15, Tokens.TEXTO_NO_CLARO, Tokens.PESO_FORTE))
	_detalhe.add_child(linha_da_categoria)
	var linha_do_nome := HBoxContainer.new()
	linha_do_nome.add_theme_constant_override("separation", 12)
	linha_do_nome.add_child(_fio(true))
	# Nome comprido encolhe a letra para caber entre os fios.
	var tamanho := 30
	if nome.length() > 18:
		tamanho = 20
	elif nome.length() > 12:
		tamanho = 24
	linha_do_nome.add_child(Pecas.rotulo(nome, tamanho))
	linha_do_nome.add_child(_fio(false))
	_detalhe.add_child(linha_do_nome)


## Fio dourado com um losango na ponta de dentro, dos dois lados do nome.
func _fio(losango_na_direita: bool) -> Control:
	var fio := Control.new()
	fio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fio.custom_minimum_size = Vector2(18.0, 12.0)
	fio.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fio.draw.connect(func() -> void:
		var y := fio.size.y * 0.5
		var ponta := fio.size.x - 6.0 if losango_na_direita else 6.0
		var fim := 0.0 if losango_na_direita else fio.size.x
		var pontos := PackedVector2Array([Vector2(ponta, y), Vector2(fim, y)])
		fio.draw_polyline_colors(pontos, PackedColorArray([Tokens.OURO, Color(Tokens.OURO, 0.0)]), 1.6, true)
		var l := 4.0
		fio.draw_colored_polygon(PackedVector2Array([Vector2(ponta - l, y), Vector2(ponta, y - l), Vector2(ponta + l, y), Vector2(ponta, y + l)]), Tokens.OURO))
	return fio


func _numero(pai: Control, titulo: String, valor: String, figura: Texture2D = null) -> void:
	var caixa := Pecas.painel(MaterialDeUI.chip(14.0).com_margens(8.0, 5.0, 8.0, 7.0))
	caixa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pai.add_child(caixa)
	var linha := HBoxContainer.new()
	linha.alignment = BoxContainer.ALIGNMENT_CENTER
	linha.add_theme_constant_override("separation", 6)
	caixa.add_child(linha)
	if figura != null:
		linha.add_child(Pecas.imagem(figura, 32.0))
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", -3)
	linha.add_child(coluna)
	coluna.add_child(Pecas.rotulo(titulo, 12, Tokens.TEXTO_FRACO_NO_CLARO, Tokens.PESO_FORTE))
	coluna.add_child(Pecas.rotulo(valor, 16 if figura != null else 15))


## Botão principal do detalhe. Com `moeda`, o texto vem seguido da moedinha.
func _botao_de_comprar(texto: String, moeda: bool, ativo: bool) -> Button:
	var comprar := Pecas.botao_de_acao("" if moeda else texto)
	comprar.name = "Comprar"
	comprar.focus_mode = Control.FOCUS_NONE
	comprar.custom_minimum_size.y = 58.0
	comprar.disabled = not ativo
	if not ativo:
		comprar.add_theme_font_size_override("font_size", 18)
		comprar.modulate = Color(1.0, 1.0, 1.0, 0.7)
	if moeda:
		var dizeres := HBoxContainer.new()
		dizeres.alignment = BoxContainer.ALIGNMENT_CENTER
		dizeres.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dizeres.add_theme_constant_override("separation", 10)
		comprar.add_child(dizeres)
		dizeres.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		dizeres.add_child(Pecas.rotulo_no_escuro(texto, 24 if texto.length() <= 18 else 19))
		var figura := Pecas.imagem(_moeda(), 32.0)
		figura.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dizeres.add_child(figura)
	comprar.pressed.connect(confirmar_compra)
	return comprar


func _montar_detalhe_generico() -> void:
	var item := _item_generico()
	if item.is_empty():
		_aviso_no_detalhe(Textos.t("loja.escolha_item"))
		return
	# Item com lista (obra) tem mais texto: o palco encolhe para caber.
	var tem_lista := not (item.get("lista", []) as Array).is_empty()
	var palco := _palco(104.0 if tem_lista else 120.0, not tem_lista)
	var modelo := String(item.get("modelo", ""))
	if modelo != "" and ResourceLoader.exists(modelo):
		_vitrine.mostrar_modelo(modelo, float(item.get("altura", 1.0)))
		palco.add_child(_vitrine)
		_vitrine.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		_foto_no_palco(palco, _foto_generica(item))

	_categoria_e_nome(String(item.get("categoria", "")), String(item.get("nome", "")))
	var descricao := Pecas.rotulo(String(item.get("descricao", "")), 15, Tokens.TEXTO_FRACO_NO_CLARO, Tokens.PESO_SEMI)
	descricao.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	descricao.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	descricao.visible = descricao.text != ""
	_detalhe.add_child(descricao)

	var numeros: Array = item.get("numeros", [])
	if not numeros.is_empty():
		var linha := HBoxContainer.new()
		linha.add_theme_constant_override("separation", 6)
		_detalhe.add_child(linha)
		for par: Array in numeros:
			_numero(linha, String(par[0]), String(par[1]))

	# Lista curta debaixo dos números: os materiais de cada etapa de uma obra.
	var lista: Array = item.get("lista", [])
	if tem_lista:
		var quadro := Pecas.painel(MaterialDeUI.rebaixo(12.0).com_margem(10.0, 6.0))
		quadro.name = "Lista"
		_detalhe.add_child(quadro)
		var coluna := VBoxContainer.new()
		coluna.add_theme_constant_override("separation", 0)
		quadro.add_child(coluna)
		coluna.add_child(Pecas.rotulo(String(item.get("lista_titulo", "")), 13))
		for texto: Variant in lista:
			var linha_da_lista := Pecas.rotulo(String(texto), 13, Tokens.TEXTO_NO_CLARO, Tokens.PESO_SEMI)
			linha_da_lista.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			coluna.add_child(linha_da_lista)
		var espaco := Control.new()
		espaco.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_detalhe.add_child(espaco)

	var segundo: Dictionary = item.get("segundo_botao", {})
	if not segundo.is_empty():
		var colocar := Pecas.botao_secundario(String(segundo.get("texto", "")))
		colocar.name = "Colocar"
		colocar.focus_mode = Control.FOCUS_NONE
		colocar.custom_minimum_size.y = 44.0
		colocar.add_theme_font_size_override("font_size", 17)
		colocar.pressed.connect(colocar_selecionado)
		_detalhe.add_child(colocar)

	var botao: Dictionary = item.get("botao", {})
	if _falta_nivel(item):
		_detalhe.add_child(_botao_de_comprar(Textos.t("loja.libera_no_nivel", int(item.get("nivel_minimo", 1))), false, false))
	else:
		var ativo := bool(botao.get("ativo", false))
		_detalhe.add_child(_botao_de_comprar(String(botao.get("texto", "")), ativo and bool(botao.get("moeda", false)), ativo))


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


func _foto_da_semente(id: String) -> Texture2D:
	var produto := Tokens.icone_de_cultura(id)
	return produto if produto != null else _miniatura(id, -1)


func _montar_detalhe() -> void:
	# O palco 3D sai antes de o painel ser desfeito; volta se o item tiver modelo.
	if _vitrine.get_parent() != null:
		_vitrine.get_parent().remove_child(_vitrine)
	_rotulos_das_fases.clear()
	_esvaziar(_detalhe)
	if _aba != "Sementes":
		_montar_detalhe_generico()
		_acertar_largura()
		return
	var item := _item(_selecionado)
	if item.is_empty():
		_aviso_no_detalhe(Textos.t("loja.escolha"))
		return

	var id := String(item["id"])
	var disponivel: bool = item.get("disponivel", false)

	var palco := _palco(184.0, true)
	var fases: Array = item.get("fases", [])
	if disponivel and not (Regras.culturas().get(id, {}) as Dictionary).is_empty():
		_vitrine.mostrar_cultura(id)
		# Os nomes das fases ficam no pé do palco, sob a planta, e acendem
		# conforme ela cresce.
		var sobre := VBoxContainer.new()
		sobre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sobre.add_theme_constant_override("separation", 2)
		palco.add_child(sobre)
		sobre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sobre.add_child(_vitrine)
		var linha_das_fases := HBoxContainer.new()
		linha_das_fases.mouse_filter = Control.MOUSE_FILTER_IGNORE
		linha_das_fases.alignment = BoxContainer.ALIGNMENT_CENTER
		linha_das_fases.add_theme_constant_override("separation", 6)
		sobre.add_child(linha_das_fases)
		for i in fases.size():
			var pilula := Pecas.painel(_material_da_fase(false))
			pilula.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pilula.add_child(Pecas.rotulo(String(fases[i]), 13))
			linha_das_fases.add_child(pilula)
			_rotulos_das_fases.append(pilula)
		var rodape := Control.new()
		rodape.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rodape.custom_minimum_size.y = 8.0
		sobre.add_child(rodape)
		_acender_fase(_vitrine.fase())
	else:
		_foto_no_palco(palco, _foto_da_semente(id))

	_categoria_e_nome(String(item.get("categoria", "")), String(item.get("nome", id)))

	if not disponivel:
		var texto := Pecas.rotulo(Textos.t("loja.indisponivel"), 16, Tokens.TEXTO_FRACO_NO_CLARO, Tokens.PESO_SEMI)
		texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_detalhe.add_child(texto)
		_detalhe.add_child(_botao_de_comprar(Textos.t("comum.em_breve"), false, false))
		_acertar_largura()
		return

	var preco := int(item.get("preco", 0))
	var numeros := HBoxContainer.new()
	numeros.add_theme_constant_override("separation", 6)
	_detalhe.add_child(numeros)
	_numero(numeros, Textos.t("loja.cresce_em"), _tempo_por_extenso(float(item.get("tempo_s", 0.0))), _arte("stat_sprout"))
	_numero(numeros, Textos.t("loja.colhe_titulo"), Textos.t("loja.por_tile", int(item.get("colheita", 0))), _arte("stat_basket"))
	_numero(numeros, Textos.t("loja.xp"), "+%d" % int(item.get("xp", 0)), _arte("stat_star"))

	# Quantidade: menos, número, mais e os atalhos, que somam ao que já está.
	var linha_da_quantidade := HBoxContainer.new()
	linha_da_quantidade.add_theme_constant_override("separation", 5)
	_detalhe.add_child(linha_da_quantidade)
	var menos := _atalho("−", 14.0, _quantidade <= 1)
	menos.name = "Menos"
	menos.tooltip_text = Textos.t("loja.menos")
	menos.pressed.connect(func() -> void: definir_quantidade(_quantidade - 1))
	linha_da_quantidade.add_child(menos)
	var numero := Pecas.rotulo(str(_quantidade), 24 if _quantidade < 100 else 21)
	numero.name = "Quantidade"
	numero.custom_minimum_size.x = 40.0
	numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	linha_da_quantidade.add_child(numero)
	var mais := _atalho("+", 14.0, _quantidade >= QUANTIDADE_MAXIMA)
	mais.name = "Mais"
	mais.tooltip_text = Textos.t("loja.mais")
	mais.pressed.connect(func() -> void: definir_quantidade(_quantidade + 1))
	linha_da_quantidade.add_child(mais)
	var meio := Control.new()
	meio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha_da_quantidade.add_child(meio)
	var maximo := quantidade_maxima()
	for atalho in ATALHOS_DE_QUANTIDADE:
		var botao := _atalho(Textos.t("loja.atalho", atalho), 9.0, _quantidade >= QUANTIDADE_MAXIMA)
		botao.name = "Somar%d" % atalho
		botao.tooltip_text = Textos.t("loja.atalho_dica", atalho)
		botao.pressed.connect(somar_quantidade.bind(atalho))
		linha_da_quantidade.add_child(botao)
	# Máx: o máximo que as moedas pagam. Sem moedas nem para uma, fica apagado.
	var botao_maximo := _atalho(Textos.t("loja.maximo"), 9.0, maximo < 1)
	botao_maximo.name = "Maximo"
	botao_maximo.tooltip_text = Textos.t("loja.maximo_dica", maximo) if maximo >= 1 else Textos.t("loja.maximo_sem_moedas")
	botao_maximo.pressed.connect(escolher_maximo)
	linha_da_quantidade.add_child(botao_maximo)

	var total := preco * _quantidade
	if _falta_nivel(item):
		_detalhe.add_child(_botao_de_comprar(Textos.t("loja.libera_no_nivel", int(item.get("nivel_minimo", 1))), false, false))
	elif total > _moedas:
		_detalhe.add_child(_botao_de_comprar(Textos.t("loja.faltam", _moedas_por_extenso(total - _moedas)), false, false))
	else:
		_detalhe.add_child(_botao_de_comprar(Textos.t("loja.comprar_por", total), true, true))
	_acertar_largura()


## Conteúdo mais largo que o previsto alarga a janela inteira, para o toldo
## continuar cobrindo a largura toda dela.
func _acertar_largura() -> void:
	_moldura.custom_minimum_size.x = maxf(LARGURA, _painel.get_combined_minimum_size().x)


## Pílula da linha da quantidade.
func _atalho(texto: String, margem: float, apagado: bool) -> Button:
	var botao := Pecas.pilula(texto, false, 38.0)
	botao.focus_mode = Control.FOCUS_NONE
	botao.disabled = apagado
	botao.add_theme_font_size_override("font_size", 16)
	botao.add_theme_color_override("font_disabled_color", Tokens.TEXTO_FRACO_NO_CLARO)
	for estado: String in ["normal", "hover", "pressed", "disabled"]:
		botao.add_theme_stylebox_override(estado, MaterialDeUI.pilula(false, "normal" if estado == "disabled" else estado).com_margem(margem, 4.0))
	if apagado:
		botao.modulate = Color(1.0, 1.0, 1.0, 0.55)
	return botao


func _material_da_fase(acesa: bool) -> StyleBox:
	if acesa:
		return MaterialDeUI.dica().com_margem(10.0, 1.0)
	return MaterialDeUI.card(Tokens.CAPSULA).com_margem(10.0, 1.0)


## Acende o rótulo da fase que a planta está mostrando.
func _acender_fase(indice: int) -> void:
	for i in _rotulos_das_fases.size():
		var pilula := _rotulos_das_fases[i]
		if not is_instance_valid(pilula):
			continue
		var acesa := i == indice
		pilula.add_theme_stylebox_override("panel", _material_da_fase(acesa))
		var rotulo := pilula.get_child(0) as Label
		rotulo.add_theme_color_override("font_color", Tokens.TEXTO_NO_ESCURO if acesa else Tokens.TEXTO_NO_CLARO)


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
	_paginas[_aba] = 0
	_reconstruir()


func _ao_tocar_no_veu(evento: InputEvent) -> void:
	var botao := evento as InputEventMouseButton
	if botao != null and not botao.pressed and botao.button_index == MOUSE_BUTTON_LEFT:
		fechar()
