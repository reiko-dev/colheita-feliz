extends SceneTree
## Testes da sincronização com o servidor (services/sincronizador.gd), contra
## um servidor de mentira que usa as mesmas regras: jogar sem rede, resposta
## que se perde, ação recusada, relógio e a subida do save do aparelho.
##
## Uso, depois de importar o projeto uma vez:
##   godot --headless --path . -s tests/sincronia.gd
## Sai com código 1 se alguma verificação falhar.

const FILA := "user://teste_fila_de_operacoes.json"

var _total := 0
var _falhas := 0
var _config: Dictionary = {}
var _culturas: Dictionary = {}
var _contador := 0
var _recebidos: Array = []


func _init() -> void:
	_config = Regras.jogo()
	_culturas = JSON.parse_string(FileAccess.get_file_as_string("res://data/culturas.json"))
	_rodar()


func _conferir(condicao: bool, descricao: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		printerr("FALHOU: %s" % descricao)


func _id() -> String:
	_contador += 1
	return "teste-%d" % _contador


func _apagar_fila() -> void:
	if FileAccess.file_exists(FILA):
		DirAccess.remove_absolute(FILA)


func _novo_servidor() -> ServidorFalso:
	var servidor := ServidorFalso.new(_config, _culturas)
	root.add_child(servidor)
	return servidor


## Um sincronizador com esperas curtas, para o teste não demorar.
func _novo_sincronizador(servidor: Servidor) -> Sincronizador:
	var sinc := Sincronizador.new()
	sinc.servidor = servidor
	sinc.caminho_da_fila = FILA
	sinc.espera_para_juntar = 0.02
	sinc.espera_inicial = 0.05
	sinc.espera_maxima = 0.1
	sinc.intervalo_de_conferencia = 3600.0
	_recebidos = []
	sinc.estado_recebido.connect(func(estado: Dictionary, recusa: bool) -> void:
		_recebidos.append({"estado": estado, "recusa": recusa}))
	root.add_child(sinc)
	return sinc


## Espera até a condição valer, por no máximo 5 segundos.
func _ate(condicao: Callable) -> bool:
	var limite := Time.get_ticks_msec() + 5000
	while not condicao.call() and Time.get_ticks_msec() < limite:
		await process_frame
	return condicao.call()


func _esperar(segundos: float) -> void:
	await create_timer(segundos).timeout


## Faz a ação na fazenda do aparelho e registra no sincronizador, como a cena.
func _jogar(fazenda: Farm, sinc: Sincronizador, tipo: String, dados: Dictionary) -> Dictionary:
	var id := _id()
	var resultado := Operacoes.aplicar(fazenda, tipo, dados, sinc.hora_do_servidor(Time.get_unix_time_from_system()), id)
	if bool(resultado.get("ok", false)):
		sinc.registrar(tipo, dados, id)
	return resultado


func _iguais(aparelho: Farm, servidor: ServidorFalso) -> bool:
	return Operacoes.resumo(aparelho.para_dicionario()) == Operacoes.resumo(servidor.fazenda.para_dicionario())


func _fechar(nos: Array) -> void:
	for no: Node in nos:
		no.queue_free()
	await process_frame


func _rodar() -> void:
	await process_frame
	await _testar_caminho_feliz()
	await _testar_sem_rede()
	await _testar_servidor_com_defeito()
	await _testar_resposta_perdida()
	await _testar_fila_sobrevive_a_fechar_o_jogo()
	await _testar_recusa()
	await _testar_relogio()
	await _testar_migracao()
	await _testar_sem_migracao()
	await _testar_sessao()
	await _testar_conferencia()
	await _testar_grade_fina()
	_testar_resumo()
	_apagar_fila()
	print("%d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)


func _testar_caminho_feliz() -> void:
	_apagar_fila()
	var servidor := _novo_servidor()
	var sinc := _novo_sincronizador(servidor)
	var fazenda := Farm.new(_config, _culturas)
	_conferir(not sinc.conectado and not sinc.entrou, "começa desconectado")
	_conferir(await _ate(func() -> bool: return sinc.entrou), "entra sozinho")
	_conferir(sinc.conectado, "depois de entrar está conectado")
	_conferir(_recebidos.size() == 1 and not _recebidos[0]["recusa"], "entrega o estado do servidor ao entrar")
	_conferir(String(sinc.jogador.get("codigo_de_amigo", "")) == "ABC123", "guarda os dados do jogador")
	_conferir(not servidor.chamadas.has("migrar_save_local"), "sem save do aparelho não há migração")

	var casa := Operacoes.casa(Vector2i(8, 8))
	_conferir(_jogar(fazenda, sinc, Operacoes.COLOCAR_TERRA, casa)["ok"], "prepara a terra no aparelho")
	var plantio := casa.duplicate()
	plantio["cultura"] = "milho"
	_conferir(_jogar(fazenda, sinc, Operacoes.PLANTAR, plantio)["ok"], "planta no aparelho")
	_conferir(sinc.pendentes() == 2, "duas ações na fila")
	_conferir(await _ate(func() -> bool: return sinc.pendentes() == 0), "a fila esvazia")
	_conferir(servidor.aplicadas.size() == 2, "o servidor aplicou as duas")
	_conferir(servidor.chamadas.count("aplicar_operacoes") == 1, "as duas subiram num lote só")
	_conferir(_iguais(fazenda, servidor), "aparelho e servidor ficam iguais")
	_conferir(_recebidos.size() == 2 and not _recebidos[1]["recusa"], "avisa a cena sem recusa")
	_conferir(Operacoes.resumo(_recebidos[1]["estado"]["fazenda"]) == Operacoes.resumo(fazenda.para_dicionario()), "o estado avisado bate com o aparelho")
	await _fechar([sinc, servidor])


## A internet funciona, mas o servidor falha: o jogo diz isso (não "sem
## conexão"), guarda as ações e manda tudo quando o servidor volta.
func _testar_servidor_com_defeito() -> void:
	_apagar_fila()
	var servidor := _novo_servidor()
	servidor.com_defeito = true
	var sinc := _novo_sincronizador(servidor)
	var fazenda := Farm.new(_config, _culturas)
	for x in 2:
		_jogar(fazenda, sinc, Operacoes.COLOCAR_TERRA, Operacoes.casa(Vector2i(x * 4, 4)))
	await _esperar(0.4)
	_conferir(not sinc.conectado and sinc.falha_do_servidor, "servidor com defeito não é chamado de falta de rede")
	_conferir(sinc.pendentes() == 2, "as ações esperam na fila")
	servidor.com_defeito = false
	servidor.fora_do_ar = true
	_conferir(await _ate(func() -> bool: return not sinc.falha_do_servidor), "sem rede de verdade volta a dizer sem conexão")
	_conferir(not sinc.conectado, "e continua desconectado")
	servidor.fora_do_ar = false
	_conferir(await _ate(func() -> bool: return sinc.entrou and sinc.pendentes() == 0), "quando o servidor volta, a fila esvazia")
	_conferir(sinc.conectado and not sinc.falha_do_servidor, "e fica conectado")
	_conferir(servidor.aplicadas.size() == 2 and _iguais(fazenda, servidor), "nada se perdeu")
	await _fechar([sinc, servidor])


func _testar_sem_rede() -> void:
	_apagar_fila()
	var servidor := _novo_servidor()
	servidor.fora_do_ar = true
	var sinc := _novo_sincronizador(servidor)
	var fazenda := Farm.new(_config, _culturas)
	var avisos := [0]
	sinc.situacao_mudou.connect(func() -> void: avisos[0] += 1)

	# Sem rede desde o começo: o jogo segue no aparelho.
	for x in 3:
		_conferir(_jogar(fazenda, sinc, Operacoes.COLOCAR_TERRA, Operacoes.casa(Vector2i(x * 4, 4)))["ok"], "prepara terra sem rede (%d)" % x)
	await _esperar(0.4)
	_conferir(not sinc.entrou and not sinc.conectado, "sem rede não entra")
	_conferir(sinc.pendentes() == 3, "as ações esperam na fila")
	_conferir(_recebidos.is_empty(), "sem rede a cena não recebe estado")
	_conferir(avisos[0] > 0, "avisa que a situação mudou")

	# A rede volta: entra e manda tudo, na ordem.
	servidor.fora_do_ar = false
	_conferir(await _ate(func() -> bool: return sinc.entrou and sinc.pendentes() == 0), "com a rede de volta, tudo sobe")
	_conferir(sinc.conectado, "volta a ficar conectado")
	_conferir(servidor.aplicadas.size() == 3, "o servidor aplicou as três")
	_conferir(_iguais(fazenda, servidor), "aparelho e servidor iguais depois de voltar")
	_conferir(_recebidos.size() == 1 and not _recebidos[0]["recusa"], "um aviso só, depois da fila vazia")

	# A rede cai no meio do jogo.
	servidor.fora_do_ar = true
	var plantio := Operacoes.casa(Vector2i(0, 4))
	plantio["cultura"] = "milho"
	_jogar(fazenda, sinc, Operacoes.PLANTAR, plantio)
	_conferir(await _ate(func() -> bool: return not sinc.conectado), "percebe que a rede caiu")
	_conferir(sinc.pendentes() == 1, "a ação continua na fila")
	servidor.fora_do_ar = false
	_conferir(await _ate(func() -> bool: return sinc.pendentes() == 0), "sobe quando a rede volta")
	_conferir(_iguais(fazenda, servidor), "iguais de novo")
	await _fechar([sinc, servidor])


func _testar_resposta_perdida() -> void:
	_apagar_fila()
	var servidor := _novo_servidor()
	var sinc := _novo_sincronizador(servidor)
	var fazenda := Farm.new(_config, _culturas)
	await _ate(func() -> bool: return sinc.entrou)

	# O servidor aplica, mas a resposta não chega: o lote sobe de novo com os
	# mesmos ids e nada é aplicado duas vezes.
	servidor.respostas_a_perder = 2
	var compra := {"cultura": "milho", "quantidade": 2}
	_conferir(_jogar(fazenda, sinc, Operacoes.COMPRAR_SEMENTE, compra)["ok"], "compra sementes no aparelho")
	_conferir(await _ate(func() -> bool: return sinc.pendentes() == 0), "a fila esvazia depois das novas tentativas")
	_conferir(servidor.chamadas.count("aplicar_operacoes") == 3, "o lote subiu três vezes")
	_conferir(servidor.aplicadas.size() == 1, "o servidor aplicou uma vez só")
	_conferir(servidor.fazenda.moedas == fazenda.moedas, "as moedas foram cobradas uma vez só")
	_conferir(_iguais(fazenda, servidor), "aparelho e servidor iguais")
	_conferir(not _recebidos[-1]["recusa"], "repetição não conta como recusa")
	await _fechar([sinc, servidor])


func _testar_fila_sobrevive_a_fechar_o_jogo() -> void:
	_apagar_fila()
	var servidor := _novo_servidor()
	servidor.fora_do_ar = true
	var sinc := _novo_sincronizador(servidor)
	var fazenda := Farm.new(_config, _culturas)
	_jogar(fazenda, sinc, Operacoes.COLOCAR_TERRA, Operacoes.casa(Vector2i(16, 16)))
	_jogar(fazenda, sinc, Operacoes.COMPRAR_SEMENTE, {"cultura": "milho", "quantidade": 1})
	await _esperar(0.1)
	await _fechar([sinc])

	# O jogo abre de novo, agora com rede.
	servidor.fora_do_ar = false
	var outro := _novo_sincronizador(servidor)
	_conferir(outro.pendentes() == 2, "a fila volta do disco")
	_conferir(await _ate(func() -> bool: return outro.entrou and outro.pendentes() == 0), "e sobe na abertura seguinte")
	_conferir(servidor.aplicadas.size() == 2, "o servidor aplicou as duas")
	_conferir(_iguais(fazenda, servidor), "aparelho e servidor iguais")
	await _fechar([outro, servidor])


func _testar_recusa() -> void:
	_apagar_fila()
	var servidor := _novo_servidor()
	var sinc := _novo_sincronizador(servidor)
	var fazenda := Farm.new(_config, _culturas)
	await _ate(func() -> bool: return sinc.entrou)

	# O aparelho acha que tem mais moedas do que tem (save adulterado).
	fazenda.moedas = 100000
	var compra := {"cultura": "milho", "quantidade": 50}
	_conferir(_jogar(fazenda, sinc, Operacoes.COMPRAR_SEMENTE, compra)["ok"], "o aparelho aceita a compra")
	_conferir(_jogar(fazenda, sinc, Operacoes.COLOCAR_TERRA, Operacoes.casa(Vector2i(4, 4)))["ok"], "e prepara uma terra")
	_conferir(await _ate(func() -> bool: return sinc.pendentes() == 0), "a fila esvazia mesmo com recusa")
	_conferir(_recebidos[-1]["recusa"], "a cena fica sabendo da recusa")
	_conferir(servidor.aplicadas.size() == 1, "o servidor só aplicou a ação válida")
	var estado: Dictionary = _recebidos[-1]["estado"]
	_conferir(Operacoes.resumo(estado["fazenda"]) != Operacoes.resumo(fazenda.para_dicionario()), "o aparelho ficou diferente do servidor")
	# A cena adota o estado do servidor.
	fazenda.carregar(estado["fazenda"])
	_conferir(_iguais(fazenda, servidor), "depois de adotar o estado, ficam iguais")
	_conferir(fazenda.quantidade_de_sementes("milho") < 50, "a compra recusada some do aparelho")
	_conferir(fazenda.estado_da_casa(Vector2i(4, 4)) == Farm.Estado.TERRA, "a ação válida continua")

	# A recusa não fica marcada para sempre.
	_jogar(fazenda, sinc, Operacoes.COLOCAR_TERRA, Operacoes.casa(Vector2i(8, 4)))
	await _ate(func() -> bool: return sinc.pendentes() == 0)
	_conferir(not _recebidos[-1]["recusa"], "a ação seguinte sobe sem recusa")
	await _fechar([sinc, servidor])


func _testar_relogio() -> void:
	_apagar_fila()
	var servidor := _novo_servidor()
	servidor.adianto = 3600.0
	var sinc := _novo_sincronizador(servidor)
	await _ate(func() -> bool: return sinc.entrou)
	_conferir(absf(sinc.diferenca_do_relogio - 3600.0) < 1.0, "mede a diferença para o relógio do servidor")
	var agora := Time.get_unix_time_from_system()
	_conferir(absf(sinc.hora_do_servidor(agora) - servidor.agora()) < 1.0, "converte a hora do aparelho para a do servidor")
	await _fechar([sinc, servidor])


func _testar_migracao() -> void:
	_apagar_fila()
	var servidor := _novo_servidor()
	servidor.fora_do_ar = true
	var sinc := _novo_sincronizador(servidor)
	# O aparelho tem um save da versão sem conta: 300 moedas e duas terras.
	var fazenda := Farm.new(_config, _culturas)
	fazenda.moedas = 300
	fazenda.colocar_terra(Vector2i(4, 4))
	fazenda.colocar_terra(Vector2i(8, 4))
	sinc.fornecer_save = func() -> Dictionary:
		return SaveData.montar(fazenda.para_dicionario(), {}, Time.get_unix_time_from_system())

	# Antes de a rede voltar o jogador ainda joga: isto já está no save.
	_jogar(fazenda, sinc, Operacoes.COLOCAR_TERRA, Operacoes.casa(Vector2i(12, 4)))
	await _esperar(0.1)
	servidor.fora_do_ar = false
	_conferir(await _ate(func() -> bool: return sinc.entrou and sinc.pendentes() == 0), "entra e esvazia a fila")
	_conferir(servidor.chamadas.count("migrar_save_local") == 1, "o save do aparelho sobe uma vez")
	_conferir(servidor.aplicadas.is_empty(), "o que já estava no save não é aplicado de novo")
	_conferir(servidor.fazenda.moedas == 300, "as moedas do save chegaram ao servidor")
	_conferir(_iguais(fazenda, servidor), "aparelho e servidor iguais depois da migração")
	_conferir(bool(sinc.jogador.get("save_local_migrado", false)), "a conta fica marcada como migrada")
	_conferir(_recebidos.size() == 1 and not _recebidos[0]["recusa"], "a cena recebe o estado migrado")

	# O que vem depois sobe como ação normal.
	_conferir(_jogar(fazenda, sinc, Operacoes.COLOCAR_TERRA, Operacoes.casa(Vector2i(4, 12)))["ok"], "joga depois da migração")
	await _ate(func() -> bool: return sinc.pendentes() == 0)
	_conferir(servidor.aplicadas.size() == 1 and _iguais(fazenda, servidor), "as ações seguintes sobem normalmente")
	await _fechar([sinc])

	# Na abertura seguinte não migra de novo, mesmo oferecendo o save.
	var outro := _novo_sincronizador(servidor)
	outro.fornecer_save = func() -> Dictionary:
		return SaveData.montar(Farm.new(_config, _culturas).para_dicionario(), {}, 0.0)
	await _ate(func() -> bool: return outro.entrou)
	_conferir(servidor.chamadas.count("migrar_save_local") == 1, "não migra duas vezes")
	_conferir(servidor.fazenda.moedas == 300, "o progresso da conta fica como estava")
	await _fechar([outro, servidor])


func _testar_sem_migracao() -> void:
	_apagar_fila()
	# Conta que já tem progresso no servidor: o save do aparelho não sobe.
	var servidor := _novo_servidor()
	servidor.fazenda.moedas = 900
	servidor.revisao = 12
	var sinc := _novo_sincronizador(servidor)
	var fazenda := Farm.new(_config, _culturas)
	sinc.fornecer_save = func() -> Dictionary:
		return SaveData.montar(fazenda.para_dicionario(), {}, 0.0)
	await _ate(func() -> bool: return sinc.entrou)
	_conferir(not servidor.chamadas.has("migrar_save_local"), "conta com progresso não recebe o save do aparelho")
	_conferir(int(_recebidos[0]["estado"]["fazenda"]["moedas"]) == 900, "a cena recebe o progresso da conta")
	await _fechar([sinc, servidor])


func _testar_sessao() -> void:
	_apagar_fila()
	var servidor := _novo_servidor()
	var sinc := _novo_sincronizador(servidor)
	await _ate(func() -> bool: return sinc.entrou)
	sinc.definir_sessao({"cultura_escolhida": "alface"})
	sinc.definir_sessao({"cultura_escolhida": "tomate"})
	_conferir(await _ate(func() -> bool: return servidor.chamadas.has("salvar_sessao")), "a sessão sobe")
	await _esperar(0.1)
	_conferir(servidor.chamadas.count("salvar_sessao") == 1, "só a última versão sobe")
	_conferir(String(servidor.sessao.get("cultura_escolhida", "")) == "tomate", "o servidor guarda a última")
	sinc.definir_sessao({"cultura_escolhida": "tomate"})
	await _esperar(0.1)
	_conferir(servidor.chamadas.count("salvar_sessao") == 1, "sessão igual não sobe de novo")
	await _fechar([sinc, servidor])


func _testar_conferencia() -> void:
	_apagar_fila()
	var servidor := _novo_servidor()
	var sinc := _novo_sincronizador(servidor)
	await _ate(func() -> bool: return sinc.entrou)
	var antes := _recebidos.size()

	# Nada mudou no servidor: a conferência não incomoda a cena.
	sinc.conferir_agora()
	_conferir(await _ate(func() -> bool: return servidor.chamadas.has("estado_da_fazenda")), "confere quando pedem")
	await _esperar(0.05)
	_conferir(_recebidos.size() == antes, "sem mudança não avisa a cena")

	# Um amigo ajudou, ou o jogador jogou em outro aparelho.
	servidor.fazenda.moedas += 7
	servidor.revisao += 1
	sinc.conferir_agora()
	_conferir(await _ate(func() -> bool: return _recebidos.size() == antes + 1), "mudança no servidor chega à cena")
	_conferir(int(_recebidos[-1]["estado"]["fazenda"]["moedas"]) == servidor.fazenda.moedas, "com o estado novo")
	await _fechar([sinc, servidor])


func _testar_resumo() -> void:
	var a := Farm.new(_config, _culturas)
	var b := Farm.new(_config, _culturas)
	_conferir(Operacoes.resumo(a.para_dicionario()) == Operacoes.resumo(b.para_dicionario()), "fazendas novas têm o mesmo resumo")
	a.colocar_terra(Vector2i(4, 4))
	b.colocar_terra(Vector2i(4, 4))
	a.plantar(Vector2i(4, 4), "milho", 100.0)
	b.plantar(Vector2i(4, 4), "milho", 100.7)
	_conferir(Operacoes.resumo(a.para_dicionario()) == Operacoes.resumo(b.para_dicionario()), "o instante do plantio não muda o resumo")
	# Depois do JSON os números voltam como decimais; o resumo é o mesmo.
	var pelo_json: Dictionary = JSON.parse_string(JSON.stringify(a.para_dicionario()))
	_conferir(Operacoes.resumo(pelo_json) == Operacoes.resumo(a.para_dicionario()), "o resumo não muda ao passar pelo JSON")
	b.comprar_semente("milho", 1)
	_conferir(Operacoes.resumo(a.para_dicionario()) != Operacoes.resumo(b.para_dicionario()), "uma compra muda o resumo")


func _escrever_fila(texto: String) -> void:
	var arquivo := FileAccess.open(FILA, FileAccess.WRITE)
	arquivo.store_string(texto)
	arquivo.close()


func _apagar_guardadas() -> void:
	var base := FILA.get_basename() + ".guardada"
	for caminho: String in [base + ".json", base + ".2.json", base + ".3.json"]:
		if FileAccess.file_exists(caminho):
			DirAccess.remove_absolute(caminho)


## Grade fina: a fila antiga vira unidades, fila ilegível fica guardada ao
## lado e o jogo desatualizado para de mandar (erro, não recusa: a fila fica).
func _testar_grade_fina() -> void:
	# Fila da grade 1 (sem cabeçalho), deixada por uma versão antiga do jogo.
	_apagar_fila()
	_apagar_guardadas()
	_escrever_fila(JSON.stringify({"fila": [
		{"id": "velha-1", "tipo": "colocar_terra", "dados": {"x": 2, "y": 1}},
		{"id": "velha-2", "tipo": "comprar_casa", "dados": {"x": 6, "y": 0}},
	]}))
	var servidor := _novo_servidor()
	servidor.fora_do_ar = true
	var sinc := _novo_sincronizador(servidor)
	var gravada: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILA))
	_conferir(typeof(gravada) == TYPE_DICTIONARY and int(gravada.get("grade", 0)) == Grade.PROTOCOLO, "a fila antiga é regravada na grade fina")
	var fila := sinc.fila()
	_conferir(fila.size() == 2, "nenhuma operação da fila antiga se perde")
	if fila.size() == 2:
		_conferir(int(fila[0]["dados"]["x"]) == 8 and int(fila[0]["dados"]["y"]) == 4, "a posição da fila antiga vira unidades (×4)")
		_conferir(int(fila[1]["dados"]["x"]) == 6, "a compra de casa continua em casas")
	servidor.fora_do_ar = false
	_conferir(await _ate(func() -> bool: return servidor.aplicadas.has("velha-1")), "a operação antiga convertida sobe")
	_conferir(servidor.fazenda.estado_da_casa(Vector2i(8, 4)) == Farm.Estado.TERRA, "e cai no lugar certo")
	_conferir(int(servidor.ultimo_protocolo.get("grade", 0)) == Grade.PROTOCOLO, "o jogo manda o protocolo da grade fina")
	await _fechar([sinc, servidor])

	# Fila ilegível e fila de uma grade mais nova: guardadas ao lado, nunca apagadas.
	_apagar_fila()
	_escrever_fila("{{ não é json")
	servidor = _novo_servidor()
	sinc = Sincronizador.new()
	sinc.servidor = servidor
	sinc.caminho_da_fila = FILA
	var guardadas: Array[String] = []
	sinc.fila_guardada_a_parte.connect(func(caminho: String) -> void: guardadas.append(caminho))
	root.add_child(sinc)
	await process_frame
	var guardada := FILA.get_basename() + ".guardada.json"
	_conferir(guardadas == [guardada], "avisa que a fila ilegível foi guardada")
	_conferir(FileAccess.get_file_as_string(guardada) == "{{ não é json", "a fila ilegível fica guardada inteira")
	_conferir(sinc.pendentes() == 0, "e o jogo segue com a fila vazia")
	await _fechar([sinc, servidor])
	_escrever_fila(JSON.stringify({"versao": 2, "grade": 3, "fila": [{"id": "futura", "tipo": "colocar_terra", "dados": {"x": 0, "y": 0}}]}))
	servidor = _novo_servidor()
	sinc = _novo_sincronizador(servidor)
	_conferir(FileAccess.file_exists(FILA.get_basename() + ".guardada.2.json"), "a fila de uma grade mais nova também fica guardada, sem apagar a outra")
	_conferir(sinc.pendentes() == 0, "e não é enviada")
	await _fechar([sinc, servidor])
	_apagar_guardadas()

	# O banco já está numa grade mais nova: erro de versão, a fila fica.
	_apagar_fila()
	servidor = _novo_servidor()
	servidor.grade_minima = Grade.PROTOCOLO + 1
	sinc = _novo_sincronizador(servidor)
	var avisos := [0]
	sinc.cliente_desatualizado.connect(func() -> void: avisos[0] += 1)
	_conferir(await _ate(func() -> bool: return sinc.desatualizado), "o jogo sabe que está desatualizado")
	_conferir(avisos[0] == 1, "e avisa uma vez (Recarregue)")
	var fazenda := Farm.new(_config, _culturas)
	_jogar(fazenda, sinc, Operacoes.COLOCAR_TERRA, Operacoes.casa(Vector2i(0, 0)))
	await _esperar(0.3)
	_conferir(not servidor.chamadas.has("aplicar_operacoes"), "desatualizado, não manda mais nada")
	_conferir(sinc.pendentes() == 1, "a ação fica na fila para a versão nova")
	var lida: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILA))
	_conferir(typeof(lida) == TYPE_DICTIONARY and (lida["fila"] as Array).size() == 1, "e no arquivo, para depois de recarregar")
	await _fechar([sinc, servidor])
	_apagar_fila()
