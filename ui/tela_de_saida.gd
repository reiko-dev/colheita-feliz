class_name TelaDeSaida
extends CartaoFlutuante
## O que o jogador vê depois de sair da conta (ou quando a sessão dela venceu):
## entrar numa conta ou jogar como convidado. Enquanto está aberta, o jogo não
## fala com o servidor.

signal pediu_entrar
signal pediu_convidado

var _titulo: Label
var _texto: Label
var _mensagem: Label


func _init() -> void:
	super._init(460.0)
	name = "TelaDeSaida"
	_corpo.add_child(CartaoFlutuante.selo("conta", Estilo.VERDE_CLARO, 56.0))
	var textos := VBoxContainer.new()
	textos.add_theme_constant_override("separation", 10)
	_corpo.add_child(textos)
	_titulo = CartaoFlutuante.titulo("")
	textos.add_child(_titulo)
	_texto = CartaoFlutuante.paragrafo("")
	textos.add_child(_texto)
	_mensagem = Estilo.rotulo("", 15, Estilo.CORAL_ESCURO, true)
	_mensagem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mensagem.visible = false
	_corpo.add_child(_mensagem)
	var botoes := VBoxContainer.new()
	botoes.add_theme_constant_override("separation", 10)
	_corpo.add_child(botoes)
	var entrar := CartaoFlutuante.botao_principal(Textos.t("saida.entrar"))
	entrar.name = "Entrar"
	entrar.pressed.connect(func() -> void: pediu_entrar.emit())
	botoes.add_child(entrar)
	var convidado := CartaoFlutuante.botao_de_contorno(Textos.t("saida.convidado"))
	convidado.name = "Convidado"
	convidado.pressed.connect(func() -> void: pediu_convidado.emit())
	botoes.add_child(convidado)


## `motivo` é Servidor.MOTIVO_SAIU ou Servidor.MOTIVO_VENCEU.
func abrir(motivo: String) -> void:
	var venceu := motivo == Servidor.MOTIVO_VENCEU
	_titulo.text = Textos.t("saida.titulo_venceu" if venceu else "saida.titulo")
	_texto.text = Textos.t("saida.texto_venceu" if venceu else "saida.texto")
	mostrar_mensagem("")
	visible = true


func fechar() -> void:
	visible = false


func mostrar_mensagem(texto: String) -> void:
	_mensagem.text = texto
	_mensagem.visible = texto != ""
