class_name Cenario
extends Node3D
## O que enfeita a volta da fazenda: manchas de flores, pedras, arbustos,
## árvores, pinheiros e tocos. São os modelos do Tripo (assets/models/cenario),
## com a mesma luz em duas faixas do resto do jogo.
##
## O mato cobre a terra que ainda não é do jogador: as peças baixas (flores,
## pedras, arbustos e tocos) ficam em tudo o que ele não comprou e somem
## quando a terra é comprada; as árvores ficam fora da área que ele pode
## alcançar agora (o retângulo do estágio seguinte), para não esconderem as
## placas. Cada estágio tem a sua mistura:
## flores no quintal, arbustos nos vizinhos, árvores no sítio, pinheiros na
## propriedade e um pouco de tudo, mais ralo, na grande fazenda. A posição de
## cada peça sai de uma semente fixa por estágio: o cenário é o mesmo toda vez
## que o jogo abre.
##
## As peças são agrupadas em blocos de `LADO_DO_BLOCO` metros, com um MultiMesh
## por modelo em cada bloco. O motor só desenha os blocos que estão no quadro,
## e as peças pequenas somem de longe (`ALCANCE_DAS_PEQUENAS`).

const SEMENTE := 20261203
const PASTA := "res://assets/models/cenario/"
const LADO_DO_BLOCO := 16.0
## Distância da câmera a partir da qual flores, pedras e tocos deixam de ser
## desenhados. De tão longe eles não passam de um ponto na tela.
const ALCANCE_DAS_PEQUENAS := 95.0
const MARGEM_DO_ALCANCE := 12.0

## Tom de cada peça: a textura do modelo vezes um cinza perto do branco, para
## as peças iguais não parecerem carimbadas.
const VARIACAO_DE_TOM := 0.12

## Peças por 100 m² de mato, em cada estágio: flores, pedras, arbustos,
## árvores, pinheiros e tocos.
const MISTURAS: Array[Dictionary] = [
	{"flores": 1.5, "pedra": 0.5, "arbusto": 0.9, "arvore": 0.22, "pinheiro": 0.06, "toco": 0.12},
	{"flores": 0.9, "pedra": 0.5, "arbusto": 1.5, "arvore": 0.28, "pinheiro": 0.10, "toco": 0.14},
	{"flores": 0.7, "pedra": 0.6, "arbusto": 1.0, "arvore": 0.50, "pinheiro": 0.16, "toco": 0.20},
	{"flores": 0.5, "pedra": 0.8, "arbusto": 0.8, "arvore": 0.30, "pinheiro": 0.55, "toco": 0.18},
	{"flores": 0.8, "pedra": 0.5, "arbusto": 0.7, "arvore": 0.35, "pinheiro": 0.35, "toco": 0.10},
]
## Altura mínima e máxima, balanço com o vento e respiro extra até a área
## livre, por modelo. "alta" é a peça que só fica fora da área livre; "pequena"
## é a que some de longe.
const PECAS := {
	"flores": {"altura": [0.4, 0.6], "balanco": 0.04, "afastar": 0.0, "pequena": true, "alta": false},
	"pedra": {"altura": [0.35, 0.75], "balanco": 0.0, "afastar": 0.0, "pequena": true, "alta": false},
	"arbusto": {"altura": [0.6, 1.1], "balanco": 0.03, "afastar": 0.0, "pequena": false, "alta": false},
	"arvore": {"altura": [2.8, 3.8], "balanco": 0.04, "afastar": 3.5, "pequena": false, "alta": true},
	"pinheiro": {"altura": [3.0, 4.0], "balanco": 0.03, "afastar": 3.5, "pequena": false, "alta": true},
	"toco": {"altura": [0.45, 0.65], "balanco": 0.0, "afastar": 1.0, "pequena": true, "alta": false},
}

## Largura, em metros, da faixa enfeitada em volta do mapa.
var largura_da_faixa := 13.0
## Distância mínima entre a área livre e a primeira peça.
var respiro := 1.2

var _gerador := RandomNumberGenerator.new()
var _mapa := Rect2()
var _livre := Rect2()
## Os terrenos do jogador, em metros: ali não nasce nada.
var _do_jogador: Array[Rect2] = []
var _estagio := 0
var _contagem: Dictionary = {}


