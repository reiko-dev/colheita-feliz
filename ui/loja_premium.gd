class_name LojaPremium
extends JanelaBase
## Loja de Gemas e assinaturas, e a escolha do título do jogador.
##
## Com `simulado` ligado no servidor, toda compra aqui é de teste: nenhuma
## cobrança é feita, e a janela diz isso numa faixa no alto e em cada botão.

signal pediu_compra(produto: String)
signal pediu_diaria
signal pediu_gerenciar
signal pediu_teste(acao: String)
signal pediu_titulo(titulo: String)
signal pediu_roleta

const ABAS: Array[String] = ["gemas", "assinaturas", "titulos"]
const PLANOS: Array[String] = ["prata", "ouro", "platina"]
const PERIODOS: Array[String] = ["mensal", "semestral", "anual"]
const BONUS: Array[String] = ["deposito_pct", "xp_pct", "producao_velocidade_pct", "colheita_pct"]

## O que `public.loja_premium()` devolve, mais "estado": "ok" | "carregando" |
## "sem_conexao" e "canal" (o canal de pagamento desta plataforma, ou "").
var _dados: Dictionary = {"estado": "carregando"}
var _aba := "gemas"
var _abas: HBoxContainer
var _faixa: PanelContainer
var _lista: VBoxContainer


func _init() -> void:
	super._init("gema", Textos.t("premium.titulo"), 860.0, 640.0)
	_faixa = JanelaBase.faixa_de_teste(Textos.t("premium.modo_de_teste"))
	_faixa.visible = false
	_corpo.add_child(_faixa)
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
func comprar(produto: String) -> void:
	pediu_compra.emit(produto)


func modo_de_teste_visivel() -> bool:
	return _faixa.visible


func linhas() -> int:
	return _lista.get_child_count()


func _simulado() -> bool:
	return bool(_dados.get("simulado", false))


func _reconstruir() -> void:
	JanelaBase.limpar(_abas)
	JanelaBase.limpar(_lista)
	var estado := String(_dados.get("estado", "carregando"))
	_faixa.visible = estado == "ok" and _simulado()
	for aba_da_vez in ABAS:
		var botao := JanelaBase.aba(Textos.t("premium.aba_" + aba_da_vez), aba_da_vez == _aba, 140.0)
		botao.name = "Aba_" + aba_da_vez
		botao.pressed.connect(mostrar_aba.bind(aba_da_vez))
		_abas.add_child(botao)
	if estado != "ok":
		_lista.add_child(JanelaBase.aviso(Textos.t("premium.carregando") if estado == "carregando" else Textos.t("premium.sem_conexao")))
		return
	match _aba:
		"assinaturas":
			_montar_assinaturas()
		"titulos":
			_montar_titulos()
		_:
			_montar_gemas()


func _pode_comprar() -> bool:
	return _simulado() or String(_dados.get("canal", "")) != ""


func _texto_de_comprar(preco_centavos: int) -> String:
	if _simulado():
		return Textos.t("premium.comprar_teste", JanelaBase.preco(preco_centavos))
	return JanelaBase.preco(preco_centavos)


func _montar_gemas() -> void:
	var gratis := JanelaBase.caixa_de_linha(false, true)
	var linha_gratis := HBoxContainer.new()
	linha_gratis.add_theme_constant_override("separation", 12)
	gratis.add_child(linha_gratis)
	linha_gratis.add_child(Estilo.imagem(Estilo.icone("roleta"), 40.0))
	var texto_gratis := Estilo.rotulo(Textos.t("premium.gemas_gratis"), 15, Estilo.MARROM_ESCURO)
	texto_gratis.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texto_gratis.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	linha_gratis.add_child(texto_gratis)
	var ir := Estilo.botao_de_texto(Textos.t("premium.ir_para_roleta"), Estilo.VERDE, Estilo.VERDE_ESCURO, Color.WHITE)
	ir.name = "IrParaRoleta"
	ir.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ir.pressed.connect(func() -> void: pediu_roleta.emit())
	linha_gratis.add_child(ir)
	_lista.add_child(gratis)
	if not _pode_comprar():
		_lista.add_child(JanelaBase.aviso(Textos.t("premium.sem_canal"), 60.0))
	for pacote: Variant in _dados.get("pacotes", []):
		if typeof(pacote) != TYPE_DICTIONARY:
			continue
		var caixa := JanelaBase.caixa_de_linha()
		var linha := HBoxContainer.new()
		linha.add_theme_constant_override("separation", 14)
		caixa.add_child(linha)
		linha.add_child(Estilo.imagem(Estilo.icone("gema"), 44.0))
		var textos := VBoxContainer.new()
		textos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		textos.add_theme_constant_override("separation", 0)
		linha.add_child(textos)
		textos.add_child(Estilo.rotulo(String(pacote.get("nome", "")), 18, Estilo.MARROM_ESCURO, true))
		var detalhe := Textos.t("premios.gema_varias", int(pacote.get("gemas", 0)))
		if bool(pacote.get("uma_vez", false)):
			detalhe += " · " + Textos.t("premium.uma_vez")
		textos.add_child(Estilo.rotulo(detalhe, 15, Estilo.MARROM))
		var botao := Estilo.botao_de_texto(_texto_de_comprar(int(pacote.get("preco_centavos", 0))), Estilo.SOL, Estilo.SOL_ESCURO, Estilo.MARROM_ESCURO)
		botao.name = "Comprar_" + String(pacote.get("id", ""))
		botao.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		botao.disabled = not _pode_comprar()
		botao.pressed.connect(comprar.bind(String(pacote.get("id", ""))))
		linha.add_child(botao)
		_lista.add_child(caixa)


