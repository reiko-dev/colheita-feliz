class_name FarmHud
extends CanvasLayer
## Interface do teste do início do jogo: recursos, "Primeiros passos", barra de
## ferramentas, botões da câmera, dica da ferramenta em uso, confirmação,
## avisos curtos e a loja (LojaFeirinha).
##
## Não conhece as regras: só mostra o que a cena manda e avisa o que o jogador
## pediu, por sinais. Tudo é montado por código e funciona com clique e toque.

signal pediu_ferramenta(nome: String)
signal pediu_semente(cultura: String)
signal pediu_loja
signal pediu_venda
signal pediu_cancelar
signal pediu_camera(acao: String)
signal respondeu_confirmacao(aceitou: bool)

const COR_FEITO := Color("3f8a24")
const COR_ATUAL := Color("f2b544")
const COR_PENDENTE := Color("e6d5b0")
## Distância do aviso até o alto da tela.
const ALTURA_DO_AVISO := 78.0
const PASSOS: Array[String] = [
	"Coloque um tile de terra",
	"Plante uma semente",
	"Espere crescer",
	"Colha",
	"Venda a colheita",
	"Compre mais semente na loja",
]
## Ferramentas da barra: nome que vai no sinal, ícone e rótulo.
const FERRAMENTAS: Array[Array] = [
	["nenhuma", "ponteiro", "Andar"],
	["terra", "pa", "Terra"],
	["plantar", "plantar", "Plantar"],
	["mover", "mover", "Mover"],
	["excluir", "excluir", "Excluir"],
]
## Botões da câmera, em duas colunas: ação que vai no sinal, ícone e dica.
const CAMERA: Array[Array] = [
	["zoom_mais", "mais", "Aproximar"],
	["zoom_menos", "menos", "Afastar"],
	["girar_esq", "girar_esq", "Girar para a esquerda"],
	["girar_dir", "girar_dir", "Girar para a direita"],
	["inclinar_cima", "inclinar_cima", "Olhar mais de cima"],
	["inclinar_baixo", "inclinar_baixo", "Olhar mais de lado"],
	["centralizar", "centralizar", "Voltar a câmera"],
	["tela_cheia", "tela_cheia", "Tela cheia"],
]

var loja: LojaFeirinha

var _raiz: Control
var _rotulo_moedas: Label
var _rotulo_sementes: Label
var _rotulo_colhido: Label
var _pilula_sementes: Control
var _pilula_colhido: Control
var _icone_sementes: TextureRect
var _icone_colhido: TextureRect
## Seletor de sementes, acima da barra, enquanto a ferramenta Plantar está em uso.
var _seletor: HBoxContainer
var _botoes_de_semente: Dictionary = {}
var _ferramenta_atual := ""
var _culturas: Array = []
var _semente_escolhida := ""
var _botao_vender: Button
var _marcas_dos_passos: Array[Panel] = []
var _rotulos_dos_passos: Array[Label] = []
var _botoes_de_ferramenta: Dictionary = {}
var _botao_cancelar: Button
var _dica: PanelContainer
var _rotulo_da_dica: Label
var _aviso: PanelContainer
var _rotulo_do_aviso: Label
var _tween_do_aviso: Tween
var _confirmacao: Control
var _titulo_da_confirmacao: Label
var _texto_da_confirmacao: Label
var _botao_confirmar: Button
var _cursor_falso: TextureRect


func _init() -> void:
	layer = 2

	var tema := Theme.new()
	tema.default_font_size = 17

	_raiz = Control.new()
	_raiz.name = "Raiz"
	_raiz.theme = tema
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_raiz)
	_raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_montar_recursos()
	_montar_passos()
	_montar_camera()
	_montar_ferramentas()

	loja = LojaFeirinha.new()
	loja.name = "Loja"
	_raiz.add_child(loja)
	loja.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_montar_confirmacao()
	_montar_aviso()

	_cursor_falso = TextureRect.new()
	_cursor_falso.name = "CursorFalso"
	_cursor_falso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor_falso.visible = false
	_raiz.add_child(_cursor_falso)


