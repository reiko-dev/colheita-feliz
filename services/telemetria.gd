extends Node
## Telemetria do jogo: eventos de analytics e erros do cliente, enviados em
## lote para o servidor (funções registrar_eventos e registrar_erros).
##
## Fica como autoload ("Telemetria") para pegar erros desde o primeiro quadro.
## Até a cena entregar o servidor com `conectar`, tudo espera na memória, com
## limite; sem servidor (testes, `--offline`, demonstração) nada sai do aparelho.
##
## O que o jogador faz na fazenda NÃO passa por aqui: o funil e a retenção saem
## do livro de operações do servidor. Aqui entra só o que o servidor não vê
## (abrir o jogo, tempo de carga, janelas, erros).
##
## Liga e desliga por data/operacao.json. A versão, o commit e o ambiente vêm
## de data/build.json, que o CI grava no build.

const CAMINHO_DA_CONFIG := "res://data/operacao.json"
const CAMINHO_DO_BUILD := "res://data/build.json"
## Quantos itens esperam na memória, no máximo. O que passa disso é descartado.
const MAX_EVENTOS_NA_FILA := 200
const MAX_ERROS_DISTINTOS := 50
const POR_LOTE := 50

var analytics_ligado := true
var erros_ligado := true
var envio_a_cada_s := 30.0
var sessao := ""
var plataforma := ""
var versao := "dev"
var commit := ""
var ambiente := "local"

var _servidor: Servidor
var _eventos: Array = []
var _enviando := false
var _desde_o_ultimo_envio := 0.0
var _coletor: _Coletor


func _init() -> void:
	sessao = "%d-%08x" % [int(Time.get_unix_time_from_system()), randi()]
	plataforma = _plataforma()
	_ler_config()
	if erros_ligado:
		_coletor = _Coletor.new()
		OS.add_logger(_coletor)


func _exit_tree() -> void:
	if _coletor != null:
		OS.remove_logger(_coletor)
		_coletor = null


## A cena entrega o servidor quando ele existe. A partir daí os lotes sobem.
func conectar(servidor: Servidor) -> void:
	_servidor = servidor
	evento("sessao_inicio", {
		"carregou_ms": Time.get_ticks_msec(),
		"ambiente": ambiente,
		"commit": commit,
		"tela": "%dx%d" % [DisplayServer.screen_get_size().x, DisplayServer.screen_get_size().y],
	})
	enviar_agora()


func conectado() -> bool:
	return _servidor != null


## Registra um evento. `nome` em minúsculas com sublinhado; `props` pequeno.
func evento(nome: String, props: Dictionary = {}) -> void:
	if not analytics_ligado:
		return
	if _eventos.size() >= MAX_EVENTOS_NA_FILA:
		return
	_eventos.append({"nome": nome, "props": props})


## Itens esperando para subir (para os testes e para o diagnóstico).
func eventos_na_fila() -> int:
	return _eventos.size()


func erros_na_fila() -> int:
	return _coletor.pendentes() if _coletor != null else 0


## Registra um erro conhecido pelo jogo (rede, recusa inesperada), sem
## passar pelo log do motor.
func erro(mensagem: String, origem: String = "", tipo: String = "erro") -> void:
	if _coletor != null:
		_coletor.guardar(tipo, mensagem, origem, "")


func _process(delta: float) -> void:
	if _servidor == null:
		return
	_desde_o_ultimo_envio += delta
	if _desde_o_ultimo_envio >= envio_a_cada_s or _eventos.size() >= POR_LOTE:
		enviar_agora()


func _notification(o_que: int) -> void:
	# No celular o jogo pode morrer em segundo plano: manda o que tem ao sair.
	if _servidor == null:
		return
	if o_que == NOTIFICATION_APPLICATION_PAUSED:
		evento("sessao_pausa", {"segundos": int(Time.get_ticks_msec() / 1000.0)})
		enviar_agora()
	elif o_que == NOTIFICATION_APPLICATION_FOCUS_OUT:
		enviar_agora()


## Manda os lotes pendentes. Uma chamada de cada vez; o que falhar volta para
## a fila e sobe no próximo envio.
func enviar_agora() -> void:
	if _servidor == null or _enviando:
		return
	_enviando = true
	_desde_o_ultimo_envio = 0.0
	var base := {"sessao": sessao, "plataforma": plataforma, "versao": versao}

	if not _eventos.is_empty():
		var lote := _eventos.slice(0, POR_LOTE)
		var pedido := base.duplicate()
		pedido["eventos"] = lote
		var resposta: Dictionary = await _servidor.chamar("registrar_eventos", {"p_lote": pedido})
		if resposta.get("ok", false):
			_eventos = _eventos.slice(lote.size())

	if _coletor != null and _coletor.pendentes() > 0:
		var erros := _coletor.tirar(20)
		var pedido := base.duplicate()
		pedido["erros"] = erros
		var resposta: Dictionary = await _servidor.chamar("registrar_erros", {"p_lote": pedido})
		if not resposta.get("ok", false):
			_coletor.devolver(erros)

	_enviando = false


