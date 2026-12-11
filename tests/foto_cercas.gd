extends SceneTree
## Capturas do piloto da cerca branca dentro do jogo.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 1600x900 -s tests/foto_cercas.gd -- --fotos=/tmp/capc

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://cap_cercas.json"
const T := "cerca_branca"

var _fotos := "/tmp/capc"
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
	var hud: Node = _cena.get("_hud")
	# Canteiros: A cercado; B e C lado a lado com cerca contínua embaixo.
	for c in [Vector2i(2, 2), Vector2i(8, 2), Vector2i(12, 2)]:
		print("terra ", c, " ", _f.colocar_terra(c, 0.0))
		_cena.call("_animar_terra", c, true)
	for c in [Vector2i(2, 2), Vector2i(8, 2)]:
		var r := _f.plantar(c, "milho", 0.0)
		if r["ok"]:
			_cena.call("_mostrar_plantio", c, _f.plantado_em(c))
	var pecas := [
		# canteiro A fechado com 4 peças
		Vector3i(2, 2, 0), Vector3i(2, 6, 0), Vector3i(2, 2, 1), Vector3i(6, 2, 1),
		# reta contínua embaixo de B e C + T descendo do meio
		Vector3i(8, 6, 0), Vector3i(12, 6, 0), Vector3i(12, 6, 1),
		# cruz em (6,14)
		Vector3i(2, 14, 0), Vector3i(6, 14, 0), Vector3i(6, 10, 1), Vector3i(6, 14, 1),
		# esquina (L) encostada no depósito
		Vector3i(16, 8, 0), Vector3i(20, 8, 0), Vector3i(16, 8, 1),
		# peça isolada
		Vector3i(14, 18, 0),
	]
	for p in pecas:
		_f.comprar_objeto(T, 0.0)
		var r := _f.colocar_cerca(T, Vector2i(p.x, p.y), p.z, 0.0)
		if not r["ok"]:
			printerr("cerca ", p, " recusada: ", r)
	_cena.call("_sincronizar_objetos")
	var no: CercasDoTerreno = null
	for n in _cena.find_children("*", "CercasDoTerreno", true, false):
		no = n
	if no != null:
		print("postes desenhados: ", no.postes_desenhados(), " camadas: ", no.camadas_em_uso())
	var fazendeiro := _cena.get("_fazendeiro") as Node3D
	fazendeiro.position = Vector3(3.6, 0, 3.4)

	await _foto("01-visao-geral", Vector3(6, 0, 6), 0.55, 52.0, 45.0)
	await _foto("02-canteiro-cercado", Vector3(2.0, 0, 2.0), 0.22, 42.0, 30.0)
	await _foto("03-reta-e-T", Vector3(6.0, 0, 3.6), 0.24, 42.0, 20.0)
	await _foto("04-cruz", Vector3(3.0, 0, 7.0), 0.22, 45.0, 35.0)
	await _foto("05-esquina-no-deposito", Vector3(9.5, 0, 4.4), 0.26, 40.0, 30.0)
	await _foto("06-peca-isolada", Vector3(8.0, 0, 9.0), 0.16, 35.0, 40.0)
	fazendeiro.position = Vector3(1.6, 0, 3.2)
	await _foto("07-escala-fazendeiro", Vector3(1.6, 0, 3.0), 0.11, 18.0, 60.0)

	# Prévia na mão: verde num lugar livre, vermelho cortando o canteiro.
	fazendeiro.position = Vector3(9.5, 0, 10.5)
	_cena.call("_por_na_mao", T, 0, Vector2i(-9999, -9999))
	_cena.set("_ponto_em_foco", Vector2(5.0, 9.0))
	await _foto("08-previa-verde", Vector3(5.0, 0, 8.5), 0.2, 45.0, 30.0)
	_cena.call("_por_na_mao", T, 1, Vector2i(-9999, -9999))
	_cena.set("_ponto_em_foco", Vector2(7.0, 2.0))
	await _foto("09-previa-vermelha", Vector3(6.5, 0, 2.5), 0.24, 45.0, 30.0)
	_cena.call("_sair_da_edicao")
	_cena.call("_abrir_loja")
	(_cena.get("_hud").loja).mostrar_aba("Decoração")
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/10-feirinha-cercas.png" % _fotos)
	quit()


func _foco_em(p: Vector3) -> void:
	await process_frame
	var tela := _rig.camera.unproject_position(p)
	_cena.call("_atualizar_foco", tela)
	await process_frame


func _foto(nome: String, alvo: Vector3, fator: float, inclinacao: float, giro: float) -> void:
	_rig.centralizar(true)
	_rig.set("_ponto_livre", alvo)
	_rig.set("_giro_alvo", deg_to_rad(giro))
	_rig.set("_inclinacao_alvo", deg_to_rad(inclinacao))
	_rig.set("_distancia_alvo", _rig.distancia_alvo() * fator)
	await create_timer(2.0).timeout
	if _cena.get("_na_mao") is Dictionary and not (_cena.get("_na_mao") as Dictionary).is_empty():
		var tela := _rig.camera.unproject_position(Vector3(_cena.get("_ponto_em_foco").x, 0, _cena.get("_ponto_em_foco").y))
		_cena.call("_atualizar_foco", tela)
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_fotos, nome])
	print("foto ", nome)
