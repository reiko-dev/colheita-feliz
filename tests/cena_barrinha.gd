extends SceneTree
## Teste da barrinha do celular (Vitor, 2026-12-11): com o toque, o objeto não
## é colocado na hora. O fantasma fica onde o dedo tocou e a barrinha aparece
## em cima dele: ✓ coloca, ↻ gira, ✗ desiste, nessa ordem (✗ na ponta
## direita). Canteiro (arar ou mover) não tem ↻. Com o mouse nada muda.
##
## Uso, depois de importar o projeto uma vez:
##   godot --headless --path . -s tests/cena_barrinha.gd
## Com `-- --fotos=<pasta>` (e sem --headless) salva capturas.
## Sai com código 1 se alguma verificação falhar.

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://teste_cena_barrinha.json"
const NENHUMA := 0
const TERRA := 1
const MOVER := 4

var _total := 0
var _falhas := 0
var _fotos := ""
var _cena: Node


func _init() -> void:
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--fotos="):
			_fotos = argumento.trim_prefix("--fotos=")
	LocalSaveRepository.new(SAVE).apagar()
	# As opções são divididas entre as cenas de teste: começa do padrão.
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://opcoes.cfg"))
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


## Toque curto. `dedo` marca o clique como vindo do toque (mouse emulado).
func _tocar(ponto: Vector2, dedo: bool = true) -> void:
	var movimento := InputEventMouseMotion.new()
	movimento.position = ponto
	movimento.global_position = ponto
	if dedo:
		movimento.device = InputEvent.DEVICE_ID_EMULATION
	root.push_input(movimento, true)
	await process_frame
	for apertado in [true, false]:
		var botao := InputEventMouseButton.new()
		botao.button_index = MOUSE_BUTTON_LEFT
		botao.pressed = apertado
		botao.button_mask = MOUSE_BUTTON_MASK_LEFT if apertado else 0
		botao.position = ponto
		botao.global_position = ponto
		if dedo:
			botao.device = InputEvent.DEVICE_ID_EMULATION
		root.push_input(botao, true)
		await process_frame
	await process_frame


func _arrastar_com_dedo(de: Vector2, ate: Vector2, passos: int = 10) -> void:
	var aperto := InputEventMouseButton.new()
	aperto.button_index = MOUSE_BUTTON_LEFT
	aperto.pressed = true
	aperto.button_mask = MOUSE_BUTTON_MASK_LEFT
	aperto.position = de
	aperto.global_position = de
	aperto.device = InputEvent.DEVICE_ID_EMULATION
	root.push_input(aperto, true)
	await process_frame
	var ponto := de
	var passo := (ate - de) / float(passos)
	for i in passos:
		ponto += passo
		var movimento := InputEventMouseMotion.new()
		movimento.button_mask = MOUSE_BUTTON_MASK_LEFT
		movimento.position = ponto
		movimento.global_position = ponto
		movimento.relative = passo
		movimento.device = InputEvent.DEVICE_ID_EMULATION
		root.push_input(movimento, true)
		await process_frame
	var soltura := InputEventMouseButton.new()
	soltura.button_index = MOUSE_BUTTON_LEFT
	soltura.pressed = false
	soltura.position = ponto
	soltura.global_position = ponto
	soltura.device = InputEvent.DEVICE_ID_EMULATION
	root.push_input(soltura, true)
	await process_frame
	await process_frame


## Um ponto da tela sobre grama livre dentro da área, onde dá para arar.
func _ponto_livre() -> Vector2:
	var tela := root.get_visible_rect().size
	for y in range(5, 15):
		for x in range(3, 17):
			var ponto := Vector2(tela.x * x / 20.0, tela.y * y / 20.0)
			_cena.call("_atualizar_foco", ponto)
			if (_cena.get("_fazenda") as Farm).canteiro_em(_cena.get("_unidade_em_foco")) == Farm.SEM_CASA \
					and String(_cena.call("_recusa_ao_pedir", "colocar_terra", _cena.get("_casa_em_foco"))) == "":
				return ponto
	return Vector2(-1, -1)


