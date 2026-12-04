class_name JanelaMissoes
extends Control
## Janela das missões: diárias, semanais, mensais, conquistas e a meta da
## semana com os amigos.
##
## Não conhece as regras: mostra o que a cena manda e avisa o resgate por sinal.

signal pediu_missao(periodo: String, id: String)
signal pediu_conquista(id: String)
signal pediu_meta
signal mudou_de_aba(aba: String)
signal fechou

const LARGURA := 820.0
const ALTURA := 600.0
const ABAS: Array[String] = ["diaria", "semanal", "mensal", "conquistas", "meta"]

## Por período: {"falta_s": segundos até virar, "lista": [{id, texto, progresso,
## alvo, moedas, xp, resgatada, completa}]}.
var _periodos: Dictionary = {}
## [{id, nome, texto, valor, alvo, marco, marcos, moedas, xp, completa, pode_resgatar}].
var _conquistas: Array = []
## {"estado": "ok" | "carregando" | "sem_conexao", "texto", "total", "alvo",
## "minha", "minimo", "participantes", "amigos", "moedas", "xp", "resgatada",
## "pode_resgatar", "falta_s"}.
var _meta: Dictionary = {"estado": "sem_conexao"}
var _aba := "diaria"

var _linha_de_abas: HBoxContainer
var _botoes_das_abas: Dictionary = {}
var _subtitulo: Label
var _lista: VBoxContainer


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE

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
	cabecalho.add_child(Estilo.imagem(Estilo.icone("estrela"), 46.0))
	var titulo := Estilo.rotulo(Textos.t("missoes.titulo"), 28, Estilo.MARROM_ESCURO, true)
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cabecalho.add_child(titulo)
	var fechar_botao := BotaoDeIcone.new("fechar", "", 46.0, 24.0)
	fechar_botao.tooltip_text = Textos.t("comum.fechar")
	fechar_botao.pressed.connect(fechar)
	cabecalho.add_child(fechar_botao)

	_linha_de_abas = HBoxContainer.new()
	_linha_de_abas.add_theme_constant_override("separation", 8)
	corpo.add_child(_linha_de_abas)
	for aba in ABAS:
		var botao := Button.new()
		botao.name = "Aba_" + aba
		botao.focus_mode = Control.FOCUS_NONE
		botao.custom_minimum_size = Vector2(120.0, 40.0)
		botao.add_theme_font_override("font", Estilo.fonte_forte())
		botao.add_theme_font_size_override("font_size", 16)
		botao.pressed.connect(mostrar_aba.bind(aba))
		_linha_de_abas.add_child(botao)
		_botoes_das_abas[aba] = botao

	_subtitulo = Estilo.rotulo("", 15, Estilo.CINZA)
	corpo.add_child(_subtitulo)

	var rolagem := ScrollContainer.new()
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	corpo.add_child(rolagem)
	_lista = VBoxContainer.new()
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_theme_constant_override("separation", 8)
	rolagem.add_child(_lista)


# --- O que a cena manda ---

func atualizar(periodos: Dictionary, conquistas: Array) -> void:
	_periodos = periodos
	_conquistas = conquistas
	if visible:
		_reconstruir()


func definir_meta(meta: Dictionary) -> void:
	_meta = meta
	if visible:
		_reconstruir()


func abrir() -> void:
	visible = true
	_reconstruir()


func fechar() -> void:
	if not visible:
		return
	visible = false
	fechou.emit()


func aberta() -> bool:
	return visible


func aba() -> String:
	return _aba


func mostrar_aba(nome: String) -> void:
	_aba = nome
	_reconstruir()
	mudou_de_aba.emit(nome)


## Mesmo efeito de tocar em Resgatar. Os testes usam isso.
func resgatar_missao(periodo: String, id: String) -> void:
	pediu_missao.emit(periodo, id)


func resgatar_conquista(id: String) -> void:
	pediu_conquista.emit(id)


func resgatar_meta() -> void:
	pediu_meta.emit()


## Quantas linhas a aba atual mostra. Para os testes.
func linhas() -> int:
	return _lista.get_child_count()


# --- Montagem ---

