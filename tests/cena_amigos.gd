extends SceneTree
## Teste da parte social na cena do quintal, entre contas de mentira no mesmo
## "servidor": apelido, pedido de amizade, presentes, visita, rega e remoção,
## mais a Vizinhança: caixa ao entrar, retribuir, receber tudo e enviar para vários.
##
## Uso, depois de importar o projeto uma vez:
##   godot --headless --path . -s tests/cena_amigos.gd
## Sai com código 1 se alguma verificação falhar.

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://teste_cena_amigos.json"
const FILA := "user://teste_cena_amigos_fila.json"

var _total := 0
var _falhas := 0
var _config: Dictionary = {}
var _culturas: Dictionary = {}
var _social: Dictionary = {}
var _cena: Node
var _mundo: MundoFalso
var _ana: ServidorFalso
var _beto: ServidorFalso
var _caio: ServidorFalso


func _init() -> void:
	_config = Regras.jogo()
	_culturas = JSON.parse_string(FileAccess.get_file_as_string("res://data/culturas.json"))
	_social = JSON.parse_string(FileAccess.get_file_as_string("res://data/social.json"))
	_rodar()


func _conferir(condicao: bool, descricao: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		printerr("FALHOU: %s" % descricao)


func _apagar_arquivos() -> void:
	LocalSaveRepository.new(SAVE).apagar()
	if FileAccess.file_exists(FILA):
		DirAccess.remove_absolute(FILA)


func _esperar(segundos: float) -> void:
	await create_timer(segundos).timeout


func _ate(condicao: Callable, limite_s: float = 30.0) -> bool:
	var limite := Time.get_ticks_msec() + int(limite_s * 1000.0)
	while not condicao.call() and Time.get_ticks_msec() < limite:
		await process_frame
	return condicao.call()


func _novo_jogador(id: String, apelido: String, codigo: String) -> ServidorFalso:
	var servidor := ServidorFalso.new(_config, _culturas)
	root.add_child(servidor)
	_mundo.entrar(servidor, id, apelido, codigo)
	return servidor


func _fazenda() -> Farm:
	return _cena.get("_fazenda")


func _sinc() -> Sincronizador:
	return _cena.get("_sinc")


func _hud() -> FarmHud:
	return _cena.get("_hud")


func _visitando() -> bool:
	return not (_cena.get("_visita") as Dictionary).is_empty()


func _livre() -> bool:
	return await _ate(func() -> bool: return not _cena.call("_ocupado") and _sinc().pendentes() == 0)


## Os amigos da Ana, como a janela recebeu da última vez.
func _lista(chave: String) -> Array:
	return (_cena.get("_dados_dos_amigos") as Dictionary).get(chave, [])


func _rodar() -> void:
	await process_frame
	_apagar_arquivos()
	_mundo = MundoFalso.new(_social, _culturas)
	_ana = _novo_jogador("ana", "", "ANA001")
	_beto = _novo_jogador("beto", "Beto", "BETO01")
	_caio = _novo_jogador("caio", "Caio", "CAIO01")

	_cena = (load(CENA) as PackedScene).instantiate()
	_cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE, "--fila=" + FILA]))
	_cena.set_meta("servidor_de_teste", _ana)
	root.add_child(_cena)
	_sinc().espera_para_juntar = 0.05
	_conferir(await _ate(func() -> bool: return _sinc().entrou), "a Ana entra no servidor")
	await _esperar(0.2)

	await _testar_conta_e_amizade()
	await _testar_presentes()
	await _testar_pedir_material()
	await _testar_visita_e_rega()
	await _testar_ajuda_recebida()
	await _testar_vizinhanca()
	await _testar_remocao_e_sem_rede()

	_cena.queue_free()
	await _esperar(0.2)
	_apagar_arquivos()
	print("%d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)


func _testar_conta_e_amizade() -> void:
	var janela := _hud().amigos
	_cena.call("_abrir_amigos")
	_conferir(janela.aberta(), "a janela de amigos abre")
	_conferir(await _ate(func() -> bool: return _ana.chamadas.has("novidades") and not _cena.get("_buscando_amigos")), "a janela busca amigos e novidades")
	_conferir(_lista("amigos").is_empty(), "a Ana começa sem amigos")

	# Apelido.
	await _cena.call("_ao_pedir_apelido", "A")
	_conferir(janela.mensagem() != "" and _ana.apelido == "", "apelido curto demais é recusado com recado")
	await _cena.call("_ao_pedir_apelido", "Beto")
	_conferir(_ana.apelido == "", "apelido que já tem dono é recusado")
	await _cena.call("_ao_pedir_apelido", "Ana")
	_conferir(_ana.apelido == "Ana", "o apelido chega ao servidor")
	_conferir(String(_sinc().jogador.get("apelido", "")) == "Ana", "e fica guardado no jogo")

	# Pedido de amizade pelo código.
	await _cena.call("_ao_pedir_amizade", "NINGUEM")
	_conferir(_mundo.amizades.is_empty() and janela.mensagem() != "", "código que não existe dá recado e não cria pedido")
	await _cena.call("_ao_pedir_amizade", "beto01")
	_conferir(_mundo.amizades.size() == 1 and not _mundo.sao_amigos("ana", "beto"), "o pedido fica esperando o Beto")
	_conferir(_lista("pedidos_enviados").size() == 1, "a janela mostra o pedido enviado")
	_mundo.responder_amizade("beto", String(_mundo.amizades[0]["id"]), true)
	await _cena.call("_buscar_amigos")
	_conferir(_lista("amigos").size() == 1 and String(_lista("amigos")[0]["apelido"]) == "Beto", "o Beto aceitou e aparece na lista")

	# Pedido recebido: aparece no selo do botão e a Ana aceita.
	janela.fechar()
	_mundo.pedir_amizade("caio", "Ana")
	_cena.set("_ultima_busca_de_novidades", -1000000)
	await _cena.call("_conferir_novidades")
	_conferir(_hud().novidades_mostradas() == 1, "o botão Amigos mostra 1 novidade")
	_cena.call("_abrir_amigos")
	await _ate(func() -> bool: return _lista("pedidos_recebidos").size() == 1)
	_conferir(_lista("pedidos_recebidos").size() == 1, "a janela mostra o pedido do Caio")
	await _cena.call("_ao_responder_pedido", String(_lista("pedidos_recebidos")[0]["amizade"]), true)
	_conferir(_mundo.sao_amigos("ana", "caio"), "a Ana aceita o Caio")
	_conferir(_lista("amigos").size() == 2 and _lista("pedidos_recebidos").is_empty(), "a lista passa a ter dois amigos")
	_conferir(_hud().novidades_mostradas() == 0, "o selo some depois de responder")


func _testar_presentes() -> void:
	var janela := _hud().amigos
	var antes := _fazenda().quantidade_de_sementes("milho")

	# O Beto manda um presente para a Ana.
	_conferir(_mundo.operacao("beto", "enviar_presente", {"amigo": "ana", "cultura": "milho"})["ok"], "o Beto manda um presente")
	await _cena.call("_buscar_amigos")
	var caixa: Array = (_cena.get("_novidades") as Dictionary).get("presentes", [])
	_conferir(caixa.size() == 1, "o presente aparece na caixa da Ana")
	await _cena.call("_ao_pedir_receber", String(caixa[0]["id"]))
	_conferir(_fazenda().quantidade_de_sementes("milho") == antes + 2, "as sementes entram na fazenda do aparelho")
	_conferir(_ana.fazenda.quantidade_de_sementes("milho") == antes + 2, "e na fazenda do servidor")
	_conferir(((_cena.get("_novidades") as Dictionary).get("presentes", []) as Array).is_empty(), "a caixa fica vazia")
	await _cena.call("_ao_pedir_receber", String(caixa[0]["id"]))
	_conferir(_fazenda().quantidade_de_sementes("milho") == antes + 2, "receber de novo não dá sementes de novo")

	# A Ana manda um presente para o Beto, uma vez por dia.
	await _cena.call("_ao_pedir_presente", "beto")
	var para_o_beto: Array = _mundo.novidades("beto")["presentes"]
	_conferir(para_o_beto.size() == 1 and String(para_o_beto[0]["cultura"]) == "milho", "o presente da Ana chega à caixa do Beto")
	_conferir(_fazenda().quantidade_de_sementes("milho") == antes + 2, "presentear não custa sementes")
	_conferir(bool(_lista("amigos")[0]["presente_enviado_hoje"]), "a lista marca que o presente de hoje já foi")
	await _cena.call("_ao_pedir_presente", "beto")
	_conferir((_mundo.novidades("beto")["presentes"] as Array).size() == 1, "o segundo presente do dia é recusado")
	_conferir(janela.mensagem() != "", "com recado para a Ana")
	janela.fechar()


func _testar_pedir_material() -> void:
	var janela := _hud().amigos
	var antes := _fazenda().quantos_materiais("tabua")

	# A Ana pede tábua aos amigos (pela obra), uma vez por dia.
	await _cena.call("_ao_pedir_material_aos_amigos", "tabua")
	_conferir(_mundo.pedidos_de_material.size() == 1, "o pedido de tábua chega ao servidor")
	_conferir(((_cena.get("_novidades") as Dictionary).get("meus_pedidos_de_hoje", []) as Array).has("tabua"), "o jogo lembra que a tábua já foi pedida hoje")
	await _cena.call("_ao_pedir_material_aos_amigos", "tabua")
	_conferir(_mundo.pedidos_de_material.size() == 1, "pedir a mesma tábua de novo no dia é recusado")

	# O Beto vê o pedido e manda; mandar de novo não vale.
	var do_beto: Array = _mundo.novidades("beto")["pedidos_de_material"]
	_conferir(do_beto.size() == 1 and String(do_beto[0]["material"]) == "tabua", "o Beto vê o pedido da Ana")
	_conferir(_mundo.mandar_material("beto", String(do_beto[0]["id"]))["ok"], "o Beto manda a tábua")
	_conferir(not _mundo.mandar_material("beto", String(do_beto[0]["id"]))["ok"], "o Beto não manda duas vezes para o mesmo pedido")
	_conferir((_mundo.novidades("beto")["pedidos_de_material"] as Array).is_empty(), "o pedido some da lista do Beto")

	# A Ana recebe a tábua.
	await _cena.call("_buscar_amigos")
	var caixa: Array = (_cena.get("_novidades") as Dictionary).get("presentes", [])
	_conferir(caixa.size() == 1 and String(caixa[0].get("material", "")) == "tabua", "a tábua aparece na caixa da Ana")
	await _cena.call("_ao_pedir_receber", String(caixa[0]["id"]))
	_conferir(_fazenda().quantos_materiais("tabua") == antes + 1, "a tábua entra na fazenda do aparelho")
	_conferir(_ana.fazenda.quantos_materiais("tabua") == antes + 1, "e na fazenda do servidor")

	# O Caio pede prego; a Ana vê na janela de amigos e manda.
	_conferir(_mundo.pedir_material("caio", "prego")["ok"], "o Caio pede prego")
	await _cena.call("_buscar_amigos")
	var pedidos: Array = (_cena.get("_novidades") as Dictionary).get("pedidos_de_material", [])
	_conferir(pedidos.size() == 1, "a janela da Ana mostra o pedido do Caio")
	_conferir(_hud().novidades_mostradas() >= 1, "o pedido conta no selo de novidades")
	await _cena.call("_ao_mandar_material", String(pedidos[0]["id"]))
	var para_o_caio: Array = _mundo.novidades("caio")["presentes"]
	var achou := false
	for presente: Dictionary in para_o_caio:
		achou = achou or String(presente.get("material", "")) == "prego"
	_conferir(achou, "o prego da Ana chega à caixa do Caio")
	_conferir(((_cena.get("_novidades") as Dictionary).get("pedidos_de_material", []) as Array).is_empty(), "o pedido some da janela da Ana")
	janela.fechar()


## Caixa "Chegaram presentes!", Retribuir, Receber tudo e "Enviar para N".
func _testar_vizinhanca() -> void:
	var janela := _hud().amigos
	var caixa := _hud().caixa_de_presentes
	janela.fechar()
	caixa.fechar()
	for dados: Array in [["dani", "Dani", "DANI01"], ["edu", "Edu", "EDU001"], ["fabi", "Fabi", "FABI01"], ["gil", "Gil", "GIL001"]]:
		_novo_jogador(dados[0], dados[1], dados[2])
		var pedido := _mundo.pedir_amizade(String(dados[0]), "Ana")
		_mundo.responder_amizade("ana", String(pedido["amizade"]), true)
	var cordas_antes := _fazenda().quantos_materiais("corda")
	_conferir(_mundo.operacao("dani", "enviar_presente", {"amigo": "ana", "cultura": "milho", "material": "corda"})["ok"], "a Dani manda milho e corda")
	_conferir(_mundo.operacao("edu", "enviar_presente", {"amigo": "ana", "cultura": "milho"})["ok"], "o Edu manda milho")

	# Ao entrar com presentes esperando, a caixa abre sozinha (uma vez).
	_cena.set("_caixa_de_presentes_mostrada", false)
	_cena.set("_dados_dos_amigos", {})
	_cena.set("_ultima_busca_de_novidades", -1000000)
	await _cena.call("_conferir_novidades")
	_conferir(await _ate(func() -> bool: return caixa.aberta()), "a caixa de presentes abre sozinha")
	_conferir(caixa.a_retribuir().size() == 2, "a caixa oferece retribuir os dois")
	caixa.retribuir("dani", "corda")
	_conferir(await _ate(func() -> bool: return (_mundo.novidades("dani")["presentes"] as Array).size() == 1), "retribuir manda um presente à Dani")
	_conferir(String((_mundo.novidades("dani")["presentes"] as Array)[0].get("material", "")) == "corda", "com o mesmo material que ela mandou")
	_conferir(caixa.a_retribuir().size() == 1, "a Dani sai da lista de retribuir")
	caixa.receber_tudo()
	_conferir(not caixa.aberta(), "Receber tudo fecha a caixa")
	_conferir(await _ate(func() -> bool: return (_mundo.novidades("edu")["presentes"] as Array).size() == 1 and ((_cena.get("_novidades") as Dictionary).get("presentes", []) as Array).is_empty()), "Receber tudo recebe a caixa e retribui o Edu")
	_conferir(_fazenda().quantos_materiais("corda") == cordas_antes + 2, "a corda da Dani entra na fazenda")
	_conferir(await _livre(), "o jogo termina de falar com o servidor")
	_cena.set("_ultima_busca_de_novidades", -1000000)
	await _cena.call("_conferir_novidades")
	_conferir(not caixa.aberta(), "a caixa não volta a abrir na mesma sessão")

	# A Vizinhança abre na aba Presentes, com os recebidos já retribuídos.
	_cena.call("_abrir_amigos")
	_conferir(await _ate(func() -> bool: return not _cena.get("_buscando_amigos")), "a Vizinhança busca os dados")
	_conferir(janela.aba() == "presentes", "a Vizinhança abre na aba Presentes")
	_conferir((_cena.get("_presentes_recebidos_da_sessao") as Array).size() >= 2, "os recebidos ficam na aba Presentes")
	_conferir(janela.ja_presenteado_hoje("dani") and janela.ja_presenteado_hoje("edu"), "Dani e Edu aparecem como retribuídos hoje")

	# Enviar para vários: só quem ainda pode receber hoje vem marcado.
	var marcados := janela.marcados()
	_conferir(marcados.has("fabi") and marcados.has("gil") and not marcados.has("dani") and not marcados.has("edu") and not marcados.has("beto"), "vêm marcados só os que ainda podem receber hoje")
	janela.marcar("gil", false)
	_conferir(janela.marcados().has("fabi") and not janela.marcados().has("gil"), "desmarcar tira o Gil")
	janela.marcar_todos(true)
	janela.enviar_para_marcados()
	_conferir(await _ate(func() -> bool: return (_mundo.novidades("fabi")["presentes"] as Array).size() == 1 and (_mundo.novidades("gil")["presentes"] as Array).size() == 1), "o presente chega à Fabi e ao Gil")
	_conferir(await _ate(func() -> bool: return janela.marcados().is_empty()), "depois ninguém mais fica marcado hoje")
	janela.ir_para_aba("pedidos")
	_conferir(janela.aba() == "pedidos", "a aba Pedidos abre")
	janela.ir_para_aba("amigos")
	_conferir(janela.aba() == "amigos", "a aba Amigos abre")
	janela.fechar()
	for id: String in ["dani", "edu", "fabi", "gil"]:
		_mundo.remover_amigo("ana", id)
	await _cena.call("_buscar_amigos")
	janela.fechar()


func _testar_visita_e_rega() -> void:
	# A Ana tem um tile; o Beto tem milho crescendo em duas casas e uma terra vazia.
	_conferir(_cena.call("_pedir", "colocar_terra", Vector2i(4, 4)), "a Ana prepara um tile na fazenda dela")
	_conferir(await _livre(), "o tile da Ana chega ao servidor")
	for casa: Vector2i in [Vector2i(8, 8), Vector2i(12, 8), Vector2i(8, 12)]:
		_beto.fazenda.colocar_terra(casa)
	_beto.fazenda.plantar(Vector2i(8, 8), "milho", _beto.agora())
	_beto.fazenda.plantar(Vector2i(12, 8), "milho", _beto.agora())
	var moedas_da_ana := _fazenda().moedas
	var xp_da_ana := _ana.fazenda.xp
	var plantado_antes := _beto.fazenda.plantado_em(Vector2i(8, 8))

	await _cena.call("_ao_pedir_visita", "beto")
	_conferir(_visitando(), "a Ana entra na fazenda do Beto")
	_conferir(_hud().em_visita() and _hud().texto_da_visita().contains("Beto"), "a faixa diz de quem é a fazenda")
	_conferir(_fazenda().estado_da_casa(Vector2i(8, 8)) == Farm.Estado.PLANTADO, "a tela mostra a plantação do Beto")
	_conferir(_fazenda().estado_da_casa(Vector2i(4, 4)) == Farm.Estado.LIVRE, "e não mostra o tile da Ana")
	_conferir((_cena.call("_fazenda_do_jogador") as Farm).moedas == moedas_da_ana, "a fazenda da Ana fica guardada")

	# Na visita só dá para regar.
	_conferir(not _cena.call("_pedir", "colocar_terra", Vector2i(16, 16)), "não dá para preparar terra na fazenda do amigo")
	_conferir(not _cena.call("_pedir", "colher", Vector2i(8, 8)), "nem colher")
	_conferir(not _cena.call("_pedir", "ajudar", Vector2i(8, 12)), "terra vazia não dá para regar")
	_cena.call("_abrir_loja")
	_conferir(not _hud().loja.aberta(), "a loja não abre na visita")

	# Regar.
	_conferir(_cena.call("_pedir", "ajudar", Vector2i(8, 8)), "aceita regar o milho do Beto")
	_conferir(await _ate(func() -> bool: return _mundo.ajudas.size() == 1), "a rega chega ao servidor")
	await _esperar(0.2)
	_conferir(_beto.fazenda.plantado_em(Vector2i(8, 8)) < plantado_antes, "o milho do Beto fica pronto antes")
	_conferir(absf(_fazenda().plantado_em(Vector2i(8, 8)) - _beto.fazenda.plantado_em(Vector2i(8, 8))) < 0.001, "a tela da Ana acompanha")
	_conferir(_ana.fazenda.xp == xp_da_ana + 1, "a Ana ganha XP no servidor")
	_conferir(_hud().texto_da_visita().contains("4"), "a faixa mostra as regas que restam")

	# Limite por planta: três regas na mesma.
	for i in 2:
		_conferir(_cena.call("_pedir", "ajudar", Vector2i(8, 8)), "aceita a rega %d na mesma planta" % (i + 2))
		await _ate(func() -> bool: return _mundo.ajudas.size() == i + 2 and not _cena.call("_ocupado"))
		await _esperar(0.2)
	_conferir(_mundo.ajudas.size() == 3, "três regas na mesma planta")
	_conferir(not _cena.call("_pedir", "ajudar", Vector2i(8, 8)), "a quarta rega na mesma planta é barrada")

	# Limite por fazenda: cinco por dia.
	for i in 2:
		_conferir(_cena.call("_pedir", "ajudar", Vector2i(12, 8)), "aceita regar a outra planta (%d)" % (i + 1))
		await _ate(func() -> bool: return _mundo.ajudas.size() == i + 4 and not _cena.call("_ocupado"))
		await _esperar(0.2)
	_conferir(_mundo.ajudas.size() == 5, "cinco regas na fazenda do Beto")
	_conferir(not _cena.call("_pedir", "ajudar", Vector2i(12, 8)), "a sexta rega do dia nesta fazenda é barrada")
	_conferir(not _hud().texto_da_visita().contains("Regas hoje"), "a faixa avisa que as regas acabaram")

	# Voltar para casa.
	_cena.call("_sair_da_visita")
	_conferir(not _visitando() and not _hud().em_visita(), "a Ana volta para casa")
	_conferir(_fazenda().estado_da_casa(Vector2i(4, 4)) == Farm.Estado.TERRA, "a tela volta a mostrar a fazenda da Ana")
	_conferir(_fazenda().estado_da_casa(Vector2i(8, 8)) == Farm.Estado.LIVRE, "sem a plantação do Beto")
	_conferir(await _ate(func() -> bool: return _fazenda().xp == _ana.fazenda.xp), "o XP das regas aparece na fazenda da Ana")
	_conferir(_ana.fazenda.xp == xp_da_ana + 5 or _ana.fazenda.nivel > 1, "cinco regas, cinco de XP")
	_conferir(Operacoes.resumo(_fazenda().para_dicionario()) == Operacoes.resumo(_ana.fazenda.para_dicionario()), "aparelho e servidor iguais depois da visita")
	_conferir((_mundo.novidades("beto")["ajudas"] as Array).size() == 5, "o Beto fica sabendo das cinco regas")


func _testar_ajuda_recebida() -> void:
	# A Ana planta; o Beto rega; a Ana fica sabendo.
	_conferir(_cena.call("_pedir", "plantar", Vector2i(4, 4)), "a Ana planta no tile dela")
	_conferir(await _livre(), "o plantio chega ao servidor")
	await _esperar(0.2)
	var antes := _fazenda().plantado_em(Vector2i(4, 4))
	_conferir(_mundo.operacao("beto", "ajudar", {"dono": "ana", "x": 4, "y": 4})["ok"], "o Beto rega a planta da Ana")
	_cena.set("_ultima_busca_de_novidades", -1000000)
	_sinc().conferir_agora()
	_conferir(await _ate(func() -> bool: return _fazenda().plantado_em(Vector2i(4, 4)) < antes), "a planta da Ana adianta no aparelho")
	_conferir(await _ate(func() -> bool: return _hud().novidades_mostradas() == 1), "o botão Amigos avisa da ajuda")
	_cena.call("_abrir_amigos")
	_conferir(await _ate(func() -> bool: return _ana.chamadas.has("marcar_ajudas_vistas")), "abrir a janela marca a ajuda como vista")
	_conferir((_cena.get("_ajudas_da_sessao") as Array).size() == 1, "a ajuda continua na janela nesta sessão")
	_conferir(_hud().novidades_mostradas() == 0, "e o selo some")
	_conferir((_mundo.novidades("ana")["ajudas"] as Array).is_empty(), "no servidor a ajuda está vista")


func _testar_remocao_e_sem_rede() -> void:
	var janela := _hud().amigos
	_cena.call("_ao_pedir_remocao", "caio", "Caio")
	_conferir(_hud().confirmacao_aberta(), "remover amigo pede confirmação")
	_hud().responder_confirmacao(false)
	await _esperar(0.1)
	_conferir(_mundo.sao_amigos("ana", "caio"), "desistir mantém a amizade")
	_cena.call("_ao_pedir_remocao", "caio", "Caio")
	_hud().responder_confirmacao(true)
	_conferir(await _ate(func() -> bool: return not _mundo.sao_amigos("ana", "caio")), "confirmar remove o amigo")
	await _ate(func() -> bool: return _lista("amigos").size() == 1)
	_conferir(_lista("amigos").size() == 1, "a lista fica só com o Beto")

	# Quem não é amigo não é visitado.
	await _cena.call("_ao_pedir_visita", "caio")
	_conferir(not _visitando() and janela.mensagem() != "", "não dá para visitar quem não é amigo")

	# Sem rede, a parte social avisa e não trava o jogo.
	_ana.fora_do_ar = true
	await _cena.call("_ao_pedir_amizade", "CAIO01")
	_conferir(janela.mensagem() == Textos.t("social.sem_conexao"), "sem rede o pedido dá o recado de conexão")
	await _cena.call("_ao_pedir_visita", "beto")
	_conferir(not _visitando(), "sem rede não entra em visita")
	janela.fechar()
	_conferir(_cena.call("_pedir", "colocar_terra", Vector2i(16, 16)), "o jogo segue sem rede")
	await _ate(func() -> bool: return not _cena.call("_ocupado"))
	_ana.fora_do_ar = false
	_conferir(await _livre(), "e a fila sobe quando a rede volta")