## `mapa` é o retângulo, em metros (x e z), que cobre todos os terrenos.
## `livre` é a parte dele que fica sem árvores (por padrão, o mapa todo),
## `estagio` escolhe a mistura de peças e `do_jogador` são os terrenos que
## ele já tem, onde não fica peça nenhuma.
func montar(mapa: Rect2, livre: Rect2 = Rect2(), estagio: int = 0, do_jogador: Array[Rect2] = []) -> void:
	for filho in get_children():
		remove_child(filho)
		filho.queue_free()
	_mapa = mapa
	_livre = livre if livre.size.x > 0.0 else mapa
	_estagio = clampi(estagio, 0, MISTURAS.size() - 1)
	_do_jogador = do_jogador
	_gerador.seed = SEMENTE + _estagio
	_contagem.clear()

	var fora := _mapa.grow(respiro + largura_da_faixa)
	var area_do_mato := maxf(0.0, fora.get_area() - _livre.grow(respiro).get_area())
	var mistura: Dictionary = MISTURAS[_estagio]
	# Bloco -> modelo -> peças.
	var blocos: Dictionary = {}
	for modelo: String in PECAS:
		var regra: Dictionary = PECAS[modelo]
		var alta := bool(regra["alta"])
		# As baixas se espalham também pela terra à venda, na mesma densidade.
		var quantas := roundi((area_do_mato if alta else fora.get_area()) / 100.0 * float(mistura.get(modelo, 0.0)))
		var alturas: Array = regra["altura"]
		_contagem[modelo] = 0
		for i in quantas:
			# Os sorteios acontecem sempre, para a peça de cada lugar não mudar
			# quando o jogador compra terra: ela só deixa de aparecer.
			var ponto := _ponto_no_mato(float(regra["afastar"])) if alta else _ponto_na_faixa()
			var peca := _peca(ponto, _gerador.randf_range(float(alturas[0]), float(alturas[1])))
			if _e_do_jogador(ponto):
				continue
			_contagem[modelo] = int(_contagem[modelo]) + 1
			var bloco := Vector2i(floori(ponto.x / LADO_DO_BLOCO), floori(ponto.z / LADO_DO_BLOCO))
			if not blocos.has(bloco):
				blocos[bloco] = {}
			if not (blocos[bloco] as Dictionary).has(modelo):
				blocos[bloco][modelo] = []
			(blocos[bloco][modelo] as Array).append(peca)

	for bloco: Vector2i in blocos:
		var raiz := Node3D.new()
		raiz.name = "Bloco_%d_%d" % [bloco.x, bloco.y]
		add_child(raiz)
		for modelo: String in blocos[bloco]:
			_criar(raiz, modelo, blocos[bloco][modelo])


## Quantas peças o cenário tem, por modelo. Para os testes e o manifesto.
func contagem() -> Dictionary:
	return _contagem.duplicate()


## Quantos blocos o cenário tem.
func blocos() -> int:
	return get_child_count()


func estagio() -> int:
	return _estagio


## Verdadeiro se alguma peça ficou dentro do retângulo dado (em metros).
func tem_peca_em(retangulo: Rect2) -> bool:
	for raiz in get_children():
		for filho in raiz.get_children():
			var no := filho as MultiMeshInstance3D
			if no == null:
				continue
			for ponto: Vector3 in no.get_meta("pontos", []):
				if retangulo.has_point(Vector2(ponto.x, ponto.z)):
					return true
	return false


## Ponto sorteado em qualquer lugar do mapa e da faixa em volta dele.
func _ponto_na_faixa() -> Vector3:
	var limite := _mapa.grow(respiro + largura_da_faixa)
	return Vector3(
		_gerador.randf_range(limite.position.x, limite.end.x), 0.0,
		_gerador.randf_range(limite.position.y, limite.end.y)
	)


## Verdadeiro se o ponto cai num terreno do jogador ou colado nele.
func _e_do_jogador(ponto: Vector3) -> bool:
	var no_chao := Vector2(ponto.x, ponto.z)
	for terreno in _do_jogador:
		if terreno.grow(respiro).has_point(no_chao):
			return true
	return false


## Ponto sorteado no mato: dentro da faixa em volta do mapa e fora da área
## livre. `afastar` aumenta a distância mínima até a área livre (para as
## árvores não cobrirem a cerca).
func _ponto_no_mato(afastar: float = 0.0) -> Vector3:
	var fora := _livre.grow(respiro + afastar)
	var limite := _mapa.grow(respiro + largura_da_faixa)
	for tentativa in 60:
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


func _criar(raiz: Node3D, modelo: String, pecas: Array) -> void:
	var regra: Dictionary = PECAS[modelo]
	var dados := ModeloGlb.carregar(PASTA + modelo + ".glb")
	var ajuste: Transform3D = dados["transformacao"]
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = dados["malha"]
	multimesh.instance_count = pecas.size()
	var pontos: Array = []
	for i in pecas.size():
		var peca: Dictionary = pecas[i]
		var base := Basis(Vector3.UP, float(peca["giro"])).scaled(Vector3.ONE * float(peca["altura"]))
		multimesh.set_instance_transform(i, Transform3D(base, peca["posicao"]) * ajuste)
		multimesh.set_instance_color(i, peca["cor"])
		pontos.append(peca["posicao"])
	var material := ModeloGlb.material(dados["textura"])
	material.set_shader_parameter("usar_cor_da_instancia", true)
	material.set_shader_parameter("balanco", float(regra["balanco"]))
	# O balanço é medido na malha original, antes do ajuste.
	var caixa: AABB = (dados["malha"] as Mesh).get_aabb()
	material.set_shader_parameter("base_da_peca", caixa.position.y)
	material.set_shader_parameter("altura_da_peca", caixa.size.y)
	var no := MultiMeshInstance3D.new()
	no.name = modelo.capitalize()
	no.multimesh = multimesh
	no.material_override = material
	no.set_meta("pontos", pontos)
	if bool(regra["pequena"]):
		no.visibility_range_end = ALCANCE_DAS_PEQUENAS
		no.visibility_range_end_margin = MARGEM_DO_ALCANCE
	raiz.add_child(no)
