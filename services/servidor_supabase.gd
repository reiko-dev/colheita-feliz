class_name ServidorSupabase
extends Servidor
## O servidor de verdade: Supabase por HTTP.
##
## Cuida da sessão sozinho. No primeiro acesso cria uma conta anônima; depois
## guarda os tokens em user:// e renova quando estão para vencer. A URL e a
## chave vêm de data/servidor.json. A chave é a pública do projeto: ela só
## identifica o projeto, e quem protege os dados são as regras do banco.

const CAMINHO_DA_CONFIG := "res://data/servidor.json"
const CAMINHO_DA_CONTA := "user://conta.json"
const TEMPO_LIMITE_S := 15.0
## Renova o token quando faltar menos que isto para vencer, em segundos.
const FOLGA_DO_TOKEN_S := 90.0

var url := ""
var chave := ""
var caminho_da_conta := CAMINHO_DA_CONTA
## {"access_token", "refresh_token", "expira_em", "usuario"}
var _sessao: Dictionary = {}
var _sessao_lida := false
## Uma renovação de cada vez: quem chega no meio espera a que está em curso.
var _abrindo_sessao := false


## Lê data/servidor.json. Devolve um dicionário vazio se o arquivo não existe
## ou não tem URL e chave: aí o jogo roda só no aparelho.
static func ler_config(caminho: String = CAMINHO_DA_CONFIG) -> Dictionary:
	if not FileAccess.file_exists(caminho):
		return {}
	var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	if typeof(dados) != TYPE_DICTIONARY:
		return {}
	if String(dados.get("url", "")) == "" or String(dados.get("chave_publica", "")) == "":
		return {}
	return dados


func _init(config: Dictionary = {}) -> void:
	url = String(config.get("url", "")).trim_suffix("/")
	chave = String(config.get("chave_publica", ""))


## O id do usuário desta sessão, ou "" se ainda não abriu.
func usuario() -> String:
	return String(_sessao.get("usuario", ""))


func chamar(funcao: String, parametros: Dictionary = {}) -> Dictionary:
	if not await _garantir_sessao():
		return {"ok": false, "erro": "sem_sessao"}
	var resposta := await _pedir("/rest/v1/rpc/" + funcao, parametros, true)
	if int(resposta["codigo"]) == 401:
		# Token recusado: renova uma vez e tenta de novo.
		_sessao["expira_em"] = 0.0
		if not await _garantir_sessao():
			return {"ok": false, "erro": "sem_sessao"}
		resposta = await _pedir("/rest/v1/rpc/" + funcao, parametros, true)
	if int(resposta["codigo"]) == 200:
		return {"ok": true, "dados": resposta["corpo"]}
	return {"ok": false, "erro": "http_%d" % int(resposta["codigo"]), "detalhe": resposta["corpo"]}


## Garante um token válido: lê o guardado, renova o que está para vencer ou
## cria a conta anônima. Devolve falso se não deu (sem rede, por exemplo).
func _garantir_sessao() -> bool:
	while _abrindo_sessao:
		await get_tree().process_frame
	if not _sessao_lida:
		_sessao_lida = true
		_sessao = _ler_conta()
	var agora := Time.get_unix_time_from_system()
	if String(_sessao.get("access_token", "")) != "" and float(_sessao.get("expira_em", 0.0)) - FOLGA_DO_TOKEN_S > agora:
		return true
	_abrindo_sessao = true
	var abriu := await _abrir_sessao()
	_abrindo_sessao = false
	return abriu


func _abrir_sessao() -> bool:
	var renovacao := String(_sessao.get("refresh_token", ""))
	if renovacao != "":
		var renovada := await _pedir("/auth/v1/token?grant_type=refresh_token", {"refresh_token": renovacao}, false)
		var codigo := int(renovada["codigo"])
		if codigo == 200:
			return _guardar_sessao(renovada["corpo"])
		if codigo == 0 or codigo >= 500 or codigo == 429:
			# Sem rede ou servidor ocupado: a sessão continua valendo, tenta depois.
			return false
		# O servidor não aceita mais este token. A conta anônima não tem outro
		# jeito de entrar, então começa uma conta nova. O save do aparelho
		# sobe para ela pela migração.
		_sessao = {}
	var nova := await _pedir("/auth/v1/signup", {"data": {}}, false)
	if int(nova["codigo"]) == 200:
		return _guardar_sessao(nova["corpo"])
	return false


func _guardar_sessao(corpo: Variant) -> bool:
	if typeof(corpo) != TYPE_DICTIONARY or String(corpo.get("access_token", "")) == "":
		return false
	var usuario_do_corpo: Variant = corpo.get("user", {})
	_sessao = {
		"access_token": String(corpo.get("access_token", "")),
		"refresh_token": String(corpo.get("refresh_token", "")),
		"expira_em": Time.get_unix_time_from_system() + float(corpo.get("expires_in", 3600)),
		"usuario": String(usuario_do_corpo.get("id", "")) if typeof(usuario_do_corpo) == TYPE_DICTIONARY else "",
	}
	var arquivo := FileAccess.open(caminho_da_conta, FileAccess.WRITE)
	if arquivo != null:
		arquivo.store_string(JSON.stringify(_sessao))
		arquivo.close()
	return true


func _ler_conta() -> Dictionary:
	if not FileAccess.file_exists(caminho_da_conta):
		return {}
	var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho_da_conta))
	return dados if typeof(dados) == TYPE_DICTIONARY else {}


## Um POST com JSON. Devolve {"codigo", "corpo"}; código 0 quer dizer que a
## resposta não chegou.
func _pedir(caminho: String, corpo: Dictionary, com_token: bool) -> Dictionary:
	var pedido := HTTPRequest.new()
	pedido.timeout = TEMPO_LIMITE_S
	add_child(pedido)
	var cabecalhos := PackedStringArray(["apikey: " + chave, "Content-Type: application/json"])
	if com_token:
		cabecalhos.append("Authorization: Bearer " + String(_sessao.get("access_token", "")))
	var erro := pedido.request(url + caminho, cabecalhos, HTTPClient.METHOD_POST, JSON.stringify(corpo))
	if erro != OK:
		pedido.queue_free()
		return {"codigo": 0, "corpo": null}
	var resposta: Array = await pedido.request_completed
	pedido.queue_free()
	if int(resposta[0]) != HTTPRequest.RESULT_SUCCESS:
		return {"codigo": 0, "corpo": null}
	var texto := (resposta[3] as PackedByteArray).get_string_from_utf8()
	var json := JSON.new()
	var lido: Variant = json.data if json.parse(texto) == OK else null
	return {"codigo": int(resposta[1]), "corpo": lido}