# --- O que a cena manda mostrar ---

## `valor_da_venda` é quanto rende vender tudo o que está colhido. O botão de
## vender só aparece quando há o que vender.
func atualizar_recursos(moedas: int, sementes: int, colhido: int, valor_da_venda: int = 0) -> void:
	_rotulo_moedas.text = str(moedas)
	_rotulo_sementes.text = str(sementes)
	_rotulo_colhido.text = str(colhido)
	_botao_vender.visible = colhido > 0
	_botao_vender.text = "Vender por %d" % valor_da_venda
	_botao_vender.tooltip_text = "Vende toda a colheita guardada"


## Uma entrada por cultura: {id, nome, sementes, colhido, foto (Texture2D ou nulo)}.
## `escolhida` é a semente da ferramenta Plantar.
func atualizar_culturas(culturas: Array, escolhida: String) -> void:
	_culturas = culturas
	_semente_escolhida = escolhida
	var colheita: Array[String] = []
	var maior := 0
	var foto_da_maior: Texture2D = null
	for cultura: Dictionary in culturas:
		var id := String(cultura["id"])
		var foto: Texture2D = cultura.get("foto")
		if id == escolhida:
			_pilula_sementes.tooltip_text = "Sementes de %s" % String(cultura["nome"]).to_lower()
			_icone_sementes.texture = foto if foto != null else Estilo.icone("semente")
		var colhido := int(cultura.get("colhido", 0))
		if colhido > 0:
			colheita.append("%d de %s" % [colhido, String(cultura["nome"]).to_lower()])
			if colhido > maior and foto != null:
				maior = colhido
				foto_da_maior = foto
	_pilula_colhido.tooltip_text = "Colheita guardada: " + (", ".join(colheita) if not colheita.is_empty() else "nada")
	_icone_colhido.texture = foto_da_maior if foto_da_maior != null else Estilo.icone("milho")
	_reconstruir_seletor()


## `feitos` tem um booleano por passo, na ordem de PASSOS.
func atualizar_passos(feitos: Array) -> void:
	var atual := feitos.find(false)
	for i in _rotulos_dos_passos.size():
		var feito: bool = i < feitos.size() and feitos[i]
		var cor := COR_PENDENTE
		var cor_do_texto := Estilo.CINZA
		if feito:
			cor = COR_FEITO
		elif i == atual:
			cor = COR_ATUAL
			cor_do_texto = Estilo.MARROM_ESCURO
		_marcas_dos_passos[i].add_theme_stylebox_override("panel", Estilo.caixa(cor, 7))
		_rotulos_dos_passos[i].add_theme_color_override("font_color", cor_do_texto)


## Destaca a ferramenta em uso na barra e mostra a dica dela. Dica vazia some.
func definir_ferramenta(nome: String, dica: String = "") -> void:
	for chave: String in _botoes_de_ferramenta:
		var botao: BotaoDeIcone = _botoes_de_ferramenta[chave]
		botao.ativo = chave == nome
	_rotulo_da_dica.text = dica
	_dica.visible = dica != ""
	_ferramenta_atual = nome
	_seletor.visible = nome == "plantar" and _culturas.size() > 1


## O botão some sem sair do lugar, para a barra não andar debaixo do dedo.
func definir_cancelar_visivel(visivel: bool) -> void:
	_botao_cancelar.modulate.a = 1.0 if visivel else 0.0
	_botao_cancelar.disabled = not visivel
	_botao_cancelar.mouse_filter = Control.MOUSE_FILTER_STOP if visivel else Control.MOUSE_FILTER_IGNORE


## Aviso curto no alto da tela, que some sozinho.
func mostrar_aviso(texto: String) -> void:
	if _tween_do_aviso != null and _tween_do_aviso.is_valid():
		_tween_do_aviso.kill()
	_rotulo_do_aviso.text = texto
	# O painel encolhe para o texto novo e volta para o meio da tela.
	_aviso.size = _aviso.get_combined_minimum_size()
	_aviso.position = Vector2((_raiz.size.x - _aviso.size.x) * 0.5, ALTURA_DO_AVISO)
	_aviso.modulate.a = 1.0
	_aviso.visible = true
	_tween_do_aviso = create_tween()
	_tween_do_aviso.tween_interval(2.4)
	_tween_do_aviso.tween_property(_aviso, "modulate:a", 0.0, 0.4)
	_tween_do_aviso.tween_callback(_aviso.hide)


