extends SceneTree
## Teste dos dois modos da câmera: livre (padrão, arrastar passeia pela
## fazenda) e seguindo o fazendeiro (sempre centralizada nele). Confere o botão
## do HUD, o arrasto com mouse e com dois dedos e a escolha guardada no aparelho.
##
## Uso, depois de importar o projeto uma vez:
##   godot --headless --path . -s tests/cena_camera.gd
## Com `-- --fotos=<pasta>` (e sem --headless) salva capturas das etapas.
## Sai com código 1 se alguma verificação falhar.

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://teste_cena_camera.json"
const OPCOES := "user://opcoes_de_teste.cfg"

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


func _abrir() -> void:
	_cena = (load(CENA) as PackedScene).instantiate()
	_cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE]))
	root.add_child(_cena)
	await _esperar(0.3)


func _fechar() -> void:
	_cena.call("_salvar")
	_cena.queue_free()
	await _esperar(0.2)


## Arrasta com o botão esquerdo (ou um dedo) de `de`, em `passos` movimentos de `passo`.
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


func _toque(indice: int, ponto: Vector2, apertado: bool) -> void:
	var evento := InputEventScreenTouch.new()
	evento.index = indice
	evento.position = ponto
	evento.pressed = apertado
	root.push_input(evento, true)


func _dedo(indice: int, ponto: Vector2, passo: Vector2) -> void:
	var evento := InputEventScreenDrag.new()
	evento.index = indice
	evento.position = ponto
	evento.relative = passo
	root.push_input(evento, true)


## Distância, em fração da tela, entre o fazendeiro e o meio da tela.
func _fazendeiro_fora_do_meio() -> float:
	var camera: Camera3D = _cena.get("_camera")
	var fazendeiro: Node3D = _cena.get("_fazendeiro")
	var tela := root.get_visible_rect().size
	var ponto := camera.unproject_position(Vector3(fazendeiro.position.x, 0.6, fazendeiro.position.z))
	return (ponto - tela * 0.5).length() / tela.y


func _ler_modo_guardado() -> Variant:
	var arquivo := ConfigFile.new()
	if arquivo.load(OPCOES) != OK:
		return null
	return arquivo.get_value(CameraRig.SECAO_DAS_OPCOES, CameraRig.CHAVE_DO_MODO, null)


