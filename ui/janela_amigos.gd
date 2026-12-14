class_name JanelaAmigos
extends Control
## Janela dos amigos: o apelido e o código do jogador, o campo para adicionar
## um amigo, a caixa de presentes, os pedidos de amizade e a lista de amigos
## com visitar, presentear e remover.
##
## Não fala com o servidor: mostra o que a cena manda e avisa o que o jogador
## pediu, por sinais.

signal pediu_apelido(apelido: String)
signal pediu_amizade(quem: String)
signal respondeu_pedido(amizade: String, aceitar: bool)
signal pediu_visita(jogador: String)
signal pediu_presente(jogador: String)
signal pediu_remocao(jogador: String, apelido: String)
signal pediu_receber(presente: String)
## O jogador quer mandar ao amigo o material que ele pediu.
signal pediu_mandar_material(pedido: String)
## O jogador escolheu o material de obra que vai junto com os presentes.
signal escolheu_material(material: String)
signal fechou

const LARGURA := 820.0
const ALTURA := 600.0

var _dados: Dictionary = {}
var _campo_do_apelido: LineEdit
var _rotulo_do_codigo: Label
var _campo_do_amigo: LineEdit
var _mensagem: Label
var _lista: VBoxContainer
var _conta: Control
var _adicionar: Control
var _rolagem: ScrollContainer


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

	var cabecalho := HBoxContainer.new()
	cabecalho.add_theme_constant_override("separation", 14)
	corpo.add_child(cabecalho)
	cabecalho.add_child(Estilo.imagem(Estilo.icone("amigos"), 46.0))
	var titulo := Estilo.rotulo(Textos.t("amigos.titulo"), 28, Estilo.MARROM_ESCURO, true)
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cabecalho.add_child(titulo)
	var fechar_botao := BotaoDeIcone.new("fechar", "", 46.0, 24.0)
	fechar_botao.tooltip_text = Textos.t("comum.fechar")
	fechar_botao.pressed.connect(fechar)
	cabecalho.add_child(fechar_botao)

	# A conta: apelido e código de amigo.
	var conta := HBoxContainer.new()
	_conta = conta
	conta.add_theme_constant_override("separation", 10)
	corpo.add_child(conta)
	conta.add_child(Estilo.rotulo(Textos.t("amigos.seu_apelido"), 16, Estilo.MARROM, true))
	_campo_do_apelido = _criar_campo(Textos.t("amigos.apelido_dica"), 16)
	_campo_do_apelido.name = "CampoDoApelido"
	_campo_do_apelido.custom_minimum_size.x = 200.0
	_campo_do_apelido.text_submitted.connect(func(_texto: String) -> void: _enviar_apelido())
	conta.add_child(_campo_do_apelido)
	var salvar := Estilo.botao_de_texto(Textos.t("amigos.salvar"), Estilo.VERDE, Estilo.VERDE_ESCURO, Color.WHITE)
	salvar.pressed.connect(_enviar_apelido)
	conta.add_child(salvar)
	var espaco := Control.new()
	espaco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	conta.add_child(espaco)
	_rotulo_do_codigo = Estilo.rotulo("", 16, Estilo.MARROM, true)
	conta.add_child(_rotulo_do_codigo)
	var copiar := Estilo.botao_de_texto(Textos.t("amigos.copiar"), Estilo.CREME_ESCURO, Estilo.AREIA, Estilo.MARROM)
	copiar.pressed.connect(_copiar_codigo)
	conta.add_child(copiar)

	# Adicionar um amigo pelo código ou pelo apelido.
	var adicionar := HBoxContainer.new()
	_adicionar = adicionar
	adicionar.add_theme_constant_override("separation", 10)
	corpo.add_child(adicionar)
	_campo_do_amigo = _criar_campo(Textos.t("amigos.adicionar_dica"), 64)
	_campo_do_amigo.name = "CampoDoAmigo"
	_campo_do_amigo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_campo_do_amigo.text_submitted.connect(func(_texto: String) -> void: _enviar_pedido())
	adicionar.add_child(_campo_do_amigo)
	var pedir := Estilo.botao_de_texto(Textos.t("amigos.adicionar"), Estilo.VERDE, Estilo.VERDE_ESCURO, Color.WHITE)
	pedir.pressed.connect(_enviar_pedido)
	adicionar.add_child(pedir)

	_mensagem = Estilo.rotulo("", 15, Estilo.VERDE_TEXTO, true)
	_mensagem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mensagem.visible = false
	corpo.add_child(_mensagem)

	var rolagem := ScrollContainer.new()
	_rolagem = rolagem
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	corpo.add_child(rolagem)
	_lista = VBoxContainer.new()
	_lista.name = "Lista"
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_theme_constant_override("separation", 8)
	rolagem.add_child(_lista)


