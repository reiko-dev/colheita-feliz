class_name Empunhadura
extends SkeletonModifier3D
## A pegada das ferramentas, aplicada por último, depois do clipe do Tripo e
## das poses feitas no Godot:
##
## - fecha a mão direita em punho enquanto houver ferramenta na mão;
## - põe cada ferramenta segura pelo lugar certo, a partir do centro do punho:
##   enxada e foice com o cabo atravessando o punho e a ponta de trabalho
##   saindo do lado do polegar; regador pela alça e saquinho pelo laço, os dois
##   pendurados em pé (o regador só inclina para regar);
## - na enxada, vira a lâmina para baixo e para trás e, se ela ia entrar na
##   terra, ergue o punho só o bastante para a lâmina passar rente ao chão.
##
## Calcula tudo no espaço do esqueleto (o modelo olha para +x, cima é +y e o
## lado direito é +z) e escreve o resultado no `transform` de cada
## ferramenta, que fica presa ao osso da mão por um BoneAttachment3D.

## A lâmina da enxada tocou a terra (para o som e a terra espirrando).
signal enxada_no_chao

const OSSO_DA_MAO := "mixamorig_RightHand"
## Centro do buraco do punho fechado, no espaço do osso da mão (y vai para os
## dedos, x para o lado do indicador, z para a palma).
const CENTRO_DO_PUNHO := Vector3(0.002, 0.05, 0.024)
## Dobra de cada falange ao fechar a mão (graus), da base para a ponta.
const DOBRA_DOS_DEDOS := [40.0, 50.0, 40.0]
const DEDOS := ["Index", "Middle", "Ring", "Pinky"]
## O polegar fecha por cima dos dedos.
const DOBRA_DO_POLEGAR := [20.0, 35.0, 25.0]

## Quanto a lâmina da enxada fica acima do chão, em metros do mundo.
const FOLGA := 0.02
## Para onde a lâmina da enxada aponta: para baixo e um pouco para trás.
const RUMO_DA_LAMINA := Vector3(-0.45, -1.0, 0.0)
## Inclinação máxima do regador para regar (graus).
const INCLINACAO_DO_REGADOR := 50.0
## Distância da lâmina ao chão que já conta como toque (espaço do esqueleto).
const PERTO_DO_CHAO := 0.015
## Tempo mínimo entre dois toques da enxada no chão (segundos).
const INTERVALO_DO_TOQUE := 0.3

## Nome -> Node3D de cada ferramenta (filhas do BoneAttachment da mão).
var ferramentas: Dictionary = {}
## Nome -> escala da ferramenta no espaço do esqueleto.
var escalas: Dictionary = {}
## O nó que fica no chão (o fazendeiro): a altura dele é a da terra.
var no_do_chao: Node3D
## 0 a 1: quanto o regador inclina para despejar água.
var regando := 0.0

## Onde cada ferramenta é segura, no espaço dela (metros da ferramenta).
var _pegas := {
	"enxada": Vector3(0.0, -0.03, 0.0),
	"foice": Vector3(0.0, -0.09, 0.0),
	"regador": Vector3(0.0, -0.005, 0.0),
	"semente": Vector3(0.0, -0.012, 0.0),
}
var _mao := -1
var _dedos: Array = []  # [[osso, ...], ...] base -> ponta
var _polegar: Array = []
var _tocando := false
var _ultimo_toque := -10.0


func _ready() -> void:
	var esqueleto := get_skeleton()
	if esqueleto == null:
		return
	_mao = esqueleto.find_bone(OSSO_DA_MAO)
	for dedo: String in DEDOS:
		var ossos: Array = []
		for i in 3:
			ossos.append(esqueleto.find_bone("%s%s%d" % [OSSO_DA_MAO, dedo, i + 1]))
		_dedos.append(ossos)
	for i in 3:
		_polegar.append(esqueleto.find_bone("%sThumb%d" % [OSSO_DA_MAO, i + 1]))


## Nome da ferramenta visível, ou "".
func na_mao() -> String:
	for nome: String in ferramentas:
		if (ferramentas[nome] as Node3D).visible:
			return nome
	return ""


## Ponta do fio da enxada em coordenadas do mundo (para testes e a sala).
func ponta_da_enxada() -> Vector3:
	var enxada := ferramentas.get("enxada") as Node3D
	if enxada == null:
		return Vector3.ZERO
	var lamina := enxada.get_node("Lamina") as Node3D
	return lamina.global_transform * Vector3(0.0, FerramentasDoFazendeiro.FIO_DA_ENXADA, 0.0)


func _process_modification_with_delta(_delta: float) -> void:
	var nome := na_mao()
	var esqueleto := get_skeleton()
	if nome == "" or esqueleto == null or _mao < 0:
		_tocando = false
		return
	var mao := esqueleto.get_bone_global_pose(_mao)
	var ferramenta := ferramentas[nome] as Node3D
	var escala := float(escalas.get(nome, 1.0))
	var pega: Vector3 = _pegas.get(nome, Vector3.ZERO)

	var no_mundo: Transform3D
	match nome:
		"enxada":
			no_mundo = _enxada(esqueleto, mao, ferramenta, escala, pega)
			mao = esqueleto.get_bone_global_pose(_mao)
		"foice":
			# A lâmina sai para o lado dos nós dos dedos.
			no_mundo = _no_punho(mao, mao.basis.y, escala, pega, Vector3.RIGHT)
		_:
			no_mundo = _pendurada(mao, escala, pega, nome == "regador")

	_fechar_a_mao(esqueleto)
	ferramenta.transform = mao.affine_inverse() * no_mundo


