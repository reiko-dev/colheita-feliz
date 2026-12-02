class_name CameraRig
extends Node3D
## Câmera em órbita sobre a fazenda: gira na horizontal, inclina na vertical e
## aproxima. Longe, olha para o centro da área jogável; perto, acompanha o
## personagem. Quem usa só pede os movimentos: a suavização é daqui.

const SUAVIDADE := 9.0
const PIXELS_POR_VOLTA := 900.0

var camera: Camera3D
## Quem a câmera acompanha quando está perto.
var seguir: Node3D
var centro := Vector3.ZERO
var distancia_minima := 9.0
var distancia_maxima := 40.0
var inclinacao_minima := deg_to_rad(25.0)
var inclinacao_maxima := deg_to_rad(80.0)
## Com a câmera longe, o alvo recua um pouco na direção dela, para a barra de
## baixo não cobrir a borda da área.
var recuo_do_alvo := 1.2

var _giro_padrao := deg_to_rad(45.0)
var _inclinacao_padrao := deg_to_rad(50.0)
var _distancia_padrao := 32.0
var _giro := 0.0
var _giro_alvo := 0.0
var _inclinacao := 0.0
var _inclinacao_alvo := 0.0
var _distancia := 0.0
var _distancia_alvo := 0.0
var _foco := Vector3.ZERO


func _init() -> void:
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 30.0
	camera.near = 0.5
	camera.far = 220.0
	add_child(camera)


## `lado` é o maior lado da área jogável, em metros.
func configurar(centro_da_area: Vector3, lado: float) -> void:
	centro = centro_da_area
	_distancia_padrao = 2.7 * lado
	distancia_maxima = 3.6 * lado
	distancia_minima = minf(9.0, _distancia_padrao * 0.5)
	centralizar(true)


## Volta para a vista inicial. `na_hora` pula a suavização.
func centralizar(na_hora: bool = false) -> void:
	# Escolhe a volta mais próxima, para não rodopiar depois de vários giros.
	_giro_alvo = _giro + angle_difference(_giro, _giro_padrao)
	_inclinacao_alvo = _inclinacao_padrao
	_distancia_alvo = _distancia_padrao
	if na_hora:
		_giro = _giro_padrao
		_giro_alvo = _giro_padrao
		_inclinacao = _inclinacao_alvo
		_distancia = _distancia_alvo
		_foco = _alvo()
		_posicionar()


## Gira em volta da fazenda. Positivo leva a câmera para a direita.
func girar(radianos: float) -> void:
	_giro_alvo += radianos


## Positivo olha mais de cima.
func inclinar(radianos: float) -> void:
	_inclinacao_alvo = clampf(_inclinacao_alvo + radianos, inclinacao_minima, inclinacao_maxima)


## `fator` menor que 1 aproxima, maior que 1 afasta.
func aproximar(fator: float) -> void:
	_distancia_alvo = clampf(_distancia_alvo * fator, distancia_minima, distancia_maxima)


## Arrasto na tela, em pixels: na horizontal gira, na vertical inclina.
func arrastar(pixels: Vector2) -> void:
	girar(-pixels.x * TAU / PIXELS_POR_VOLTA)
	inclinar(pixels.y * TAU / PIXELS_POR_VOLTA * 0.6)


## Direção no chão para uma entrada de tela: x é a direita e y é para o fundo.
func direcao_no_chao(entrada: Vector2) -> Vector3:
	var frente := Vector3(-sin(_giro), 0.0, -cos(_giro))
	var direita := Vector3(cos(_giro), 0.0, -sin(_giro))
	return direita * entrada.x + frente * entrada.y


## Direção no chão que aponta do alvo para a câmera.
func lado_da_camera() -> Vector3:
	return Vector3(sin(_giro), 0.0, cos(_giro))


func giro_alvo() -> float:
	return _giro_alvo


func inclinacao_alvo() -> float:
	return _inclinacao_alvo


func distancia_alvo() -> float:
	return _distancia_alvo


func _process(delta: float) -> void:
	var passo := 1.0 - exp(-SUAVIDADE * delta)
	_giro = lerpf(_giro, _giro_alvo, passo)
	_inclinacao = lerpf(_inclinacao, _inclinacao_alvo, passo)
	_distancia = lerpf(_distancia, _distancia_alvo, passo)
	_foco = _foco.lerp(_alvo(), passo)
	_posicionar()


func _alvo() -> Vector3:
	var longe := centro + lado_da_camera() * recuo_do_alvo
	if seguir == null:
		return longe
	var perto := Vector3(seguir.position.x, 0.6, seguir.position.z)
	var mistura := clampf(inverse_lerp(_distancia_padrao, distancia_minima, _distancia), 0.0, 1.0)
	return longe.lerp(perto, smoothstep(0.0, 1.0, mistura))


func _posicionar() -> void:
	var direcao := Vector3(
		cos(_inclinacao) * sin(_giro),
		sin(_inclinacao),
		cos(_inclinacao) * cos(_giro)
	)
	camera.position = _foco + direcao * _distancia
	camera.look_at_from_position(camera.position, _foco, Vector3.UP)
