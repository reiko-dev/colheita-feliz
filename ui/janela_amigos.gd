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
## Conta: pedir o código por e-mail, conferir o código e usar o Google. O
## `modo` é Servidor.MODO_VINCULAR ou Servidor.MODO_ENTRAR.
signal pediu_codigo(email: String, modo: String)
signal confirmou_codigo(email: String, codigo: String, modo: String)
signal pediu_google(modo: String)
signal desistiu_da_conta
## Privacidade: o jogador quer excluir a conta, ou abrir a política ou os
## termos (`qual` é "privacidade" ou "termos").
signal pediu_exclusao_da_conta
signal pediu_documento(qual: String)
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
var _vinculo: Control
var _rotulo_do_vinculo: Label
var _botao_vincular_email: Button
var _botao_vincular_google: Button
var _botao_ja_tenho: Button
var _rolagem: ScrollContainer
## Passo a passo da conta, no lugar da lista. `_modo` vazio quer dizer fechado.
var _passo: VBoxContainer
var _modo := ""
var _titulo_do_passo: Label
var _texto_do_passo: Label
var _campo_do_email: LineEdit
var _botao_enviar_codigo: Button
var _linha_do_codigo: Control
var _campo_do_codigo: LineEdit
var _botao_do_google: Button
var _rodape: Control
var _botao_excluir_conta: Button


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

	# O vínculo da conta: sem ele, trocar de aparelho perde o progresso.
	var vinculo := HBoxContainer.new()
	_vinculo = vinculo
	vinculo.add_theme_constant_override("separation", 8)
	corpo.add_child(vinculo)
	_rotulo_do_vinculo = Estilo.rotulo("", 14, Estilo.CINZA, true)
	_rotulo_do_vinculo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rotulo_do_vinculo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vinculo.add_child(_rotulo_do_vinculo)
	_botao_vincular_email = _botao(Textos.t("conta.vincular_email"), false)
	_botao_vincular_email.name = "VincularEmail"
	_botao_vincular_email.pressed.connect(abrir_passo.bind(Servidor.MODO_VINCULAR))
	vinculo.add_child(_botao_vincular_email)
	_botao_vincular_google = _botao(Textos.t("conta.vincular_google"), false)
	_botao_vincular_google.name = "VincularGoogle"
	_botao_vincular_google.pressed.connect(func() -> void: pediu_google.emit(Servidor.MODO_VINCULAR))
	vinculo.add_child(_botao_vincular_google)
	_botao_ja_tenho = _botao(Textos.t("conta.ja_tenho"), false)
	_botao_ja_tenho.name = "JaTenhoConta"
	_botao_ja_tenho.pressed.connect(abrir_passo.bind(Servidor.MODO_ENTRAR))
	vinculo.add_child(_botao_ja_tenho)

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

	_montar_passo(corpo)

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

	# Rodapé: privacidade, termos e excluir a conta (exigência das lojas).
	var rodape := HBoxContainer.new()
	rodape.name = "Rodape"
	_rodape = rodape
	rodape.add_theme_constant_override("separation", 8)
	corpo.add_child(rodape)
	var privacidade := _botao(Textos.t("conta.privacidade"), false)
	privacidade.name = "Privacidade"
	privacidade.pressed.connect(func() -> void: pediu_documento.emit("privacidade"))
	rodape.add_child(privacidade)
	var termos := _botao(Textos.t("conta.termos"), false)
	termos.name = "Termos"
	termos.pressed.connect(func() -> void: pediu_documento.emit("termos"))
	rodape.add_child(termos)
	var espaco_do_rodape := Control.new()
	espaco_do_rodape.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rodape.add_child(espaco_do_rodape)
	_botao_excluir_conta = Estilo.botao_de_texto(Textos.t("conta.excluir_conta"), Estilo.CREME_ESCURO, Estilo.AREIA, Estilo.CORAL_ESCURO)
	_botao_excluir_conta.name = "ExcluirConta"
	_botao_excluir_conta.add_theme_font_size_override("font_size", 15)
	_botao_excluir_conta.custom_minimum_size.y = 40.0
	_botao_excluir_conta.pressed.connect(func() -> void: pediu_exclusao_da_conta.emit())
	rodape.add_child(_botao_excluir_conta)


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
## - "conta": {anonima, email, google}, como em `Servidor.conta()`. Vazio
##   enquanto não se sabe.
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


func mensagem() -> String:
	return _mensagem.text if _mensagem.visible else ""


func abrir() -> void:
	mostrar_mensagem("")
	_modo = ""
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
	var no_passo := _modo != "" and conectado
	_conta.visible = conectado and not no_passo
	_adicionar.visible = conectado and not no_passo
	_vinculo.visible = conectado and not no_passo
	_passo.visible = no_passo
	_rolagem.visible = not no_passo
	_rodape.visible = not no_passo
	_botao_excluir_conta.visible = conectado
	_mostrar_vinculo()
	if no_passo:
		return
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
			var receber := _botao(Textos.t("amigos.receber"), true)
			receber.pressed.connect(func() -> void: pediu_receber.emit(id))
			_lista.add_child(_linha("presente", texto, "", [receber]))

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


