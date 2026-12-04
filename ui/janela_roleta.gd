class_name JanelaRoleta
extends JanelaBase
## A roleta de anúncio: o jogador toca em "Assistir e girar", vê um anúncio e
## ganha na hora um prêmio pequeno. Quem sorteia e limita é o servidor.
##
## O anúncio só começa pelo botão desta janela. Nada aqui abre sozinho.

signal pediu_giro

const CORES: Array[Color] = [
	Color("f6c244"), Color("7cc45a"), Color("f0e5cb"), Color("e98a5c"),
	Color("8fd0d8"), Color("f2b544"), Color("b9dd8a"), Color("e0664c"),
]
const VOLTAS := 5.0

## {"estado": "ok" | "carregando" | "sem_conexao", "premios": [{id, nome,
## itens, chance_pct}], "restantes", "por_dia", "falta_s" (para o próximo
## giro), "pendente" (bool), "simulado" (bool), "indisponivel" (bool)}.
var _dados: Dictionary = {"estado": "carregando"}
var _ocupada := false
var _angulo := 0.0
var _resultado := ""

var _roda: Control
var _legenda: VBoxContainer
var _rotulo_dos_giros: Label
var _rotulo_do_resultado: Label
var _botao: Button
var _faixa: PanelContainer
var _anuncio: Control
var _barra_do_anuncio: ProgressBar
var _rotulo_do_anuncio: Label
var _anuncio_rodando := false


func _init() -> void:
	super._init("roleta", Textos.t("roleta.titulo"), 860.0, 600.0)
	_faixa = JanelaBase.faixa_de_teste(Textos.t("roleta.modo_de_teste"))
	_faixa.visible = false
	_corpo.add_child(_faixa)

	var linha := HBoxContainer.new()
	linha.size_flags_vertical = Control.SIZE_EXPAND_FILL
	linha.add_theme_constant_override("separation", 22)
	_corpo.add_child(linha)

	_roda = Control.new()
	_roda.name = "Roda"
	_roda.custom_minimum_size = Vector2(380.0, 380.0)
	_roda.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_roda.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roda.draw.connect(_desenhar_roda)
	linha.add_child(_roda)

	var lado := VBoxContainer.new()
	lado.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lado.add_theme_constant_override("separation", 10)
	linha.add_child(lado)
	var explicacao := Estilo.rotulo(Textos.t("roleta.explicacao"), 16, Estilo.MARROM)
	explicacao.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lado.add_child(explicacao)
	lado.add_child(Estilo.rotulo(Textos.t("roleta.chances"), 15, Estilo.MARROM_ESCURO, true))
	_legenda = VBoxContainer.new()
	_legenda.name = "Legenda"
	_legenda.add_theme_constant_override("separation", 3)
	lado.add_child(_legenda)
	var espaco := Control.new()
	espaco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lado.add_child(espaco)
	_rotulo_do_resultado = Estilo.rotulo("", 20, Estilo.VERDE_TEXTO, true)
	_rotulo_do_resultado.name = "Resultado"
	_rotulo_do_resultado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lado.add_child(_rotulo_do_resultado)
	_rotulo_dos_giros = Estilo.rotulo("", 16, Estilo.CINZA, true)
	lado.add_child(_rotulo_dos_giros)
	_botao = Estilo.botao_de_texto("", Estilo.VERDE, Estilo.VERDE_ESCURO, Color.WHITE)
	_botao.name = "Girar"
	_botao.icon = Estilo.icone("video")
	_botao.add_theme_constant_override("icon_max_width", 30)
	_botao.custom_minimum_size.y = 56.0
	_botao.pressed.connect(girar)
	lado.add_child(_botao)

	_montar_anuncio()
	_atualizar()


# --- O que a cena manda ---

func definir(dados: Dictionary) -> void:
	_dados = dados
	_atualizar()


func definir_ocupada(ocupada: bool) -> void:
	_ocupada = ocupada
	_atualizar()


func mostrar_resultado(texto: String) -> void:
	_resultado = texto
	_atualizar()


## Mesmo efeito de tocar no botão. Os testes usam isso.
func girar() -> void:
	if _botao.disabled:
		return
	_resultado = ""
	pediu_giro.emit()


func pode_girar() -> bool:
	return not _botao.disabled


func texto_do_botao() -> String:
	return _botao.text


func texto_do_resultado() -> String:
	return _rotulo_do_resultado.text


func anuncio_na_tela() -> bool:
	return _anuncio.visible


func modo_de_teste_visivel() -> bool:
	return _faixa.visible


