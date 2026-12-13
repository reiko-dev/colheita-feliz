class_name GalinheiroDeCodigo
extends RefCounted
## O galinheiro (proposta A, escolhida pelo Vitor em 2026-12-12), montado por
## código no mesmo estilo das etapas da obra: casinha creme nos fundos com
## telhado vermelho, cercado de tela na frente, ninho na lateral e galinhas.
##
## Feito para 2,0 m (x) por 2,5 m (z), frente para +z, origem no centro das
## casas, no chão. Outros tamanhos esticam no chão e a altura acompanha o
## lado que encolhe mais.
##
## Etapas da obra: 0 demarcado, 1 estrutura, 2 paredes e tela.
## PRONTO (ou qualquer valor < 0) é o galinheiro terminado.

const PRONTO := -1
const LADO_DO_DESENHO := Vector2(2.0, 2.5)
## Altura de cada etapa, para o toque e o selo (em metros, no tamanho do desenho).
const ALTURAS := [0.6, 1.1, 1.65, 2.05]

const SHADER: Shader = preload("res://shaders/toon_cor.gdshader")
const MADEIRA := Color(0.76, 0.56, 0.34)
const MADEIRA_ESC := Color(0.55, 0.38, 0.22)
const TERRA := Color(0.52, 0.36, 0.22)
const CORDA := Color(0.93, 0.85, 0.62)
const FITA := Color(0.95, 0.66, 0.15)
const CREME := Color(0.97, 0.91, 0.76)
const VERMELHO := Color(0.80, 0.26, 0.20)
const VERMELHO_ESC := Color(0.62, 0.18, 0.15)
const MEL := Color(0.92, 0.70, 0.30)
const PALHA := Color(0.95, 0.82, 0.45)
const AREIA := Color(0.80, 0.66, 0.46)
const VIDRO := Color(0.30, 0.42, 0.52)
const BURACO := Color(0.18, 0.12, 0.08)
const FERRO := Color(0.25, 0.25, 0.28)
const BRANCA := Color(0.99, 0.98, 0.94)
const OVO := Color(0.98, 0.94, 0.85)
const FLORES := [Color(0.95, 0.45, 0.5), Color(1.0, 0.85, 0.3)]

## Medidas da casinha e do cercado.
const CASA_Z := -0.6
const CASA_LARGURA := 1.7
const CASA_FUNDO := 1.0
const CASA_PAREDE := 1.05
const CUMEEIRA := 0.62
const CERCADO_Z := 0.55
const CERCADO_ALTURA := 0.8

static var _materiais: Dictionary = {}
static var _material_da_tela: ShaderMaterial

var _raiz: Node3D


## Nó com o galinheiro na etapa dada, ajustado a `lado` metros.
static func montar(etapa: int, lado: Vector2 = LADO_DO_DESENHO) -> Node3D:
	var g := GalinheiroDeCodigo.new()
	var raiz := Node3D.new()
	raiz.name = "Galinheiro"
	g._raiz = Node3D.new()
	g._raiz.name = "Desenho"
	raiz.add_child(g._raiz)
	g._montar(etapa)
	g._juntar()
	g._raiz.scale = escala(lado)
	return raiz


## Escala do desenho para caber em `lado` metros.
static func escala(lado: Vector2) -> Vector3:
	var x := lado.x / LADO_DO_DESENHO.x
	var z := lado.y / LADO_DO_DESENHO.y
	return Vector3(x, minf(x, z), z)


## Altura, em metros, do galinheiro naquela etapa em `lado` metros.
static func altura(etapa: int, lado: Vector2 = LADO_DO_DESENHO) -> float:
	var i := ALTURAS.size() - 1 if etapa < 0 else clampi(etapa, 0, ALTURAS.size() - 2)
	return float(ALTURAS[i]) * escala(lado).y


