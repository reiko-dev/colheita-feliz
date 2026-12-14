class_name JanelaAmigos
extends Control
## Vizinhança: tudo o que se faz com os amigos, em três abas em pílula.
## - Presentes: os presentes que chegaram (Receber, depois Retribuir) e o
##   "Mandar presente", em que o jogador escolhe o material e marca vários
##   amigos de uma vez.
## - Pedidos: o que os amigos pediram para as obras deles (Mandar 1) e os
##   pedidos que o jogador fez hoje.
## - Amigos: a lista com Visitar e remover, os pedidos de amizade, o apelido,
##   o campo de adicionar e quem ajudou na fazenda.
##
## Não fala com o servidor: mostra o que a cena manda e avisa o que o jogador
## pediu, por sinais.

signal pediu_apelido(apelido: String)
signal pediu_amizade(quem: String)
signal respondeu_pedido(amizade: String, aceitar: bool)
signal pediu_visita(jogador: String)
signal pediu_presente(jogador: String)
## Mandar o presente escolhido para vários amigos de uma vez.
signal pediu_presente_para_varios(jogadores: Array)
## Devolver ao amigo um presente igual ao que ele mandou.
signal pediu_retribuir(jogador: String, material: String)
signal pediu_remocao(jogador: String, apelido: String)
signal pediu_receber(presente: String)
signal pediu_receber_todos
## O jogador quer mandar ao amigo o material que ele pediu.
signal pediu_mandar_material(pedido: String)
## O jogador escolheu o material de obra que vai junto com os presentes.
signal escolheu_material(material: String)
signal fechou

const LARGURA := 1100.0
const ALTURA := 560.0
const LARGURA_DA_PLACA := 330.0
const ABAS := ["presentes", "pedidos", "amigos"]
const ICONES_DAS_ABAS := {"presentes": "gift_box", "pedidos": "ask_hand", "amigos": "hud_friends"}
## Ícone 3D de cada material de obra.
const ICONES_DOS_MATERIAIS := {
	"tabua": "mat_plank", "prego": "mat_nail", "pedra_bruta": "mat_stone", "corda": "mat_rope",
	"lona": "mat_canvas", "tela": "mat_mesh", "telha": "mat_tile", "balde": "mat_bucket",
}
const ICONES_DAS_CULTURAS := {
	"milho": "crop_corn", "cenoura": "crop_carrot", "alface": "crop_lettuce", "tomate": "crop_tomato",
	"morango": "crop_strawberry", "abobora": "crop_pumpkin", "batata": "crop_potato",
	"rabanete": "crop_radish", "arroz": "crop_rice", "trigo": "crop_wheat",
}
## Fundo do retrato de cada amigo, escolhido pelo id para não mudar.
const FUNDOS_DOS_RETRATOS: Array[Color] = [
	Color("9fd0c9"), Color("f2b8a8"), Color("c7d99a"), Color("d6c1ef"), Color("ffd59a"), Color("a8c8f2"),
]
const RETRATO := "res://assets/ui/avatar/retrato_fazendeiro.png"

var _dados: Dictionary = {}
var _aba := "presentes"
## Amigos desmarcados no "Mandar presente" (todo amigo que pode receber começa
## marcado).
var _desmarcados: Dictionary = {}

var _abas_caixa: HBoxContainer
var _rotulo_do_codigo: Label
var _botao_copiar: Button
var _mensagem: Label
var _conteudo: HBoxContainer
var _campo_do_apelido: LineEdit
var _campo_do_amigo: LineEdit


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# O véu fecha a janela quando o toque cai fora dela.
	var veu := ColorRect.new()
	veu.name = "Veu"
	veu.color = Tokens.VEU
	veu.mouse_filter = Control.MOUSE_FILTER_STOP
	veu.gui_input.connect(_ao_tocar_no_veu)
	add_child(veu)
	veu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var centro := CenterContainer.new()
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centro.offset_top = 30.0
	var moldura := Control.new()
	moldura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	moldura.custom_minimum_size = Vector2(LARGURA, ALTURA)
	centro.add_child(moldura)

	var painel := Pecas.painel(MaterialDeUI.painel().com_margens(20.0, 50.0, 20.0, 18.0))
	painel.name = "Painel"
	painel.mouse_filter = Control.MOUSE_FILTER_STOP
	moldura.add_child(painel)
	painel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var corpo := VBoxContainer.new()
	corpo.add_theme_constant_override("separation", 10)
	painel.add_child(corpo)

	# Abas em pílula e, à direita, o código de amigo.
	var topo := HBoxContainer.new()
	topo.add_theme_constant_override("separation", 10)
	corpo.add_child(topo)
	_abas_caixa = HBoxContainer.new()
	_abas_caixa.name = "Abas"
	_abas_caixa.add_theme_constant_override("separation", 10)
	_abas_caixa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topo.add_child(_abas_caixa)
	_rotulo_do_codigo = Pecas.rotulo("", Tokens.LETRA_CORPO)
	_rotulo_do_codigo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	topo.add_child(_rotulo_do_codigo)
	var copiar := Pecas.botao_secundario(Textos.t("amigos.copiar"))
	copiar.name = "Copiar"
	copiar.custom_minimum_size.y = 40.0
	copiar.add_theme_font_size_override("font_size", 16)
	copiar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	copiar.pressed.connect(_copiar_codigo)
	_botao_copiar = copiar
	topo.add_child(copiar)

	_mensagem = Pecas.rotulo("", Tokens.LETRA_CORPO, Tokens.SUCESSO)
	_mensagem.name = "Mensagem"
	_mensagem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mensagem.visible = false
	corpo.add_child(_mensagem)

	_conteudo = HBoxContainer.new()
	_conteudo.name = "Conteudo"
	_conteudo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_conteudo.add_theme_constant_override("separation", 14)
	corpo.add_child(_conteudo)

	# Os campos vivem fora da reconstrução, para não perder o que se digita.
	_campo_do_apelido = _criar_campo(Textos.t("amigos.apelido_dica"), 16)
	_campo_do_apelido.name = "CampoDoApelido"
	_campo_do_apelido.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_campo_do_apelido.text_submitted.connect(func(_texto: String) -> void: _enviar_apelido())
	_campo_do_amigo = _criar_campo(Textos.t("amigos.adicionar_dica"), 64)
	_campo_do_amigo.name = "CampoDoAmigo"
	_campo_do_amigo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_campo_do_amigo.text_submitted.connect(func(_texto: String) -> void: _enviar_pedido())

	# Placa com folhas e o fechar, por cima do painel.
	var enfeites := Control.new()
	enfeites.mouse_filter = Control.MOUSE_FILTER_IGNORE
	moldura.add_child(enfeites)
	enfeites.anchor_left = 0.5
	enfeites.anchor_right = 0.5
	var maco := Tokens.icone_3d("leaf_cluster")
	if maco == null and ResourceLoader.exists("res://assets/ui/feirinha/leaf_cluster.png"):
		maco = load("res://assets/ui/feirinha/leaf_cluster.png") as Texture2D
	if maco != null:
		_solta(enfeites, maco, Vector2(-LARGURA_DA_PLACA * 0.5 - 40.0, -32.0), 64.0, false)
		_solta(enfeites, maco, Vector2(LARGURA_DA_PLACA * 0.5 - 24.0, -32.0), 64.0, true)
	var placa := PlacaDeTitulo.new(Textos.t("amigos.titulo"), false, LARGURA_DA_PLACA)
	placa.name = "Placa"
	placa.custom_minimum_size.y = 72.0
	enfeites.add_child(placa)
	placa.position = Vector2(-LARGURA_DA_PLACA * 0.5, -36.0)
	placa.size = Vector2(LARGURA_DA_PLACA, 72.0)

	var fechar_botao := BotaoFechar.new(48.0)
	fechar_botao.name = "Fechar"
	fechar_botao.tooltip_text = Textos.t("comum.fechar")
	fechar_botao.pressed.connect(fechar)
	moldura.add_child(fechar_botao)
	fechar_botao.anchor_left = 1.0
	fechar_botao.anchor_right = 1.0
	fechar_botao.offset_left = -62.0
	fechar_botao.offset_right = -14.0
	fechar_botao.offset_top = -14.0
	fechar_botao.offset_bottom = 34.0


