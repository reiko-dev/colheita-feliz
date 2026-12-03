class_name Cenario
extends Node3D
## O que enfeita a volta do quintal: flores em massa, pedras, arbustos e
## árvores facetados. Tudo provisório (placeholder), feito de formas simples
## por código, no estilo do guia, até os modelos de verdade chegarem.
##
## Fica só fora do mapa (os terrenos do jogador e os que estão à venda), para
## nunca atrapalhar onde se planta. A posição de cada peça sai de uma semente
## fixa: o cenário é o mesmo toda vez que o jogo abre.
##
## São três MultiMesh (flores, peças facetadas e troncos): o cenário inteiro
## custa três chamadas de desenho.

const SHADER: Shader = preload("res://shaders/toon_instancia.gdshader")
const SEMENTE := 20261203

const CORES_DAS_FLORES: Array[Color] = [
	Color("f7d04a"), Color("ffffff"), Color("f08a9b"), Color("e0664c"), Color("b9a2f0"),
]
const CORES_DAS_PEDRAS: Array[Color] = [Color("a9a8a0"), Color("8f9296"), Color("c2bdb0")]
const CORES_DOS_ARBUSTOS: Array[Color] = [Color("3f8a24"), Color("58a030"), Color("2f7a2c")]
const CORES_DAS_COPAS: Array[Color] = [Color("4c9a2a"), Color("6bb035"), Color("3a8a2f")]
const COR_DO_TRONCO := Color("8a5a33")

## Largura, em metros, da faixa enfeitada em volta do mapa.
var largura_da_faixa := 13.0
## Distância mínima entre o mapa e a primeira peça.
var respiro := 1.2

var _gerador := RandomNumberGenerator.new()
var _mapa := Rect2()


## `mapa` é o retângulo, em metros (x e z), que cobre todos os terrenos.
func montar(mapa: Rect2) -> void:
	for filho in get_children():
		filho.queue_free()
	_mapa = mapa
	_gerador.seed = SEMENTE

	var flores: Array[Dictionary] = []
	# Flores em manchas: cada mancha tem uma cor que domina.
	for mancha in 44:
		var centro := _ponto_na_faixa()
		var cor: Color = CORES_DAS_FLORES[_gerador.randi() % CORES_DAS_FLORES.size()]
		for i in _gerador.randi_range(8, 16):
			var ponto := centro + Vector3(_gerador.randfn(0.0, 0.9), 0.0, _gerador.randfn(0.0, 0.9))
			if _dentro_do_respiro(ponto):
				continue
			var tom := cor if _gerador.randf() < 0.8 else CORES_DAS_FLORES[_gerador.randi() % CORES_DAS_FLORES.size()]
			var escala := _gerador.randf_range(0.7, 1.25)
			flores.append({"posicao": ponto + Vector3.UP * 0.16 * escala, "escala": Vector3.ONE * escala, "cor": tom, "giro": _gerador.randf() * TAU})

	var facetadas: Array[Dictionary] = []
	var troncos: Array[Dictionary] = []
	for i in 30:
		var escala := _gerador.randf_range(0.25, 0.7)
		facetadas.append({
			"posicao": _ponto_na_faixa() + Vector3.UP * escala * 0.22,
			"escala": Vector3(escala * _gerador.randf_range(0.9, 1.5), escala * 0.7, escala),
			"cor": CORES_DAS_PEDRAS[_gerador.randi() % CORES_DAS_PEDRAS.size()],
			"giro": _gerador.randf() * TAU,
		})
	for i in 34:
		var escala := _gerador.randf_range(0.7, 1.35)
		facetadas.append({
			"posicao": _ponto_na_faixa() + Vector3.UP * escala * 0.38,
			"escala": Vector3(escala * 1.15, escala * 0.9, escala * 1.15),
			"cor": CORES_DOS_ARBUSTOS[_gerador.randi() % CORES_DOS_ARBUSTOS.size()],
			"giro": _gerador.randf() * TAU,
		})
	# Árvores: tronco e três bolas de copa, da maior para a menor.
	for i in 9:
		var pe := _ponto_na_faixa(3.5)
		var porte := _gerador.randf_range(0.85, 1.3)
		var altura := 1.9 * porte
		troncos.append({"posicao": pe + Vector3.UP * altura * 0.5, "escala": Vector3(porte, altura, porte), "cor": COR_DO_TRONCO, "giro": 0.0})
		for bola in 3:
			var raio := (1.5 - bola * 0.33) * porte
			var desvio := Vector3(_gerador.randf_range(-0.35, 0.35), 0.0, _gerador.randf_range(-0.35, 0.35)) * porte * float(bola)
			facetadas.append({
				"posicao": pe + desvio + Vector3.UP * (altura + raio * 0.35 + bola * 0.75 * porte),
				"escala": Vector3(raio, raio * 0.85, raio),
				"cor": CORES_DAS_COPAS[(i + bola) % CORES_DAS_COPAS.size()],
				"giro": _gerador.randf() * TAU,
			})

	var flor := SphereMesh.new()
	flor.radius = 0.16
	flor.height = 0.22
	flor.radial_segments = 6
	flor.rings = 2
	_criar("Flores", flor, flores, 0.05, 0.22)

	var bola_facetada := SphereMesh.new()
	bola_facetada.radius = 0.5
	bola_facetada.height = 1.0
	bola_facetada.radial_segments = 7
	bola_facetada.rings = 3
	_criar("PedrasArbustosECopas", bola_facetada, facetadas, 0.0, 1.0)

	var tronco := CylinderMesh.new()
	tronco.top_radius = 0.16
	tronco.bottom_radius = 0.24
	tronco.height = 1.0
	tronco.radial_segments = 6
	tronco.rings = 1
	_criar("Troncos", tronco, troncos, 0.0, 1.0)


## Quantas peças o cenário tem, por tipo. Para os testes e o manifesto.
func contagem() -> Dictionary:
	var total := {}
	for filho in get_children():
		var no := filho as MultiMeshInstance3D
		if no != null and not no.is_queued_for_deletion():
			total[String(no.name)] = no.multimesh.instance_count
	return total


## Ponto sorteado na faixa em volta do mapa. `afastar` aumenta a distância
## mínima até o mapa (para as árvores não cobrirem a cerca).
func _ponto_na_faixa(afastar: float = 0.0) -> Vector3:
	var fora := _mapa.grow(respiro + afastar)
	var limite := _mapa.grow(respiro + largura_da_faixa)
	for tentativa in 40:
		var ponto := Vector2(
			_gerador.randf_range(limite.position.x, limite.end.x),
			_gerador.randf_range(limite.position.y, limite.end.y)
		)
		if not fora.has_point(ponto):
			return Vector3(ponto.x, 0.0, ponto.y)
	return Vector3(limite.position.x, 0.0, limite.position.y)


func _dentro_do_respiro(ponto: Vector3) -> bool:
	return _mapa.grow(respiro).has_point(Vector2(ponto.x, ponto.z))


func _criar(nome: String, malha: Mesh, pecas: Array[Dictionary], balanco: float, altura: float) -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = malha
	multimesh.instance_count = pecas.size()
	for i in pecas.size():
		var peca := pecas[i]
		var base := Basis(Vector3.UP, float(peca["giro"])).scaled_local(peca["escala"])
		multimesh.set_instance_transform(i, Transform3D(base, peca["posicao"]))
		multimesh.set_instance_color(i, peca["cor"])
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("balanco", balanco)
	material.set_shader_parameter("altura_da_peca", altura)
	var no := MultiMeshInstance3D.new()
	no.name = nome
	no.multimesh = multimesh
	no.material_override = material
	add_child(no)
