extends SceneTree
## Tira as fotos das culturas (uma por fase) e das construções e guarda em
## assets/ui/fotos/. O jogo usa essas fotos nas miniaturas da loja, no cursor
## de plantio e nos selos de colheita, em vez de fotografar os modelos toda
## vez que abre.
##
## Rode de novo sempre que um modelo, uma altura de fase ou o shader das
## plantas mudar, e ao criar uma cultura ou construção:
##   godot --path . --rendering-driver opengl3 -s tools/gerar_fotos.gd
## (precisa de janela; no contêiner, com xvfb-run). Depois, `godot --headless
## --path . --import` para o projeto enxergar as fotos novas.
## O que não tiver foto aqui continua sendo fotografado na abertura do jogo.

const CAMINHO_CULTURAS := "res://data/culturas.json"


func _init() -> void:
	_rodar()


func _ler(caminho: String) -> Dictionary:
	var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	return dados if typeof(dados) == TYPE_DICTIONARY else {}


func _rodar() -> void:
	await process_frame
	var culturas := _ler(CAMINHO_CULTURAS)
	var fazenda := Farm.new(Regras.jogo(), culturas)
	var fotografo := CropSnapshot.new()
	root.add_child(fotografo)
	var feitas := 0
	for tipo: String in fazenda.tipos_de_objeto():
		var foto := await fotografo.fotografar_objeto(fazenda.dados_do_objeto(tipo))
		if foto != null:
			feitas += _guardar(foto, CropSnapshot.caminho_da_foto_do_objeto(tipo))
	for id: String in culturas:
		var cultura: Dictionary = culturas[id]
		var fotos := await fotografo.fotografar(cultura, CropSnapshot.progressos_das_fotos(cultura))
		for fase in fotos.size():
			feitas += _guardar(fotos[fase], CropSnapshot.caminho_da_foto_da_cultura(id, fase))
	print("%d fotos guardadas em %s" % [feitas, CropSnapshot.PASTA_DAS_FOTOS])
	quit(0)


func _guardar(foto: Texture2D, caminho: String) -> int:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(caminho.get_base_dir()))
	var erro := foto.get_image().save_png(ProjectSettings.globalize_path(caminho))
	if erro != OK:
		push_error("Não consegui guardar %s" % caminho)
		return 0
	return 1