# --- O que a cena manda ---

## `dados` traz:
## - "conectado": se dá para falar com o servidor agora.
## - "carregando": a lista ainda está chegando.
## - "jogador": {apelido, codigo_de_amigo}.
## - "amigos", "pedidos_recebidos", "pedidos_enviados": como em `amigos()` do
##   servidor ({id, apelido, nivel, amizade, presente_enviado_hoje, ...}).
## - "presentes": [{id, de: {apelido}, nome_da_cultura, quantidade}].
## - "ajudas": [{de: {apelido}, nome_da_cultura}].
## - "presente": o que o botão Presentear manda, {nome_da_cultura, quantidade}.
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


## Recado curto no alto da lista: o resultado do último pedido.
func mostrar_mensagem(texto: String, erro: bool = false) -> void:
	_mensagem.text = texto
	_mensagem.add_theme_color_override("font_color", Estilo.CORAL_ESCURO if erro else Estilo.VERDE_TEXTO)
	_mensagem.visible = texto != ""


## Mesmo efeito de tocar em Mandar no pedido de material.
func mandar_material(pedido: String) -> void:
	pediu_mandar_material.emit(pedido)


func mensagem() -> String:
	return _mensagem.text if _mensagem.visible else ""


func abrir() -> void:
	mostrar_mensagem("")
	_campo_do_amigo.text = ""
	visible = true
	_reconstruir()


func fechar() -> void:
	if not visible:
		return
	visible = false
	fechou.emit()


func aberta() -> bool:
	return visible


# --- Montagem ---

