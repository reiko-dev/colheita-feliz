class_name JanelaConta
extends JanelaBase
## Janela da conta: quem está jogando, a que a conta está ligada, se o
## progresso já chegou ao servidor, e os caminhos para salvar o progresso
## (vincular e-mail ou Google), entrar em outra conta, sair e excluir.
##
## Não fala com o servidor: mostra o que a cena manda e avisa o que o jogador
## pediu, por sinais.

## Pedir o código por e-mail, conferir o código e usar o Google. O `modo` é
## Servidor.MODO_VINCULAR ou Servidor.MODO_ENTRAR.
signal pediu_codigo(email: String, modo: String)
signal confirmou_codigo(email: String, codigo: String, modo: String)
signal pediu_google(modo: String)
signal desistiu_da_conta
## O convidado quer entrar numa conta que já existe (a cena confirma antes,
## porque a fazenda de convidado fica para trás).
signal pediu_entrar
signal pediu_sair
signal pediu_troca
signal pediu_detalhes
## O jogador quer excluir a conta, ou abrir a política ou os termos (`qual` é
## "privacidade" ou "termos").
signal pediu_exclusao_da_conta
signal pediu_documento(qual: String)
## Abrir a coleção de molduras do perfil.
signal pediu_molduras

## Espera entre um pedido de código e o próximo, em segundos.
const ESPERA_DO_REENVIO_S := 60.0

var _dados: Dictionary = {}
var _resumo: VBoxContainer
var _rotulo_do_apelido: Label
var _rotulo_do_codigo: Label
var _selo_de_convidado: PanelContainer
var _rotulo_do_vinculo: Label
var _figura_do_salvamento: TextureRect
var _rotulo_do_salvamento: Label
var _rotulo_do_ultimo_envio: Label
var _acoes: HFlowContainer
var _mensagem: Label
var _rodape: HBoxContainer
var _botao_excluir_conta: Button
## Passo a passo do e-mail, no lugar do resumo. `_modo` vazio quer dizer fechado.
var _passo: VBoxContainer
var _modo := ""
var _titulo_do_passo: Label
var _texto_do_passo: Label
var _campo_do_email: LineEdit
var _botao_enviar_codigo: Button
var _linha_do_codigo: Control
var _campo_do_codigo: LineEdit
var _botao_do_google: Button
## Até quando (em ticks) o botão de enviar o código fica esperando.
var _reenvio_liberado_em := 0


