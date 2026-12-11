class_name ModeloDeCerca
extends RefCounted
## O desenho das cercas, montado por código a partir dos modelos aprovados
## (rodadas de 2026-12-11). Cada modelo é feito de partes pequenas e
## reaproveitáveis: o poste (com a tampa) e as peças de um vão entre dois
## postes (travessas, ripas, pregos, painéis). CercasDoTerreno espalha essas
## partes com MultiMesh, então mil peças de cerca custam poucas chamadas de
## desenho. As cores vêm de uma textura de paleta (blocos de cor lisa) com o
## mesmo material toon dos modelos do Tripo (ModeloGlb.material).
##
## Os cinco modelos coloridos são a mesma geometria ("tabuas") com outra
## paleta. O mesmo código grava os GLBs da loja (tools/modelos/gerar_cercas.gd).

const METROS_POR_UNIDADE := 0.5

## Blocos da paleta, na ordem da textura.
enum Cor { POSTE, TAMPA, TRAVESSA, RIPA, PREGO, PAINEL, MOLDURA, BASE }
const LADO_DO_BLOCO := 8

## Os modelos aprovados. "forma" escolhe a geometria; as cores são hexadecimais.
const ESTILOS := {
	"branca": {"forma": "tabuas", "cor": "efe6d2", "tampa": "f6efdf", "travessa": "e2dccd"},
	"preta": {"forma": "tabuas", "cor": "3a3a3d", "tampa": "2e2e30", "travessa": "444447"},
	"azul": {"forma": "tabuas", "cor": "58b4ea", "tampa": "6cc2f2", "travessa": "4fa8dd"},
	"verde": {"forma": "tabuas", "cor": "5cbc34", "tampa": "6ccb40", "travessa": "52ad2e"},
	"rosa": {"forma": "tabuas", "cor": "f08cc4", "tampa": "f7a2d2", "travessa": "e882bb"},
	"madeira": {"forma": "ripas", "cor": "9a5520", "tampa": "a65d24", "travessa": "b7682a", "ripa": "a85f25", "prego": "4a3a2e"},
	"concreto": {"forma": "painel", "cor": "e9dcc0", "tampa": "f3ead6", "painel": "dfd1b2", "moldura": "eee3ca", "base": "d6c7a6"},
	"pequena": {"forma": "ripinhas", "cor": "f1e8d4", "tampa": "f8f1e2", "travessa": "e6dcc6", "ripa": "f3ebd9"},
}

## Altura de cada forma, em metros (fazendeiro: 1,5 m). Decisão do Vitor.
const ALTURAS := {"tabuas": 0.65, "ripas": 0.65, "painel": 0.85, "ripinhas": 0.35}

static var _malhas := {}
static var _materiais := {}


static func estilo_existe(estilo: String) -> bool:
	return ESTILOS.has(estilo)


static func forma_de(estilo: String) -> String:
	return String((ESTILOS.get(estilo, ESTILOS["branca"]) as Dictionary)["forma"])


static func altura_de(estilo: String) -> float:
	return float(ALTURAS[forma_de(estilo)])


## Material toon do modelo, um por modelo (todas as partes dividem).
static func material(estilo: String) -> Material:
	if not _materiais.has(estilo):
		_materiais[estilo] = ModeloGlb.material(textura(estilo))
	return _materiais[estilo]


## Textura de paleta do modelo: um bloco de cor por item de `Cor`.
static func textura(estilo: String) -> ImageTexture:
	var dados: Dictionary = ESTILOS.get(estilo, ESTILOS["branca"])
	var principal := Color(String(dados["cor"]))
	var cores := {
		Cor.POSTE: principal,
		Cor.TAMPA: Color(String(dados.get("tampa", dados["cor"]))),
		Cor.TRAVESSA: Color(String(dados.get("travessa", dados["cor"]))),
		Cor.RIPA: Color(String(dados.get("ripa", dados["cor"]))),
		Cor.PREGO: Color(String(dados.get("prego", "4a3a2e"))),
		Cor.PAINEL: Color(String(dados.get("painel", dados["cor"]))),
		Cor.MOLDURA: Color(String(dados.get("moldura", dados["cor"]))),
		Cor.BASE: Color(String(dados.get("base", dados["cor"]))),
	}
	var imagem := Image.create(LADO_DO_BLOCO * Cor.size(), LADO_DO_BLOCO, false, Image.FORMAT_RGB8)
	for indice: int in cores:
		imagem.fill_rect(Rect2i(indice * LADO_DO_BLOCO, 0, LADO_DO_BLOCO, LADO_DO_BLOCO), cores[indice])
	imagem.generate_mipmaps()
	return ImageTexture.create_from_image(imagem)


