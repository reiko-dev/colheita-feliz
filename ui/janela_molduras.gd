class_name JanelaMolduras
extends JanelaBase
## Coleção de molduras do perfil: à esquerda, os cards de todas as molduras
## (as que o jogador não tem ficam apagadas, com cadeado e o jeito de ganhar);
## à direita, a prévia do perfil com a moldura tocada e o botão de usar.
##
## A janela não sabe quem tem o quê: a cena manda `definir()` com as molduras
## do jogador e a equipada, e ouve `escolheu` para trocar.

signal escolheu(id: String)

## Ordem dos cards. Toda moldura daqui precisa estar em PerfilDoJogador.MOLDURAS.
const CATALOGO: Array[String] = ["iniciante", "colheita", "natal", "lenda"]

var _tem: Array = ["iniciante"]
var _equipada := "iniciante"
var _tocada := "iniciante"
var _nome := ""
var _nivel := 1
var _xp := 0
var _xp_para_subir := 1

var _grade: GridContainer
var _contagem: Label
var _previa_lugar: CenterContainer
var _previa: PerfilDoJogador
var _nome_da_tocada: Label
var _como_ganha: Label
var _botao_usar: Button
var _selo_em_uso: PanelContainer


func _init() -> void:
	super._init("coroa", Textos.t("molduras.titulo"), 900.0, 560.0)
	name = "Molduras"
	_contagem = Estilo.rotulo("", 16, Estilo.CINZA, true)
	_contagem.name = "Contagem"
	_cabecalho.add_child(_contagem)
	_cabecalho.move_child(_contagem, _cabecalho.get_child_count() - 2)

	var subtitulo := Estilo.rotulo(Textos.t("molduras.subtitulo"), 15, Estilo.MARROM)
	subtitulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_corpo.add_child(subtitulo)

	var colunas := HBoxContainer.new()
	colunas.add_theme_constant_override("separation", 18)
	colunas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_corpo.add_child(colunas)

	_grade = GridContainer.new()
	_grade.name = "Grade"
	_grade.columns = 2
	_grade.add_theme_constant_override("h_separation", 12)
	_grade.add_theme_constant_override("v_separation", 12)
	colunas.add_child(_grade)

	# Prévia: o perfil inteiro, como fica no alto da tela.
	var lado_direito := Pecas.painel(MaterialDeUI.rebaixo(18.0).com_margens(18.0, 16.0, 18.0, 16.0))
	lado_direito.name = "Previa"
	lado_direito.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	colunas.add_child(lado_direito)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 10)
	lado_direito.add_child(coluna)
	_previa_lugar = CenterContainer.new()
	_previa_lugar.custom_minimum_size = Vector2(0.0, 190.0)
	coluna.add_child(_previa_lugar)
	_nome_da_tocada = Estilo.rotulo("", 24, Estilo.MARROM_ESCURO, true)
	_nome_da_tocada.name = "NomeDaMoldura"
	_nome_da_tocada.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(_nome_da_tocada)
	_como_ganha = Estilo.rotulo("", 16, Estilo.MARROM)
	_como_ganha.name = "ComoGanha"
	_como_ganha.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_como_ganha.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coluna.add_child(_como_ganha)
	var espaco := Control.new()
	espaco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	coluna.add_child(espaco)
	var rodape := CenterContainer.new()
	coluna.add_child(rodape)
	var pilha := VBoxContainer.new()
	rodape.add_child(pilha)
	_botao_usar = Pecas.botao_de_acao(Textos.t("molduras.usar"), true)
	_botao_usar.name = "Usar"
	_botao_usar.pressed.connect(func() -> void: usar(_tocada))
	pilha.add_child(_botao_usar)
	_selo_em_uso = Pecas.painel(MaterialDeUI.selo().com_margens(18.0, 8.0, 18.0, 8.0))
	_selo_em_uso.name = "EmUso"
	_selo_em_uso.add_child(Pecas.rotulo_no_escuro(Textos.t("molduras.em_uso"), 17))
	pilha.add_child(_selo_em_uso)


## `dados`: {"tem": ["iniciante", ...], "equipada": "iniciante", "nome",
## "nivel", "xp", "xp_para_subir"}.
func definir(dados: Dictionary) -> void:
	_tem = (dados.get("tem", ["iniciante"]) as Array).duplicate()
	if not "iniciante" in _tem:
		_tem.push_front("iniciante")
	_equipada = String(dados.get("equipada", "iniciante"))
	if not _equipada in _tem:
		_equipada = "iniciante"
	_tocada = _equipada
	_nome = String(dados.get("nome", Textos.t("hud.fazendeiro")))
	_nivel = int(dados.get("nivel", 1))
	_xp = int(dados.get("xp", 0))
	_xp_para_subir = int(dados.get("xp_para_subir", 1))
	if visible:
		_reconstruir()


