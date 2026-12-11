extends SceneTree
## Fotos da mesma fazenda nos três níveis de qualidade, para conferir a olho o
## que cada nível muda: de perto e de longe.
##
##   godot --path . --rendering-driver opengl3 --resolution 1280x720 -s tests/foto_qualidade.gd -- --fotos=/pasta

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://foto_qualidade.json"
const CULTURAS := ["milho", "alface", "rabanete", "cenoura", "tomate", "batata", "morango", "abobora", "trigo", "arroz"]

var _fotos := "."
var _cena: Node


func _init() -> void:
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--fotos="):
			_fotos = argumento.trim_prefix("--fotos=")
	LocalSaveRepository.new(SAVE).apagar()
	_rodar()


func _abrir(qualidade: String) -> void:
	_cena = (load(CENA) as PackedScene).instantiate()
	_cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE, "--qualidade=" + qualidade]))
	root.add_child(_cena)
	await create_timer(0.5).timeout
	_cena.call("_pular_tutorial")


func _foto(nome: String) -> void:
	await create_timer(2.0).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_fotos, nome])


func _rodar() -> void:
	await process_frame
	await _abrir("alta")
	var fazenda: Farm = _cena.get("_fazenda")
	var agora: float = _cena.get("_relogio")
	var upc := fazenda.unidades_por_casa
	var area := fazenda.limites_da_area()
	var canteiros := 0
	for y in range(area.position.y * upc, area.end.y * upc, fazenda.tamanho_do_canteiro.y):
		for x in range(area.position.x * upc, area.end.x * upc, fazenda.tamanho_do_canteiro.x):
			if canteiros % 3 == 2 or not fazenda.colocar_terra(Vector2i(x, y), agora).get("ok", false):
				canteiros += 1
				continue
			var cultura: String = CULTURAS[canteiros % CULTURAS.size()]
			fazenda.sementes[cultura] = 99
			fazenda.plantar(Vector2i(x, y), cultura, agora - (20.0 if canteiros % 5 == 4 else 1000000.0))
			canteiros += 1
	_cena.call("_salvar")
	_cena.queue_free()
	await create_timer(0.3).timeout
	for qualidade: String in ["alta", "media", "baixa"]:
		await _abrir(qualidade)
		await _foto("qualidade-%s-padrao" % qualidade)
		var suporte: Object = _cena.get("_suporte_da_camera")
		for _i in 4:
			suporte.call("aproximar", 0.6)
		await _foto("qualidade-%s-perto" % qualidade)
		for _i in 10:
			suporte.call("aproximar", 1.6)
		await _foto("qualidade-%s-longe" % qualidade)
		_cena.queue_free()
		await create_timer(0.3).timeout
	LocalSaveRepository.new(SAVE).apagar()
	quit(0)
