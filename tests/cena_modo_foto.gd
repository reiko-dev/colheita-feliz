extends SceneTree
## Teste do modo foto: esconde a interface inteira, deixa a câmera funcionando
## (arrastar, zoom, seguir o fazendeiro) e sai pelo botão discreto que um toque
## mostra, pela tecla H (ou F2) e pelo Esc. Na ordem do Esc, janela aberta vem
## antes do modo foto, e o modo foto antes de largar a semente.
##
## Uso, depois de importar o projeto uma vez:
##   godot --headless --path . -s tests/cena_modo_foto.gd
## Com `-- --fotos=<pasta>` (e sem --headless) salva capturas das etapas.
## Sai com código 1 se alguma verificação falhar.

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://teste_cena_modo_foto.json"
const PLANTAR := 2

var _total := 0
var _falhas := 0
var _fotos := ""
var _cena: Node


func _init() -> void:
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--fotos="):
			_fotos = argumento.trim_prefix("--fotos=")
	LocalSaveRepository.new(SAVE).apagar()
	# As opções de teste são de todas as cenas: outra (cena_camera, por
	# exemplo) pode ter deixado a câmera seguindo o fazendeiro.
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://opcoes_de_teste.cfg"))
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


## Toque curto (apertar e soltar no mesmo ponto), como um dedo ou um clique.
func _tocar(ponto: Vector2) -> void:
	for apertado in [true, false]:
		var botao := InputEventMouseButton.new()
		botao.button_index = MOUSE_BUTTON_LEFT
		botao.pressed = apertado
		botao.button_mask = MOUSE_BUTTON_MASK_LEFT if apertado else 0
		botao.position = ponto
		botao.global_position = ponto
		root.push_input(botao, true)
		await process_frame


func _arrastar(de: Vector2, passo: Vector2, passos: int) -> void:
	var aperto := InputEventMouseButton.new()
	aperto.button_index = MOUSE_BUTTON_LEFT
	aperto.pressed = true
	aperto.button_mask = MOUSE_BUTTON_MASK_LEFT
	aperto.position = de
	aperto.global_position = de
	root.push_input(aperto, true)
	var ponto := de
	for i in passos:
		ponto += passo
		var movimento := InputEventMouseMotion.new()
		movimento.button_mask = MOUSE_BUTTON_MASK_LEFT
		movimento.position = ponto
		movimento.global_position = ponto
		movimento.relative = passo
		root.push_input(movimento, true)
		await process_frame
	var soltura := InputEventMouseButton.new()
	soltura.button_index = MOUSE_BUTTON_LEFT
	soltura.pressed = false
	soltura.position = ponto
	soltura.global_position = ponto
	root.push_input(soltura, true)
	await process_frame


func _roda(para_cima: bool) -> void:
	var roda := InputEventMouseButton.new()
	roda.button_index = MOUSE_BUTTON_WHEEL_UP if para_cima else MOUSE_BUTTON_WHEEL_DOWN
	roda.pressed = true
	roda.position = root.get_visible_rect().size * 0.5
	root.push_input(roda, true)
	await process_frame


func _ferramenta() -> int:
	return int(_cena.get("_ferramenta"))


func _interface_visivel(hud: FarmHud) -> bool:
	return (hud.get_node("Raiz") as Control).visible


