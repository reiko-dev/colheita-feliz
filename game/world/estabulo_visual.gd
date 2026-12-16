class_name EstabuloVisual
extends Node3D
## Posições locais nos GLBs, antes de ajustar o conjunto ao terreno.
## O primeiro cavalo fica na entrada e os demais nas baias laterais.
const LUGARES := [
	[Vector3(0.24, 0.0, -0.35)],
	[Vector3(0.0, 0.04, -0.05), Vector3(-1.0, 0.04, -0.56)],
	[Vector3(-0.03, 0.09, 1.86), Vector3(-0.99, 0.04, 0.70), Vector3(0.99, 0.04, 0.70)],
]

var _lugares: Array
var _cavalos: Node3D


func _init(caminho: String, altura: float, nivel: int) -> void:
	_lugares = LUGARES[clampi(nivel, 1, LUGARES.size()) - 1]
	var cena := (load(caminho) as PackedScene).instantiate() as Node3D
	# Preserva os materiais das lanternas e a malha animada da bandeira.
	var ajuste: Transform3D = ModeloGlb.carregar(caminho)["ajuste"]
	cena.transform = Transform3D(Basis.from_scale(Vector3.ONE * altura), Vector3.ZERO) * ajuste
	add_child(cena)
	var tocador := ModeloGlb.achar_tocador(cena)
	if tocador != null and tocador.has_animation("BandeiraAction"):
		tocador.get_animation("BandeiraAction").loop_mode = Animation.LOOP_LINEAR
		tocador.play("BandeiraAction")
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
		var altura := float(dados["altura"]) * 0.82
		var cavalo := ModeloGlb.instanciar_animado(caminho, altura)
		cavalo.name = nome
		cavalo.set_meta("tipo", tipo)
		cavalo.position = _lugares[i]
		cavalo.rotation.y = -0.68 if i == 0 else signf(cavalo.position.x) * 0.54
		_cavalos.add_child(cavalo)
		var tocador := ModeloGlb.achar_tocador(cavalo)
		if tocador != null and tocador.has_animation("parado"):
			tocador.get_animation("parado").loop_mode = Animation.LOOP_LINEAR
			tocador.play("parado")
			tocador.seek(randf() * tocador.current_animation_length, true)