func _reconstruir() -> void:
	for filho in _lista.get_children():
		_lista.remove_child(filho)
		filho.queue_free()
	var conectado := bool(_dados.get("conectado", false))
	_conta.visible = conectado
	_adicionar.visible = conectado
	if not conectado:
		_lista.add_child(_texto_solto(Textos.t("amigos.sem_conexao")))
		return
	if bool(_dados.get("carregando", false)):
		_lista.add_child(_texto_solto(Textos.t("amigos.carregando")))
		return

	var presentes: Array = _dados.get("presentes", [])
	if not presentes.is_empty():
		_lista.add_child(_titulo_da_secao(Textos.t("amigos.secao_presentes")))
		for presente: Dictionary in presentes:
			var id := String(presente.get("id", ""))
			var texto := Textos.t("amigos.presente_de", [_nome(presente.get("de", {})), int(presente.get("quantidade", 0)), String(presente.get("nome_da_cultura", ""))])
			if int(presente.get("quantidade", 0)) <= 0 and String(presente.get("texto_do_material", "")) != "":
				# Só material: o amigo atendeu um pedido.
				texto = Textos.t("amigos.material_de", [_nome(presente.get("de", {})), String(presente["texto_do_material"])])
			elif String(presente.get("texto_do_material", "")) != "":
				texto = Textos.t("amigos.presente_de_com_material", [_nome(presente.get("de", {})), int(presente.get("quantidade", 0)), String(presente.get("nome_da_cultura", "")), String(presente["texto_do_material"])])
			var receber := _botao(Textos.t("amigos.receber"), true)
			receber.pressed.connect(func() -> void: pediu_receber.emit(id))
			_lista.add_child(_linha("presente", texto, "", [receber]))

	# Pedidos de material dos amigos (para as obras deles): mandar é de graça.
	var pedidos_de_material: Array = _dados.get("pedidos_de_material", [])
	if not pedidos_de_material.is_empty():
		_lista.add_child(_titulo_da_secao(Textos.t("amigos.secao_pedidos_de_material")))
		for pedido: Dictionary in pedidos_de_material:
			var id := String(pedido.get("id", ""))
			var mandar := _botao(Textos.t("amigos.mandar"), true)
			mandar.name = "Mandar"
			mandar.pressed.connect(func() -> void: pediu_mandar_material.emit(id))
			var texto := Textos.t("amigos.pediu_material", [_nome(pedido.get("de", {})), String(pedido.get("nome_do_material", ""))])
			_lista.add_child(_linha("presente", texto, "", [mandar]))

	var ajudas: Array = _dados.get("ajudas", [])
	if not ajudas.is_empty():
		_lista.add_child(_titulo_da_secao(Textos.t("amigos.secao_ajudas")))
		for ajuda: Dictionary in ajudas:
			var texto := Textos.t("amigos.ajuda_de", [_nome(ajuda.get("de", {})), String(ajuda.get("nome_da_cultura", ""))])
			_lista.add_child(_linha("regador", texto, "", []))

	var recebidos: Array = _dados.get("pedidos_recebidos", [])
	if not recebidos.is_empty():
		_lista.add_child(_titulo_da_secao(Textos.t("amigos.secao_pedidos")))
		for pedido: Dictionary in recebidos:
			var amizade := String(pedido.get("amizade", ""))
			var aceitar := _botao(Textos.t("amigos.aceitar"), true)
			aceitar.pressed.connect(func() -> void: respondeu_pedido.emit(amizade, true))
			var recusar := _botao(Textos.t("amigos.recusar"), false)
			recusar.pressed.connect(func() -> void: respondeu_pedido.emit(amizade, false))
			_lista.add_child(_linha("amigos", _nome(pedido), Textos.t("amigos.nivel", int(pedido.get("nivel", 1))), [aceitar, recusar]))

	_lista.add_child(_titulo_da_secao(Textos.t("amigos.secao_amigos")))
	var amigos: Array = _dados.get("amigos", [])
	if amigos.is_empty():
		_lista.add_child(_texto_solto(Textos.t("amigos.nenhum")))
	var presente_a_enviar: Dictionary = _dados.get("presente", {})
	# O material de obra que vai junto com as sementes: o jogador escolhe.
	var materiais: Array = presente_a_enviar.get("materiais", [])
	if not amigos.is_empty() and not materiais.is_empty():
		var linha_do_material := HBoxContainer.new()
		linha_do_material.name = "MaterialDoPresente"
		linha_do_material.add_theme_constant_override("separation", 10)
		linha_do_material.add_child(Estilo.imagem(Estilo.icone("presente"), 26.0))
		linha_do_material.add_child(Estilo.rotulo(Textos.t("amigos.material_do_presente", int(presente_a_enviar.get("quantidade_de_material", 0))), 15, Estilo.MARROM))
		var escolha := OptionButton.new()
		escolha.name = "Escolha"
		escolha.focus_mode = Control.FOCUS_NONE
		escolha.add_theme_font_size_override("font_size", 15)
		for i in materiais.size():
			escolha.add_item(String(materiais[i].get("nome", "")))
			if String(materiais[i].get("id", "")) == String(presente_a_enviar.get("material", "")):
				escolha.select(i)
		escolha.item_selected.connect(func(indice: int) -> void: escolheu_material.emit(String(materiais[indice].get("id", ""))))
		linha_do_material.add_child(escolha)
		_lista.add_child(linha_do_material)
	for amigo: Dictionary in amigos:
		var id := String(amigo.get("id", ""))
		var apelido := _nome(amigo)
		var visitar := _botao(Textos.t("amigos.visitar"), true)
		visitar.pressed.connect(func() -> void: pediu_visita.emit(id))
		var presentear := _botao(Textos.t("amigos.presentear"), false)
		presentear.icon = Estilo.icone("presente")
		presentear.add_theme_constant_override("icon_max_width", 22)
		if bool(amigo.get("presente_enviado_hoje", false)):
			presentear.disabled = true
			presentear.tooltip_text = Textos.t("amigos.presente_ja_enviado")
		else:
			presentear.tooltip_text = Textos.t("amigos.presentear_dica", [int(presente_a_enviar.get("quantidade", 0)), String(presente_a_enviar.get("nome_da_cultura", ""))])
			if String(presente_a_enviar.get("texto_do_material", "")) != "":
				presentear.tooltip_text = Textos.t("amigos.presentear_dica_com_material", [int(presente_a_enviar.get("quantidade", 0)), String(presente_a_enviar.get("nome_da_cultura", "")), String(presente_a_enviar["texto_do_material"])])
		presentear.pressed.connect(func() -> void: pediu_presente.emit(id))
		var remover := BotaoDeIcone.new("excluir", "", 42.0, 22.0)
		remover.tooltip_text = Textos.t("amigos.remover")
		remover.pressed.connect(func() -> void: pediu_remocao.emit(id, apelido))
		_lista.add_child(_linha("amigos", apelido, Textos.t("amigos.nivel", int(amigo.get("nivel", 1))), [visitar, presentear, remover]))

	var enviados: Array = _dados.get("pedidos_enviados", [])
	if not enviados.is_empty():
		_lista.add_child(_titulo_da_secao(Textos.t("amigos.secao_enviados")))
		for pedido: Dictionary in enviados:
			_lista.add_child(_linha("relogio", _nome(pedido), Textos.t("amigos.aguardando"), []))


