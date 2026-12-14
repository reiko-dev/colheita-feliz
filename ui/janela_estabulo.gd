class_name JanelaEstabulo
extends JanelaBase
## Painel do estábulo pronto: os cavalos lá dentro, quanto falta para cada um,
## o botão de escovar todos, o de soltar cada um e a melhoria do nível.
##
## A janela não conhece as regras: mostra o que a cena manda em `definir` e
## avisa por sinal o que o jogador pediu.

## O jogador quer escovar todos os animais prontos.
signal pediu_escovar
## O jogador quer tirar do estábulo o animal da posição `indice`.
signal pediu_soltar(indice: int)
## O jogador quer subir o estábulo para o próximo nível.
signal pediu_melhorar

## {"nome", "nivel", "niveis", "vagas",
##  "animais": [{"nome", "pronto", "situacao"}],
##  "pode_escovar", "texto_do_escovar",
##  "melhoria": {} no nível máximo, ou {"nivel", "vagas", "moedas",
##      "itens": [{"nome", "cor", "precisa", "tem"}], "pode", "motivo"}}
var _dados: Dictionary = {}

var _subtitulo: Label
var _lista: VBoxContainer
var _melhoria: VBoxContainer
var _escovar: Button


func _init() -> void:
	super._init("estrela", "", 720.0, 600.0)
	name = "Estabulo"
	_subtitulo = Estilo.rotulo("", 19, Estilo.MARROM, true)
	_subtitulo.name = "Vagas"
	_corpo.add_child(_subtitulo)
	_lista = JanelaBase.lista_com_rolagem(_corpo)
	_melhoria = VBoxContainer.new()
	_melhoria.name = "Melhoria"
	_melhoria.add_theme_constant_override("separation", 6)
	_corpo.add_child(_melhoria)
	_escovar = Estilo.botao_de_texto("", Estilo.VERDE, Estilo.VERDE_ESCURO, Color.WHITE)
	_escovar.name = "Escovar"
	_escovar.custom_minimum_size.y = 52.0
	_escovar.pressed.connect(func() -> void: pediu_escovar.emit())
	_corpo.add_child(_escovar)


func definir(dados: Dictionary) -> void:
	_dados = dados
	_reconstruir()


# --- O que os testes leem ---

func texto_das_vagas() -> String:
	return _subtitulo.text


func quantos_animais() -> int:
	return (_dados.get("animais", []) as Array).size()


func pode_escovar() -> bool:
	return not _escovar.disabled


func pode_melhorar() -> bool:
	var melhoria: Dictionary = _dados.get("melhoria", {})
	return not melhoria.is_empty() and bool(melhoria.get("pode", false))


## Mesmo efeito de tocar em "Escovar todos".
func escovar() -> void:
	if not _escovar.disabled:
		pediu_escovar.emit()


## Mesmo efeito de tocar em "Soltar" na linha do animal.
func soltar(indice: int) -> void:
	if indice >= 0 and indice < quantos_animais():
		pediu_soltar.emit(indice)


## Mesmo efeito de tocar em "Melhorar".
func melhorar() -> void:
	if pode_melhorar():
		pediu_melhorar.emit()


# --- Montagem ---

func _reconstruir() -> void:
	_titulo.text = Textos.t("estabulo.titulo", [String(_dados.get("nome", "")), int(_dados.get("nivel", 1))])
	var animais: Array = _dados.get("animais", [])
	_subtitulo.text = Textos.t("estabulo.vagas", [animais.size(), int(_dados.get("vagas", 0))])

	JanelaBase.limpar(_lista)
	if animais.is_empty():
		_lista.add_child(JanelaBase.aviso(Textos.t("estabulo.vazio")))
	for i in animais.size():
		_lista.add_child(_linha(i, animais[i]))

	JanelaBase.limpar(_melhoria)
	var melhoria: Dictionary = _dados.get("melhoria", {})
	if melhoria.is_empty():
		_melhoria.add_child(Estilo.rotulo(Textos.t("estabulo.nivel_maximo"), 15, Estilo.VERDE_TEXTO, true))
	else:
		_melhoria.add_child(_cartao_da_melhoria(melhoria))

	_escovar.text = String(_dados.get("texto_do_escovar", Textos.t("estabulo.escovar_todos")))
	_escovar.disabled = not bool(_dados.get("pode_escovar", false))