func _ler_config() -> void:
	if FileAccess.file_exists(CAMINHO_DA_CONFIG):
		var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(CAMINHO_DA_CONFIG))
		if typeof(dados) == TYPE_DICTIONARY:
			analytics_ligado = bool(dados.get("analytics", true))
			erros_ligado = bool(dados.get("erros", true))
			envio_a_cada_s = maxf(5.0, float(dados.get("envio_a_cada_s", 30.0)))
	versao = String(ProjectSettings.get_setting("application/config/version", "dev"))
	if versao == "":
		versao = "dev"
	if FileAccess.file_exists(CAMINHO_DO_BUILD):
		var build: Variant = JSON.parse_string(FileAccess.get_file_as_string(CAMINHO_DO_BUILD))
		if typeof(build) == TYPE_DICTIONARY:
			versao = String(build.get("versao", versao))
			commit = String(build.get("commit", ""))
			ambiente = String(build.get("ambiente", ambiente))


static func _plataforma() -> String:
	if OS.has_feature("web"):
		if OS.has_feature("web_android") or OS.has_feature("web_ios"):
			return "web_movel"
		return "web"
	return OS.get_name().to_lower()


## Recebe os erros e avisos do motor e dos scripts. O motor pode chamar de
## qualquer thread, então tudo passa por um Mutex, e nada aqui pode imprimir
## (imprimir chamaria o coletor de novo).
class _Coletor:
	extends Logger

	const TIPOS := ["erro", "aviso", "script", "shader"]
	var _trava := Mutex.new()
	## chave -> {"tipo", "mensagem", "origem", "pilha", "vezes"}
	var _guardados: Dictionary = {}
	## Chaves já enviadas nesta sessão: a repetição só soma na contagem.
	var _ordem: Array = []

	func _log_error(funcao: String, arquivo: String, linha: int, codigo: String, explicacao: String,
			_editor: bool, tipo_do_erro: int, pilhas: Array[ScriptBacktrace]) -> void:
		# Avisos do motor são muitos e quase nunca afetam o jogador.
		if tipo_do_erro == ERROR_TYPE_WARNING:
			return
		var mensagem := explicacao if explicacao != "" else codigo
		var pilha := ""
		for p in pilhas:
			if p != null and not p.is_empty():
				pilha += p.format()
		var tipo: String = TIPOS[tipo_do_erro] if tipo_do_erro >= 0 and tipo_do_erro < TIPOS.size() else "erro"
		guardar(tipo, mensagem, "%s:%d %s" % [arquivo, linha, funcao], pilha)

	func guardar(tipo: String, mensagem: String, origem: String, pilha: String) -> void:
		var chave := "%s|%s|%s" % [tipo, mensagem.left(200), origem]
		_trava.lock()
		if _guardados.has(chave):
			_guardados[chave]["vezes"] += 1
		elif _guardados.size() < MAX_ERROS_DISTINTOS:
			_guardados[chave] = {
				"tipo": tipo, "mensagem": mensagem.left(1000), "origem": origem.left(300),
				"pilha": pilha.left(4000), "vezes": 1,
			}
			_ordem.append(chave)
		_trava.unlock()

	func pendentes() -> int:
		_trava.lock()
		var total := _ordem.size()
		_trava.unlock()
		return total

	## Tira até `quantos` erros para enviar.
	func tirar(quantos: int) -> Array:
		_trava.lock()
		var saem := _ordem.slice(0, quantos)
		_ordem = _ordem.slice(saem.size())
		var lista: Array = []
		for chave in saem:
			lista.append(_guardados[chave])
			_guardados.erase(chave)
		_trava.unlock()
		return lista

	## O envio falhou: os erros voltam para a fila.
	func devolver(lista: Array) -> void:
		for item in lista:
			var chave := "%s|%s|%s" % [item["tipo"], String(item["mensagem"]).left(200), item["origem"]]
			_trava.lock()
			if _guardados.has(chave):
				_guardados[chave]["vezes"] += int(item["vezes"])
			elif _guardados.size() < MAX_ERROS_DISTINTOS:
				_guardados[chave] = item
				_ordem.append(chave)
			_trava.unlock()
