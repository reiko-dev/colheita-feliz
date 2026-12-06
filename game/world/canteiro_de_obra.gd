class_name CanteiroDeObra
extends Node3D
## O que aparece no terreno enquanto um prédio está em obra.
##
## Cada tipo de prédio tem a sua sequência, montada com caixas e cilindros
## (não há modelo 3D das fases). `etapa` é a etapa que está recebendo
## material: na 0 só há o terreno demarcado; em cada etapa seguinte aparece o
## que a anterior construiu. Pronto, o prédio usa o modelo dele.
##
## A origem fica no centro das casas ocupadas, no chão.

const SHADER: Shader = preload("res://shaders/toon_cor.gdshader")
const COR_MADEIRA := Color(0.76, 0.56, 0.34)
const COR_MADEIRA_ESCURA := Color(0.55, 0.38, 0.22)
const COR_CORDA := Color(0.93, 0.85, 0.62)
const COR_TERRA := Color(0.52, 0.36, 0.22)
const COR_TERRA_CLARA := Color(0.66, 0.48, 0.30)
const COR_BURACO := Color(0.16, 0.11, 0.08)
const COR_PEDRA := Color(0.62, 0.61, 0.58)
const COR_PEDRA_ESCURA := Color(0.47, 0.46, 0.44)
const COR_TELA := Color(0.80, 0.84, 0.86)
const COR_FITA := Color(0.95, 0.66, 0.15)

## Altura do que foi montado, para o toque e para o selo acertarem.
var altura := 0.6

static var _materiais: Dictionary = {}


## `lado` é o tamanho, em metros, das casas ocupadas com o prédio sem giro.
## `altura_final` é a altura do prédio pronto.
func _init(tipo: String = "", etapa: int = 0, lado: Vector2 = Vector2(2.0, 2.0), altura_final: float = 1.5) -> void:
	name = "Canteiro"
	var area := lado * 0.86
	_chao(area)
	match tipo:
		"banca":
			_banca(etapa, area, altura_final)
		"poco":
			_poco(etapa, area, altura_final)
		"galinheiro":
			_galinheiro(etapa, area, altura_final)
		_:
			_generico(etapa, area, altura_final)
	_pilha_de_tabuas(area)


# --- Sequências ---

## Banca: demarcada; armação de madeira; armação com balcão.
func _banca(etapa: int, area: Vector2, final: float) -> void:
	if etapa <= 0:
		_demarcacao(area)
		return
	var alto := final * 0.92
	var meio := area * 0.5 - Vector2(0.14, 0.14)
	for x: float in [-meio.x, meio.x]:
		for z: float in [-meio.y, meio.y]:
			_caixa(Vector3(0.14, alto, 0.14), Vector3(x, alto * 0.5, z), COR_MADEIRA)
	for z: float in [-meio.y, meio.y]:
		_caixa(Vector3(area.x - 0.1, 0.1, 0.1), Vector3(0.0, alto, z), COR_MADEIRA_ESCURA)
	for x: float in [-meio.x, meio.x]:
		_caixa(Vector3(0.1, 0.1, area.y - 0.1), Vector3(x, alto, 0.0), COR_MADEIRA_ESCURA)
	altura = alto
	if etapa >= 2:
		# Balcão na frente, com tampo e prateleira.
		_caixa(Vector3(area.x - 0.3, 0.62, 0.34), Vector3(0.0, 0.31, meio.y - 0.12), COR_MADEIRA)
		_caixa(Vector3(area.x - 0.12, 0.08, 0.5), Vector3(0.0, 0.66, meio.y - 0.12), COR_MADEIRA_ESCURA)
		_caixa(Vector3(area.x - 0.4, 0.06, 0.3), Vector3(0.0, 0.9, -meio.y + 0.1), COR_MADEIRA_ESCURA)


## Poço: demarcado; buraco escavado com escoras; parede de pedra.
func _poco(etapa: int, area: Vector2, final: float) -> void:
	var raio := minf(area.x, area.y) * 0.33
	if etapa <= 0:
		_demarcacao(area)
		return
	if etapa == 1:
		_cilindro(raio, 0.05, Vector3(0.0, 0.05, 0.0), COR_BURACO)
		# Terra tirada do buraco e as escoras de madeira.
		_cilindro(raio * 0.62, 0.34, Vector3(-area.x * 0.36, 0.17, -area.y * 0.3), COR_TERRA_CLARA, raio * 0.2)
		_cilindro(raio * 0.45, 0.24, Vector3(area.x * 0.36, 0.12, -area.y * 0.34), COR_TERRA_CLARA, raio * 0.15)
		for i in 4:
			var angulo := PI * 0.5 * i + PI * 0.25
			_caixa(Vector3(0.1, 0.34, raio * 1.1), Vector3(cos(angulo) * raio, 0.17, sin(angulo) * raio), COR_MADEIRA, -angulo + PI * 0.5)
		# A pá fincada na terra.
		_caixa(Vector3(0.05, 0.7, 0.05), Vector3(-area.x * 0.36, 0.55, -area.y * 0.3), COR_MADEIRA_ESCURA)
		altura = 0.7
		return
	# Anel de pedra, com a boca escura.
	var parede := final * 0.36
	var pedras := 10
	for i in pedras:
		var angulo := TAU * i / pedras
		var cor := COR_PEDRA if i % 2 == 0 else COR_PEDRA_ESCURA
		_caixa(Vector3(raio * 0.68, parede, raio * 0.42), Vector3(cos(angulo) * raio, parede * 0.5, sin(angulo) * raio), cor, -angulo + PI * 0.5)
	_cilindro(raio * 0.86, 0.05, Vector3(0.0, parede * 0.72, 0.0), COR_BURACO)
	altura = parede + 0.2