func _montar(etapa: int) -> void:
	var pronto := etapa < 0
	_caixa(Vector3(1.86, 0.04, 2.3), Vector3(0, 0.02, 0), AREIA if pronto else TERRA)
	if not pronto:
		_pilha_de_tabuas(Vector3(0.62, 0, -0.95))
	if etapa == 0:
		_demarcacao(Vector2(1.86, 2.3))
		return
	var casa := Vector3(0, 0, CASA_Z)
	_estrutura(casa, CASA_LARGURA, CASA_FUNDO, CASA_PAREDE)
	_estrutura_do_cercado()
	if etapa == 1:
		return
	_paredes(casa, CASA_LARGURA, CASA_FUNDO, CASA_PAREDE)
	_tela(Vector3(1.64, 0.7, 0.02), Vector3(0, 0.42, CERCADO_Z + 0.55))
	for x: float in [-0.82, 0.82]:
		_tela(Vector3(0.02, 0.7, 1.1), Vector3(x, 0.42, CERCADO_Z))
	if etapa == 2:
		_tesouras(Vector3(0, CASA_PAREDE, CASA_Z), CASA_LARGURA, CASA_FUNDO)
		return
	# Pronto.
	var topo := Vector3(0, CASA_PAREDE, CASA_Z)
	_telhado(topo, CASA_LARGURA + 0.22, CASA_FUNDO + 0.3, CUMEEIRA)
	_empenas(topo, CASA_LARGURA, CASA_FUNDO, CUMEEIRA)
	var frente := CASA_Z + CASA_FUNDO * 0.5
	_porta_redonda(Vector3(0.35, 0, frente), 0.2)
	_rampa(Vector3(0.35, 0, frente + 0.28), 0.5)
	_janela(Vector3(-0.42, 0.62, frente + 0.02))
	_ninho(Vector3(-CASA_LARGURA * 0.5 - 0.18, 0, CASA_Z))
	# Comedouro com milho.
	_caixa(Vector3(0.5, 0.12, 0.16), Vector3(-0.45, 0.1, CERCADO_Z + 0.25), MADEIRA_ESC)
	_caixa(Vector3(0.44, 0.04, 0.1), Vector3(-0.45, 0.17, CERCADO_Z + 0.25), PALHA)
	_galinha(Vector3(0.3, 0, 0.75), 0.4, BRANCA)
	_galinha(Vector3(-0.2, 0, 0.6), -1.2, BRANCA)
	_galinha(Vector3(0.5, 0, 0.35), 2.4, MEL)
	_cata_vento(Vector3(0, CASA_PAREDE + CUMEEIRA, CASA_Z))


# --- Partes ---

func _demarcacao(area: Vector2) -> void:
	var m := area * 0.5 - Vector2(0.1, 0.1)
	for x: float in [-m.x, m.x]:
		for z: float in [-m.y, m.y]:
			_caixa(Vector3(0.1, 0.55, 0.1), Vector3(x, 0.275, z), MADEIRA)
	for z: float in [-m.y, m.y]:
		_caixa(Vector3(m.x * 2.0, 0.035, 0.035), Vector3(0, 0.44, z), CORDA)
		_caixa(Vector3(0.16, 0.12, 0.02), Vector3(0, 0.38, z), FITA)
	for x: float in [-m.x, m.x]:
		_caixa(Vector3(0.035, 0.035, m.y * 2.0), Vector3(x, 0.44, 0), CORDA)
		_caixa(Vector3(0.02, 0.12, 0.16), Vector3(x, 0.38, 0), FITA)


func _pilha_de_tabuas(base: Vector3) -> void:
	for i in 3:
		_caixa(Vector3(0.5, 0.05, 0.12), base + Vector3(0, 0.07 + i * 0.055, 0), MADEIRA if i % 2 == 0 else MADEIRA_ESC, 0.12 * (i - 1))


## Pilares e vigas de uma caixa de `w` x `d` x `h`.
func _estrutura(o: Vector3, w: float, d: float, h: float) -> void:
	for x: float in [-w * 0.5 + 0.05, w * 0.5 - 0.05]:
		for z: float in [-d * 0.5 + 0.05, d * 0.5 - 0.05]:
			_caixa(Vector3(0.1, h, 0.1), o + Vector3(x, h * 0.5, z), MADEIRA)
	for z: float in [-d * 0.5 + 0.05, d * 0.5 - 0.05]:
		_caixa(Vector3(w, 0.08, 0.08), o + Vector3(0, h, z), MADEIRA_ESC)
	for x: float in [-w * 0.5 + 0.05, w * 0.5 - 0.05]:
		_caixa(Vector3(0.08, 0.08, d), o + Vector3(x, h, 0), MADEIRA_ESC)


