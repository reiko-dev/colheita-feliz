class_name JanelaCaixaDePresentes
extends Control
## "Chegaram presentes!": aparece sozinha quando o jogador entra e há presentes
## esperando. Lista quem mandou e o quê; cada linha tem Retribuir, e embaixo
## vêm "Depois" e "Receber tudo" (que também retribui quem ainda pode
## receber hoje).
##
## Não fala com o servidor: mostra o que a cena manda e avisa por sinais.

## Receber todos os presentes e retribuir os amigos de `retribuir`
## ([{jogador, material}]).
signal pediu_receber_tudo(retribuir: Array)
signal pediu_retribuir(jogador: String, material: String)
signal fechou

const LARGURA := 700.0
const ALTURA := 520.0
const LARGURA_DA_PLACA := 400.0

var _dados: Dictionary = {}
## Amigos já retribuídos por esta janela (o botão vira "Retribuído hoje").
var _retribuidos: Dictionary = {}

var _titulo: Label
var _lista: VBoxContainer
var _receber_tudo: Button


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var veu := ColorRect.new()
	veu.name = "Veu"
	veu.color = Tokens.VEU
	veu.mouse_filter = Control.MOUSE_FILTER_STOP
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

	var painel := Pecas.painel(MaterialDeUI.painel().com_margens(22.0, 50.0, 22.0, 18.0))
	painel.name = "Painel"
	painel.mouse_filter = Control.MOUSE_FILTER_STOP
	moldura.add_child(painel)
	painel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var corpo := VBoxContainer.new()
	corpo.add_theme_constant_override("separation", 12)
	painel.add_child(corpo)

	var topo := HBoxContainer.new()
	topo.add_theme_constant_override("separation", 14)
	corpo.add_child(topo)
	topo.add_child(Pecas.imagem(Tokens.icone_3d("gift_open"), 70.0))
	var textos := VBoxContainer.new()
	textos.add_theme_constant_override("separation", 0)
	textos.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	topo.add_child(textos)
	_titulo = Pecas.rotulo("", 24)
	textos.add_child(_titulo)
	textos.add_child(Pecas.rotulo(Textos.t("amigos.caixa_sub"), Tokens.LETRA_CORPO, Tokens.TEXTO_FRACO_NO_CLARO, Tokens.PESO_SEMI))

	var quadro := Pecas.painel(MaterialDeUI.rebaixo(20.0, Color("ead3b1")).com_margens(12.0, 10.0, 12.0, 10.0))
	quadro.size_flags_vertical = Control.SIZE_EXPAND_FILL
	corpo.add_child(quadro)
	var rolagem := ScrollContainer.new()
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	quadro.add_child(rolagem)
	_lista = VBoxContainer.new()
	_lista.name = "Lista"
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_theme_constant_override("separation", 8)
	rolagem.add_child(_lista)

	var rodape := HBoxContainer.new()
	rodape.add_theme_constant_override("separation", 12)
	corpo.add_child(rodape)
	var depois := Pecas.botao_secundario(Textos.t("amigos.caixa_depois"))
	depois.name = "Depois"
	depois.pressed.connect(fechar)
	rodape.add_child(depois)
	_receber_tudo = Pecas.botao_de_acao(Textos.t("amigos.caixa_receber_tudo"), true)
	_receber_tudo.name = "ReceberTudo"
	_receber_tudo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_receber_tudo.icon = Tokens.icone_3d("gift_open")
	_receber_tudo.add_theme_constant_override("icon_max_width", 40)
	_receber_tudo.pressed.connect(receber_tudo)
	rodape.add_child(_receber_tudo)

	var enfeites := Control.new()
	enfeites.mouse_filter = Control.MOUSE_FILTER_IGNORE
	moldura.add_child(enfeites)
	enfeites.anchor_left = 0.5
	enfeites.anchor_right = 0.5
	if ResourceLoader.exists("res://assets/ui/feirinha/leaf_cluster.png"):
		var maco := load("res://assets/ui/feirinha/leaf_cluster.png") as Texture2D
		for lado: float in [-1.0, 1.0]:
			var figura := Pecas.imagem(maco, 0.0)
			figura.flip_h = lado > 0.0
			enfeites.add_child(figura)
			figura.position = Vector2(-LARGURA_DA_PLACA * 0.5 - 40.0 if lado < 0.0 else LARGURA_DA_PLACA * 0.5 - 24.0, -32.0)
			figura.size = Vector2(64.0, 64.0)
	var placa := PlacaDeTitulo.new(Textos.t("amigos.caixa_titulo"), false, LARGURA_DA_PLACA)
	placa.custom_minimum_size.y = 72.0
	enfeites.add_child(placa)
	placa.position = Vector2(-LARGURA_DA_PLACA * 0.5, -36.0)
	placa.size = Vector2(LARGURA_DA_PLACA, 72.0)


## `dados`: "presentes" (como na Vizinhança, com de: {id, apelido}),
## "amigos" ({id, presente_enviado_hoje}) e "agora".
func mostrar(dados: Dictionary) -> void:
	_dados = dados
	_retribuidos.clear()
	visible = true
	_reconstruir()


