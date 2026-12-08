extends SceneTree
## Teste do painel da loja na cena: o botão Máx e a vitrine 3D (semente
## crescendo pelas fases, construção girando, palco parado com a loja fechada).
##
## Uso, depois de importar o projeto uma vez:
##   godot --path . -s tests/cena_loja.gd
## Com `-- --fotos=<pasta>` salva capturas. Precisa de janela (o 3D não desenha
## com --headless). Sai com código 1 se alguma verificação falhar.

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://teste_cena_loja.json"
const FILA := "user://teste_cena_loja_fila.json"
const MOEDAS := 123

var _total := 0
var _falhas := 0
var _fotos := ""
var _cena: Node
var _servidor: ServidorFalso


func _init() -> void:
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--fotos="):
			_fotos = argumento.trim_prefix("--fotos=")
	LocalSaveRepository.new(SAVE).apagar()
	if FileAccess.file_exists(FILA):
		DirAccess.remove_absolute(FILA)
	_rodar()


func _conferir(condicao: bool, descricao: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		printerr("FALHOU: %s" % descricao)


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
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_fotos, nome])


func _rodar() -> void:
	_servidor = ServidorFalso.new(Regras.jogo(), Regras.culturas())
	root.add_child(_servidor)
	var inicial := _servidor.fazenda.para_dicionario()
	inicial["nivel"] = 6
	inicial["moedas"] = MOEDAS
	_servidor.fazenda.carregar(inicial)
	_servidor.revisao = 1
	_servidor.save_local_migrado = true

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
	_conferir(await _ate(func() -> bool: return _cena.get("_fazenda") != null and (_cena.get("_fazenda") as Farm).moedas == MOEDAS), "o aparelho adota as moedas da conta")
	var fazenda: Farm = _cena.get("_fazenda")
	var hud: FarmHud = _cena.get("_hud")
	var loja := hud.loja
	var vitrine := loja.vitrine()

	# --- Máx ---
	print("cena_loja: Máx")
	_cena.call("_abrir_loja")
	loja.mostrar_aba("Sementes")
	loja.selecionar("milho")
	var preco := int(Regras.culturas()["milho"]["preco_semente"])
	var esperado := mini(LojaFeirinha.QUANTIDADE_MAXIMA, MOEDAS / preco)
	_conferir(loja.quantidade_maxima() == esperado, "Máx do milho = moedas / preço (%d)" % esperado)
	loja.escolher_maximo()
	_conferir(loja.quantidade() == esperado, "Máx põe a quantidade no máximo")
	var botao_maximo := loja.find_child("Maximo", true, false) as Button
	_conferir(botao_maximo != null and not botao_maximo.disabled, "o botão Máx aparece no painel")

	# --- Atalhos que somam e páginas ---
	print("cena_loja: Atalhos que somam e páginas")
	loja.definir_quantidade(3)
	loja.somar_quantidade(5)
	_conferir(loja.quantidade() == 8, "com 3 escolhidas, o +5 leva a 8")
	var botao_de_somar := loja.find_child("Somar10", true, false) as Button
	_conferir(botao_de_somar != null and botao_de_somar.text == "+10", "o atalho aparece como +10")
	botao_de_somar.pressed.emit()
	_conferir(loja.quantidade() == 18, "tocar em +10 soma 10 ao que já estava")
	loja.somar_quantidade(5000)
	_conferir(loja.quantidade() == LojaFeirinha.QUANTIDADE_MAXIMA, "a soma para no teto da loja")
	loja.selecionar("milho")
	_conferir(loja.pagina() == 0 and loja.find_child("Card_milho", true, false) != null, "o milho fica na primeira página")
	loja.selecionar("abobora")
	_conferir(loja.pagina() == 1 and loja.find_child("Card_abobora", true, false) != null and loja.find_child("Card_milho", true, false) == null, "escolher a abóbora leva a grade para a segunda página")
	loja.selecionar("milho")
	loja.escolher_maximo()

	# --- Vitrine da semente: cresce e passa pelas fases ---
	print("cena_loja: Vitrine da semente: cresce e passa pelas fases")
	_conferir(vitrine.is_inside_tree() and vitrine.tem_conteudo(), "a semente aparece no palco 3D")
	var fases_vistas := {}
	var limite := Time.get_ticks_msec() + 9000
	while Time.get_ticks_msec() < limite:
		fases_vistas[vitrine.fase()] = true
		await process_frame
	var quantas := (Regras.culturas()["milho"]["fases"] as Array).size()
	_conferir(fases_vistas.size() >= quantas, "o milho passa pelas %d fases em loop (viu %d)" % [quantas, fases_vistas.size()])

	if _fotos != "":
		loja.definir_quantidade(1)
		for i in 3:
			await _ate(func() -> bool: return vitrine.fase() == i, 8.0)
			await _esperar(0.45)
			await _foto("loja-milho-fase-%d" % (i + 1))
		loja.escolher_maximo()
		await _foto("loja-maximo")
		loja.selecionar("abobora")
		await _ate(func() -> bool: return vitrine.fase() == 2, 8.0)
		await _esperar(0.4)
		await _foto("loja-abobora")

	# Sem moedas para uma semente: Máx apagado.
	print("cena_loja: Sem moedas para uma semente: Máx apagado.")
	var rico := fazenda.moedas
	fazenda.moedas = 0
	_cena.call("_atualizar_interface")
	loja.selecionar("milho")
	botao_maximo = loja.find_child("Maximo", true, false) as Button
	_conferir(loja.quantidade_maxima() == 0 and botao_maximo != null and botao_maximo.disabled, "sem moedas, o Máx fica apagado")
	fazenda.moedas = rico
	_cena.call("_atualizar_interface")

	# --- Construção girando ---
	print("cena_loja: Construção girando")
	loja.mostrar_aba("Construções")
	loja.selecionar("galinheiro")
	await process_frame
	_conferir(vitrine.is_inside_tree() and vitrine.tem_conteudo() and vitrine.fase() == -1, "a construção aparece no palco 3D")
	var giro := (vitrine.find_child("Giro", true, false) as Node3D)
	var antes := giro.rotation.y
	await _esperar(0.5)
	_conferir(not is_equal_approx(giro.rotation.y, antes), "a construção gira")
	await _foto("loja-galinheiro")
	loja.mostrar_aba("Decoração")
	await _esperar(0.6)
	await _foto("loja-decoracao")
	loja.mostrar_aba("Expansões")
	await process_frame
	_conferir(not vitrine.is_inside_tree(), "sem modelo, o painel volta para a foto")

	# --- Loja fechada: o palco para ---
	print("cena_loja: Loja fechada: o palco para")
	loja.mostrar_aba("Construções")
	await process_frame
	loja.fechar()
	await process_frame
	await process_frame
	var palco := vitrine.find_child("Palco3D", true, false) as SubViewport
	_conferir(palco.render_target_update_mode == SubViewport.UPDATE_DISABLED, "com a loja fechada o viewport 3D não desenha")
	antes = giro.rotation.y
	await _esperar(0.3)
	_conferir(is_equal_approx(giro.rotation.y, antes), "com a loja fechada a animação para")

	_cena.queue_free()
	await _esperar(0.2)
	LocalSaveRepository.new(SAVE).apagar()
	print("cena_loja: %d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)
