extends SceneTree
## Captura a janela de molduras e o perfil com cada moldura.
## Uso: godot --path . --rendering-driver opengl3 --windowed --resolution 1920x1080 \
##        -s tools/mockups/molduras_no_jogo.gd -- --fotos=<pasta> [--so-iniciante]

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://mockup_molduras.json"
var _fotos := "/tmp/molduras"
var _todas := true


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fotos="):
			_fotos = a.trim_prefix("--fotos=")
		if a == "--so-iniciante":
			_todas = false
	DirAccess.make_dir_recursive_absolute(_fotos)
	LocalSaveRepository.new(SAVE).apagar()
	_rodar()


func _foto(nome: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_fotos, nome])


func _rodar() -> void:
	await process_frame
	var cena := (load(CENA) as PackedScene).instantiate()
	cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE]))
	# Para a foto: o jogador já ganhou a Colheita e a Natal, mas não a Lenda.
	cena.set_meta("molduras_de_teste", ["colheita", "natal"] if _todas else [])
	root.add_child(cena)
	await create_timer(0.8).timeout
	var hud: FarmHud = cena.get("_hud")
	var perfil := hud.find_child("Perfil", true, false) as PerfilDoJogador
	hud.definir_conta(true, "Reiko", false)
	perfil.mostrar_nivel(8, 1800, 12800)
	hud.definir_salvamento("salvo")
	await create_timer(0.3).timeout
	cena.call("_abrir_molduras")
	await create_timer(0.4).timeout
	await _foto("01-janela-iniciante-em-uso")
	if _todas:
		hud.molduras.tocar("natal")
		await create_timer(0.2).timeout
		await _foto("02-janela-tocou-natal")
		hud.molduras.tocar("lenda")
		await create_timer(0.2).timeout
		await _foto("03-janela-lenda-bloqueada")
		hud.molduras.usar("colheita")
		hud.molduras.tocar("colheita")
		await create_timer(0.2).timeout
		await _foto("04-janela-colheita-em-uso")
		hud.molduras.fechar()
		perfil.mostrar_nivel(8, 1800, 12800)
		await create_timer(0.3).timeout
		await _foto("05-hud-colheita")
		for id: String in ["natal", "lenda"]:
			hud.usar_moldura(id)
			perfil.mostrar_nivel(8, 1800, 12800)
			await create_timer(0.3).timeout
			await _foto("06-hud-" + id)
	quit()