func _reconstruir() -> void:
	for aba in ABAS:
		var botao: Button = _botoes_das_abas[aba]
		var prontas := _prontas_da_aba(aba)
		botao.text = Textos.t("missoes.aba_" + aba) + (" (%d)" % prontas if prontas > 0 else "")
		var ativa := aba == _aba
		var cor := Estilo.VERDE if ativa else Estilo.CREME_ESCURO
		var cor_do_texto := Color.WHITE if ativa else Estilo.MARROM
		for estado: String in ["normal", "hover", "pressed"]:
			botao.add_theme_stylebox_override(estado, Estilo.com_margem(Estilo.caixa(cor, 14), 12.0, 4.0))
		for estado: String in ["font_color", "font_hover_color", "font_pressed_color"]:
			botao.add_theme_color_override(estado, cor_do_texto)
	for filho in _lista.get_children():
		_lista.remove_child(filho)
		filho.queue_free()
	match _aba:
		"conquistas":
			_subtitulo.text = Textos.t("missoes.sub_conquistas")
			for item: Dictionary in _conquistas:
				_lista.add_child(_linha_da_conquista(item))
		"meta":
			_montar_meta()
		_:
			var periodo: Dictionary = _periodos.get(_aba, {})
			_subtitulo.text = Textos.t("missoes.renova_em", _tempo_por_extenso(float(periodo.get("falta_s", 0.0))))
			var lista: Array = periodo.get("lista", [])
			if lista.is_empty():
				_lista.add_child(_aviso(Textos.t("missoes.vazio")))
			for item: Dictionary in lista:
				_lista.add_child(_linha_da_missao(_aba, item))


func _prontas_da_aba(aba: String) -> int:
	var total := 0
	match aba:
		"conquistas":
			for item: Dictionary in _conquistas:
				if bool(item.get("pode_resgatar", false)):
					total += 1
		"meta":
			if bool(_meta.get("pode_resgatar", false)):
				total = 1
		_:
			var periodo: Dictionary = _periodos.get(aba, {})
			for item: Dictionary in periodo.get("lista", []):
				if bool(item.get("completa", false)) and not bool(item.get("resgatada", false)):
					total += 1
	return total


func _linha_da_missao(periodo: String, item: Dictionary) -> Control:
	var resgatada := bool(item.get("resgatada", false))
	var completa := bool(item.get("completa", false))
	var botao := _botao_de_resgate(resgatada, completa)
	botao.name = "Resgatar_" + String(item.get("id", ""))
	botao.pressed.connect(resgatar_missao.bind(periodo, String(item.get("id", ""))))
	return _linha(
		String(item.get("texto", "")), "", int(item.get("progresso", 0)), int(item.get("alvo", 1)),
		int(item.get("moedas", 0)), int(item.get("xp", 0)), botao, resgatada
	)


func _linha_da_conquista(item: Dictionary) -> Control:
	var completa := bool(item.get("completa", false))
	var botao := _botao_de_resgate(completa, bool(item.get("pode_resgatar", false)))
	botao.name = "Resgatar_" + String(item.get("id", ""))
	botao.pressed.connect(resgatar_conquista.bind(String(item.get("id", ""))))
	var detalhe := Textos.t("missoes.conquista_completa") if completa else String(item.get("texto", ""))
	var titulo := Textos.t("missoes.conquista_titulo", [String(item.get("nome", "")), int(item.get("marco", 0)), int(item.get("marcos", 0))])
	var alvo := int(item.get("alvo", 0))
	return _linha(
		titulo, detalhe, mini(int(item.get("valor", 0)), alvo) if not completa else 1, alvo if not completa else 1,
		int(item.get("moedas", 0)), int(item.get("xp", 0)), botao, completa
	)


func _botao_de_resgate(feito: bool, pronto: bool) -> Button:
	var botao := Estilo.botao_de_texto("", Estilo.VERDE, Estilo.VERDE_ESCURO, Color.WHITE)
	botao.custom_minimum_size = Vector2(150.0, 44.0)
	botao.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if feito:
		botao.text = Textos.t("missoes.resgatada")
		botao.disabled = true
	elif pronto:
		botao.text = Textos.t("missoes.resgatar")
	else:
		botao.text = Textos.t("missoes.em_andamento")
		botao.disabled = true
	return botao