## Abre a caixa de confirmação. A resposta sai em `respondeu_confirmacao`.
func pedir_confirmacao(titulo: String, texto: String, rotulo_do_sim: String) -> void:
	_titulo_da_confirmacao.text = titulo
	_texto_da_confirmacao.text = texto
	_botao_confirmar.text = rotulo_do_sim
	_confirmacao.visible = true


func confirmacao_aberta() -> bool:
	return _confirmacao.visible


## Mesmo efeito de tocar num dos botões da confirmação. A demonstração usa isso.
func responder_confirmacao(aceitou: bool) -> void:
	if not _confirmacao.visible:
		return
	_confirmacao.visible = false
	respondeu_confirmacao.emit(aceitou)


## Verdadeiro enquanto a loja ou a confirmação cobrem o jogo.
func tem_janela_aberta() -> bool:
	return loja.aberta() or _confirmacao.visible


## Desenha um cursor na tela, para a gravação da demonstração, que não tem mouse.
## `ponta` é o ponto do desenho que fica em cima de `posicao`. Textura nula some.
func definir_cursor_falso(textura: Texture2D, posicao: Vector2 = Vector2.ZERO, ponta: Vector2 = Vector2.ZERO) -> void:
	_cursor_falso.visible = textura != null
	if textura != null:
		_cursor_falso.texture = textura
		_cursor_falso.size = textura.get_size()
		_cursor_falso.position = posicao - ponta


# --- Montagem ---

func _montar_recursos() -> void:
	var linha := HBoxContainer.new()
	linha.name = "Recursos"
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_theme_constant_override("separation", 10)
	_raiz.add_child(linha)
	linha.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 16)
	_rotulo_moedas = _criar_recurso(linha, "moeda", "Moedas")
	_rotulo_sementes = _criar_recurso(linha, "semente", "Sementes")
	_pilula_sementes = _rotulo_sementes.get_parent().get_parent()
	_icone_sementes = _rotulo_sementes.get_parent().get_child(0)
	_rotulo_colhido = _criar_recurso(linha, "milho", "Colheita guardada")
	_pilula_colhido = _rotulo_colhido.get_parent().get_parent()
	_icone_colhido = _rotulo_colhido.get_parent().get_child(0)
	_botao_vender = Estilo.botao_de_texto("Vender", Estilo.VERDE, Estilo.VERDE_ESCURO, Color.WHITE)
	_botao_vender.name = "Vender"
	_botao_vender.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_botao_vender.icon = Estilo.icone("moeda")
	_botao_vender.add_theme_constant_override("icon_max_width", 24)
	_botao_vender.visible = false
	_botao_vender.pressed.connect(func() -> void: pediu_venda.emit())
	linha.add_child(_botao_vender)


func _criar_recurso(pai: Control, nome_do_icone: String, dica: String) -> Label:
	var estilo := Estilo.caixa(Estilo.CREME, 22, 3)
	estilo.content_margin_left = 8.0
	estilo.content_margin_right = 16.0
	estilo.content_margin_top = 5.0
	estilo.content_margin_bottom = 8.0
	var pilula := Estilo.painel(estilo)
	pilula.tooltip_text = dica
	pai.add_child(pilula)
	var linha := HBoxContainer.new()
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_theme_constant_override("separation", 8)
	pilula.add_child(linha)
	linha.add_child(Estilo.imagem(Estilo.icone(nome_do_icone), 30.0))
	var rotulo := Estilo.rotulo("0", 20, Estilo.MARROM, true)
	rotulo.custom_minimum_size.x = 26.0
	linha.add_child(rotulo)
	return rotulo


