extends SceneTree
## Teste das obras por etapas na cena, contra o servidor de mentira: a obra na
## Feirinha, escolher o lugar e desistir sem pagar, iniciar, entregar parte dos
## materiais, sair e voltar, concluir as etapas, o momento em que o benefício
## começa, a fila fora do ar e uma conta antiga com a banca já pronta.
##
## Uso, depois de importar o projeto uma vez:
##   godot --headless --path . -s tests/cena_obras.gd
## Com `-- --fotos=<pasta>` (e sem --headless) salva uma captura de cada etapa.
## Sai com código 1 se alguma verificação falhar.

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://teste_cena_obras.json"
const FILA := "user://teste_cena_obras_fila.json"
const MOEDAS_DA_CONTA := 100000
const POCO := Vector2i(8, 8)
const GALINHEIRO := Vector2i(0, 12)
const BANCA := Vector2i(12, 16)

var _total := 0
var _falhas := 0
var _fotos := ""
var _cena: Node
var _servidor: ServidorFalso
var _config: Dictionary
var _culturas: Dictionary


func _init() -> void:
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--fotos="):
			_fotos = argumento.trim_prefix("--fotos=")
	_config = Regras.jogo()
	_culturas = Regras.culturas()
	_apagar_arquivos()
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


func _ate(condicao: Callable, limite_s: float = 40.0) -> bool:
	var limite := Time.get_ticks_msec() + int(limite_s * 1000.0)
	while not condicao.call() and Time.get_ticks_msec() < limite:
		await process_frame
	return condicao.call()


func _foto(nome: String) -> void:
	if _fotos == "":
		return
	await _esperar(0.6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_fotos, nome])


func _abrir() -> void:
	_cena = (load(CENA) as PackedScene).instantiate()
	_cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE, "--fila=" + FILA]))
	_cena.set_meta("servidor_de_teste", _servidor)
	root.add_child(_cena)
	await process_frame
	await process_frame
	var sinc: Sincronizador = _cena.get("_sinc")
	if sinc != null:
		sinc.espera_para_juntar = 0.05
		sinc.espera_inicial = 0.1
		sinc.espera_maxima = 0.2
	await _esperar(0.3)


func _fechar() -> void:
	_cena.call("_salvar")
	_cena.queue_free()
	await _esperar(0.2)


func _fazenda() -> Farm:
	return _cena.get("_fazenda")


func _hud() -> FarmHud:
	return _cena.get("_hud")


func _sinc() -> Sincronizador:
	return _cena.get("_sinc")


func _iguais() -> bool:
	return Operacoes.resumo(_fazenda().para_dicionario()) == Operacoes.resumo(_servidor.fazenda.para_dicionario())


func _tudo_enviado() -> bool:
	return await _ate(func() -> bool: return _sinc() != null and not _cena.call("_ocupado") and _sinc().entrou and _sinc().pendentes() == 0)


## Toque na tela em cima do centro da casa.
func _tocar_na_casa(casa: Vector2i) -> void:
	# Um menu de ações aberto por um toque anterior fecharia com este toque.
	(_cena.get("_hud") as FarmHud).fechar_menu_de_acoes()
	var camera: Camera3D = _cena.get("_camera")
	var alvo: Vector3 = _cena.call("_centro_da_casa", casa)
	var na_mao: Dictionary = _cena.get("_na_mao")
	var objeto := (_cena.get("_fazenda") as Farm).objeto_em(casa)
	if na_mao.is_empty() and not objeto.is_empty():
		# Mão vazia em cima de um item: toca no meio dele.
		var meio := Vector2((objeto["casas"] as Rect2i).get_center()) * 0.5
		alvo = Vector3(meio.x, 0.0, meio.y)
	elif not na_mao.is_empty():
		# O item na mão fica centrado no toque: toca no centro do lugar que ele
		# teria com o canto em `casa`.
		var fazenda: Farm = _cena.get("_fazenda")
		var tamanho := fazenda.tamanho_do_objeto(String(na_mao["tipo"]), int(na_mao["rot"]))
		var centro := (Vector2(casa) + Vector2(tamanho) * 0.5) * 0.5
		alvo = Vector3(centro.x, 0.0, centro.y)
	var ponto := camera.unproject_position(alvo)
	_cena.call("_atualizar_foco", ponto)
	_cena.call("_ao_tocar", ponto)