# --- O que a cena manda ---

## `dados` traz:
## - "conectado": se dá para falar com o servidor agora.
## - "carregando": a lista ainda está chegando.
## - "jogador": {apelido, codigo_de_amigo}.
## - "amigos", "pedidos_recebidos", "pedidos_enviados": como em `amigos()` do
##   servidor ({id, apelido, nivel, amizade, presente_enviado_hoje, ...}).
## - "presentes": os que esperam, [{id, de: {id, apelido}, cultura,
##   nome_da_cultura, quantidade, material, material_quantidade, texto_do_material, enviado_em}].
## - "presentes_recebidos": os recebidos nesta sessão, no mesmo formato.
## - "ajudas": [{de: {apelido}, nome_da_cultura}].
## - "pedidos_de_material": [{id, de, material, nome_do_material}].
## - "meus_pedidos_de_hoje": [{material, nome}].
## - "presente": o que se manda, {cultura, nome_da_cultura, quantidade, material,
##   quantidade_de_material, materiais: [{id, nome}]}.
## - "agora": segundos, para escrever "há 2 h".
func atualizar(dados: Dictionary) -> void:
	var apelido_antes := String((_dados.get("jogador", {}) as Dictionary).get("apelido", ""))
	_dados = dados
	var jogador: Dictionary = dados.get("jogador", {})
	var apelido := String(jogador.get("apelido", ""))
	if not _campo_do_apelido.has_focus() or apelido != apelido_antes:
		_campo_do_apelido.text = apelido
	var codigo := String(jogador.get("codigo_de_amigo", ""))
	_rotulo_do_codigo.text = Textos.t("amigos.seu_codigo", codigo) if codigo != "" else ""
	if visible:
		_reconstruir()


## Recado curto no alto: o resultado do último pedido.
func mostrar_mensagem(texto: String, erro: bool = false) -> void:
	_mensagem.text = texto
	_mensagem.add_theme_color_override("font_color", Tokens.PERIGO_ESCURO if erro else Tokens.SUCESSO)
	_mensagem.visible = texto != ""


func mensagem() -> String:
	return _mensagem.text if _mensagem.visible else ""


## Abre na aba Presentes (ou na pedida).
func abrir(aba: String = "presentes") -> void:
	mostrar_mensagem("")
	_campo_do_amigo.text = ""
	_desmarcados.clear()
	_aba = aba if ABAS.has(aba) else "presentes"
	visible = true
	_reconstruir()


func fechar() -> void:
	if not visible:
		return
	visible = false
	fechou.emit()


func aberta() -> bool:
	return visible


# --- O que os testes leem e fazem ---

func aba() -> String:
	return _aba


func ir_para_aba(nome: String) -> void:
	if ABAS.has(nome):
		_aba = nome
		_reconstruir()


## Mesmo efeito de tocar em Mandar no pedido de material.
func mandar_material(pedido: String) -> void:
	pediu_mandar_material.emit(pedido)


## Os amigos marcados no "Mandar presente" (só os que ainda podem receber hoje).
func marcados() -> Array:
	var lista: Array = []
	for amigo: Dictionary in _dados.get("amigos", []):
		var id := String(amigo.get("id", ""))
		if not bool(amigo.get("presente_enviado_hoje", false)) and not _desmarcados.has(id):
			lista.append(id)
	return lista