func _montar_passos() -> void:
	var painel := Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.CREME, 20, 4), 18.0, 12.0))
	painel.name = "PrimeirosPassos"
	painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(painel)
	painel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	painel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)

	var coluna := VBoxContainer.new()
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.add_theme_constant_override("separation", 5)
	painel.add_child(coluna)
	coluna.add_child(Estilo.rotulo("Primeiros passos", 19, Estilo.MARROM, true))

	for i in PASSOS.size():
		var linha := HBoxContainer.new()
		linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
		linha.add_theme_constant_override("separation", 10)
		coluna.add_child(linha)
		var marca := Panel.new()
		marca.custom_minimum_size = Vector2(14.0, 14.0)
		marca.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		marca.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marca.add_theme_stylebox_override("panel", Estilo.caixa(COR_PENDENTE, 7))
		linha.add_child(marca)
		var rotulo := Estilo.rotulo("%d. %s" % [i + 1, PASSOS[i]], 16, Estilo.CINZA)
		linha.add_child(rotulo)
		_marcas_dos_passos.append(marca)
		_rotulos_dos_passos.append(rotulo)


func _montar_camera() -> void:
	var grade := GridContainer.new()
	grade.name = "Camera"
	grade.columns = 2
	grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grade.add_theme_constant_override("h_separation", 8)
	grade.add_theme_constant_override("v_separation", 8)
	_raiz.add_child(grade)
	grade.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grade.grow_vertical = Control.GROW_DIRECTION_BEGIN
	grade.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	for item: Array in CAMERA:
		var acao := String(item[0])
		var botao := BotaoDeIcone.new(String(item[1]), "", 48.0, 28.0)
		botao.tooltip_text = String(item[2])
		botao.pressed.connect(func() -> void: pediu_camera.emit(acao))
		grade.add_child(botao)


func _montar_ferramentas() -> void:
	# Coluna de baixo: a dica da ferramenta em uso e, embaixo dela, a barra.
	var coluna := VBoxContainer.new()
	coluna.name = "Ferramentas"
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.alignment = BoxContainer.ALIGNMENT_END
	coluna.add_theme_constant_override("separation", 10)
	_raiz.add_child(coluna)
	coluna.grow_horizontal = Control.GROW_DIRECTION_BOTH
	coluna.grow_vertical = Control.GROW_DIRECTION_BEGIN
	coluna.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 14)

	_dica = Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.MARROM_ESCURO, 18), 18.0, 8.0))
	_dica.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dica.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_dica.visible = false
	coluna.add_child(_dica)
	_rotulo_da_dica = Estilo.rotulo("", 17, Estilo.TOLDO_CLARO)
	_dica.add_child(_rotulo_da_dica)

	_seletor = HBoxContainer.new()
	_seletor.name = "SeletorDeSementes"
	_seletor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seletor.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_seletor.add_theme_constant_override("separation", 8)
	_seletor.visible = false
	coluna.add_child(_seletor)

	var barra := HBoxContainer.new()
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barra.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	barra.add_theme_constant_override("separation", 10)
	coluna.add_child(barra)

	for item: Array in FERRAMENTAS:
		var nome := String(item[0])
		var botao := BotaoDeIcone.new(String(item[1]), String(item[2]), 76.0, 42.0)
		botao.pressed.connect(func() -> void: pediu_ferramenta.emit(nome))
		barra.add_child(botao)
		_botoes_de_ferramenta[nome] = botao

	var espaco := Control.new()
	espaco.custom_minimum_size.x = 8.0
	espaco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barra.add_child(espaco)

	var botao_loja := BotaoDeIcone.new("loja", "Loja", 76.0, 42.0)
	botao_loja.pressed.connect(func() -> void: pediu_loja.emit())
	barra.add_child(botao_loja)

	_botao_cancelar = BotaoDeIcone.new("fechar", "Cancelar", 76.0, 34.0)
	_botao_cancelar.tooltip_text = "Cancela a ação em andamento e esvazia a fila"
	_botao_cancelar.pressed.connect(func() -> void: pediu_cancelar.emit())
	barra.add_child(_botao_cancelar)
	definir_cancelar_visivel(false)


