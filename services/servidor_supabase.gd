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
## Resultados do HTTPRequest que querem dizer "a internet não respondeu". Os
## outros (corpo que não abre, resposta grande demais...) são defeito nosso ou
## do servidor, e o jogo não deve chamar isso de falta de conexão.
const RESULTADOS_DE_REDE: Array[int] = [
	HTTPRequest.RESULT_CANT_CONNECT,
	HTTPRequest.RESULT_CANT_RESOLVE,
	HTTPRequest.RESULT_CONNECTION_ERROR,
	HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR,
	HTTPRequest.RESULT_NO_RESPONSE,
	HTTPRequest.RESULT_REQUEST_FAILED,
	HTTPRequest.RESULT_TIMEOUT,
]
## Renova o token quando faltar menos que isto para vencer, em segundos.
const FOLGA_DO_TOKEN_S := 90.0
## Onde o Google devolve o jogador no computador: uma porta deste aparelho,
## que o jogo escuta só enquanto espera. Precisa estar na lista de "Redirect
## URLs" do projeto no Supabase.
const PORTA_DO_RETORNO := 53682
## O que se guarda da conta junto da sessão, para saber sem rede.
const CAMPOS_DA_CONTA: Array[String] = ["anonima", "email", "google"]
const CAMINHO_DO_PKCE := "user://conta_google.json"
## Quanto tempo o jogo espera o jogador concluir no navegador, em segundos.
const ESPERA_DO_GOOGLE_S := 180.0
## No celular: de quanto em quanto tempo o jogo pergunta ao servidor se a
## página de retorno já guardou a resposta do Google.
const INTERVALO_DA_BUSCA_S := 2.0
## Página que o navegador mostra quando o Google devolve o jogador.
const PAGINA_DE_RETORNO := "<!doctype html><meta charset=\"utf-8\"><title>Colheita Feliz</title><body style=\"font-family:sans-serif;text-align:center;padding-top:15vh;background:#fbf6ea;color:#4a2e1a\"><h2>Tudo certo!</h2><p>Pode fechar esta aba e voltar para o jogo.</p></body>"

var url := ""
var chave := ""
## Página do site do jogo para onde o Google devolve quem entrou pelo celular
## (site/retorno.html). Vazio = no celular não há entrada com Google.
var pagina_de_retorno := ""
## Só para teste: tempo entre as buscas do retorno.
var intervalo_da_busca_s := INTERVALO_DA_BUSCA_S
var caminho_da_conta := CAMINHO_DA_CONTA
## {"access_token", "refresh_token", "expira_em", "usuario"}
## A última chamada falhou porque a internet não respondeu (e não porque o
## servidor recusou ou mandou algo que o jogo não leu).
var ultima_falha_foi_de_rede := false
var _sessao: Dictionary = {}
var _sessao_lida := false
## Uma renovação de cada vez: quem chega no meio espera a que está em curso.
var _abrindo_sessao := false
var _esperando_google := false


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
	pagina_de_retorno = String(config.get("pagina_de_retorno", ""))


## O id do usuário desta sessão, ou "" se ainda não abriu.
func usuario() -> String:
	return String(_sessao.get("usuario", ""))


func chamar(funcao: String, parametros: Dictionary = {}) -> Dictionary:
	if not await _garantir_sessao():
		return {"ok": false, "erro": _erro_sem_sessao()}
	var resposta := await _pedir("/rest/v1/rpc/" + funcao, parametros, true)
	if int(resposta["codigo"]) == 401:
		# Token recusado: renova uma vez e tenta de novo.
		_sessao["expira_em"] = 0.0
		if not await _garantir_sessao():
			return {"ok": false, "erro": _erro_sem_sessao()}
		resposta = await _pedir("/rest/v1/rpc/" + funcao, parametros, true)
	_avisar_falha_do_servidor(funcao, resposta)
	if int(resposta["codigo"]) == 200:
		return {"ok": true, "dados": resposta["corpo"]}
	return {"ok": false, "erro": _erro_da_resposta(resposta), "detalhe": resposta["corpo"]}


