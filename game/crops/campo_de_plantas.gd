class_name CampoDePlantas
extends Node3D
## Desenha em lote as plantas que estão paradas (crescendo sem troca de fase,
## ou maduras): um MultiMesh por modelo em cada bloco de `LADO_DO_BLOCO`
## metros. Assim uma fazenda cheia custa poucas chamadas de desenho, e o motor
## deixa de fora os blocos que não estão no quadro.
##
## A planta que está animando (nascendo, trocando de fase, sendo colhida) sai
## do lote e volta a ser um nó sozinho até a animação acabar (ver CropPlant).

const LADO_DO_BLOCO := 16.0
## De quantas em quantas vagas o lote cresce.
const PASSO := 36

## Chave do lote -> {"no", "lote", "plantas", "formas", "dados"}.
var _lotes: Dictionary = {}
## Id da planta -> [chave do lote, vaga].
var _lugares: Dictionary = {}
## As plantas em lote fazem sombra? Desligada com a câmera longe.
var _com_sombra := true


## Põe a planta no lote do modelo dela. `forma` é a transformação da malha no
## mundo, `base` o pé da planta e `brilho` o brilho de madura (0 a 1).
func por(planta: Object, caminho: String, modelo: Dictionary, fruto_verde: float, forma: Transform3D, base: Vector3, brilho: float) -> void:
	tirar(planta)
	var chave := "%d:%d:%s:%.2f" % [floori(base.x / LADO_DO_BLOCO), floori(base.z / LADO_DO_BLOCO), caminho, fruto_verde]
	if not _lotes.has(chave):
		_lotes[chave] = _criar_lote(chave, modelo, fruto_verde)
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
	if plantas.is_empty():
		(grupo["no"] as Node).queue_free()
		_lotes.erase(lugar[0])


## Liga ou desliga a sombra de todas as plantas em lote.
func definir_sombra(ligada: bool) -> void:
	if ligada == _com_sombra:
		return
	_com_sombra = ligada
	for grupo: Dictionary in _lotes.values():
		(grupo["no"] as MultiMeshInstance3D).cast_shadow = _modo_da_sombra()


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


func _criar_lote(chave: String, modelo: Dictionary, fruto_verde: float) -> Dictionary:
	var lote := MultiMesh.new()
	lote.transform_format = MultiMesh.TRANSFORM_3D
	lote.use_custom_data = true
	lote.mesh = modelo["malha"]
	lote.instance_count = PASSO
	lote.visible_instance_count = 0
	var material := ShaderMaterial.new()
	material.shader = CropPlant.SHADER_PLANTA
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
	var canto := Vector3(float(partes[0]) * LADO_DO_BLOCO, 0.0, float(partes[1]) * LADO_DO_BLOCO)
	no.custom_aabb = AABB(canto - Vector3(2.0, 1.0, 2.0), Vector3(LADO_DO_BLOCO + 4.0, 6.0, LADO_DO_BLOCO + 4.0))
	add_child(no)
	return {"no": no, "lote": lote, "plantas": [], "formas": [], "dados": []}