## Cabo atravessando o punho: a ponta de trabalho (o -y da ferramenta) sai do
## lado do polegar (+x da mão). `rumo` diz para onde vai o eixo `eixo` da
## ferramenta (a direção em que a lâmina sai do cabo), girando em volta do cabo.
func _no_punho(mao: Transform3D, rumo: Vector3, escala: float, pega: Vector3, eixo: Vector3) -> Transform3D:
	var y := -(mao.basis.x).normalized()
	var alvo := rumo - y * y.dot(rumo)
	if alvo.length_squared() < 0.0001:
		alvo = mao.basis.z - y * y.dot(mao.basis.z)
	alvo = alvo.normalized()
	var base: Basis
	if eixo == Vector3.RIGHT:
		base = Basis(alvo, y, alvo.cross(y))
	else:
		base = Basis(y.cross(alvo), y, alvo)
	base = base.orthonormalized().scaled(Vector3.ONE * escala)
	var centro := mao * CENTRO_DO_PUNHO
	return Transform3D(base, centro - base * pega)


## Pendurada em pé pelo ponto de pegada, com a alça no sentido do punho.
func _pendurada(mao: Transform3D, escala: float, pega: Vector3, e_regador: bool) -> Transform3D:
	var y := Vector3.UP
	var z := mao.basis.x
	z.y = 0.0
	if z.length_squared() < 0.0001:
		z = Vector3.RIGHT
	z = z.normalized()
	var x := y.cross(z).normalized()
	var base := Basis(x, y, z)
	if e_regador and regando > 0.0:
		base = Basis(x, deg_to_rad(INCLINACAO_DO_REGADOR) * regando) * base
	base = base.scaled(Vector3.ONE * escala)
	var centro := mao * CENTRO_DO_PUNHO
	return Transform3D(base, centro - base * pega)


## Enxada: lâmina para baixo e para trás e, se ela ia entrar na terra, ergue o
## punho (girando a mão no pulso) até ela ficar rente.
func _enxada(esqueleto: Skeleton3D, mao: Transform3D, ferramenta: Node3D, escala: float, pega: Vector3) -> Transform3D:
	var lamina := ferramenta.get_node("Lamina") as Node3D
	var ponta_local := lamina.transform * Vector3(0.0, FerramentasDoFazendeiro.FIO_DA_ENXADA, 0.0)
	var no_mundo := _no_punho(mao, RUMO_DA_LAMINA, escala, pega, Vector3.BACK)
	if no_do_chao == null:
		return no_mundo
	var chao := (esqueleto.global_transform.affine_inverse() * (no_do_chao.global_position + Vector3(0.0, FOLGA, 0.0))).y
	var tocou := false
	for _tentativa in 5:
		var ponta := no_mundo * ponta_local
		var falta := chao - ponta.y
		if falta <= 0.0005:
			break
		tocou = true
		var braco := ponta - mao.origin
		var horizontal := Vector2(braco.x, braco.z).length()
		var dir := braco.normalized()
		var eixo := dir.cross(Vector3.UP)
		if eixo.length_squared() < 0.000001:
			eixo = Vector3.BACK
		var angulo := minf(falta / maxf(horizontal, 0.05), 0.6)
		mao.basis = Basis(eixo.normalized(), angulo) * mao.basis
		esqueleto.set_bone_global_pose(_mao, mao)
		no_mundo = _no_punho(mao, RUMO_DA_LAMINA, escala, pega, Vector3.BACK)
	# Rente ao chão (ou erguida para não entrar) conta como toque.
	tocou = tocou or (no_mundo * ponta_local).y - chao < PERTO_DO_CHAO
	var agora := Time.get_ticks_msec() / 1000.0
	if tocou and not _tocando and agora - _ultimo_toque > INTERVALO_DO_TOQUE:
		_ultimo_toque = agora
		enxada_no_chao.emit.call_deferred()
	_tocando = tocou
	return no_mundo


## Fecha os dedos em volta do cabo, girando cada falange no eixo do lado da
## mão (x), na direção da palma.
func _fechar_a_mao(esqueleto: Skeleton3D) -> void:
	var lado := esqueleto.get_bone_global_pose(_mao).basis.x.normalized()
	for ossos: Array in _dedos:
		for i in ossos.size():
			_dobrar(esqueleto, int(ossos[i]), lado, deg_to_rad(float(DOBRA_DOS_DEDOS[i])))
	var mao := esqueleto.get_bone_global_pose(_mao)
	var eixo_do_polegar := (mao.basis.y + mao.basis.x * 0.3).normalized()
	for i in _polegar.size():
		_dobrar(esqueleto, int(_polegar[i]), eixo_do_polegar, deg_to_rad(float(DOBRA_DO_POLEGAR[i])))


func _dobrar(esqueleto: Skeleton3D, osso: int, eixo: Vector3, angulo: float) -> void:
	if osso < 0:
		return
	var pose := esqueleto.get_bone_global_pose(osso)
	pose.basis = Basis(eixo, angulo) * pose.basis
	esqueleto.set_bone_global_pose(osso, pose)