func chamar_funcao(nome: String, corpo: Dictionary = {}) -> Dictionary:
	if not await _garantir_sessao():
		return {"ok": false, "erro": "sem_sessao"}
	var resposta := await _pedir("/functions/v1/" + nome, corpo, true)
	if int(resposta["codigo"]) == 200 and typeof(resposta["corpo"]) == TYPE_DICTIONARY:
		return {"ok": true, "dados": resposta["corpo"]}
	return {"ok": false, "erro": _erro_da_resposta(resposta), "detalhe": resposta["corpo"]}


## "sem_conexao" quando a internet não respondeu; "resposta_ilegivel" quando a
## resposta chegou e o jogo não leu; "cliente_desatualizado" quando o servidor
## não aceita mais esta versão do jogo; "http_N" quando o servidor recusou.
func _erro_da_resposta(resposta: Dictionary) -> String:
	if int(resposta["codigo"]) == 0:
		return "sem_conexao" if bool(resposta.get("rede", true)) else "resposta_ilegivel"
	# O banco recusa a versão velha do jogo com uma exceção de nome conhecido:
	# não é falha, é hora de recarregar.
	var corpo: Variant = resposta.get("corpo")
	if typeof(corpo) == TYPE_DICTIONARY and String(corpo.get("message", "")) == "cliente_desatualizado":
		return "cliente_desatualizado"
	return "http_%d" % int(resposta["codigo"])


## A sessão não abriu: por falta de rede, ou porque o servidor não deixou.
func _erro_sem_sessao() -> String:
	return "sem_conexao" if ultima_falha_foi_de_rede else "sem_sessao"


## Garante um token válido: lê o guardado, renova o que está para vencer ou
## cria a conta anônima. Devolve falso se não deu (sem rede, por exemplo).
func _garantir_sessao() -> bool:
	while _abrindo_sessao:
		await get_tree().process_frame
	_ler_sessao()
	if bool(_sessao.get("saiu", false)):
		# O jogador saiu da conta (ou a sessão venceu): só entra de novo por
		# escolha dele, na tela de saída.
		return false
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
		# O servidor não aceita mais este token. Conta com e-mail ou Google:
		# o jogador entra de novo, sem perder nada. Criar uma conta nova aqui
		# faria parecer que a fazenda sumiu.
		if not bool(_sessao.get("anonima", true)):
			_encerrar(MOTIVO_VENCEU)
			sessao_venceu.emit()
			return false
		# A conta anônima não tem outro jeito de entrar, então começa uma
		# conta nova. O save do aparelho sobe para ela pela migração.
		_sessao = {}
	var nova := await _pedir("/auth/v1/signup", {"data": {}}, false)
	if int(nova["codigo"]) == 200:
		return _guardar_sessao(nova["corpo"])
	return false


func _guardar_sessao(corpo: Variant) -> bool:
	if typeof(corpo) != TYPE_DICTIONARY or String(corpo.get("access_token", "")) == "":
		return false
	var usuario_do_corpo: Variant = corpo.get("user", {})
	var nova := {
		"access_token": String(corpo.get("access_token", "")),
		"refresh_token": String(corpo.get("refresh_token", "")),
		"expira_em": Time.get_unix_time_from_system() + float(corpo.get("expires_in", 3600)),
		"usuario": String(usuario_do_corpo.get("id", "")) if typeof(usuario_do_corpo) == TYPE_DICTIONARY else "",
	}
	if typeof(usuario_do_corpo) == TYPE_DICTIONARY and usuario_do_corpo.has("is_anonymous"):
		var resumo := _resumo_da_conta(usuario_do_corpo)
		for campo: String in CAMPOS_DA_CONTA:
			nova[campo] = resumo[campo]
	elif nova["usuario"] == String(_sessao.get("usuario", "")):
		# Resposta sem os dados da conta: vale o que já se sabia dela.
		for campo: String in CAMPOS_DA_CONTA:
			if _sessao.has(campo):
				nova[campo] = _sessao[campo]
	_sessao = nova
	_gravar_sessao()
	return true


func _gravar_sessao() -> void:
	var arquivo := FileAccess.open(caminho_da_conta, FileAccess.WRITE)
	if arquivo != null:
		arquivo.store_string(JSON.stringify(_sessao))
		arquivo.close()


func _ler_sessao() -> void:
	if not _sessao_lida:
		_sessao_lida = true
		_sessao = _ler_conta()