## Malha de uma parte da forma. "poste" fica com a base no chão, no centro;
## as outras são unitárias (1 m) e o vão as estica e posiciona.
static func malha(forma: String, parte: String) -> ArrayMesh:
	var chave := forma + "/" + parte
	if _malhas.has(chave):
		return _malhas[chave]
	var c := _Construtor.new()
	match parte:
		"poste":
			_poste(c, forma)
		"travessa":
			c.caixa(Vector3.ZERO, Vector3.ONE, Cor.TRAVESSA)
		"painel":
			c.caixa(Vector3.ZERO, Vector3.ONE, Cor.PAINEL)
		"moldura":
			c.caixa(Vector3.ZERO, Vector3.ONE, Cor.MOLDURA)
		"base":
			c.caixa(Vector3.ZERO, Vector3.ONE, Cor.BASE)
		"prego":
			c.caixa(Vector3.ZERO, Vector3(0.014, 0.014, 0.008), Cor.PREGO)
		"ripa":
			c.caixa(Vector3(0.0, 0.27, 0.0), Vector3(0.07, 0.54, 0.025), Cor.RIPA)
			c.ponta(Vector3(0.0, 0.54, 0.0), Vector3(0.07, 0.07, 0.025), Cor.RIPA)
		"ripinha":
			c.caixa(Vector3(0.0, 0.115, 0.0), Vector3(0.045, 0.23, 0.018), Cor.RIPA)
			c.domo(Vector3(0.0, 0.23, 0.0), 0.0225, 0.022, Cor.RIPA, 0.4)
	var resultado := c.malha()
	_malhas[chave] = resultado
	return resultado


## As partes de um vão de `comprimento` metros, do x local 0 ao `comprimento`,
## no meio do eixo z: [[parte, Transform3D], ...]. Os postes das pontas não
## entram (são divididos entre os vãos).
static func pecas_do_vao(forma: String, comprimento: float) -> Array:
	var pecas: Array = []
	var meia_do_poste := _largura_do_poste(forma) * 0.5
	var inicio := meia_do_poste
	var fim := comprimento - meia_do_poste
	var meio := comprimento * 0.5
	var vao := maxf(0.01, fim - inicio)
	match forma:
		"tabuas":
			# Duas tábuas presas na lateral dos postes.
			for y in [0.24, 0.44]:
				pecas.append(["travessa", _caixa(Vector3(meio, y, 0.0), Vector3(vao, 0.075, 0.04))])
		"ripas":
			# Ripas pontudas atrás de duas travessas pregadas nos postes pela lateral.
			for y in [0.20, 0.42]:
				pecas.append(["travessa", _caixa(Vector3(meio, y, 0.0), Vector3(vao, 0.06, 0.03))])
			var quantas := maxi(1, int(round(vao / 0.125)))
			var passo := vao / quantas
			for i in quantas:
				var x := inicio + passo * (i + 0.5)
				pecas.append(["ripa", Transform3D(Basis.IDENTITY, Vector3(x, 0.0, -0.03))])
				for y in [0.20, 0.42]:
					pecas.append(["prego", Transform3D(Basis.IDENTITY, Vector3(x, y, 0.017))])
		"painel":
			pecas.append(["base", _caixa(Vector3(meio, 0.04, 0.0), Vector3(vao, 0.08, 0.09))])
			pecas.append(["painel", _caixa(Vector3(meio, 0.40, 0.0), Vector3(vao, 0.64, 0.05))])
			pecas.append(["moldura", _caixa(Vector3(meio, 0.11, 0.0), Vector3(vao, 0.06, 0.07))])
			pecas.append(["moldura", _caixa(Vector3(meio, 0.70, 0.0), Vector3(vao, 0.06, 0.075))])
			var quadros := maxi(1, int(round(vao / 0.21)))
			var largura := vao / quadros
			for i in range(1, quadros):
				pecas.append(["moldura", _caixa(Vector3(inicio + largura * i, 0.405, 0.0), Vector3(0.035, 0.53, 0.07))])
		"ripinhas":
			pecas.append(["travessa", _caixa(Vector3(meio, 0.15, -0.018), Vector3(vao, 0.035, 0.02))])
			var quantas := maxi(1, int(round(vao / 0.085)))
			var passo := vao / quantas
			for i in quantas:
				pecas.append(["ripinha", Transform3D(Basis.IDENTITY, Vector3(inicio + passo * (i + 0.5), 0.0, 0.0))])
	return pecas


