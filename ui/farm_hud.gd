class_name FarmHud
extends CanvasLayer
## Interface do teste do início do jogo: recursos, "Primeiros passos", botões de
## ação, barra do modo de colocação, loja e avisos curtos.
##
## Não conhece as regras: só mostra o que a cena manda e avisa o que o jogador
## pediu, por sinais. Tudo é montado por código e funciona com clique e toque.

signal pediu_modo_colocacao
signal pediu_concluir_colocacao
signal pediu_cancelar
signal pediu_compra(cultura: String, quantidade: int)

const COR_FUNDO := Color(0.17, 0.11, 0.08, 0.88)
const COR_TEXTO := Color(1.0, 0.97, 0.90)
const COR_APAGADO := Color(1.0, 0.97, 0.90, 0.55)
const COR_FEITO := Color(0.56, 0.86, 0.38)
const COR_ATUAL := Color(1.0, 0.82, 0.30)
const COR_PENDENTE := Color(1.0, 1.0, 1.0, 0.28)
const PASSOS: Array[String] = [
	"Escolha um lugar e coloque um tile de terra",
	"Compre semente de milho na loja",
	"Plante o milho",
	"Espere crescer",
	"Colha",
]

var _raiz: Control
var _rotulo_moedas: Label
var _rotulo_sementes: Label
var _rotulo_colhido: Label
var _marcas_dos_passos: Array[ColorRect] = []
var _rotulos_dos_passos: Array[Label] = []
var _barra_de_acoes: Control
var _botao_cancelar: Button
var _barra_de_colocacao: Control
var _rotulo_de_colocacao: Label
var _aviso: Label
var _tween_do_aviso: Tween

var _loja: Control
var _rotulo_item: Label
var _rotulo_quantidade: Label
var _rotulo_total: Label
var _botao_comprar: Button
var _cultura_da_loja := ""
var _preco_da_loja := 0
var _quantidade_da_loja := 1
var _moedas := 0


func _init() -> void:
	layer = 2

	var tema := Theme.new()
	tema.default_font_size = 18

	_raiz = Control.new()
	_raiz.name = "Raiz"
	_raiz.theme = tema
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_raiz)
	_raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_montar_recursos()
	_montar_passos()
	_montar_acoes()
	_montar_aviso()
	_montar_loja()


# --- O que a cena manda mostrar ---

func configurar_loja(cultura: String, nome: String, preco: int) -> void:
	_cultura_da_loja = cultura
	_preco_da_loja = preco
	_rotulo_item.text = "%s · %s cada" % [nome, _moedas_por_extenso(preco)]
	_atualizar_loja()


func atualizar_recursos(moedas: int, sementes: int, colhido: int) -> void:
	_moedas = moedas
	_rotulo_moedas.text = "Moedas: %d" % moedas
	_rotulo_sementes.text = "Sementes de milho: %d" % sementes
	_rotulo_colhido.text = "Milho colhido: %d" % colhido
	_atualizar_loja()


## `feitos` tem um booleano por passo, na ordem de PASSOS.
func atualizar_passos(feitos: Array) -> void:
	var atual := feitos.find(false)
	for i in _rotulos_dos_passos.size():
		var feito: bool = i < feitos.size() and feitos[i]
		var cor := COR_PENDENTE
		var cor_do_texto := COR_APAGADO
		if feito:
			cor = COR_FEITO
		elif i == atual:
			cor = COR_ATUAL
			cor_do_texto = COR_TEXTO
		_marcas_dos_passos[i].color = cor
		_rotulos_dos_passos[i].add_theme_color_override("font_color", cor_do_texto)


func definir_modo_colocacao(ativo: bool, preco: int = 0) -> void:
	_barra_de_colocacao.visible = ativo
	_barra_de_acoes.visible = not ativo
	if ativo:
		var texto_do_preco := "grátis" if preco <= 0 else _moedas_por_extenso(preco)
		_rotulo_de_colocacao.text = "Toque numa casa livre para colocar a terra. Próximo tile: %s." % texto_do_preco


func definir_cancelar_visivel(visivel: bool) -> void:
	_botao_cancelar.visible = visivel


