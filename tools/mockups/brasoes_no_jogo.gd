extends SceneTree
## Compara versões do brasão do nível no perfil do jogo: uma linha por
## moldura, a de hoje e as versões novas lado a lado, sobre a grama.
## Uso: godot --path . --rendering-driver opengl3 --windowed --resolution 1920x1080 \
##        -s tools/mockups/brasoes_no_jogo.gd -- --pasta=<pngs> --foto=<arquivo.png>
## Na pasta: <moldura>_brasao_v1.png ... v4.png (512x640, fundo transparente).

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://mockup_brasoes.json"
## Versões com o miolo escuro, onde o número fica claro.
const NUMERO_CLARO := ["iniciante_brasao_v3", "natal_brasao_v3"]
var _pasta := "/tmp/brasoes"
var _foto := "/tmp/brasoes/comparacao-no-jogo.png"


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pasta="):
			_pasta = a.trim_prefix("--pasta=")
		if a.begins_with("--foto="):
			_foto = a.trim_prefix("--foto=")
	LocalSaveRepository.new(SAVE).apagar()
	_rodar()


func _perfil(moldura: String, versao: String) -> PerfilDoJogador:
	var perfil := PerfilDoJogador.new()
	perfil.usar_moldura(moldura)
	perfil.mostrar_nome("Reiko", false)
	perfil.mostrar_nivel(8, 1800, 12800)
	if versao != "":
		var imagem := Image.load_from_file("%s/%s.png" % [_pasta, versao])
		var brasao := perfil.find_child("Brasao", true, false) as TextureRect
		brasao.texture = ImageTexture.create_from_image(imagem)
		if versao in NUMERO_CLARO:
			var numero := brasao.get_child(0) as Label
			numero.add_theme_color_override("font_color", Color("fff6e7"))
	return perfil


func _rodar() -> void:
	await process_frame
	var cena := (load(CENA) as PackedScene).instantiate()
	cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE]))
	root.add_child(cena)
	await create_timer(0.8).timeout
	var hud: FarmHud = cena.get("_hud")
	hud.visible = false
	var camada := CanvasLayer.new()
	camada.layer = 50
	root.add_child(camada)
	var fundo := ColorRect.new()
	fundo.color = Color(0.0, 0.0, 0.0, 0.0)
	camada.add_child(fundo)
	var grade := GridContainer.new()
	grade.columns = 5
	grade.add_theme_constant_override("h_separation", 8)
	grade.add_theme_constant_override("v_separation", 40)
	grade.position = Vector2(10, 30)
	grade.scale = Vector2(0.82, 0.82)
	camada.add_child(grade)
	for moldura: String in ["iniciante", "natal"]:
		for i in 5:
			var versao := "" if i == 0 else "%s_brasao_v%d" % [moldura, i]
			var coluna := VBoxContainer.new()
			coluna.add_theme_constant_override("separation", 2)
			var rotulo := Pecas.rotulo_no_escuro(("%s hoje" % moldura.capitalize()) if i == 0 else ("%s v%d" % [moldura.capitalize(), i]), 16)
			coluna.add_child(rotulo)
			var perfil := _perfil(moldura, versao)
			var caixa := Control.new()
			caixa.custom_minimum_size = perfil.custom_minimum_size
			caixa.add_child(perfil)
			coluna.add_child(caixa)
			grade.add_child(coluna)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_foto)
	quit()
