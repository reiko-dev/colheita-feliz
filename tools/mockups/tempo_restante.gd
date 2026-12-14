extends SceneTree
## Captura do menu de ações de uma plantação que ainda cresce (Mover/Excluir),
## base para as propostas de "tempo restante".
##
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1920x1080 \
##     -s res://tools/mockups/tempo_restante.gd -- --fotos=/pasta

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://mockup_tempo_restante.json"

var _fotos := "/tmp"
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
	fazenda.moedas = 5000
	fazenda.nivel = 30
	var culturas := ["milho", "abobora", "tomate"]
	for i in 3:
		var casa := Vector2i(2 + i * 4, 13)
		fazenda.colocar_terra(casa, agora)
		fazenda.plantar(casa, culturas[i], agora - [600.0, 20.0, 160.0][i])
	_cena.call("_salvar")
	_cena.queue_free()
	await _esperar(0.3)
	await _abrir()
	_cena.call("_pular_tutorial")
	(_cena.get("_fazendeiro") as Node3D).position = Vector3(3.0, 0.0, 19.0)
	var rig: Object = _cena.get("_suporte_da_camera")
	rig.call("centralizar", true)
	rig.call("aproximar", 0.5)
	await _esperar(1.5)
	await _foto("00-sem-menu")
	var camera: Camera3D = _cena.get("_camera")
	var hud: FarmHud = _cena.get("_hud")
	var nomes := {Vector2i(6, 13): "abobora", Vector2i(10, 13): "tomate", Vector2i(2, 13): "milho"}
	for casa: Vector2i in [Vector2i(6, 13), Vector2i(10, 13)]:
		var ponto := camera.unproject_position(_cena.call("_centro_da_casa", casa))
		_cena.call("_escolher_ferramenta", 0)
		_cena.call("_atualizar_foco", ponto)
		_cena.call("_ao_tocar", ponto)
		await _esperar(0.5)
		await _foto("B2-%s-1-fechado" % nomes[casa])
		(hud.find_child("Acao_info", true, false) as BaseButton).pressed.emit()
		await _esperar(1.2)
		await _foto("B2-%s-2-aberto" % nomes[casa])
		print("detalhes ", nomes[casa], " ", hud.textos_dos_detalhes())
		hud.fechar_menu_de_acoes()
		await _esperar(0.3)
	quit()
