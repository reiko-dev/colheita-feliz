class_name CampoDePlantas
extends Node3D
## Desenha em lote as plantas que estão paradas (crescendo sem troca de fase,
## ou maduras): um MultiMesh por modelo em cada bloco de `LADO_DO_BLOCO`
## metros. Assim uma fazenda cheia custa poucas chamadas de desenho, e o motor
## deixa de fora os blocos que não estão no quadro.
##
## A planta que está animando (nascendo, trocando de fase, sendo colhida) sai
## do lote e volta a ser um nó sozinho até a animação acabar (ver CropPlant).

const LADO_DO_BLOCO := 8.0
const BLOCO_CEREAIS := 4.0
const TRIGO_MADURO := "res://assets/models/trigo/trigo.glb"
const TRIGO_INTERMEDIARIO := "res://assets/models/trigo/trigo_intermediario.glb"
const TRIGO_DISTANTE := "res://assets/models/trigo/trigo_distante.glb"
const TRIGO_PERTO := "res://assets/models/trigo/trigo_perto.glb"
const ABOBORA_MADURO := "res://assets/models/abobora/abobora.glb"
const ABOBORA_PERTO := "res://assets/models/abobora/abobora_perto.glb"
const ABOBORA_INTERMEDIARIO := "res://assets/models/abobora/abobora_intermediario.glb"
const ABOBORA_DISTANTE := "res://assets/models/abobora/abobora_distante.glb"
const MILHO_MADURO := "res://assets/models/milho/milho_maduro.glb"
const MILHO_PERTO := "res://assets/models/milho/milho_perto.glb"
const MILHO_INTERMEDIARIO := "res://assets/models/milho/milho_intermediario.glb"
const MILHO_DISTANTE := "res://assets/models/milho/milho_distante.glb"
const CENOURA_MADURA := "res://assets/models/cenoura/cenoura.glb"
const ARROZ_MADURO := "res://assets/models/arroz/arroz.glb"
const MORANGO_MADURO := "res://assets/models/morango/morango.glb"
const RABANETE_MADURO := "res://assets/models/rabanete/rabanete.glb"
const BATATA_MADURA := "res://assets/models/batata/batata.glb"
const TOMATE_MADURO := "res://assets/models/tomate/tomate.glb"
const ALFACE_MADURA := "res://assets/models/alface/alface.glb"
const FAIXAS := {
	CENOURA_MADURA: [
		"res://assets/models/cenoura/cenoura_perto.glb",
		"res://assets/models/cenoura/cenoura_intermediario.glb",
		"res://assets/models/cenoura/cenoura_distante.glb",
	],
	ARROZ_MADURO: [
		"res://assets/models/arroz/arroz_perto.glb",
		"res://assets/models/arroz/arroz_intermediario.glb",
		"res://assets/models/arroz/arroz_distante.glb",
	],
	MORANGO_MADURO: [
		"res://assets/models/morango/morango_perto.glb",
		"res://assets/models/morango/morango_intermediario.glb",
		"res://assets/models/morango/morango_distante.glb",
	],
	RABANETE_MADURO: [
		"res://assets/models/rabanete/rabanete_perto.glb",
		"res://assets/models/rabanete/rabanete_intermediario.glb",
		"res://assets/models/rabanete/rabanete_distante.glb",
	],
	BATATA_MADURA: [
		"res://assets/models/batata/batata_perto.glb",
		"res://assets/models/batata/batata_intermediario.glb",
		"res://assets/models/batata/batata_distante.glb",
	],
	TOMATE_MADURO: [
		"res://assets/models/tomate/tomate_perto.glb",
		"res://assets/models/tomate/tomate_intermediario.glb",
		"res://assets/models/tomate/tomate_distante.glb",
	],
	ABOBORA_MADURO: [ABOBORA_PERTO, ABOBORA_INTERMEDIARIO, ABOBORA_DISTANTE],
	ALFACE_MADURA: [
		"res://assets/models/alface/alface_perto.glb",
		"res://assets/models/alface/alface_intermediario.glb",
		"res://assets/models/alface/alface_distante.glb",
	],
	TRIGO_MADURO: [TRIGO_PERTO, TRIGO_INTERMEDIARIO, TRIGO_DISTANTE],
	MILHO_MADURO: [MILHO_PERTO, MILHO_INTERMEDIARIO, MILHO_DISTANTE],
}
const SHADER_TRIGO: Shader = preload("res://shaders/trigo.gdshader")
## De quantas em quantas vagas o lote cresce.
const PASSO := 36
const SHADER_SEM_VENTO: Shader = preload("res://shaders/planta_toon_longe.gdshader")
const SHADER_DA_PECA: Shader = preload("res://shaders/canteiro_de_longe.gdshader")
## Lado do quadrado de chão que vira uma peça só de bem longe (o lado de um
## canteiro) e de quanto em quanto tempo as peças são refeitas se algo mudou.
const LADO_DA_PECA := 2.0
const INTERVALO_DAS_PECAS := 0.5
## Quanto da altura da planta a peça tem, e a folga em volta dos pés.
const ALTURA_DA_PECA := 0.5
const FOLGA_DA_PECA := 0.1