## Uma linha da lista: ícone, texto, detalhe em cinza e os botões à direita.
func _linha(icone: String, texto: String, detalhe: String, botoes: Array) -> Control:
	var painel := Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.PALHA, 16, 2, Estilo.BORDA), 14.0, 8.0))
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 10)
	painel.add_child(linha)
	linha.add_child(Estilo.imagem(Estilo.icone(icone), 34.0))
	var rotulo := Estilo.rotulo(texto, 17, Estilo.MARROM_ESCURO, true)
	rotulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rotulo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	linha.add_child(rotulo)
	if detalhe != "":
		linha.add_child(Estilo.rotulo(detalhe, 14, Estilo.CINZA, true))
	for botao: Control in botoes:
		linha.add_child(botao)
	return painel


func _titulo_da_secao(texto: String) -> Label:
	return Estilo.rotulo(texto, 15, Estilo.MARROM, true)


func _texto_solto(texto: String) -> Label:
	var rotulo := Estilo.rotulo(texto, 16, Estilo.CINZA)
	rotulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return rotulo


func _botao(texto: String, principal: bool) -> Button:
	var botao: Button
	if principal:
		botao = Estilo.botao_de_texto(texto, Estilo.VERDE, Estilo.VERDE_ESCURO, Color.WHITE)
	else:
		botao = Estilo.botao_de_texto(texto, Estilo.CREME_ESCURO, Estilo.AREIA, Estilo.MARROM)
	botao.add_theme_font_size_override("font_size", 15)
	botao.custom_minimum_size.y = 40.0
	return botao


func _criar_campo(dica: String, maximo: int) -> LineEdit:
	var campo := LineEdit.new()
	campo.placeholder_text = dica
	campo.max_length = maximo
	campo.custom_minimum_size.y = 44.0
	campo.add_theme_font_size_override("font_size", 17)
	campo.add_theme_color_override("font_color", Estilo.MARROM_ESCURO)
	campo.add_theme_color_override("font_placeholder_color", Estilo.CINZA)
	campo.add_theme_color_override("caret_color", Estilo.MARROM)
	var estilo := Estilo.com_margem(Estilo.caixa_com_borda(Color.WHITE, 12, Estilo.AREIA, 2), 12.0, 6.0)
	campo.add_theme_stylebox_override("normal", estilo)
	campo.add_theme_stylebox_override("focus", Estilo.com_margem(Estilo.caixa_com_borda(Color.WHITE, 12, Estilo.VERDE, 2), 12.0, 6.0))
	return campo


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
