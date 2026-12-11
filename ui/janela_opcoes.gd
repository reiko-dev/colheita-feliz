class_name JanelaOpcoes
extends JanelaBase
## Opções do jogo: volume da música, dos efeitos e dos sons do campo, mudo,
## dicas de ação (interface), qualidade gráfica e painel de desempenho, e
## o tutorial (ver de novo ou pular).
## No rodapé, a versão e o build (VersaoDoJogo).
##
## A janela só mostra e avisa: quem guarda é o Som (volume) e a cena
## (tutorial).

signal mudou(chave: String, valor: Variant)
signal pediu_rever_tutorial
signal pediu_pular_tutorial
signal pediu_aviso_beta

var _barras: Dictionary = {}
var _rotulos_de_porcento: Dictionary = {}
var _mudo: CheckButton
var _dicas_de_acao: CheckButton
var _ima: CheckButton
var _qualidade: OptionButton
var _painel_de_desempenho: CheckButton
var _botao_pular: Button
var _atualizando := false
var _versao: Label


func _init() -> void:
	super._init("opcoes", Textos.t("opcoes.titulo"), 560.0, 0.0)
	_corpo.add_child(_titulo_de_secao(Textos.t("opcoes.som")))
	for item: Array in [["musica", "opcoes.musica"], ["efeitos", "opcoes.efeitos"], ["ambiente", "opcoes.ambiente"]]:
		_corpo.add_child(_linha_de_volume(String(item[0]), Textos.t(String(item[1]))))

	_mudo = CheckButton.new()
	_mudo.name = "Mudo"
	_mudo.text = Textos.t("opcoes.mudo")
	_mudo.focus_mode = Control.FOCUS_NONE
	_mudo.add_theme_font_override("font", Estilo.fonte_forte())
	_mudo.add_theme_font_size_override("font_size", 18)
	for estado: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		_mudo.add_theme_color_override(estado, Estilo.MARROM_ESCURO)
	_mudo.toggled.connect(func(ligado: bool) -> void:
		if not _atualizando:
			mudou.emit("mudo", ligado))
	_corpo.add_child(_mudo)

	_corpo.add_child(_titulo_de_secao(Textos.t("opcoes.interface")))
	_dicas_de_acao = CheckButton.new()
	_dicas_de_acao.name = "DicasDeAcao"
	_dicas_de_acao.text = Textos.t("opcoes.dicas_de_acao")
	_dicas_de_acao.tooltip_text = Textos.t("opcoes.dicas_de_acao_dica")
	_dicas_de_acao.focus_mode = Control.FOCUS_NONE
	_dicas_de_acao.add_theme_font_override("font", Estilo.fonte_forte())
	_dicas_de_acao.add_theme_font_size_override("font_size", 18)
	for estado: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		_dicas_de_acao.add_theme_color_override(estado, Estilo.MARROM_ESCURO)
	_dicas_de_acao.toggled.connect(func(ligado: bool) -> void:
		if not _atualizando:
			mudou.emit("dicas_de_acao", ligado))
	_corpo.add_child(_dicas_de_acao)
	_ima = CheckButton.new()
	_ima.name = "Ima"
	_ima.text = Textos.t("opcoes.ima")
	_ima.tooltip_text = Textos.t("opcoes.ima_dica")
	_ima.focus_mode = Control.FOCUS_NONE
	_ima.add_theme_font_override("font", Estilo.fonte_forte())
	_ima.add_theme_font_size_override("font_size", 18)
	for estado: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		_ima.add_theme_color_override(estado, Estilo.MARROM_ESCURO)
	_ima.toggled.connect(func(ligado: bool) -> void:
		if not _atualizando:
			mudou.emit("ima", ligado))
	_corpo.add_child(_ima)

	_corpo.add_child(_titulo_de_secao(Textos.t("opcoes.graficos")))
	var linha_da_qualidade := HBoxContainer.new()
	linha_da_qualidade.add_theme_constant_override("separation", 14)
	var rotulo_da_qualidade := Estilo.rotulo(Textos.t("opcoes.qualidade"), 18, Estilo.MARROM_ESCURO, true)
	rotulo_da_qualidade.custom_minimum_size.x = 170.0
	linha_da_qualidade.add_child(rotulo_da_qualidade)
	_qualidade = OptionButton.new()
	_qualidade.name = "Qualidade"
	_qualidade.focus_mode = Control.FOCUS_NONE
	_qualidade.tooltip_text = Textos.t("opcoes.qualidade_dica")
	_qualidade.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_qualidade.add_theme_font_override("font", Estilo.fonte_forte())
	_qualidade.add_theme_font_size_override("font_size", 18)
	# O id de cada item é o valor guardado mais um (automática é -1).
	for item: Array in [[Qualidade.AUTOMATICA, "automatica"], [Qualidade.Nivel.BAIXA, "baixa"], [Qualidade.Nivel.MEDIA, "media"], [Qualidade.Nivel.ALTA, "alta"]]:
		_qualidade.add_item(Textos.t("opcoes.qualidade_" + String(item[1])), int(item[0]) + 1)
	_qualidade.item_selected.connect(func(indice: int) -> void:
		if not _atualizando:
			mudou.emit(Qualidade.CHAVE_DO_NIVEL, _qualidade.get_item_id(indice) - 1))
	linha_da_qualidade.add_child(_qualidade)
	_corpo.add_child(linha_da_qualidade)
	_painel_de_desempenho = CheckButton.new()
	_painel_de_desempenho.name = "PainelDeDesempenho"
	_painel_de_desempenho.text = Textos.t("opcoes.desempenho")
	_painel_de_desempenho.tooltip_text = Textos.t("opcoes.desempenho_dica")
	_painel_de_desempenho.focus_mode = Control.FOCUS_NONE
	_painel_de_desempenho.add_theme_font_override("font", Estilo.fonte_forte())
	_painel_de_desempenho.add_theme_font_size_override("font_size", 18)
	for estado: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		_painel_de_desempenho.add_theme_color_override(estado, Estilo.MARROM_ESCURO)
	_painel_de_desempenho.toggled.connect(func(ligado: bool) -> void:
		if not _atualizando:
			mudou.emit(Qualidade.CHAVE_DO_PAINEL, ligado))
	_corpo.add_child(_painel_de_desempenho)

	_corpo.add_child(_titulo_de_secao(Textos.t("opcoes.tutorial")))
	var botoes := HBoxContainer.new()
	botoes.add_theme_constant_override("separation", 12)
	_corpo.add_child(botoes)
	var rever := Estilo.botao_de_texto(Textos.t("opcoes.rever_tutorial"), Estilo.VERDE, Estilo.VERDE_ESCURO, Color.WHITE)
	rever.name = "ReverTutorial"
	rever.pressed.connect(func() -> void:
		pediu_rever_tutorial.emit()
		fechar())
	botoes.add_child(rever)
	_botao_pular = Estilo.botao_de_texto(Textos.t("opcoes.pular_tutorial"), Estilo.CREME_ESCURO, Estilo.AREIA, Estilo.MARROM)
	_botao_pular.name = "PularTutorial"
	_botao_pular.pressed.connect(func() -> void:
		pediu_pular_tutorial.emit()
		fechar())
	botoes.add_child(_botao_pular)
	var beta := Estilo.botao_de_texto(Textos.t("beta.rever"), Estilo.CREME_ESCURO, Estilo.AREIA, Estilo.MARROM)
	beta.name = "AvisoBeta"
	beta.pressed.connect(func() -> void:
		fechar()
		pediu_aviso_beta.emit())
	botoes.add_child(beta)

	# Versão e build no rodapé, para o jogador dizer qual versão tem ao
	# relatar um problema. Mesmo texto da tela de abertura.
	_versao = Estilo.rotulo(VersaoDoJogo.texto(VersaoDoJogo.ler()), 14, Estilo.CINZA, false)
	_versao.name = "Versao"
	_versao.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_corpo.add_child(_versao)