## Muda a fazenda do aparelho e a do servidor do mesmo jeito.
func _mudar_as_duas(mudanca: Callable) -> void:
	for fazenda: Farm in [_fazenda(), _servidor.fazenda]:
		var estado := fazenda.para_dicionario()
		mudanca.call(estado)
		fazenda.carregar(estado)
	_cena.call("_atualizar_interface")


func _comprar_na_loja(aba: String, id: String) -> void:
	var loja := _hud().loja
	_cena.call("_abrir_loja")
	loja.mostrar_aba(aba)
	loja.selecionar(id)
	loja.confirmar_compra()


## Captura do terreno, com a janela da obra fechada para o canteiro aparecer.
func _foto_do_canteiro(nome: String) -> void:
	_hud().obra.fechar()
	await _foto(nome)


func _mao() -> Dictionary:
	return _cena.get("_na_mao")


func _no(canto: Vector2i) -> ObjetoDoTerreno:
	return (_cena.get("_objetos_no_mundo") as Dictionary).get(canto)


## Preço do material em Gemas (material não sai por moedas).
func _preco(material: String) -> int:
	return int(_fazenda().dados_do_material(material).get("gemas", 0))


## Quanto custa comprar tudo o que a receita da etapa pede.
func _custo_da_etapa(tipo: String, etapa: int) -> int:
	var total := 0
	var receita: Dictionary = (_fazenda().etapas_da_obra(tipo)[etapa] as Dictionary)["materiais"]
	for id: String in receita:
		total += int(receita[id]) * _preco(id)
	return total


## Compra pela janela da obra o que falta da etapa e entrega.
func _fazer_etapa(canto: Vector2i) -> void:
	var obra := _hud().obra
	if not obra.aberta():
		_abrir_a_obra(canto)
	for item: Dictionary in _fazenda().situacao_da_obra(canto)["itens"]:
		obra.comprar(String(item["id"]))
	obra.entregar()


## Toque na obra: abre o menu de ações (Vitor, 2026-12-10) e escolhe Abrir.
func _abrir_a_obra(canto: Vector2i) -> void:
	_tocar_na_casa(canto)
	var hud := _hud()
	if hud.menu_de_acoes_aberto() and hud.acoes_do_menu().has("abrir"):
		(hud.find_child("Acao_abrir", true, false) as BaseButton).pressed.emit()


func _iniciar(tipo: String, canto: Vector2i) -> void:
	_comprar_na_loja("Construções", tipo)
	_tocar_na_casa(canto)
	_hud().responder_confirmacao(true)