func marcar(jogador: String, ligado: bool) -> void:
	if ligado:
		_desmarcados.erase(jogador)
	else:
		_desmarcados[jogador] = true
	if visible:
		_reconstruir()


func marcar_todos(ligado: bool) -> void:
	_desmarcados.clear()
	if not ligado:
		for amigo: Dictionary in _dados.get("amigos", []):
			_desmarcados[String(amigo.get("id", ""))] = true
	if visible:
		_reconstruir()


## Mesmo efeito de tocar em "Enviar para N".
func enviar_para_marcados() -> void:
	var lista := marcados()
	if not lista.is_empty():
		pediu_presente_para_varios.emit(lista)


## Mesmo efeito de tocar em Retribuir no presente recebido de `jogador`.
func retribuir(jogador: String, material: String = "") -> void:
	pediu_retribuir.emit(jogador, material)


## Se o amigo já recebeu um presente do jogador hoje.
func ja_presenteado_hoje(jogador: String) -> bool:
	for amigo: Dictionary in _dados.get("amigos", []):
		if String(amigo.get("id", "")) == jogador:
			return bool(amigo.get("presente_enviado_hoje", false))
	return false


func eh_amigo(jogador: String) -> bool:
	for amigo: Dictionary in _dados.get("amigos", []):
		if String(amigo.get("id", "")) == jogador:
			return true
	return false


# --- Montagem ---

func _reconstruir() -> void:
	_montar_abas()
	JanelaBase.limpar(_conteudo)
	var conectado := bool(_dados.get("conectado", false))
	_botao_copiar.visible = conectado
	_rotulo_do_codigo.visible = conectado
	if not conectado:
		_conteudo.add_child(_aviso_no_meio(Textos.t("amigos.sem_conexao")))
		return
	if bool(_dados.get("carregando", false)):
		_conteudo.add_child(_aviso_no_meio(Textos.t("amigos.carregando")))
		return
	match _aba:
		"pedidos":
			_montar_pedidos()
		"amigos":
			_montar_amigos()
		_:
			_montar_presentes()


func _montar_abas() -> void:
	JanelaBase.limpar(_abas_caixa)
	var contagens := {
		"presentes": (_dados.get("presentes", []) as Array).size(),
		"pedidos": (_dados.get("pedidos_de_material", []) as Array).size(),
		"amigos": (_dados.get("pedidos_recebidos", []) as Array).size(),
	}
	for nome: String in ABAS:
		var botao := Pecas.pilula(Textos.t("amigos.aba_" + nome), nome == _aba, 50.0)
		botao.name = "Aba_" + nome
		botao.add_theme_font_size_override("font_size", 20)
		botao.icon = Tokens.icone_3d(String(ICONES_DAS_ABAS[nome]))
		botao.expand_icon = false
		botao.add_theme_constant_override("icon_max_width", 36)
		botao.focus_mode = Control.FOCUS_NONE
		botao.pressed.connect(func() -> void: ir_para_aba(nome))
		botao.custom_minimum_size = Vector2(150.0, 46.0)
		var quantas := int(contagens[nome])
		if quantas > 0:
			var selo := Pecas.selo(str(quantas))
			selo.custom_minimum_size = Vector2(26.0, 26.0)
			(selo.get_child(0) as Label).add_theme_font_size_override("font_size", 14)
			botao.add_child(selo)
			selo.anchor_left = 1.0
			selo.anchor_right = 1.0
			selo.offset_left = -18.0
			selo.offset_right = 8.0
			selo.offset_top = -9.0
			selo.offset_bottom = 17.0
		_abas_caixa.add_child(botao)


## Aba Presentes: os que chegaram à esquerda, o "Mandar presente" à direita.
func _montar_presentes() -> void:
	var esquerda := _quadro(true)
	var lado := esquerda.get_child(0) as VBoxContainer
	var esperando: Array = _dados.get("presentes", [])
	var recebidos: Array = _dados.get("presentes_recebidos", [])
	var cabecalho := _titulo_da_secao(Textos.t("amigos.secao_presentes"))
	if esperando.size() > 1:
		var todos := _botao_ouro(Textos.t("amigos.receber_todos", esperando.size()), "gift_open")
		todos.name = "ReceberTodos"
		todos.pressed.connect(func() -> void: pediu_receber_todos.emit())
		cabecalho.add_child(todos)
	lado.add_child(cabecalho)
	if esperando.is_empty() and recebidos.is_empty():
		lado.add_child(_aviso_no_meio(Textos.t("amigos.sem_presentes")))
	else:
		var grade := GridContainer.new()
		grade.name = "Presentes"
		grade.columns = 3
		grade.add_theme_constant_override("h_separation", 10)
		grade.add_theme_constant_override("v_separation", 10)
		for presente: Dictionary in esperando:
			grade.add_child(_card_de_presente(presente, false))
		for presente: Dictionary in recebidos:
			grade.add_child(_card_de_presente(presente, true))
		lado.add_child(_rolagem_com(grade))
	_conteudo.add_child(esquerda)
	_conteudo.add_child(_painel_de_mandar())


