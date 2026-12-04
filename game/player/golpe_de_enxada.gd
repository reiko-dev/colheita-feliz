class_name GolpeDeEnxada
extends SkeletonModifier3D
## A animação de preparar a terra, feita no Godot por cima do clipe "parado":
## o fazendeiro ergue a enxada por cima do ombro direito e desce com força,
## curvando o tronco, até a lâmina bater na terra. O modelo do Tripo não tem um clipe que sirva (no
## "enxada" dele o personagem trabalha deitado), e usar o trecho do plantar
## deixava as duas ações iguais.
##
## Funciona apontando os ossos dos braços para direções escolhidas no espaço
## do esqueleto (o modelo olha para +x, cima é +y e o lado direito é +z) e
## girando a coluna. Mistura com o clipe por `peso`, que entra e sai suave.

## Cada vez que a lâmina chega ao chão.
signal golpeou

## Um ciclo: erguer, descer e o tranco no chão.
const PERIODO := 0.72
## Fração do ciclo em que a lâmina toca o chão.
const IMPACTO := 0.68
## Tempo para entrar e sair da pose.
const MISTURA := 0.14

## Coluna: inclinação para a frente (graus) com a enxada erguida e no chão.
const COLUNA_ERGUIDA := -10.0
const COLUNA_NO_CHAO := 20.0

## Direção de cada osso (para onde ele aponta, do começo ao fim) nas duas
## pontas do golpe. Lado direito; o esquerdo espelha em z.
const BRACO_ERGUIDO := Vector3(0.15, 0.55, 0.35)
const BRACO_NO_CHAO := Vector3(0.6, -0.78, -0.2)
const ANTEBRACO_ERGUIDO := Vector3(-0.25, 0.95, 0.12)
const ANTEBRACO_NO_CHAO := Vector3(0.85, -0.45, -0.15)

var ativo := false:
	set(valor):
		if valor and not ativo:
			_tempo = 0.0
		ativo = valor

var _peso := 0.0
var _tempo := 0.0
var _ossos: Dictionary = {}


func _ready() -> void:
	var esqueleto := get_skeleton()
	if esqueleto == null:
		return
	for nome in ["Spine1", "Spine2", "RightArm", "RightForeArm", "RightHand", "LeftArm", "LeftForeArm", "LeftHand"]:
		_ossos[nome] = esqueleto.find_bone("mixamorig_" + nome)


## Quanto da pose do golpe está valendo agora (0 a 1).
func peso() -> float:
	return _peso


## Onde o golpe está: 0 com a enxada no alto, 1 com ela no chão.
func posicao_do_golpe() -> float:
	return _curva(fposmod(_tempo, PERIODO) / PERIODO)


func _process_modification_with_delta(delta: float) -> void:
	_peso = move_toward(_peso, 1.0 if ativo else 0.0, delta / MISTURA)
	if _peso <= 0.0 or _ossos.is_empty():
		return
	if ativo:
		var antes := fposmod(_tempo, PERIODO) / PERIODO
		_tempo += delta
		var depois := fposmod(_tempo, PERIODO) / PERIODO
		if (antes < IMPACTO and depois >= IMPACTO) or (depois < antes and antes < IMPACTO):
			golpeou.emit.call_deferred()
	var s := posicao_do_golpe()
	var esqueleto := get_skeleton()

	var inclinacao := deg_to_rad(lerpf(COLUNA_ERGUIDA, COLUNA_NO_CHAO, s)) * 0.5 * _peso
	for nome in ["Spine1", "Spine2"]:
		_girar(esqueleto, int(_ossos[nome]), Basis(Vector3.BACK, -inclinacao))

	for lado: float in [1.0, -1.0]:
		var prefixo := "Right" if lado > 0.0 else "Left"
		var espelho := Vector3(1.0, 1.0, lado)
		_apontar(esqueleto, int(_ossos[prefixo + "Arm"]), BRACO_ERGUIDO.lerp(BRACO_NO_CHAO, s) * espelho)
		_apontar(esqueleto, int(_ossos[prefixo + "ForeArm"]), ANTEBRACO_ERGUIDO.lerp(ANTEBRACO_NO_CHAO, s) * espelho)
		# Punho reto: a mão segue o antebraço, e a ferramenta também.
		var antebraco := esqueleto.get_bone_global_pose(int(_ossos[prefixo + "ForeArm"]))
		_apontar(esqueleto, int(_ossos[prefixo + "Hand"]), antebraco.basis.y)


## Erguer devagar, descer rápido, um tranco no chão e voltar.
static func _curva(u: float) -> float:
	if u < 0.5:
		# Do chão até o alto, desacelerando.
		var t := u / 0.5
		return 1.0 - (1.0 - pow(1.0 - t, 2.0))
	if u < IMPACTO:
		# Do alto ao chão, acelerando.
		var t := (u - 0.5) / (IMPACTO - 0.5)
		return t * t
	# No chão, com um quiquinho.
	var t := (u - IMPACTO) / (1.0 - IMPACTO)
	return 1.0 - 0.06 * sin(t * PI)


func _girar(esqueleto: Skeleton3D, osso: int, giro: Basis) -> void:
	if osso < 0:
		return
	var pose := esqueleto.get_bone_global_pose(osso)
	esqueleto.set_bone_global_pose(osso, Transform3D(giro * pose.basis, pose.origin))


func _apontar(esqueleto: Skeleton3D, osso: int, direcao: Vector3) -> void:
	if osso < 0 or direcao.length_squared() < 0.0001:
		return
	var pose := esqueleto.get_bone_global_pose(osso)
	var atual := pose.basis.y.normalized()
	var alvo := atual.slerp(direcao.normalized(), _peso)
	var giro := Quaternion(atual, alvo.normalized())
	esqueleto.set_bone_global_pose(osso, Transform3D(Basis(giro) * pose.basis, pose.origin))