func _rodar() -> void:
	# === Parte 1: conta antiga, no nível 6, com a banca comprada pronta. ===
	_servidor = ServidorFalso.new(_config, _culturas)
	root.add_child(_servidor)
	var inicial := _servidor.fazenda.para_dicionario()
	inicial["nivel"] = 6
	inicial["moedas"] = MOEDAS_DA_CONTA
	# Material de obra sai por Gemas (Vitor, 2026-12-13).
	inicial["gemas"] = 5000
	# Do jeito que o save antigo guarda: sem o campo "obra".
	inicial["objetos"] = [{"tipo": "banca", "x": BANCA.x, "y": BANCA.y, "rot": 0, "desde": 1000.0}]
	inicial["sementes"] = {"batata": 20}
	_servidor.fazenda.carregar(inicial)
	await _abrir()
	_conferir(await _tudo_enviado(), "a cena entra na conta")
	var fazenda := _fazenda()
	var hud := _hud()
	var loja := hud.loja
	var dados_do_poco := fazenda.dados_do_objeto("poco")
	var custo_inicial := int(dados_do_poco.get("moedas", 0))

	# 1. A banca antiga continua pronta e valendo.
	_conferir(fazenda.objeto_em(BANCA).get("tipo", "") == "banca" and not fazenda.em_obra(BANCA), "a banca da conta antiga continua pronta")
	_conferir(fazenda.efeito_dos_objetos("bonus_de_venda_pct") == int((fazenda.dados_do_objeto("banca")["efeito"] as Dictionary)["bonus_de_venda_pct"]), "a banca antiga continua dando o bônus de venda")
	_conferir(_no(BANCA) != null and _no(BANCA).etapa_mostrada() == -1 and _no(BANCA).texto_da_placa() == "", "a banca antiga aparece como prédio pronto, sem placa de obra")
	_tocar_na_casa(BANCA)
	_conferir(not hud.obra.aberta(), "tocar na banca pronta não abre a janela de obra")
	await _foto("01-conta-antiga-com-banca")

	# 2. Feirinha: a obra mostra custo inicial, nível, etapas e benefício.
	_cena.call("_abrir_loja")
	loja.mostrar_aba("Construções")
	loja.selecionar("poco")
	var item: Dictionary = loja.call("_item_generico")
	_conferir(String((item["botao"] as Dictionary)["texto"]) == Textos.t("loja.iniciar_obra_por", custo_inicial), "o botão da loja é Iniciar obra, com o custo inicial")
	_conferir((item["lista"] as Array).size() == fazenda.etapas_da_obra("poco").size(), "a loja lista os materiais de cada etapa")
	_conferir(String((item["lista"] as Array)[1]).contains("pedras brutas"), "a etapa de revestimento pede pedras brutas")
	_conferir(String(item["descricao"]) == String(dados_do_poco["descricao"]) and (item["numeros"] as Array)[1][1] == str(int(dados_do_poco["nivel_minimo"])), "a loja mostra o benefício final e o nível")
	await _foto("02-feirinha-obra-do-poco")
	loja.selecionar("banca")
	_conferir(not bool((loja.call("_item_generico")["botao"] as Dictionary).get("ativo", false)), "com a banca pronta, o limite não deixa iniciar outra")
	loja.mostrar_aba("Materiais")
	_conferir(loja.ids_da_aba("Materiais") == fazenda.ids_dos_materiais(), "a aba Materiais vende todos os materiais")
	await _foto("03-feirinha-materiais")

	# 3. Escolher o lugar e desistir: não custa nada.
	loja.mostrar_aba("Construções")
	loja.selecionar("poco")
	loja.confirmar_compra()
	_conferir(not loja.aberta() and bool(_mao().get("obra", false)) and hud.em_edicao(), "Iniciar obra leva à escolha do lugar")
	_conferir(fazenda.moedas == MOEDAS_DA_CONTA and fazenda.quantos_tem("poco") == 0, "escolher o lugar ainda não cobra nem reserva nada")
	_tocar_na_casa(BANCA)
	_conferir(not hud.confirmacao_aberta(), "lugar ocupado não é aceito")
	_tocar_na_casa(POCO)
	_conferir(hud.confirmacao_aberta(), "lugar válido pede a confirmação")
	await _foto("04-confirmar-obra")
	hud.responder_confirmacao(false)
	_conferir(fazenda.moedas == MOEDAS_DA_CONTA and not fazenda.casa_tem_objeto(POCO) and not _mao().is_empty(), "responder Não mantém a escolha do lugar, sem cobrar")
	hud.pediu_sair_da_edicao.emit()
	_conferir(_mao().is_empty() and fazenda.moedas == MOEDAS_DA_CONTA and fazenda.quantos_tem("poco") == 0 and fazenda.quantos_guardados("poco") == 0, "cancelar o posicionamento não tem custo e não deixa nada guardado")
	_conferir(await _tudo_enviado() and _servidor.fazenda.moedas == MOEDAS_DA_CONTA, "o servidor também não cobrou nada")

	# 4. Iniciar de verdade. A resposta do servidor se perde uma vez: o reenvio
	# não pode cobrar de novo.
	_servidor.respostas_a_perder = 1
	_iniciar("poco", POCO)
	_conferir(fazenda.em_obra(POCO) and fazenda.etapa_da_obra(POCO) == 0, "confirmada, a obra aparece no terreno na primeira etapa")
	_conferir(fazenda.moedas == MOEDAS_DA_CONTA - custo_inicial, "só na confirmação o custo inicial é cobrado")
	_conferir(_mao().is_empty() and not hud.em_edicao(), "depois de iniciar, a escolha do lugar acaba")
	_conferir(_no(POCO) != null and _no(POCO).etapa_mostrada() == 0 and _no(POCO).texto_da_placa() == Textos.t("obra.placa", [1, 3]), "o canteiro mostra a etapa 1 de 3")
	_conferir(not _cena.call("_pedir", "colocar_terra", POCO), "a casa da obra fica reservada")
	_conferir(await _tudo_enviado() and _iguais(), "com a resposta perdida e o reenvio, aparelho e servidor ficam iguais")
	_conferir(_servidor.fazenda.moedas == MOEDAS_DA_CONTA - custo_inicial, "o reenvio não cobrou duas vezes")
	await _foto("05-canteiro-etapa-1")
	_comprar_na_loja("Construções", "poco")
	_conferir(_mao().is_empty() and fazenda.quantos_tem("poco") == 1, "a obra em andamento conta para o limite do poço")
	loja.fechar()
	_conferir(fazenda.efeito_dos_objetos("adianto_do_plantio_pct") == 0, "em obra, o poço não adianta o crescimento")

	# 5. Janela da obra e entrega parcial.
	_tocar_na_casa(POCO)
	_conferir(hud.menu_de_acoes_aberto() and hud.acoes_do_menu() == ["abrir", "mover", "excluir"], "tocar na obra abre o menu com Abrir, Mover e Excluir")
	await _foto("05a-menu-de-acoes-da-obra")
	(hud.find_child("Acao_abrir", true, false) as BaseButton).pressed.emit()
	var obra := hud.obra
	_conferir(obra.aberta() and obra.texto_da_etapa() == Textos.t("obra.etapa", [1, 3, "Escavação"]), "tocar na obra abre a janela com o nome da etapa")
	_conferir(not obra.pode_entregar(), "sem material nenhum, não há o que entregar")
	_conferir(obra.texto_de_como_obter("tabua").contains("Gemas") and obra.texto_de_como_obter("tabua").contains("colher"), "a janela diz como conseguir cada material")
	_conferir(obra.pode_pedir("tabua") and obra.find_child("Pedir", true, false) != null, "a janela tem o botão de pedir o material aos amigos")
	await _foto("06-janela-da-obra")
	var antes := fazenda.gemas
	var moedas_antes := fazenda.moedas
	_cena.call("_ao_pedir_comprar_material", "tabua", 3)
	_conferir(fazenda.quantos_materiais("tabua") == 3 and fazenda.gemas == antes - 3 * _preco("tabua") and fazenda.moedas == moedas_antes, "comprar material cobra só o material, em Gemas")
	_conferir(fazenda.situacao_da_obra(POCO)["itens"][0]["entregue"] == 0, "comprar não entrega: o material fica com o jogador")
	_conferir(obra.pode_entregar(), "com parte do material, dá para entregar")
	obra.entregar()
	_conferir(fazenda.quantos_materiais("tabua") == 0 and fazenda.etapa_da_obra(POCO) == 0, "a entrega parcial desconta o material e a etapa não avança")
	_conferir(obra.progresso_de("tabua") == Textos.t("obra.entregues", [3, 8]), "a janela mostra o que já foi entregue")
	await _foto("07-entrega-parcial")
	_conferir(await _tudo_enviado() and _iguais(), "a entrega parcial chega ao servidor")

	# 6. Sair e voltar: a etapa e a entrega parcial continuam lá.
	await _fechar()
	await _abrir()
	_conferir(await _tudo_enviado(), "a cena volta a entrar")
	fazenda = _fazenda()
	hud = _hud()
	obra = hud.obra
	loja = hud.loja
	_conferir(fazenda.em_obra(POCO) and fazenda.etapa_da_obra(POCO) == 0 and int(fazenda.situacao_da_obra(POCO)["itens"][0]["entregue"]) == 3, "depois de sair e voltar, a etapa e a entrega parcial estão preservadas")
	_conferir(_no(POCO) != null and _no(POCO).etapa_mostrada() == 0, "o canteiro volta na mesma etapa")

	# 7. Fora do ar: completa a etapa 1; a ação fica na fila e é aplicada uma vez.
	_servidor.fora_do_ar = true
	antes = fazenda.gemas
	var ja_pago := 3 * _preco("tabua")
	_fazer_etapa(POCO)
	_conferir(fazenda.etapa_da_obra(POCO) == 1, "com tudo entregue, a obra avança uma etapa")
	_conferir(fazenda.gemas == antes - (_custo_da_etapa("poco", 0) - ja_pago), "o que faltava da etapa foi completado com Gemas pelo preço dos materiais")
	_conferir(_no(POCO).etapa_mostrada() == 1 and _no(POCO).texto_da_placa() == Textos.t("obra.placa", [2, 3]), "o canteiro muda para a etapa 2")
	_conferir(obra.aberta() and obra.texto_da_etapa() == Textos.t("obra.etapa", [2, 3, "Revestimento de pedra"]), "a janela passa para a etapa seguinte")
	obra.entregar()
	_conferir(fazenda.etapa_da_obra(POCO) == 1, "tocar em entregar de novo, sem material, não avança outra etapa")
	await _foto_do_canteiro("08-canteiro-etapa-2")
	await _fechar()
	_servidor.fora_do_ar = false
	_servidor.respostas_a_perder = 1
	await _abrir()
	_conferir(await _tudo_enviado() and _iguais(), "de volta ao ar, a fila é aplicada e os dois lados ficam iguais")
	fazenda = _fazenda()
	hud = _hud()
	obra = hud.obra
	loja = hud.loja
	_conferir(_servidor.fazenda.etapa_da_obra(POCO) == 1 and _servidor.fazenda.quantos_materiais("tabua") == 0, "no servidor a obra avançou uma etapa só e nenhum material foi duplicado")

	# 8. Plantio antes de o poço ficar pronto: sem adianto.
	_cena.call("_escolher_ferramenta", 0)
	var agora: float = _cena.get("_relogio")
	for lado: Farm in [fazenda, _servidor.fazenda]:
		var estado := lado.para_dicionario()
		estado["casas"] = [{"x": 0, "y": 0}, {"x": 4, "y": 0}]
		lado.carregar(estado)
	var id_antes: String = _cena.call("_novo_id")
	_conferir(fazenda.plantar(Vector2i(0, 0), "batata", agora, id_antes)["ok"], "planta batata com a obra em andamento")
	_cena.call("_enviar", Operacoes.PLANTAR, {"x": 0, "y": 0, "cultura": "batata"}, id_antes)
	var plantio_sem_poco := agora
	_conferir(absf(fazenda.plantado_em(Vector2i(0, 0)) - agora) < 5.0, "com o poço em obra, o plantio não ganha adianto")

	# 9. Etapas 2 e 3: a última conclui e o benefício começa.
	_fazer_etapa(POCO)
	_conferir(fazenda.etapa_da_obra(POCO) == 2 and _no(POCO).etapa_mostrada() == 2, "a etapa 2 concluída leva à etapa 3")
	await _foto_do_canteiro("09-canteiro-etapa-3")
	_abrir_a_obra(POCO)
	_conferir(obra.texto_do_botao() == Textos.t("obra.faltam_materiais"), "sem materiais, o botão diz que falta material")
	for faltando: Dictionary in fazenda.situacao_da_obra(POCO)["itens"]:
		obra.comprar(String(faltando["id"]))
	_conferir(obra.texto_do_botao() == Textos.t("obra.entregar_e_terminar"), "com tudo em mãos na última etapa, o botão termina a obra")
	await _foto("10-ultima-entrega")
	obra.entregar()
	_conferir(not fazenda.em_obra(POCO) and fazenda.objeto_em(POCO).get("tipo", "") == "poco", "a última entrega termina a obra")
	_conferir(not obra.aberta(), "a janela fecha quando a obra termina")
	_conferir(_no(POCO).etapa_mostrada() == -1 and _no(POCO).texto_da_placa() == "", "o poço pronto aparece no lugar do canteiro")
	_conferir(fazenda.efeito_dos_objetos("adianto_do_plantio_pct") == int((dados_do_poco["efeito"] as Dictionary)["adianto_do_plantio_pct"]), "pronto, o poço passa a adiantar o crescimento")
	_conferir(absf(fazenda.plantado_em(Vector2i(0, 0)) - plantio_sem_poco) < 5.0, "o que foi plantado antes de o poço ficar pronto não muda")
	var id_depois: String = _cena.call("_novo_id")
	agora = _cena.get("_relogio")
	_conferir(fazenda.plantar(Vector2i(4, 0), "batata", agora, id_depois)["ok"], "planta batata com o poço pronto")
	_cena.call("_enviar", Operacoes.PLANTAR, {"x": 4, "y": 0, "cultura": "batata"}, id_depois)
	_conferir(fazenda.plantado_em(Vector2i(4, 0)) < agora - 100.0, "o plantio novo, depois do poço pronto, já nasce adiantado")
	_conferir(fazenda.custo_total_da_obra("poco") == custo_inicial, "material não sai por moedas: em moedas a obra custa só o inicial")
	await _foto("11-poco-pronto")
	_conferir(await _tudo_enviado() and _iguais(), "a obra terminada chega ao servidor")
	_tocar_na_casa(POCO)
	_conferir(not obra.aberta() and not hud.acoes_do_menu().has("abrir"), "no poço pronto o menu não tem Abrir")

	# 10. Galinheiro: o relógio do primeiro ovo começa na conclusão.
	_iniciar("galinheiro", GALINHEIRO)
	_conferir(fazenda.em_obra(GALINHEIRO), "a obra do galinheiro começa")
	await _foto("12-galinheiro-etapa-1")
	_fazer_etapa(GALINHEIRO)
	await _foto_do_canteiro("13-galinheiro-etapa-2")
	_fazer_etapa(GALINHEIRO)
	await _foto_do_canteiro("14-galinheiro-etapa-3")
	_conferir(await _tudo_enviado() and _iguais(), "as etapas do galinheiro chegam ao servidor")
	# O tempo passa com a obra parada na última etapa: nada de ovo.
	var producao: Dictionary = fazenda.dados_do_objeto("galinheiro")["producao"]
	_servidor.adianto = float(producao["intervalo_s"]) * 3.0
	_sinc().conferir_agora()
	await _esperar(1.0)
	agora = _cena.get("_relogio")
	_conferir(fazenda.producao_pronta(GALINHEIRO, agora) == 0, "galinheiro em obra não produz, por mais que o tempo passe")
	_abrir_a_obra(GALINHEIRO)
	_conferir(obra.aberta(), "tocar no galinheiro em obra abre a obra, não recolhe ovos")
	_fazer_etapa(GALINHEIRO)
	agora = _cena.get("_relogio")
	_conferir(not fazenda.em_obra(GALINHEIRO) and fazenda.producao_pronta(GALINHEIRO, agora) == 0, "recém-terminado, o galinheiro ainda não tem ovo")
	_conferir(fazenda.producao_pronta(GALINHEIRO, agora + float(producao["intervalo_s"]) + 1.0) == 1, "o primeiro ovo sai um ciclo depois da conclusão")
	await _foto("15-galinheiro-pronto")
	_conferir(await _tudo_enviado() and _iguais(), "o galinheiro pronto chega ao servidor")

	# 11. Depósito: os materiais aparecem lá, sem ocupar lugar.
	_cena.call("_ao_pedir_comprar_material", "corda", 2)
	_conferir(hud.deposito.texto_dos_materiais() == "2 cordas", "o depósito mostra os materiais que o jogador tem")
	_conferir(await _tudo_enviado() and _iguais(), "a compra de material chega ao servidor")
	await _fechar()
	_servidor.queue_free()

	# === Parte 2: conta nova no nível 4: a banca só rende depois de pronta. ===
	_apagar_arquivos()
	_servidor = ServidorFalso.new(_config, _culturas)
	root.add_child(_servidor)
	inicial = _servidor.fazenda.para_dicionario()
	inicial["nivel"] = 4
	inicial["moedas"] = MOEDAS_DA_CONTA
	# Material de obra sai por Gemas (Vitor, 2026-12-13).
	inicial["gemas"] = 5000
	inicial["colheita"] = {"tomate": 20}
	_servidor.fazenda.carregar(inicial)
	await _abrir()
	_conferir(await _tudo_enviado(), "a conta nova entra")
	fazenda = _fazenda()
	hud = _hud()
	var preco := fazenda.preco_de_venda("tomate")
	var bonus := int((fazenda.dados_do_objeto("banca")["efeito"] as Dictionary)["bonus_de_venda_pct"])
	_iniciar("banca", BANCA)
	_conferir(fazenda.em_obra(BANCA) and fazenda.efeito_dos_objetos("bonus_de_venda_pct") == 0, "com a banca em obra, não há bônus de venda")
	antes = fazenda.moedas
	_cena.call("_ao_pedir_venda", "tomate", 10)
	_conferir(fazenda.moedas == antes + 10 * preco, "a venda com a banca em obra paga o preço normal")
	await _foto("16-banca-etapa-1")
	_fazer_etapa(BANCA)
	await _foto_do_canteiro("17-banca-etapa-2")
	_fazer_etapa(BANCA)
	await _foto_do_canteiro("18-banca-etapa-3")
	_conferir(fazenda.efeito_dos_objetos("bonus_de_venda_pct") == 0, "na última etapa, a banca ainda não dá bônus")
	_fazer_etapa(BANCA)
	_conferir(not fazenda.em_obra(BANCA) and fazenda.efeito_dos_objetos("bonus_de_venda_pct") == bonus and bonus > 0, "pronta, a banca passa a dar o bônus de venda")
	antes = fazenda.moedas
	_cena.call("_ao_pedir_venda", "tomate", 10)
	@warning_ignore("integer_division")
	_conferir(fazenda.moedas == antes + 10 * preco + 10 * preco * bonus / 100, "a venda depois da banca pronta já paga com o bônus")
	await _foto("19-banca-pronta")
	# Banca pronta pode ser guardada e posta de novo, como antes.
	_cena.call("_escolher_ferramenta", 5)
	_tocar_na_casa(BANCA)
	hud.responder_confirmacao(true)
	_conferir(fazenda.quantos_guardados("banca") == 1, "a banca pronta ainda pode ser guardada")
	_cena.call("_escolher_ferramenta", 0)
	_conferir(await _tudo_enviado() and _iguais(), "aparelho e servidor iguais no fim")
	await _fechar()

	_apagar_arquivos()
	print("%d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)