func _card_de_presente(presente: Dictionary, recebido: bool) -> Control:
	var card := Pecas.painel(MaterialDeUI.card().com_margens(10.0, 8.0, 10.0, 10.0))
	card.custom_minimum_size = Vector2(196.0, 0.0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.modulate = Color(1, 1, 1, 0.85) if recebido else Color.WHITE
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 6)
	card.add_child(coluna)
	var de: Dictionary = presente.get("de", {}) if typeof(presente.get("de")) == TYPE_DICTIONARY else {}
	var topo := HBoxContainer.new()
	topo.add_theme_constant_override("separation", 8)
	coluna.add_child(topo)
	topo.add_child(retrato(String(de.get("id", "")), 44.0))
	var nomes := VBoxContainer.new()
	nomes.add_theme_constant_override("separation", -2)
	nomes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topo.add_child(nomes)
	var nome := Pecas.rotulo(_nome(de), 18)
	nome.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nome.clip_text = true
	nomes.add_child(nome)
	nomes.add_child(Pecas.rotulo(Textos.t("amigos.recebido") if recebido else _quando(float(presente.get("enviado_em", 0.0))), Tokens.LETRA_LEGENDA, Tokens.TEXTO_FRACO_NO_CLARO, Tokens.PESO_SEMI))
	topo.add_child(Pecas.imagem(Tokens.icone_3d("gift_open" if recebido else "gift_box"), 46.0))
	coluna.add_child(_chips_do_presente(presente))
	var jogador := String(de.get("id", ""))
	if not recebido:
		var receber := Pecas.botao_de_acao(Textos.t("amigos.receber"))
		receber.name = "Receber"
		receber.custom_minimum_size.y = 42.0
		receber.add_theme_font_size_override("font_size", 18)
		var id := String(presente.get("id", ""))
		receber.pressed.connect(func() -> void: pediu_receber.emit(id))
		coluna.add_child(receber)
	elif jogador != "" and eh_amigo(jogador):
		coluna.add_child(_botao_de_retribuir(jogador, String(presente.get("material", ""))))
	return card


## Retribuir, ou "Retribuído hoje" quando o amigo já ganhou um presente hoje.
func _botao_de_retribuir(jogador: String, material: String) -> Button:
	if ja_presenteado_hoje(jogador):
		var feito := Pecas.botao_secundario(Textos.t("amigos.retribuido_hoje"))
		feito.name = "RetribuidoHoje"
		feito.disabled = true
		feito.icon = Tokens.icone_3d("heart_badge")
		feito.add_theme_constant_override("icon_max_width", 24)
		feito.custom_minimum_size.y = 42.0
		feito.add_theme_font_size_override("font_size", 16)
		return feito
	var botao := _botao_ouro(Textos.t("amigos.retribuir"), "gift_box")
	botao.name = "Retribuir"
	botao.custom_minimum_size.y = 42.0
	botao.tooltip_text = Textos.t("amigos.retribuir_dica")
	botao.pressed.connect(func() -> void: pediu_retribuir.emit(jogador, material))
	return botao


func _chips_do_presente(presente: Dictionary) -> HBoxContainer:
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 6)
	var quantidade := int(presente.get("quantidade", 0))
	if quantidade > 0:
		linha.add_child(chip(icone_da_cultura(String(presente.get("cultura", ""))), str(quantidade), String(presente.get("nome_da_cultura", ""))))
	var quanto_material := int(presente.get("material_quantidade", 0))
	if quanto_material > 0:
		linha.add_child(chip(icone_do_material(String(presente.get("material", ""))), str(quanto_material), String(presente.get("texto_do_material", ""))))
	return linha


## Lado direito da aba Presentes: escolher o material, marcar os amigos e mandar.
func _painel_de_mandar() -> Control:
	var quadro := _quadro(false)
	quadro.custom_minimum_size.x = 380.0
	var lado := quadro.get_child(0) as VBoxContainer
	lado.add_child(_titulo_da_secao(Textos.t("amigos.mandar_presente")))
	var presente: Dictionary = _dados.get("presente", {})
	var materiais: Array = presente.get("materiais", [])
	if not materiais.is_empty():
		var opcoes := GridContainer.new()
		opcoes.name = "MaterialDoPresente"
		opcoes.columns = 4
		opcoes.add_theme_constant_override("h_separation", 8)
		opcoes.add_theme_constant_override("v_separation", 6)
		for item: Dictionary in materiais:
			opcoes.add_child(_opcao_de_material(item, String(item.get("id", "")) == String(presente.get("material", "")), int(presente.get("quantidade_de_material", 0))))
		lado.add_child(opcoes)
	var junto := Pecas.rotulo(Textos.t("amigos.vai_junto", [int(presente.get("quantidade", 0)), String(presente.get("nome_da_cultura", ""))]), Tokens.LETRA_LEGENDA, Tokens.TEXTO_FRACO_NO_CLARO, Tokens.PESO_SEMI)
	junto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lado.add_child(junto)

	var amigos: Array = _dados.get("amigos", [])
	if amigos.is_empty():
		lado.add_child(_aviso_no_meio(Textos.t("amigos.nenhum")))
		return quadro
	var podem := 0
	for amigo: Dictionary in amigos:
		if not bool(amigo.get("presente_enviado_hoje", false)):
			podem += 1
	var marcados_agora := marcados()
	# "Marcar todos": liga ou desliga todos que ainda podem receber hoje.
	var todos := Button.new()
	todos.name = "MarcarTodos"
	todos.focus_mode = Control.FOCUS_NONE
	todos.custom_minimum_size.y = 42.0
	todos.add_theme_stylebox_override("normal", MaterialDeUI.dica().com_margem(10.0, 4.0))
	todos.add_theme_stylebox_override("hover", MaterialDeUI.dica().com_margem(10.0, 4.0))
	todos.add_theme_stylebox_override("pressed", MaterialDeUI.dica().com_margem(10.0, 4.0))
	todos.disabled = podem == 0
	var todos_ligados := podem > 0 and marcados_agora.size() == podem
	todos.pressed.connect(func() -> void: marcar_todos(not todos_ligados))
	var linha_todos := HBoxContainer.new()
	linha_todos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha_todos.add_theme_constant_override("separation", 10)
	todos.add_child(linha_todos)
	linha_todos.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	linha_todos.offset_left = 10.0
	linha_todos.offset_right = -12.0
	linha_todos.add_child(_caixinha(todos_ligados))
	var rotulo_todos := Pecas.rotulo_no_escuro(Textos.t("amigos.marcar_todos"), 17)
	rotulo_todos.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rotulo_todos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha_todos.add_child(rotulo_todos)
	var podem_rotulo := Pecas.rotulo(Textos.t("amigos.podem_receber", podem), Tokens.LETRA_LEGENDA, Tokens.OURO_BRILHO)
	podem_rotulo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha_todos.add_child(podem_rotulo)
	lado.add_child(todos)

	var lista := VBoxContainer.new()
	lista.name = "ParaQuem"
	lista.add_theme_constant_override("separation", 6)
	for amigo: Dictionary in amigos:
		lista.add_child(_linha_de_destinatario(amigo, marcados_agora))
	lado.add_child(_rolagem_com(lista))

	var enviar := Pecas.botao_de_acao(Textos.t("amigos.enviar_para", marcados_agora.size()))
	enviar.name = "EnviarParaVarios"
	enviar.icon = Tokens.icone_3d("gift_box")
	enviar.add_theme_constant_override("icon_max_width", 32)
	enviar.disabled = marcados_agora.is_empty()
	enviar.pressed.connect(enviar_para_marcados)
	lado.add_child(enviar)
	return quadro