## Um botão por cultura com a foto da planta madura, o nome e quantas
## sementes sobram. A semente escolhida fica verde. Sem semente, o botão
## continua tocável: a recusa explica que falta comprar.
func _reconstruir_seletor() -> void:
	var ids: Array[String] = []
	for cultura: Dictionary in _culturas:
		ids.append(String(cultura["id"]))
	if ",".join(ids) != ",".join(_botoes_de_semente.keys()):
		for filho in _seletor.get_children():
			filho.queue_free()
		_botoes_de_semente.clear()
		for id in ids:
			var botao := BotaoDeIcone.new("semente", id, 86.0, 40.0)
			botao.name = "Semente_" + id
			botao.pressed.connect(func() -> void: pediu_semente.emit(id))
			_seletor.add_child(botao)
			_botoes_de_semente[id] = botao
	for cultura: Dictionary in _culturas:
		var id := String(cultura["id"])
		var botao: BotaoDeIcone = _botoes_de_semente[id]
		var foto: Texture2D = cultura.get("foto")
		var sementes := int(cultura["sementes"])
		botao.definir_figura(foto if foto != null else Estilo.icone("semente"), 40.0)
		botao.definir_texto("%s · %d" % [String(cultura["nome"]), sementes])
		botao.tooltip_text = "%s: %d sementes" % [String(cultura["nome"]), sementes]
		botao.ativo = id == _semente_escolhida
		botao.modulate.a = 1.0 if sementes > 0 or botao.ativo else 0.6
	_seletor.visible = _ferramenta_atual == "plantar" and _culturas.size() > 1


func _montar_aviso() -> void:
	_aviso = Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.CREME, 20, 4), 22.0, 10.0))
	_aviso.name = "Aviso"
	_aviso.visible = false
	_aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(_aviso)
	_aviso.position = Vector2(0.0, ALTURA_DO_AVISO)
	_rotulo_do_aviso = Estilo.rotulo("", 20, Estilo.MARROM_ESCURO, true)
	_rotulo_do_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso.add_child(_rotulo_do_aviso)


func _montar_confirmacao() -> void:
	_confirmacao = Control.new()
	_confirmacao.name = "Confirmacao"
	_confirmacao.visible = false
	_raiz.add_child(_confirmacao)
	_confirmacao.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# O véu segura os toques: enquanto a pergunta está aberta, nada atrás responde.
	var veu := ColorRect.new()
	veu.color = Estilo.VEU
	veu.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirmacao.add_child(veu)
	veu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var centro := CenterContainer.new()
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_confirmacao.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var painel := Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.CREME, 26, 6), 28.0, 24.0))
	painel.custom_minimum_size.x = 460.0
	centro.add_child(painel)

	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 14)
	painel.add_child(coluna)

	var cabecalho := HBoxContainer.new()
	cabecalho.add_theme_constant_override("separation", 12)
	coluna.add_child(cabecalho)
	cabecalho.add_child(Estilo.imagem(Estilo.icone("excluir"), 44.0))
	_titulo_da_confirmacao = Estilo.rotulo("", 24, Estilo.MARROM_ESCURO, true)
	cabecalho.add_child(_titulo_da_confirmacao)

	_texto_da_confirmacao = Estilo.rotulo("", 18, Estilo.CINZA)
	_texto_da_confirmacao.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto_da_confirmacao.custom_minimum_size.x = 404.0
	coluna.add_child(_texto_da_confirmacao)

	var botoes := HBoxContainer.new()
	botoes.alignment = BoxContainer.ALIGNMENT_END
	botoes.add_theme_constant_override("separation", 12)
	coluna.add_child(botoes)
	var botao_nao := Estilo.botao_de_texto("Cancelar", Estilo.CREME_ESCURO, Estilo.AREIA, Estilo.MARROM)
	botao_nao.pressed.connect(responder_confirmacao.bind(false))
	botoes.add_child(botao_nao)
	_botao_confirmar = Estilo.botao_de_texto("Excluir", Estilo.CORAL, Estilo.CORAL_ESCURO, Color.WHITE)
	_botao_confirmar.pressed.connect(responder_confirmacao.bind(true))
	botoes.add_child(_botao_confirmar)