func esquecer_sessao() -> void:
	_sessao = {}
	_sessao_lida = true
	if FileAccess.file_exists(caminho_da_conta):
		DirAccess.remove_absolute(caminho_da_conta)


## A sessão acabou e fica marcada no aparelho: o jogo abre na tela de saída
## até o jogador entrar de novo ou escolher jogar como convidado.
func _encerrar(motivo: String) -> void:
	_sessao = {"saiu": true, "motivo": motivo}
	_sessao_lida = true
	_gravar_sessao()


func encerrada() -> String:
	_ler_sessao()
	return String(_sessao.get("motivo", MOTIVO_SAIU)) if bool(_sessao.get("saiu", false)) else ""


func sair() -> Dictionary:
	_ler_sessao()
	if String(_sessao.get("access_token", "")) != "":
		# Avisa o servidor para invalidar esta sessão. Sem rede, a sessão do
		# aparelho é esquecida do mesmo jeito.
		await _pedir("/auth/v1/logout?scope=local", {}, true)
	_encerrar(MOTIVO_SAIU)
	return {"ok": true}


func conta_guardada() -> Dictionary:
	_ler_sessao()
	if bool(_sessao.get("saiu", false)):
		return {}
	if String(_sessao.get("access_token", "")) == "":
		# Sem sessão guardada, a próxima chamada cria a conta de convidado.
		return {"anonima": true, "email": "", "google": false}
	if not _sessao.has("anonima"):
		return {}
	return {"anonima": bool(_sessao["anonima"]), "email": String(_sessao.get("email", "")), "google": bool(_sessao.get("google", false))}


# --- Conta: e-mail e Google ---

func _ready() -> void:
	# Na Web, o Google devolve o jogador para a página do jogo com um código
	# no endereço. Conclui a entrada antes de qualquer outra chamada.
	if OS.has_feature("web"):
		_concluir_retorno_na_web()


func conta() -> Dictionary:
	if not await _garantir_sessao():
		return {"ok": false, "erro": "sem_conexao"}
	var resposta := await _pedir("/auth/v1/user", {}, true, HTTPClient.METHOD_GET)
	if int(resposta["codigo"]) != 200 or typeof(resposta["corpo"]) != TYPE_DICTIONARY:
		return _erro_da_conta(resposta)
	var resumo := _resumo_da_conta(resposta["corpo"])
	# Guarda o que se sabe da conta: na próxima abertura o jogo já diz se a
	# sessão é de convidado, mesmo antes de falar com o servidor.
	var mudou := false
	for campo: String in CAMPOS_DA_CONTA:
		if _sessao.get(campo) != resumo[campo]:
			_sessao[campo] = resumo[campo]
			mudou = true
	if mudou:
		_gravar_sessao()
	return resumo


func pedir_codigo(email: String, modo: String) -> Dictionary:
	var resposta: Dictionary
	if modo == MODO_VINCULAR:
		if not await _garantir_sessao():
			return {"ok": false, "erro": "sem_conexao"}
		resposta = await _pedir("/auth/v1/user", {"email": email}, true, HTTPClient.METHOD_PUT)
	else:
		# Quem ainda tem a fazenda de convidado só entra em conta que já
		# existe: não cria uma conta nova pelo e-mail. Depois de sair não há
		# fazenda no aparelho, então o e-mail novo começa uma conta.
		resposta = await _pedir("/auth/v1/otp", {"email": email, "create_user": encerrada() != ""}, false)
	if int(resposta["codigo"]) == 200:
		return {"ok": true}
	return _erro_da_conta(resposta)


func confirmar_codigo(email: String, codigo: String, modo: String) -> Dictionary:
	var tipo := "email_change" if modo == MODO_VINCULAR else "email"
	var resposta := await _pedir("/auth/v1/verify", {"type": tipo, "email": email, "token": codigo.strip_edges()}, false)
	if int(resposta["codigo"]) != 200:
		return _erro_da_conta(resposta)
	var antes := usuario()
	if not _guardar_sessao(resposta["corpo"]):
		return {"ok": false, "erro": "outro"}
	if usuario() != antes:
		conta_trocada.emit()
	return {"ok": true}


