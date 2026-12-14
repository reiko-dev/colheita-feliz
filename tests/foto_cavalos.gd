extends SceneTree
## Capturas dos cavalos soltos na fazenda e da aba Animais da Feirinha.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 1600x900 -s tests/foto_cavalos.gd -- --fotos=/tmp/capcav

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://cap_cavalos.json"

var _fotos := "/tmp/capcav"
var _cena: Node
var _f: Farm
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
	_f = _cena.get("_fazenda")
	_rig = _cena.get("_suporte_da_camera")
	_rig.seguindo = false
	_rig.recuo_do_alvo = 0.0
	_f.moedas = 1000000
	_f.nivel = 20
	_f.gemas = 100
	var lugares := {
		"cavalo_alazao": Vector2i(2, 2), "cavalo_tordilho": Vector2i(6, 2),
		"cavalo_pampa": Vector2i(10, 2), "cavalo_garanhao": Vector2i(14, 2),
	}
	for t in lugares:
		print(t, " compra ", _f.comprar_objeto(t, 0.0)["ok"], " põe ", _f.colocar_objeto(t, lugares[t], 0, 0.0))
	_f.guardados["potro"] = 1
	print("potro põe ", _f.colocar_objeto("potro", Vector2i(4, 6), 0, 0.0))
	_cena.call("_sincronizar_objetos")
	var fazendeiro := _cena.get("_fazendeiro") as Node3D
	fazendeiro.position = Vector3(1.2, 0, 4.6)
	await _foto("01-cavalos-soltos", Vector3(5.0, 0, 1.8), 0.32, 40.0, 25.0)
	await _foto("02-de-perto", Vector3(2.0, 0, 2.4), 0.18, 28.0, 40.0)
	await create_timer(6.0).timeout
	await _foto("03-depois-de-trocar-animacao", Vector3(5.0, 0, 1.8), 0.32, 40.0, 25.0)
	_cena.call("_abrir_loja")
	(_cena.get("_hud").loja).mostrar_aba("Animais")
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/04-feirinha-animais.png" % _fotos)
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
	print("foto ", nome)
