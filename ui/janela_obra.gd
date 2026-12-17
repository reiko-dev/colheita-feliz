class_name JanelaObra
extends JanelaBase
## Painel de uma obra em andamento: a etapa, o que já foi entregue, o que
## falta, como conseguir cada material e o botão de entregar.
##
## A janela não conhece as regras: mostra o que a cena manda em `definir` e
## avisa por sinal o que o jogador pediu.

## O jogador quer entregar o que tem dos materiais da etapa.
signal pediu_soltar(indice: int)
signal pediu_entregar
## O jogador quer comprar `quantidade` do material na Feirinha.
signal pediu_comprar(material: String, quantidade: int)
## O jogador quer pedir o material aos amigos (um pedido por material por dia).
signal pediu_aos_amigos(material: String)

## {"nome", "etapa" (0 é a primeira), "etapas", "nome_da_etapa",
##  "proximas": [nomes das etapas seguintes], "beneficio",
##  "itens": [{"id", "nome", "cor", "precisa", "entregue", "falta", "tem",
##             "preco", "comprar" (quantas faltam comprar), "pode_comprar",
##             "como_obter", "pode_pedir", "ja_pediu"}],
##  "pode_entregar", "texto_do_botao"}
var _dados: Dictionary = {}

var _subtitulo: Label
var _passos: HBoxContainer
var _lista: VBoxContainer
var _rodape: Label
var _entregar: Button
var colonial := preload("res://ui/projeto_colonial.gd").new()


func _init() -> void:
	super._init("pa", "", 720.0, 560.0)
	name = "Obra"
	_subtitulo = Estilo.rotulo("", 19, Estilo.MARROM, true)
	_subtitulo.name = "Etapa"
	_corpo.add_child(_subtitulo)
	_passos = HBoxContainer.new()
	_passos.name = "Passos"
	_passos.add_theme_constant_override("separation", 6)
	_corpo.add_child(_passos)
	_lista = JanelaBase.lista_com_rolagem(_corpo)
	_rodape = Estilo.rotulo("", 14, Estilo.CINZA)
	_rodape.name = "Beneficio"
	_rodape.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_corpo.add_child(_rodape)
	_entregar = Estilo.botao_de_texto("", Estilo.VERDE, Estilo.VERDE_ESCURO, Color.WHITE)
	_entregar.name = "Entregar"
	_entregar.custom_minimum_size.y = 52.0
	_entregar.pressed.connect(func() -> void: pediu_entregar.emit())
	_corpo.add_child(_entregar)
	add_child(colonial)
	colonial.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	colonial.hide()
	colonial.sair.connect(fechar)
	colonial.entregar.connect(entregar)
	colonial.pedir.connect(pedir_aos_amigos)
	colonial.comprar.connect(pediu_comprar.emit)
	colonial.soltar.connect(pediu_soltar.emit)
	fechou.connect(colonial.reiniciar)


func definir(dados: Dictionary) -> void:
	_dados = dados
	colonial.visible = dados.get("colonial", false)
	_corpo.get_parent().get_parent().visible = not colonial.visible
	if colonial.visible:
		_entregar.disabled = not dados.pode_entregar
		_entregar.text = dados.texto_do_botao
		_subtitulo.text = dados.nome_da_etapa
		colonial.definir(dados)
	else:
		_reconstruir()


# --- O que os testes leem ---

## Mesmo efeito de tocar em "Pedir aos amigos" no material.
func pedir_aos_amigos(material: String) -> void:
	for item: Dictionary in _dados.get("itens", []):
		if String(item.get("id", "")) == material and bool(item.get("pode_pedir", false)) and not bool(item.get("ja_pediu", false)):
			pediu_aos_amigos.emit(material)


func pode_pedir(material: String) -> bool:
	for item: Dictionary in _dados.get("itens", []):
		if String(item.get("id", "")) == material:
			return bool(item.get("pode_pedir", false)) and not bool(item.get("ja_pediu", false))
	return false

func texto_da_etapa() -> String:
	return _subtitulo.text