## Aviso curto no alto da tela, que some sozinho.
func mostrar_aviso(texto: String) -> void:
	if _tween_do_aviso != null and _tween_do_aviso.is_valid():
		_tween_do_aviso.kill()
	_aviso.text = texto
	_aviso.modulate.a = 1.0
	_aviso.visible = true
	_tween_do_aviso = create_tween()
	_tween_do_aviso.tween_interval(2.2)
	_tween_do_aviso.tween_property(_aviso, "modulate:a", 0.0, 0.4)
	_tween_do_aviso.tween_callback(_aviso.hide)


func abrir_loja() -> void:
	_quantidade_da_loja = 1
	_atualizar_loja()
	_loja.visible = true


func fechar_loja() -> void:
	_loja.visible = false


func loja_aberta() -> bool:
	return _loja.visible


func definir_quantidade_da_loja(quantidade: int) -> void:
	_quantidade_da_loja = clampi(quantidade, 1, 99)
	_atualizar_loja()


## Mesmo efeito de tocar em Comprar. A demonstração usa isso.
func confirmar_compra() -> void:
	pediu_compra.emit(_cultura_da_loja, _quantidade_da_loja)


# --- Montagem ---

func _montar_recursos() -> void:
	var painel := _criar_painel()
	_raiz.add_child(painel)
	painel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 16)

	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 22)
	painel.add_child(linha)
	_rotulo_moedas = _criar_recurso(linha, Color(1.0, 0.80, 0.26))
	_rotulo_sementes = _criar_recurso(linha, Color(0.86, 0.72, 0.46))
	_rotulo_colhido = _criar_recurso(linha, Color(0.56, 0.86, 0.38))


func _criar_recurso(pai: Control, cor: Color) -> Label:
	var grupo := HBoxContainer.new()
	grupo.add_theme_constant_override("separation", 8)
	pai.add_child(grupo)
	grupo.add_child(_criar_marca(cor))
	var rotulo := Label.new()
	grupo.add_child(rotulo)
	return rotulo


func _montar_passos() -> void:
	var painel := _criar_painel()
	_raiz.add_child(painel)
	painel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	painel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)

	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 6)
	painel.add_child(coluna)

	var titulo := Label.new()
	titulo.text = "Primeiros passos"
	titulo.add_theme_font_size_override("font_size", 20)
	coluna.add_child(titulo)

	for i in PASSOS.size():
		var linha := HBoxContainer.new()
		linha.add_theme_constant_override("separation", 10)
		coluna.add_child(linha)
		var marca := _criar_marca(COR_PENDENTE)
		linha.add_child(marca)
		var rotulo := Label.new()
		rotulo.text = "%d. %s" % [i + 1, PASSOS[i]]
		linha.add_child(rotulo)
		_marcas_dos_passos.append(marca)
		_rotulos_dos_passos.append(rotulo)


func _montar_acoes() -> void:
	# Barra normal: Colocar terra, Loja e Cancelar.
	var painel := _criar_painel()
	_barra_de_acoes = painel
	_raiz.add_child(painel)
	painel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	painel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	painel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 16)

	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 12)
	painel.add_child(linha)
	_criar_botao(linha, "Colocar terra", func() -> void: pediu_modo_colocacao.emit())
	_criar_botao(linha, "Loja", abrir_loja)
	_botao_cancelar = _criar_botao(linha, "Cancelar", func() -> void: pediu_cancelar.emit())
	_botao_cancelar.visible = false

	# Barra do modo de colocação: instrução, preço e Concluir.
	var painel_colocacao := _criar_painel()
	_barra_de_colocacao = painel_colocacao
	_raiz.add_child(painel_colocacao)
	painel_colocacao.grow_horizontal = Control.GROW_DIRECTION_BOTH
	painel_colocacao.grow_vertical = Control.GROW_DIRECTION_BEGIN
	painel_colocacao.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 16)
	painel_colocacao.visible = false

	var linha_colocacao := HBoxContainer.new()
	linha_colocacao.add_theme_constant_override("separation", 16)
	painel_colocacao.add_child(linha_colocacao)
	_rotulo_de_colocacao = Label.new()
	linha_colocacao.add_child(_rotulo_de_colocacao)
	_criar_botao(linha_colocacao, "Concluir", func() -> void: pediu_concluir_colocacao.emit())