## Uma peça inteira numa malha só, com poste a cada `postes_a_cada` unidades:
## a cara da cerca na loja (GLB) e nas fotos.
static func malha_da_peca(estilo: String, unidades: int = 4, postes_a_cada: int = 1) -> ArrayMesh:
	var forma := forma_de(estilo)
	var juntar := SurfaceTool.new()
	juntar.begin(Mesh.PRIMITIVE_TRIANGLES)
	var comprimento := unidades * METROS_POR_UNIDADE
	var inicio := -comprimento * 0.5
	var nos: Array[int] = []
	for i in unidades + 1:
		if i == 0 or i == unidades or i % postes_a_cada == 0:
			nos.append(i)
	for n in nos:
		juntar.append_from(malha(forma, "poste"), 0, Transform3D(Basis.IDENTITY, Vector3(inicio + n * METROS_POR_UNIDADE, 0.0, 0.0)))
	for i in nos.size() - 1:
		var de := inicio + nos[i] * METROS_POR_UNIDADE
		var vao := (nos[i + 1] - nos[i]) * METROS_POR_UNIDADE
		for peca: Array in pecas_do_vao(forma, vao):
			var t: Transform3D = peca[1]
			juntar.append_from(malha(forma, String(peca[0])), 0, Transform3D(Basis.IDENTITY, Vector3(de, 0.0, 0.0)) * t)
	return juntar.commit()


static func _caixa(centro: Vector3, tamanho: Vector3) -> Transform3D:
	return Transform3D(Basis.from_scale(tamanho), centro)


static func _largura_do_poste(forma: String) -> float:
	match forma:
		"ripas":
			return 0.12
		"painel":
			return 0.13
		"ripinhas":
			return 0.08
	return 0.10


static func _poste(c: _Construtor, forma: String) -> void:
	match forma:
		"tabuas":
			c.caixa(Vector3(0.0, 0.29, 0.0), Vector3(0.10, 0.58, 0.10), Cor.POSTE)
			c.domo(Vector3(0.0, 0.58, 0.0), 0.072, 0.07, Cor.TAMPA)
		"ripas":
			c.caixa(Vector3(0.0, 0.325, 0.0), Vector3(0.12, 0.65, 0.12), Cor.POSTE)
		"painel":
			c.caixa(Vector3(0.0, 0.39, 0.0), Vector3(0.13, 0.78, 0.13), Cor.POSTE)
			c.caixa(Vector3(0.0, 0.805, 0.0), Vector3(0.16, 0.05, 0.16), Cor.TAMPA)
			c.caixa(Vector3(0.0, 0.84, 0.0), Vector3(0.11, 0.02, 0.11), Cor.TAMPA)
		"ripinhas":
			c.caixa(Vector3(0.0, 0.15, 0.0), Vector3(0.08, 0.30, 0.08), Cor.POSTE)
			c.domo(Vector3(0.0, 0.30, 0.0), 0.058, 0.05, Cor.TAMPA)


