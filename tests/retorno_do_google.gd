extends SceneTree
## Entrada com Google no celular: o navegador volta para a página do site, a
## página guarda o código no servidor e o jogo busca. Aqui o servidor é de
## mentira (as respostas de `_pedir` são roteirizadas).
##
##   godot --headless --path . -s tests/retorno_do_google.gd

const CONTA := "user://teste_retorno_conta.json"

var _falhas := 0
var _total := 0


class ServidorDeCelular extends ServidorSupabase:
	var pedidos: Array = []
	var enderecos: Array[String] = []
	## Respostas de buscar_retorno_do_login, na ordem. Acabou a fila: não chegou.
	var buscas: Array = []
	var troca := {"codigo": 200, "corpo": {}}

	func _no_celular() -> bool:
		return true

	func _abrir_navegador(endereco: String) -> void:
		enderecos.append(endereco)

	func _pedir(caminho: String, corpo: Dictionary, com_token: bool, _metodo: int = HTTPClient.METHOD_POST) -> Dictionary:
		pedidos.append({"caminho": caminho, "corpo": corpo, "com_token": com_token})
		await get_tree().process_frame
		if caminho.contains("buscar_retorno_do_login"):
			if buscas.is_empty():
				return {"codigo": 200, "corpo": {"ok": true, "chegou": false}}
			return buscas.pop_front()
		if caminho.contains("grant_type=pkce"):
			return troca
		return {"codigo": 0, "corpo": null}

	func chamadas(trecho: String) -> Array:
		return pedidos.filter(func(p: Dictionary) -> bool: return String(p["caminho"]).contains(trecho))


