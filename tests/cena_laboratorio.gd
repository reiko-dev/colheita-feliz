extends SceneTree
## Teste do laboratório de modelos 3D: abre a cena, confere a lista, passa por
## todos os modos de cor e sobreposições em alguns modelos, confere a análise
## de malha num cubo com buraco conhecido e roda "Analisar todos".
##
## Uso, depois de importar o projeto uma vez:
##   godot --headless --path . -s tests/cena_laboratorio.gd
## Com `-- --fotos=<pasta>` (e sem --headless) salva capturas.
## Sai com código 1 se alguma verificação falhar.

const CENA := "res://game/testes/laboratorio/laboratorio_de_modelos.tscn"

var _total := 0
var _falhas := 0
var _fotos := ""


func _init() -> void:
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--fotos="):
			_fotos = argumento.trim_prefix("--fotos=")
	_rodar()


func _conferir(condicao: bool, descricao: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		printerr("FALHOU: %s" % descricao)


func _quadros(n: int) -> void:
	for i in n:
		await process_frame


func _foto(lab: Node, nome: String) -> void:
	if _fotos == "":
		return
	await _quadros(4)
	await lab.salvar_foto("%s/%s.png" % [_fotos, nome])


func _testar_analise() -> void:
	# Cubo de 12 triângulos, fechado: nenhuma borda.
	var caixa := BoxMesh.new()
	var arrays := caixa.surface_get_arrays(0)
	var cubo := ArrayMesh.new()
	cubo.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var fechado := AnaliseDeMalha.superficie(cubo, 0)
	_conferir(int(fechado["triangulos"]) == 12, "cubo tem 12 triângulos (%s)" % fechado["triangulos"])
	_conferir(int(fechado["arestas_de_borda"]) == 0, "cubo fechado sem borda (%s)" % fechado["arestas_de_borda"])
	_conferir(int(fechado["vertices_unicos"]) == 8, "cubo soldado tem 8 posições (%s)" % fechado["vertices_unicos"])
	_conferir(int(fechado["pedacos"]) == 1, "cubo é um pedaço só")

	# Tira os 2 últimos triângulos (uma face): buraco de 4 arestas.
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	arrays[Mesh.ARRAY_INDEX] = indices.slice(0, indices.size() - 6)
	var aberto := ArrayMesh.new()
	aberto.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var furado := AnaliseDeMalha.superficie(aberto, 0, true)
	_conferir(int(furado["arestas_de_borda"]) == 4, "cubo sem uma face tem 4 arestas de borda (%s)" % furado["arestas_de_borda"])
	_conferir((furado["linhas_borda"] as PackedInt32Array).size() == 8, "arame tem as 4 arestas de borda")
	_conferir(not AnaliseDeMalha.avisos(furado.merged({"tem_uv": true, "tem_normais": true, "farelos": 0}), 0).is_empty(), "buraco gera aviso")


func _rodar() -> void:
	await _quadros(2)
	_testar_analise()

	var lab: Node = (load(CENA) as PackedScene).instantiate()
	root.add_child(lab)
	await _quadros(3)
	var caminhos: Array = lab.get("_caminhos")
	_conferir(caminhos.size() >= 40, "lista os GLBs de assets/models (%d)" % caminhos.size())
	_conferir(String(lab.get("_caminho")).ends_with("milho_maduro.glb"), "abre o milho maduro de início")

	var milho: Dictionary = lab.get("_analises")[lab.get("_caminho")]
	_conferir(int(milho["triangulos"]) > 100, "milho tem triângulos (%s)" % milho["triangulos"])
	_conferir(bool(milho["tem_cor"]), "milho tem a máscara de vento em COLOR_0")
	var caixa: AABB = lab.call("_caixa_no_mundo")
	_conferir(absf(caixa.size.y - 1.45) < 0.01, "milho maduro na altura do jogo, 1,45 m (%.3f)" % caixa.size.y)
	_conferir(absf(caixa.position.y) < 0.001, "base do milho no chão (%.4f)" % caixa.position.y)
	await _foto(lab, "01-milho-como-no-jogo")

	for modo in range(0, 7):
		lab.mudar_modo(modo)
		await _quadros(2)
	lab.mudar_modo(2)
	lab.alternar("arame")
	await _quadros(2)
	_conferir((lab.get("_arames") as Array).size() > 0, "arame criado")
	await _foto(lab, "02-milho-argila-e-arame")
	lab.alternar("arame")

	lab.abrir("res://assets/models/celeiro/celeiro_1.glb")
	lab.mudar_modo(0)
	lab.alternar("costas")
	lab.alternar("referencia")
	await _quadros(2)
	await _foto(lab, "03-celeiro-faces-de-tras-e-fazendeiro")
	lab.alternar("costas")
	lab.alternar("referencia")

	lab.abrir("res://assets/models/trigo/trigo.glb")
	lab.mudar_modo(4)
	lab.call("_aplicar_vista", 7)
	await _foto(lab, "04-trigo-mascara-de-vento")
	lab.mudar_modo(3)
	lab.alternar("normais")
	lab.call("_aplicar_vista", 1)
	lab.set("_distancia", float(lab.get("_distancia")) * 0.35)
	await _quadros(2)
	_conferir((lab.get("_normais") as Array).size() > 0, "normais criadas")
	await _foto(lab, "05-trigo-normais-de-perto")
	lab.alternar("normais")

	lab.abrir("res://assets/models/objetos/poco.glb")
	lab.mudar_escala(2)
	lab.mudar_modo(5)
	lab.alternar("arame")
	lab.alternar("escuro")
	lab.call("_aplicar_vista", 2)
	await _quadros(2)
	var cru: AABB = lab.call("_caixa_no_mundo")
	_conferir(cru.position.y < 0.0, "escala crua mostra a origem do arquivo no meio (%.3f)" % cru.position.y)
	await _foto(lab, "06-poco-cru-uv-arame-fundo-escuro")
	lab.alternar("arame")
	lab.alternar("escuro")
	lab.mudar_escala(0)

	lab.abrir("res://assets/models/personagem/fazendeiro.glb")
	lab.mudar_modo(1)
	var animacoes: OptionButton = lab.get("_botao_animacao")
	_conferir(animacoes.item_count > 1, "fazendeiro lista as animações (%d)" % (animacoes.item_count - 1))
	if animacoes.item_count > 1:
		lab.call("_tocar_animacao", 1)
	lab.alternar("arame")
	lab.call("_aplicar_vista", 4)
	await _quadros(10)
	await _foto(lab, "07-fazendeiro-arame")
	lab.alternar("arame")

	var relatorio: String = await lab.analisar_todos()
	_conferir(FileAccess.file_exists(relatorio), "relatório CSV gravado")
	var texto := FileAccess.get_file_as_string(relatorio)
	_conferir(texto.split("\n", false).size() == caminhos.size() + 1, "relatório tem uma linha por modelo")
	if _fotos != "":
		DirAccess.copy_absolute(relatorio, _fotos.path_join("relatorio_malhas.csv"))
	lab.abrir("res://assets/models/milho/milho_maduro.glb")
	lab.mudar_modo(1)
	await _foto(lab, "08-lista-depois-de-analisar")

	lab.queue_free()
	await _quadros(2)
	print("Laboratório: %d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)
