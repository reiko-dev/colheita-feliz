extends SceneTree
## Canteiros encostados com a linha de grama na emenda (e sem, para comparar). Tira as
## mesmas fotos (geral e perto) para cada estilo, com canteiros arados vazios,
## plantados e colhidos (precisam ser arados de novo).
##
##   godot --path . --rendering-driver opengl3 --script res://tests/foto_canteiros_separados.gd -- --fotos=/pasta [--so=A]

const CENA := "res://game/testes/teste_inicio.tscn"

const ESTILOS := {
	"0-sem-emenda": {"emenda": 0.0},
	"emenda-12cm": {"emenda": 0.06},
}

var _fotos := ""
var _so := ""
var _cena: Node


func _init() -> void:
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--fotos="):
			_fotos = argumento.trim_prefix("--fotos=")
		if argumento.begins_with("--so="):
			_so = argumento.trim_prefix("--so=")
	_rodar()


func _esperar(segundos: float) -> void:
	await create_timer(segundos).timeout


func _foto(nome: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_fotos, nome])


func _abrir(save: String, estilo: Dictionary) -> void:
	_cena = (load(CENA) as PackedScene).instantiate()
	_cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + save] + Array(OS.get_cmdline_user_args()).filter(func(a): return a.begins_with("--qualidade="))))
	root.add_child(_cena)
	await _esperar(0.5)
	var material: ShaderMaterial = _cena.get("_material_do_chao")
	material.set_shader_parameter("emenda", estilo["emenda"])


func _rodar() -> void:
	for nome: String in ESTILOS:
		if _so != "" and not nome.begins_with(_so):
			continue
		var save := "user://foto_canteiros_%s.json" % nome
		LocalSaveRepository.new(save).apagar()
		await _abrir(save, ESTILOS[nome])
		_cena.call("_pular_tutorial")
		var fazenda: Farm = _cena.get("_fazenda")
		var agora: float = _cena.get("_relogio")
		for cultura in ["milho", "cenoura", "abobora", "alface"]:
			fazenda.sementes[cultura] = 50
		# Duas fileiras de 4 canteiros encostados e um encostado só em parte.
		for y in [8, 12]:
			for x in [0, 4, 8, 12]:
				fazenda.colocar_terra(Vector2i(x, y), agora)
		fazenda.colocar_terra(Vector2i(2, 16), agora)
		for canto: Vector2i in [Vector2i(8, 8), Vector2i(4, 12)]:
			fazenda.plantar(canto, "milho", agora - 99999.0)
			fazenda.colher(canto, agora)
		fazenda.plantar(Vector2i(0, 8), "milho", agora - 99999.0)
		fazenda.plantar(Vector2i(8, 12), "cenoura", agora - 20.0)
		fazenda.plantar(Vector2i(12, 8), "abobora", agora - 99999.0)
		fazenda.plantar(Vector2i(2, 16), "alface", agora - 99999.0)
		_cena.call("_salvar")
		_cena.queue_free()
		await _esperar(0.3)
		await _abrir(save, ESTILOS[nome])
		_cena.call("_pular_tutorial")
		(_cena.get("_fazendeiro") as Node3D).position = Vector3(9.0, 0.0, 1.0)
		var rig: Object = _cena.get("_suporte_da_camera")
		rig.call("centralizar", true)
		await _esperar(1.5)
		await _foto("%s-1-geral" % nome)
		rig.call("aproximar", 0.45)
		await _esperar(1.5)
		await _foto("%s-2-perto" % nome)
		# De cima, com câmera ortográfica, para ver se terra, barro ou planta
		# passam da linha entre os canteiros.
		var cima := Camera3D.new()
		cima.projection = Camera3D.PROJECTION_ORTHOGONAL
		cima.size = 6.0
		(_cena as Node).add_child(cima)
		cima.global_position = Vector3(4.0, 20.0, 6.0)
		cima.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		cima.make_current()
		await _esperar(0.6)
		await _foto("%s-3-de-cima" % nome)
		cima.size = 2.4
		cima.global_position = Vector3(4.0, 20.0, 6.0)
		await _esperar(0.4)
		await _foto("%s-4-de-cima-perto" % nome)
		_cena.queue_free()
		await _esperar(0.3)
	if _so == "" or _so == "culturas":
		await _culturas_maduras()
	quit()


## Todas as culturas maduras, encostadas, vistas de cima: mostra se alguma
## planta passa da linha de grama para o canteiro vizinho.
func _culturas_maduras() -> void:
	var save := "user://foto_canteiros_culturas.json"
	LocalSaveRepository.new(save).apagar()
	await _abrir(save, {"emenda": 0.06})
	_cena.call("_pular_tutorial")
	var fazenda: Farm = _cena.get("_fazenda")
	var agora: float = _cena.get("_relogio")
	var culturas := ["milho", "alface", "rabanete", "cenoura", "tomate", "batata", "morango", "trigo", "abobora", "arroz"]
	for i in culturas.size():
		var canto := Vector2i(i % 4 * 4, 4 + i / 4 * 4)
		fazenda.sementes[culturas[i]] = 5
		fazenda.colocar_terra(canto, agora)
		fazenda.plantar(canto, culturas[i], agora - 999999.0)
	_cena.call("_salvar")
	_cena.queue_free()
	await _esperar(0.3)
	await _abrir(save, {"emenda": 0.06})
	_cena.call("_pular_tutorial")
	(_cena.get("_fazendeiro") as Node3D).position = Vector3(12.0, 0.0, 1.0)
	var cima := Camera3D.new()
	cima.projection = Camera3D.PROJECTION_ORTHOGONAL
	cima.size = 7.5
	(_cena as Node).add_child(cima)
	cima.global_position = Vector3(4.0, 20.0, 5.0)
	cima.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	cima.make_current()
	await _esperar(1.0)
	await _foto("culturas-maduras-de-cima")
