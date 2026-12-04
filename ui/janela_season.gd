class_name JanelaSeason
extends JanelaBase
## A Season: pontos, posição, passe (trilha gratuita e premium) e missões
## próprias. A pontuação é igual para quem paga e para quem não paga; o passe
## premium só dá mais recompensas, nunca mais pontos.

signal pediu_nivel(nivel: int, trilha: String)
signal pediu_passe
signal pediu_missao(id: String)
signal viu_resultado

const ABAS: Array[String] = ["passe", "missoes"]

## O que `public.season()` devolve, mais "estado": "ok" | "carregando" |
## "sem_conexao".
var _dados: Dictionary = {"estado": "carregando"}
var _aba := "passe"

var _resumo: Label
var _barra_do_nivel: ProgressBar
var _rotulo_do_nivel: Label
var _abas: HBoxContainer
var _lista: VBoxContainer
var _botao_do_passe: Button
var _resultado: PanelContainer
var _rotulo_do_resultado: Label


func _init() -> void:
	super._init("passe", Textos.t("season.titulo"), 860.0, 640.0)
	_resultado = Estilo.painel(Estilo.com_margem(Estilo.caixa_com_borda(Estilo.VERDE_CLARO, 14, Estilo.VERDE, 2), 16.0, 10.0))
	_resultado.name = "ResultadoAnterior"
	_resultado.visible = false
	_corpo.add_child(_resultado)
	var linha_do_resultado := HBoxContainer.new()
	linha_do_resultado.add_theme_constant_override("separation", 12)
	_resultado.add_child(linha_do_resultado)
	_rotulo_do_resultado = Estilo.rotulo("", 16, Estilo.MARROM_ESCURO, true)
	_rotulo_do_resultado.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rotulo_do_resultado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	linha_do_resultado.add_child(_rotulo_do_resultado)
	var ok := Estilo.botao_de_texto(Textos.t("season.resultado_ok"), Estilo.VERDE, Estilo.VERDE_ESCURO, Color.WHITE)
	ok.name = "ResultadoOk"
	ok.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ok.pressed.connect(func() -> void: viu_resultado.emit())
	linha_do_resultado.add_child(ok)

	_resumo = Estilo.rotulo("", 16, Estilo.MARROM)
	_resumo.name = "Resumo"
	_resumo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_corpo.add_child(_resumo)
	var andamento := HBoxContainer.new()
	andamento.add_theme_constant_override("separation", 10)
	_corpo.add_child(andamento)
	_barra_do_nivel = JanelaBase.barra(0.0, 1.0)
	andamento.add_child(_barra_do_nivel)
	_rotulo_do_nivel = Estilo.rotulo("", 14, Estilo.MARROM, true)
	andamento.add_child(_rotulo_do_nivel)

	_abas = HBoxContainer.new()
	_abas.add_theme_constant_override("separation", 8)
	_corpo.add_child(_abas)
	_lista = JanelaBase.lista_com_rolagem(_corpo)


func abrir() -> void:
	super.abrir()
	_reconstruir()


func definir(dados: Dictionary) -> void:
	_dados = dados
	if visible:
		_reconstruir()


func mostrar_aba(nome: String) -> void:
	_aba = nome
	_reconstruir()


## Mesmo efeito de tocar nos botões. Os testes usam isso.
func resgatar_nivel(nivel: int, trilha: String) -> void:
	pediu_nivel.emit(nivel, trilha)


func comprar_passe() -> void:
	pediu_passe.emit()


func resgatar_missao(id: String) -> void:
	pediu_missao.emit(id)


func linhas() -> int:
	return _lista.get_child_count()


func texto_do_resumo() -> String:
	return _resumo.text


func resultado_visivel() -> bool:
	return _resultado.visible


## Quantas recompensas estão prontas para resgatar (para o selo do botão).
static func prontas(dados: Dictionary) -> int:
	if String(dados.get("estado", "")) != "ok" or not bool(dados.get("ativa", false)):
		return 0
	var total := 0
	for nivel: Variant in dados.get("niveis", []):
		if typeof(nivel) != TYPE_DICTIONARY or not bool(nivel.get("liberado", false)):
			continue
		if not bool(nivel.get("gratis_resgatado", false)):
			total += 1
		if bool(dados.get("premium", false)) and not bool(nivel.get("premium_resgatado", false)):
			total += 1
	for missao: Variant in dados.get("missoes", []):
		if typeof(missao) == TYPE_DICTIONARY and not bool(missao.get("resgatada", false)) \
				and int(missao.get("progresso", 0)) >= int(missao.get("alvo", 1)):
			total += 1
	return total