func _opcao_de_material(item: Dictionary, escolhido: bool, quantidade: int) -> Control:
	var id := String(item.get("id", ""))
	var botao := Button.new()
	botao.name = "Material_" + id
	botao.focus_mode = Control.FOCUS_NONE
	botao.custom_minimum_size = Vector2(78.0, 56.0)
	botao.tooltip_text = String(item.get("nome", ""))
	var material := MaterialDeUI.card_escolhido(14.0) if escolhido else MaterialDeUI.card(14.0)
	for estado: String in ["normal", "hover", "pressed"]:
		botao.add_theme_stylebox_override(estado, material)
	Pecas.dar_vida(botao)
	botao.pressed.connect(func() -> void: escolheu_material.emit(id))
	var coluna := VBoxContainer.new()
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.alignment = BoxContainer.ALIGNMENT_CENTER
	coluna.add_theme_constant_override("separation", 0)
	botao.add_child(coluna)
	coluna.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var figura := Pecas.imagem(icone_do_material(id), 34.0)
	figura.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	coluna.add_child(figura)
	var nome := Pecas.rotulo(String(item.get("nome", "")), 11, Tokens.TEXTO_NO_CLARO, Tokens.PESO_FORTE)
	nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nome.clip_text = true
	nome.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	coluna.add_child(nome)
	if quantidade > 0:
		var quanto := Pecas.rotulo("×%d" % quantidade, 12, Tokens.TEXTO_FRACO_NO_CLARO)
		botao.add_child(quanto)
		quanto.position = Vector2(54.0, 2.0)
	return botao


func _linha_de_destinatario(amigo: Dictionary, marcados_agora: Array) -> Control:
	var id := String(amigo.get("id", ""))
	var ja_foi := bool(amigo.get("presente_enviado_hoje", false))
	var botao := Button.new()
	botao.name = "Para_" + id
	botao.focus_mode = Control.FOCUS_NONE
	botao.custom_minimum_size.y = 46.0
	botao.disabled = ja_foi
	var fundo := MaterialDeUI.rebaixo(14.0, Color("f6e6cb"))
	for estado: String in ["normal", "hover", "pressed", "disabled"]:
		botao.add_theme_stylebox_override(estado, fundo)
	botao.pressed.connect(func() -> void: marcar(id, not marcados_agora.has(id)))
	var linha := HBoxContainer.new()
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_theme_constant_override("separation", 10)
	botao.add_child(linha)
	linha.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	linha.offset_left = 6.0
	linha.offset_right = -10.0
	linha.modulate = Color(1, 1, 1, 0.55) if ja_foi else Color.WHITE
	linha.add_child(retrato(id, 36.0))
	var nome := Pecas.rotulo(_nome(amigo), 18)
	nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nome.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nome.clip_text = true
	nome.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	linha.add_child(nome)
	if ja_foi:
		var feito := Pecas.rotulo(Textos.t("amigos.enviado_hoje"), Tokens.LETRA_LEGENDA, Tokens.TEXTO_FRACO_NO_CLARO, Tokens.PESO_SEMI)
		feito.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		linha.add_child(feito)
	else:
		linha.add_child(_caixinha(marcados_agora.has(id)))
	return botao


## Aba Pedidos: o que os amigos pediram à esquerda, os meus de hoje à direita.
func _montar_pedidos() -> void:
	var esquerda := _quadro(true)
	var lado := esquerda.get_child(0) as VBoxContainer
	lado.add_child(_titulo_da_secao(Textos.t("amigos.secao_pedidos_de_material")))
	var pedidos: Array = _dados.get("pedidos_de_material", [])
	if pedidos.is_empty():
		lado.add_child(_aviso_no_meio(Textos.t("amigos.sem_pedidos_de_material")))
	else:
		var lista := VBoxContainer.new()
		lista.name = "PedidosDosAmigos"
		lista.add_theme_constant_override("separation", 8)
		for pedido: Dictionary in pedidos:
			lista.add_child(_linha_de_pedido(pedido))
		lado.add_child(_rolagem_com(lista))
	_conteudo.add_child(esquerda)

	var direita := _quadro(false)
	direita.custom_minimum_size.x = 380.0
	var meus_lado := direita.get_child(0) as VBoxContainer
	meus_lado.add_child(_titulo_da_secao(Textos.t("amigos.meus_pedidos")))
	var meus: Array = _dados.get("meus_pedidos_de_hoje", [])
	if meus.is_empty():
		meus_lado.add_child(_texto_solto(Textos.t("amigos.sem_meus_pedidos")))
	else:
		for meu: Dictionary in meus:
			var linha := Pecas.painel(MaterialDeUI.card(14.0).com_margens(10.0, 6.0, 14.0, 6.0))
			var caixa := HBoxContainer.new()
			caixa.add_theme_constant_override("separation", 10)
			linha.add_child(caixa)
			caixa.add_child(Pecas.imagem(icone_do_material(String(meu.get("material", ""))), 40.0))
			var nome := Pecas.rotulo(String(meu.get("nome", "")), 18)
			nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nome.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			caixa.add_child(nome)
			var feito := Pecas.rotulo(Textos.t("obra.pedido_feito"), Tokens.LETRA_LEGENDA, Tokens.SUCESSO)
			feito.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			caixa.add_child(feito)
			meus_lado.add_child(linha)
	var dica := _texto_solto(Textos.t("amigos.como_pedir"))
	meus_lado.add_child(dica)
	_conteudo.add_child(direita)


