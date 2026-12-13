extends SceneTree
## Foto da terra colhida que precisa ser arada de novo (barro claro) ao lado
## de canteiros arados e plantados, pelo caminho de verdade (colher na Farm).
##
##   godot --path . --rendering-driver opengl3 --script res://tests/foto_terra_sem_arar.gd -- --fotos=/pasta

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://foto_terra_sem_arar.json"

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
	for cultura in ["milho", "cenoura", "abobora"]:
		fazenda.sementes[cultura] = 50
	for y in [8, 12]:
		for x in [0, 4, 8, 12]:
			fazenda.colocar_terra(Vector2i(x, y), agora)
	# Colhidos: precisam ser arados de novo.
	for canto: Vector2i in [Vector2i(8, 8), Vector2i(0, 12), Vector2i(4, 12), Vector2i(12, 12)]:
		fazenda.plantar(canto, "milho", agora - 99999.0)
		fazenda.colher(canto, agora)
	fazenda.plantar(Vector2i(0, 8), "milho", agora - 99999.0)
	fazenda.plantar(Vector2i(8, 12), "cenoura", agora - 20.0)
	fazenda.plantar(Vector2i(12, 8), "abobora", agora - 99999.0)
	_cena.call("_salvar")
	_cena.queue_free()
	await _esperar(0.3)
	await _abrir()
	_cena.call("_pular_tutorial")
	(_cena.get("_fazendeiro") as Node3D).position = Vector3(9.0, 0.0, 1.0)
	var rig: Object = _cena.get("_suporte_da_camera")
	rig.call("centralizar", true)
	await _esperar(1.5)
	await _foto("terra-sem-arar-1-geral")
	rig.call("aproximar", 0.45)
	await _esperar(1.5)
	await _foto("terra-sem-arar-2-perto")
	quit()