func pode_entregar() -> bool:
	return not _entregar.disabled


func texto_do_botao() -> String:
	return _entregar.text


## "4 / 10" do material, ou '' se a etapa não pede esse material.
func progresso_de(material: String) -> String:
	for item: Dictionary in _dados.get("itens", []):
		if String(item.get("id", "")) == material:
			return "%d / %d" % [int(item.get("entregue", 0)), int(item.get("precisa", 0))]
	return ""


func texto_de_como_obter(material: String) -> String:
	for item: Dictionary in _dados.get("itens", []):
		if String(item.get("id", "")) == material:
			return String(item.get("como_obter", ""))
	return ""


## Mesmo efeito de tocar em Entregar.
func entregar() -> void:
	if not _entregar.disabled:
		pediu_entregar.emit()


## Mesmo efeito de tocar em Comprar na linha do material.
func comprar(material: String) -> void:
	for item: Dictionary in _dados.get("itens", []):
		if String(item.get("id", "")) == material and int(item.get("comprar", 0)) > 0 and bool(item.get("pode_comprar", false)):
			pediu_comprar.emit(material, int(item["comprar"]))


# --- Montagem ---

func _reconstruir() -> void:
	_titulo.text = Textos.t("obra.titulo", String(_dados.get("nome", "")))
	var etapa := int(_dados.get("etapa", 0))
	var etapas := maxi(1, int(_dados.get("etapas", 1)))
	_subtitulo.text = Textos.t("obra.etapa", [etapa + 1, etapas, String(_dados.get("nome_da_etapa", ""))])

	JanelaBase.limpar(_passos)
	var nomes: Array = _dados.get("nomes_das_etapas", [])
	for i in etapas:
		var feita := i < etapa
		var atual := i == etapa
		var cor := Estilo.VERDE if feita else (Estilo.SOL if atual else Estilo.CREME_ESCURO)
		var pilula := Estilo.painel(Estilo.com_margem(Estilo.caixa(cor, 12), 10.0, 3.0))
		pilula.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var texto := "%d. %s" % [i + 1, String(nomes[i]) if i < nomes.size() else ""]
		var rotulo := Estilo.rotulo(texto, 13, Color.WHITE if feita else Estilo.MARROM_ESCURO, atual or feita)
		rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rotulo.clip_text = true
		pilula.add_child(rotulo)
		_passos.add_child(pilula)

	JanelaBase.limpar(_lista)
	for item: Dictionary in _dados.get("itens", []):
		_lista.add_child(_linha(item))

	_rodape.text = Textos.t("obra.beneficio", String(_dados.get("beneficio", "")))
	_rodape.visible = String(_dados.get("beneficio", "")) != ""
	_entregar.text = String(_dados.get("texto_do_botao", Textos.t("obra.entregar")))
	_entregar.disabled = not bool(_dados.get("pode_entregar", false))