func _ordens() -> int:
	return (_cena.get("_fila") as Array).size() + (0 if (_cena.get("_ordem") as Dictionary).is_empty() else 1)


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
	_conferir(not hud.tem_janela_aberta(), "começa sem janela aberta")
	fazenda.moedas = 100000

	# 1. Arar com o dedo não usa a barrinha (Vitor, 2026-12-11): ara no toque.
	_cena.call("_escolher_ferramenta", TERRA)
	var livre := _ponto_livre()
	_conferir(livre.x >= 0.0, "achou grama livre para arar")
	_cena.call("_atualizar_foco", livre)
	var casa_do_dedo: Vector2i = _cena.get("_casa_em_foco")
	await _tocar(livre)
	_conferir(not hud.barrinha_aberta(), "arar com o dedo não abre a barrinha")
	_conferir(bool(_cena.call("_tem_ordem_na_casa", casa_do_dedo)), "arar com o dedo ara na hora")

	# 2. Mover um canteiro com o dedo também é direto, sem barrinha.
	# Espera o fazendeiro arar o canteiro do passo 1.
	for i in 300:
		if not bool(_cena.call("_tem_ordem_na_casa", casa_do_dedo)):
			break
		await _esperar(0.1)
	_cena.call("_escolher_ferramenta", MOVER)
	var camera: Camera3D = _cena.get("_camera")
	var canteiro := camera.unproject_position(_cena.call("_centro_da_casa", casa_do_dedo))
	_conferir(canteiro.x >= 0.0, "achou um canteiro na tela")
	await _tocar(canteiro)
	var origem: Vector2i = _cena.get("_origem_do_movimento")
	_conferir(origem != Vector2i(-99, -99), "o toque pega o canteiro")
	_conferir(not hud.barrinha_aberta(), "pegar o canteiro não abre a barrinha")
	var destino := _ponto_livre_para_canteiro(origem)
	await _tocar(destino)
	_conferir(not hud.barrinha_aberta(), "mover canteiro com o dedo não abre a barrinha")
	_conferir(bool(_cena.call("_tem_ordem_na_casa", origem)), "mover canteiro com o dedo move na hora")

	# 3. Decoração com o dedo: barrinha ✓ ↻ ✗, ✗ na ponta direita.
	_cena.call("_escolher_ferramenta", NENHUMA)
	fazenda.guardados["arbusto"] = 3
	var objetos_antes := (_cena.get("_objetos_no_mundo") as Dictionary).size()
	_cena.call("_por_na_mao", "arbusto", 0, Vector2i(-99, -99))
	await process_frame
	var lugar := _ponto_livre_para_objeto()
	await _tocar(lugar)
	_conferir(hud.barrinha_aberta(), "decoração com o dedo abre a barrinha")
	_conferir(hud.botoes_da_barrinha() == ["confirmar", "girar", "cancelar"], "decoração: ✓ ↻ ✗ nessa ordem (veio %s)" % [hud.botoes_da_barrinha()])
	_conferir((_cena.get("_objetos_no_mundo") as Dictionary).size() == objetos_antes, "o toque ainda não colocou")
	hud.pediu_girar.emit()
	await process_frame
	_conferir(int((_cena.get("_na_mao") as Dictionary).get("rot", 0)) == 1, "o ↻ gira o objeto")
	_conferir(hud.barrinha_aberta(), "girar não fecha a barrinha")
	# Arrastar o fantasma com o dedo leva o fantasma (e não a câmera).
	var chao_antes: Vector3 = _cena.get("_chao_pendente")
	var centro := camera.unproject_position(chao_antes)
	# Puxa para o meio da tela, para o fantasma continuar dentro da área.
	var meio := root.get_visible_rect().size * 0.5
	await _arrastar_com_dedo(centro, centro + (meio - centro).limit_length(70.0))
	var chao_depois: Vector3 = _cena.get("_chao_pendente")
	_conferir(chao_antes.distance_to(chao_depois) > 0.3, "arrastar a partir do fantasma move o fantasma")
	_conferir(hud.barrinha_aberta(), "a barrinha continua aberta depois de arrastar")
	await _esperar(0.2)
	await _foto("02-decoracao-barrinha")
	# Tocar de novo com a barrinha aberta leva o fantasma para o novo lugar.
	var novo := _ponto_livre_para_objeto()
	await _tocar(novo)
	_conferir(hud.barrinha_aberta(), "tocar em outro lugar mantém a barrinha e leva o fantasma")
	_conferir(camera.unproject_position(_cena.get("_chao_pendente")).distance_to(novo) < 3.0, "o fantasma foi para o novo toque")
	hud.pediu_confirmar_lugar.emit()
	await process_frame
	_conferir((_cena.get("_objetos_no_mundo") as Dictionary).size() == objetos_antes + 1, "o ✓ coloca a decoração")
	_conferir(not hud.barrinha_aberta(), "a barrinha fecha depois de colocar")

	# 3b. Mover a decoração que já está no terreno: direto, sem barrinha.
	_cena.call("_escolher_ferramenta", MOVER)
	var mundo: Dictionary = _cena.get("_objetos_no_mundo")
	var canto_do_arbusto: Vector2i = Vector2i(-99, -99)
	for canto: Vector2i in mundo:
		if String(fazenda.objeto_em(canto).get("tipo", "")) == "arbusto":
			canto_do_arbusto = canto
	var no_arbusto := camera.unproject_position((mundo[canto_do_arbusto] as Node3D).global_position)
	await _tocar(no_arbusto)
	_conferir(not (_cena.get("_na_mao") as Dictionary).is_empty(), "Mover pega a decoração")
	_conferir(not hud.barrinha_aberta(), "pegar para mover não abre a barrinha")
	await _tocar(_ponto_livre_para_objeto())
	_conferir(not hud.barrinha_aberta(), "mover decoração com o dedo não abre a barrinha")
	_conferir((_cena.get("_na_mao") as Dictionary).is_empty(), "mover decoração com o dedo põe na hora")
	_cena.call("_escolher_ferramenta", NENHUMA)

	# 4. ✗ desiste: nada é colocado e a mão fica vazia.
	_cena.call("_por_na_mao", "arbusto", 0, Vector2i(-99, -99))
	await process_frame
	var objetos := (_cena.get("_objetos_no_mundo") as Dictionary).size()
	await _tocar(_ponto_livre_para_objeto())
	_conferir(hud.barrinha_aberta(), "a barrinha abre de novo")
	hud.pediu_cancelar_lugar.emit()
	await process_frame
	_conferir(not hud.barrinha_aberta(), "o ✗ fecha a barrinha")
	_conferir((_cena.get("_na_mao") as Dictionary).is_empty(), "o ✗ larga o objeto da mão")
	_conferir((_cena.get("_objetos_no_mundo") as Dictionary).size() == objetos, "o ✗ não coloca nada")

	print("%d verificações, %d falhas" % [_total, _falhas])
	_cena.queue_free()
	await process_frame
	quit(1 if _falhas > 0 else 0)


