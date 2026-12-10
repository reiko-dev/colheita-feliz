extends SceneTree
## Renderiza o retrato (cabeça e ombros) do fazendeiro com fundo transparente.
## Uso: godot --path . -s tools/mockups/retrato.gd -- --saida=<png> [--alto=0.78] [--zoom=0.36]

func _aabb(no: Node, acc: Array) -> void:
	if no is MeshInstance3D:
		var m := no as MeshInstance3D
		var box: AABB = m.global_transform * m.get_aabb()
		acc[0] = box if acc[0] == null else (acc[0] as AABB).merge(box)
	for f in no.get_children():
		_aabb(f, acc)

func _init() -> void:
	var saida := "/tmp/retrato.png"
	var alto := 0.80
	var zoom := 0.40
	var lado := 0.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--saida="): saida = a.trim_prefix("--saida=")
		if a.begins_with("--alto="): alto = float(a.trim_prefix("--alto="))
		if a.begins_with("--zoom="): zoom = float(a.trim_prefix("--zoom="))
		if a.begins_with("--lado="): lado = float(a.trim_prefix("--lado="))
	var vp := SubViewport.new()
	vp.size = Vector2i(512, 512)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var mundo := Node3D.new()
	vp.add_child(mundo)
	var modelo := (load("res://assets/models/personagem/fazendeiro.glb") as PackedScene).instantiate()
	mundo.add_child(modelo)
	await process_frame
	var acc := [null]
	_aabb(modelo, acc)
	var box: AABB = acc[0]
	print("AABB ", box)
	var h := box.size.y
	var alvo := Vector3(box.get_center().x, box.position.y + h * alto, box.get_center().z)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = h * zoom
	mundo.add_child(cam)
	var dir := Vector3(sin(lado), 0.12, cos(lado)).normalized()
	cam.look_at_from_position(alvo + dir * 5.0, alvo)
	var luz := DirectionalLight3D.new()
	mundo.add_child(luz)
	luz.look_at_from_position(alvo + Vector3(1.5, 2.5, 3.0), alvo)
	luz.light_energy = 1.1
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("fff1dc")
	e.ambient_light_energy = 0.75
	env.environment = e
	mundo.add_child(env)
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(saida)
	quit()
