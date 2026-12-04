class_name PoseDeRegar
extends SkeletonModifier3D
## Pose de regar, feita no Godot por cima do clipe "parado": o braço direito
## estende o regador para a frente e inclina devagar, para lá e para cá. Usada
## na rega da fazenda de um amigo.

const MISTURA := 0.18
const BRACO := Vector3(0.85, -0.15, 0.3)
const ANTEBRACO := Vector3(0.95, -0.2, -0.05)
## Balanço do regador (graus) e quantas vezes por segundo.
const BALANCO := 9.0
const RITMO := 1.6

var ativo := false

var _peso := 0.0
var _tempo := 0.0
var _ossos: Dictionary = {}


func _ready() -> void:
	var esqueleto := get_skeleton()
	if esqueleto == null:
		return
	for nome in ["RightArm", "RightForeArm", "RightHand", "Spine2"]:
		_ossos[nome] = esqueleto.find_bone("mixamorig_" + nome)


func peso() -> float:
	return _peso


func _process_modification_with_delta(delta: float) -> void:
	_peso = move_toward(_peso, 1.0 if ativo else 0.0, delta / MISTURA)
	if _peso <= 0.0 or _ossos.is_empty():
		_tempo = 0.0
		return
	_tempo += delta
	var esqueleto := get_skeleton()
	var balanco := deg_to_rad(sin(_tempo * TAU * RITMO * 0.5) * BALANCO)
	_apontar(esqueleto, int(_ossos["RightArm"]), BRACO)
	_apontar(esqueleto, int(_ossos["RightForeArm"]), ANTEBRACO.rotated(Vector3.RIGHT, balanco * 0.5))
	var antebraco := esqueleto.get_bone_global_pose(int(_ossos["RightForeArm"]))
	_apontar(esqueleto, int(_ossos["RightHand"]), antebraco.basis.y.rotated(Vector3.BACK, -balanco))


func _apontar(esqueleto: Skeleton3D, osso: int, direcao: Vector3) -> void:
	if osso < 0:
		return
	var pose := esqueleto.get_bone_global_pose(osso)
	var atual := pose.basis.y.normalized()
	var alvo := atual.slerp(direcao.normalized(), _peso).normalized()
	var giro := Quaternion(atual, alvo)
	esqueleto.set_bone_global_pose(osso, Transform3D(Basis(giro) * pose.basis, pose.origin))