func usar_google(modo: String) -> Dictionary:
	if _esperando_google:
		return {"ok": false, "erro": "google_em_andamento"}
	if _no_celular() and pagina_de_retorno == "" and modo == MODO_ENTRAR:
		# Sem a página de retorno, o celular não recebe a resposta do Google.
		return {"ok": false, "erro": "google_so_no_computador"}
	_esperando_google = true
	var resultado: Dictionary
	if modo == MODO_VINCULAR:
		resultado = await _vincular_google()
	else:
		resultado = await _entrar_com_google()
	_esperando_google = false
	return resultado


func cancelar_google() -> void:
	_esperando_google = false


## Liga o Google à conta atual. O vínculo acontece no servidor quando o
## jogador conclui no navegador; o jogo só fica perguntando se já aconteceu.
func _vincular_google() -> Dictionary:
	if not await _garantir_sessao():
		return {"ok": false, "erro": "sem_conexao"}
	var caminho := "/auth/v1/user/identities/authorize?provider=google&skip_http_redirect=true&redirect_to=" + _retorno().uri_encode()
	var resposta := await _pedir(caminho, {}, true, HTTPClient.METHOD_GET)
	if int(resposta["codigo"]) != 200 or typeof(resposta["corpo"]) != TYPE_DICTIONARY or String(resposta["corpo"].get("url", "")) == "":
		return _erro_da_conta(resposta)
	var retorno := _abrir_retorno()
	_abrir_navegador(String(resposta["corpo"]["url"]))
	var limite := Time.get_ticks_msec() + int(ESPERA_DO_GOOGLE_S * 1000.0)
	var proxima := Time.get_ticks_msec() + 3000
	var resultado := {"ok": false, "erro": "google_sem_resposta"}
	while _esperando_google and Time.get_ticks_msec() < limite:
		await get_tree().process_frame
		var chegou := _ler_retorno(retorno)
		if chegou.has("error_code") or chegou.has("error"):
			resultado = {"ok": false, "erro": String(chegou.get("error_code", chegou.get("error", "outro")))}
			break
		if not chegou.is_empty() or Time.get_ticks_msec() >= proxima:
			proxima = Time.get_ticks_msec() + 3000
			var agora := await conta()
			if agora.get("ok", false) and agora.get("google", false):
				resultado = {"ok": true}
				break
	_fechar_retorno(retorno)
	if not _esperando_google and not resultado["ok"]:
		return {"ok": false, "erro": "cancelado"}
	if resultado["ok"]:
		# O token antigo ainda diz que a conta é anônima: pega um novo.
		_sessao["expira_em"] = 0.0
		await _garantir_sessao()
	return resultado


## Entra numa conta que já existe pelo Google. O navegador volta com um código,
## que o jogo troca pela sessão.
func _entrar_com_google() -> Dictionary:
	var segredo := _texto_aleatorio(64)
	var desafio := Marshalls.raw_to_base64(segredo.sha256_buffer()).replace("+", "-").replace("/", "_").replace("=", "")
	var estado := _texto_aleatorio(48)
	var volta := _retorno()
	if _usa_pagina_de_retorno():
		volta = "%s?e=%s" % [pagina_de_retorno, estado]
	var endereco := "%s/auth/v1/authorize?provider=google&redirect_to=%s&code_challenge=%s&code_challenge_method=s256" % [
		url, volta.uri_encode(), desafio,
	]
	if OS.has_feature("web"):
		# A página do jogo sai para o Google e volta; o segredo espera no disco.
		var arquivo := FileAccess.open(CAMINHO_DO_PKCE, FileAccess.WRITE)
		if arquivo != null:
			arquivo.store_string(JSON.stringify({"segredo": segredo}))
			arquivo.close()
		JavaScriptBridge.eval("window.location.href = %s;" % JSON.stringify(endereco))
		return {"ok": false, "erro": "saindo_para_o_google"}
	if _usa_pagina_de_retorno():
		_abrir_navegador(endereco)
		return await _esperar_retorno_pela_pagina(estado, segredo)
	var retorno := _abrir_retorno()
	if retorno == null:
		return {"ok": false, "erro": "outro"}
	_abrir_navegador(endereco)
	var limite := Time.get_ticks_msec() + int(ESPERA_DO_GOOGLE_S * 1000.0)
	var chegou: Dictionary = {}
	while _esperando_google and Time.get_ticks_msec() < limite and chegou.is_empty():
		await get_tree().process_frame
		chegou = _ler_retorno(retorno)
		if chegou.has("vazio"):
			chegou = {}
	_fechar_retorno(retorno)
	if chegou.is_empty():
		return {"ok": false, "erro": "cancelado" if not _esperando_google else "google_sem_resposta"}
	if String(chegou.get("code", "")) == "":
		return {"ok": false, "erro": String(chegou.get("error_code", chegou.get("error", "outro")))}
	return await _trocar_codigo(String(chegou["code"]), segredo)


