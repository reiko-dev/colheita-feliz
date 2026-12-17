class_name EstabuloVisual
extends Node3D
## Coordenadas no espaço da fundação. As três baias abrem para +X.
const LUGARES := [Vector3(0.90, 0.14, 1.465), Vector3(0.90, 0.14, 0), Vector3(0.90, 0.14, -1.465)]

## Inclina o pescoço sobre a meia-porta sem mover as patas para fora da baia.
class PosturaNaBaia extends SkeletonModifier3D:
	const BASE := Vector3(0, 0.52, 0.12)
	const GIRO := Basis(Vector3.RIGHT, deg_to_rad(23.0))
	var cabeca: int

	func _process_modification() -> void:
		var esqueleto := get_skeleton()
		var pose := esqueleto.get_bone_global_pose(cabeca)
		pose.origin = BASE + GIRO * (pose.origin - BASE)
		pose.basis = GIRO * pose.basis
		esqueleto.set_bone_global_pose(cabeca, pose)


var _lugares: Array
var _cavalos: Node3D


func _init(caminho: String, altura: float, nivel: int) -> void:
	_lugares = LUGARES if nivel > 1 else []
	var cena := (load(caminho) as PackedScene).instantiate() as Node3D
	var material := ModeloGlb.material_estatico(caminho)
	for malha: MeshInstance3D in cena.find_children("*", "MeshInstance3D"):
		malha.material_override = material
	var ajuste: Transform3D = ModeloGlb.carregar(caminho)["ajuste"]
	cena.scale = Vector3.ONE * altura * ajuste.basis.x.length()
	cena.position.z = -0.30 * cena.scale.z
	add_child(cena)
	_cavalos = Node3D.new()
	_cavalos.name = "Cavalos"
	_cavalos.transform = cena.transform
	add_child(_cavalos)


func atualizar(fazenda: Farm, canto: Vector2i) -> void:
	var animais := fazenda.animais_no_abrigo(canto)
	for i in _lugares.size():
		var tipo := String(animais[i]["tipo"]) if i < animais.size() else ""
		var nome := "Lugar%d" % i
		var atual := _cavalos.get_node_or_null(nome)
		if atual != null:
			if atual.get_meta("tipo") == tipo:
				continue
			_cavalos.remove_child(atual)
			atual.queue_free()
		if tipo.is_empty():
			continue
		var dados := fazenda.dados_do_objeto(tipo)
		var caminho := String(dados.get("modelo", ""))
		if caminho.is_empty() or not ResourceLoader.exists(caminho):
			continue
		var altura := 2.04
		var cavalo := ModeloGlb.instanciar_animado(caminho, altura)
		cavalo.name = nome
		cavalo.set_meta("tipo", tipo)
		cavalo.position = _lugares[i]
		cavalo.rotation.y = PI / 2.0
		_cavalos.add_child(cavalo)
		for ossos: Skeleton3D in cavalo.find_children("*", "Skeleton3D", true, false):
			var indice := ossos.find_bone("cabeca")
			if indice >= 0:
				var postura := PosturaNaBaia.new()
				postura.cabeca = indice
				ossos.add_child(postura)
		var tocador := ModeloGlb.achar_tocador(cavalo)
		if tocador != null and tocador.has_animation("parado"):
			tocador.get_animation("parado").loop_mode = Animation.LOOP_LINEAR
			tocador.play("parado")
			tocador.seek(randf() * tocador.current_animation_length, true)