func _estrutura_do_cercado() -> void:
	var z := CERCADO_Z
	var h := CERCADO_ALTURA
	for x: float in [-0.82, 0.0, 0.82]:
		_caixa(Vector3(0.09, h, 0.09), Vector3(x, h * 0.5, z + 0.55), MADEIRA)
	for x: float in [-0.82, 0.82]:
		_caixa(Vector3(0.09, h, 0.09), Vector3(x, h * 0.5, z), MADEIRA)
	_caixa(Vector3(1.73, 0.07, 0.07), Vector3(0, h, z + 0.55), MADEIRA_ESC)
	for x: float in [-0.82, 0.82]:
		_caixa(Vector3(0.07, 0.07, 1.15), Vector3(x, h, z), MADEIRA_ESC)


## Paredes de tábuas horizontais creme, com cantoneiras de madeira.
func _paredes(o: Vector3, w: float, d: float, h: float) -> void:
	var n := 6
	var t := h / n
	for i in n:
		var c := CREME if i % 2 == 0 else CREME.darkened(0.06)
		var y := o.y + t * (i + 0.5)
		_caixa(Vector3(w - 0.04, t * 0.94, 0.05), Vector3(o.x, y, o.z + d * 0.5 - 0.03), c)
		_caixa(Vector3(w - 0.04, t * 0.94, 0.05), Vector3(o.x, y, o.z - d * 0.5 + 0.03), c)
		_caixa(Vector3(0.05, t * 0.94, d - 0.04), Vector3(o.x - w * 0.5 + 0.03, y, o.z), c)
		_caixa(Vector3(0.05, t * 0.94, d - 0.04), Vector3(o.x + w * 0.5 - 0.03, y, o.z), c)
	for x: float in [-w * 0.5, w * 0.5]:
		for z: float in [-d * 0.5, d * 0.5]:
			_caixa(Vector3(0.11, h + 0.02, 0.11), o + Vector3(x, h * 0.5, z), MADEIRA)


## Só as tesouras do telhado, ainda sem telha.
func _tesouras(o: Vector3, w: float, d: float) -> void:
	var a := atan2(CUMEEIRA * 0.9, w * 0.5)
	var l := sqrt(pow(CUMEEIRA * 0.9, 2) + w * w * 0.25)
	for z: float in [-d * 0.5 + 0.05, 0.0, d * 0.5 - 0.05]:
		_caixa(Vector3(l, 0.07, 0.07), o + Vector3(-w * 0.25, CUMEEIRA * 0.45, z), MADEIRA).rotation.z = a
		_caixa(Vector3(l, 0.07, 0.07), o + Vector3(w * 0.25, CUMEEIRA * 0.45, z), MADEIRA).rotation.z = -a
	_caixa(Vector3(0.07, 0.07, d), o + Vector3(0, CUMEEIRA * 0.9, 0), MADEIRA_ESC)


func _telhado(o: Vector3, w: float, d: float, alt: float) -> void:
	var a := atan2(alt, w * 0.5)
	var l := sqrt(alt * alt + w * w * 0.25) + 0.06
	for s: float in [-1.0, 1.0]:
		_caixa(Vector3(l, 0.09, d), o + Vector3(s * w * 0.25, alt * 0.5 + 0.04, 0), VERMELHO).rotation.z = -s * a
		# Fiadas de telha.
		for i in 3:
			var f := float(i + 1) / 4.0
			_caixa(Vector3(0.035, 0.03, d + 0.01), o + Vector3(s * w * 0.5 * (1.0 - f), alt * f + 0.1, 0), VERMELHO_ESC).rotation.z = -s * a
	_caixa(Vector3(0.12, 0.1, d + 0.04), o + Vector3(0, alt + 0.06, 0), VERMELHO_ESC)


func _empenas(o: Vector3, w: float, d: float, alt: float) -> void:
	for s: float in [-1.0, 1.0]:
		var m := PrismMesh.new()
		m.size = Vector3(w - 0.04, alt, 0.05)
		_peca(m, o + Vector3(0, alt * 0.5, s * (d * 0.5 - 0.03)), CREME)


func _porta_redonda(o: Vector3, r: float) -> void:
	_cilindro(r, 0.03, o + Vector3(0, r + 0.08, 0.02), BURACO).rotation.x = PI * 0.5
	_cilindro(r + 0.04, 0.02, o + Vector3(0, r + 0.08, 0.0), MADEIRA_ESC).rotation.x = PI * 0.5