## Mostra os valores atuais. `opcoes` vem do Som; `tutorial_ativo` diz se o
## botão de pular aparece.
func mostrar(opcoes: Dictionary, tutorial_ativo: bool) -> void:
	_atualizando = true
	for chave: String in _barras:
		var valor := float(opcoes.get(chave, 1.0))
		(_barras[chave] as HSlider).value = valor * 100.0
		(_rotulos_de_porcento[chave] as Label).text = "%d%%" % roundi(valor * 100.0)
	_mudo.button_pressed = bool(opcoes.get("mudo", false))
	_dicas_de_acao.button_pressed = bool(opcoes.get("dicas_de_acao", true))
	_ima.button_pressed = bool(opcoes.get("ima", true))
	_qualidade.select(_qualidade.get_item_index(int(opcoes.get(Qualidade.CHAVE_DO_NIVEL, Qualidade.AUTOMATICA)) + 1))
	_painel_de_desempenho.button_pressed = bool(opcoes.get(Qualidade.CHAVE_DO_PAINEL, false))
	_botao_pular.visible = tutorial_ativo
	_atualizando = false


func deslizante(chave: String) -> HSlider:
	return _barras.get(chave)


func botao_mudo() -> CheckButton:
	return _mudo


func botao_das_dicas_de_acao() -> CheckButton:
	return _dicas_de_acao


