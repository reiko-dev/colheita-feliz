extends SceneTree
## Teste da fase 2 na cena, contra o servidor de mentira: as abas novas da
## loja, construções e decorações (comprar, pôr, girar, mover, guardar e
## recolher), ferramentas, compra de casa e de bloco, cenário por estágio,
## missões, conquistas e a meta da semana.
##
## Uso, depois de importar o projeto uma vez:
##   godot --headless --path . -s tests/cena_fase2.gd
## Com `-- --fotos=<pasta>` (e sem --headless) salva uma captura de cada etapa.
## Sai com código 1 se alguma verificação falhar.

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://teste_cena_fase2.json"
const FILA := "user://teste_cena_fase2_fila.json"
## Moedas da conta do teste: bastam para todas as compras do roteiro, seja qual
## for o preço em data/. Os valores conferidos saem de data/, não daqui.
const MOEDAS_DA_CONTA := 5000000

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


func _cor_do_fantasma() -> Color:
	return (_cena.get("_material_do_fantasma") as ShaderMaterial).get_shader_parameter("cor")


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


## Termina a obra que está no canto: em cada etapa compra o que falta pela
## janela da obra e entrega.
func _terminar_obra(canto: Vector2i) -> void:
	var fazenda := _fazenda()
	var obra := _hud().obra
	_cena.call("_abrir_obra", canto)
	var voltas := 0
	while fazenda.em_obra(canto) and voltas < 10:
		voltas += 1
		for item: Dictionary in fazenda.situacao_da_obra(canto)["itens"]:
			obra.comprar(String(item["id"]))
		obra.entregar()
	obra.fechar()


## Moedas do primeiro marco de uma conquista, lidas de data/missoes.json.
func _moedas_do_primeiro_marco(id: String) -> int:
	var missoes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/missoes.json"))
	for conquista: Dictionary in missoes.get("conquistas", []):
		if String(conquista.get("id", "")) == id:
			return int(((conquista["marcos"] as Array)[0] as Dictionary).get("moedas", 0))
	return 0