## Gira a roda até a fatia `indice` parar embaixo do ponteiro. Corrotina.
func girar_ate(indice: int) -> void:
	var quantos := maxi(1, (_dados.get("premios", []) as Array).size())
	var fatia := TAU / quantos
	var alvo := -(indice + 0.5) * fatia
	var destino := alvo - TAU * VOLTAS
	_angulo = fposmod(_angulo, TAU)
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		_definir_angulo(destino)
		return
	var tween := create_tween()
	tween.tween_method(_definir_angulo, _angulo, destino, 3.2).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	await tween.finished
	Som.tocar("roleta_premio")


## O anúncio simulado: um aviso com contagem, sem botão de pular. Devolve
## verdadeiro quando a contagem chega ao fim. Corrotina.
func mostrar_anuncio_simulado(segundos: float) -> bool:
	if not is_inside_tree():
		return false
	_anuncio_rodando = true
	_anuncio.visible = true
	_barra_do_anuncio.max_value = maxf(0.1, segundos)
	var inicio := Time.get_ticks_msec()
	var passou := 0.0
	while passou < segundos and is_inside_tree():
		_barra_do_anuncio.value = passou
		_rotulo_do_anuncio.text = Textos.t("roleta.anuncio_falta", maxi(1, ceili(segundos - passou)))
		await get_tree().process_frame
		passou = (Time.get_ticks_msec() - inicio) / 1000.0
	_anuncio.visible = false
	_anuncio_rodando = false
	return passou >= segundos


func _pode_fechar() -> bool:
	return not _anuncio_rodando


# --- Montagem ---

func _atualizar() -> void:
	var estado := String(_dados.get("estado", "carregando"))
	var premios: Array = _dados.get("premios", [])
	_faixa.visible = estado == "ok" and bool(_dados.get("simulado", false))
	JanelaBase.limpar(_legenda)
	for i in premios.size():
		var premio: Dictionary = premios[i]
		var linha := HBoxContainer.new()
		linha.add_theme_constant_override("separation", 8)
		var cor := ColorRect.new()
		cor.color = CORES[i % CORES.size()]
		cor.custom_minimum_size = Vector2(14.0, 14.0)
		cor.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		linha.add_child(cor)
		var nome := Estilo.rotulo(_nome_do_premio(premio), 14, Estilo.MARROM)
		nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		linha.add_child(nome)
		linha.add_child(Estilo.rotulo(_porcentagem(float(premio.get("chance_pct", 0.0))), 14, Estilo.CINZA, true))
		_legenda.add_child(linha)
	_roda.queue_redraw()
	_rotulo_do_resultado.text = _resultado

	var restantes := int(_dados.get("restantes", 0))
	var falta := float(_dados.get("falta_s", 0.0))
	_botao.disabled = true
	match estado:
		"carregando":
			_rotulo_dos_giros.text = Textos.t("roleta.carregando")
			_botao.text = Textos.t("roleta.assistir")
		"sem_conexao":
			_rotulo_dos_giros.text = Textos.t("roleta.sem_conexao")
			_botao.text = Textos.t("roleta.assistir")
		_:
			_rotulo_dos_giros.text = Textos.t("roleta.giros", [restantes, int(_dados.get("por_dia", 0))])
			if bool(_dados.get("pendente", false)):
				_botao.text = Textos.t("roleta.receber")
				_botao.disabled = _ocupada
			elif restantes <= 0:
				_botao.text = Textos.t("roleta.volte_amanha")
			elif bool(_dados.get("indisponivel", false)):
				_botao.text = Textos.t("roleta.indisponivel")
			elif falta > 0.0:
				_botao.text = Textos.t("roleta.espere", JanelaBase.tempo_por_extenso(falta))
			else:
				_botao.text = Textos.t("roleta.assistir")
				_botao.disabled = _ocupada


func _nome_do_premio(premio: Dictionary) -> String:
	var texto := JanelaBase.itens_por_extenso(premio.get("itens", {}))
	return texto if texto != "" else String(premio.get("nome", ""))


func _porcentagem(valor: float) -> String:
	return ("%d%%" % roundi(valor)) if is_equal_approx(valor, roundf(valor)) else ("%.1f%%" % valor).replace(".", ",")


func _definir_angulo(valor: float) -> void:
	# Um tique a cada fatia que passa pelo ponteiro.
	var quantos := maxi(1, (_dados.get("premios", []) as Array).size())
	var fatia := TAU / quantos
	if floori(valor / fatia) != floori(_angulo / fatia):
		Som.tocar("roleta_tique")
	_angulo = valor
	_roda.queue_redraw()


