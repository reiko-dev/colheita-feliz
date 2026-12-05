class_name FerramentasDoFazendeiro
extends RefCounted
## As ferramentas que o fazendeiro segura, feitas por código no Godot: enxada,
## foice, saquinho de sementes e regador.
##
## Cada ferramenta é um Node3D com a pega na origem, pendurada para -y (a
## mão segura em y = 0 e o resto da ferramenta sai para baixo). Medidas em
## metros. As peças usam o mesmo shader de duas faixas de luz do resto do
## jogo (shaders/toon_cor.gdshader), com faces chapadas para o visual low-poly.

const SHADER_COR: Shader = preload("res://shaders/toon_cor.gdshader")

const MADEIRA := Color(0.71, 0.48, 0.28)
const MADEIRA_ESCURA := Color(0.47, 0.30, 0.18)
const CORDA := Color(0.86, 0.74, 0.52)
const FERRO := Color(0.52, 0.56, 0.62)
const FIO := Color(0.88, 0.92, 0.95)
const LATAO := Color(0.86, 0.66, 0.30)
const JUTA := Color(0.83, 0.68, 0.46)
const JUTA_ESCURA := Color(0.64, 0.49, 0.30)
const SEMENTE := Color(0.96, 0.83, 0.43)
const REGADOR := Color(0.36, 0.67, 0.62)
const REGADOR_CLARO := Color(0.55, 0.82, 0.76)

## Onde fica o fio na lâmina da enxada (eixo y do nó "Lamina").
const FIO_DA_ENXADA := 0.2

static var _materiais: Dictionary = {}


## Ferramenta pronta pelo nome: "enxada", "foice", "semente" ou "regador".
static func criar(nome: String) -> Node3D:
	match nome:
		"enxada":
			return enxada()
		"foice":
			return foice()
		"semente":
			return saquinho()
		"regador":
			return regador()
	return Node3D.new()


## Enxada: cabo comprido afinando, duas voltas de corda na pega, virola de
## ferro e a lâmina em trapézio. A lâmina sai da ponta do cabo para +z, quase
## em ângulo reto e um pouco voltada para a pega, como numa enxada de verdade,
## com o fio mais claro na ponta de fora. Quem decide para onde ela fica
## virada na mão é `EnxadaNaMao`.
static func enxada() -> Node3D:
	var raiz := Node3D.new()
	raiz.name = "Enxada"
	# Enxada de cabo curto (sacho), de trabalhar agachado.
	_peca(raiz, _cilindro(0.032, 0.038, 0.62, 7), Vector3(0.0, -0.19, 0.0), MADEIRA)
	_peca(raiz, _cilindro(0.034, 0.034, 0.03, 7), Vector3(0.0, 0.12, 0.0), MADEIRA_ESCURA)
	for y: float in [0.02, -0.08]:
		_peca(raiz, _cilindro(0.042, 0.042, 0.04, 8), Vector3(0.0, y, 0.0), CORDA)
	# Virola: o anel de ferro onde a lâmina encaixa no cabo.
	_peca(raiz, _cilindro(0.048, 0.043, 0.08, 8), Vector3(0.0, -0.5, 0.0), FERRO)
	# A lâmina: o eixo y dela é a direção em que ela sai do cabo (75 graus em
	# relação ao cabo, para +z) e o fio fica em y = 0,2.
	var lamina := Node3D.new()
	lamina.name = "Lamina"
	lamina.position = Vector3(0.0, -0.53, 0.0)
	lamina.rotation.x = deg_to_rad(75.0)
	raiz.add_child(lamina)
	_peca(lamina, _caixa(Vector3(0.065, 0.06, 0.055)), Vector3.ZERO, FERRO)
	var contorno := PackedVector2Array([
		Vector2(-0.07, 0.0), Vector2(0.07, 0.0), Vector2(0.13, 0.18), Vector2(-0.13, 0.18),
	])
	_peca(lamina, _placa(contorno, 0.028), Vector3.ZERO, FERRO)
	var fio := PackedVector2Array([
		Vector2(-0.132, 0.16), Vector2(0.132, 0.16), Vector2(0.138, 0.2), Vector2(-0.138, 0.2),
	])
	_peca(lamina, _placa(fio, 0.02), Vector3.ZERO, FIO)
	return raiz