func _ponto_de_canteiro() -> Vector2:
	var tela := root.get_visible_rect().size
	for y in range(4, 16):
		for x in range(3, 17):
			var ponto := Vector2(tela.x * x / 20.0, tela.y * y / 20.0)
			_cena.call("_atualizar_foco", ponto)
			if bool(_cena.get("_tem_foco")) and (_cena.get("_fazenda") as Farm).canteiro_em(_cena.get("_unidade_em_foco")) != Farm.SEM_CASA \
					and not bool(_cena.call("_tem_ordem_na_casa", _cena.get("_casa_em_foco"))):
				return ponto
	return Vector2(-1, -1)


func _ponto_livre_para_canteiro(origem: Vector2i) -> Vector2:
	var tela := root.get_visible_rect().size
	for y in range(5, 15):
		for x in range(3, 17):
			var ponto := Vector2(tela.x * x / 20.0, tela.y * y / 20.0)
			_cena.call("_atualizar_foco", ponto)
			var casa: Vector2i = _cena.get("_casa_em_foco")
			if bool(_cena.get("_tem_foco")) and casa != origem and String(_cena.call("_recusa_ao_pedir", "mover", origem, casa)) == "":
				return ponto
	return root.get_visible_rect().size * 0.5


## Um ponto onde o objeto da mão cabe (fantasma verde).
func _ponto_livre_para_objeto() -> Vector2:
	var tela := root.get_visible_rect().size
	for y in range(5, 15):
		for x in range(3, 17):
			var ponto := Vector2(tela.x * x / 20.0, tela.y * y / 20.0)
			_cena.call("_atualizar_foco", ponto)
			var barrinha := (_cena.get("_hud") as Node).find_child("Barrinha", true, false) as Control
			if barrinha != null and barrinha.visible and barrinha.get_global_rect().grow(20.0).has_point(ponto):
				continue
			if bool(_cena.get("_tem_foco")) and _cena.call("_objeto_sob", ponto) == Vector2i(-99, -99):
				var na_mao: Dictionary = _cena.get("_na_mao")
				var fazenda: Farm = _cena.get("_fazenda")
				var canto: Vector2i = _cena.call("_canto_que_cabe", fazenda.tamanho_do_objeto(String(na_mao["tipo"]), int(na_mao["rot"])), String(na_mao["tipo"]))
				if String(_cena.call("_recusa_ao_por_objeto", canto)) == "":
					return ponto
	return root.get_visible_rect().size * 0.5