func abrir() -> void:
	super.abrir()
	_tocada = _equipada
	_reconstruir()


## Mostra a moldura na prévia, sem equipar. Os testes usam isso.
func tocar(id: String) -> void:
	if not id in CATALOGO:
		return
	_tocada = id
	_reconstruir()


## Equipa, se o jogador tem a moldura.
func usar(id: String) -> void:
	if not id in _tem or id == _equipada:
		return
	_equipada = id
	_reconstruir()
	escolheu.emit(id)


func equipada() -> String:
	return _equipada


func tocada() -> String:
	return _tocada


func tem(id: String) -> bool:
	return id in _tem


func _reconstruir() -> void:
	var quantas := 0
	for id in CATALOGO:
		if id in _tem:
			quantas += 1
	_contagem.text = Textos.t("molduras.tem") % [quantas, CATALOGO.size()]

	JanelaBase.limpar(_grade)
	for id in CATALOGO:
		_grade.add_child(_card(id))

	_previa = PerfilDoJogador.new()
	_previa.name = "Perfil"
	_previa.usar_moldura(_tocada)
	_previa.mostrar_nome(_nome, false)
	_previa.mostrar_nivel(_nivel, _xp, _xp_para_subir)
	_previa.scale = Vector2(1.2, 1.2)
	# O CenterContainer centra pelo tamanho mínimo; a escala cresce para a
	# direita e para baixo, então o lugar reserva o tamanho já escalado.
	var embrulho := Control.new()
	embrulho.custom_minimum_size = _previa.custom_minimum_size * 1.2
	embrulho.mouse_filter = Control.MOUSE_FILTER_IGNORE
	embrulho.add_child(_previa)
	for filho in _previa_lugar.get_children():
		_previa_lugar.remove_child(filho)
		filho.queue_free()
	_previa_lugar.add_child(embrulho)
	if not id_tem(_tocada):
		_previa.modulate = Color(1, 1, 1, 0.55)

	_nome_da_tocada.text = Textos.t("molduras.nome_" + _tocada)
	_como_ganha.text = Textos.t("molduras.como_" + _tocada)
	var em_uso := _tocada == _equipada
	_selo_em_uso.visible = em_uso
	_botao_usar.visible = not em_uso
	_botao_usar.disabled = not id_tem(_tocada)
	_botao_usar.text = Textos.t("molduras.usar") if id_tem(_tocada) else Textos.t("molduras.bloqueada")


func id_tem(id: String) -> bool:
	return id in _tem


func _card(id: String) -> Control:
	var tem_ela := id in _tem
	var escolhido := id == _tocada
	var material := MaterialDeUI.card_escolhido() if escolhido else MaterialDeUI.card()
	var card := Pecas.painel(material.com_margens(10.0, 8.0, 10.0, 8.0))
	card.name = "Card_" + id
	card.custom_minimum_size = Vector2(170.0, 0.0)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.gui_input.connect(func(evento: InputEvent) -> void:
		var botao := evento as InputEventMouseButton
		if botao != null and not botao.pressed and botao.button_index == MOUSE_BUTTON_LEFT:
			tocar(id))
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 2)
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(coluna)
	var centro := CenterContainer.new()
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.add_child(centro)
	var medalhao := PerfilDoJogador.medalhao(id, 92.0, _nivel)
	centro.add_child(medalhao)
	if not tem_ela:
		medalhao.modulate = Color(0.55, 0.55, 0.55, 0.75)
		var cadeado := Pecas.imagem(Estilo.icone("cadeado"), 34.0)
		cadeado.mouse_filter = Control.MOUSE_FILTER_IGNORE
		medalhao.add_child(cadeado)
		cadeado.position = Vector2(92.0 * 0.66, 92.0 * 0.5)
	var nome := Estilo.rotulo(Textos.t("molduras.nome_" + id), 17, Estilo.MARROM_ESCURO, true)
	nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(nome)
	var estado := ""
	if id == _equipada:
		estado = Textos.t("molduras.em_uso")
	elif not tem_ela:
		estado = Textos.t("molduras.bloqueada")
	var rotulo := Estilo.rotulo(estado, 13, Estilo.VERDE_TEXTO if id == _equipada else Estilo.CINZA, true)
	rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(rotulo)
	return card