## Foice: punho de madeira com anel de latão e a lâmina em meia-lua, larga
## perto do cabo e fina na ponta, com o fio claro por dentro da curva.
static func foice() -> Node3D:
	var raiz := Node3D.new()
	raiz.name = "Foice"
	_peca(raiz, _cilindro(0.024, 0.028, 0.3, 7), Vector3(0.0, -0.1, 0.0), MADEIRA)
	_peca(raiz, _cilindro(0.03, 0.03, 0.03, 8), Vector3(0.0, 0.05, 0.0), MADEIRA_ESCURA)
	_peca(raiz, _cilindro(0.031, 0.031, 0.035, 8), Vector3(0.0, -0.26, 0.0), LATAO)
	var lamina := Node3D.new()
	lamina.name = "Lamina"
	# A lâmina começa centrada no cabo (a meia-lua nasce com a beira de fora
	# no eixo, por isso o recuo de meia largura) e segue reta para baixo.
	lamina.position = Vector3(-0.03, -0.275, 0.0)
	raiz.add_child(lamina)
	_peca(lamina, _meia_lua(0.21, 0.065, 0.006, 0.014), Vector3.ZERO, FERRO)
	_peca(lamina, _meia_lua(0.21, 0.065, 0.006, 0.009, 0.016), Vector3.ZERO, FIO)
	return raiz


## Saquinho de juta com a boca amarrada e sementes aparecendo em cima.
static func saquinho() -> Node3D:
	var raiz := Node3D.new()
	raiz.name = "Semente"
	var corpo := SphereMesh.new()
	corpo.radius = 0.075
	corpo.height = 0.15
	corpo.radial_segments = 9
	corpo.rings = 5
	var saco := _peca(raiz, corpo, Vector3(0.0, -0.1, 0.0), JUTA)
	saco.scale = Vector3(1.0, 1.15, 0.9)
	_peca(raiz, _cilindro(0.036, 0.05, 0.05, 8), Vector3(0.0, -0.005, 0.0), JUTA)
	_peca(raiz, _cilindro(0.04, 0.04, 0.018, 8), Vector3(0.0, -0.025, 0.0), JUTA_ESCURA)
	var grao := SphereMesh.new()
	grao.radius = 0.016
	grao.height = 0.026
	grao.radial_segments = 6
	grao.rings = 3
	for i in 4:
		var angulo := TAU * i / 4.0
		_peca(raiz, grao, Vector3(cos(angulo) * 0.018, 0.024, sin(angulo) * 0.018), SEMENTE)
	return raiz


## Regador: corpo cilíndrico, alça em cima, bico comprido com o crivo na ponta.
## O bico aponta para +z.
static func regador() -> Node3D:
	var raiz := Node3D.new()
	raiz.name = "Regador"
	var corpo := Node3D.new()
	corpo.position = Vector3(0.0, -0.13, 0.0)
	raiz.add_child(corpo)
	_peca(corpo, _cilindro(0.075, 0.085, 0.15, 10), Vector3.ZERO, REGADOR)
	# O aro de baixo desce um pouco além do fundo: fundos no mesmo plano piscam.
	_peca(corpo, _cilindro(0.088, 0.088, 0.02, 10), Vector3(0.0, -0.068, 0.0), REGADOR_CLARO)
	_peca(corpo, _cilindro(0.06, 0.075, 0.025, 10), Vector3(0.0, 0.085, 0.0), REGADOR_CLARO)
	# Alça: três pedaços em arco por cima.
	for i in 3:
		var angulo := deg_to_rad(-50.0 + 50.0 * i)
		var pedaco := _peca(corpo, _caixa(Vector3(0.022, 0.06, 0.02)), Vector3(0.0, 0.1 + cos(angulo) * 0.03, sin(angulo) * 0.05), REGADOR_CLARO)
		pedaco.rotation.x = angulo + PI * 0.5
	var bico := _peca(corpo, _cilindro(0.012, 0.022, 0.2, 7), Vector3(0.0, 0.02, 0.13), REGADOR)
	bico.rotation.x = deg_to_rad(55.0)
	var crivo := _peca(corpo, _cilindro(0.032, 0.014, 0.035, 8), Vector3(0.0, 0.085, 0.215), REGADOR_CLARO)
	crivo.rotation.x = deg_to_rad(55.0)
	corpo.add_child(_agua(Vector3(0.0, 0.1, 0.235)))
	return raiz


## Gotas saindo do crivo do regador. Começa desligada: quem rega liga
## `emitting` no nó "Agua".
static func _agua(posicao: Vector3) -> CPUParticles3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.62, 0.86, 1.0, 0.85)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var gota := SphereMesh.new()
	gota.radius = 0.012
	gota.height = 0.03
	gota.radial_segments = 5
	gota.rings = 2
	gota.material = material
	var agua := CPUParticles3D.new()
	agua.name = "Agua"
	agua.emitting = false
	agua.amount = 40
	agua.lifetime = 0.5
	agua.mesh = gota
	agua.local_coords = false
	agua.position = posicao
	agua.direction = Vector3(0.0, 0.6, 1.0)
	agua.spread = 14.0
	agua.initial_velocity_min = 0.5
	agua.initial_velocity_max = 0.9
	agua.gravity = Vector3(0.0, -6.0, 0.0)
	agua.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return agua


