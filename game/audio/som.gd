class_name Som
extends Node
## Som do jogo: efeitos, música e ambiente, com volume e mudo guardados no
## aparelho (user://opcoes.cfg).
##
## A cena principal cria um Som; o resto do jogo chama `Som.tocar("colher")`
## sem precisar de referência. Sem Som na árvore (testes de regra, por
## exemplo), as chamadas não fazem nada.
##
## Todo botão que entra na árvore ganha o clique sozinho. Para um botão ficar
## quieto, ponha nele a meta "sem_clique".
##
## Os arquivos são gerados por código (tools/gerar_sons.py) e são CC0: ver
## assets/audio/LICENCAS.md.

const CAMINHO_DAS_OPCOES := "user://opcoes.cfg"

const PASTA_DOS_EFEITOS := "res://assets/audio/efeitos/"
const EFEITOS := [
	"clique", "abrir", "fechar", "enxada", "plantar", "colher", "moedas", "comprar", "nivel",
	"roleta_tique", "roleta_premio", "erro", "expansao", "colocar", "recompensa", "dica", "regar",
]
const MUSICA: AudioStream = preload("res://assets/audio/musica/quintal.ogg")
const AMBIENTE: AudioStream = preload("res://assets/audio/musica/ambiente.ogg")

## Barramentos de áudio e o padrão de cada volume (0 a 1).
const BARRAMENTO_MUSICA := "Musica"
const BARRAMENTO_EFEITOS := "Efeitos"
const BARRAMENTO_AMBIENTE := "Ambiente"
const PADROES := {"musica": 0.55, "efeitos": 0.8, "ambiente": 0.6, "mudo": false}

## Volume de cada efeito em dB, para equilibrar entre eles.
const GANHO := {
	"clique": -9.0, "abrir": -8.0, "fechar": -10.0, "enxada": -3.0, "plantar": -4.0,
	"colher": -4.0, "moedas": -5.0, "comprar": -4.0, "nivel": -2.0, "roleta_tique": -12.0,
	"roleta_premio": -3.0, "erro": -7.0, "expansao": -3.0, "colocar": -4.0, "recompensa": -4.0,
	"dica": -8.0, "regar": -6.0,
}
## Efeitos que mudam um pouco de altura a cada vez, para não cansar.
const VARIAR := {"enxada": 0.08, "plantar": 0.06, "colher": 0.05, "clique": 0.04, "colocar": 0.06, "roleta_tique": 0.03}
## Intervalo mínimo entre duas vezes do mesmo efeito, em segundos.
const INTERVALO_MINIMO := 0.05
const VOZES := 10

static var _atual: Som

## O que o jogador escolheu: musica, efeitos e ambiente de 0 a 1, e mudo.
var opcoes: Dictionary = PADROES.duplicate()

var _efeitos: Dictionary = {}
var _vozes: Array[AudioStreamPlayer] = []
var _proxima_voz := 0
var _ultima_vez: Dictionary = {}
var _musica: AudioStreamPlayer
var _ambiente: AudioStreamPlayer
var _caminho_das_opcoes := CAMINHO_DAS_OPCOES
## Quantas vezes cada efeito tocou (para os testes).
var tocados: Dictionary = {}


func _init(caminho_das_opcoes: String = CAMINHO_DAS_OPCOES) -> void:
	_caminho_das_opcoes = caminho_das_opcoes


func _enter_tree() -> void:
	_atual = self


func _exit_tree() -> void:
	if _atual == self:
		_atual = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_criar_barramentos()
	for nome: String in EFEITOS:
		var caminho := PASTA_DOS_EFEITOS + nome + ".wav"
		if ResourceLoader.exists(caminho):
			_efeitos[nome] = load(caminho)
	for i in VOZES:
		var voz := AudioStreamPlayer.new()
		voz.bus = BARRAMENTO_EFEITOS
		add_child(voz)
		_vozes.append(voz)
	_musica = _tocador_em_laco(MUSICA, BARRAMENTO_MUSICA)
	_ambiente = _tocador_em_laco(AMBIENTE, BARRAMENTO_AMBIENTE)
	carregar_opcoes()
	get_tree().node_added.connect(_ao_entrar_no)
	_ligar_botoes(get_tree().root)


## Toca o efeito `nome` (um de EFEITOS). `altura` muda o tom (1 = normal).
static func tocar(nome: String, altura: float = 1.0) -> void:
	if _atual != null:
		_atual._tocar(nome, altura)


## O Som da cena, ou nulo.
static func atual() -> Som:
	return _atual


## Começa a música e o ambiente, subindo o volume devagar.
func comecar_musica() -> void:
	for tocador: AudioStreamPlayer in [_musica, _ambiente]:
		if tocador.playing:
			continue
		tocador.volume_db = -30.0
		tocador.play()
		create_tween().tween_property(tocador, "volume_db", 0.0, 3.0)