## Chave do lote -> {"no", "lote", "plantas", "formas", "dados"}.
var _lotes: Dictionary = {}
## Id da planta -> [chave do lote, vaga].
var _lugares: Dictionary = {}
## Bem de longe, os lotes somem e cada canteiro vira uma peça só.
var _de_longe := false
var _pecas: MultiMeshInstance3D
var _pecas_mudaram := false
var _espera_das_pecas := 0.0
## As plantas em lote fazem sombra? Desligada com a câmera longe.
var _com_sombra := true
var _pixels_zoom := INF
var _distancia_foco := 0.0
var _eixo_camera := Vector3.ZERO
var _origem_camera := Vector3.ZERO
var _planos_zoom: Array[Plane] = []
## As plantas em lote balançam com o vento? Desligado com a câmera longe.
var _com_vento := true


## Põe a planta no lote do modelo dela. `forma` é a transformação da malha no
## mundo, `base` o pé da planta e `brilho` o brilho de madura (0 a 1).
func por(planta: Object, caminho: String, modelo: Dictionary, fruto_verde: float, forma: Transform3D, base: Vector3, brilho: float) -> void:
	tirar(planta)
	var lado := BLOCO_CEREAIS if FAIXAS.has(caminho) else LADO_DO_BLOCO
	var chave := "%d:%d:%s:%.2f" % [floori(base.x / lado), floori(base.z / lado), caminho, fruto_verde]
	if not _lotes.has(chave):
		_lotes[chave] = _criar_lote(chave, modelo, fruto_verde, caminho, lado)
	var grupo: Dictionary = _lotes[chave]
	var lote: MultiMesh = grupo["lote"]
	var plantas: Array = grupo["plantas"]
	var vaga := plantas.size()
	plantas.append(planta)
	(grupo["formas"] as Array).append(forma)
	(grupo["dados"] as Array).append(Color(base.x, base.z, brilho, 0.0))
	if vaga >= lote.instance_count:
		# Mudar o tamanho apaga o que estava no lote: tudo é escrito de novo.
		lote.instance_count = vaga + PASSO
		for i in vaga:
			lote.set_instance_transform(i, grupo["formas"][i])
			lote.set_instance_custom_data(i, grupo["dados"][i])
	lote.set_instance_transform(vaga, forma)
	lote.set_instance_custom_data(vaga, grupo["dados"][vaga])
	lote.visible_instance_count = plantas.size()
	_lugares[planta.get_instance_id()] = [chave, vaga]
	_pecas_mudaram = true


## Atualiza a forma de uma planta que já está no lote (ela cresceu um pouco).
func mover(planta: Object, forma: Transform3D) -> void:
	var lugar: Variant = _lugares.get(planta.get_instance_id())
	if lugar == null:
		return
	var grupo: Dictionary = _lotes[lugar[0]]
	grupo["formas"][lugar[1]] = forma
	(grupo["lote"] as MultiMesh).set_instance_transform(lugar[1], forma)


