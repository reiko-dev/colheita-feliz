extends SceneTree
## PROPOSTA: canteiros encostados separados por uma faixa de grama. Tira as
## mesmas fotos (geral e perto) para cada estilo, com canteiros arados vazios,
## plantados e colhidos (precisam ser arados de novo).
##
##   godot --path . --rendering-driver opengl3 --script res://tests/foto_canteiros_separados.gd -- --fotos=/pasta [--so=A]

const CENA := "res://game/testes/teste_inicio.tscn"

const ESTILOS := {
	"0-atual": {"recuo": 0.0, "raio": 0.0},
	"A-faixa-fina": {"recuo": 0.1, "raio": 0.12, "aba_forca": 0.45},
	"B-faixa-larga": {"recuo": 0.22, "raio": 0.06, "ruido_borda": 0.35, "contorno": 0.9,
			"largura_contorno": 0.2, "clarear_borda": 0.0, "aba_forca": 0.2},
	"C-canteiro-fofo": {"recuo": 0.18, "raio": 0.32, "relevo": 3.0, "ruido_borda": 0.5,
			"clarear_borda": 0.6, "aba_forca": 0.25},
	"D-moldura-batida": {"recuo": 0.2, "raio": 0.14, "batida": 0.38, "ruido_borda": 0.4,
			"clarear_borda": 0.0, "aba_forca": 0.15, "relevo": 1.5},
	"E-organico": {"recuo": 0.16, "raio": 0.55, "ruido_borda": 2.2, "aba_forca": 0.8},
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
	_cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + save]))
	_cena.set("estilo_do_canteiro", estilo)
	root.add_child(_cena)
	await _esperar(0.5)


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
		# Duas fileiras de 4 canteiros encostados e um solto, meia casa à frente.
		for y in [8, 12]:
			for x in [0, 4, 8, 12]:
				fazenda.colocar_terra(Vector2i(x, y), agora)
		fazenda.colocar_terra(Vector2i(17, 10), agora)
		for canto: Vector2i in [Vector2i(8, 8), Vector2i(4, 12)]:
			fazenda.plantar(canto, "milho", agora - 99999.0)
			fazenda.colher(canto, agora)
		fazenda.plantar(Vector2i(0, 8), "milho", agora - 99999.0)
		fazenda.plantar(Vector2i(8, 12), "cenoura", agora - 20.0)
		fazenda.plantar(Vector2i(12, 8), "abobora", agora - 99999.0)
		fazenda.plantar(Vector2i(17, 10), "alface", agora - 99999.0)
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
		_cena.queue_free()
		await _esperar(0.3)
	quit()