func botao_do_ima() -> CheckButton:
	return _ima


func seletor_de_qualidade() -> OptionButton:
	return _qualidade


func botao_do_painel_de_desempenho() -> CheckButton:
	return _painel_de_desempenho


func rotulo_da_versao() -> Label:
	return _versao


func _titulo_de_secao(texto: String) -> Label:
	var rotulo := Estilo.rotulo(texto, 15, Estilo.CINZA, true)
	rotulo.uppercase = true
	return rotulo


func _linha_de_volume(chave: String, nome: String) -> Control:
	var linha := HBoxContainer.new()
	linha.name = "Linha_" + chave
	linha.add_theme_constant_override("separation", 14)
	var rotulo := Estilo.rotulo(nome, 18, Estilo.MARROM_ESCURO, true)
	rotulo.custom_minimum_size.x = 170.0
	linha.add_child(rotulo)
	var deslizante := HSlider.new()
	deslizante.name = "Volume_" + chave
	deslizante.min_value = 0.0
	deslizante.max_value = 100.0
	deslizante.step = 5.0
	deslizante.focus_mode = Control.FOCUS_NONE
	deslizante.custom_minimum_size = Vector2(220.0, 32.0)
	deslizante.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deslizante.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# A trilha precisa de margem para ter altura; a parte cheia fica amarela.
	deslizante.add_theme_stylebox_override("slider", Estilo.com_margem(Estilo.caixa(Estilo.CREME_ESCURO, 6), 0.0, 5.0))
	deslizante.add_theme_stylebox_override("grabber_area", Estilo.com_margem(Estilo.caixa(Estilo.SOL, 6), 0.0, 5.0))
	deslizante.add_theme_stylebox_override("grabber_area_highlight", Estilo.com_margem(Estilo.caixa(Estilo.SOL_ESCURO, 6), 0.0, 5.0))
	linha.add_child(deslizante)
	var porcento := Estilo.rotulo("100%", 16, Estilo.CINZA, true)
	porcento.custom_minimum_size.x = 52.0
	porcento.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	linha.add_child(porcento)
	deslizante.value_changed.connect(func(valor: float) -> void:
		porcento.text = "%d%%" % roundi(valor)
		if not _atualizando:
			mudou.emit(chave, valor / 100.0))
	# Solta o dedo: um clique para o jogador ouvir o volume novo dos efeitos.
	deslizante.drag_ended.connect(func(_mudou: bool) -> void:
		if chave == "efeitos":
			Som.tocar("colher"))
	_barras[chave] = deslizante
	_rotulos_de_porcento[chave] = porcento
	return linha