func _reconstruir() -> void:
	JanelaBase.limpar(_abas)
	JanelaBase.limpar(_lista)
	var anterior: Variant = _dados.get("resultado_anterior")
	_resultado.visible = typeof(anterior) == TYPE_DICTIONARY
	if _resultado.visible:
		_rotulo_do_resultado.text = _texto_do_resultado(anterior)
	var estado := String(_dados.get("estado", "carregando"))
	_barra_do_nivel.get_parent().visible = false
	if estado != "ok":
		_titulo.text = Textos.t("season.titulo")
		_resumo.text = ""
		_lista.add_child(JanelaBase.aviso(Textos.t("season.carregando") if estado == "carregando" else Textos.t("season.sem_conexao")))
		return
	if not bool(_dados.get("ativa", false)):
		_titulo.text = Textos.t("season.titulo")
		_resumo.text = ""
		_lista.add_child(JanelaBase.aviso(Textos.t("season.sem_season")))
		return

	_titulo.text = Textos.t("season.titulo_com_nome", String(_dados.get("nome", "")))
	var falta := maxf(0.0, float(_dados.get("termina_em", 0.0)) - float(_dados.get("agora", 0.0)))
	var pontos := int(_dados.get("pontos", 0))
	var posicao := Textos.t("season.posicao", int(_dados.get("posicao", 0))) if pontos > 0 else Textos.t("season.sem_posicao")
	_resumo.text = Textos.t("season.resumo", [JanelaBase.numero(pontos), posicao, JanelaBase.tempo_por_extenso(falta)])
	var cultura := String(_dados.get("cultura", ""))
	if cultura != "":
		_resumo.text += "\n" + Textos.t("season.cultura_do_tema", [String(JanelaBase.nomes.get("cultura:" + cultura, cultura)), int(_dados.get("bonus_da_cultura_pct", 0))])
	_resumo.text += "\n" + Textos.t("season.justa")

	var por_nivel := maxi(1, int(_dados.get("pontos_por_nivel", 1)))
	var nivel := int(_dados.get("nivel", 0))
	var niveis: Array = _dados.get("niveis", [])
	_barra_do_nivel.get_parent().visible = true
	if nivel >= niveis.size():
		_barra_do_nivel.max_value = 1.0
		_barra_do_nivel.value = 1.0
		_rotulo_do_nivel.text = Textos.t("season.passe_completo")
	else:
		_barra_do_nivel.max_value = por_nivel
		_barra_do_nivel.value = pontos - nivel * por_nivel
		_rotulo_do_nivel.text = Textos.t("season.nivel_do_passe", [nivel, niveis.size(), JanelaBase.numero((nivel + 1) * por_nivel - pontos)])

	for aba_da_vez in ABAS:
		var botao := JanelaBase.aba(Textos.t("season.aba_" + aba_da_vez), aba_da_vez == _aba, 130.0)
		botao.name = "Aba_" + aba_da_vez
		botao.pressed.connect(mostrar_aba.bind(aba_da_vez))
		_abas.add_child(botao)
	if _aba == "missoes":
		var missoes: Array = _dados.get("missoes", [])
		if missoes.is_empty():
			_lista.add_child(JanelaBase.aviso(Textos.t("season.sem_missoes")))
		for missao: Variant in missoes:
			if typeof(missao) == TYPE_DICTIONARY:
				_lista.add_child(_linha_da_missao(missao))
		return

	var premium := bool(_dados.get("premium", false))
	if not premium:
		_lista.add_child(_oferta_do_passe())
	var cabecalho := HBoxContainer.new()
	cabecalho.add_theme_constant_override("separation", 14)
	var vazio := Control.new()
	vazio.custom_minimum_size.x = 70.0
	cabecalho.add_child(vazio)
	for texto: String in [Textos.t("season.trilha_gratis"), Textos.t("season.trilha_premium")]:
		var rotulo := Estilo.rotulo(texto, 15, Estilo.MARROM_ESCURO, true)
		rotulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cabecalho.add_child(rotulo)
	_lista.add_child(cabecalho)
	for item: Variant in niveis:
		if typeof(item) == TYPE_DICTIONARY:
			_lista.add_child(_linha_do_nivel(item, premium))


func _oferta_do_passe() -> Control:
	var caixa := Estilo.painel(Estilo.com_margem(Estilo.caixa_com_borda(Color("fff1c9"), 14, Estilo.SOL_ESCURO, 2), 16.0, 10.0))
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 12)
	caixa.add_child(linha)
	linha.add_child(Estilo.imagem(Estilo.icone("coroa"), 36.0))
	var texto := Estilo.rotulo(Textos.t("season.oferta_do_passe"), 15, Estilo.MARROM_ESCURO)
	texto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	linha.add_child(texto)
	_botao_do_passe = Estilo.botao_de_texto(Textos.t("season.liberar_passe", int(_dados.get("preco_premium", 0))), Estilo.SOL, Estilo.SOL_ESCURO, Estilo.MARROM_ESCURO)
	_botao_do_passe.name = "ComprarPasse"
	_botao_do_passe.icon = Estilo.icone("gema")
	_botao_do_passe.add_theme_constant_override("icon_max_width", 24)
	_botao_do_passe.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_botao_do_passe.pressed.connect(comprar_passe)
	linha.add_child(_botao_do_passe)
	return caixa