func _montar_assinaturas() -> void:
	var nota := Estilo.rotulo(Textos.t("premium.assinatura_justa"), 14, Estilo.CINZA)
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lista.add_child(nota)
	var atual: Variant = _dados.get("assinatura")
	if typeof(atual) == TYPE_DICTIONARY:
		_lista.add_child(_cartao_da_assinatura(atual))
		return
	if not _pode_comprar():
		_lista.add_child(JanelaBase.aviso(Textos.t("premium.sem_canal"), 60.0))
	var planos: Dictionary = _dados.get("planos", {}) if typeof(_dados.get("planos")) == TYPE_DICTIONARY else {}
	for id in PLANOS:
		if typeof(planos.get(id)) != TYPE_DICTIONARY:
			continue
		var plano: Dictionary = planos[id]
		var caixa := JanelaBase.caixa_de_linha()
		var coluna := VBoxContainer.new()
		coluna.add_theme_constant_override("separation", 6)
		caixa.add_child(coluna)
		var cabecalho := HBoxContainer.new()
		cabecalho.add_theme_constant_override("separation", 10)
		coluna.add_child(cabecalho)
		cabecalho.add_child(Estilo.imagem(Estilo.icone("coroa"), 30.0))
		cabecalho.add_child(Estilo.rotulo(String(plano.get("nome", id)), 20, Estilo.MARROM_ESCURO, true))
		var vantagens := Estilo.rotulo(_vantagens(plano), 14, Estilo.MARROM)
		vantagens.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		coluna.add_child(vantagens)
		var precos := HBoxContainer.new()
		precos.add_theme_constant_override("separation", 8)
		coluna.add_child(precos)
		var tabela: Dictionary = plano.get("precos_centavos", {}) if typeof(plano.get("precos_centavos")) == TYPE_DICTIONARY else {}
		for periodo in PERIODOS:
			if int(tabela.get(periodo, 0)) <= 0:
				continue
			var botao := Estilo.botao_de_texto(
				"%s\n%s" % [Textos.t("premium.periodo_" + periodo), _texto_de_comprar(int(tabela[periodo]))],
				Estilo.SOL, Estilo.SOL_ESCURO, Estilo.MARROM_ESCURO)
			botao.name = "Assinar_%s_%s" % [id, periodo]
			botao.add_theme_font_size_override("font_size", 15)
			botao.custom_minimum_size = Vector2(0.0, 58.0)
			botao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			botao.disabled = not _pode_comprar()
			botao.pressed.connect(comprar.bind("assinatura:%s:%s" % [id, periodo]))
			precos.add_child(botao)
		_lista.add_child(caixa)


func _vantagens(plano: Dictionary) -> String:
	var partes: Array[String] = []
	var bonus: Dictionary = plano.get("bonus", {}) if typeof(plano.get("bonus")) == TYPE_DICTIONARY else {}
	for chave in BONUS:
		if int(bonus.get(chave, 0)) > 0:
			partes.append(Textos.t("premium.bonus_" + chave, int(bonus[chave])))
	var diaria := JanelaBase.itens_por_extenso(plano.get("diaria", {}))
	if diaria != "":
		partes.append(Textos.t("premium.diaria", diaria))
	if String(plano.get("titulo", "")) != "":
		partes.append(Textos.t("premium.titulo_do_plano", String(plano["titulo"])))
	return " · ".join(partes)


