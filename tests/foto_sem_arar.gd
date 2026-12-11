extends SceneTree
## PROPOSTA: fotos das variações de canteiro que precisa ser arado de novo.
##   godot --path . --script res://tests/foto_sem_arar.gd -- --fotos=/pasta

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://foto_sem_arar.json"
const NOMES := ["0-hoje", "1-lisa-clara", "2-seca-rachada", "3-palhada", "4-mato-voltando", "5-mista", "6-a1-creme", "7-a2-barro-quente", "8-a3-granulada", "9-a4-sulco-fantasma", "10-a5-bordas-macias"]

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


const PLANTADOS := {Vector2i(0, 8): ["milho", 99999.0], Vector2i(8, 12): ["cenoura", 20.0], Vector2i(12, 8): ["abobora", 99999.0]}
const SEM_ARAR := [Vector2i(8, 8), Vector2i(0, 12), Vector2i(4, 12), Vector2i(12, 12)]


func _rodar() -> void:
	await _abrir()
	_cena.call("_pular_tutorial")
	var fazenda: Farm = _cena.get("_fazenda")
	var agora: float = _cena.get("_relogio")
	for c in fazenda.sementes.keys():
		fazenda.sementes[c] = 50
	for cultura in ["milho", "cenoura", "abobora"]:
		fazenda.sementes[cultura] = 50
	for y in [8, 12]:
		for x in [0, 4, 8, 12]:
			print(Vector2i(x, y), fazenda.colocar_terra(Vector2i(x, y), agora))
	for canto: Vector2i in PLANTADOS:
		print(fazenda.plantar(canto, PLANTADOS[canto][0], agora - PLANTADOS[canto][1]))
	_cena.call("_salvar")
	_cena.queue_free()
	await _esperar(0.3)
	await _abrir()
	_cena.call("_pular_tutorial")
	(_cena.get("_fazendeiro") as Node3D).position = Vector3(9.0, 0.0, 1.0)
	var rig: Object = _cena.get("_suporte_da_camera")
	rig.call("centralizar", true)
	for canto: Vector2i in SEM_ARAR:
		_cena.call("_pintar_sem_arar", canto, 1.0)
	var material: ShaderMaterial = _cena.get("_material_do_chao")
	await _esperar(1.5)
	for i in NOMES.size():
		material.set_shader_parameter("variante_sem_arar", NOMES[i].split("-")[0].to_int())
		await _esperar(0.3)
		await _foto("geral-" + NOMES[i])
	rig.call("aproximar", 0.45)
	await _esperar(1.5)
	for i in NOMES.size():
		material.set_shader_parameter("variante_sem_arar", NOMES[i].split("-")[0].to_int())
		await _esperar(0.3)
		await _foto("perto-" + NOMES[i])
	quit()
