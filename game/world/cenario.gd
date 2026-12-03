class_name Cenario
extends Node3D
## O que enfeita a volta do quintal: manchas de flores, pedras, arbustos,
## árvores, pinheiros e tocos. São os modelos do Tripo (assets/models/cenario),
## com a mesma luz em duas faixas do resto do jogo.
##
## Fica só fora do mapa (os terrenos do jogador e os que estão à venda), para
## nunca atrapalhar onde se planta. A posição de cada peça sai de uma semente
## fixa: o cenário é o mesmo toda vez que o jogo abre.
##
## Cada modelo é um MultiMesh: o cenário inteiro custa seis chamadas de desenho.

const SEMENTE := 20261203
const PASTA := "res://assets/models/cenario/"

## Tom de cada peça: a textura do modelo vezes um cinza perto do branco, para
## as peças iguais não parecerem carimbadas.
const VARIACAO_DE_TOM := 0.12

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

	# Flores em manchas: cada modelo já é um canteiro de flores.
	var flores: Array[Dictionary] = []
	for mancha in 30:
		var ponto := _ponto_na_faixa()
		flores.append(_peca(ponto, _gerador.randf_range(0.4, 0.6)))

	var pedras: Array[Dictionary] = []
	for i in 18:
		pedras.append(_peca(_ponto_na_faixa(), _gerador.randf_range(0.35, 0.75)))

	var arbustos: Array[Dictionary] = []
	for i in 26:
		arbustos.append(_peca(_ponto_na_faixa(), _gerador.randf_range(0.6, 1.1)))

	# Árvores e pinheiros mais longe, para não cobrirem a cerca.
	var arvores: Array[Dictionary] = []
	for i in 7:
		arvores.append(_peca(_ponto_na_faixa(3.5), _gerador.randf_range(2.8, 3.8)))
	var pinheiros: Array[Dictionary] = []
	for i in 4:
		pinheiros.append(_peca(_ponto_na_faixa(3.5), _gerador.randf_range(3.0, 4.0)))

	var tocos: Array[Dictionary] = []
	for i in 5:
		tocos.append(_peca(_ponto_na_faixa(1.0), _gerador.randf_range(0.45, 0.65)))

	_criar("Flores", "flores", flores, 0.04)
	_criar("Pedras", "pedra", pedras, 0.0)
	_criar("Arbustos", "arbusto", arbustos, 0.03)
	_criar("Arvores", "arvore", arvores, 0.04)
	_criar("Pinheiros", "pinheiro", pinheiros, 0.03)
	_criar("Tocos", "toco", tocos, 0.0)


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


## Peça de `altura` metros em `ponto`, com giro e tom sorteados.
func _peca(ponto: Vector3, altura: float) -> Dictionary:
	var tom := 1.0 + _gerador.randf_range(-VARIACAO_DE_TOM, VARIACAO_DE_TOM * 0.5)
	return {"posicao": ponto, "altura": altura, "giro": _gerador.randf() * TAU, "cor": Color(tom, tom, tom)}


func _criar(nome: String, modelo: String, pecas: Array[Dictionary], balanco: float) -> void:
	var dados := ModeloGlb.carregar(PASTA + modelo + ".glb")
	var ajuste: Transform3D = dados["transformacao"]
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = dados["malha"]
	multimesh.instance_count = pecas.size()
	for i in pecas.size():
		var peca := pecas[i]
		var base := Basis(Vector3.UP, float(peca["giro"])).scaled(Vector3.ONE * float(peca["altura"]))
		multimesh.set_instance_transform(i, Transform3D(base, peca["posicao"]) * ajuste)
		multimesh.set_instance_color(i, peca["cor"])
	var material := ModeloGlb.material(dados["textura"])
	material.set_shader_parameter("usar_cor_da_instancia", true)
	material.set_shader_parameter("balanco", balanco)
	# O balanço é medido na malha original, antes do ajuste.
	var caixa: AABB = (dados["malha"] as Mesh).get_aabb()
	material.set_shader_parameter("base_da_peca", caixa.position.y)
	material.set_shader_parameter("altura_da_peca", caixa.size.y)
	var no := MultiMeshInstance3D.new()
	no.name = nome
	no.multimesh = multimesh
	no.material_override = material
	add_child(no)
