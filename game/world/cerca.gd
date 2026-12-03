class_name Cerca
extends Node3D
## Cerca baixa que acompanha o contorno da área do jogador.
##
## Recebe as casas da área e desenha um poste em cada quina da grade que fica
## na borda e duas tábuas em cada lado de casa que dá para fora. Quando a área
## muda (um terreno novo), basta chamar `montar` de novo.
##
## Postes e tábuas são dois MultiMesh: a cerca inteira custa duas chamadas de
## desenho, seja qual for o tamanho.

const SHADER: Shader = preload("res://shaders/toon_cor.gdshader")
const COR_MADEIRA := Color(0.74, 0.55, 0.36)
const ALTURA_DO_POSTE := 0.62
const ALTURAS_DAS_TABUAS: Array[float] = [0.26, 0.48]

var _postes: MultiMeshInstance3D
var _tabuas: MultiMeshInstance3D


func _init() -> void:
	var madeira := ShaderMaterial.new()
	madeira.shader = SHADER
	madeira.set_shader_parameter("cor", COR_MADEIRA)

	var malha_do_poste := BoxMesh.new()
	malha_do_poste.size = Vector3(0.14, ALTURA_DO_POSTE, 0.14)
	_postes = _criar_multimesh("Postes", malha_do_poste, madeira)

	var malha_da_tabua := BoxMesh.new()
	malha_da_tabua.size = Vector3(1.0, 0.09, 0.05)
	_tabuas = _criar_multimesh("Tabuas", malha_da_tabua, madeira)


## `retangulos` são os terrenos do jogador, em casas. `tamanho` é o lado da
## casa em metros e `folga` a distância da cerca até a borda da área.
func montar(retangulos: Array[Rect2i], tamanho: float, folga: float) -> void:
	var lados := contorno(retangulos)
	# Cada quina da borda vira um poste, afastado para fora.
	var posicoes := {}
	for lado: Array in lados:
		for quina: Vector2i in lado:
			if not posicoes.has(quina):
				posicoes[quina] = _posicao_da_quina(quina, retangulos, tamanho, folga)

	_postes.multimesh.instance_count = posicoes.size()
	var i := 0
	for quina: Vector2i in posicoes:
		var base: Vector3 = posicoes[quina]
		_postes.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, base + Vector3.UP * ALTURA_DO_POSTE * 0.5))
		i += 1

	_tabuas.multimesh.instance_count = lados.size() * ALTURAS_DAS_TABUAS.size()
	i = 0
	for lado: Array in lados:
		var inicio: Vector3 = posicoes[lado[0]]
		var fim: Vector3 = posicoes[lado[1]]
		var comprimento := inicio.distance_to(fim)
		var giro := atan2(-(fim.z - inicio.z), fim.x - inicio.x)
		var base := Basis(Vector3.UP, giro).scaled_local(Vector3(comprimento, 1.0, 1.0))
		for altura in ALTURAS_DAS_TABUAS:
			_tabuas.multimesh.set_instance_transform(i, Transform3D(base, (inicio + fim) * 0.5 + Vector3.UP * altura))
			i += 1


## Lados de casa que ficam na borda da área: cada um é um par de quinas da
## grade ([Vector2i, Vector2i]). Função pura, usada também nos testes.
static func contorno(retangulos: Array[Rect2i]) -> Array[Array]:
	var lados: Array[Array] = []
	var vistas := {}
	for retangulo in retangulos:
		for x in range(retangulo.position.x, retangulo.end.x):
			for y in range(retangulo.position.y, retangulo.end.y):
				var casa := Vector2i(x, y)
				if vistas.has(casa):
					continue
				vistas[casa] = true
				if not _na_area(casa + Vector2i.UP, retangulos):
					lados.append([Vector2i(x, y), Vector2i(x + 1, y)])
				if not _na_area(casa + Vector2i.DOWN, retangulos):
					lados.append([Vector2i(x, y + 1), Vector2i(x + 1, y + 1)])
				if not _na_area(casa + Vector2i.LEFT, retangulos):
					lados.append([Vector2i(x, y), Vector2i(x, y + 1)])
				if not _na_area(casa + Vector2i.RIGHT, retangulos):
					lados.append([Vector2i(x + 1, y), Vector2i(x + 1, y + 1)])
	return lados


static func _na_area(casa: Vector2i, retangulos: Array[Rect2i]) -> bool:
	for retangulo in retangulos:
		if retangulo.has_point(casa):
			return true
	return false


## A quina vai para fora da área: afasta-se das casas da área que a tocam.
func _posicao_da_quina(quina: Vector2i, retangulos: Array[Rect2i], tamanho: float, folga: float) -> Vector3:
	var soma := Vector2.ZERO
	for desvio: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
		if _na_area(quina + desvio, retangulos):
			soma += Vector2(desvio) * 2.0 + Vector2.ONE
	var para_fora := Vector2(-signf(soma.x), -signf(soma.y)) * folga
	return Vector3(quina.x * tamanho + para_fora.x, 0.0, quina.y * tamanho + para_fora.y)


func _criar_multimesh(nome: String, malha: Mesh, material: Material) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = malha
	var no := MultiMeshInstance3D.new()
	no.name = nome
	no.multimesh = multimesh
	no.material_override = material
	add_child(no)
	return no