# --- Malhas ---

static func _peca(pai: Node3D, malha: Mesh, posicao: Vector3, cor: Color) -> MeshInstance3D:
	var peca := MeshInstance3D.new()
	peca.mesh = malha
	peca.position = posicao
	peca.material_override = _material(cor)
	peca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(peca)
	return peca


## Um material por cor, compartilhado entre todas as ferramentas.
static func _material(cor: Color) -> ShaderMaterial:
	var chave := cor.to_html(false)
	if _materiais.has(chave):
		return _materiais[chave]
	var material := ShaderMaterial.new()
	material.shader = SHADER_COR
	material.set_shader_parameter("cor", cor)
	_materiais[chave] = material
	return material


static func _cilindro(raio_de_cima: float, raio_de_baixo: float, altura: float, lados: int) -> CylinderMesh:
	var malha := CylinderMesh.new()
	malha.top_radius = raio_de_cima
	malha.bottom_radius = raio_de_baixo
	malha.height = altura
	malha.radial_segments = lados
	malha.rings = 1
	return malha


static func _caixa(tamanho: Vector3) -> BoxMesh:
	var malha := BoxMesh.new()
	malha.size = tamanho
	return malha


## Placa com o contorno dado no plano x/z (x para os lados, y do contorno vira
## +z), espessura em y. Faces chapadas.
static func _placa(contorno: PackedVector2Array, espessura: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var meio := espessura * 0.5
	var indices := Geometry2D.triangulate_polygon(contorno)
	for k in range(0, indices.size(), 3):
		var a := contorno[indices[k]]
		var b := contorno[indices[k + 1]]
		var c := contorno[indices[k + 2]]
		_triangulo(st, Vector3(a.x, meio, a.y), Vector3(c.x, meio, c.y), Vector3(b.x, meio, b.y))
		_triangulo(st, Vector3(a.x, -meio, a.y), Vector3(b.x, -meio, b.y), Vector3(c.x, -meio, c.y))
	var horario := Geometry2D.is_polygon_clockwise(contorno)
	for i in contorno.size():
		var p := contorno[i]
		var q := contorno[(i + 1) % contorno.size()]
		if horario:
			var troca := p
			p = q
			q = troca
		_quad(st, Vector3(p.x, meio, p.y), Vector3(q.x, meio, q.y), Vector3(q.x, -meio, q.y), Vector3(p.x, -meio, p.y))
	st.generate_normals()
	return st.commit()


## Lâmina em meia-lua no plano x/y, saindo da origem para +x e curvando para
## baixo e de volta. `largura` vai afinando até `ponta`. Com `fio` > 0, só a
## faixa da beira de dentro da curva (o fio), com essa largura, passando um
## pouco da lâmina para aparecer.
static func _meia_lua(raio: float, largura: float, ponta: float, espessura: float, fio: float = 0.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var passos := 9
	var centro := Vector2(raio, 0.0)
	var de_fora: Array[Vector2] = []
	var de_dentro: Array[Vector2] = []
	for i in passos + 1:
		var t := float(i) / passos
		# Do cabo (ângulo 180°) até quase o outro lado, passando por baixo.
		var angulo := PI + t * deg_to_rad(200.0)
		var direcao := Vector2(cos(angulo), sin(angulo))
		var l := lerpf(largura, ponta, t)
		if fio > 0.0:
			var beira := raio - l
			de_fora.append(centro + direcao * (beira + fio * 0.4))
			de_dentro.append(centro + direcao * (beira - fio * 0.6 * (1.0 - t * 0.7)))
		else:
			de_fora.append(centro + direcao * raio)
			de_dentro.append(centro + direcao * (raio - l))
	var meio := espessura * 0.5
	for i in passos:
		var a := de_fora[i]
		var b := de_fora[i + 1]
		var c := de_dentro[i + 1]
		var d := de_dentro[i]
		var frente := [Vector3(a.x, a.y, meio), Vector3(b.x, b.y, meio), Vector3(c.x, c.y, meio), Vector3(d.x, d.y, meio)]
		var tras := [Vector3(a.x, a.y, -meio), Vector3(b.x, b.y, -meio), Vector3(c.x, c.y, -meio), Vector3(d.x, d.y, -meio)]
		_quad(st, frente[0], frente[3], frente[2], frente[1])
		_quad(st, tras[0], tras[1], tras[2], tras[3])
		_quad(st, frente[0], frente[1], tras[1], tras[0])
		_quad(st, frente[3], tras[3], tras[2], frente[2])
	st.generate_normals()
	return st.commit()


static func _triangulo(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_triangulo(st, a, b, c)
	_triangulo(st, a, c, d)