func _linha(indice: int, animal: Dictionary) -> Control:
	var pronto := bool(animal.get("pronto", false))
	var caixa := Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.VERDE_CLARO if pronto else Color.WHITE, 16), 14.0, 8.0))
	caixa.name = "Animal_%d" % indice
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 12)
	caixa.add_child(linha)
	var coluna := VBoxContainer.new()
	coluna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coluna.add_theme_constant_override("separation", 2)
	linha.add_child(coluna)
	coluna.add_child(Estilo.rotulo(String(animal.get("nome", "")), 18, Estilo.MARROM_ESCURO, true))
	coluna.add_child(Estilo.rotulo(String(animal.get("situacao", "")), 14, Estilo.VERDE_TEXTO if pronto else Estilo.MARROM))
	var soltar_botao := Estilo.botao_de_texto(Textos.t("estabulo.soltar"), Estilo.CREME, Estilo.CREME_ESCURO, Estilo.MARROM_ESCURO)
	soltar_botao.name = "Soltar"
	soltar_botao.add_theme_font_size_override("font_size", 15)
	soltar_botao.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	soltar_botao.tooltip_text = Textos.t("estabulo.soltar_dica")
	soltar_botao.pressed.connect(func() -> void: pediu_soltar.emit(indice))
	linha.add_child(soltar_botao)
	return caixa


func _cartao_da_melhoria(melhoria: Dictionary) -> Control:
	var caixa := Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.CREME, 16), 14.0, 10.0))
	caixa.name = "CartaoDaMelhoria"
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 12)
	caixa.add_child(linha)
	var coluna := VBoxContainer.new()
	coluna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coluna.add_theme_constant_override("separation", 4)
	linha.add_child(coluna)
	coluna.add_child(Estilo.rotulo(Textos.t("estabulo.proximo_nivel", [int(melhoria.get("nivel", 2)), int(melhoria.get("vagas", 0))]), 17, Estilo.MARROM_ESCURO, true))
	var fichas := HFlowContainer.new()
	fichas.add_theme_constant_override("h_separation", 10)
	fichas.add_theme_constant_override("v_separation", 4)
	coluna.add_child(fichas)
	for item: Dictionary in melhoria.get("itens", []):
		var tem := int(item.get("tem", 0))
		var precisa := int(item.get("precisa", 0))
		var par := HBoxContainer.new()
		par.add_theme_constant_override("separation", 4)
		var ficha := Estilo.painel(Estilo.caixa_com_borda(Color.html(String(item.get("cor", "c98f4e"))), 6, Estilo.MARROM_ESCURO, 1))
		ficha.custom_minimum_size = Vector2(16.0, 16.0)
		ficha.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		par.add_child(ficha)
		par.add_child(Estilo.rotulo("%s %d/%d" % [String(item.get("nome", "")), mini(tem, precisa), precisa], 14,
				Estilo.VERDE_TEXTO if tem >= precisa else Estilo.CORAL_ESCURO))
		fichas.add_child(par)
	var motivo := String(melhoria.get("motivo", ""))
	if motivo != "":
		var aviso := Estilo.rotulo(motivo, 13, Estilo.CINZA)
		aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		coluna.add_child(aviso)
	var botao := Estilo.botao_de_texto(Textos.t("estabulo.melhorar", JanelaBase.numero(int(melhoria.get("moedas", 0)))), Estilo.SOL, Estilo.SOL_ESCURO, Estilo.MARROM_ESCURO)
	botao.name = "Melhorar"
	botao.add_theme_font_size_override("font_size", 15)
	botao.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	botao.icon = Estilo.icone("moeda")
	botao.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	botao.add_theme_constant_override("icon_max_width", 22)
	botao.disabled = not bool(melhoria.get("pode", false))
	botao.pressed.connect(func() -> void: pediu_melhorar.emit())
	linha.add_child(botao)
	return caixa