func _linha(titulo: String, detalhe: String, progresso: int, alvo: int, moedas: int, xp: int, botao: Button, apagada: bool) -> Control:
	var caixa := Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.PALHA if not apagada else Estilo.CREME_ESCURO, 14), 16.0, 10.0))
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 14)
	caixa.add_child(linha)
	var textos := VBoxContainer.new()
	textos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	textos.add_theme_constant_override("separation", 4)
	linha.add_child(textos)
	textos.add_child(Estilo.rotulo(titulo, 18, Estilo.MARROM_ESCURO, true))
	if detalhe != "":
		textos.add_child(Estilo.rotulo(detalhe, 14, Estilo.CINZA))
	var andamento := HBoxContainer.new()
	andamento.add_theme_constant_override("separation", 10)
	textos.add_child(andamento)
	var barra := ProgressBar.new()
	barra.show_percentage = false
	barra.custom_minimum_size = Vector2(0.0, 12.0)
	barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barra.max_value = maxi(1, alvo)
	barra.value = progresso
	barra.add_theme_stylebox_override("background", Estilo.caixa(Estilo.CREME_ESCURO if not apagada else Estilo.AREIA, 6))
	barra.add_theme_stylebox_override("fill", Estilo.caixa(Estilo.VERDE, 6))
	andamento.add_child(barra)
	andamento.add_child(Estilo.rotulo("%d / %d" % [progresso, maxi(1, alvo)], 14, Estilo.MARROM, true))

	var premio := VBoxContainer.new()
	premio.alignment = BoxContainer.ALIGNMENT_CENTER
	premio.add_theme_constant_override("separation", 0)
	linha.add_child(premio)
	if moedas > 0:
		var linha_de_moedas := HBoxContainer.new()
		linha_de_moedas.add_theme_constant_override("separation", 4)
		premio.add_child(linha_de_moedas)
		linha_de_moedas.add_child(Estilo.imagem(Estilo.icone("moeda"), 20.0))
		linha_de_moedas.add_child(Estilo.rotulo("+%d" % moedas, 16, Estilo.MARROM, true))
	if xp > 0:
		var linha_de_xp := HBoxContainer.new()
		linha_de_xp.add_theme_constant_override("separation", 4)
		premio.add_child(linha_de_xp)
		linha_de_xp.add_child(Estilo.imagem(Estilo.icone("estrela"), 20.0))
		linha_de_xp.add_child(Estilo.rotulo(Textos.t("missoes.xp", xp), 16, Estilo.MARROM, true))
	linha.add_child(botao)
	return caixa


func _montar_meta() -> void:
	var estado := String(_meta.get("estado", "sem_conexao"))
	if estado != "ok":
		_subtitulo.text = Textos.t("missoes.sub_meta")
		_lista.add_child(_aviso(Textos.t("missoes.meta_carregando") if estado == "carregando" else Textos.t("missoes.meta_sem_conexao")))
		return
	_subtitulo.text = Textos.t("missoes.renova_em", _tempo_por_extenso(float(_meta.get("falta_s", 0.0))))
	var resgatada := bool(_meta.get("resgatada", false))
	var botao := _botao_de_resgate(resgatada, bool(_meta.get("pode_resgatar", false)))
	botao.name = "Resgatar_meta"
	botao.pressed.connect(resgatar_meta)
	var total := int(_meta.get("total", 0))
	var alvo := int(_meta.get("alvo", 1))
	var detalhe := Textos.t("missoes.meta_detalhe", [int(_meta.get("participantes", 1)), int(_meta.get("minha", 0)), int(_meta.get("minimo", 0))])
	_lista.add_child(_linha(
		String(_meta.get("texto", "")), detalhe, mini(total, alvo), alvo,
		int(_meta.get("moedas", 0)), int(_meta.get("xp", 0)), botao, resgatada
	))
	var amigos: Array = _meta.get("amigos", [])
	if amigos.is_empty():
		_lista.add_child(_aviso(Textos.t("missoes.meta_sem_amigos")))
		return
	_lista.add_child(Estilo.rotulo(Textos.t("missoes.meta_quem_ajudou"), 16, Estilo.MARROM, true))
	_lista.add_child(_linha_do_amigo(Textos.t("missoes.meta_voce"), int(_meta.get("minha", 0))))
	for amigo: Variant in amigos:
		if typeof(amigo) == TYPE_DICTIONARY:
			var apelido := String(amigo.get("apelido", ""))
			_lista.add_child(_linha_do_amigo(apelido if apelido != "" else Textos.t("missoes.meta_sem_apelido"), int(amigo.get("unidades", 0))))


func _linha_do_amigo(nome: String, unidades: int) -> Control:
	var caixa := Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.PALHA, 12), 14.0, 6.0))
	var linha := HBoxContainer.new()
	caixa.add_child(linha)
	var rotulo := Estilo.rotulo(nome, 16, Estilo.MARROM_ESCURO)
	rotulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha.add_child(rotulo)
	linha.add_child(Estilo.rotulo(Textos.t("missoes.meta_unidades", unidades), 16, Estilo.MARROM, true))
	return caixa


func _aviso(texto: String) -> Label:
	var aviso := Estilo.rotulo(texto, 17, Estilo.CINZA)
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aviso.custom_minimum_size.y = 120.0
	return aviso


func _tempo_por_extenso(segundos: float) -> String:
	if segundos < 3600.0:
		return Textos.t("formas.minutos_curto", maxi(1, ceili(segundos / 60.0)))
	if segundos < 86400.0 * 2.0:
		return Textos.t("formas.horas", ceili(segundos / 3600.0))
	return Textos.t("formas.dias", ceili(segundos / 86400.0))


func _ao_tocar_no_veu(evento: InputEvent) -> void:
	var botao := evento as InputEventMouseButton
	if botao != null and botao.pressed and botao.button_index == MOUSE_BUTTON_LEFT:
		fechar()