## Tira a planta do lote. A última vaga do lote passa para o lugar dela.
func tirar(planta: Object) -> void:
	var id := planta.get_instance_id()
	var lugar: Variant = _lugares.get(id)
	if lugar == null:
		return
	_lugares.erase(id)
	var grupo: Dictionary = _lotes[lugar[0]]
	var lote: MultiMesh = grupo["lote"]
	var plantas: Array = grupo["plantas"]
	var formas: Array = grupo["formas"]
	var dados: Array = grupo["dados"]
	var vaga: int = lugar[1]
	var ultima := plantas.size() - 1
	if vaga != ultima:
		plantas[vaga] = plantas[ultima]
		formas[vaga] = formas[ultima]
		dados[vaga] = dados[ultima]
		lote.set_instance_transform(vaga, formas[vaga])
		lote.set_instance_custom_data(vaga, dados[vaga])
		_lugares[(plantas[vaga] as Object).get_instance_id()] = [lugar[0], vaga]
	plantas.remove_at(ultima)
	formas.remove_at(ultima)
	dados.remove_at(ultima)
	lote.visible_instance_count = plantas.size()
	_pecas_mudaram = true
	if plantas.is_empty():
		(grupo["no"] as Node).queue_free()
		_lotes.erase(lugar[0])


## Bem de longe (`ligado`), os pés de cada canteiro dão lugar a uma peça só,
## da cor média da planta: uma chamada de desenho e 12 triângulos por
## canteiro no lugar de 16 pés. As plantas que estão animando continuam.
func definir_de_longe(ligado: bool) -> void:
	if ligado == _de_longe:
		return
	_de_longe = ligado
	for grupo: Dictionary in _lotes.values():
		(grupo["no"] as Node3D).visible = not ligado
	if ligado:
		_refazer_pecas()
	if _pecas != null:
		_pecas.visible = ligado
	set_process(ligado)


func de_longe() -> bool:
	return _de_longe


## Quantas peças de longe existem agora.
func pecas() -> int:
	return _pecas.multimesh.visible_instance_count if _pecas != null and _de_longe else 0


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	_espera_das_pecas -= delta
	if _pecas_mudaram and _espera_das_pecas <= 0.0:
		_refazer_pecas()


func _refazer_pecas() -> void:
	_pecas_mudaram = false
	_espera_das_pecas = INTERVALO_DAS_PECAS
	if _pecas == null:
		var caixa := BoxMesh.new()
		caixa.size = Vector3.ONE
		var lote := MultiMesh.new()
		lote.transform_format = MultiMesh.TRANSFORM_3D
		lote.use_colors = true
		lote.mesh = caixa
		var material := ShaderMaterial.new()
		material.shader = SHADER_DA_PECA
		_pecas = MultiMeshInstance3D.new()
		_pecas.name = "PecasDeLonge"
		_pecas.multimesh = lote
		_pecas.material_override = material
		_pecas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# As peças se espalham pela fazenda toda e mudam: caixa folgada fixa.
		_pecas.custom_aabb = AABB(Vector3(-4096.0, -1.0, -4096.0), Vector3(8192.0, 8.0, 8192.0))
		add_child(_pecas)
	# Quadrado de chão + modelo -> [x mín, x máx, z mín, z máx, soma das alturas, pés, cor].
	var quadrados := {}
	for chave: String in _lotes:
		var grupo: Dictionary = _lotes[chave]
		var formas: Array = grupo["formas"]
		var dados: Array = grupo["dados"]
		var cor: Color = grupo["cor"]
		var modelo := chave.get_slice(":", 2)
		for i in formas.size():
			var base: Color = dados[i]
			var altura := (formas[i] as Transform3D).basis.y.length()
			var onde := "%d:%d:%s" % [floori(base.r / LADO_DA_PECA), floori(base.g / LADO_DA_PECA), modelo]
			var quadrado: Variant = quadrados.get(onde)
			if quadrado == null:
				quadrados[onde] = [base.r, base.r, base.g, base.g, altura, 1, cor]
			else:
				quadrado[0] = minf(quadrado[0], base.r)
				quadrado[1] = maxf(quadrado[1], base.r)
				quadrado[2] = minf(quadrado[2], base.g)
				quadrado[3] = maxf(quadrado[3], base.g)
				quadrado[4] += altura
				quadrado[5] += 1
	var pecas := _pecas.multimesh
	if quadrados.size() > pecas.instance_count:
		pecas.instance_count = quadrados.size() + PASSO
	var numero := 0
	for quadrado: Array in quadrados.values():
		var altura: float = quadrado[4] / float(quadrado[5]) * ALTURA_DA_PECA
		var largura: float = quadrado[1] - quadrado[0] + FOLGA_DA_PECA * 2.0
		var fundura: float = quadrado[3] - quadrado[2] + FOLGA_DA_PECA * 2.0
		var centro := Vector3((quadrado[0] + quadrado[1]) * 0.5, altura * 0.5, (quadrado[2] + quadrado[3]) * 0.5)
		pecas.set_instance_transform(numero, Transform3D(Basis.from_scale(Vector3(largura, altura, fundura)), centro))
		pecas.set_instance_color(numero, quadrado[6])
		numero += 1
	pecas.visible_instance_count = numero


