extends SceneTree
## Teste do estábulo na cena, contra o servidor de mentira: a obra em 4
## etapas, o modelo do nível 1, guardar cavalos pelo menu, o selo, escovar
## todos com um toque, a janela (vagas, soltar, melhorar), os 5 modelos dos
## níveis, o estábulo que não vai para os guardados e aparelho igual ao
## servidor no fim.
##
## Uso, depois de importar o projeto uma vez:
##   godot --headless --path . -s tests/cena_estabulo.gd
## Com `-- --fotos=<pasta>` (e sem --headless) salva capturas.
## Sai com código 1 se alguma verificação falhar.

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://teste_cena_estabulo.json"
const FILA := "user://teste_cena_estabulo_fila.json"
const ESTABULO := Vector2i(12, 14)
const CAVALOS := [Vector2i(0, 12), Vector2i(3, 12), Vector2i(6, 12)]
const TRES_DIAS := 3 * 24 * 3600.0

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
	if _fotos != "":
		DirAccess.make_dir_recursive_absolute(_fotos)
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


## Captura com a câmera livre apontada para o estábulo.
func _foto(nome: String, de_perto: bool = true) -> void:
	if _fotos == "":
		return
	var rig: Node = _cena.get("_suporte_da_camera")
	if de_perto:
		rig.set("seguindo", false)
		rig.call("centralizar", true)
		var centro := (Vector2(ESTABULO) + Vector2(3.0, 3.0)) * 0.5
		rig.set("_ponto_livre", Vector3(centro.x - 0.6, 0.0, centro.y - 1.6))
		rig.set("_giro_alvo", deg_to_rad(30.0))
		rig.set("_inclinacao_alvo", deg_to_rad(38.0))
		rig.set("_distancia_alvo", float(rig.call("distancia_alvo")) * 0.5)
	await _esperar(2.0)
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


func _tocar_na_casa(casa: Vector2i) -> void:
	_hud().fechar_menu_de_acoes()
	var camera: Camera3D = _cena.get("_camera")
	var alvo: Vector3 = _cena.call("_centro_da_casa", casa)
	var na_mao: Dictionary = _cena.get("_na_mao")
	var objeto := _fazenda().objeto_em(casa)
	if na_mao.is_empty() and not objeto.is_empty():
		var meio := Vector2((objeto["casas"] as Rect2i).get_center()) * 0.5
		alvo = Vector3(meio.x, 0.0, meio.y)
	elif not na_mao.is_empty():
		var tamanho := _fazenda().tamanho_do_objeto(String(na_mao["tipo"]), int(na_mao["rot"]))
		var centro := (Vector2(casa) + Vector2(tamanho) * 0.5) * 0.5
		alvo = Vector3(centro.x, 0.0, centro.y)
	var ponto := camera.unproject_position(alvo)
	_cena.call("_atualizar_foco", ponto)
	_cena.call("_ao_tocar", ponto)


func _escolher_no_menu(acao: String) -> bool:
	var hud := _hud()
	if not hud.menu_de_acoes_aberto() or not hud.acoes_do_menu().has(acao):
		return false
	(hud.find_child("Acao_" + acao, true, false) as BaseButton).pressed.emit()
	return true


## Muda a fazenda do aparelho e a do servidor do mesmo jeito.
func _mudar_as_duas(mudanca: Callable) -> void:
	for fazenda: Farm in [_fazenda(), _servidor.fazenda]:
		var estado := fazenda.para_dicionario()
		mudanca.call(estado)
		fazenda.carregar(estado)
	_cena.call("_sincronizar_objetos")
	_cena.call("_atualizar_interface")


func _no(canto: Vector2i) -> ObjetoDoTerreno:
	return (_cena.get("_objetos_no_mundo") as Dictionary).get(canto)


func _conferir_material(nivel: int) -> void:
	var modelo := _no(ESTABULO).get_node("Corpo/Modelo")
	var malhas := modelo.get_child(0).find_children("*", "MeshInstance3D")
	_conferir(not malhas.is_empty(), "modelo do nível %d com malha" % nivel)
	for malha: MeshInstance3D in malhas:
		var mat := malha.get_active_material(0) as ShaderMaterial
		_conferir(mat != null and mat.get_shader_parameter("textura_albedo") != null \
			and mat.get_shader_parameter("cores_lineares_da_malha") == true \
			and malha.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] != null, "relevo e tinta do nível %d" % nivel)