## No celular: o navegador volta para a página do site, que guarda o código
## no servidor. O jogo pergunta por ele até chegar, o jogador desistir ou o
## tempo acabar. Com o jogo em segundo plano o laço fica parado; por isso há
## uma última busca depois do prazo, para quem demorou no navegador.
func _esperar_retorno_pela_pagina(estado: String, segredo: String) -> Dictionary:
	var limite := Time.get_ticks_msec() + int(ESPERA_DO_GOOGLE_S * 1000.0)
	var proxima := Time.get_ticks_msec() + int(intervalo_da_busca_s * 1000.0)
	var ultima := false
	while _esperando_google and not ultima:
		await get_tree().process_frame
		if Time.get_ticks_msec() < proxima:
			continue
		ultima = Time.get_ticks_msec() >= limite
		proxima = Time.get_ticks_msec() + int(intervalo_da_busca_s * 1000.0)
		var resposta := await _pedir("/rest/v1/rpc/buscar_retorno_do_login", {"p_estado": estado}, false)
		if int(resposta["codigo"]) != 200 or typeof(resposta["corpo"]) != TYPE_DICTIONARY:
			# Sem rede ou servidor fora: tenta de novo na próxima volta.
			continue
		var chegou: Dictionary = resposta["corpo"]
		if not bool(chegou.get("chegou", false)):
			continue
		if String(chegou.get("codigo", "")) == "":
			var erro := String(chegou.get("erro", ""))
			return {"ok": false, "erro": erro if erro != "" else "outro"}
		return await _trocar_codigo(String(chegou["codigo"]), segredo)
	return {"ok": false, "erro": "cancelado" if not _esperando_google else "google_sem_resposta"}


func _trocar_codigo(codigo: String, segredo: String) -> Dictionary:
	var resposta := await _pedir("/auth/v1/token?grant_type=pkce", {"auth_code": codigo, "code_verifier": segredo}, false)
	if int(resposta["codigo"]) != 200:
		return _erro_da_conta(resposta)
	# O Supabase cria uma conta na hora para um Google que nunca entrou. Quem
	# escolheu "Já tenho conta" não quer uma fazenda zerada: recusa e mantém a
	# sessão deste aparelho. A conta vazia fica sem uso no servidor.
	# Depois de sair não há fazenda no aparelho: aí a conta nova é bem-vinda.
	if _conta_recem_criada(resposta["corpo"]) and encerrada() == "":
		return {"ok": false, "erro": "google_sem_conta"}
	_ler_sessao()
	var antes := usuario()
	if not _guardar_sessao(resposta["corpo"]):
		return {"ok": false, "erro": "outro"}
	if usuario() != antes:
		conta_trocada.emit()
	return {"ok": true}


## A conta desta resposta nasceu neste mesmo login (criada e usada pela
## primeira vez no mesmo instante).
func _conta_recem_criada(corpo: Variant) -> bool:
	if typeof(corpo) != TYPE_DICTIONARY or typeof(corpo.get("user")) != TYPE_DICTIONARY:
		return false
	var usuario_do_corpo: Dictionary = corpo["user"]
	var criada := String(usuario_do_corpo.get("created_at", "")).left(19)
	var entrou := String(usuario_do_corpo.get("last_sign_in_at", "")).left(19)
	if criada.length() < 19 or entrou.length() < 19:
		return false
	var diferenca := Time.get_unix_time_from_datetime_string(entrou) - Time.get_unix_time_from_datetime_string(criada)
	return absf(float(diferenca)) <= 10.0