func _desenhar_roda() -> void:
	var centro := _roda.size / 2.0
	var raio := minf(centro.x, centro.y) - 14.0
	var premios: Array = _dados.get("premios", [])
	var quantos := maxi(1, premios.size())
	var fatia := TAU / quantos
	_roda.draw_circle(centro + Vector2(0.0, 5.0), raio + 8.0, Estilo.AREIA)
	_roda.draw_circle(centro, raio + 8.0, Estilo.MARROM_ESCURO)
	# O ponteiro fica no alto (-PI/2); a fatia 0 começa nele quando o ângulo é 0.
	for i in quantos:
		var de := -PI / 2.0 + _angulo + i * fatia
		var pontos := PackedVector2Array([centro])
		for passo in 13:
			var a := de + fatia * passo / 12.0
			pontos.append(centro + Vector2(cos(a), sin(a)) * raio)
		_roda.draw_colored_polygon(pontos, CORES[i % CORES.size()])
		_roda.draw_line(centro, centro + Vector2(cos(de), sin(de)) * raio, Estilo.MARROM_ESCURO, 3.0, true)
		if i < premios.size():
			var meio := de + fatia / 2.0
			var onde := centro + Vector2(cos(meio), sin(meio)) * raio * 0.66
			_desenhar_premio(premios[i], onde)
	_roda.draw_circle(centro, 20.0, Estilo.MARROM_ESCURO)
	_roda.draw_circle(centro, 14.0, Estilo.CREME)
	var topo := Vector2(centro.x, centro.y - raio - 12.0)
	var ponteiro := PackedVector2Array([topo + Vector2(-16.0, -6.0), topo + Vector2(16.0, -6.0), topo + Vector2(0.0, 26.0)])
	_roda.draw_colored_polygon(ponteiro, Estilo.CORAL)
	_roda.draw_polyline(PackedVector2Array([ponteiro[0], ponteiro[1], ponteiro[2], ponteiro[0]]), Estilo.MARROM_ESCURO, 3.0, true)


## Em cada fatia: o ícone do prêmio e a quantidade.
func _desenhar_premio(premio: Dictionary, onde: Vector2) -> void:
	var itens: Dictionary = premio.get("itens", {}) if typeof(premio.get("itens")) == TYPE_DICTIONARY else {}
	var icone := "presente"
	var quantidade := 0
	if int(itens.get("gemas", 0)) > 0:
		icone = "gema"
		quantidade = int(itens["gemas"])
	elif int(itens.get("moedas", 0)) > 0:
		icone = "moeda"
		quantidade = int(itens["moedas"])
	elif int(itens.get("xp", 0)) > 0:
		icone = "estrela"
		quantidade = int(itens["xp"])
	elif int(itens.get("sementes_da_melhor", 0)) > 0:
		icone = "semente"
		quantidade = int(itens["sementes_da_melhor"])
	var lado := 34.0
	_roda.draw_texture_rect(Estilo.icone(icone), Rect2(onde - Vector2(lado / 2.0, lado / 2.0 + 9.0), Vector2(lado, lado)), false)
	if quantidade > 0:
		var fonte := Estilo.fonte_forte()
		var texto := str(quantidade)
		var largura := fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		_roda.draw_string(fonte, onde + Vector2(-largura / 2.0, 26.0), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Estilo.MARROM_ESCURO)


func _montar_anuncio() -> void:
	_anuncio = ColorRect.new()
	_anuncio.name = "AnuncioSimulado"
	(_anuncio as ColorRect).color = Color(0.08, 0.08, 0.1, 0.94)
	_anuncio.mouse_filter = Control.MOUSE_FILTER_STOP
	_anuncio.visible = false
	add_child(_anuncio)
	_anuncio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centro := CenterContainer.new()
	_anuncio.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var caixa := Estilo.painel(Estilo.com_margem(Estilo.caixa_com_borda(Color("fff1c9"), 22, Estilo.SOL_ESCURO, 3), 34.0, 26.0))
	caixa.custom_minimum_size = Vector2(520.0, 0.0)
	centro.add_child(caixa)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 12)
	caixa.add_child(coluna)
	var titulo := Estilo.rotulo(Textos.t("roleta.anuncio_titulo"), 26, Estilo.MARROM_ESCURO, true)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(titulo)
	var texto := Estilo.rotulo(Textos.t("roleta.anuncio_texto"), 16, Estilo.MARROM)
	texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coluna.add_child(texto)
	_barra_do_anuncio = JanelaBase.barra(0.0, 1.0)
	coluna.add_child(_barra_do_anuncio)
	_rotulo_do_anuncio = Estilo.rotulo("", 16, Estilo.CINZA, true)
	_rotulo_do_anuncio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(_rotulo_do_anuncio)