## Liga ou desliga a sombra de todas as plantas em lote.
func definir_sombra(ligada: bool) -> void:
	if ligada == _com_sombra:
		return
	_com_sombra = ligada
	for grupo: Dictionary in _lotes.values():
		(grupo["no"] as MultiMeshInstance3D).cast_shadow = _modo_da_sombra()


## Liga ou desliga o vento de todas as plantas em lote (troca o shader).
func definir_vento(ligado: bool) -> void:
	if ligado == _com_vento:
		return
	_com_vento = ligado
	for grupo: Dictionary in _lotes.values():
		((grupo["no"] as MultiMeshInstance3D).material_override as ShaderMaterial).shader = _shader(grupo["modelo_zoom"])


func com_vento() -> bool:
	return _com_vento


func _shader(modelo_zoom: String) -> Shader:
	if not modelo_zoom.is_empty() and not FAIXAS.has(modelo_zoom) and _com_vento:
		return SHADER_TRIGO
	return CropPlant.SHADER_PLANTA if _com_vento else SHADER_SEM_VENTO


func com_sombra() -> bool:
	return _com_sombra


func _modo_da_sombra() -> GeometryInstance3D.ShadowCastingSetting:
	return GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _com_sombra else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Quantas plantas estão sendo desenhadas em lote.
func quantas() -> int:
	return _lugares.size()


## Quantos lotes existem (cada um é uma chamada de desenho, mais a sombra).
func lotes() -> int:
	return _lotes.size()


## Em 633 px de altura, 10 m projetam 118 px/m e 62 m projetam 19 px/m.
## A folga entre ida e volta evita oscilar ao cruzar os limites.
func atualizar_zoom(pixels_por_metro: float, camera := Transform3D.IDENTITY, distancia := 0.0, planos: Array[Plane] = []) -> void:
	var origem := camera.origin
	var eixo := -camera.basis.z
	if is_equal_approx(_pixels_zoom, pixels_por_metro) and is_equal_approx(_distancia_foco, distancia) \
			and origem.is_equal_approx(_origem_camera) and eixo.is_equal_approx(_eixo_camera) and planos == _planos_zoom:
		return
	_pixels_zoom = pixels_por_metro
	_distancia_foco = distancia
	_origem_camera = origem
	_eixo_camera = eixo
	_planos_zoom = planos
	for grupo: Dictionary in _lotes.values():
		if grupo["modelo_zoom"] != "":
			_aplicar_zoom(grupo)


func _aplicar_zoom(grupo: Dictionary) -> void:
	var no: MultiMeshInstance3D = grupo["no"]
	var atual: String = grupo["modelo_zoom"]
	var pixels_por_metro := _pixels_zoom
	if _distancia_foco > 0.0:
		# Troca primeiro os blocos ao fundo. Limita a diferença nas bordas
		# para que blocos fora da tela não peçam uma malha cara para a sombra.
		var profundidade := (no.custom_aabb.get_center() - _origem_camera).dot(_eixo_camera)
		pixels_por_metro *= clampf(_distancia_foco / maxf(profundidade, 0.01), 0.86, 1.14)
	var maduro: String = grupo["maduro"]
	var faixas: Array = FAIXAS[maduro]
	var perto: String = faixas[0]
	var intermediario: String = faixas[1]
	var distante: String = faixas[2]
	var proximo := intermediario
	if pixels_por_metro < (40.0 if atual == distante else 36.0):
		proximo = distante
	elif pixels_por_metro > (320.0 if atual == maduro else 350.0):
		proximo = maduro
	elif pixels_por_metro > (90.0 if atual == perto else 100.0):
		proximo = perto
	# Fora do enquadramento o bloco só projeta sombra. Testa a caixa
	# inteira, incluindo a folga para as folhas, antes de reduzir a malha.
	if proximo == maduro:
		for plano in _planos_zoom:
			var limite := plano.normal.abs().dot(no.custom_aabb.size) * 0.5
			if plano.distance_to(no.custom_aabb.get_center()) > limite:
				proximo = perto
				break
	# Compensa a redução automática por grade antes da troca. Sem isso,
	# as espigas ficam transparentes contra a terra no fim da faixa.
	var detalhe := 1.0
	if maduro == RABANETE_MADURO:
		# A grade automática achata o bulbo antes da troca de faixa.
		detalhe = 64.0
	elif proximo == distante:
		detalhe = 64.0
	elif proximo == intermediario:
		detalhe = clampf(60.0 / pixels_por_metro, 1.0, 2.0)
	if not is_equal_approx(no.lod_bias, detalhe):
		no.lod_bias = detalhe
	if proximo == atual:
		return
	grupo["modelo_zoom"] = proximo
	no.multimesh.mesh = CropPlant._carregar_modelo(proximo)["malha"]
	(no.material_override as ShaderMaterial).shader = _shader(proximo)


