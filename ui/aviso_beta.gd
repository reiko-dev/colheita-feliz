class_name AvisoBeta
extends CartaoFlutuante
## Aviso de versão beta (Vitor, 2026-12-09): no lugar das faixas "MODO DE
## TESTE" espalhadas pelas telas, um aviso só, na primeira vez que o jogo
## abre no aparelho, dizendo que o jogador é um beta tester e que a roleta,
## os anúncios e as compras ainda estão em experimentação. Dá para rever pelas
## Opções.

signal entendeu


func _init() -> void:
	super._init(480.0)
	name = "AvisoBeta"
	var cabecalho := HBoxContainer.new()
	cabecalho.add_theme_constant_override("separation", 12)
	_corpo.add_child(cabecalho)
	cabecalho.add_child(CartaoFlutuante.selo("estrela", Estilo.SOL, 52.0, Estilo.SOL_ESCURO))
	cabecalho.add_child(CartaoFlutuante.etiqueta(Textos.t("beta.etiqueta")))
	var textos := VBoxContainer.new()
	textos.add_theme_constant_override("separation", 10)
	_corpo.add_child(textos)
	textos.add_child(CartaoFlutuante.titulo(Textos.t("beta.titulo")))
	textos.add_child(CartaoFlutuante.paragrafo(Textos.t("beta.texto")))
	textos.add_child(CartaoFlutuante.paragrafo(Textos.t("beta.experimentos"), 16))
	var botao := CartaoFlutuante.botao_principal(Textos.t("beta.entendi"))
	botao.name = "Entendi"
	botao.pressed.connect(fechar)
	_corpo.add_child(botao)


func abrir() -> void:
	visible = true


func fechar() -> void:
	if not visible:
		return
	visible = false
	entendeu.emit()
