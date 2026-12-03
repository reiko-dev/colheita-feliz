class_name Celeiro
extends Node3D
## Construção do depósito: um celeiro pequeno que ocupa casas da área.
##
## É feito por código, com formas simples, até o modelo final chegar. A cada
## nível ganha um anexo: caixotes, um puxadinho, um silo e um cata-vento.
## A origem fica no centro do terreno ocupado, no chão.

const SHADER: Shader = preload("res://shaders/toon_cor.gdshader")
const COR_PAREDE := Color(0.80, 0.33, 0.27)
const COR_TELHADO := Color(0.42, 0.29, 0.24)
const COR_MADEIRA := Color(0.74, 0.55, 0.36)
const COR_CLARA := Color(0.97, 0.92, 0.80)
const COR_METAL := Color(0.66, 0.72, 0.76)
const COR_BASE := Color(0.60, 0.50, 0.40)

## Lados do terreno ocupado, em metros.
var _lado := Vector2(4.0, 4.0)
var _nivel := 1
var _corpo: Node3D
var _materiais: Dictionary = {}


func _init(lado_em_metros: Vector2 = Vector2(4.0, 4.0)) -> void:
	_lado = lado_em_metros
	_remontar()


func nivel() -> int:
	return _nivel


## Altura do telhado, para o toque e para o que aparece acima da construção.
func altura() -> float:
	return 2.9


func definir_nivel(novo: int) -> void:
	novo = maxi(1, novo)
	if novo == _nivel:
		return
	_nivel = novo
	_remontar()


## Pulinho de quando a construção muda de lugar ou sobe de nível.
func pular() -> void:
	scale = Vector3(1.12, 0.82, 1.12)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _remontar() -> void:
	if _corpo != null:
		remove_child(_corpo)
		_corpo.queue_free()
	_corpo = Node3D.new()
	_corpo.name = "Corpo"
	add_child(_corpo)

	var largura := _lado.x * 0.62
	var fundo := _lado.y * 0.56
	var parede := 1.5
	# Piso de tábuas, um pouco maior que o celeiro.
	_caixa(Vector3(_lado.x * 0.88, 0.08, _lado.y * 0.88), Vector3(0.0, 0.04, 0.0), COR_BASE)
	# Paredes e telhado de duas águas.
	_caixa(Vector3(largura, parede, fundo), Vector3(0.0, parede * 0.5 + 0.08, 0.0), COR_PAREDE)
	var telhado := PrismMesh.new()
	telhado.size = Vector3(largura + 0.36, 1.0, fundo + 0.3)
	_malha(telhado, Vector3(0.0, parede + 0.58, 0.0), COR_TELHADO)
	# Porta dupla e a travessa clara em cima dela, viradas para +z.
	_caixa(Vector3(0.9, 1.05, 0.06), Vector3(0.0, 0.6, fundo * 0.5 + 0.02), COR_MADEIRA)
	_caixa(Vector3(1.06, 0.1, 0.07), Vector3(0.0, 1.17, fundo * 0.5 + 0.025), COR_CLARA)
	_caixa(Vector3(0.06, 1.05, 0.07), Vector3(0.0, 0.6, fundo * 0.5 + 0.03), COR_CLARA)
	# Janelinha do sótão.
	_caixa(Vector3(0.38, 0.34, 0.06), Vector3(0.0, parede + 0.36, fundo * 0.5 + 0.02), COR_CLARA)

	if _nivel >= 2:
		# Caixotes ao lado da porta.
		_caixa(Vector3(0.5, 0.5, 0.5), Vector3(largura * 0.5 - 0.2, 0.33, fundo * 0.5 + 0.42), COR_MADEIRA)
		_caixa(Vector3(0.42, 0.42, 0.42), Vector3(largura * 0.5 - 0.72, 0.29, fundo * 0.5 + 0.38), COR_MADEIRA)
		_caixa(Vector3(0.4, 0.4, 0.4), Vector3(largura * 0.5 - 0.3, 0.78, fundo * 0.5 + 0.42), COR_CLARA)
	if _nivel >= 3:
		# Puxadinho de um lado.
		var x := -(largura * 0.5 + 0.42)
		_caixa(Vector3(0.84, 1.0, fundo * 0.8), Vector3(x, 0.58, 0.0), COR_PAREDE)
		var cobertura := _caixa(Vector3(1.0, 0.1, fundo * 0.8 + 0.24), Vector3(x - 0.02, 1.16, 0.0), COR_TELHADO)
		cobertura.rotation.z = deg_to_rad(14.0)
	if _nivel >= 4:
		# Silo do outro lado.
		var silo := CylinderMesh.new()
		silo.top_radius = 0.48
		silo.bottom_radius = 0.48
		silo.height = 2.2
		silo.radial_segments = 10
		silo.rings = 1
		var x := largura * 0.5 + 0.5
		_malha(silo, Vector3(x, 1.18, -fundo * 0.12), COR_METAL)
		var tampa := CylinderMesh.new()
		tampa.top_radius = 0.0
		tampa.bottom_radius = 0.56
		tampa.height = 0.5
		tampa.radial_segments = 10
		tampa.rings = 1
		_malha(tampa, Vector3(x, 2.53, -fundo * 0.12), COR_TELHADO)
	if _nivel >= 5:
		# Cata-vento no telhado.
		_caixa(Vector3(0.05, 0.6, 0.05), Vector3(0.0, parede + 1.36, 0.0), COR_MADEIRA)
		_caixa(Vector3(0.5, 0.16, 0.04), Vector3(0.1, parede + 1.62, 0.0), COR_CLARA)


func _caixa(tamanho: Vector3, posicao: Vector3, cor: Color) -> MeshInstance3D:
	var malha := BoxMesh.new()
	malha.size = tamanho
	return _malha(malha, posicao, cor)


func _malha(malha: Mesh, posicao: Vector3, cor: Color) -> MeshInstance3D:
	var no := MeshInstance3D.new()
	no.mesh = malha
	no.position = posicao
	no.material_override = _material(cor)
	_corpo.add_child(no)
	return no


func _material(cor: Color) -> ShaderMaterial:
	if not _materiais.has(cor):
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter("cor", cor)
		_materiais[cor] = material
	return _materiais[cor]
