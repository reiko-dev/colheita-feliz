extends SceneTree
## Teste da rolagem pela borda da tela na câmera livre: o mouse na faixa de 5%
## de cada lado da janela leva a câmera para lá. Na câmera livre, WASD também
## move a câmera e as setas andam com o fazendeiro. Não rola seguindo o
## fazendeiro, com janela aberta, em cima de um botão do HUD, com o mouse fora
## da janela nem com o toque.
##
## Uso, depois de importar o projeto uma vez:
##   godot --headless --path . -s tests/cena_borda.gd
## Sai com código 1 se alguma verificação falhar.

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://teste_cena_borda.json"

var _total := 0
var _falhas := 0
var _cena: Node


func _init() -> void:
	LocalSaveRepository.new(SAVE).apagar()
	_rodar()


func _conferir(condicao: bool, descricao: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		printerr("FALHOU: %s" % descricao)


func _esperar(segundos: float) -> void:
	await create_timer(segundos).timeout


## Leva o mouse até `ponto`. `dispositivo` -1 é o mouse emulado pelo toque.
func _mouse(ponto: Vector2, dispositivo: int = 0) -> void:
	var movimento := InputEventMouseMotion.new()
	movimento.device = dispositivo
	movimento.position = ponto
	movimento.global_position = ponto
	root.push_input(movimento, true)
	await process_frame


## Quanto o ponto livre andou em `segundos` com o mouse parado em `ponto`.
func _andou(rig: CameraRig, ponto: Vector2, segundos: float = 0.5, dispositivo: int = 0) -> Vector3:
	await _mouse(ponto, dispositivo)
	var antes := rig.ponto_livre()
	await _esperar(segundos)
	return rig.ponto_livre() - antes


func _rodar() -> void:
	await process_frame
	_cena = (load(CENA) as PackedScene).instantiate()
	_cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE]))
	root.add_child(_cena)
	await _esperar(0.5)
	var rig: CameraRig = _cena.get("_suporte_da_camera")
	var hud: FarmHud = _cena.get("_hud")
	for i in 4:
		if hud.tem_janela_aberta():
			hud.fechar_janela_de_cima()
			await process_frame
	_conferir(not hud.tem_janela_aberta(), "começa sem janela aberta")
	_conferir(not rig.seguindo, "começa na câmera livre")
	var tela := root.get_visible_rect().size
	var meio := tela * 0.5
	var esquerda := rig.direcao_no_chao(Vector2(-1.0, 0.0))
	var direita := rig.direcao_no_chao(Vector2(1.0, 0.0))
	var fundo := rig.direcao_no_chao(Vector2(0.0, 1.0))
	var frente := rig.direcao_no_chao(Vector2(0.0, -1.0))

	# 1. No meio da tela, nada anda.
	var passo := await _andou(rig, meio)
	_conferir(passo.length() < 0.001, "com o mouse no meio, a câmera não anda")

	# 2. Cada borda leva a câmera para o seu lado.
	passo = await _andou(rig, Vector2(2.0, meio.y))
	_conferir(passo.dot(esquerda) > 0.5, "mouse na borda esquerda leva a câmera para a esquerda")
	passo = await _andou(rig, Vector2(tela.x - 2.0, meio.y))
	_conferir(passo.dot(direita) > 0.5, "mouse na borda direita leva a câmera para a direita")
	passo = await _andou(rig, Vector2(meio.x, 2.0))
	_conferir(passo.dot(fundo) > 0.5, "mouse na borda de cima leva a câmera para o fundo")
	rig.centralizar(true)
	passo = await _andou(rig, Vector2(meio.x * 0.6, tela.y - 2.0))
	_conferir(passo.dot(frente) > 0.2, "mouse na borda de baixo traz a câmera para a frente")

	# 3. Fora da faixa de 5% não anda; dentro dela, mais perto do fim é mais rápido.
	rig.centralizar(true)
	passo = await _andou(rig, Vector2(tela.x * 0.06, meio.y))
	_conferir(passo.length() < 0.001, "a 6% da borda a câmera não anda")
	var devagar := (await _andou(rig, Vector2(tela.x * 0.045, meio.y), 0.3)).length()
	rig.centralizar(true)
	var depressa := (await _andou(rig, Vector2(1.0, meio.y), 0.3)).length()
	_conferir(devagar > 0.0 and depressa > devagar * 1.5, "no fim da janela anda mais rápido que na entrada da faixa")

	# 4. Não passa muito da área: para na folga da borda.
	await _andou(rig, Vector2(1.0, 1.0), 6.0)
	var limite := 0.0
	for eixo in [rig.ponto_livre().x - rig.centro.x, rig.ponto_livre().z - rig.centro.z]:
		limite = maxf(limite, absf(eixo))
	_conferir(limite < 30.0, "a borda não leva a câmera para longe da área")
	rig.centralizar(true)

	# 5. Mouse fora da janela ou janela sem foco: para.
	await _mouse(Vector2(2.0, meio.y))
	_cena.notification(Node.NOTIFICATION_WM_MOUSE_EXIT)
	passo = await _andou_sem_mexer(rig)
	_conferir(passo.length() < 0.001, "com o mouse fora da janela a câmera não anda")
	await _mouse(Vector2(2.0, meio.y))
	_cena.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	passo = await _andou_sem_mexer(rig)
	_conferir(passo.length() < 0.001, "com a janela sem foco a câmera não anda")

	# 6. Toque (mouse emulado) não rola.
	passo = await _andou(rig, Vector2(2.0, meio.y), 0.5, InputEvent.DEVICE_ID_EMULATION)
	_conferir(passo.length() < 0.001, "o toque na borda não mexe a câmera")

	# 7. Com janela aberta, não rola.
	hud.loja.abrir()
	await process_frame
	_conferir(hud.tem_janela_aberta(), "a loja abriu")
	passo = await _andou(rig, Vector2(2.0, meio.y))
	_conferir(passo.length() < 0.001, "com a loja aberta a câmera não anda")
	hud.fechar_janela_de_cima()
	await process_frame

	# 8. Em cima de um botão do HUD que encosta na faixa, não rola.
	var botao := _botao_na_faixa(hud, tela)
	_conferir(botao != null, "há um botão do HUD encostado na faixa da borda")
	if botao != null:
		var retangulo := botao.get_global_rect()
		var ponto := Vector2(retangulo.get_center().x, retangulo.end.y - 2.0)
		passo = await _andou(rig, ponto)
		_conferir(passo.length() < 0.001, "em cima de um botão do HUD a câmera não anda")

	# 9. Câmera livre: WASD passeia com a câmera, as setas andam com o fazendeiro.
	await _mouse(meio)
	var fazendeiro: Node3D = _cena.get("_fazendeiro")
	var onde_estava := fazendeiro.position
	var antes := rig.ponto_livre()
	await _segurar(KEY_A, 0.5)
	_conferir((rig.ponto_livre() - antes).dot(esquerda) > 0.5, "na câmera livre, A leva a câmera para a esquerda")
	_conferir(fazendeiro.position.distance_to(onde_estava) < 0.05, "na câmera livre, WASD não anda com o fazendeiro")
	antes = rig.ponto_livre()
	await _segurar(KEY_W, 0.5)
	_conferir((rig.ponto_livre() - antes).dot(fundo) > 0.5, "na câmera livre, W leva a câmera para o fundo")
	antes = rig.ponto_livre()
	onde_estava = fazendeiro.position
	await _segurar(KEY_LEFT, 0.5)
	_conferir(fazendeiro.position.distance_to(onde_estava) > 0.3, "na câmera livre, as setas andam com o fazendeiro")
	_conferir(rig.ponto_livre().distance_to(antes) < 0.001, "as setas não mexem na câmera livre")

	# 10. Seguindo, WASD volta a andar com o fazendeiro.
	rig.seguindo = true
	onde_estava = fazendeiro.position
	await _segurar(KEY_D, 0.5)
	_conferir(fazendeiro.position.distance_to(onde_estava) > 0.3, "seguindo o fazendeiro, WASD anda com ele")
	rig.seguindo = false

	# 11. Seguindo o fazendeiro, a borda não mexe no ponto livre.
	rig.seguindo = true
	passo = await _andou(rig, Vector2(2.0, meio.y))
	_conferir(passo.length() < 0.001, "seguindo o fazendeiro, a borda não mexe na câmera")
	rig.seguindo = false

	_cena.call("_salvar")
	_cena.queue_free()
	await _esperar(0.2)
	print("%d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)


## Segura uma tecla por `segundos` e solta.
func _segurar(codigo: Key, segundos: float) -> void:
	for apertada in [true, false]:
		var tecla := InputEventKey.new()
		tecla.physical_keycode = codigo
		tecla.keycode = codigo
		tecla.pressed = apertada
		Input.parse_input_event(tecla)
		if apertada:
			await _esperar(segundos)
	await process_frame
	await _esperar(0.3)


func _andou_sem_mexer(rig: CameraRig) -> Vector3:
	var antes := rig.ponto_livre()
	await _esperar(0.4)
	return rig.ponto_livre() - antes


## Um botão visível do HUD que chega na faixa de baixo ou dos lados.
func _botao_na_faixa(hud: Node, tela: Vector2) -> Control:
	var pendentes: Array[Node] = [hud]
	while not pendentes.is_empty():
		var no: Node = pendentes.pop_back()
		pendentes.append_array(no.get_children())
		var controle := no as Control
		if controle == null or not controle.is_visible_in_tree() or controle.mouse_filter != Control.MOUSE_FILTER_STOP:
			continue
		if not (controle is BaseButton):
			continue
		var retangulo := controle.get_global_rect()
		if retangulo.end.y - 2.0 > tela.y * 0.95 and retangulo.end.y <= tela.y:
			return controle
	return null
