extends SceneTree
## Fotos da grade fina para conferir a olho: um canteiro alinhado à grade de
## casas, um deslocado meia casa (encostado, forma terra contínua) e a grade
## de unidades em volta do canteiro na mão.
##
##   godot --path . --script res://tests/foto_grade_fina.gd -- --fotos=C:/pasta

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://foto_grade_fina.json"

var _fotos := ""
var _cena: Node


func _init() -> void:
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--fotos="):
			_fotos = argumento.trim_prefix("--fotos=")
	LocalSaveRepository.new(SAVE).apagar()
	_rodar()


func _esperar(segundos: float) -> void:
	await create_timer(segundos).timeout


func _foto(nome: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_fotos, nome])


func _abrir() -> void:
	_cena = (load(CENA) as PackedScene).instantiate()
	_cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE]))
	root.add_child(_cena)
	await _esperar(0.5)


func _rodar() -> void:
	await _abrir()
	_cena.call("_pular_tutorial")
	var fazenda: Farm = _cena.get("_fazenda")
	var agora: float = _cena.get("_relogio")
	fazenda.sementes["milho"] = 20
	# Dois canteiros alinhados à grade de casas e, ao lado, um deslocado meia
	# casa para baixo, encostado no segundo: a terra fica contínua.
	for canto: Vector2i in [Vector2i(0, 8), Vector2i(4, 8), Vector2i(8, 10)]:
		fazenda.colocar_terra(canto, agora)
		fazenda.plantar(canto, "milho", agora - 30.0)
	_cena.call("_salvar")
	_cena.queue_free()
	await _esperar(0.3)
	await _abrir()
	_cena.call("_pular_tutorial")
	(_cena.get("_fazendeiro") as Node3D).position = Vector3(5.0, 0.0, 3.0)
	(_cena.get("_suporte_da_camera") as Object).call("centralizar", true)
	await _esperar(1.5)
	await _foto("grade-fina-1-alinhado-e-deslocado")
	# A Terra na mão: grade de unidades em volta do ponto apontado.
	_cena.call("_escolher_ferramenta", 1)
	var camera: Camera3D = _cena.get("_camera")
	var ponto := camera.unproject_position(Vector3(7.0, 0.0, 7.5))
	_cena.call("_atualizar_foco", ponto)
	await _esperar(0.8)
	await _foto("grade-fina-2-grade-em-volta-do-ponteiro")
	quit()