func _criar_lote(chave: String, modelo: Dictionary, fruto_verde: float, caminho: String, lado: float) -> Dictionary:
	var lote := MultiMesh.new()
	lote.transform_format = MultiMesh.TRANSFORM_3D
	lote.use_custom_data = true
	var cereal := FAIXAS.has(caminho)
	lote.mesh = modelo["malha"]
	lote.instance_count = PASSO
	lote.visible_instance_count = 0
	var material := ShaderMaterial.new()
	material.shader = _shader(caminho if cereal else "")
	material.set_shader_parameter("atlas_cereal", cereal and caminho != ALFACE_MADURA)
	material.set_shader_parameter("textura_albedo", modelo["textura"])
	material.set_shader_parameter("fruto_verde", fruto_verde)
	material.set_shader_parameter("em_lote", true)
	var no := MultiMeshInstance3D.new()
	no.name = "Lote_" + chave.replace(":", "_").replace("/", "_").replace(".", "_")
	no.multimesh = lote
	no.material_override = material
	no.cast_shadow = _modo_da_sombra()
	# A caixa do bloco inteiro, com folga para a planta mais alta: o lote
	# muda o tempo todo e o motor não precisa refazer a conta.
	var partes := chave.split(":")
	var canto := Vector3(float(partes[0]) * lado, 0.0, float(partes[1]) * lado)
	# Trigo maduro mede 0,95 m. Inclui a rotação das folhas e a rajada de vento.
	if caminho == MILHO_MADURO:
		# Milho de 1,45 m com folga para o pendão e as folhas ao vento.
		no.custom_aabb = AABB(canto - Vector3(0.9, 0.2, 0.9), Vector3(lado + 1.8, 2.1, lado + 1.8))
	elif caminho == CENOURA_MADURA:
		no.custom_aabb = AABB(canto - Vector3(0.45, 0.15, 0.45), Vector3(lado + 0.9, 1.2, lado + 0.9))
	elif caminho == MORANGO_MADURO:
		no.custom_aabb = AABB(canto - Vector3(0.55, 0.2, 0.55), Vector3(lado + 1.1, 0.85, lado + 1.1))
	elif caminho == RABANETE_MADURO:
		no.custom_aabb = AABB(canto - Vector3(0.35, 0.2, 0.35), Vector3(lado + 0.7, 0.9, lado + 0.7))
	elif caminho == ABOBORA_MADURO:
		no.custom_aabb = AABB(canto - Vector3(0.65, 0.15, 0.65), Vector3(lado + 1.3, 0.9, lado + 1.3))
	elif caminho == ALFACE_MADURA:
		no.custom_aabb = AABB(canto - Vector3(0.65, 0.2, 0.65), Vector3(lado + 1.3, 0.95, lado + 1.3))
	elif caminho in [TRIGO_MADURO, ARROZ_MADURO, BATATA_MADURA, TOMATE_MADURO]:
		no.custom_aabb = AABB(canto - Vector3(0.7, 0.2, 0.7), Vector3(lado + 1.4, 1.5, lado + 1.4))
	else:
		no.custom_aabb = AABB(canto - Vector3(2.0, 1.0, 2.0), Vector3(lado + 4.0, 6.0, lado + 4.0))
	no.visible = not _de_longe
	add_child(no)
	var grupo := {"no": no, "lote": lote, "maduro": caminho, "modelo_zoom": caminho if cereal else "", "plantas": [], "formas": [], "dados": [], "cor": modelo.get("cor", Color(0.45, 0.6, 0.3))}
	if cereal:
		_aplicar_zoom(grupo)
	return grupo