func _init() -> void:
	super._init("conta", Textos.t("conta.titulo"), 680.0, 0.0)
	name = "Conta"

	_resumo = VBoxContainer.new()
	_resumo.name = "Resumo"
	_resumo.add_theme_constant_override("separation", 12)
	_corpo.add_child(_resumo)

	# Quem está jogando.
	var cartao := JanelaBase.caixa_de_linha()
	_resumo.add_child(cartao)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 4)
	cartao.add_child(coluna)
	var linha_do_nome := HBoxContainer.new()
	linha_do_nome.add_theme_constant_override("separation", 10)
	coluna.add_child(linha_do_nome)
	_rotulo_do_apelido = Estilo.rotulo("", 20, Estilo.MARROM_ESCURO, true)
	linha_do_nome.add_child(_rotulo_do_apelido)
	_selo_de_convidado = Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.SOL, 10), 10.0, 2.0))
	_selo_de_convidado.name = "SeloDeConvidado"
	_selo_de_convidado.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_selo_de_convidado.add_child(Estilo.rotulo(Textos.t("conta.convidado"), 13, Estilo.MARROM_ESCURO, true))
	linha_do_nome.add_child(_selo_de_convidado)
	var espaco := Control.new()
	espaco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha_do_nome.add_child(espaco)
	_rotulo_do_codigo = Estilo.rotulo("", 14, Estilo.CINZA, true)
	linha_do_nome.add_child(_rotulo_do_codigo)
	var molduras := _botao(Textos.t("molduras.abrir"), false)
	molduras.name = "Molduras"
	molduras.custom_minimum_size.y = 38.0
	molduras.pressed.connect(func() -> void: pediu_molduras.emit())
	linha_do_nome.add_child(molduras)
	_rotulo_do_vinculo = Estilo.rotulo("", 15, Estilo.MARROM)
	_rotulo_do_vinculo.name = "Vinculo"
	_rotulo_do_vinculo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coluna.add_child(_rotulo_do_vinculo)

	# O salvamento.
	var salvamento := JanelaBase.caixa_de_linha()
	_resumo.add_child(salvamento)
	var linha_do_salvamento := HBoxContainer.new()
	linha_do_salvamento.add_theme_constant_override("separation", 12)
	salvamento.add_child(linha_do_salvamento)
	_figura_do_salvamento = Estilo.imagem(Estilo.icone("nuvem_ok"), 38.0)
	linha_do_salvamento.add_child(_figura_do_salvamento)
	var textos_do_salvamento := VBoxContainer.new()
	textos_do_salvamento.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	textos_do_salvamento.add_theme_constant_override("separation", 0)
	linha_do_salvamento.add_child(textos_do_salvamento)
	_rotulo_do_salvamento = Estilo.rotulo("", 16, Estilo.MARROM_ESCURO, true)
	_rotulo_do_salvamento.name = "Salvamento"
	_rotulo_do_salvamento.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	textos_do_salvamento.add_child(_rotulo_do_salvamento)
	_rotulo_do_ultimo_envio = Estilo.rotulo("", 14, Estilo.CINZA)
	textos_do_salvamento.add_child(_rotulo_do_ultimo_envio)

	_acoes = HFlowContainer.new()
	_acoes.name = "Acoes"
	_acoes.add_theme_constant_override("h_separation", 8)
	_acoes.add_theme_constant_override("v_separation", 8)
	_resumo.add_child(_acoes)

	_mensagem = Estilo.rotulo("", 15, Estilo.VERDE_TEXTO, true)
	_mensagem.name = "Mensagem"
	_mensagem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mensagem.visible = false
	_corpo.add_child(_mensagem)

	_montar_passo()

	# Rodapé: privacidade, termos e excluir a conta (exigência das lojas).
	_rodape = HBoxContainer.new()
	_rodape.name = "Rodape"
	_rodape.add_theme_constant_override("separation", 8)
	_corpo.add_child(_rodape)
	var privacidade := _botao(Textos.t("conta.privacidade"), false)
	privacidade.name = "Privacidade"
	privacidade.pressed.connect(func() -> void: pediu_documento.emit("privacidade"))
	_rodape.add_child(privacidade)
	var termos := _botao(Textos.t("conta.termos"), false)
	termos.name = "Termos"
	termos.pressed.connect(func() -> void: pediu_documento.emit("termos"))
	_rodape.add_child(termos)
	var espaco_do_rodape := Control.new()
	espaco_do_rodape.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rodape.add_child(espaco_do_rodape)
	_botao_excluir_conta = Estilo.botao_de_texto(Textos.t("conta.excluir_conta"), Estilo.CREME_ESCURO, Estilo.AREIA, Estilo.CORAL_ESCURO)
	_botao_excluir_conta.name = "ExcluirConta"
	_botao_excluir_conta.add_theme_font_size_override("font_size", 15)
	_botao_excluir_conta.custom_minimum_size.y = 40.0
	_botao_excluir_conta.pressed.connect(func() -> void: pediu_exclusao_da_conta.emit())
	_rodape.add_child(_botao_excluir_conta)


func _process(_delta: float) -> void:
	if visible and _modo != "":
		_atualizar_reenvio()


# --- O que a cena manda ---

## `dados` traz:
## - "conectado": se dá para falar com o servidor agora.
## - "sem_sessao": o jogador saiu da conta; a janela só serve para entrar.
## - "jogador": {apelido, codigo_de_amigo}.
## - "conta": {anonima, email, google}, como em `Servidor.conta()`. Vazio
##   enquanto não se sabe.
## - "salvamento": "salvo", "enviando", "sem_conexao" ou "servidor_com_problema"; "pendentes": quantas
##   ações faltam enviar; "ultimo_envio": hora por extenso, ou vazio.
func atualizar(dados: Dictionary) -> void:
	_dados = dados
	if visible:
		_reconstruir()


func mostrar_mensagem(texto: String, erro: bool = false) -> void:
	_mensagem.text = texto
	_mensagem.add_theme_color_override("font_color", Estilo.CORAL_ESCURO if erro else Estilo.VERDE_TEXTO)
	_mensagem.visible = texto != ""


func mensagem() -> String:
	return _mensagem.text if _mensagem.visible else ""


func abrir() -> void:
	mostrar_mensagem("")
	_modo = ""
	visible = true
	_reconstruir()


func fechar() -> void:
	if not visible:
		return
	if _modo != "":
		desistiu_da_conta.emit()
	_modo = ""
	visible = false
	fechou.emit()


# --- Montagem ---