## Galinheiro: demarcado; estrutura de madeira; estrutura com tela.
func _galinheiro(etapa: int, area: Vector2, final: float) -> void:
	if etapa <= 0:
		_demarcacao(area)
		return
	var alto := final * 0.62
	var meio := area * 0.5 - Vector2(0.2, 0.2)
	for x: float in [-meio.x, 0.0, meio.x]:
		for z: float in [-meio.y, meio.y]:
			_caixa(Vector3(0.13, alto, 0.13), Vector3(x, alto * 0.5, z), COR_MADEIRA)
	for z: float in [-meio.y, meio.y]:
		_caixa(Vector3(meio.x * 2.0 + 0.13, 0.1, 0.1), Vector3(0.0, alto, z), COR_MADEIRA_ESCURA)
		_caixa(Vector3(meio.x * 2.0 + 0.13, 0.08, 0.08), Vector3(0.0, 0.12, z), COR_MADEIRA_ESCURA)
	for x: float in [-meio.x, 0.0, meio.x]:
		_caixa(Vector3(0.1, 0.1, meio.y * 2.0 + 0.13), Vector3(x, alto, 0.0), COR_MADEIRA_ESCURA)
	altura = alto
	if etapa >= 2:
		# Tela nos quatro lados.
		for z: float in [-meio.y, meio.y]:
			_tela(Vector3(meio.x * 2.0, alto - 0.2, 0.03), Vector3(0.0, alto * 0.5, z))
		for x: float in [-meio.x, meio.x]:
			_tela(Vector3(0.03, alto - 0.2, meio.y * 2.0), Vector3(x, alto * 0.5, 0.0))


## Prédio sem sequência própria: demarcado e, depois, uma armação que sobe.
func _generico(etapa: int, area: Vector2, final: float) -> void:
	if etapa <= 0:
		_demarcacao(area)
		return
	var alto := final * minf(1.0, 0.35 * etapa + 0.2)
	var meio := area * 0.5 - Vector2(0.14, 0.14)
	for x: float in [-meio.x, meio.x]:
		for z: float in [-meio.y, meio.y]:
			_caixa(Vector3(0.14, alto, 0.14), Vector3(x, alto * 0.5, z), COR_MADEIRA)
	altura = alto


# --- Peças ---

## Terra remexida debaixo da obra.
func _chao(area: Vector2) -> void:
	_caixa(Vector3(area.x, 0.04, area.y), Vector3(0.0, 0.02, 0.0), COR_TERRA)


## Quatro estacas com corda em volta e uma fita em cada lado.
func _demarcacao(area: Vector2) -> void:
	var meio := area * 0.5 - Vector2(0.1, 0.1)
	for x: float in [-meio.x, meio.x]:
		for z: float in [-meio.y, meio.y]:
			_caixa(Vector3(0.1, 0.55, 0.1), Vector3(x, 0.275, z), COR_MADEIRA)
	for z: float in [-meio.y, meio.y]:
		_caixa(Vector3(meio.x * 2.0, 0.035, 0.035), Vector3(0.0, 0.44, z), COR_CORDA)
		_caixa(Vector3(0.16, 0.12, 0.02), Vector3(0.0, 0.38, z), COR_FITA)
	for x: float in [-meio.x, meio.x]:
		_caixa(Vector3(0.035, 0.035, meio.y * 2.0), Vector3(x, 0.44, 0.0), COR_CORDA)
		_caixa(Vector3(0.02, 0.12, 0.16), Vector3(x, 0.38, 0.0), COR_FITA)
	altura = 0.6


## Tábuas empilhadas num canto: em qualquer etapa, é isso que diz "obra".
func _pilha_de_tabuas(area: Vector2) -> void:
	var base := Vector3(area.x * 0.5 - 0.42, 0.0, -area.y * 0.5 + 0.2)
	for i in 3:
		_caixa(Vector3(0.62, 0.05, 0.14), base + Vector3(0.0, 0.07 + i * 0.055, 0.0), COR_MADEIRA if i % 2 == 0 else COR_MADEIRA_ESCURA, 0.12 * (i - 1))


func _caixa(tamanho: Vector3, posicao: Vector3, cor: Color, giro: float = 0.0) -> MeshInstance3D:
	var malha := BoxMesh.new()
	malha.size = tamanho
	return _peca(malha, posicao, cor, giro)


## `topo` < 0 usa o mesmo raio em cima e embaixo.
func _cilindro(raio: float, alto: float, posicao: Vector3, cor: Color, topo: float = -1.0) -> MeshInstance3D:
	var malha := CylinderMesh.new()
	malha.bottom_radius = raio
	malha.top_radius = raio if topo < 0.0 else topo
	malha.height = alto
	malha.radial_segments = 12
	malha.rings = 1
	return _peca(malha, posicao, cor, 0.0)


func _tela(tamanho: Vector3, posicao: Vector3) -> void:
	var malha := BoxMesh.new()
	malha.size = tamanho
	var no := MeshInstance3D.new()
	no.mesh = malha
	no.position = posicao
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _materiais.has("tela"):
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(COR_TELA, 0.42)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_materiais["tela"] = material
	no.material_override = _materiais["tela"]
	add_child(no)


func _peca(malha: Mesh, posicao: Vector3, cor: Color, giro: float) -> MeshInstance3D:
	var no := MeshInstance3D.new()
	no.mesh = malha
	no.position = posicao
	no.rotation.y = giro
	no.material_override = _material(cor)
	add_child(no)
	return no


static func _material(cor: Color) -> ShaderMaterial:
	var chave := cor.to_html()
	if not _materiais.has(chave):
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter("cor", cor)
		_materiais[chave] = material
	return _materiais[chave]