func _linha_do_nivel(item: Dictionary, premium: bool) -> Control:
	var nivel := int(item.get("nivel", 0))
	var liberado := bool(item.get("liberado", false))
	var caixa := JanelaBase.caixa_de_linha(not liberado)
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 14)
	caixa.add_child(linha)
	var numero_do_nivel := Estilo.rotulo(Textos.t("season.nivel", nivel), 17, Estilo.MARROM_ESCURO, true)
	numero_do_nivel.custom_minimum_size.x = 70.0
	linha.add_child(numero_do_nivel)
	linha.add_child(_premio_do_nivel(nivel, "gratis", item.get("gratis", {}), liberado, bool(item.get("gratis_resgatado", false)), true))
	linha.add_child(_premio_do_nivel(nivel, "premium", item.get("premium", {}), liberado, bool(item.get("premium_resgatado", false)), premium))
	return caixa


func _premio_do_nivel(nivel: int, trilha: String, itens: Variant, liberado: bool, resgatado: bool, tem_a_trilha: bool) -> Control:
	var linha := HBoxContainer.new()
	linha.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha.add_theme_constant_override("separation", 8)
	var texto := Estilo.rotulo(JanelaBase.itens_por_extenso(itens), 14, Estilo.MARROM)
	texto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	linha.add_child(texto)
	if resgatado:
		linha.add_child(Estilo.rotulo(Textos.t("season.resgatado"), 13, Estilo.VERDE_TEXTO, true))
	elif not tem_a_trilha:
		linha.add_child(Estilo.imagem(Estilo.icone("cadeado"), 22.0))
	elif liberado:
		var botao := Estilo.botao_de_texto(Textos.t("season.resgatar"), Estilo.VERDE, Estilo.VERDE_ESCURO, Color.WHITE)
		botao.name = "Resgatar_%s_%d" % [trilha, nivel]
		botao.custom_minimum_size = Vector2(110.0, 38.0)
		botao.add_theme_font_size_override("font_size", 15)
		botao.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		botao.pressed.connect(resgatar_nivel.bind(nivel, trilha))
		linha.add_child(botao)
	return linha


func _linha_da_missao(missao: Dictionary) -> Control:
	var resgatada := bool(missao.get("resgatada", false))
	var alvo := maxi(1, int(missao.get("alvo", 1)))
	var progresso := mini(alvo, int(missao.get("progresso", 0)))
	var caixa := JanelaBase.caixa_de_linha(resgatada)
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 14)
	caixa.add_child(linha)
	var textos := VBoxContainer.new()
	textos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	textos.add_theme_constant_override("separation", 4)
	linha.add_child(textos)
	var texto := String(missao.get("texto", ""))
	var cultura := String(JanelaBase.nomes.get("cultura:" + String(_dados.get("cultura", "")), "")).to_lower()
	texto = texto.replace("@cultura", cultura)
	if texto.contains("%d"):
		texto = texto % alvo
	textos.add_child(Estilo.rotulo(texto, 17, Estilo.MARROM_ESCURO, true))
	var andamento := HBoxContainer.new()
	andamento.add_theme_constant_override("separation", 10)
	textos.add_child(andamento)
	andamento.add_child(JanelaBase.barra(progresso, alvo))
	andamento.add_child(Estilo.rotulo("%s / %s" % [JanelaBase.numero(progresso), JanelaBase.numero(alvo)], 14, Estilo.MARROM, true))
	linha.add_child(Estilo.rotulo(Textos.t("season.pontos", JanelaBase.numero(int(missao.get("pontos", 0)))), 15, Estilo.MARROM, true))
	var botao := Estilo.botao_de_texto("", Estilo.VERDE, Estilo.VERDE_ESCURO, Color.WHITE)
	botao.name = "Missao_" + String(missao.get("id", ""))
	botao.custom_minimum_size = Vector2(140.0, 44.0)
	botao.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if resgatada:
		botao.text = Textos.t("missoes.resgatada")
		botao.disabled = true
	elif progresso >= alvo:
		botao.text = Textos.t("missoes.resgatar")
		botao.pressed.connect(resgatar_missao.bind(String(missao.get("id", ""))))
	else:
		botao.text = Textos.t("missoes.em_andamento")
		botao.disabled = true
	linha.add_child(botao)
	return caixa


func _texto_do_resultado(anterior: Dictionary) -> String:
	var nome := String(anterior.get("nome", ""))
	var posicao := int(anterior.get("posicao", 0))
	var ganhou := {}
	var premio: Variant = anterior.get("premio", {})
	if typeof(premio) == TYPE_DICTIONARY:
		for entrega: Variant in premio.get("entregas", []):
			if typeof(entrega) != TYPE_DICTIONARY or typeof(entrega.get("itens")) != TYPE_DICTIONARY:
				continue
			var itens: Dictionary = entrega["itens"]
			for chave: String in ["moedas", "gemas", "xp"]:
				if int(itens.get(chave, 0)) > 0:
					ganhou[chave] = int(ganhou.get(chave, 0)) + int(itens[chave])
	var texto := Textos.t("season.resultado", [nome, posicao]) if posicao > 0 else Textos.t("season.resultado_sem_posicao", nome)
	var premios := JanelaBase.itens_por_extenso(ganhou)
	if premios != "":
		texto += " " + Textos.t("season.resultado_premios", premios)
	return texto
