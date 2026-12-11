class_name CercasDoTerreno
extends Node3D
## Desenha as cercas que o jogador pôs no terreno (Farm.cercas).
##
## Os postes e os vãos saem só das posições (Cercas.postes e Cercas.vaos):
## peças do mesmo modelo que se encontram dividem o poste do nó, e as
## travessas vão de poste a poste. Cada parte de cada modelo é um MultiMesh,
## então o custo de desenho não cresce com o número de peças.
##
## A mesma classe serve para a prévia (o item na mão): `montar` recebe só a
## peça da prévia e, em `ja_tem_poste`, os nós onde o terreno já tem poste
## daquela conexão, para a prévia mostrar o encaixe como vai ficar.

## Metros por unidade da grade fina.
var lado := 0.5

## modelo/parte -> MultiMeshInstance3D
var _camadas: Dictionary = {}
var _transparencia := 0.0
var _pecas: Array = []


## Deixa tudo meio transparente e sem sombra (prévia).
func virar_previa() -> void:
	_transparencia = 0.45
	for camada: MultiMeshInstance3D in _camadas.values():
		_aplicar_previa(camada)


## `pecas` é [{"chave": Vector3i, "regras": Dictionary}] (ver Cercas.regras).
## `ja_tem_poste` é nó -> conexão: postes que não devem ser desenhados de novo.
func montar(pecas: Array, ja_tem_poste: Dictionary = {}) -> void:
	_pecas = pecas
	var com_poste := Cercas.postes(pecas)
	# Os nós onde o terreno já tem poste da mesma conexão contam para cortar os
	# vãos, mas o poste não é desenhado de novo.
	var cortes := com_poste.duplicate()
	for no: Vector2i in ja_tem_poste:
		cortes[no] = ja_tem_poste[no]
	var por_camada := {}
	var modelo_da_conexao := {}
	for peca: Dictionary in pecas:
		var regras: Dictionary = peca["regras"]
		modelo_da_conexao[String(regras["conexao"])] = String(regras["modelo"])
	for no: Vector2i in com_poste:
		var conexao := String(com_poste[no])
		if ja_tem_poste.get(no, "") == conexao:
			continue
		var modelo := String(modelo_da_conexao.get(conexao, "branca"))
		_juntar(por_camada, modelo, "poste", Transform3D(Basis.IDENTITY, Vector3(no.x * lado, 0.0, no.y * lado)))
	for vao: Dictionary in Cercas.vaos(pecas, cortes):
		var modelo := String(vao["modelo"])
		var forma := ModeloDeCerca.forma_de(modelo)
		var de: Vector2i = vao["de"]
		var ate: Vector2i = vao["ate"]
		var comprimento := Vector2(ate - de).length() * lado
		var base := Basis.IDENTITY if int(vao["eixo"]) == 0 else Basis(Vector3.UP, -PI * 0.5)
		var origem := Transform3D(base, Vector3(de.x * lado, 0.0, de.y * lado))
		for item: Array in ModeloDeCerca.pecas_do_vao(forma, comprimento):
			_juntar(por_camada, modelo, String(item[0]), origem * (item[1] as Transform3D))
	# Camadas que sobraram ficam vazias (e não desenham nada).
	for chave: String in _camadas:
		if not por_camada.has(chave):
			(_camadas[chave] as MultiMeshInstance3D).multimesh.instance_count = 0
	for chave: String in por_camada:
		var lista: Array = por_camada[chave]
		var camada := _camada(chave)
		camada.multimesh.instance_count = 0
		camada.multimesh.instance_count = lista.size()
		for i in lista.size():
			camada.multimesh.set_instance_transform(i, lista[i])


## Os nós com poste do que está desenhado (nó -> conexão).
func nos_com_poste() -> Dictionary:
	return Cercas.postes(_pecas)


## Quantas instâncias estão desenhadas (todas as partes). Para os testes.
func instancias() -> int:
	var total := 0
	for camada: MultiMeshInstance3D in _camadas.values():
		total += camada.multimesh.instance_count
	return total


## Quantos postes estão desenhados. Para os testes.
func postes_desenhados() -> int:
	var total := 0
	for chave: String in _camadas:
		if chave.ends_with("/poste"):
			total += (_camadas[chave] as MultiMeshInstance3D).multimesh.instance_count
	return total


## Quantas camadas (chamadas de desenho) têm alguma coisa.
func camadas_em_uso() -> int:
	var total := 0
	for camada: MultiMeshInstance3D in _camadas.values():
		if camada.multimesh.instance_count > 0:
			total += 1
	return total


func _juntar(por_camada: Dictionary, modelo: String, parte: String, transformacao: Transform3D) -> void:
	var chave := modelo + "/" + parte
	if not por_camada.has(chave):
		por_camada[chave] = []
	(por_camada[chave] as Array).append(transformacao)


func _camada(chave: String) -> MultiMeshInstance3D:
	if _camadas.has(chave):
		return _camadas[chave]
	var partes := chave.split("/")
	var modelo := partes[0]
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = ModeloDeCerca.malha(ModeloDeCerca.forma_de(modelo), partes[1])
	var camada := MultiMeshInstance3D.new()
	camada.name = chave.replace("/", "_")
	camada.multimesh = multimesh
	camada.material_override = ModeloDeCerca.material(modelo)
	if _transparencia > 0.0:
		_aplicar_previa(camada)
	add_child(camada)
	_camadas[chave] = camada
	return camada


func _aplicar_previa(camada: MultiMeshInstance3D) -> void:
	camada.transparency = _transparencia
	camada.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
