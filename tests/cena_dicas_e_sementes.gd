extends SceneTree
## Teste das dicas de ação (snackbar), do seletor de sementes e do "Colher tudo":
## - a dica da ferramenta aparece ao trocar de ferramenta e some sozinha em ~3 s;
## - a contagem de sementes mudando não traz a dica de volta;
## - a opção "Dicas de ação" desliga as dicas e fica guardada no aparelho;
## - o seletor mostra as sementes liberadas no nível (cada plantio paga a
##   semente na hora) e some depois do primeiro plantio; o indicador da
##   semente e pegar Plantar de novo o reabrem;
## - "Colher tudo" só aparece com a ferramenta Colher.
##
## Uso, depois de importar o projeto uma vez:
##   godot --headless --path . -s tests/cena_dicas_e_sementes.gd
## Com `-- --fotos=<pasta>` (e sem --headless) salva capturas das etapas.
## Sai com código 1 se alguma verificação falhar.

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://teste_cena_dicas.json"
const OPCOES := "user://opcoes_de_teste.cfg"
const NENHUMA := 0
const PLANTAR := 2
const COLHER := 3

var _total := 0
var _falhas := 0
var _fotos := ""
var _cena: Node


func _init() -> void:
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--fotos="):
			_fotos = argumento.trim_prefix("--fotos=")
	LocalSaveRepository.new(SAVE).apagar()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OPCOES))
	_rodar()


func _conferir(condicao: bool, descricao: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		printerr("FALHOU: %s" % descricao)


func _esperar(segundos: float) -> void:
	await create_timer(segundos).timeout


func _foto(nome: String) -> void:
	if _fotos == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_fotos, nome])


func _tecla(codigo: Key) -> void:
	for apertada in [true, false]:
		var tecla := InputEventKey.new()
		tecla.keycode = codigo
		tecla.physical_keycode = codigo
		tecla.pressed = apertada
		root.push_input(tecla, true)
	await process_frame


func _ferramenta(numero: int) -> void:
	_cena.call("_escolher_ferramenta", numero)
	await process_frame


func _botao_visivel(hud: FarmHud, nome: String) -> bool:
	var botao := hud.find_child(nome, true, false) as Control
	return botao != null and botao.is_visible_in_tree()


## Casas livres viram terra, para plantar.
func _preparar_terra(fazenda: Farm, quantas: int) -> Array[Vector2i]:
	var casas: Array[Vector2i] = []
	var area := fazenda.limites_da_area()
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var casa := Vector2i(x, y)
			if casas.size() < quantas and fazenda.colocar_terra(casa)["ok"]:
				casas.append(casa)
	for casa in fazenda.casas_com_terra():
		if casas.size() < quantas and fazenda.estado_da_casa(casa) == Farm.Estado.TERRA and not casas.has(casa):
			casas.append(casa)
	return casas