func _rampa(o: Vector3, comp: float, alt: float = 0.1) -> void:
	var l := sqrt(comp * comp + alt * alt)
	_caixa(Vector3(0.22, 0.04, l), o + Vector3(0, alt * 0.5 + 0.03, 0), MADEIRA).rotation.x = atan2(alt, comp)
	for i in 4:
		var f := (i + 0.5) / 4.0
		_caixa(Vector3(0.22, 0.025, 0.025), o + Vector3(0, alt * (1.0 - f) + 0.06, -comp * 0.5 + comp * f), MADEIRA_ESC)


func _janela(o: Vector3) -> void:
	_caixa(Vector3(0.3, 0.26, 0.03), o, VIDRO)
	_caixa(Vector3(0.36, 0.04, 0.04), o + Vector3(0, 0.15, 0.01), MEL)
	_caixa(Vector3(0.36, 0.04, 0.04), o + Vector3(0, -0.15, 0.01), MEL)
	_caixa(Vector3(0.04, 0.3, 0.04), o + Vector3(-0.17, 0, 0.01), MEL)
	_caixa(Vector3(0.04, 0.3, 0.04), o + Vector3(0.17, 0, 0.01), MEL)
	_caixa(Vector3(0.03, 0.26, 0.04), o + Vector3(0, 0, 0.012), MEL)
	# Floreira.
	_caixa(Vector3(0.36, 0.08, 0.1), o + Vector3(0, -0.2, 0.05), MADEIRA_ESC)
	for i in 4:
		_esfera(0.045, o + Vector3(-0.12 + i * 0.08, -0.13, 0.06), FLORES[i % 2])


## Caixa de ninho encostada na lateral, com telhadinho e dois ovos.
func _ninho(o: Vector3) -> void:
	_caixa(Vector3(0.34, 0.36, 0.7), o + Vector3(0, 0.38, 0), MADEIRA)
	_caixa(Vector3(0.3, 0.06, 0.66), o + Vector3(0.03, 0.58, 0), PALHA)
	_caixa(Vector3(0.44, 0.06, 0.8), o + Vector3(-0.02, 0.62, 0), VERMELHO).rotation.z = 0.35
	for z: float in [-0.2, 0.2]:
		_esfera(0.05, o + Vector3(0.0, 0.6, z), OVO)


func _galinha(o: Vector3, giro: float, cor: Color) -> void:
	var g := Node3D.new()
	g.name = "Galinha"
	g.position = o
	g.rotation.y = giro
	g.scale = Vector3.ONE * 1.45
	_raiz.add_child(g)
	var antes := _raiz
	_raiz = g
	_esfera(0.11, Vector3(0, 0.14, 0), cor).scale = Vector3(1.0, 0.9, 1.25)
	_esfera(0.07, Vector3(0, 0.25, 0.09), cor)
	_caixa(Vector3(0.025, 0.05, 0.06), Vector3(0, 0.33, 0.09), VERMELHO)
	_caixa(Vector3(0.035, 0.03, 0.05), Vector3(0, 0.25, 0.17), MEL)
	_caixa(Vector3(0.1, 0.1, 0.06), Vector3(0, 0.2, -0.13), cor.darkened(0.05)).rotation.x = -0.5
	for x: float in [-0.04, 0.04]:
		_caixa(Vector3(0.02, 0.05, 0.02), Vector3(x, 0.025, 0), MEL)
	_raiz = antes


func _cata_vento(o: Vector3) -> void:
	_caixa(Vector3(0.025, 0.28, 0.025), o + Vector3(0, 0.14, 0), FERRO)
	_caixa(Vector3(0.2, 0.02, 0.02), o + Vector3(0, 0.2, 0), FERRO)
	_caixa(Vector3(0.02, 0.02, 0.2), o + Vector3(0, 0.2, 0), FERRO)
	# Galinho de chapa: corpo, cabeça e rabo.
	_caixa(Vector3(0.025, 0.08, 0.14), o + Vector3(0, 0.33, 0), FERRO)
	_caixa(Vector3(0.025, 0.06, 0.05), o + Vector3(0, 0.39, 0.06), FERRO)
	_caixa(Vector3(0.025, 0.09, 0.05), o + Vector3(0, 0.38, -0.08), FERRO)


