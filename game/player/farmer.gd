class_name Farmer
extends Node3D
## Personagem provisório: cápsula, cabeça e chapéu, sem esqueleto e sem modelo
## externo. Anda em linha reta até um ponto e avisa quando chega, ou segue a
## direção que o teclado manda. O balanço ao andar e ao trabalhar é feito por
## código.

signal chegou

const SHADER: Shader = preload("res://shaders/toon_cor.gdshader")
const ALTURA_DA_CABECA := 1.72

## Metros por segundo.
var velocidade := 3.0
## Ligado enquanto ele executa uma ação parado.
var trabalhando := false
## Direção no chão pedida pelo teclado. Vale só enquanto ele não está indo a
## um ponto nem trabalhando. Zero deixa ele parado.
var direcao_manual := Vector3.ZERO
## Retângulo no chão (x e z) de onde ele não sai.
var limite_minimo := Vector2(-INF, -INF)
var limite_maximo := Vector2(INF, INF)

var _destino := Vector3.ZERO
var _andando := false
var _tempo := 0.0
var _corpo: Node3D


func _init() -> void:
	_corpo = Node3D.new()
	_corpo.name = "Corpo"
	add_child(_corpo)

	var tronco := CapsuleMesh.new()
	tronco.radius = 0.27
	tronco.height = 0.95
	_adicionar(tronco, Vector3(0.0, 0.50, 0.0), Color(0.26, 0.47, 0.78))

	var cabeca := SphereMesh.new()
	cabeca.radius = 0.25
	cabeca.height = 0.50
	_adicionar(cabeca, Vector3(0.0, 1.18, 0.0), Color(0.97, 0.79, 0.63))

	var olho := SphereMesh.new()
	olho.radius = 0.035
	olho.height = 0.07
	_adicionar(olho, Vector3(-0.09, 1.22, 0.225), Color(0.16, 0.11, 0.09))
	_adicionar(olho, Vector3(0.09, 1.22, 0.225), Color(0.16, 0.11, 0.09))

	var aba := CylinderMesh.new()
	aba.top_radius = 0.43
	aba.bottom_radius = 0.43
	aba.height = 0.04
	_adicionar(aba, Vector3(0.0, 1.38, 0.0), Color(0.94, 0.78, 0.42))

	var copa := CylinderMesh.new()
	copa.top_radius = 0.19
	copa.bottom_radius = 0.24
	copa.height = 0.17
	_adicionar(copa, Vector3(0.0, 1.47, 0.0), Color(0.94, 0.78, 0.42))


func _process(delta: float) -> void:
	_tempo += delta
	var em_movimento := _andando
	if _andando:
		var falta := _destino - position
		falta.y = 0.0
		var distancia := falta.length()
		var passo := velocidade * delta
		if distancia <= passo:
			position = Vector3(_destino.x, 0.0, _destino.z)
			_andando = false
			chegou.emit()
		else:
			var direcao := falta / distancia
			position += direcao * passo
			var alvo := atan2(direcao.x, direcao.z)
			rotation.y = lerp_angle(rotation.y, alvo, minf(1.0, delta * 12.0))
	elif not trabalhando and direcao_manual.length_squared() > 0.0001:
		var rumo := Vector3(direcao_manual.x, 0.0, direcao_manual.z).normalized()
		position += rumo * velocidade * delta
		position.x = clampf(position.x, limite_minimo.x, limite_maximo.x)
		position.z = clampf(position.z, limite_minimo.y, limite_maximo.y)
		rotation.y = lerp_angle(rotation.y, atan2(rumo.x, rumo.z), minf(1.0, delta * 12.0))
		em_movimento = true

	# Balanço do corpo: saltinhos ao andar, amassa e estica ao trabalhar.
	var salto := 0.0
	var inclinacao := 0.0
	var escala := Vector3.ONE
	if em_movimento:
		salto = absf(sin(_tempo * 11.0)) * 0.07
		inclinacao = sin(_tempo * 11.0) * 0.06
	elif trabalhando:
		var onda := sin(_tempo * 9.0)
		escala = Vector3(1.0 + onda * 0.04, 1.0 - onda * 0.06, 1.0 + onda * 0.04)
	_corpo.position.y = salto
	_corpo.rotation.z = inclinacao
	_corpo.scale = escala


## Anda em linha reta até `ponto`. Emite `chegou` no fim.
func ir_para(ponto: Vector3) -> void:
	_destino = Vector3(
		clampf(ponto.x, limite_minimo.x, limite_maximo.x),
		0.0,
		clampf(ponto.z, limite_minimo.y, limite_maximo.y)
	)
	_andando = true


func parar() -> void:
	_andando = false
	trabalhando = false


func esta_andando() -> bool:
	return _andando


## Vira o rosto para `ponto`, sem andar.
func olhar_para(ponto: Vector3) -> void:
	var direcao := ponto - position
	direcao.y = 0.0
	if direcao.length_squared() > 0.0001:
		rotation.y = atan2(direcao.x, direcao.z)


func _adicionar(malha: Mesh, posicao: Vector3, cor: Color) -> void:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("cor", cor)
	var peca := MeshInstance3D.new()
	peca.mesh = malha
	peca.position = posicao
	peca.material_override = material
	_corpo.add_child(peca)
