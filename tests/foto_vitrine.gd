extends SceneTree
## Foto da fazenda de vitrine (tools/vitrine_decoracoes.gd), para conferir.
##
##   godot --path . --script res://tests/foto_vitrine.gd --resolution 1600x1000 -- --fotos=C:/pasta

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://vitrine_decoracoes.json"


func _init() -> void:
	var fotos := ""
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--fotos="):
			fotos = argumento.trim_prefix("--fotos=")
	var cena: Node = (load(CENA) as PackedScene).instantiate()
	cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE]))
	root.add_child(cena)
	await create_timer(0.6).timeout
	(cena.get("_fazendeiro") as Node3D).position = Vector3(6.0, 0.0, 9.0)
	var camera: Object = cena.get("_suporte_da_camera")
	camera.call("centralizar", true)
	camera.call("aproximar", 0.3)
	await create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/vitrine.png" % fotos)
	quit()