## Tela de arame: losangos desenhados no shader, sem sombra.
func _tela(tamanho: Vector3, posicao: Vector3) -> void:
	if _material_da_tela == null:
		var shader := Shader.new()
		shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec3 ponto;
void vertex() { ponto = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = fract((ponto.x + ponto.z + ponto.y) * 9.0);
	float b = fract((ponto.x + ponto.z - ponto.y) * 9.0);
	if (step(a, 0.1) + step(b, 0.1) < 0.5) discard;
	ALBEDO = vec3(0.78, 0.82, 0.84);
}
"""
		_material_da_tela = ShaderMaterial.new()
		_material_da_tela.shader = shader
	var malha := BoxMesh.new()
	malha.size = tamanho
	var no := MeshInstance3D.new()
	no.name = "Tela"
	no.mesh = malha
	no.position = posicao
	no.material_override = _material_da_tela
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_raiz.add_child(no)


func _caixa(tamanho: Vector3, posicao: Vector3, cor: Color, giro: float = 0.0) -> MeshInstance3D:
	var malha := BoxMesh.new()
	malha.size = tamanho
	var no := _peca(malha, posicao, cor)
	no.rotation.y = giro
	return no


func _cilindro(raio: float, alto: float, posicao: Vector3, cor: Color) -> MeshInstance3D:
	var malha := CylinderMesh.new()
	malha.top_radius = raio
	malha.bottom_radius = raio
	malha.height = alto
	malha.radial_segments = 16
	malha.rings = 1
	return _peca(malha, posicao, cor)


func _esfera(raio: float, posicao: Vector3, cor: Color) -> MeshInstance3D:
	var malha := SphereMesh.new()
	malha.radius = raio
	malha.height = raio * 2.0
	malha.radial_segments = 10
	malha.rings = 6
	return _peca(malha, posicao, cor)


func _peca(malha: Mesh, posicao: Vector3, cor: Color) -> MeshInstance3D:
	var no := MeshInstance3D.new()
	no.mesh = malha
	no.position = posicao
	no.material_override = _material(cor)
	_raiz.add_child(no)
	return no


## Junta todas as peças de cor chapada numa malha só, com a cor em cada
## vértice: são mais de cem peças, e uma chamada de desenho por peça pesa na
## Web e em celular fraco. A tela continua à parte (outro material).
func _juntar() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var juntas := 0
	for no: Node in _pecas(_raiz):
		var peca := no as MeshInstance3D
		var material := peca.material_override as ShaderMaterial
		if material == null or material.shader != SHADER:
			continue
		var cor: Color = material.get_shader_parameter("cor")
		var cor_do_vertice := cor
		var forma := _transformacao_ate_a_raiz(peca)
		var normal_basis := forma.basis.inverse().transposed()
		var arrays := peca.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normais: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var ordem := indices if not indices.is_empty() else PackedInt32Array(range(vertices.size()))
		for i in ordem:
			st.set_color(cor_do_vertice)
			st.set_normal((normal_basis * normais[i]).normalized())
			st.add_vertex(forma * vertices[i])
		peca.get_parent().remove_child(peca)
		peca.free()
		juntas += 1
	# Galinhas ficam vazias depois de juntar.
	for filho in _raiz.get_children():
		if filho.get_child_count() == 0 and not filho is MeshInstance3D:
			_raiz.remove_child(filho)
			filho.free()
	if juntas == 0:
		return
	var unica := MeshInstance3D.new()
	unica.name = "Pecas"
	unica.mesh = st.commit()
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("usar_cor_do_vertice", true)
	unica.material_override = material
	_raiz.add_child(unica)


static func _pecas(no: Node) -> Array[Node]:
	var lista: Array[Node] = []
	for filho in no.get_children():
		if filho is MeshInstance3D:
			lista.append(filho)
		lista.append_array(_pecas(filho))
	return lista


func _transformacao_ate_a_raiz(no: Node3D) -> Transform3D:
	var forma := no.transform
	var pai := no.get_parent() as Node3D
	while pai != null and pai != _raiz:
		forma = pai.transform * forma
		pai = pai.get_parent() as Node3D
	return forma


static func _material(cor: Color) -> ShaderMaterial:
	var chave := cor.to_html()
	if not _materiais.has(chave):
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter("cor", cor)
		_materiais[chave] = material
	return _materiais[chave]
