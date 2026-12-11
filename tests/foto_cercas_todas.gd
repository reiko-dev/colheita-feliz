extends SceneTree
## Capturas das 8 cercas no jogo (um cercado de cada, com uma emenda).
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 1600x900 -s tests/foto_cercas_todas.gd -- --fotos=/tmp/todas

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://cap_cercas_todas.json"
const MODELOS := ["branca", "preta", "azul", "verde", "rosa", "madeira", "concreto", "pequena"]

var _fotos := "/tmp/todas"
var _cena: Node
var _rig: CameraRig


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fotos="):
			_fotos = a.trim_prefix("--fotos=")
	DirAccess.make_dir_recursive_absolute(_fotos)
	LocalSaveRepository.new(SAVE).apagar()
	_cena = (load(CENA) as PackedScene).instantiate()
	_cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE, "--offline"]))
	root.add_child(_cena)
	await create_timer(0.8).timeout
	var f: Farm = _cena.get("_fazenda")
	_rig = _cena.get("_suporte_da_camera")
	_rig.seguindo = false
	_rig.recuo_do_alvo = 0.0
	f.moedas = 10000000
	for i in MODELOS.size():
		var tipo: String = "cerca_" + String(MODELOS[i])
		var x := (i % 4) * 6
		var y := 10 + (i / 4) * 6
		if i < 4:
			f.colocar_terra(Vector2i(x, y), 0.0)
			_cena.call("_animar_terra", Vector2i(x, y), true)
		for p in [Vector3i(x, y, 0), Vector3i(x, y + 4, 0), Vector3i(x, y, 1), Vector3i(x + 4, y, 1)]:
			f.comprar_objeto(tipo, 0.0)
			var r := f.colocar_cerca(tipo, Vector2i(p.x, p.y), p.z, 0.0)
			if not r["ok"]:
				printerr(tipo, " ", p, " recusada: ", r)
	_cena.call("_sincronizar_objetos")
	(_cena.get("_fazendeiro") as Node3D).position = Vector3(1.0, 0, 7.5)
	await _foto("todas-visao-geral", Vector3(6, 0, 7.5), 0.45, 50.0, 30.0)
	await _foto("todas-fileira-1", Vector3(6, 0, 6.0), 0.26, 38.0, 20.0)
	await _foto("todas-fileira-2", Vector3(6, 0, 9.0), 0.26, 38.0, 20.0)
	await _foto("todas-perto-madeira-concreto", Vector3(5.5, 0, 9.0), 0.13, 30.0, 25.0)
	await _foto("todas-perto-pequena", Vector3(10.0, 0, 9.0), 0.11, 32.0, 25.0)
	_cena.call("_abrir_loja")
	(_cena.get("_hud").loja).mostrar_aba("Decoração")
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/todas-feirinha-decoracao.png" % _fotos)
	quit()


func _foto(nome: String, alvo: Vector3, fator: float, inclinacao: float, giro: float) -> void:
	_rig.centralizar(true)
	_rig.set("_ponto_livre", alvo)
	_rig.set("_giro_alvo", deg_to_rad(giro))
	_rig.set("_inclinacao_alvo", deg_to_rad(inclinacao))
	_rig.set("_distancia_alvo", _rig.distancia_alvo() * fator)
	await create_timer(2.0).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_fotos, nome])
