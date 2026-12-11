extends SceneTree
## Grava os GLBs das cercas (assets/models/cercas/cerca_<estilo>.glb) a partir
## de ModeloDeCerca: a peça inteira de 2 m, para a vitrine da loja, as fotos e
## o laboratório de modelos. No terreno o jogo monta a peça por código (para
## poder dividir os postes), então o GLB é só a cara dela na loja.
##
##   godot --headless --path . -s tools/modelos/gerar_cercas.gd
## (depois rode `godot --headless --path . --import` para o Godot importar).

const PASTA := "res://assets/models/cercas"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PASTA))
	for estilo: String in ModeloDeCerca.ESTILOS:
		var material := StandardMaterial3D.new()
		material.albedo_texture = ModeloDeCerca.textura(estilo)
		var malha := ModeloDeCerca.malha_da_peca(estilo)
		malha.surface_set_material(0, material)
		var raiz := Node3D.new()
		raiz.name = "cerca_" + estilo
		var no := MeshInstance3D.new()
		no.name = "Cerca"
		no.mesh = malha
		raiz.add_child(no)
		no.owner = raiz
		var documento := GLTFDocument.new()
		var estado := GLTFState.new()
		var erro := documento.append_from_scene(raiz, estado)
		if erro == OK:
			erro = documento.write_to_filesystem(estado, "%s/cerca_%s.glb" % [PASTA, estilo])
		print("cerca_%s: %s" % [estilo, "ok" if erro == OK else error_string(erro)])
		raiz.free()
	quit()
