extends SceneTree
## Teste do speed dial da câmera (canto inferior direito):
## - começa fechado: só o gatilho aparece;
## - tocar no gatilho abre o leque em menos de 400 ms, um botão depois do
##   outro, num quarto de círculo da esquerda até em cima do gatilho;
## - o gatilho vira X e fecha pelo mesmo toque; Esc também fecha;
## - os botões do leque continuam mandando as mesmas ações.
##
## Uso, depois de importar o projeto uma vez:
##   godot --headless --path . -s tests/cena_menu_da_camera.gd
## Com `-- --fotos=<pasta>` (e sem --headless) salva os quadros da animação.
## Sai com código 1 se alguma verificação falhar.

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://teste_cena_menu_da_camera.json"

var _total := 0
var _falhas := 0
var _fotos := ""
var _cena: Node


func _init() -> void:
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--fotos="):
			_fotos = argumento.trim_prefix("--fotos=")
	LocalSaveRepository.new(SAVE).apagar()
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


func _visiveis(leque: Control) -> int:
	var quantos := 0
	for botao: Control in leque.get_children():
		if botao.is_visible_in_tree() and botao.modulate.a > 0.5:
			quantos += 1
	return quantos


func _rodar() -> void:
	await process_frame
	_cena = (load(CENA) as PackedScene).instantiate()
	_cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE]))
	root.add_child(_cena)
	await _esperar(0.5)
	var hud: FarmHud = _cena.get("_hud")
	for i in 4:
		if hud.tem_janela_aberta():
			await _tecla(KEY_ESCAPE)
	_cena.call("_pular_tutorial")
	await _esperar(0.3)

	var gatilho := hud.gatilho_da_camera()
	var leque := hud.find_child("Camera", true, false) as Control
	var total := FarmHud.LUGARES_DO_SPEED_DIAL.size()
	_conferir(gatilho != null and gatilho.is_visible_in_tree(), "o gatilho da câmera aparece no canto")
	_conferir(gatilho.figura() == Tokens.icone_3d("cam_open") and gatilho.tooltip_text == "", "fechado, o gatilho é um + sem rótulo por cima")
	_conferir(leque != null and leque.get_child_count() == total, "o leque tem as 4 ferramentas, os 5 botões da câmera e as Opções")
	_conferir(not hud.menu_da_camera_aberto() and _visiveis(leque) == 0, "começa fechado: só o gatilho")
	var tela: Vector2 = hud.get_viewport().get_visible_rect().size
	var canto := gatilho.get_global_rect()
	_conferir(canto.end.x > tela.x - 40.0 and canto.end.y > tela.y - 40.0, "o gatilho fica no canto inferior direito")
	await _foto("01-fechado")

	# Abrir: os quadros da animação, como as keyframes do prompt.
	gatilho.pressed.emit()
	_conferir(hud.menu_da_camera_aberto(), "tocar no gatilho abre o leque")
	var inicio := Time.get_ticks_msec()
	await _esperar(0.08)
	await _foto("02-toque-80ms")
	var primeiro := leque.get_child(0) as Control
	var ultimo := leque.get_child(total - 1) as Control
	_conferir(primeiro.modulate.a > ultimo.modulate.a, "os botões saem em sequência, o primeiro antes do último")
	await _esperar(0.08)
	await _foto("03-abrindo-160ms")
	await _esperar(0.08)
	await _foto("04-quase-240ms")
	await _esperar(0.2)
	var duracao := Time.get_ticks_msec() - inicio
	await _foto("05-aberto")
	_conferir(_visiveis(leque) == total, "aberto, os 11 cards aparecem")
	_conferir(FarmHud.ESCALONAMENTO_DO_MENU_DA_CAMERA * (total - 1) + FarmHud.TEMPO_DO_BOTAO_DA_CAMERA < 0.4, "a abertura inteira leva menos de 400 ms")
	_conferir(duracao < 1500, "a animação terminou a tempo (%d ms)" % duracao)
	_conferir(gatilho.figura() == Tokens.icone_3d("cam_close"), "aberto, o gatilho vira X")

	# Grade 3 x 4 (Vitor, 2026-12-13), na ordem de leitura: Preparar, Arar,
	# Colher / Mover, Excluir, Tela cheia / Foto, Opções, Seguir / Afastar,
	# Aproximar, X.
	var passo := FarmHud.LADO_DO_CARD_DA_CAMERA + FarmHud.VAO_DOS_CARDS_DA_CAMERA
	var por_nome := {}
	for botao: Control in leque.get_children():
		var rotulo := botao.find_children("*", "Label", true, false)
		if not rotulo.is_empty():
			por_nome[(rotulo[0] as Label).text] = botao.get_global_rect().get_center()
	var esperado := [["Preparar", "Arar", "Colher"], ["Mover", "Excluir", "Tela cheia"], ["Foto", "Opções", "Seguir"], ["Afastar", "Aproximar"]]
	var canto_da_grade: Vector2 = por_nome.get("Preparar", Vector2.ZERO)
	var na_grade := true
	for fileira in esperado.size():
		for coluna in (esperado[fileira] as Array).size():
			var nome: String = esperado[fileira][coluna]
			var alvo := canto_da_grade + Vector2(coluna, fileira) * passo
			if not por_nome.has(nome) or (por_nome[nome] as Vector2).distance_to(alvo) > 2.0:
				na_grade = false
				printerr("fora do lugar: %s" % nome)
	_conferir(na_grade, "os cards ficam na grade 3 x 4 na ordem pedida")
	var centro := gatilho.get_global_rect().get_center()
	var fim_da_grade := canto_da_grade + Vector2(2, 3) * passo + Vector2.ONE * FarmHud.LADO_DO_CARD_DA_CAMERA * 0.5
	_conferir(gatilho.get_global_rect().end.distance_to(fim_da_grade) < 2.0, "o X fica na última casa, à direita da fileira do Aproximar")
	_conferir(not por_nome.has("Andar") and not por_nome.has("Plantar") and not por_nome.has("Terra"), "Andar e Plantar saíram; Terra virou Arar")
	_conferir(centro.x > (por_nome["Aproximar"] as Vector2).x and absf(centro.y - (por_nome["Aproximar"] as Vector2).y) < 2.0, "o X fica à direita do Aproximar")
	var rotulos := (leque.get_child(2) as Control).find_children("*", "Label", true, false)
	var barra_velha := hud.find_child("Barra", true, false) as Control
	_conferir(barra_velha == null or barra_velha.find_children("Ferramenta_*", "", true, false).is_empty(), "a barra de baixo não tem mais ferramentas")
	_conferir(rotulos.any(func(r: Label) -> bool: return r.text == "Seguir"), "cada card tem o nome embaixo do ícone, como Loja e Missões")
	_conferir((leque.get_child(0) as Control).size.is_equal_approx((hud.find_child("BotaoDaLoja", true, false) as Control).size), "os cards têm o tamanho dos da esquerda")
	_conferir(hud.find_child("FundoDoLeque", true, false) == null, "sem fundo atrás dos cards")
	var separados := true
	for i in total:
		for j in range(i + 1, total):
			if (leque.get_child(i) as Control).get_global_rect().intersects((leque.get_child(j) as Control).get_global_rect()):
				separados = false
	_conferir(separados, "nenhum botão do leque encosta no vizinho")
	var dentro := true
	for botao: Control in leque.get_children():
		if not Rect2(Vector2.ZERO, tela).encloses(botao.get_global_rect()):
			dentro = false
	_conferir(dentro, "o leque inteiro cabe na tela")
	var barra := hud.find_child("Ferramentas", true, false) as Control
	_conferir(barra == null or not barra.get_global_rect().intersects(primeiro.get_global_rect()), "o leque não cobre a barra de ferramentas")
	_conferir(not gatilho.get_global_rect().intersects(primeiro.get_global_rect()), "nenhum botão cobre o gatilho")

	# Os botões mandam as mesmas ações de antes; zoom deixa o leque aberto.
	var acoes: Array[String] = []
	hud.pediu_camera.connect(func(acao: String) -> void: acoes.append(acao))
	(leque.get_child(0) as BaseButton).pressed.emit()
	_conferir(acoes == ["zoom_mais"] and hud.menu_da_camera_aberto(), "Aproximar funciona e o leque continua aberto")

	# Fechar pelo X.
	gatilho.pressed.emit()
	_conferir(not hud.menu_da_camera_aberto(), "tocar no X fecha o leque")
	await _esperar(0.07)
	await _foto("06-fechando")
	await _esperar(0.4)
	_conferir(_visiveis(leque) == 0 and not ultimo.visible, "fechado, os botões voltam para dentro do gatilho")
	_conferir(gatilho.figura() == Tokens.icone_3d("cam_open"), "fechado, o gatilho volta ao +")

	# Esc fecha.
	hud.abrir_menu_da_camera(false)
	_conferir(_visiveis(leque) == total, "abrir sem animação põe tudo no lugar")
	await _tecla(KEY_ESCAPE)
	_conferir(not hud.menu_da_camera_aberto(), "Esc fecha o leque")

	# Tocar num botão não recolhe o leque: só o X fecha (Vitor).
	hud.abrir_menu_da_camera(false)
	(leque.get_child(total - 1) as BaseButton).pressed.emit()
	await process_frame
	_conferir(hud.menu_da_camera_aberto(), "abrir as Opções deixa o leque aberto")
	hud.opcoes.fechar()
	(leque.get_child(2) as BaseButton).pressed.emit()
	await process_frame
	_conferir(hud.menu_da_camera_aberto(), "Seguir deixa o leque aberto")
	var ferramentas: Array[String] = []
	hud.pediu_ferramenta.connect(func(nome: String) -> void: ferramentas.append(nome))
	(hud.find_child("Ferramenta_colher", true, false) as BaseButton).pressed.emit()
	await process_frame
	_conferir(ferramentas == ["colher"] and hud.menu_da_camera_aberto(), "Colher no speed dial pega a ferramenta e o leque fica aberto")
	_conferir(_cena.get("_ferramenta") == 3, "a ferramenta em uso é Colher")
	_conferir((hud.find_child("Ferramenta_colher", true, false) as BotaoDeIcone).ativo, "o card de Colher fica aceso")
	await _foto("07-colher-na-mao")

	hud.fechar_menu_da_camera(false)
	await _esperar(0.1)
	await _foto("08-fechado-com-colher")

	print("%d verificações, %d falhas" % [_total, _falhas])
	LocalSaveRepository.new(SAVE).apagar()
	quit(1 if _falhas > 0 else 0)