## Junta triângulos com normais lisas por face e UV no bloco da paleta.
class _Construtor:
	var _st := SurfaceTool.new()
	var _vazio := true

	func _init() -> void:
		_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func malha() -> ArrayMesh:
		if _vazio:
			return ArrayMesh.new()
		_st.generate_normals()
		return _st.commit()

	func _uv(cor: int) -> Vector2:
		var total := float(ModeloDeCerca.Cor.size())
		return Vector2((cor + 0.5) / total, 0.5)

	func _tri(a: Vector3, b: Vector3, d: Vector3, cor: int) -> void:
		_vazio = false
		var uv := _uv(cor)
		# Frente no sentido anti-horário visto de fora (a convenção do
		# SurfaceTool.generate_normals e do recorte de faces do Godot 4).
		for v in [a, b, d]:
			_st.set_smooth_group(-1)
			_st.set_uv(uv)
			_st.add_vertex(v)

	func _quad(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, cor: int) -> void:
		_tri(a, b, cc, cor)
		_tri(a, cc, d, cor)

	func caixa(centro: Vector3, tamanho: Vector3, cor: int) -> void:
		var h := tamanho * 0.5
		var p := func(sx: float, sy: float, sz: float) -> Vector3:
			return centro + Vector3(h.x * sx, h.y * sy, h.z * sz)
		_quad(p.call(-1, 1, -1), p.call(1, 1, -1), p.call(1, 1, 1), p.call(-1, 1, 1), cor) # cima
		_quad(p.call(-1, -1, 1), p.call(1, -1, 1), p.call(1, -1, -1), p.call(-1, -1, -1), cor) # baixo
		_quad(p.call(-1, -1, 1), p.call(-1, 1, 1), p.call(1, 1, 1), p.call(1, -1, 1), cor) # +z
		_quad(p.call(1, -1, -1), p.call(1, 1, -1), p.call(-1, 1, -1), p.call(-1, -1, -1), cor) # -z
		_quad(p.call(1, -1, 1), p.call(1, 1, 1), p.call(1, 1, -1), p.call(1, -1, -1), cor) # +x
		_quad(p.call(-1, -1, -1), p.call(-1, 1, -1), p.call(-1, 1, 1), p.call(-1, -1, 1), cor) # -x

	## Ponta de ripa: um prisma de base `tamanho.x` × `tamanho.z` que sobe `tamanho.y`.
	func ponta(base: Vector3, tamanho: Vector3, cor: int) -> void:
		var hx := tamanho.x * 0.5
		var hz := tamanho.z * 0.5
		var topo_f := base + Vector3(0.0, tamanho.y, hz)
		var topo_t := base + Vector3(0.0, tamanho.y, -hz)
		var e_f := base + Vector3(-hx, 0.0, hz)
		var d_f := base + Vector3(hx, 0.0, hz)
		var e_t := base + Vector3(-hx, 0.0, -hz)
		var d_t := base + Vector3(hx, 0.0, -hz)
		_tri(e_f, topo_f, d_f, cor)
		_tri(d_t, topo_t, e_t, cor)
		_quad(d_f, topo_f, topo_t, d_t, cor)
		_quad(e_t, topo_t, topo_f, e_f, cor)

	## Cúpula facetada de raio `raio` e altura `altura`, base em `base`.
	## `aberta` > 0 começa a cúpula mais acima (fica mais chata).
	func domo(base: Vector3, raio: float, altura: float, cor: int, aberta: float = 0.0) -> void:
		var lados := 8
		var aneis := 3
		for a in aneis:
			var t0 := aberta + (1.0 - aberta) * float(a) / aneis
			var t1 := aberta + (1.0 - aberta) * float(a + 1) / aneis
			var ang0 := t0 * PI * 0.5
			var ang1 := t1 * PI * 0.5
			var r0 := cos(ang0) * raio
			var r1 := cos(ang1) * raio
			var y0 := sin(ang0) * altura
			var y1 := sin(ang1) * altura
			for i in lados:
				var g0 := TAU * i / lados
				var g1 := TAU * (i + 1) / lados
				var p00 := base + Vector3(cos(g0) * r0, y0, sin(g0) * r0)
				var p01 := base + Vector3(cos(g1) * r0, y0, sin(g1) * r0)
				var p10 := base + Vector3(cos(g0) * r1, y1, sin(g0) * r1)
				var p11 := base + Vector3(cos(g1) * r1, y1, sin(g1) * r1)
				if a == aneis - 1:
					_tri(p00, p01, p10, cor)
				else:
					_quad(p00, p01, p11, p10, cor)