func _linha_de_pedido(pedido: Dictionary) -> Control:
	var de: Dictionary = pedido.get("de", {}) if typeof(pedido.get("de")) == TYPE_DICTIONARY else {}
	var painel := Pecas.painel(MaterialDeUI.card().com_margens(10.0, 8.0, 12.0, 8.0))
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 12)
	painel.add_child(linha)
	linha.add_child(retrato(String(de.get("id", "")), 56.0, int(de.get("nivel", 0))))
	var textos := VBoxContainer.new()
	textos.add_theme_constant_override("separation", 0)
	textos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	textos.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(textos)
	textos.add_child(Pecas.rotulo(_nome(de), 19))
	textos.add_child(Pecas.rotulo(Textos.t("amigos.precisa_de", String(pedido.get("nome_do_material", ""))), Tokens.LETRA_CORPO, Tokens.TEXTO_FRACO_NO_CLARO, Tokens.PESO_SEMI))
	linha.add_child(Pecas.imagem(icone_do_material(String(pedido.get("material", ""))), 52.0))
	var mandar := Pecas.botao_de_acao(Textos.t("amigos.mandar_1"))
	mandar.name = "Mandar"
	mandar.custom_minimum_size = Vector2(120.0, 44.0)
	mandar.add_theme_font_size_override("font_size", 18)
	mandar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var id := String(pedido.get("id", ""))
	mandar.pressed.connect(func() -> void: pediu_mandar_material.emit(id))
	linha.add_child(mandar)
	return painel


## Aba Amigos: a lista e os pedidos de amizade à esquerda; apelido, adicionar e
## quem ajudou à direita.
func _montar_amigos() -> void:
	var esquerda := _quadro(true)
	var lado := esquerda.get_child(0) as VBoxContainer
	var lista := VBoxContainer.new()
	lista.name = "Lista"
	lista.add_theme_constant_override("separation", 8)
	var recebidos: Array = _dados.get("pedidos_recebidos", [])
	if not recebidos.is_empty():
		lista.add_child(_titulo_da_secao(Textos.t("amigos.secao_pedidos")))
		for pedido: Dictionary in recebidos:
			var amizade := String(pedido.get("amizade", ""))
			var aceitar := _botao_pequeno(Textos.t("amigos.aceitar"), true)
			aceitar.pressed.connect(func() -> void: respondeu_pedido.emit(amizade, true))
			var recusar := _botao_pequeno(Textos.t("amigos.recusar"), false)
			recusar.pressed.connect(func() -> void: respondeu_pedido.emit(amizade, false))
			lista.add_child(_linha_de_amigo(pedido, Textos.t("amigos.quer_ser_amigo"), [aceitar, recusar]))
	lista.add_child(_titulo_da_secao(Textos.t("amigos.secao_amigos")))
	var amigos: Array = _dados.get("amigos", [])
	if amigos.is_empty():
		lista.add_child(_texto_solto(Textos.t("amigos.nenhum")))
	for amigo: Dictionary in amigos:
		var id := String(amigo.get("id", ""))
		var apelido := _nome(amigo)
		var visitar := _botao_pequeno(Textos.t("amigos.visitar"), true)
		visitar.pressed.connect(func() -> void: pediu_visita.emit(id))
		var remover := BotaoDeIcone.new("excluir", "", 40.0, 22.0)
		remover.tooltip_text = Textos.t("amigos.remover")
		remover.pressed.connect(func() -> void: pediu_remocao.emit(id, apelido))
		lista.add_child(_linha_de_amigo(amigo, Textos.t("amigos.nivel", int(amigo.get("nivel", 1))), [visitar, remover]))
	var enviados: Array = _dados.get("pedidos_enviados", [])
	if not enviados.is_empty():
		lista.add_child(_titulo_da_secao(Textos.t("amigos.secao_enviados")))
		for pedido: Dictionary in enviados:
			lista.add_child(_linha_de_amigo(pedido, Textos.t("amigos.aguardando"), []))
	lado.add_child(_rolagem_com(lista))
	_conteudo.add_child(esquerda)

	var direita := _quadro(false)
	direita.custom_minimum_size.x = 380.0
	var conta := direita.get_child(0) as VBoxContainer
	conta.add_child(_titulo_da_secao(Textos.t("amigos.seu_apelido")))
	var linha_apelido := HBoxContainer.new()
	linha_apelido.add_theme_constant_override("separation", 8)
	_reaproveitar(_campo_do_apelido, linha_apelido)
	var salvar := _botao_pequeno(Textos.t("amigos.salvar"), true)
	salvar.pressed.connect(_enviar_apelido)
	linha_apelido.add_child(salvar)
	conta.add_child(linha_apelido)
	conta.add_child(_titulo_da_secao(Textos.t("amigos.adicionar_titulo")))
	var linha_amigo := HBoxContainer.new()
	linha_amigo.add_theme_constant_override("separation", 8)
	_reaproveitar(_campo_do_amigo, linha_amigo)
	var adicionar := _botao_pequeno(Textos.t("amigos.adicionar"), true)
	adicionar.pressed.connect(_enviar_pedido)
	linha_amigo.add_child(adicionar)
	conta.add_child(linha_amigo)
	var ajudas: Array = _dados.get("ajudas", [])
	if not ajudas.is_empty():
		conta.add_child(_titulo_da_secao(Textos.t("amigos.secao_ajudas")))
		var lista_de_ajudas := VBoxContainer.new()
		lista_de_ajudas.add_theme_constant_override("separation", 4)
		for ajuda: Dictionary in ajudas:
			var texto := _texto_solto(Textos.t("amigos.ajuda_de", [_nome(ajuda.get("de", {})), String(ajuda.get("nome_da_cultura", ""))]))
			lista_de_ajudas.add_child(texto)
		conta.add_child(_rolagem_com(lista_de_ajudas))
	_conteudo.add_child(direita)


