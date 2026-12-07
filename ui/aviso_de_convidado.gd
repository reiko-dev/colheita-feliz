class_name AvisoDeConvidado
extends CartaoFlutuante
## O aviso que aparece ao abrir o jogo com sessão de convidado: diz, bem
## curto, que o progresso depende deste aparelho, e tem um "Ver detalhes" com
## a explicação inteira.

signal pediu_entrar
signal continuou

var _resumo: VBoxContainer
var _detalhes: VBoxContainer


func _init() -> void:
	super._init(460.0)
	name = "AvisoDeConvidado"

	_resumo = VBoxContainer.new()
	_resumo.name = "Resumo"
	_resumo.add_theme_constant_override("separation", 20)
	_corpo.add_child(_resumo)
	var cabecalho := HBoxContainer.new()
	cabecalho.add_theme_constant_override("separation", 12)
	_resumo.add_child(cabecalho)
	cabecalho.add_child(CartaoFlutuante.selo("nuvem_sem", Estilo.SOL, 52.0, Estilo.SOL_ESCURO))
	cabecalho.add_child(CartaoFlutuante.etiqueta(Textos.t("convidado.etiqueta")))
	var textos := VBoxContainer.new()
	textos.add_theme_constant_override("separation", 10)
	_resumo.add_child(textos)
	textos.add_child(CartaoFlutuante.titulo(Textos.t("convidado.titulo")))
	textos.add_child(CartaoFlutuante.paragrafo(Textos.t("convidado.texto")))
	_resumo.add_child(_botoes(false))
	var ver := CartaoFlutuante.botao_de_texto_solto(Textos.t("convidado.ver_detalhes") + "  ›")
	ver.name = "VerDetalhes"
	ver.pressed.connect(mostrar_detalhes)
	_resumo.add_child(ver)

	_detalhes = VBoxContainer.new()
	_detalhes.name = "Detalhes"
	_detalhes.visible = false
	_detalhes.add_theme_constant_override("separation", 20)
	_corpo.add_child(_detalhes)
	var topo := HBoxContainer.new()
	topo.add_theme_constant_override("separation", 10)
	_detalhes.add_child(topo)
	var voltar := Estilo.botao_de_texto("‹", Estilo.CREME_ESCURO, Estilo.AREIA, Estilo.MARROM)
	voltar.name = "Voltar"
	voltar.tooltip_text = Textos.t("conta.voltar")
	voltar.custom_minimum_size = Vector2(46.0, 46.0)
	voltar.add_theme_font_size_override("font_size", 24)
	voltar.pressed.connect(mostrar_resumo)
	topo.add_child(voltar)
	var titulo_dos_detalhes := CartaoFlutuante.titulo(Textos.t("convidado.detalhes_titulo"), 23)
	titulo_dos_detalhes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titulo_dos_detalhes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	topo.add_child(titulo_dos_detalhes)
	var linhas := VBoxContainer.new()
	linhas.add_theme_constant_override("separation", 16)
	_detalhes.add_child(linhas)
	for item: Array in [["nuvem_ok", "salvo"], ["nuvem_sem", "perder"], ["nuvem_enviando", "vincular"], ["conta", "ja_tem"]]:
		linhas.add_child(_linha(String(item[0]), Textos.t("convidado.%s_titulo" % item[1]), Textos.t("convidado.%s_texto" % item[1])))
	_detalhes.add_child(_botoes(true))


func abrir() -> void:
	mostrar_resumo()
	visible = true


func fechar() -> void:
	visible = false


func mostrar_detalhes() -> void:
	_resumo.visible = false
	_detalhes.visible = true
	_painel.custom_minimum_size.x = 560.0
	visible = true


func mostrar_resumo() -> void:
	_detalhes.visible = false
	_resumo.visible = true
	_painel.custom_minimum_size.x = 460.0
	_painel.reset_size()


## O mesmo que o botão "Continuar como convidado".
func continuar() -> void:
	fechar()
	continuou.emit()


func nos_detalhes() -> bool:
	return visible and _detalhes.visible


func _botoes(lado_a_lado: bool) -> BoxContainer:
	var caixa: BoxContainer = HBoxContainer.new() if lado_a_lado else VBoxContainer.new()
	caixa.add_theme_constant_override("separation", 10)
	var entrar := CartaoFlutuante.botao_principal(Textos.t("convidado.entrar"))
	entrar.name = "Entrar"
	entrar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entrar.pressed.connect(func() -> void:
		fechar()
		pediu_entrar.emit())
	var botao_continuar := CartaoFlutuante.botao_de_contorno(Textos.t("convidado.continuar"))
	botao_continuar.name = "Continuar"
	botao_continuar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	botao_continuar.pressed.connect(continuar)
	if lado_a_lado:
		entrar.add_theme_font_size_override("font_size", 16)
		botao_continuar.add_theme_font_size_override("font_size", 16)
		entrar.custom_minimum_size.y = 52.0
		botao_continuar.custom_minimum_size.y = 52.0
		caixa.add_child(botao_continuar)
		caixa.add_child(entrar)
	else:
		caixa.add_child(entrar)
		caixa.add_child(botao_continuar)
	return caixa


func _linha(icone: String, titulo_da_linha: String, texto: String) -> Control:
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 14)
	linha.add_child(CartaoFlutuante.selo(icone, Estilo.VERDE_CLARO, 42.0))
	var coluna := VBoxContainer.new()
	coluna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coluna.add_theme_constant_override("separation", 2)
	linha.add_child(coluna)
	coluna.add_child(Estilo.rotulo(titulo_da_linha, 16, Estilo.MARROM_ESCURO, true))
	coluna.add_child(CartaoFlutuante.paragrafo(texto, 15))
	return linha