func _rodar() -> void:
	await process_frame
	_cena = (load(CENA) as PackedScene).instantiate()
	_cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE]))
	root.add_child(_cena)
	await _esperar(0.5)
	var hud: FarmHud = _cena.get("_hud")
	var fazenda: Farm = _cena.get("_fazenda")
	for i in 4:
		if hud.tem_janela_aberta():
			await _tecla(KEY_ESCAPE)
	_cena.call("_pular_tutorial")
	await process_frame
	_conferir(hud.dicas_de_acao_ligadas(), "as dicas de ação começam ligadas")

	# 1. Snackbar: aparece ao pegar a ferramenta e some sozinha.
	await _ferramenta(COLHER)
	_conferir(hud.texto_da_dica_de_acao() == Textos.t("dicas.colher"), "pegar Colher mostra a dica dela")
	await _esperar(0.5)
	await _foto("01-dica-de-colher")
	await _esperar(FarmHud.TEMPO_DA_DICA_DE_ACAO + 0.4)
	_conferir(hud.texto_da_dica_de_acao() == "", "a dica some sozinha depois de ~3 s")
	_cena.call("_atualizar_interface")
	await process_frame
	_conferir(hud.texto_da_dica_de_acao() == "", "redesenhar a interface não traz a dica de volta")

	# 2. Seletor de sementes: as liberadas no nível do jogador.
	await _ferramenta(NENHUMA)
	fazenda.moedas += 1000
	await _ferramenta(PLANTAR)
	_conferir(hud.seletor_de_sementes_visivel(), "com Plantar, o seletor de sementes aparece")
	var tem_alguma_trancada := false
	for id: String in (_cena.get("_culturas") as Dictionary):
		var liberada := fazenda.nivel >= fazenda.nivel_minimo(id)
		var visivel := _botao_visivel(hud, "Semente_" + id)
		_conferir(visivel == liberada, "a semente de %s aparece só se estiver liberada no nível" % id)
		if not liberada:
			tem_alguma_trancada = true
	_conferir(_botao_visivel(hud, "Semente_alface") and int(_cena.call("_sementes_livres", "alface")) == 0, "a alface aparece sem semente guardada")
	_conferir(tem_alguma_trancada, "há cultura trancada para o teste valer")
	_conferir(hud.texto_da_dica_de_acao() != "", "pegar Plantar mostra a dica")
	await _esperar(0.4)
	await _foto("02-seletor-so-com-sementes")

	# 3. Primeiro plantio: o seletor some; a dica não volta só porque a contagem mudou.
	var casas := _preparar_terra(fazenda, 3)
	_conferir(casas.size() == 3, "três casas com terra para plantar")
	_cena.call("_atualizar_interface")
	await _esperar(FarmHud.TEMPO_DA_DICA_DE_ACAO + 0.7)
	_conferir(hud.texto_da_dica_de_acao() == "", "a dica de plantar some sozinha")
	_conferir(_cena.call("_pedir", "plantar", casas[0]), "planta na primeira casa")
	await process_frame
	_conferir(not hud.seletor_de_sementes_visivel(), "depois do primeiro plantio o seletor some")
	_conferir(hud.texto_da_semente_na_mao() != "", "o indicador da semente continua")
	_conferir(hud.texto_da_dica_de_acao() == "", "a contagem mudando não traz a dica de volta")
	await _esperar(0.3)
	await _foto("03-depois-do-primeiro-plantio")

	# 4. Tocar no indicador reabre o seletor; trocar de semente mostra a dica nova.
	var indicador := hud.find_child("SementeNaMao", true, false) as Control
	var clique := InputEventMouseButton.new()
	clique.button_index = MOUSE_BUTTON_LEFT
	clique.pressed = true
	indicador.gui_input.emit(clique)
	await process_frame
	_conferir(hud.seletor_de_sementes_visivel(), "tocar no indicador da semente reabre o seletor")
	_cena.call("_escolher_semente", "alface")
	await process_frame
	_conferir(hud.texto_da_dica_de_acao().contains("alface"), "trocar de semente mostra a dica da nova")
	_conferir(_cena.call("_pedir", "plantar", casas[1]), "planta alface")
	await process_frame
	_conferir(not hud.seletor_de_sementes_visivel(), "plantar de novo recolhe o seletor")
	# Pegar Plantar de novo reabre.
	await _ferramenta(NENHUMA)
	await _ferramenta(PLANTAR)
	_conferir(hud.seletor_de_sementes_visivel(), "pegar Plantar de novo reabre o seletor")

	# 5. Sem moedas livres para a semente, o plantio é recusado na hora.
	_cena.call("_escolher_semente", "alface")
	var guardadas := fazenda.moedas
	fazenda.moedas = int(_cena.call("_moedas_comprometidas")) + fazenda.preco_da_semente("alface") - 1
	_conferir(not _cena.call("_pedir", "plantar", casas[2]), "sem moedas livres para a semente, não planta")
	fazenda.moedas = guardadas
	_conferir(_cena.call("_pedir", "plantar", casas[2]), "com moedas, planta a última alface")
	_cena.call("_cancelar_tudo")
	await process_frame

	# 6. "Colher tudo" só com Colher na mão.
	var relogio := float(_cena.get("_relogio"))
	for casa in fazenda.casas_com_terra():
		if fazenda.estado_da_casa(casa) == Farm.Estado.TERRA:
			fazenda.plantar(casa, "milho", relogio)
	for casa in fazenda.casas_com_terra():
		if fazenda.estado_da_casa(casa) != Farm.Estado.TERRA:
			fazenda.definir_plantado_em(casa, relogio - 999999.0)
	_cena.call("_atualizar_interface")
	await _ferramenta(NENHUMA)
	_conferir(fazenda.casas_maduras(relogio).size() > 1, "há mais de uma plantação madura")
	_conferir(not _botao_visivel(hud, "ColherTudo"), "sem ferramenta, \"Colher tudo\" não aparece")
	await _ferramenta(PLANTAR)
	_conferir(not _botao_visivel(hud, "ColherTudo"), "com Plantar, \"Colher tudo\" não aparece")
	await _ferramenta(COLHER)
	_conferir(_botao_visivel(hud, "ColherTudo"), "com Colher, \"Colher tudo\" aparece")
	await _esperar(0.4)
	await _foto("04-colher-tudo-com-colher")

	# 7. Opção nas Opções: desliga as dicas e fica guardada.
	await _ferramenta(NENHUMA)
	_cena.call("_abrir_opcoes")
	await process_frame
	(_cena.get("_som") as Som).definir("musica", 0.3)
	var opcao := hud.opcoes.botao_das_dicas_de_acao()
	_conferir(opcao.is_visible_in_tree() and opcao.button_pressed, "as Opções mostram \"Dicas de ação\" ligada")
	await _foto("05-opcoes-dicas-de-acao")
	opcao.button_pressed = false
	await process_frame
	_conferir(not hud.dicas_de_acao_ligadas(), "desligar na opção desliga as dicas")
	var arquivo := ConfigFile.new()
	arquivo.load(OPCOES)
	_conferir(arquivo.get_value("interface", "dicas_de_acao", true) == false, "a escolha fica guardada no aparelho")
	_conferir(is_equal_approx(float(arquivo.get_value("som", "musica", 0.0)), 0.3), "guardar a opção não apaga o som")
	hud.opcoes.fechar()
	await process_frame
	await _ferramenta(COLHER)
	_conferir(hud.texto_da_dica_de_acao() == "", "com as dicas desligadas, pegar Colher não mostra dica")
	await _ferramenta(PLANTAR)
	_conferir(hud.texto_da_dica_de_acao() == "", "nem pegar Plantar")

	# 8. Ao abrir de novo, a escolha volta do aparelho.
	_cena.queue_free()
	await process_frame
	await process_frame
	_cena = (load(CENA) as PackedScene).instantiate()
	_cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE]))
	root.add_child(_cena)
	await _esperar(0.5)
	hud = _cena.get("_hud")
	_conferir(not hud.dicas_de_acao_ligadas(), "reaberto, as dicas continuam desligadas")
	await _ferramenta(COLHER)
	_conferir(hud.texto_da_dica_de_acao() == "", "reaberto, pegar Colher não mostra dica")

	print("%d verificações, %d falhas" % [_total, _falhas])
	_cena.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OPCOES))
	quit(1 if _falhas > 0 else 0)