func _montar_aviso() -> void:
	_aviso = Label.new()
	_aviso.visible = false
	_aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso.add_theme_font_size_override("font_size", 22)
	_aviso.add_theme_color_override("font_color", COR_TEXTO)
	_aviso.add_theme_color_override("font_outline_color", Color(0.17, 0.11, 0.08))
	_aviso.add_theme_constant_override("outline_size", 8)
	_raiz.add_child(_aviso)
	_aviso.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_aviso.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 96)


func _montar_loja() -> void:
	var painel := _criar_painel()
	_loja = painel
	_raiz.add_child(painel)
	painel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	painel.grow_vertical = Control.GROW_DIRECTION_BOTH
	painel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	painel.visible = false

	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 14)
	painel.add_child(coluna)

	var titulo := Label.new()
	titulo.text = "Loja"
	titulo.add_theme_font_size_override("font_size", 24)
	coluna.add_child(titulo)

	_rotulo_item = Label.new()
	coluna.add_child(_rotulo_item)

	var linha_quantidade := HBoxContainer.new()
	linha_quantidade.add_theme_constant_override("separation", 12)
	coluna.add_child(linha_quantidade)
	var rotulo := Label.new()
	rotulo.text = "Quantidade"
	linha_quantidade.add_child(rotulo)
	var menos := _criar_botao(linha_quantidade, "-", func() -> void: definir_quantidade_da_loja(_quantidade_da_loja - 1))
	menos.custom_minimum_size.x = 48.0
	_rotulo_quantidade = Label.new()
	_rotulo_quantidade.custom_minimum_size.x = 40.0
	_rotulo_quantidade.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	linha_quantidade.add_child(_rotulo_quantidade)
	var mais := _criar_botao(linha_quantidade, "+", func() -> void: definir_quantidade_da_loja(_quantidade_da_loja + 1))
	mais.custom_minimum_size.x = 48.0

	_rotulo_total = Label.new()
	coluna.add_child(_rotulo_total)

	var linha_botoes := HBoxContainer.new()
	linha_botoes.add_theme_constant_override("separation", 12)
	coluna.add_child(linha_botoes)
	_botao_comprar = _criar_botao(linha_botoes, "Comprar", confirmar_compra)
	_criar_botao(linha_botoes, "Fechar", fechar_loja)


func _atualizar_loja() -> void:
	if _rotulo_quantidade == null:
		return
	var total := _preco_da_loja * _quantidade_da_loja
	_rotulo_quantidade.text = str(_quantidade_da_loja)
	if total > _moedas:
		_rotulo_total.text = "Total: %s. Faltam %s." % [_moedas_por_extenso(total), _moedas_por_extenso(total - _moedas)]
	else:
		_rotulo_total.text = "Total: %s." % _moedas_por_extenso(total)
	_botao_comprar.disabled = total > _moedas


func _moedas_por_extenso(valor: int) -> String:
	return "1 moeda" if valor == 1 else "%d moedas" % valor


func _criar_painel() -> PanelContainer:
	var fundo := StyleBoxFlat.new()
	fundo.bg_color = COR_FUNDO
	fundo.set_corner_radius_all(14)
	fundo.content_margin_left = 18.0
	fundo.content_margin_right = 18.0
	fundo.content_margin_top = 12.0
	fundo.content_margin_bottom = 12.0
	var painel := PanelContainer.new()
	painel.add_theme_stylebox_override("panel", fundo)
	return painel


func _criar_marca(cor: Color) -> ColorRect:
	var marca := ColorRect.new()
	marca.color = cor
	marca.custom_minimum_size = Vector2(14.0, 14.0)
	marca.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	marca.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return marca


func _criar_botao(pai: Control, texto: String, acao: Callable) -> Button:
	var botao := Button.new()
	botao.text = texto
	botao.focus_mode = Control.FOCUS_NONE
	botao.custom_minimum_size = Vector2(0.0, 44.0)
	botao.pressed.connect(acao)
	pai.add_child(botao)
	return botao