func _rodar() -> void:
	# A conta já existe no servidor, no nível 6 e com moedas para as compras.
	_servidor = ServidorFalso.new(_config, _culturas)
	root.add_child(_servidor)
	var inicial := _servidor.fazenda.para_dicionario()
	inicial["nivel"] = 6
	inicial["moedas"] = MOEDAS_DA_CONTA
	# Material de obra sai por Gemas (Vitor, 2026-12-13).
	inicial["gemas"] = 5000
	_servidor.fazenda.carregar(inicial)
	_servidor.revisao = 1
	_servidor.save_local_migrado = true
	await _abrir()
	_conferir(await _tudo_enviado(), "entra no servidor")
	var fazenda := _fazenda()
	var hud := _hud()
	_conferir(fazenda.nivel == 6 and fazenda.moedas == MOEDAS_DA_CONTA, "o aparelho adota a fazenda da conta")

	# 1. Loja: as abas novas têm itens.
	_cena.call("_abrir_loja")
	var loja := hud.loja
	_conferir(loja.ids_da_aba("Sementes").size() == 10, "a loja vende as 10 culturas")
	_conferir(loja.ids_da_aba("Construções") == ["banca", "poco", "galinheiro", "estabulo"], "a aba Construções tem a banca, o poço, o galinheiro e o estábulo")
	_conferir(loja.ids_da_aba("Decoração").size() >= 6, "a aba Decoração tem os enfeites")
	_conferir(loja.ids_da_aba("Ferramentas").size() == 4, "a aba Ferramentas tem as 4 melhorias")
	_conferir(loja.ids_da_aba("Expansões").has("casa") and loja.ids_da_aba("Expansões").has("leste"), "a aba Expansões tem a casa avulsa e os blocos vizinhos")
	loja.mostrar_aba("Construções")
	await _foto("01-loja-construcoes")
	loja.mostrar_aba("Decoração")
	await _foto("02-loja-decoracao")
	loja.mostrar_aba("Expansões")
	await _foto("03-loja-expansoes")
	loja.mostrar_aba("Ferramentas")
	await _foto("04-loja-ferramentas")
	loja.mostrar_aba("Sementes")
	await _foto("05-loja-sementes")

	# 2. Comprar e pôr o poço: ele vem para a mão e o jogador escolhe a casa.
	_comprar_na_loja("Construções", "poco")
	_conferir(not loja.aberta() and not (_cena.get("_na_mao") as Dictionary).is_empty(), "o item comprado vem para a mão")
	_conferir(hud.em_edicao() and hud.texto_da_edicao() != "", "o HUD entra no modo de edição")
	_conferir(fazenda.quantos_guardados("poco") == 0 and fazenda.moedas == MOEDAS_DA_CONTA, "escolher a obra na loja ainda não cobra nada")
	var camera: Camera3D = _cena.get("_camera")
	_cena.call("_atualizar_foco", camera.unproject_position(Vector3(5.0, 0.0, 5.0)))
	await _foto("06-poco-na-mao")
	_tocar_na_casa(Vector2i(8, 8))
	_conferir(hud.confirmacao_aberta() and not fazenda.casa_tem_objeto(Vector2i(8, 8)), "o toque no lugar pede a confirmação da obra")
	hud.responder_confirmacao(true)
	_conferir(fazenda.em_obra(Vector2i(8, 8)) and fazenda.moedas == MOEDAS_DA_CONTA - int(fazenda.dados_do_objeto("poco").get("moedas", 0)), "confirmada, a obra cobra o custo inicial e ocupa a casa")
	_conferir(fazenda.efeito_dos_objetos("adianto_do_plantio_pct") == 0, "em obra, o poço ainda não adianta o crescimento")
	_terminar_obra(Vector2i(8, 8))
	_conferir(fazenda.casa_tem_objeto(Vector2i(8, 8)) and not fazenda.em_obra(Vector2i(8, 8)), "entregues os materiais, o poço fica pronto na casa escolhida")
	_conferir(not hud.em_edicao(), "depois de pôr, o modo de edição acaba")
	_conferir((_cena.get("_objetos_no_mundo") as Dictionary).has(Vector2i(8, 8)), "o poço aparece no mundo")
	_conferir(not _cena.call("_pedir", "colocar_terra", Vector2i(8, 8)), "não dá para preparar terra na casa do poço")
	_comprar_na_loja("Construções", "poco")
	_conferir((_cena.get("_na_mao") as Dictionary).is_empty() and fazenda.quantos_tem("poco") == 1, "o limite de um poço é respeitado")
	loja.fechar()

	# 3. Galinheiro (2 x 2) e banca (2 x 1, girada).
	_comprar_na_loja("Construções", "galinheiro")
	_tocar_na_casa(Vector2i(8, 8))
	_conferir(not hud.confirmacao_aberta() and fazenda.quantos_tem("galinheiro") == 0, "o galinheiro não vai para cima do poço")
	_cena.call("_atualizar_fantasma")
	_conferir(_cor_do_fantasma() == _cena.COR_INVALIDO, "em cima do poço, o fantasma do galinheiro fica vermelho")
	var lugar_livre := Vector3(1.0, 0.0, 7.25)
	_cena.call("_atualizar_foco", (_cena.get("_camera") as Camera3D).unproject_position(lugar_livre))
	_cena.call("_atualizar_fantasma")
	_conferir(_cor_do_fantasma() == _cena.COR_VALIDO, "em lugar livre, o fantasma do galinheiro fica verde")
	_tocar_na_casa(Vector2i(0, 12))
	hud.responder_confirmacao(true)
	_terminar_obra(Vector2i(0, 12))
	_conferir(fazenda.objeto_em(Vector2i(0, 12)).get("tipo", "") == "galinheiro", "o galinheiro ocupa as casas livres tocadas")
	_conferir(fazenda.casa_tem_objeto(Vector2i(3, 16)) and not fazenda.casa_tem_objeto(Vector2i(4, 16)), "o galinheiro ocupa 4 x 5 tiles")
	_comprar_na_loja("Construções", "banca")
	hud.pediu_girar.emit()
	_conferir(int((_cena.get("_na_mao") as Dictionary)["rot"]) == 1, "o botão Girar gira o item da mão")
	_tocar_na_casa(Vector2i(12, 12))
	hud.responder_confirmacao(true)
	_conferir(fazenda.efeito_dos_objetos("bonus_de_venda_pct") == 0, "em obra, a banca ainda não dá bônus")
	_terminar_obra(Vector2i(12, 12))
	var banca := fazenda.objeto_em(Vector2i(12, 12))
	_conferir(banca.get("tipo", "") == "banca" and int(banca.get("rot", 0)) == 1, "a banca fica girada")
	_conferir((banca["casas"] as Rect2i).size == Vector2i(4, 2), "girada, a banca ocupa 4 x 2 tiles")
	_conferir(fazenda.efeito_dos_objetos("bonus_de_venda_pct") == 10, "com a banca no terreno, a venda rende mais")
	await _foto("07-construcoes-no-terreno")

	# 4. Decoração: várias do mesmo item, uma atrás da outra.
	_comprar_na_loja("Decoração", "canteiro")
	_tocar_na_casa(Vector2i(0, 0))
	_conferir(fazenda.objeto_em(Vector2i(0, 0)).get("tipo", "") == "canteiro", "o canteiro de flores é posto")
	_comprar_na_loja("Decoração", "lamparina")
	_tocar_na_casa(Vector2i(4, 0))
	_conferir(fazenda.objeto_em(Vector2i(4, 0)).get("tipo", "") == "lamparina", "a lamparina é posta")
	_conferir(await _tudo_enviado(), "as compras e os itens chegam ao servidor")
	_conferir(_iguais(), "aparelho e servidor iguais depois de construir")

	# 5. Mover: a ferramenta Mover pega o item, e o toque solta em outro lugar.
	_cena.call("_escolher_ferramenta", 4)
	_tocar_na_casa(Vector2i(8, 8))
	_conferir((_cena.get("_na_mao") as Dictionary).get("de") == Vector2i(8, 8), "com o Mover, o toque pega o poço")
	_tocar_na_casa(Vector2i(0, 12))
	_conferir(fazenda.casa_tem_objeto(Vector2i(8, 8)) and hud.em_edicao(), "o poço não vai para cima do galinheiro")
	_tocar_na_casa(Vector2i(8, 4))
	_conferir(fazenda.objeto_em(Vector2i(8, 4)).get("tipo", "") == "poco" and not fazenda.casa_tem_objeto(Vector2i(8, 8)), "o poço muda de casa")

	# 6. Guardar: Excluir pergunta e manda o item para os guardados.
	_cena.call("_escolher_ferramenta", 5)
	_tocar_na_casa(Vector2i(12, 12))
	_conferir(hud.confirmacao_aberta(), "com o Excluir, o toque na banca pergunta antes de guardar")
	hud.responder_confirmacao(true)
	_conferir(fazenda.quantos_guardados("banca") == 1 and not fazenda.casa_tem_objeto(Vector2i(12, 12)), "a banca vai para os guardados")
	_conferir(fazenda.efeito_dos_objetos("bonus_de_venda_pct") == 0, "guardada, a banca não dá bônus")
	_cena.call("_escolher_ferramenta", 0)
	_cena.call("_ao_pedir_colocar", "banca")
	_conferir(not (_cena.get("_na_mao") as Dictionary).is_empty(), "o item guardado volta para a mão pela loja")
	hud.pediu_sair_da_edicao.emit()
	_conferir((_cena.get("_na_mao") as Dictionary).is_empty() and fazenda.quantos_guardados("banca") == 1, "sair da edição não gasta o item")
	# Pelo botão Guardar da faixa: pega a lamparina e guarda.
	_cena.call("_escolher_ferramenta", 4)
	_tocar_na_casa(Vector2i(4, 0))
	hud.pediu_guardar.emit()
	_conferir(fazenda.quantos_guardados("lamparina") == 1 and not fazenda.casa_tem_objeto(Vector2i(4, 0)), "o botão Guardar tira o item do terreno")
	_cena.call("_escolher_ferramenta", 0)

	# 7. Produção: o galinheiro rende com o tempo e o toque com Colher recolhe.
	_cena.call("_escolher_ferramenta", 3)
	_tocar_na_casa(Vector2i(0, 12))
	_conferir(fazenda.moedas == _servidor.fazenda.moedas, "sem produção pronta, o toque não rende nada")
	# O relógio do jogo segue o do servidor a cada conferência.
	_servidor.adianto = 1300.0
	_sinc().conferir_agora()
	await _esperar(1.0)
	var no_galinheiro: ObjetoDoTerreno = (_cena.get("_objetos_no_mundo") as Dictionary)[Vector2i(0, 12)]
	_conferir(no_galinheiro.producao_mostrada() == 2, "o selo mostra os 2 ovos prontos")
	await _foto("08-galinheiro-com-ovos")
	var antes := fazenda.moedas
	# Com Mover ou Excluir o toque não recolhe; sem ferramenta, recolhe
	# direto (colheita automática, Vitor, 2026-12-10).
	_cena.call("_escolher_ferramenta", 4)
	_conferir((_cena.call("_alvo_da_colheita_automatica", (_cena.get("_camera") as Camera3D).unproject_position(no_galinheiro.global_position)) as Dictionary).is_empty(), "com Mover, o galinheiro pronto não vira colheita automática")
	_cena.call("_escolher_ferramenta", 0)
	_tocar_na_casa(Vector2i(0, 12))
	_conferir(fazenda.moedas == antes + 2 * int((fazenda.dados_do_objeto("galinheiro")["producao"] as Dictionary)["moedas"]), "recolher os ovos rende as moedas")
	_conferir(await _tudo_enviado(), "mover, guardar e recolher chegam ao servidor")
	_conferir(_iguais(), "aparelho e servidor iguais depois de mover, guardar e recolher")

	# 8. Ferramentas: encurtam a ação e apressam o passo.
	_comprar_na_loja("Ferramentas", "enxada_reforcada")
	_conferir(fazenda.tem_ferramenta("enxada_reforcada") and is_equal_approx(fazenda.fator_da_acao("colocar_terra"), 0.5), "a enxada reforçada corta o tempo da terra pela metade")
	var passo: float = (_cena.get("_fazendeiro") as Farmer).velocidade
	_comprar_na_loja("Ferramentas", "botas")
	_conferir((_cena.get("_fazendeiro") as Farmer).velocidade > passo * 1.2, "com as botas, o agricultor anda mais rápido")
	antes = fazenda.moedas
	_comprar_na_loja("Ferramentas", "botas")
	_conferir(fazenda.moedas == antes, "ferramenta que já tem não é comprada de novo")
	loja.fechar()
	_conferir(_cena.call("_pedir", "colocar_terra", Vector2i(20, 20)), "prepara um tile com a enxada reforçada")
	_conferir(await _ate(func() -> bool: return int(_cena.get("_fase")) == 2), "o personagem começa a trabalhar")
	_conferir(is_equal_approx(float(_cena.get("_duracao_da_acao")), 0.75), "a ação dura metade do tempo")
	await _tudo_enviado()

	# 9. Território: casa por casa e em bloco.
	var area := fazenda.casas_da_area()
	var cenario: Cenario = _cena.get("_cenario")
	_conferir(cenario.estagio() == 0 and cenario.blocos() > 4, "o cenário do quintal vem em blocos")
	var postes_antes: int = (_cena.get("_cerca") as Cerca).get_child(0).multimesh.instance_count
	_cena.call("_abrir_loja")
	loja.mostrar_aba("Expansões")
	loja.selecionar("casa")
	loja.confirmar_compra()
	_conferir(bool(_cena.get("_comprando_casa")) and hud.em_edicao(), "o item da casa entra na compra pelo terreno")
	_tocar_na_casa(Vector2i(40, 40))
	_conferir(fazenda.casas_da_area() == area, "casa longe da área não é comprada")
	antes = fazenda.moedas
	var preco := fazenda.preco_da_casa()
	_tocar_na_casa(Vector2i(24, 0))
	_conferir(fazenda.dentro_da_area(Vector2i(6, 0)) and fazenda.moedas == antes - preco, "a casa vizinha é comprada pelo preço da vez")
	_tocar_na_casa(Vector2i(28, 0))
	_conferir(fazenda.dentro_da_area(Vector2i(7, 0)) and fazenda.preco_da_casa() > preco, "o preço da casa sobe a cada compra")
	_conferir((_cena.get("_cerca") as Cerca).get_child(0).multimesh.instance_count != postes_antes, "a cerca contorna as casas novas")
	await _foto("09-casas-avulsas")
	hud.pediu_sair_da_edicao.emit()
	_conferir(not bool(_cena.get("_comprando_casa")), "o botão Pronto sai da compra de casas")
	_conferir(cenario.estagio() == 1, "com casas nos quintais vizinhos, o cenário muda de estágio")
	var sitio := fazenda.limite_do_estagio(2)
	var livre := Rect2(Vector2(sitio.position) * 2.0, Vector2(sitio.size) * 2.0)
	_conferir(int(cenario.contagem()["arvore"]) > 0 and cenario.tem_peca_em(livre), "o mato cobre a terra que ainda não é do jogador")
	_conferir(not cenario.tem_peca_em(Rect2(0.5, 0.5, 11.0, 11.0)), "não nasce mato na terra do jogador")
	_comprar_na_loja("Expansões", "sul")
	_conferir(fazenda.terrenos_do_jogador().has("sul"), "o bloco inteiro é comprado pela loja")
	_conferir(_cena.call("_pedir", "colocar_terra", Vector2i(8, 28)), "o terreno novo aceita terra")
	_conferir(await _tudo_enviado(), "as expansões chegam ao servidor")
	_conferir(_iguais(), "aparelho e servidor iguais depois de expandir")
	await _foto("10-bloco-comprado")

	# 10. Missões: progresso, resgate único e selo no botão.
	_cena.call("_abrir_missoes")
	_conferir(hud.missoes.aberta() and hud.missoes.linhas() == 3, "a janela mostra as 3 missões do dia")
	await _foto("11-missoes-do-dia")
	var missao: Dictionary = fazenda.missoes_do_periodo("diaria")[0]
	_conferir(not missao["completa"], "a missão começa incompleta")
	antes = fazenda.moedas
	hud.missoes.resgatar_missao("diaria", String(missao["id"]))
	_conferir(fazenda.moedas == antes, "missão incompleta não paga")
	_mudar_as_duas(func(estado: Dictionary) -> void:
		var estatisticas: Dictionary = estado["estatisticas"]
		estatisticas[missao["estatistica"]] = int(estatisticas.get(missao["estatistica"], 0)) + int(missao["alvo"]))
	_conferir(hud.recompensas_mostradas() >= 1, "o botão Missões mostra que há recompensa pronta")
	await _foto("12-missao-completa")
	hud.missoes.resgatar_missao("diaria", String(missao["id"]))
	_conferir(fazenda.moedas == antes + int(missao["moedas"]), "a missão completa paga a recompensa")
	hud.missoes.resgatar_missao("diaria", String(missao["id"]))
	_conferir(fazenda.moedas == antes + int(missao["moedas"]), "a mesma missão não paga duas vezes")
	hud.missoes.mostrar_aba("semanal")
	_conferir(hud.missoes.linhas() == 3, "a aba Semanais mostra 3 missões")
	hud.missoes.mostrar_aba("mensal")
	_conferir(hud.missoes.linhas() == 2, "a aba Mensais mostra 2 missões")

	# 11. Conquistas: cada marco paga uma vez.
	hud.missoes.mostrar_aba("conquistas")
	_conferir(hud.missoes.linhas() >= 5, "a aba Conquistas lista as conquistas")
	_mudar_as_duas(func(estado: Dictionary) -> void: (estado["estatisticas"] as Dictionary)["colheitas"] = 10)
	await _foto("13-conquistas")
	antes = fazenda.moedas
	var do_marco := _moedas_do_primeiro_marco("colheitas")
	hud.missoes.resgatar_conquista("colheitas")
	_conferir(fazenda.moedas == antes + do_marco and int(fazenda.conquistas.get("colheitas", 0)) == 1, "o primeiro marco da conquista paga")
	hud.missoes.resgatar_conquista("colheitas")
	_conferir(fazenda.moedas == antes + do_marco, "o marco seguinte ainda não paga")
	_conferir(await _tudo_enviado(), "os resgates chegam ao servidor")
	_conferir(_iguais(), "aparelho e servidor iguais depois dos resgates")

	# 12. Meta da semana: vem do servidor e paga uma vez.
	hud.missoes.mostrar_aba("meta")
	_cena.call("_buscar_meta")
	await _esperar(0.3)
	_conferir(hud.missoes.linhas() >= 1, "a meta da semana aparece")
	antes = fazenda.moedas
	hud.missoes.resgatar_meta()
	await _esperar(0.5)
	_conferir(_servidor.fazenda.moedas == antes, "meta incompleta não paga")
	_servidor.meta["total"] = 1300
	_servidor.meta["minha"] = 700
	_servidor.meta["alvo"] = 1200
	_servidor.meta["participantes"] = 2
	_servidor.meta["amigos"] = [{"apelido": "Bia", "unidades": 600}]
	_cena.call("_buscar_meta")
	await _esperar(0.3)
	await _foto("14-meta-da-semana")
	hud.missoes.resgatar_meta()
	_conferir(await _ate(func() -> bool: return _fazenda().moedas == antes + 300), "a meta alcançada paga a recompensa")
	hud.missoes.resgatar_meta()
	await _esperar(0.5)
	_conferir(_servidor.fazenda.moedas == antes + 300, "a meta não paga duas vezes")
	hud.missoes.fechar()

	# 13. Fechar e abrir: tudo continua no lugar.
	var objetos := fazenda.objetos().size()
	await _fechar()
	await _abrir()
	await _tudo_enviado()
	fazenda = _fazenda()
	_conferir(fazenda.objetos().size() == objetos and (_cena.get("_objetos_no_mundo") as Dictionary).size() == objetos, "as construções voltam depois de fechar e abrir")
	_conferir(fazenda.tem_ferramenta("botas") and fazenda.dentro_da_area(Vector2i(7, 0)) and fazenda.terrenos_do_jogador().has("sul"), "ferramentas e terras continuam com o jogador")
	_conferir((_cena.get("_cenario") as Cenario).estagio() == 1, "o cenário abre no estágio certo")
	_conferir(_iguais(), "aparelho e servidor iguais depois de abrir de novo")
	await _foto("15-depois-de-abrir-de-novo")

	await _fechar()
	_apagar_arquivos()
	print("%d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)