func _cartao_da_assinatura(atual: Dictionary) -> Control:
	var caixa := JanelaBase.caixa_de_linha(false, true)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 8)
	caixa.add_child(coluna)
	var cabecalho := HBoxContainer.new()
	cabecalho.add_theme_constant_override("separation", 10)
	coluna.add_child(cabecalho)
	cabecalho.add_child(Estilo.imagem(Estilo.icone("coroa"), 34.0))
	cabecalho.add_child(Estilo.rotulo(Textos.t("premium.sua_assinatura", String(atual.get("nome", ""))), 20, Estilo.MARROM_ESCURO, true))
	var falta := maxf(0.0, float(atual.get("vale_ate", 0.0)) - float(_dados.get("agora", 0.0)))
	var cancelada := String(atual.get("estado", "")) == "cancelado"
	var situacao := Estilo.rotulo(
		Textos.t("premium.vale_por" if cancelada else "premium.renova_em", JanelaBase.tempo_por_extenso(falta)), 15, Estilo.MARROM)
	situacao.name = "Situacao"
	coluna.add_child(situacao)
	var planos: Dictionary = _dados.get("planos", {}) if typeof(_dados.get("planos")) == TYPE_DICTIONARY else {}
	var plano: Variant = planos.get(String(atual.get("plano", "")))
	if typeof(plano) == TYPE_DICTIONARY:
		var vantagens := Estilo.rotulo(_vantagens(plano), 14, Estilo.MARROM)
		vantagens.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		coluna.add_child(vantagens)
	var botoes := HBoxContainer.new()
	botoes.add_theme_constant_override("separation", 8)
	coluna.add_child(botoes)
	var diaria: Variant = _dados.get("diaria")
	if typeof(diaria) == TYPE_DICTIONARY:
		var disponivel := bool(diaria.get("disponivel", false))
		var botao := Estilo.botao_de_texto(
			Textos.t("premium.pegar_diaria") if disponivel else Textos.t("premium.diaria_pega"), Estilo.VERDE, Estilo.VERDE_ESCURO, Color.WHITE)
		botao.name = "Diaria"
		botao.disabled = not disponivel
		botao.pressed.connect(func() -> void: pediu_diaria.emit())
		botoes.add_child(botao)
	if String(atual.get("canal", "")) == "simulado":
		for acao: String in ["renovar", "cancelar", "expirar"]:
			var botao := Estilo.botao_de_texto(Textos.t("premium.teste_" + acao), Estilo.CREME_ESCURO, Estilo.AREIA, Estilo.MARROM)
			botao.name = "Teste_" + acao
			botao.add_theme_font_size_override("font_size", 14)
			botao.pressed.connect(func() -> void: pediu_teste.emit(acao))
			botoes.add_child(botao)
	else:
		var botao := Estilo.botao_de_texto(Textos.t("premium.gerenciar"), Estilo.CREME_ESCURO, Estilo.AREIA, Estilo.MARROM)
		botao.name = "Gerenciar"
		botao.pressed.connect(func() -> void: pediu_gerenciar.emit())
		botoes.add_child(botao)
	return caixa


func _montar_titulos() -> void:
	var nota := Estilo.rotulo(Textos.t("premium.titulos_explicacao"), 14, Estilo.CINZA)
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lista.add_child(nota)
	var atual := String(_dados.get("titulo", ""))
	var titulos: Array = [""]
	for titulo: Variant in _dados.get("titulos", []):
		if String(titulo) != "" and not titulos.has(String(titulo)):
			titulos.append(String(titulo))
	for titulo: String in titulos:
		var caixa := JanelaBase.caixa_de_linha(false, titulo == atual)
		var linha := HBoxContainer.new()
		linha.add_theme_constant_override("separation", 12)
		caixa.add_child(linha)
		var rotulo := Estilo.rotulo(titulo if titulo != "" else Textos.t("premium.sem_titulo"), 17, Estilo.MARROM_ESCURO, true)
		rotulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		linha.add_child(rotulo)
		var botao := Estilo.botao_de_texto(Textos.t("premium.em_uso") if titulo == atual else Textos.t("premium.usar"), Estilo.VERDE, Estilo.VERDE_ESCURO, Color.WHITE)
		botao.name = "Titulo_%d" % titulos.find(titulo)
		botao.custom_minimum_size = Vector2(110.0, 40.0)
		botao.disabled = titulo == atual
		botao.pressed.connect(func() -> void: pediu_titulo.emit(titulo))
		linha.add_child(botao)
		_lista.add_child(caixa)
	if titulos.size() == 1:
		_lista.add_child(JanelaBase.aviso(Textos.t("premium.sem_titulos"), 80.0))
