extends SceneTree
## Mede o custo de desenho da cena com a fazenda cheia: enche o quintal de
## milho maduro, reabre a cena e lê os contadores do motor.
##
## Uso (precisa de janela; no contêiner, com xvfb-run):
##   godot --path . --rendering-driver opengl3 --resolution 1280x720 -s tests/medir_desempenho.gd
## Com `-- --sem-lote` cada planta se desenha sozinha, para comparar.

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://medir_desempenho.json"

var _cena: Node


func _init() -> void:
	CropPlant.desenhar_em_lote = not OS.get_cmdline_user_args().has("--sem-lote")
	LocalSaveRepository.new(SAVE).apagar()
	_rodar()


func _abrir() -> void:
	_cena = (load(CENA) as PackedScene).instantiate()
	_cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE]))
	root.add_child(_cena)
	await create_timer(0.5).timeout


func _medir(nome: String) -> void:
	await create_timer(3.0).timeout
	await RenderingServer.frame_post_draw
	var campo: CampoDePlantas = _cena.get("_campo")
	print("%s: %d chamadas de desenho, %d objetos, %d primitivas, %.1f MB de vídeo; %d plantas em %d lotes" % [
		nome,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0,
		campo.quantas(), campo.lotes(),
	])


func _rodar() -> void:
	await process_frame
	await _abrir()
	await _medir("Partida nova")
	var fazenda: Farm = _cena.get("_fazenda")
	var agora: float = _cena.get("_relogio")
	fazenda.moedas = 1000000
	fazenda.sementes["milho"] = 200
	var tiles := 0
	for y in range(-6, 12):
		for x in range(-6, 12):
			var casa := Vector2i(x, y)
			if fazenda.dentro_da_area(casa) and fazenda.colocar_terra(casa, agora).get("ok", false) \
					and fazenda.plantar(casa, "milho", agora - 3600.0).get("ok", false):
				tiles += 1
	_cena.call("_salvar")
	_cena.queue_free()
	await create_timer(0.3).timeout
	await _abrir()
	await _medir("Quintal cheio (%d tiles de milho maduro)" % tiles)
	LocalSaveRepository.new(SAVE).apagar()
	quit(0)
