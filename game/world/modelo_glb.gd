class_name ModeloGlb
extends RefCounted
## Lê um GLB estático do Tripo (malha única, uma textura) e devolve o que o
## jogo precisa para desenhá-lo: a malha, a textura e a transformação que
## leva a base do modelo para y = 0, centraliza em x e z e deixa a altura em 1.
##
## Os modelos chegam com a origem no centro e tamanhos variados; assim cada
## uso só escolhe a altura (ou a largura) que quer.

const SHADER: Shader = preload("res://shaders/toon_textura.gdshader")

static var _cache: Dictionary = {}


## Dicionário com "malha", "textura", "transformacao" (altura 1, base no chão,
## centro na origem) e "tamanho" (largura x, altura y, fundo z depois do ajuste).
static func carregar(caminho: String) -> Dictionary:
	if _cache.has(caminho):
		return _cache[caminho]
	var dados := {"malha": null, "textura": null, "transformacao": Transform3D.IDENTITY, "ajuste": Transform3D.IDENTITY, "tamanho": Vector3.ONE}
	_cache[caminho] = dados

	var cena := load(caminho) as PackedScene
	if cena == null:
		push_error("ModeloGlb: não consegui carregar %s" % caminho)
		return dados
	var raiz := cena.instantiate()
	var no_malha := _achar_malha(raiz)
	if no_malha == null or no_malha.mesh == null:
		push_error("ModeloGlb: %s não tem malha" % caminho)
		raiz.free()
		return dados

	var para_raiz := _transformacao_ate(no_malha, raiz)
	var caixa := AABB()
	var primeiro := true
	for superficie in no_malha.mesh.get_surface_count():
		var vertices: PackedVector3Array = no_malha.mesh.surface_get_arrays(superficie)[Mesh.ARRAY_VERTEX]
		for vertice in vertices:
			var ponto := para_raiz * vertice
			if primeiro:
				caixa = AABB(ponto, Vector3.ZERO)
				primeiro = false
			else:
				caixa = caixa.expand(ponto)

	var escala := 1.0 / maxf(caixa.size.y, 0.0001)
	var centro := caixa.get_center()
	var ajuste := Transform3D(
		Basis.from_scale(Vector3.ONE * escala),
		Vector3(-centro.x, -caixa.position.y, -centro.z) * escala
	)

	var textura: Texture2D = null
	var material := no_malha.get_active_material(0)
	if material is BaseMaterial3D:
		textura = (material as BaseMaterial3D).albedo_texture

	dados["malha"] = no_malha.mesh
	dados["textura"] = textura
	dados["transformacao"] = ajuste * para_raiz
	# Para a cena inteira (modelo com esqueleto): a mesma correção, na raiz.
	dados["ajuste"] = ajuste
	dados["tamanho"] = caixa.size * escala
	raiz.free()
	return dados


## Material toon com a textura do modelo.
static func material(textura: Texture2D) -> ShaderMaterial:
	var resultado := ShaderMaterial.new()
	resultado.shader = SHADER
	resultado.set_shader_parameter("textura_albedo", textura)
	return resultado


## Nos GLBs coloniais a imagem contém só o relevo. A tinta vem de COLOR_0.
static func material_estatico(caminho: String) -> ShaderMaterial:
	var resultado := material(carregar(caminho)["textura"])
	if caminho.begins_with("res://assets/models/objetos/estabulo_nivel"):
		resultado.set_shader_parameter("cores_lineares_da_malha", true)
	return resultado


## Nó pronto para pôr na cena: a malha do modelo com `altura` metros, base
## no chão e centro na origem.
static func instanciar(caminho: String, altura: float) -> MeshInstance3D:
	var dados := carregar(caminho)
	var no := MeshInstance3D.new()
	no.mesh = dados["malha"]
	no.transform = Transform3D(Basis.from_scale(Vector3.ONE * altura), Vector3.ZERO) * (dados["transformacao"] as Transform3D)
	no.material_override = material_estatico(caminho)
	return no


## Cena inteira do GLB, com esqueleto e animações (os cavalos), com
## `altura` metros, base no chão e centro na origem. A malha usa o material
## toon. O AnimationPlayer, se houver, fica dentro da cena.
static func instanciar_animado(caminho: String, altura: float) -> Node3D:
	var dados := carregar(caminho)
	var cena := load(caminho) as PackedScene
	var raiz := Node3D.new()
	if cena == null:
		return raiz
	var modelo := cena.instantiate() as Node3D
	modelo.transform = Transform3D(Basis.from_scale(Vector3.ONE * altura), Vector3.ZERO) * (dados["ajuste"] as Transform3D)
	raiz.add_child(modelo)
	var malha := _achar_malha(modelo)
	if malha != null:
		malha.material_override = material(dados["textura"])
	return raiz


## O AnimationPlayer dentro do nó (ou nulo).
static func achar_tocador(no: Node) -> AnimationPlayer:
	if no is AnimationPlayer:
		return no as AnimationPlayer
	for filho in no.get_children():
		var achado := achar_tocador(filho)
		if achado != null:
			return achado
	return null


static func _achar_malha(no: Node) -> MeshInstance3D:
	if no is MeshInstance3D:
		return no as MeshInstance3D
	for filho in no.get_children():
		var achado := _achar_malha(filho)
		if achado != null:
			return achado
	return null


static func _transformacao_ate(no: Node3D, raiz: Node) -> Transform3D:
	var resultado := Transform3D.IDENTITY
	var atual: Node = no
	while atual != null:
		if atual is Node3D:
			resultado = (atual as Node3D).transform * resultado
		if atual == raiz:
			break
		atual = atual.get_parent()
	return resultado