## Atualiza sem reabrir (a lista de amigos chegou depois, por exemplo).
func atualizar(dados: Dictionary) -> void:
	_dados = dados
	if visible:
		_reconstruir()


func fechar() -> void:
	if not visible:
		return
	visible = false
	fechou.emit()


func aberta() -> bool:
	return visible


## Quem ainda pode ser retribuído: amigos que mandaram e não ganharam hoje.
func a_retribuir() -> Array:
	var lista: Array = []
	var vistos: Dictionary = {}
	for presente: Dictionary in _dados.get("presentes", []):
		var jogador := _de(presente)
		if jogador == "" or vistos.has(jogador) or not _pode_retribuir(jogador):
			continue
		vistos[jogador] = true
		lista.append({"jogador": jogador, "material": String(presente.get("material", ""))})
	return lista


func receber_tudo() -> void:
	var lista := a_retribuir()
	visible = false
	pediu_receber_tudo.emit(lista)
	fechou.emit()


func retribuir(jogador: String, material: String) -> void:
	if not _pode_retribuir(jogador):
		return
	_retribuidos[jogador] = true
	pediu_retribuir.emit(jogador, material)
	_reconstruir()


func _pode_retribuir(jogador: String) -> bool:
	if _retribuidos.has(jogador):
		return false
	for amigo: Dictionary in _dados.get("amigos", []):
		if String(amigo.get("id", "")) == jogador:
			return not bool(amigo.get("presente_enviado_hoje", false))
	return false


func _reconstruir() -> void:
	JanelaBase.limpar(_lista)
	var presentes: Array = _dados.get("presentes", [])
	var quem: Dictionary = {}
	for presente: Dictionary in presentes:
		quem[_de(presente)] = true
	_titulo.text = Textos.t("amigos.caixa_lembrou") if quem.size() <= 1 else Textos.t("amigos.caixa_lembraram", quem.size())
	for presente: Dictionary in presentes:
		_lista.add_child(_linha(presente))
	var quantos := a_retribuir().size()
	_receber_tudo.text = Textos.t("amigos.caixa_receber_e_retribuir", quantos) if quantos > 0 else Textos.t("amigos.caixa_receber_tudo")


func _linha(presente: Dictionary) -> Control:
	var de: Dictionary = presente.get("de", {}) if typeof(presente.get("de")) == TYPE_DICTIONARY else {}
	var jogador := String(de.get("id", ""))
	var painel := Pecas.painel(MaterialDeUI.card().com_margens(10.0, 6.0, 12.0, 6.0))
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 12)
	painel.add_child(linha)
	linha.add_child(JanelaAmigos.retrato(jogador, 50.0))
	var nomes := VBoxContainer.new()
	nomes.add_theme_constant_override("separation", -2)
	nomes.custom_minimum_size.x = 140.0
	nomes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(nomes)
	var apelido := String(de.get("apelido", ""))
	var nome := Pecas.rotulo(apelido if apelido != "" else Textos.t("amigos.sem_apelido"), 19)
	nome.clip_text = true
	nome.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nomes.add_child(nome)
	nomes.add_child(Pecas.rotulo(JanelaAmigos.texto_de_quando(float(presente.get("enviado_em", 0.0)), float(_dados.get("agora", Time.get_unix_time_from_system()))), Tokens.LETRA_LEGENDA, Tokens.TEXTO_FRACO_NO_CLARO, Tokens.PESO_SEMI))
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 6)
	chips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(chips)
	if int(presente.get("quantidade", 0)) > 0:
		chips.add_child(JanelaAmigos.chip(JanelaAmigos.icone_da_cultura(String(presente.get("cultura", ""))), str(int(presente.get("quantidade", 0)))))
	if int(presente.get("material_quantidade", 0)) > 0:
		chips.add_child(JanelaAmigos.chip(JanelaAmigos.icone_do_material(String(presente.get("material", ""))), str(int(presente.get("material_quantidade", 0)))))
	if _pode_retribuir(jogador):
		var botao := Pecas.botao_de_acao(Textos.t("amigos.retribuir"))
		botao.name = "Retribuir"
		botao.custom_minimum_size.y = 42.0
		botao.add_theme_font_size_override("font_size", 18)
		botao.icon = Tokens.icone_3d("gift_box")
		botao.add_theme_constant_override("icon_max_width", 28)
		botao.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var material := String(presente.get("material", ""))
		botao.pressed.connect(func() -> void: retribuir(jogador, material))
		linha.add_child(botao)
	elif jogador != "":
		var feito := HBoxContainer.new()
		feito.add_theme_constant_override("separation", 6)
		feito.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		feito.add_child(Pecas.imagem(Tokens.icone_3d("heart_badge"), 24.0))
		feito.add_child(Pecas.rotulo(Textos.t("amigos.retribuido_hoje"), Tokens.LETRA_CORPO, Tokens.SUCESSO))
		linha.add_child(feito)
	return painel


func _de(presente: Dictionary) -> String:
	var de: Variant = presente.get("de", {})
	return String((de as Dictionary).get("id", "")) if typeof(de) == TYPE_DICTIONARY else ""
