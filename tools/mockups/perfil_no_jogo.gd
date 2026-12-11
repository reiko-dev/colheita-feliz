extends SceneTree
## Captura o perfil novo (E5) no jogo: normal e com falha de sincronia.
## Uso: godot --path . --rendering-driver opengl3 --windowed --resolution 1920x1080 \
##        -s tools/mockups/perfil_no_jogo.gd -- --fotos=<pasta>

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://mockup_perfil.json"
var _fotos := "/tmp/perfil"


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fotos="):
			_fotos = a.trim_prefix("--fotos=")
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
	root.add_child(cena)
	await create_timer(0.8).timeout
	var hud: FarmHud = cena.get("_hud")
	var perfil := hud.find_child("Perfil", true, false) as PerfilDoJogador
	hud.definir_conta(true, "Reiko", false)
	perfil.mostrar_nivel(8, 1800, 12800)
	hud.definir_salvamento("salvo")
	await create_timer(0.3).timeout
	await _foto("01-perfil-normal")
	hud.definir_salvamento("sem_conexao", 3)
	await create_timer(PerfilDoJogador.ESPERA_DO_AVISO + 0.5).timeout
	perfil.mostrar_nivel(8, 1800, 12800)
	await _foto("02-perfil-sem-conexao")
	hud.definir_conta(true, "", true)
	perfil.mostrar_nivel(23, 31200, 45000)
	hud.definir_salvamento("salvo")
	await create_timer(0.3).timeout
	await _foto("03-convidado-nivel-23")
	perfil.usar_moldura("iniciante")
	hud.definir_conta(true, "Reiko", false)
	perfil.mostrar_nivel(2, 40, 120)
	await create_timer(0.3).timeout
	await _foto("04-moldura-iniciante")
	hud.definir_salvamento("sem_conexao", 1)
	await create_timer(PerfilDoJogador.ESPERA_DO_AVISO + 0.5).timeout
	perfil.mostrar_nivel(2, 40, 120)
	await _foto("05-iniciante-sem-conexao")
	quit()