func _conferir_cavalos(no: ObjetoDoTerreno, quantidade: int) -> void:
	var cavalos := no.get_node_or_null("Corpo/Modelo/Cavalos")
	_conferir(cavalos != null and cavalos.get_child_count() == quantidade, "quantidade de cavalos visíveis: %d" % quantidade)
	if cavalos == null:
		return
	var animais := _fazenda().animais_no_abrigo(ESTABULO)
	for i in mini(quantidade, cavalos.get_child_count()):
		var lugar := cavalos.get_node("Lugar%d" % i)
		_conferir(lugar.get_meta("tipo") == animais[i]["tipo"], "a baia %d mostra o animal guardado" % i)
		_conferir(ModeloGlb.achar_tocador(lugar).current_animation == "parado", "cavalo animado na baia %d" % i)
		_conferir(not lugar.find_children("*", "SkeletonModifier3D", true, false).is_empty(), "postura na baia %d" % i)


func _rodar() -> void:
	_servidor = ServidorFalso.new(_config, _culturas)
	root.add_child(_servidor)
	var inicial := _servidor.fazenda.para_dicionario()
	inicial["nivel"] = 12
	inicial["moedas"] = 1000000
	inicial["gemas"] = 5000
	_servidor.fazenda.carregar(inicial)
	await _abrir()
	_conferir(await _tudo_enviado(), "a cena entra na conta")
	var fazenda := _fazenda()
	var hud := _hud()

	# 1. A obra do estábulo: Feirinha, lugar, 4 etapas pagas em Gemas.
	_cena.call("_abrir_loja")
	hud.loja.mostrar_aba("Construções")
	hud.loja.selecionar("estabulo")
	hud.loja.confirmar_compra()
	_tocar_na_casa(ESTABULO)
	hud.responder_confirmacao(true)
	_conferir(fazenda.em_obra(ESTABULO) and String(fazenda.objeto_em(ESTABULO).get("tipo", "")) == "estabulo", "o estábulo começa como obra")
	await _foto("01-obra-do-estabulo")
	var sim := Farm.new(_config, _culturas)
	var salvo := fazenda.para_dicionario()
	salvo["objetos"].append({"tipo":"cavalo_alazao", "x":0, "y":12, "desde":0})
	sim.carregar(salvo)
	_conferir(not sim.pode_guardar_no_abrigo(CAVALOS[0], ESTABULO).ok, "sem vagas na fundação")
	for obj: Dictionary in salvo.objetos:
		if obj.tipo == "estabulo":
			obj.obra = {"etapa":1, "entregue":{"prego":4}}
	sim.carregar(salvo)
	_conferir(sim.quantos_materiais("prego") == int(salvo.materiais.get("prego",0)) + 4, "devolve créditos da obra antiga")
	_conferir(sim.guardar_no_abrigo(CAVALOS[0], ESTABULO).ok, "guarda durante a obra")
	sim.carregar(sim.para_dicionario())
	_conferir(sim.animais_no_abrigo(ESTABULO).size() == 1 and sim.vagas_do_abrigo(ESTABULO) == 5, "preserva animais ao carregar a obra")
	var etapas := fazenda.etapas_da_obra("estabulo").size()
	_conferir(etapas == 4, "a obra tem 4 etapas")
	for i in etapas:
		_conferir_material(i + 1)
		_tocar_na_casa(ESTABULO)
		_escolher_no_menu("abrir")
		_conferir(fazenda.vagas_do_abrigo(ESTABULO) == i * 5, "capacidade acompanha a obra")
		_conferir(hud.obra.colonial.visible, "abre o painel colonial")
		if i == 1:
			var painel := hud.obra.colonial
			var saldo := fazenda.gemas
			painel.abrir_compra("tijolo")
			painel.alterar(1)
			painel.pagar()
			_conferir(fazenda.gemas == saldo - 2, "confirma duas unidades em gemas")
		var unidades := 0
		for item: Dictionary in fazenda.situacao_da_obra(ESTABULO)["itens"]:
			unidades += int(item.precisa)
			hud.obra.comprar(String(item["id"]))
		_conferir(unidades == 15, "quinze materiais na etapa")
		hud.obra.entregar()
	_conferir(not fazenda.em_obra(ESTABULO) and fazenda.nivel_do_abrigo(ESTABULO) == 5, "obra completa no nível 5")
	_conferir_material(5)
	_conferir(_no(ESTABULO) != null and int(_no(ESTABULO).get_meta("nivel_do_abrigo", 0)) == 5, "o terreno mostra o modelo do nível 5")
	_conferir_cavalos(_no(ESTABULO), 0)
	await _foto("02-estabulo-nivel-5")

	# 2. O estábulo pronto não vai para os guardados.
	_tocar_na_casa(ESTABULO)
	_conferir(hud.menu_de_acoes_aberto() and hud.acoes_do_menu().has("abrir") and hud.acoes_do_menu().has("mover") \
			and not hud.acoes_do_menu().has("excluir"), "o menu do estábulo pronto tem Abrir e Mover, sem Excluir")
	hud.fechar_menu_de_acoes()
	_cena.call("_escolher_ferramenta", 5)
	_tocar_na_casa(ESTABULO)
	_conferir(not hud.confirmacao_aberta() and fazenda.quantos_guardados("estabulo") == 0, "o Excluir não guarda o estábulo")
	_cena.call("_escolher_ferramenta", 0)

	# 3. Três cavalos soltos e prontos; cada um entra pelo menu.
	var agora: float = _cena.get("_relogio")
	_mudar_as_duas(func(estado: Dictionary) -> void:
		var lista: Array = estado["objetos"]
		for i in CAVALOS.size():
			var casa: Vector2i = CAVALOS[i]
			lista.append({"tipo": "cavalo_garanhao" if i == 2 else "cavalo_alazao", "x": casa.x, "y": casa.y, "rot": 0, "desde": agora - TRES_DIAS})
		estado["objetos"] = lista)
	for casa: Vector2i in CAVALOS:
		_conferir(fazenda.objeto_em(casa).has("tipo"), "cavalo posto em %s" % casa)
	await _foto("03-cavalos-soltos")
	_cena.call("_escolher_ferramenta", 0)
	# O cavalo pronto é escovado no toque; depois o toque abre o menu.
	_tocar_na_casa(CAVALOS[0])
	_tocar_na_casa(CAVALOS[0])
	_conferir(_escolher_no_menu("estabulo"), "o menu do cavalo oferece guardar no estábulo")
	_conferir(not fazenda.objeto_em(CAVALOS[0]).has("tipo") and fazenda.animais_no_abrigo(ESTABULO).size() == 1, "o cavalo sai do terreno e entra no estábulo")
	_conferir_cavalos(_no(ESTABULO), 1)
	for casa: Vector2i in [CAVALOS[1], CAVALOS[2]]:
		_tocar_na_casa(casa)
		if not hud.menu_de_acoes_aberto():
			_tocar_na_casa(casa)
		_escolher_no_menu("estabulo")
	_conferir(fazenda.animais_no_abrigo(ESTABULO).size() == 3 and fazenda.quantos_tem("cavalo_alazao") == 2, "três cavalos no estábulo, e eles contam como do jogador")
	_conferir(await _tudo_enviado() and _iguais(), "o servidor guardou os mesmos cavalos")

	# 4. Selo e escovar todos com um toque.
	_mudar_as_duas(func(estado: Dictionary) -> void:
		for item: Dictionary in estado["objetos"]:
			if String(item["tipo"]) == "estabulo":
				for animal: Dictionary in item["animais"]:
					animal["desde"] = agora - TRES_DIAS)
	_cena.call("_atualizar_producao")
	_conferir(fazenda.animais_prontos(ESTABULO, _cena.get("_relogio")) == 3 and _no(ESTABULO).producao_mostrada() == 3, "o selo do estábulo mostra 3 cavalos prontos")
	await _foto("04-selo-de-prontos")
	var moedas_antes := fazenda.moedas
	var ferraduras_antes := fazenda.quantos_materiais("ferradura")
	_tocar_na_casa(ESTABULO)
	_conferir(fazenda.moedas > moedas_antes and fazenda.animais_prontos(ESTABULO, _cena.get("_relogio")) == 0, "um toque escova os 3 de uma vez")
	_conferir(not hud.menu_de_acoes_aberto(), "escovar não abre o menu")
	print("escovou: +%d moedas, ferraduras %d -> %d" % [fazenda.moedas - moedas_antes, ferraduras_antes, fazenda.quantos_materiais("ferradura")])
	_conferir(await _tudo_enviado() and _iguais(), "o servidor escovou igual")

	# 5. A janela: vagas, cavalos, soltar.
	_tocar_na_casa(ESTABULO)
	_conferir(_escolher_no_menu("abrir") and hud.estabulo.aberta(), "Abrir mostra a janela do estábulo")
	# O garanhão foi escovado no chão e de novo lá dentro: nasceu um potrinho
	# lá dentro (um a cada 2 escovadas), que ocupa a quarta vaga.
	_conferir(fazenda.animais_no_abrigo(ESTABULO).size() == 4 and String((fazenda.animais_no_abrigo(ESTABULO)[3] as Dictionary)["tipo"]) == "potro", "o potrinho do garanhão nasce dentro do estábulo")
	_conferir(hud.estabulo.texto_das_vagas() == Textos.t("estabulo.vagas", [4, 20]) and hud.estabulo.quantos_animais() == 4, "a janela mostra 4 de 20 vagas")
	_conferir(not hud.estabulo.pode_escovar(), "sem cavalo pronto, Escovar fica apagado")
	_conferir(not hud.estabulo.pode_melhorar(), "sem material, Melhorar fica apagado")
	await _foto("05-janela-do-estabulo", false)
	hud.estabulo.soltar(0)
	_conferir(fazenda.animais_no_abrigo(ESTABULO).size() == 3 and fazenda.quantos_guardados("cavalo_alazao") == 1, "Soltar manda o cavalo para os guardados")
	_conferir(hud.estabulo.quantos_animais() == 3, "a janela se atualiza depois de soltar")

	# 6. A construção já libera todas as vagas sem nova cobrança.
	_conferir_cavalos(_no(ESTABULO), 3)
	_conferir(not hud.estabulo.pode_melhorar() and fazenda.vagas_do_abrigo(ESTABULO) == 20, "no nível 5 são 20 vagas e não há mais melhoria")
	await _foto("10-janela-nivel-maximo", false)
	hud.estabulo.fechar()
	_conferir(await _tudo_enviado() and _iguais(), "aparelho e servidor iguais no fim")

	_conferir(_no(ESTABULO).get_node("Corpo/Modelo").get_child(0).scene_file_path.ends_with("estabulo_nivel5.glb"), "modelo colonial concluído")
	_cena.call("_por_na_mao", "estabulo", 1, ESTABULO)
	var previa: ObjetoDoTerreno = _cena.get("_previa")
	_conferir(previa.rot == 1 and previa.altura() == _no(ESTABULO).altura(), "a prévia gira mantendo o tamanho do nível 5")
	_conferir_cavalos(previa, 3)
	_cena.call("_sair_da_edicao")

	# 7. Sair e voltar: o estábulo volta com o nível e os cavalos.
	_cena.call("_salvar")
	_cena.queue_free()
	await _esperar(0.3)
	await _abrir()
	_conferir(await _tudo_enviado(), "a cena volta na conta")
	_conferir(_fazenda().nivel_do_abrigo(ESTABULO) == 5 and _fazenda().animais_no_abrigo(ESTABULO).size() == 3, "depois de voltar, o estábulo segue no nível 5 com 3 animais")
	_conferir_cavalos(_no(ESTABULO), 3)
	_cena.call("_abrir_estabulo", ESTABULO)
	for restantes in [2, 1, 0]:
		_hud().estabulo.soltar(0)
		_conferir_cavalos(_no(ESTABULO), restantes)
	_conferir(await _tudo_enviado() and _iguais(), "estábulo vazio também no servidor")
	_cena.call("_salvar")
	_cena.queue_free()
	await _esperar(0.2)

	_apagar_arquivos()
	print("%d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)
