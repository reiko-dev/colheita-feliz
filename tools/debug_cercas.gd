extends SceneTree
## Abre o jogo SEM servidor (offline, save próprio) com moedas sobrando e
## alguns canteiros, para testar as cercas à mão. Não mexe na conta real.
##
##   godot --path . -s tools/debug_cercas.gd
##
## Para começar do zero, apague o save: `-- --novo`.

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://debug_cercas.json"


func _init() -> void:
	var novo := "--novo" in OS.get_cmdline_user_args() or not FileAccess.file_exists(SAVE)
	if novo:
		LocalSaveRepository.new(SAVE).apagar()
	var cena: Node = (load(CENA) as PackedScene).instantiate()
	cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE, "--offline"]))
	root.add_child(cena)
	await create_timer(0.5).timeout
	var fazenda: Farm = cena.get("_fazenda")
	fazenda.moedas = maxi(fazenda.moedas, 1000000)
	if novo:
		for canto in [Vector2i(2, 2), Vector2i(8, 2), Vector2i(12, 2)]:
			fazenda.colocar_terra(canto, 0.0)
			cena.call("_animar_terra", canto, true)
		for i in 10:
			fazenda.comprar_objeto("cerca_branca", 0.0)
	cena.call("_sincronizar_objetos")
	cena.call("_atualizar_interface")
	cena.call("_salvar")