func _linha(item: Dictionary) -> Control:
	var id := String(item.get("id", ""))
	var precisa := int(item.get("precisa", 0))
	var entregue := int(item.get("entregue", 0))
	var falta := int(item.get("falta", 0))
	var completo := falta <= 0

	var caixa := Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.VERDE_CLARO if completo else Color.WHITE, 16), 14.0, 10.0))
	caixa.name = "Material_" + id
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 12)
	caixa.add_child(linha)

	# O ícone do material; sem ícone, a cor dele.
	var nome_do_icone := String(JanelaAmigos.ICONES_DOS_MATERIAIS.get(id, ""))
	var icone := Tokens.icone_3d(nome_do_icone) if nome_do_icone != "" else null
	if icone != null:
		var figura := Pecas.imagem(icone, 52.0)
		figura.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		linha.add_child(figura)
	else:
		var ficha := Estilo.painel(Estilo.caixa_com_borda(Color.html(String(item.get("cor", "c98f4e"))), 12, Estilo.MARROM_ESCURO, 2))
		ficha.custom_minimum_size = Vector2(40.0, 40.0)
		ficha.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		linha.add_child(ficha)

	var coluna := VBoxContainer.new()
	coluna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coluna.add_theme_constant_override("separation", 2)
	linha.add_child(coluna)
	var topo := HBoxContainer.new()
	topo.add_theme_constant_override("separation", 10)
	coluna.add_child(topo)
	var nome := Estilo.rotulo(String(item.get("nome", id)), 18, Estilo.MARROM_ESCURO, true)
	nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topo.add_child(nome)
	var contagem := Estilo.rotulo(Textos.t("obra.entregues", [entregue, precisa]), 17, Estilo.VERDE_TEXTO if completo else Estilo.MARROM, true)
	contagem.name = "Contagem"
	topo.add_child(contagem)

	var barra := ProgressBar.new()
	barra.show_percentage = false
	barra.custom_minimum_size.y = 10.0
	barra.max_value = maxi(1, precisa)
	barra.value = entregue
	barra.add_theme_stylebox_override("background", Estilo.caixa(Estilo.CREME_ESCURO, 5))
	barra.add_theme_stylebox_override("fill", Estilo.caixa(Estilo.VERDE, 5))
	coluna.add_child(barra)

	var situacao := Textos.t("obra.completo") if completo else Textos.t("obra.falta_e_tem", [falta, int(item.get("tem", 0))])
	coluna.add_child(Estilo.rotulo(situacao, 14, Estilo.VERDE_TEXTO if completo else Estilo.MARROM))
	if not completo:
		var como := Estilo.rotulo(String(item.get("como_obter", "")), 13, Estilo.CINZA)
		como.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		coluna.add_child(como)

	var comprar_quantas := int(item.get("comprar", 0))
	if not completo and comprar_quantas > 0 and (bool(item.get("pode_pedir", false)) or bool(item.get("ja_pediu", false))):
		# Verde com a mãozinha; depois de pedir, "Pedido feito" apagado.
		var ja_pediu := bool(item.get("ja_pediu", false))
		var pedir := Pecas.botao_secundario(Textos.t("obra.pedido_feito")) if ja_pediu else Pecas.botao_de_acao(Textos.t("obra.pedir"))
		pedir.name = "Pedir"
		pedir.custom_minimum_size.y = 42.0
		pedir.add_theme_font_size_override("font_size", 16)
		pedir.icon = Tokens.icone_3d("heart_badge" if ja_pediu else "ask_hand")
		pedir.add_theme_constant_override("icon_max_width", 26)
		pedir.focus_mode = Control.FOCUS_NONE
		pedir.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pedir.disabled = ja_pediu
		pedir.tooltip_text = Textos.t("obra.pedido_feito_dica" if pedir.disabled else "obra.pedir_dica")
		pedir.pressed.connect(func() -> void: pediu_aos_amigos.emit(id))
		linha.add_child(pedir)
	if not completo and comprar_quantas > 0:
		var em_gemas := bool(item.get("gemas", false))
		var comprar_botao := Estilo.botao_de_texto(
			Textos.t("obra.completar" if em_gemas else "obra.comprar", [comprar_quantas, comprar_quantas * int(item.get("preco", 0))]), Estilo.SOL, Estilo.SOL_ESCURO, Estilo.MARROM_ESCURO)
		comprar_botao.name = "Comprar"
		comprar_botao.add_theme_font_size_override("font_size", 15)
		comprar_botao.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var gema := Tokens.icone_3d("currency_gem") if em_gemas else null
		comprar_botao.icon = gema if gema != null else Estilo.icone("moeda")
		comprar_botao.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		comprar_botao.add_theme_constant_override("icon_max_width", 22)
		comprar_botao.disabled = not bool(item.get("pode_comprar", false))
		if comprar_botao.disabled:
			comprar_botao.tooltip_text = Textos.t("obra.sem_gemas_para_completar" if em_gemas else "obra.sem_moedas_para_comprar")
		comprar_botao.pressed.connect(func() -> void: pediu_comprar.emit(id, comprar_quantas))
		linha.add_child(comprar_botao)
	return caixa
