extends SceneTree
# Auditoria visual: para cada GLB, 4 ângulos com textura + 4 ângulos com
# faces de trás em magenta (buracos e normais invertidas aparecem em rosa).
var saida := "/tmp/aud"
var arquivos: Array = []

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--saida="): saida = a.substr(8)
		elif a.begins_with("--glb="): arquivos.append(a.substr(6))
	DirAccess.make_dir_recursive_absolute(saida)
	_rodar.call_deferred()

func _diag_mat() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode cull_disabled;\nuniform sampler2D tex : source_color;\nvoid fragment(){ if (FRONT_FACING) { ALBEDO = vec3(0.75); } else { ALBEDO = vec3(1.0,0.0,0.85); EMISSION = vec3(0.6,0.0,0.5);} }"
	var m := ShaderMaterial.new(); m.shader = sh; return m

func _aplicar(n: Node, mat: Material) -> void:
	if n is MeshInstance3D: n.material_override = mat
	for c in n.get_children(): _aplicar(c, mat)

func _aabb(n: Node, xf: Transform3D, acc: Array) -> void:
	var t := xf
	if n is Node3D: t = xf * n.transform
	if n is MeshInstance3D and n.mesh:
		var b: AABB = t * n.mesh.get_aabb()
		acc[0] = b if acc[0] == null else acc[0].merge(b)
	for c in n.get_children(): _aabb(c, t, acc)

func _rodar() -> void:
	var vp := SubViewport.new(); vp.size = Vector2i(512, 512); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true; vp.transparent_bg = false
	root.add_child(vp)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.82, 0.86, 0.9)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(1,1,1); e.ambient_light_energy = 0.55
	env.environment = e; vp.add_child(env)
	var luz := DirectionalLight3D.new(); luz.rotation_degrees = Vector3(-50, 35, 0); luz.light_energy = 1.0; vp.add_child(luz)
	var cam := Camera3D.new(); vp.add_child(cam); cam.current = true
	var diag := _diag_mat()
	for f in arquivos:
		var ps: PackedScene = load(f)
		var inst: Node3D = ps.instantiate()
		vp.add_child(inst)
		var acc := [null]; _aabb(inst, Transform3D.IDENTITY, acc)
		var b: AABB = acc[0]
		var centro := b.get_center(); var raio := b.size.length() * 0.5
		cam.fov = 35.0
		var nome: String = f.get_file().get_basename()
		var imgs: Array = []
		for modo in [0, 1]:
			_aplicar(inst, diag if modo == 1 else null)
			for ang in [30, 120, 210, 300]:
				var r := deg_to_rad(ang); var dist := raio / tan(deg_to_rad(cam.fov * 0.5)) * 1.05
				cam.position = centro + Vector3(sin(r), 0.45, cos(r)).normalized() * dist
				cam.look_at(centro, Vector3.UP)
				for i in 3: await process_frame
				await RenderingServer.frame_post_draw
				imgs.append(vp.get_texture().get_image())
		var folha := Image.create(512 * 4, 512 * 2, false, Image.FORMAT_RGB8)
		for i in imgs.size():
			var im: Image = imgs[i]; im.convert(Image.FORMAT_RGB8)
			folha.blit_rect(im, Rect2i(0, 0, 512, 512), Vector2i((i % 4) * 512, (i / 4) * 512))
		folha.save_png(saida.path_join(nome + ".png"))
		print("ok ", nome)
		inst.queue_free(); await process_frame
	quit()