## Na Web: se a página abriu com "?code=" e há um segredo guardado, conclui a
## entrada com Google e limpa o endereço.
func _concluir_retorno_na_web() -> void:
	if not FileAccess.file_exists(CAMINHO_DO_PKCE):
		return
	var guardado: Variant = JSON.parse_string(FileAccess.get_file_as_string(CAMINHO_DO_PKCE))
	DirAccess.remove_absolute(CAMINHO_DO_PKCE)
	var codigo: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('code') || ''")
	if typeof(guardado) != TYPE_DICTIONARY or String(codigo) == "":
		return
	JavaScriptBridge.eval("window.history.replaceState({}, '', window.location.pathname);")
	_abrindo_sessao = true
	resultado_do_retorno = await _trocar_codigo(String(codigo), String(guardado.get("segredo", "")))
	_abrindo_sessao = false
	retorno_concluido.emit()


## Para onde o Google devolve o jogador.
func _retorno() -> String:
	if OS.has_feature("web"):
		return String(JavaScriptBridge.eval("window.location.origin + window.location.pathname"))
	if _usa_pagina_de_retorno():
		# Vínculo pelo celular: a página só diz para voltar ao jogo.
		return pagina_de_retorno + "?v=1"
	return "http://127.0.0.1:%d/" % PORTA_DO_RETORNO


## Android e iOS: nem Web, nem computador.
func _no_celular() -> bool:
	return not OS.has_feature("web") and not OS.has_feature("pc")


func _usa_pagina_de_retorno() -> bool:
	return _no_celular() and pagina_de_retorno != ""


func _abrir_navegador(endereco: String) -> void:
	OS.shell_open(endereco)


## Começa a escutar a porta de retorno (só no computador). Nulo se não deu.
func _abrir_retorno() -> TCPServer:
	if OS.has_feature("web") or _no_celular():
		return null
	var servidor := TCPServer.new()
	if servidor.listen(PORTA_DO_RETORNO, "127.0.0.1") != OK:
		return null
	return servidor


func _fechar_retorno(servidor: TCPServer) -> void:
	if servidor != null:
		servidor.stop()


## Atende o navegador, se ele chegou, e devolve os parâmetros do endereço
## (por exemplo {"code": ...}). Vazio se ninguém chegou ainda.
func _ler_retorno(servidor: TCPServer) -> Dictionary:
	if servidor == null or not servidor.is_connection_available():
		return {}
	var conexao := servidor.take_connection()
	var limite := Time.get_ticks_msec() + 1500
	var texto := ""
	while Time.get_ticks_msec() < limite and not texto.contains("\r\n"):
		conexao.poll()
		var disponiveis := conexao.get_available_bytes()
		if disponiveis > 0:
			texto += conexao.get_utf8_string(disponiveis)
		else:
			OS.delay_msec(5)
	var corpo := PAGINA_DE_RETORNO.to_utf8_buffer()
	conexao.put_data(("HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % corpo.size()).to_utf8_buffer())
	conexao.put_data(corpo)
	conexao.disconnect_from_host()
	# Primeira linha: "GET /?code=abc HTTP/1.1".
	var partes := texto.get_slice("\r\n", 0).split(" ")
	if partes.size() < 2 or not partes[1].contains("?"):
		# O navegador pediu outra coisa (o ícone da página, por exemplo).
		return {"vazio": true} if partes.size() >= 2 and partes[1] == "/" else {}
	var parametros: Dictionary = {}
	for par in partes[1].get_slice("?", 1).split("&"):
		parametros[par.get_slice("=", 0)] = par.get_slice("=", 1).uri_decode()
	return parametros


func _texto_aleatorio(tamanho: int) -> String:
	var letras := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
	var bytes := Crypto.new().generate_random_bytes(tamanho)
	var texto := ""
	for byte in bytes:
		texto += letras[byte % letras.length()]
	return texto


func _resumo_da_conta(usuario_do_servidor: Dictionary) -> Dictionary:
	var google := false
	var identidades: Variant = usuario_do_servidor.get("identities", [])
	if typeof(identidades) == TYPE_ARRAY:
		for identidade: Variant in identidades:
			if typeof(identidade) == TYPE_DICTIONARY and String(identidade.get("provider", "")) == "google":
				google = true
	return {
		"ok": true,
		"anonima": bool(usuario_do_servidor.get("is_anonymous", false)),
		"email": String(usuario_do_servidor.get("email", "")),
		"email_a_confirmar": String(usuario_do_servidor.get("new_email", "")),
		"google": google,
	}


## Traduz uma resposta de erro do Supabase num código curto.
func _erro_da_conta(resposta: Dictionary) -> Dictionary:
	if int(resposta["codigo"]) == 0:
		return {"ok": false, "erro": "sem_conexao"}
	var corpo: Variant = resposta["corpo"]
	var codigo := String(corpo.get("error_code", "")) if typeof(corpo) == TYPE_DICTIONARY else ""
	if codigo == "" and int(resposta["codigo"]) == 429:
		codigo = "over_request_rate_limit"
	return {"ok": false, "erro": codigo if codigo != "" else "outro"}


func _ler_conta() -> Dictionary:
	if not FileAccess.file_exists(caminho_da_conta):
		return {}
	var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho_da_conta))
	return dados if typeof(dados) == TYPE_DICTIONARY else {}