func _reconstruir() -> void:
	var sem_sessao := bool(_dados.get("sem_sessao", false))
	var no_passo := _modo != ""
	_resumo.visible = not no_passo and not sem_sessao
	_passo.visible = no_passo
	_rodape.visible = not no_passo
	_botao_excluir_conta.visible = not sem_sessao and bool(_dados.get("conectado", false))
	if no_passo or sem_sessao:
		return

	var conta: Dictionary = _dados.get("conta", {})
	var sabe := not conta.is_empty()
	var email := String(conta.get("email", ""))
	var google := bool(conta.get("google", false))
	var convidado := sabe and email == "" and not google
	var jogador: Dictionary = _dados.get("jogador", {})
	var apelido := String(jogador.get("apelido", ""))
	_rotulo_do_apelido.text = apelido if apelido != "" else Textos.t("conta.sem_apelido")
	var codigo := String(jogador.get("codigo_de_amigo", ""))
	_rotulo_do_codigo.text = Textos.t("amigos.seu_codigo", codigo) if codigo != "" else ""
	_selo_de_convidado.visible = convidado
	if not sabe:
		_rotulo_do_vinculo.text = Textos.t("conta.conferindo")
	elif email != "" and google:
		_rotulo_do_vinculo.text = Textos.t("conta.vinculada_aos_dois", email)
	elif email != "":
		_rotulo_do_vinculo.text = Textos.t("conta.vinculada_ao_email", email)
	elif google:
		_rotulo_do_vinculo.text = Textos.t("conta.vinculada_ao_google")
	else:
		_rotulo_do_vinculo.text = Textos.t("conta.sem_vinculo")

	var salvamento := String(_dados.get("salvamento", ""))
	var pendentes := int(_dados.get("pendentes", 0))
	match salvamento:
		"salvo":
			_figura_do_salvamento.texture = Estilo.icone("nuvem_ok")
			_rotulo_do_salvamento.text = Textos.t("conta.salvamento_salvo")
		"enviando":
			_figura_do_salvamento.texture = Estilo.icone("nuvem_enviando")
			_rotulo_do_salvamento.text = Textos.t("conta.salvamento_enviando", pendentes)
		"servidor_com_problema":
			_figura_do_salvamento.texture = Estilo.icone("nuvem_sem")
			_rotulo_do_salvamento.text = Textos.t("conta.salvamento_servidor_com_problema_com_fila", pendentes) if pendentes > 0 else Textos.t("conta.salvamento_servidor_com_problema")
		_:
			_figura_do_salvamento.texture = Estilo.icone("nuvem_sem")
			_rotulo_do_salvamento.text = Textos.t("conta.salvamento_sem_conexao_com_fila", pendentes) if pendentes > 0 else Textos.t("conta.salvamento_sem_conexao")
	var ultimo := String(_dados.get("ultimo_envio", ""))
	_rotulo_do_ultimo_envio.text = Textos.t("conta.ultimo_envio", ultimo) if ultimo != "" else ""
	_rotulo_do_ultimo_envio.visible = ultimo != ""

	JanelaBase.limpar(_acoes)
	if not sabe:
		return
	if convidado:
		_acao("SalvarComEmail", Textos.t("conta.salvar_com_email"), true, abrir_passo.bind(Servidor.MODO_VINCULAR))
		_acao("SalvarComGoogle", Textos.t("conta.salvar_com_google"), true, func() -> void: pediu_google.emit(Servidor.MODO_VINCULAR))
		_acao("JaTenhoConta", Textos.t("conta.ja_tenho"), false, func() -> void: pediu_entrar.emit())
		_acao("Detalhes", Textos.t("convidado.ver_detalhes"), false, func() -> void: pediu_detalhes.emit())
		return
	if email == "":
		_acao("VincularEmail", Textos.t("conta.vincular_email"), false, abrir_passo.bind(Servidor.MODO_VINCULAR))
	if not google:
		_acao("VincularGoogle", Textos.t("conta.vincular_google"), false, func() -> void: pediu_google.emit(Servidor.MODO_VINCULAR))
	_acao("TrocarDeConta", Textos.t("conta.trocar"), false, func() -> void: pediu_troca.emit())
	_acao("Sair", Textos.t("conta.sair"), false, func() -> void: pediu_sair.emit())


func _acao(nome: String, texto: String, principal: bool, ao_tocar: Callable) -> void:
	var botao := _botao(texto, principal)
	botao.name = nome
	botao.pressed.connect(ao_tocar)
	_acoes.add_child(botao)