## O estado do vínculo e os botões que ainda fazem sentido.
func _mostrar_vinculo() -> void:
	var conta: Dictionary = _dados.get("conta", {})
	var email := String(conta.get("email", ""))
	var google := bool(conta.get("google", false))
	var sabe := not conta.is_empty()
	if not sabe:
		_rotulo_do_vinculo.text = ""
	elif email != "" and google:
		_rotulo_do_vinculo.text = Textos.t("conta.vinculada_aos_dois", email)
	elif email != "":
		_rotulo_do_vinculo.text = Textos.t("conta.vinculada_ao_email", email)
	elif google:
		_rotulo_do_vinculo.text = Textos.t("conta.vinculada_ao_google")
	else:
		_rotulo_do_vinculo.text = Textos.t("conta.sem_vinculo")
	_botao_vincular_email.visible = sabe and email == ""
	_botao_vincular_google.visible = sabe and not google
	# Entrar em outra conta só é oferecido a quem ainda não vinculou esta.
	_botao_ja_tenho.visible = sabe and email == "" and not google


func _montar_passo(corpo: VBoxContainer) -> void:
	_passo = VBoxContainer.new()
	_passo.name = "Passo"
	_passo.visible = false
	_passo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_passo.add_theme_constant_override("separation", 12)
	corpo.add_child(_passo)
	_titulo_do_passo = Estilo.rotulo("", 20, Estilo.MARROM_ESCURO, true)
	_passo.add_child(_titulo_do_passo)
	_texto_do_passo = Estilo.rotulo("", 16, Estilo.MARROM)
	_texto_do_passo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_passo.add_child(_texto_do_passo)

	var linha_do_email := HBoxContainer.new()
	linha_do_email.add_theme_constant_override("separation", 10)
	_passo.add_child(linha_do_email)
	_campo_do_email = _criar_campo(Textos.t("conta.email_dica"), 120)
	_campo_do_email.name = "CampoDoEmail"
	_campo_do_email.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_campo_do_email.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	_campo_do_email.text_submitted.connect(func(_texto: String) -> void: _enviar_email())
	linha_do_email.add_child(_campo_do_email)
	_botao_enviar_codigo = _botao(Textos.t("conta.enviar_codigo"), true)
	_botao_enviar_codigo.pressed.connect(_enviar_email)
	linha_do_email.add_child(_botao_enviar_codigo)

	var linha_do_codigo := HBoxContainer.new()
	_linha_do_codigo = linha_do_codigo
	linha_do_codigo.add_theme_constant_override("separation", 10)
	linha_do_codigo.visible = false
	_passo.add_child(linha_do_codigo)
	_campo_do_codigo = _criar_campo(Textos.t("conta.codigo_dica"), 8)
	_campo_do_codigo.name = "CampoDoCodigo"
	_campo_do_codigo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_campo_do_codigo.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_campo_do_codigo.text_submitted.connect(func(_texto: String) -> void: _enviar_codigo())
	linha_do_codigo.add_child(_campo_do_codigo)
	var confirmar := _botao(Textos.t("conta.confirmar"), true)
	confirmar.pressed.connect(_enviar_codigo)
	linha_do_codigo.add_child(confirmar)

	var rodape := HBoxContainer.new()
	rodape.add_theme_constant_override("separation", 10)
	_passo.add_child(rodape)
	_botao_do_google = _botao(Textos.t("conta.entrar_com_google"), false)
	_botao_do_google.pressed.connect(func() -> void: pediu_google.emit(Servidor.MODO_ENTRAR))
	rodape.add_child(_botao_do_google)
	var espaco := Control.new()
	espaco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rodape.add_child(espaco)
	var voltar := _botao(Textos.t("conta.voltar"), false)
	voltar.pressed.connect(func() -> void:
		desistiu_da_conta.emit()
		fechar_passo())
	rodape.add_child(voltar)


## Abre o passo a passo de vincular o e-mail ou de entrar numa conta que já existe.
func abrir_passo(modo: String) -> void:
	_modo = modo
	var entrar := modo == Servidor.MODO_ENTRAR
	_titulo_do_passo.text = Textos.t("conta.titulo_entrar" if entrar else "conta.titulo_vincular")
	_texto_do_passo.text = Textos.t("conta.texto_entrar" if entrar else "conta.texto_vincular")
	_campo_do_email.text = ""
	_campo_do_email.editable = true
	_campo_do_codigo.text = ""
	_linha_do_codigo.visible = false
	_botao_do_google.visible = entrar
	mostrar_mensagem("")
	_reconstruir()


## O código foi enviado: aparece o campo para digitar.
func codigo_enviado() -> void:
	_linha_do_codigo.visible = true
	_campo_do_codigo.text = ""
	mostrar_mensagem(Textos.t("conta.codigo_enviado", _campo_do_email.text.strip_edges()))


func fechar_passo() -> void:
	_modo = ""
	_reconstruir()


func passo_aberto() -> String:
	return _modo


func _enviar_email() -> void:
	var email := _campo_do_email.text.strip_edges()
	if email.contains("@") and email.contains("."):
		pediu_codigo.emit(email, _modo)
	else:
		mostrar_mensagem(Textos.t("conta.email_invalido"), true)


func _enviar_codigo() -> void:
	var codigo := _campo_do_codigo.text.strip_edges()
	if codigo != "":
		confirmou_codigo.emit(_campo_do_email.text.strip_edges(), codigo, _modo)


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