func _linha_de_amigo(cartao: Dictionary, detalhe: String, botoes: Array) -> Control:
	var painel := Pecas.painel(MaterialDeUI.card().com_margens(8.0, 6.0, 10.0, 6.0))
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 10)
	painel.add_child(linha)
	linha.add_child(retrato(String(cartao.get("id", "")), 48.0))
	var textos := VBoxContainer.new()
	textos.add_theme_constant_override("separation", -2)
	textos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	textos.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(textos)
	var nome := Pecas.rotulo(_nome(cartao), 19)
	nome.clip_text = true
	nome.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	textos.add_child(nome)
	textos.add_child(Pecas.rotulo(detalhe, Tokens.LETRA_LEGENDA, Tokens.TEXTO_FRACO_NO_CLARO, Tokens.PESO_SEMI))
	for botao: Control in botoes:
		botao.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		linha.add_child(botao)
	return painel


# --- Peças (também usadas pela caixa de presentes) ---

## Retrato redondo do amigo, com fundo da cor dele e, se pedido, o nível.
static func retrato(id: String, lado: float, nivel: int = 0) -> Control:
	var caixa := Control.new()
	caixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caixa.custom_minimum_size = Vector2(lado, lado)
	caixa.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var redondo := StyleBoxFlat.new()
	redondo.bg_color = FUNDOS_DOS_RETRATOS[absi(hash(id)) % FUNDOS_DOS_RETRATOS.size()]
	redondo.set_corner_radius_all(roundi(lado * 0.5))
	redondo.border_color = Tokens.OURO
	redondo.set_border_width_all(maxi(2, roundi(lado / 22.0)))
	redondo.anti_aliasing_size = 1.0
	var fundo := Panel.new()
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fundo.add_theme_stylebox_override("panel", redondo)
	fundo.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	caixa.add_child(fundo)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists(RETRATO):
		var figura := Pecas.imagem(load(RETRATO) as Texture2D, lado)
		figura.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		fundo.add_child(figura)
		figura.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if nivel > 0:
		var selo := Pecas.painel(MaterialDeUI.pilula(true).com_margens(6.0, 0.0, 6.0, 0.0))
		selo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var numero := Pecas.rotulo_no_escuro(str(nivel), 13)
		numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		selo.add_child(numero)
		caixa.add_child(selo)
		selo.position = Vector2(lado * 0.5 - 14.0, lado - 12.0)
		selo.custom_minimum_size = Vector2(28.0, 20.0)
	return caixa


## Chip elevado com ícone e número.
static func chip(icone: Texture2D, texto: String, dica: String = "") -> Control:
	var caixa := Pecas.painel(MaterialDeUI.chip(14.0).com_margens(4.0, 1.0, 10.0, 1.0))
	caixa.tooltip_text = dica
	var linha := HBoxContainer.new()
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_theme_constant_override("separation", 4)
	caixa.add_child(linha)
	if icone != null:
		linha.add_child(Pecas.imagem(icone, 28.0))
	var numero := Pecas.rotulo(texto, 17)
	numero.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(numero)
	return caixa


static func icone_do_material(material: String) -> Texture2D:
	var nome := String(ICONES_DOS_MATERIAIS.get(material, ""))
	var figura := Tokens.icone_3d(nome) if nome != "" else null
	return figura if figura != null else Tokens.icone_3d("gift_box")


static func icone_da_cultura(cultura: String) -> Texture2D:
	var nome := String(ICONES_DAS_CULTURAS.get(cultura, ""))
	var figura := Tokens.icone_3d(nome) if nome != "" else null
	return figura if figura != null else Estilo.icone("presente")


## "há 2 h", "ontem": quando chegou, a partir de `agora` dos dados.
func _quando(em: float) -> String:
	var agora := float(_dados.get("agora", Time.get_unix_time_from_system()))
	return texto_de_quando(em, agora)


static func texto_de_quando(em: float, agora: float) -> String:
	if em <= 0.0:
		return ""
	var segundos := maxf(0.0, agora - em)
	if segundos < 3600.0:
		return Textos.t("amigos.ha_pouco")
	if segundos < 86400.0:
		return Textos.t("amigos.ha_horas", int(segundos / 3600.0))
	if segundos < 172800.0:
		return Textos.t("amigos.ontem")
	return Textos.t("amigos.ha_dias", int(segundos / 86400.0))


## Quadro rebaixado com uma coluna dentro. `largo` ocupa o que sobrar.
func _quadro(largo: bool) -> PanelContainer:
	var quadro := Pecas.painel(MaterialDeUI.rebaixo(20.0, Color("ead3b1")).com_margens(14.0, 12.0, 14.0, 12.0))
	quadro.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if largo:
		quadro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 8)
	quadro.add_child(coluna)
	return quadro


func _rolagem_com(conteudo: Control) -> ScrollContainer:
	var rolagem := ScrollContainer.new()
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	conteudo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rolagem.add_child(conteudo)
	return rolagem