func _rodar() -> void:
	await process_frame
	_cena = (load(CENA) as PackedScene).instantiate()
	_cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE]))
	root.add_child(_cena)
	await _esperar(0.5)
	var hud: FarmHud = _cena.get("_hud")
	var fazenda: Farm = _cena.get("_fazenda")
	var rig: CameraRig = _cena.get("_suporte_da_camera")
	var camada_do_indicador: CanvasLayer = _cena.get("_camada_do_indicador")
	var meio := root.get_visible_rect().size * 0.5

	for i in 4:
		if hud.tem_janela_aberta():
			await _tecla(KEY_ESCAPE)
	_conferir(not hud.tem_janela_aberta(), "começa sem janela aberta")

	# Semente na mão, para ver que o modo foto não larga a ferramenta.
	_cena.call("_ao_pedir_compra", "milho", 3)
	_conferir(_ferramenta() == PLANTAR, "comprou semente e ficou com ela na mão")
	var sementes := fazenda.quantidade_de_sementes("milho")
	await _esperar(0.6)
	await _foto("01-jogo-com-interface")

	# 1. O botão da câmera no HUD liga o modo foto e tudo some.
	var botao := hud.find_child("Camera", true, false).get_child(FarmHud.CAMERA.size() - 1) as BotaoDeIcone
	_conferir(botao != null and botao.figura() == Tokens.icone_3d("cam_photo"), "o menu da câmera tem o card do modo foto")
	botao.pressed.emit()
	await process_frame
	_conferir(hud.em_modo_foto(), "o botão liga o modo foto")
	_conferir(not _interface_visivel(hud), "a interface inteira some")
	_conferir(not camada_do_indicador.visible, "o indicador de ação some")
	_conferir(not rig.camera.get_cull_mask_value(20), "placas \"À venda\" e selos saem da câmera")
	_conferir(not (_cena.get("_fantasma") as Node3D).visible, "a casa em foco não aparece")
	_conferir(not hud.saida_da_foto_visivel(), "o botão de sair começa escondido")
	_conferir(_ferramenta() == PLANTAR, "a semente continua escolhida")
	await _esperar(0.3)
	await _foto("02-modo-foto-com-dica")
	await _esperar(FarmHud.TEMPO_DA_DICA_DA_FOTO + 0.7)
	await _foto("03-modo-foto-limpo")

	# 2. Tocar na tela não planta nem anda: só mostra o botão de sair.
	await _tocar(meio)
	_conferir(hud.saida_da_foto_visivel(), "um toque mostra o botão de sair")
	_conferir((_cena.get("_fila") as Array).is_empty() and (_cena.get("_ordem") as Dictionary).is_empty(), "o toque não vira ordem na fazenda")
	_conferir(fazenda.quantidade_de_sementes("milho") == sementes, "o toque não gasta semente")
	_conferir(not _interface_visivel(hud), "o toque não traz a interface de volta")
	await _esperar(0.3)
	await _foto("04-toque-mostra-sair")
	await _esperar(FarmHud.TEMPO_DA_SAIDA_DA_FOTO + 0.6)
	_conferir(not hud.saida_da_foto_visivel(), "o botão de sair some sozinho")
	_conferir(hud.botao_de_sair_da_foto().mouse_filter == Control.MOUSE_FILTER_IGNORE, "escondido, o botão não segura toque")

	# 3. A câmera continua: arrastar passeia, a roda aproxima, seguir funciona.
	var ponto_antes := rig.ponto_livre()
	await _arrastar(meio, Vector2(-12.0, -6.0), 10)
	_conferir(rig.ponto_livre().distance_to(ponto_antes) > 0.2, "arrastar passeia com a câmera no modo foto")
	_conferir(not hud.saida_da_foto_visivel(), "arrastar não mostra o botão de sair")
	var distancia_antes := rig.distancia_alvo()
	for i in 6:
		await _roda(true)
	_conferir(rig.distancia_alvo() < distancia_antes, "a roda aproxima no modo foto")
	_cena.call("_alternar_modo_da_camera")
	_conferir(rig.seguindo and hud.em_modo_foto(), "a câmera passa a seguir o fazendeiro sem sair do modo foto")
	await _esperar(1.2)
	await _foto("05-modo-foto-seguindo-de-perto")
	_cena.call("_alternar_modo_da_camera")
	_conferir(not rig.seguindo, "e volta a ficar livre")

	# 4. O botão de sair traz a interface de volta.
	await _tocar(meio)
	hud.botao_de_sair_da_foto().pressed.emit()
	await process_frame
	_conferir(not hud.em_modo_foto() and _interface_visivel(hud), "o botão de sair traz a interface")
	_conferir(camada_do_indicador.visible, "o indicador de ação volta")
	_conferir(rig.camera.get_cull_mask_value(20), "placas e selos voltam")
	_conferir(_ferramenta() == PLANTAR, "a semente continua na mão depois de sair")

	# 5. Tecla H liga e desliga; F2 também.
	await _tecla(KEY_H)
	_conferir(hud.em_modo_foto() and not _interface_visivel(hud), "H liga o modo foto")
	await _tecla(KEY_H)
	_conferir(not hud.em_modo_foto() and _interface_visivel(hud), "H de novo desliga")
	await _tecla(KEY_F2)
	_conferir(hud.em_modo_foto(), "F2 também liga")
	await _tecla(KEY_F2)
	_conferir(not hud.em_modo_foto(), "F2 também desliga")

	# 6. Esc: no modo foto, sai dele e não larga a semente; o próximo larga.
	await _tecla(KEY_H)
	await _tecla(KEY_ESCAPE)
	_conferir(not hud.em_modo_foto() and _interface_visivel(hud), "Esc sai do modo foto")
	_conferir(_ferramenta() == PLANTAR, "o mesmo Esc não larga a semente")
	await _tecla(KEY_ESCAPE)
	_conferir(_ferramenta() == 0, "o Esc seguinte larga a semente, como antes")

	# 7. Com janela aberta o modo foto não liga, e o Esc fecha a janela.
	hud.loja.abrir()
	await process_frame
	await _tecla(KEY_H)
	_conferir(not hud.em_modo_foto() and hud.loja.aberta(), "H com a loja aberta não esconde a loja")
	await _tecla(KEY_ESCAPE)
	_conferir(not hud.loja.aberta(), "Esc fecha a loja")

	# 8. Uma janela que abre sozinha no modo foto traz a interface de volta.
	await _tecla(KEY_H)
	_conferir(hud.em_modo_foto(), "modo foto ligado de novo")
	hud.aviso_de_convidado.mostrar_detalhes()
	await process_frame
	await process_frame
	_conferir(not hud.em_modo_foto() and _interface_visivel(hud), "um aviso que abre sozinho desliga o modo foto")
	hud.aviso_de_convidado.continuar()
	await process_frame

	_cena.queue_free()
	await _esperar(0.2)
	LocalSaveRepository.new(SAVE).apagar()
	print("%d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)