func _montar_passo() -> void:
	_passo = VBoxContainer.new()
	_passo.name = "Passo"
	_passo.visible = false
	_passo.add_theme_constant_override("separation", 12)
	_corpo.add_child(_passo)
	_titulo_do_passo = Estilo.rotulo("", 20, Estilo.MARROM_ESCURO, true)
	_passo.add_child(_titulo_do_passo)
	_texto_do_passo = Estilo.rotulo("", 16, Estilo.MARROM)
	_texto_do_passo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_passo.add_child(_texto_do_passo)

	_botao_do_google = Estilo.botao_de_texto(Textos.t("conta.continuar_com_google"), Color.WHITE, Estilo.AREIA, Estilo.MARROM_ESCURO)
	_botao_do_google.name = "ContinuarComGoogle"
	_botao_do_google.pressed.connect(func() -> void: pediu_google.emit(Servidor.MODO_ENTRAR))
	_passo.add_child(_botao_do_google)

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
	_botao_enviar_codigo.name = "EnviarCodigo"
	_botao_enviar_codigo.custom_minimum_size.x = 190.0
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
	confirmar.custom_minimum_size.x = 190.0
	confirmar.pressed.connect(_enviar_codigo)
	linha_do_codigo.add_child(confirmar)

	var rodape := HBoxContainer.new()
	rodape.add_theme_constant_override("separation", 10)
	_passo.add_child(rodape)
	var espaco := Control.new()
	espaco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rodape.add_child(espaco)
	var voltar := _botao(Textos.t("conta.voltar"), false)
	voltar.name = "Voltar"
	voltar.pressed.connect(func() -> void:
		desistiu_da_conta.emit()
		if bool(_dados.get("sem_sessao", false)):
			# Sem conta não há resumo para onde voltar: fecha a janela.
			_modo = ""
			visible = false
			fechou.emit()
		else:
			fechar_passo())
	rodape.add_child(voltar)


## Abre o passo a passo de vincular o e-mail ou de entrar numa conta.
func abrir_passo(modo: String) -> void:
	_modo = modo
	var entrar := modo == Servidor.MODO_ENTRAR
	var sem_sessao := bool(_dados.get("sem_sessao", false))
	_titulo_do_passo.text = Textos.t("conta.titulo_entrar" if entrar else "conta.titulo_vincular")
	if sem_sessao:
		_texto_do_passo.text = Textos.t("conta.texto_entrar_ou_criar")
	else:
		_texto_do_passo.text = Textos.t("conta.texto_entrar" if entrar else "conta.texto_vincular")
	_campo_do_email.text = ""
	_campo_do_email.editable = true
	_campo_do_codigo.text = ""
	_linha_do_codigo.visible = false
	_botao_do_google.visible = entrar
	_reenvio_liberado_em = 0
	_atualizar_reenvio()
	mostrar_mensagem("")
	visible = true
	_reconstruir()


## O código foi enviado: aparece o campo para digitar, e o botão de enviar
## vira "Reenviar" depois de uma espera.
func codigo_enviado() -> void:
	_linha_do_codigo.visible = true
	_campo_do_codigo.text = ""
	_reenvio_liberado_em = Time.get_ticks_msec() + int(ESPERA_DO_REENVIO_S * 1000.0)
	_atualizar_reenvio()
	mostrar_mensagem(Textos.t("conta.codigo_enviado", _campo_do_email.text.strip_edges()))


func fechar_passo() -> void:
	_modo = ""
	_reconstruir()


func passo_aberto() -> String:
	return _modo


## Segundos que faltam para poder pedir outro código (0 = já pode).
func espera_do_reenvio() -> int:
	return maxi(0, ceili(float(_reenvio_liberado_em - Time.get_ticks_msec()) / 1000.0))


func _atualizar_reenvio() -> void:
	var falta := espera_do_reenvio()
	_botao_enviar_codigo.disabled = falta > 0
	if falta > 0:
		_botao_enviar_codigo.text = Textos.t("conta.reenviar_em", falta)
	elif _linha_do_codigo.visible:
		_botao_enviar_codigo.text = Textos.t("conta.reenviar_codigo")
	else:
		_botao_enviar_codigo.text = Textos.t("conta.enviar_codigo")


func _enviar_email() -> void:
	if espera_do_reenvio() > 0:
		return
	var email := _campo_do_email.text.strip_edges()
	if email.contains("@") and email.contains("."):
		pediu_codigo.emit(email, _modo)
	else:
		mostrar_mensagem(Textos.t("conta.email_invalido"), true)


func _enviar_codigo() -> void:
	var codigo := _campo_do_codigo.text.strip_edges()
	if codigo != "":
		confirmou_codigo.emit(_campo_do_email.text.strip_edges(), codigo, _modo)


func _botao(texto: String, principal: bool) -> Button:
	var botao: Button
	if principal:
		botao = Estilo.botao_de_texto(texto, Estilo.VERDE, Estilo.VERDE_ESCURO, Color.WHITE)
	else:
		botao = Estilo.botao_de_texto(texto, Estilo.CREME_ESCURO, Estilo.AREIA, Estilo.MARROM)
	botao.add_theme_font_size_override("font_size", 15)
	botao.custom_minimum_size.y = 44.0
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