func _rodar() -> void:
	await process_frame
	await _abrir()
	var rig: CameraRig = _cena.get("_suporte_da_camera")
	var hud: FarmHud = _cena.get("_hud")
	var botao := hud.botao_do_modo_da_camera()
	var tela := root.get_visible_rect().size
	var meio := tela * 0.5

	# 1. Começa livre, olhando o meio da área.
	_conferir(botao != null, "o HUD tem o botão do modo da câmera")
	_conferir(not rig.seguindo, "sem nada guardado, a câmera começa livre")
	_conferir(botao != null and not botao.ativo, "o botão não fica verde na câmera livre")
	_conferir(botao != null and botao.figura() == Tokens.icone_3d("cam_follow"), "o card Seguir mostra o chapéu no alvo")
	_conferir(rig.ponto_livre().distance_to(rig.centro) < 0.01, "a câmera livre começa no meio da área")
	await _esperar(0.8)
	await _foto("01-camera-livre-no-inicio")

	# 2. Arrastar com o botão esquerdo passeia sem girar.
	var giro_antes := rig.giro_alvo()
	await _arrastar(meio, Vector2(-30.0, -12.0), 8)
	_conferir(rig.ponto_livre().distance_to(rig.centro) > 1.0, "arrastar leva a câmera livre para outro ponto")
	_conferir(is_equal_approx(rig.giro_alvo(), giro_antes), "na câmera livre o arrasto não gira")
	await _esperar(0.8)
	_conferir(not _cena.call("_ocupado"), "o arrasto não vira toque nem ordem")
	await _foto("02-camera-livre-arrastada")

	# 3. Não foge da fazenda: o ponto para um pouco depois da borda.
	await _arrastar(meio, Vector2(-80.0, 0.0), 60)
	var limite: float = 0.0
	for eixo in [rig.ponto_livre().x - rig.centro.x, rig.ponto_livre().z - rig.centro.z]:
		limite = maxf(limite, absf(eixo))
	_conferir(limite < 30.0, "a câmera livre não sai para muito longe da área")

	# 4. O botão liga o modo seguindo, guarda e centraliza no fazendeiro.
	botao.pressed.emit()
	_conferir(rig.seguindo, "o botão liga a câmera seguindo o fazendeiro")
	_conferir(botao.ativo, "o botão fica verde quando a câmera segue")
	_conferir(botao.figura() == Tokens.icone_3d("cam_follow") and botao.tooltip_text == Textos.t("camera.modo_seguindo"), "seguindo, o card mantém o ícone e a dica muda")
	_conferir(_ler_modo_guardado() == true, "a escolha fica guardada no aparelho")
	await _esperar(1.2)
	_conferir(_fazendeiro_fora_do_meio() < 0.06, "seguindo, o fazendeiro fica no meio da tela")
	await _foto("03-camera-seguindo")

	# 5. Seguindo, arrastar gira em volta dele.
	giro_antes = rig.giro_alvo()
	var ponto_antes := rig.ponto_livre()
	await _arrastar(meio, Vector2(-25.0, 0.0), 6)
	_conferir(not is_equal_approx(rig.giro_alvo(), giro_antes), "seguindo, arrastar gira a câmera")
	_conferir(rig.ponto_livre() == ponto_antes, "seguindo, arrastar não mexe no ponto livre")

	# 6. O fazendeiro anda e a câmera vai junto.
	var fazendeiro: Node3D = _cena.get("_fazendeiro")
	fazendeiro.position += Vector3(4.0, 0.0, 2.0)
	await _esperar(1.2)
	_conferir(_fazendeiro_fora_do_meio() < 0.06, "depois de andar, o fazendeiro continua no meio")
	await _foto("04-camera-seguindo-depois-de-andar")

	# 7. Dois dedos andando juntos giram a câmera (nos dois modos).
	giro_antes = rig.giro_alvo()
	_toque(0, meio - Vector2(60.0, 0.0), true)
	_toque(1, meio + Vector2(60.0, 0.0), true)
	for i in 6:
		var passo := Vector2(-20.0, 0.0) * (i + 1)
		_dedo(0, meio - Vector2(60.0, 0.0) + passo, Vector2(-20.0, 0.0))
		_dedo(1, meio + Vector2(60.0, 0.0) + passo, Vector2(-20.0, 0.0))
		await process_frame
	_toque(0, meio, false)
	_toque(1, meio, false)
	_conferir(not is_equal_approx(rig.giro_alvo(), giro_antes), "dois dedos juntos giram a câmera")

	# 8. Fechar e abrir de novo: a escolha volta.
	await _fechar()
	await _abrir()
	rig = _cena.get("_suporte_da_camera")
	hud = _cena.get("_hud")
	botao = hud.botao_do_modo_da_camera()
	_conferir(rig.seguindo, "ao abrir de novo, a câmera continua seguindo")
	_conferir(botao.ativo, "ao abrir de novo, o botão mostra o modo seguindo")

	# 9. Voltar para a livre não dá pulo: solta onde estava.
	await _esperar(1.0)
	var foco_antes: Vector3 = rig.get("_foco")
	botao.pressed.emit()
	_conferir(not rig.seguindo, "o botão volta para a câmera livre")
	_conferir(_ler_modo_guardado() == false, "a volta para a livre também fica guardada")
	await _esperar(0.5)
	var foco_depois: Vector3 = rig.get("_foco")
	_conferir(foco_antes.distance_to(foco_depois) < 1.0, "trocar para a livre não dá pulo na câmera")
	_conferir(_fazendeiro_fora_do_meio() < 0.1, "a câmera livre começa onde o fazendeiro estava")
	await _foto("05-volta-para-livre")
	rig.centralizar()
	_conferir(rig.ponto_livre().distance_to(rig.centro) < 0.01, "Voltar a câmera leva a livre ao meio da área")

	# 10. Zoom: chega 16 vezes mais perto do que o limite antigo (9 m).
	await _zoom(rig)

	# 11. Com janela aberta o zoom do jogo fica parado.
	await _zoom_com_janela(rig)

	await _fechar()
	print("%d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)


func _roda(para_cima: bool, vezes: int) -> void:
	var meio := root.get_visible_rect().size * 0.5
	for i in vezes:
		var evento := InputEventMouseButton.new()
		evento.button_index = MOUSE_BUTTON_WHEEL_UP if para_cima else MOUSE_BUTTON_WHEEL_DOWN
		evento.pressed = true
		evento.position = meio
		evento.global_position = meio
		root.push_input(evento, true)
		await process_frame


func _zoom(rig: CameraRig) -> void:
	var camera: Camera3D = _cena.get("_camera")
	var antigo := minf(9.0, rig.get("_distancia_padrao") * 0.5)
	_conferir(is_equal_approx(rig.distancia_minima * CameraRig.ZOOM_EXTRA, antigo), "o limite de perto é 1/16 do antigo")
	# Seguindo o fazendeiro, a roda leva até o limite novo.
	rig.seguindo = true
	await _roda(true, 40)
	_conferir(is_equal_approx(rig.distancia_alvo(), rig.distancia_minima), "a roda chega até o limite novo de perto")
	await _esperar(2.0)
	var olho := camera.global_position.distance_to(rig.get("_foco"))
	_conferir(absf(olho - rig.distancia_minima) < 0.05, "a câmera chega de fato ao limite novo")
	_conferir(camera.near < 0.05, "de perto, o plano de corte também chega perto")
	_conferir(camera.global_position.y > 0.05, "de perto, a câmera não entra no chão")
	await _foto("06-zoom-maximo-no-fazendeiro")
	# Um meio-termo: 4 vezes mais perto do que o limite antigo.
	rig.aproximar(4.0)
	await _esperar(1.5)
	await _foto("07-zoom-4x-no-fazendeiro")
	# Câmera livre, bem perto do celeiro.
	rig.seguindo = false
	await _roda(true, 40)
	await _esperar(1.5)
	_conferir(rig.distancia_alvo() < 1.0, "a câmera livre também chega perto")
	await _foto("08-zoom-maximo-livre")
	# Longe: 16 vezes o limite antigo de afastamento.
	rig.centralizar()
	await _esperar(1.5)
	_conferir(is_equal_approx(rig.distancia_maxima, 3.6 * rig.get("_distancia_padrao") / 2.7 * CameraRig.AFASTAMENTO_EXTRA), "o limite de longe é 16 vezes o antigo")
	rig.aproximar(4.0)
	await _esperar(2.0)
	await _foto("09-afastado-4x")
	await _roda(false, 80)
	_conferir(is_equal_approx(rig.distancia_alvo(), rig.distancia_maxima), "a roda vai até o mais longe")
	await _esperar(2.5)
	_conferir(is_equal_approx(camera.near, CameraRig.CORTE_PROXIMO_MAXIMO), "longe, o plano de corte de perto volta ao normal")
	_conferir(camera.far > rig.distancia(), "longe, o plano de corte de longe alcança a fazenda")
	var sol: DirectionalLight3D = _cena.get("_sol")
	_conferir(sol.directional_shadow_max_distance > rig.distancia(), "longe, a sombra alcança a fazenda")
	var tela := root.get_visible_rect().size
	var centro_na_tela := camera.unproject_position(rig.centro)
	_conferir(Rect2(Vector2.ZERO, tela).has_point(centro_na_tela), "longe, a fazenda continua na tela")
	await _foto("10-afastado-maximo")


## Com uma janela de diálogo aberta, nada mexe no zoom do jogo: roda, pinça
## de dois dedos, gesto do trackpad e os botões + e - (Z/X já paravam antes).
func _zoom_com_janela(rig: CameraRig) -> void:
	var hud: FarmHud = _cena.get("_hud")
	rig.centralizar()
	await _esperar(1.0)
	var antes := rig.distancia_alvo()
	for janela: Control in [hud.loja, hud.opcoes]:
		janela.call("abrir")
		await process_frame
		_conferir(hud.tem_janela_aberta(), "a janela %s abriu" % janela.name)
		await _roda(true, 10)
		await _roda(false, 10)
		_conferir(is_equal_approx(rig.distancia_alvo(), antes), "com %s aberta a roda não mexe no zoom" % janela.name)
		var ampliacao := InputEventMagnifyGesture.new()
		ampliacao.factor = 2.0
		ampliacao.position = root.get_visible_rect().size * 0.5
		root.push_input(ampliacao, true)
		var rolagem := InputEventPanGesture.new()
		rolagem.delta = Vector2(0.0, 3.0)
		rolagem.position = ampliacao.position
		root.push_input(rolagem, true)
		await process_frame
		_conferir(is_equal_approx(rig.distancia_alvo(), antes), "com %s aberta o gesto do trackpad não mexe no zoom" % janela.name)
		await _pinca()
		_conferir(is_equal_approx(rig.distancia_alvo(), antes), "com %s aberta a pinça não mexe no zoom" % janela.name)
		hud.pediu_camera.emit("zoom_mais")
		hud.pediu_camera.emit("zoom_menos")
		hud.pediu_camera.emit("zoom_mais")
		_conferir(is_equal_approx(rig.distancia_alvo(), antes), "com %s aberta os botões + e - não mexem no zoom" % janela.name)
		_cena.call("_aproximar_camera", 0.2)
		_conferir(is_equal_approx(rig.distancia_alvo(), antes), "com %s aberta o caminho único do zoom não mexe" % janela.name)
		janela.call("fechar")
		await process_frame
	_conferir(not hud.tem_janela_aberta(), "as janelas fecharam")
	await _roda(true, 3)
	_conferir(rig.distancia_alvo() < antes - 0.01, "sem janela a roda volta a aproximar")
	var depois_da_roda := rig.distancia_alvo()
	hud.pediu_camera.emit("zoom_menos")
	_conferir(rig.distancia_alvo() > depois_da_roda + 0.01, "sem janela o botão - volta a afastar")


## Dois dedos se afastando na tela (pinça para aproximar).
func _pinca() -> void:
	var meio := root.get_visible_rect().size * 0.5
	var pontos := [meio - Vector2(40, 0), meio + Vector2(40, 0)]
	for indice in 2:
		var toque := InputEventScreenTouch.new()
		toque.index = indice
		toque.pressed = true
		toque.position = pontos[indice]
		root.push_input(toque, true)
	for passo in 6:
		for indice in 2:
			var dedo := InputEventScreenDrag.new()
			dedo.index = indice
			var lado := -1.0 if indice == 0 else 1.0
			dedo.position = pontos[indice] + Vector2(lado * 15.0 * (passo + 1), 0)
			dedo.relative = Vector2(lado * 15.0, 0)
			root.push_input(dedo, true)
		await process_frame
	for indice in 2:
		var soltura := InputEventScreenTouch.new()
		soltura.index = indice
		soltura.pressed = false
		soltura.position = pontos[indice]
		root.push_input(soltura, true)
	await process_frame