func _titulo_da_secao(texto: String) -> HBoxContainer:
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 10)
	var rotulo := Pecas.rotulo(texto, 21)
	rotulo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(rotulo)
	var fio := ColorRect.new()
	fio.color = Color(Tokens.OURO, 0.55)
	fio.custom_minimum_size = Vector2(20.0, 2.0)
	fio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fio.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_child(fio)
	return linha


func _aviso_no_meio(texto: String) -> Label:
	var rotulo := Pecas.rotulo(texto, 18, Tokens.TEXTO_FRACO_NO_CLARO, Tokens.PESO_SEMI)
	rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rotulo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rotulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rotulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rotulo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return rotulo


func _texto_solto(texto: String) -> Label:
	var rotulo := Pecas.rotulo(texto, Tokens.LETRA_CORPO, Tokens.TEXTO_FRACO_NO_CLARO, Tokens.PESO_SEMI)
	rotulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return rotulo


## Caixinha de marcar, verde com visto quando ligada.
func _caixinha(ligada: bool) -> Control:
	var caixa := Panel.new()
	caixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caixa.custom_minimum_size = Vector2(28.0, 28.0)
	caixa.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var estilo := StyleBoxFlat.new()
	estilo.set_corner_radius_all(8)
	estilo.set_border_width_all(2)
	estilo.border_color = Tokens.OURO if ligada else Tokens.CREME_SOMBRA
	estilo.bg_color = Tokens.ACAO_MEIO if ligada else Color("fff6e7")
	estilo.anti_aliasing_size = 1.0
	caixa.add_theme_stylebox_override("panel", estilo)
	if ligada:
		var visto := Pecas.rotulo("✓", 18, Tokens.TEXTO_NO_ESCURO)
		visto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		visto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		caixa.add_child(visto)
		visto.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return caixa


func _botao_ouro(texto: String, icone: String) -> Button:
	var botao := Pecas._botao_de_texto(texto, 17, 40.0, Tokens.TEXTO_NO_CLARO)
	for estado: String in ["normal", "hover", "pressed"]:
		botao.add_theme_stylebox_override(estado, MaterialDeUI.preco().com_margem(16.0, 2.0))
	botao.add_theme_stylebox_override("disabled", MaterialDeUI.secundario("disabled").com_margem(16.0, 2.0))
	botao.icon = Tokens.icone_3d(icone)
	botao.add_theme_constant_override("icon_max_width", 28)
	botao.focus_mode = Control.FOCUS_NONE
	return botao


func _botao_pequeno(texto: String, principal: bool) -> Button:
	var botao := Pecas.botao_de_acao(texto) if principal else Pecas.botao_secundario(texto)
	botao.custom_minimum_size.y = 40.0
	botao.add_theme_font_size_override("font_size", 16)
	botao.focus_mode = Control.FOCUS_NONE
	return botao


func _criar_campo(dica: String, maximo: int) -> LineEdit:
	var campo := LineEdit.new()
	campo.placeholder_text = dica
	campo.max_length = maximo
	campo.custom_minimum_size.y = 42.0
	campo.add_theme_font_override("font", Tokens.fonte(Tokens.PESO_FORTE))
	campo.add_theme_font_size_override("font_size", 17)
	campo.add_theme_color_override("font_color", Tokens.TEXTO_NO_CLARO)
	campo.add_theme_color_override("font_placeholder_color", Tokens.TEXTO_FRACO_NO_CLARO)
	campo.add_theme_color_override("caret_color", Tokens.TEXTO_NO_CLARO)
	campo.add_theme_stylebox_override("normal", MaterialDeUI.rebaixo(12.0, Color("fff6e7")).com_margem(12.0, 4.0))
	campo.add_theme_stylebox_override("focus", Pecas._foco(false, 12.0))
	return campo


## Põe o campo (que vive fora da reconstrução) no lugar novo.
func _reaproveitar(campo: LineEdit, novo_pai: Control) -> void:
	if campo.get_parent() != null:
		campo.get_parent().remove_child(campo)
	novo_pai.add_child(campo)


func _solta(pai: Control, textura: Texture2D, posicao: Vector2, lado: float, espelhada: bool) -> void:
	var figura := Pecas.imagem(textura, 0.0)
	figura.flip_h = espelhada
	pai.add_child(figura)
	figura.position = posicao
	figura.size = Vector2(lado, lado)


## O apelido do cartão, ou um nome genérico para quem ainda não escolheu.
func _nome(cartao: Variant) -> String:
	if typeof(cartao) != TYPE_DICTIONARY:
		return Textos.t("amigos.sem_apelido")
	var apelido := String(cartao.get("apelido", ""))
	return apelido if apelido != "" else Textos.t("amigos.sem_apelido")


# --- O que o jogador faz ---

func _enviar_apelido() -> void:
	var texto := _campo_do_apelido.text.strip_edges()
	_campo_do_apelido.release_focus()
	if texto != "":
		pediu_apelido.emit(texto)


func _enviar_pedido() -> void:
	var texto := _campo_do_amigo.text.strip_edges()
	_campo_do_amigo.release_focus()
	if texto != "":
		pediu_amizade.emit(texto)


func limpar_campo_do_amigo() -> void:
	_campo_do_amigo.text = ""


func _copiar_codigo() -> void:
	var codigo := String((_dados.get("jogador", {}) as Dictionary).get("codigo_de_amigo", ""))
	if codigo != "":
		DisplayServer.clipboard_set(codigo)
		mostrar_mensagem(Textos.t("amigos.codigo_copiado"))


func _ao_tocar_no_veu(evento: InputEvent) -> void:
	var botao := evento as InputEventMouseButton
	if botao != null and botao.pressed and botao.button_index == MOUSE_BUTTON_LEFT:
		fechar()