## Um pedido com JSON (POST, se não disser outro método). Devolve {"codigo",
## "corpo"}; código 0 quer dizer que a resposta não chegou.
func _pedir(caminho: String, corpo: Dictionary, com_token: bool, metodo: int = HTTPClient.METHOD_POST) -> Dictionary:
	var pedido := HTTPRequest.new()
	pedido.timeout = TEMPO_LIMITE_S
	# Na Web quem descompacta é o navegador: o corpo já chega aberto, mas o
	# cabeçalho Content-Encoding: gzip continua lá. Com accept_gzip ligado o
	# Godot tenta abrir de novo, falha (RESULT_BODY_DECOMPRESS_FAILED) e toda
	# resposta grande (entrar, aplicar_operacoes) parecia falta de rede.
	pedido.accept_gzip = not OS.has_feature("web")
	add_child(pedido)
	var cabecalhos := PackedStringArray(["apikey: " + chave, "Content-Type: application/json"])
	if com_token:
		cabecalhos.append("Authorization: Bearer " + String(_sessao.get("access_token", "")))
	var envio := "" if metodo == HTTPClient.METHOD_GET else JSON.stringify(corpo)
	var erro := pedido.request(url + caminho, cabecalhos, metodo, envio)
	if erro != OK:
		pedido.queue_free()
		ultima_falha_foi_de_rede = true
		return {"codigo": 0, "corpo": null, "rede": true}
	var resposta: Array = await pedido.request_completed
	pedido.queue_free()
	var resultado := int(resposta[0])
	if resultado != HTTPRequest.RESULT_SUCCESS:
		var de_rede := resultado in RESULTADOS_DE_REDE
		ultima_falha_foi_de_rede = de_rede
		if not de_rede:
			# A resposta chegou, mas o jogo não conseguiu ler: é defeito, não
			# falta de internet. Vai para a telemetria.
			_avisar_resposta_ilegivel(caminho, resultado)
		return {"codigo": 0, "corpo": null, "rede": de_rede}
	ultima_falha_foi_de_rede = false
	var texto := (resposta[3] as PackedByteArray).get_string_from_utf8()
	var json := JSON.new()
	var lido: Variant = json.data if json.parse(texto) == OK else null
	return {"codigo": int(resposta[1]), "corpo": lido, "rede": false}


func _avisar_resposta_ilegivel(caminho: String, resultado: int) -> void:
	if caminho.contains("/registrar_"):
		return
	var telemetria := get_node_or_null("/root/Telemetria")
	if telemetria != null:
		telemetria.erro("resposta ilegível em %s (HTTPRequest result %d)" % [caminho.get_slice("?", 0), resultado], "servidor:resposta", "rede")


## Falha do lado do servidor (4xx fora a sessão vencida, 5xx) vira erro na
## telemetria: é o monitor do servidor visto do jogo. Sem rede (código 0) não
## conta. As chamadas da própria telemetria ficam de fora, para não dar volta.
func _avisar_falha_do_servidor(funcao: String, resposta: Dictionary) -> void:
	var codigo := int(resposta["codigo"])
	if codigo < 400 or codigo == 401 or funcao.begins_with("registrar_"):
		return
	if _erro_da_resposta(resposta) == "cliente_desatualizado":
		return
	var telemetria := get_node_or_null("/root/Telemetria")
	if telemetria != null:
		var detalhe := JSON.stringify(resposta["corpo"]).left(300)
		telemetria.erro("rpc %s devolveu HTTP %d: %s" % [funcao, codigo, detalhe], "servidor:" + funcao, "rede")