func musica_tocando() -> bool:
	return _musica != null and _musica.playing


func definir(chave: String, valor: Variant) -> void:
	if not PADROES.has(chave):
		return
	if chave == "mudo":
		opcoes[chave] = bool(valor)
	else:
		opcoes[chave] = clampf(float(valor), 0.0, 1.0)
	_aplicar()
	salvar_opcoes()


func carregar_opcoes() -> void:
	var arquivo := ConfigFile.new()
	if arquivo.load(_caminho_das_opcoes) == OK:
		for chave: String in PADROES:
			var valor: Variant = arquivo.get_value("som", chave, PADROES[chave])
			opcoes[chave] = bool(valor) if chave == "mudo" else clampf(float(valor), 0.0, 1.0)
	_aplicar()


func salvar_opcoes() -> void:
	var arquivo := ConfigFile.new()
	arquivo.load(_caminho_das_opcoes)
	for chave: String in PADROES:
		arquivo.set_value("som", chave, opcoes[chave])
	arquivo.save(_caminho_das_opcoes)


## Volume em dB de um barramento, para os testes.
static func volume_do_barramento(nome: String) -> float:
	var indice := AudioServer.get_bus_index(nome)
	return AudioServer.get_bus_volume_db(indice) if indice >= 0 else 0.0


# --- Por dentro ---

func _tocar(nome: String, altura: float) -> void:
	if not _efeitos.has(nome):
		return
	var agora := Time.get_ticks_msec() / 1000.0
	if agora - float(_ultima_vez.get(nome, -10.0)) < INTERVALO_MINIMO:
		return
	_ultima_vez[nome] = agora
	tocados[nome] = int(tocados.get(nome, 0)) + 1
	if bool(opcoes["mudo"]):
		return
	var voz := _vozes[_proxima_voz]
	_proxima_voz = (_proxima_voz + 1) % _vozes.size()
	voz.stream = _efeitos[nome]
	voz.volume_db = float(GANHO.get(nome, -6.0))
	var variacao := float(VARIAR.get(nome, 0.0))
	voz.pitch_scale = maxf(0.1, altura * (1.0 + randf_range(-variacao, variacao)))
	voz.play()


func _tocador_em_laco(fluxo: AudioStream, barramento: String) -> AudioStreamPlayer:
	var copia := fluxo.duplicate() as AudioStream
	if copia is AudioStreamOggVorbis:
		(copia as AudioStreamOggVorbis).loop = true
	var tocador := AudioStreamPlayer.new()
	tocador.stream = copia
	tocador.bus = barramento
	add_child(tocador)
	return tocador


## Os barramentos vêm de default_bus_layout.tres. Criar barramento com o jogo
## rodando quebra o som na Web: o Godot monta no Web Audio um laço entre o
## Master e o primeiro barramento novo, e o navegador cala o laço inteiro.
## Isto só cobre quem rodar sem o arquivo (não deve acontecer).
func _criar_barramentos() -> void:
	for nome: String in [BARRAMENTO_MUSICA, BARRAMENTO_EFEITOS, BARRAMENTO_AMBIENTE]:
		if AudioServer.get_bus_index(nome) >= 0:
			continue
		AudioServer.add_bus()
		var indice := AudioServer.bus_count - 1
		AudioServer.set_bus_name(indice, nome)
		AudioServer.set_bus_send(indice, "Master")


func _aplicar() -> void:
	for par: Array in [["musica", BARRAMENTO_MUSICA], ["efeitos", BARRAMENTO_EFEITOS], ["ambiente", BARRAMENTO_AMBIENTE]]:
		var indice := AudioServer.get_bus_index(String(par[1]))
		if indice < 0:
			continue
		var volume := float(opcoes[par[0]])
		AudioServer.set_bus_volume_db(indice, linear_to_db(maxf(volume, 0.0001)))
		AudioServer.set_bus_mute(indice, volume <= 0.001)
	AudioServer.set_bus_mute(0, bool(opcoes["mudo"]))


func _ao_entrar_no(no: Node) -> void:
	if no is BaseButton:
		_ligar_botao(no as BaseButton)


func _ligar_botoes(raiz: Node) -> void:
	for no in raiz.find_children("*", "BaseButton", true, false):
		_ligar_botao(no as BaseButton)


func _ligar_botao(botao: BaseButton) -> void:
	if botao.has_meta("sem_clique") or botao.has_meta("som_ligado"):
		return
	botao.set_meta("som_ligado", true)
	botao.pressed.connect(_ao_apertar.bind(botao))


func _ao_apertar(botao: BaseButton) -> void:
	if is_instance_valid(botao) and not botao.has_meta("sem_clique"):
		tocar("clique")
