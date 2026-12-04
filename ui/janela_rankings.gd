class_name JanelaRankings
extends JanelaBase
## Rankings: Nível, Fortuna, Tiles e Season, entre todos ou só entre amigos.
## Os números vêm prontos do servidor.

signal pediu(metrica: String, visao: String, periodo: String)

const METRICAS: Array[String] = ["nivel", "fortuna", "tiles", "season"]
## Períodos que cada métrica aceita, como em data/monetizacao.json.
const PERIODOS := {
	"nivel": ["geral"], "fortuna": ["geral", "semana", "season"], "tiles": ["geral"], "season": ["season"],
}

var _metrica := "nivel"
var _visao := "global"
var _periodo := "geral"
## {"estado": "ok" | "carregando" | "sem_conexao", "linhas": [{posicao,
## apelido, titulo, plano, valor, eu}], "eu": {posicao, valor} ou nulo, "total"}.
var _dados: Dictionary = {"estado": "carregando"}

var _abas: HBoxContainer
var _filtros: HBoxContainer
var _lista: VBoxContainer
var _rodape: Label


func _init() -> void:
	super._init("trofeu", Textos.t("rankings.titulo"), 760.0, 620.0)
	_abas = HBoxContainer.new()
	_abas.add_theme_constant_override("separation", 8)
	_corpo.add_child(_abas)
	_filtros = HBoxContainer.new()
	_filtros.add_theme_constant_override("separation", 8)
	_corpo.add_child(_filtros)
	_lista = JanelaBase.lista_com_rolagem(_corpo)
	_rodape = Estilo.rotulo("", 16, Estilo.MARROM_ESCURO, true)
	_rodape.name = "MinhaPosicao"
	_corpo.add_child(_rodape)


func abrir() -> void:
	super.abrir()
	_reconstruir()
	pediu.emit(_metrica, _visao, _periodo)


func definir(dados: Dictionary) -> void:
	_dados = dados
	if visible:
		_reconstruir()


## Mesmo efeito de tocar nas abas e filtros. Os testes usam isso.
func escolher(metrica: String, visao: String = "", periodo: String = "") -> void:
	_metrica = metrica
	if visao != "":
		_visao = visao
	var aceitos: Array = PERIODOS.get(_metrica, ["geral"])
	_periodo = periodo if periodo in aceitos else String(aceitos[0])
	_dados = {"estado": "carregando"}
	_reconstruir()
	pediu.emit(_metrica, _visao, _periodo)


func metrica() -> String:
	return _metrica


func linhas() -> int:
	return (_dados.get("linhas", []) as Array).size() if String(_dados.get("estado", "")) == "ok" else 0


func texto_da_minha_posicao() -> String:
	return _rodape.text


func _reconstruir() -> void:
	JanelaBase.limpar(_abas)
	for id in METRICAS:
		var botao := JanelaBase.aba(Textos.t("rankings.metrica_" + id), id == _metrica, 130.0)
		botao.name = "Metrica_" + id
		botao.pressed.connect(escolher.bind(id, "", _periodo))
		_abas.add_child(botao)
	JanelaBase.limpar(_filtros)
	for visao: String in ["global", "amigos"]:
		var botao := JanelaBase.aba(Textos.t("rankings.visao_" + visao), visao == _visao, 110.0)
		botao.name = "Visao_" + visao
		botao.pressed.connect(escolher.bind(_metrica, visao, _periodo))
		_filtros.add_child(botao)
	var aceitos: Array = PERIODOS.get(_metrica, ["geral"])
	if aceitos.size() > 1:
		var espaco := Control.new()
		espaco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_filtros.add_child(espaco)
		for periodo: String in aceitos:
			var botao := JanelaBase.aba(Textos.t("rankings.periodo_" + periodo), periodo == _periodo, 100.0)
			botao.name = "Periodo_" + periodo
			botao.pressed.connect(escolher.bind(_metrica, _visao, periodo))
			_filtros.add_child(botao)

	JanelaBase.limpar(_lista)
	_rodape.text = ""
	var estado := String(_dados.get("estado", "carregando"))
	if estado != "ok":
		_lista.add_child(JanelaBase.aviso(Textos.t("rankings.carregando") if estado == "carregando" else Textos.t("rankings.sem_conexao")))
		return
	var linhas_do_ranking: Array = _dados.get("linhas", [])
	if linhas_do_ranking.is_empty():
		_lista.add_child(JanelaBase.aviso(Textos.t("rankings.vazio_amigos") if _visao == "amigos" else Textos.t("rankings.vazio")))
	for linha: Variant in linhas_do_ranking:
		if typeof(linha) == TYPE_DICTIONARY:
			_lista.add_child(_linha(linha))
	var eu: Variant = _dados.get("eu")
	if typeof(eu) == TYPE_DICTIONARY:
		_rodape.text = Textos.t("rankings.minha_posicao", [int(eu.get("posicao", 0)), int(_dados.get("total", 0)), _valor(int(eu.get("valor", 0)))])
	else:
		_rodape.text = Textos.t("rankings.sem_posicao_" + _metrica)


func _linha(dados: Dictionary) -> Control:
	var eu := bool(dados.get("eu", false))
	var caixa := JanelaBase.caixa_de_linha(false, eu)
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 14)
	caixa.add_child(linha)
	var posicao := int(dados.get("posicao", 0))
	var rotulo_da_posicao := Estilo.rotulo("%dº" % posicao, 20, Estilo.SOL_ESCURO if posicao <= 3 else Estilo.MARROM, true)
	rotulo_da_posicao.custom_minimum_size.x = 56.0
	linha.add_child(rotulo_da_posicao)
	var nomes_da_linha := VBoxContainer.new()
	nomes_da_linha.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nomes_da_linha.add_theme_constant_override("separation", 0)
	linha.add_child(nomes_da_linha)
	var apelido := String(dados.get("apelido", ""))
	if apelido == "":
		apelido = Textos.t("rankings.sem_apelido")
	if eu:
		apelido = Textos.t("rankings.voce", apelido)
	nomes_da_linha.add_child(Estilo.rotulo(apelido, 18, Estilo.MARROM_ESCURO, true))
	var titulo := String(dados.get("titulo", ""))
	if titulo != "":
		nomes_da_linha.add_child(Estilo.rotulo(titulo, 13, Estilo.CINZA))
	linha.add_child(Estilo.rotulo(_valor(int(dados.get("valor", 0))), 18, Estilo.MARROM, true))
	return caixa


func _valor(valor: int) -> String:
	return Textos.t("rankings.valor_" + _metrica, JanelaBase.numero(valor))