func _initialize() -> void:
	await process_frame
	await _testar_entrada()
	await _testar_recusa_e_espera()
	await _testar_sem_pagina()
	print("%d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)


func _confere(condicao: bool, descricao: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		printerr("FALHOU: " + descricao)


func _novo(pagina: String = "https://exemplo.test/legal/retorno.html") -> ServidorDeCelular:
	if FileAccess.file_exists(CONTA):
		DirAccess.remove_absolute(CONTA)
	var servidor := ServidorDeCelular.new({"url": "https://banco.test", "chave_publica": "chave", "pagina_de_retorno": pagina})
	servidor.caminho_da_conta = CONTA
	servidor.intervalo_da_busca_s = 0.01
	root.add_child(servidor)
	return servidor


func _sessao_de_agora(id: String, criada: String) -> Dictionary:
	return {
		"access_token": "token-" + id, "refresh_token": "renova-" + id, "expires_in": 3600,
		"user": {
			"id": id, "is_anonymous": false, "email": "",
			"created_at": criada, "last_sign_in_at": Time.get_datetime_string_from_system(true) + "Z",
			"identities": [{"provider": "google"}],
		},
	}


func _parametro(endereco: String, nome: String) -> String:
	for par in endereco.get_slice("?", 1).split("&"):
		if par.get_slice("=", 0) == nome:
			return par.get_slice("=", 1).uri_decode()
	return ""


func _testar_entrada() -> void:
	var servidor := _novo()
	servidor.troca = {"codigo": 200, "corpo": _sessao_de_agora("conta-antiga", "2026-01-01T00:00:00Z")}
	servidor.buscas = [
		{"codigo": 0, "corpo": null},
		{"codigo": 200, "corpo": {"ok": true, "chegou": false}},
		{"codigo": 200, "corpo": {"ok": true, "chegou": true, "codigo": "codigo-do-google", "erro": ""}},
	]
	var trocas := [0]
	servidor.conta_trocada.connect(func() -> void: trocas[0] += 1)
	var resultado: Dictionary = await servidor.usar_google(Servidor.MODO_ENTRAR)

	_confere(resultado.get("ok", false), "a entrada com Google pelo celular conclui")
	_confere(servidor.enderecos.size() == 1, "o jogo abre o navegador uma vez")
	var endereco: String = servidor.enderecos[0] if servidor.enderecos.size() > 0 else ""
	_confere(endereco.begins_with("https://banco.test/auth/v1/authorize?provider=google"), "o navegador vai para o login do Google no servidor")
	var volta := _parametro(endereco, "redirect_to")
	_confere(volta.begins_with("https://exemplo.test/legal/retorno.html?e="), "o Google devolve para a página de retorno do site")
	var estado := volta.get_slice("?e=", 1)
	_confere(estado.length() == 48, "o estado sorteado tem 48 letras")
	_confere(_parametro(endereco, "code_challenge_method") == "s256" and _parametro(endereco, "code_challenge").length() == 43, "o pedido leva o desafio PKCE")

	var buscas := servidor.chamadas("buscar_retorno_do_login")
	_confere(buscas.size() == 3, "o jogo busca até o retorno chegar (falha de rede não desiste)")
	_confere(buscas.all(func(p: Dictionary) -> bool: return p["corpo"].get("p_estado") == estado and not p["com_token"]), "as buscas levam o estado sorteado e não dependem de sessão")
	var trocou := servidor.chamadas("grant_type=pkce")
	_confere(trocou.size() == 1 and trocou[0]["corpo"].get("auth_code") == "codigo-do-google", "o código que chegou é trocado pela sessão")
	var segredo := String(trocou[0]["corpo"].get("code_verifier", "")) if trocou.size() == 1 else ""
	var desafio := Marshalls.raw_to_base64(segredo.sha256_buffer()).replace("+", "-").replace("/", "_").replace("=", "")
	_confere(segredo.length() == 64 and desafio == _parametro(endereco, "code_challenge"), "a troca usa o segredo do desafio, que não passou pelo navegador")
	_confere(not endereco.contains(segredo), "o segredo não vai no endereço")
	_confere(servidor.usuario() == "conta-antiga", "a sessão passa a ser a da conta do Google")
	_confere(trocas[0] == 1, "o jogo é avisado de que a conta trocou")
	_confere(bool(servidor.conta_guardada().get("google", false)), "a conta guardada no aparelho é do Google")

	# Outra entrada sorteia outro estado.
	servidor.buscas = [{"codigo": 200, "corpo": {"ok": true, "chegou": true, "codigo": "outro", "erro": ""}}]
	await servidor.usar_google(Servidor.MODO_ENTRAR)
	var outro := _parametro(servidor.enderecos[1], "redirect_to").get_slice("?e=", 1)
	_confere(outro.length() == 48 and outro != estado, "cada entrada sorteia um estado novo")
	servidor.queue_free()


func _testar_recusa_e_espera() -> void:
	# O Google recusou: o motivo chega no lugar do código.
	var servidor := _novo()
	servidor.buscas = [{"codigo": 200, "corpo": {"ok": true, "chegou": true, "codigo": "", "erro": "access_denied"}}]
	var resultado: Dictionary = await servidor.usar_google(Servidor.MODO_ENTRAR)
	_confere(not resultado.get("ok", true) and resultado.get("erro") == "access_denied", "a recusa do Google chega ao jogo")
	_confere(servidor.chamadas("grant_type=pkce").is_empty(), "sem código, nada é trocado")
	_confere(Textos.tem("conta.erros.access_denied"), "há texto para a recusa do Google")

	# Google que nunca jogou, com fazenda de convidado no aparelho: recusa.
	servidor.buscas = [{"codigo": 200, "corpo": {"ok": true, "chegou": true, "codigo": "novo", "erro": ""}}]
	servidor.troca = {"codigo": 200, "corpo": _sessao_de_agora("conta-nova", Time.get_datetime_string_from_system(true) + "Z")}
	resultado = await servidor.usar_google(Servidor.MODO_ENTRAR)
	_confere(resultado.get("erro") == "google_sem_conta", "Google sem fazenda não substitui a sessão do aparelho")

	# O jogador desiste no meio da espera.
	servidor.pedidos.clear()
	var espera := [{}]
	var terminou := [false]
	var pedir := func() -> void:
		espera[0] = await servidor.usar_google(Servidor.MODO_ENTRAR)
		terminou[0] = true
	pedir.call()
	for i in 20:
		await process_frame
	_confere(not terminou[0], "sem retorno, o jogo continua esperando")
	var segundo: Dictionary = await servidor.usar_google(Servidor.MODO_ENTRAR)
	_confere(segundo.get("erro") == "google_em_andamento", "não começa outra entrada com uma em andamento")
	servidor.cancelar_google()
	for i in 20:
		await process_frame
	_confere(terminou[0] and espera[0].get("erro") == "cancelado", "desistir encerra a espera")
	_confere(servidor.chamadas("buscar_retorno_do_login").size() >= 2, "enquanto espera, o jogo pergunta mais de uma vez")

	# Vínculo pelo celular: o servidor devolve para a mesma página, sem estado.
	_confere(servidor._retorno() == "https://exemplo.test/legal/retorno.html?v=1", "o vínculo pelo celular volta para a página de retorno")
	servidor.queue_free()


func _testar_sem_pagina() -> void:
	var servidor := _novo("")
	var resultado: Dictionary = await servidor.usar_google(Servidor.MODO_ENTRAR)
	_confere(resultado.get("erro") == "google_so_no_computador", "sem página de retorno, o celular não entra com Google")
	_confere(servidor.enderecos.is_empty(), "sem página de retorno, o navegador não abre")
	servidor.queue_free()
	if FileAccess.file_exists(CONTA):
		DirAccess.remove_absolute(CONTA)
