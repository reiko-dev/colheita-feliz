extends SceneTree
## Mede o custo de desenho da cena em três tamanhos de fazenda (partida nova,
## quintal cheio e os quintais vizinhos cheios) e diz quanto cada coisa pesa:
## desliga uma de cada vez (suavização, sombra, resolução, chão) e mede de novo.
##
## Uso (precisa de janela; no contêiner, com xvfb-run):
##   godot --path . --rendering-driver opengl3 --resolution 1280x720 -s tests/medir_desempenho.gd
## Opções, depois de `--`:
##   --sem-lote        cada planta se desenha sozinha, para comparar
##   --so=grande       mede só um cenário (nova, quintal ou grande)
##   --rapido          só os contadores, sem desligar nada
##   --qualidade=N     força o nível de qualidade (ver Qualidade)
##   --cultura=trigo   todos os canteiros com a mesma cultura, madura
##   --crescendo       todos na metade do crescimento; --so-terra, sem plantar
##   --sem-arar        com --so-terra, todos os canteiros colhidos (barro claro)
##   --mapa-inteiro    no cenário grande, compra todos os terrenos do mapa
##
## O contêiner desenha por software (llvmpipe): os quadros por segundo daqui
## servem para comparar uma medição com a outra, não para dizer como o jogo
## roda num aparelho. Chamadas de desenho e triângulos valem em qualquer lugar.

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://medir_desempenho.json"
const CULTURAS := ["milho", "alface", "rabanete", "cenoura", "tomate", "batata", "morango", "abobora", "trigo", "arroz"]

var _cena: Node
var _argumentos: PackedStringArray


func _init() -> void:
	_argumentos = OS.get_cmdline_user_args()
	CropPlant.desenhar_em_lote = not _argumentos.has("--sem-lote")
	LocalSaveRepository.new(SAVE).apagar()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_rodar()


func _opcao(nome: String, padrao: String = "") -> String:
	for argumento in _argumentos:
		if argumento.begins_with("--%s=" % nome):
			return argumento.trim_prefix("--%s=" % nome)
	return padrao


func _abrir() -> void:
	var lista := PackedStringArray(["--save=" + SAVE])
	if _opcao("qualidade") != "":
		lista.append("--qualidade=" + _opcao("qualidade"))
	_cena = (load(CENA) as PackedScene).instantiate()
	_cena.set_meta("argumentos_de_teste", lista)
	root.add_child(_cena)
	await create_timer(0.5).timeout
	if _cena.has_method("_pular_tutorial"):
		_cena.call("_pular_tutorial")


func _fechar() -> void:
	_cena.call("_salvar")
	_cena.queue_free()
	await create_timer(0.3).timeout


## Quadros por segundo e milissegundos de lógica por quadro, em `segundos`.
func _cronometrar(segundos: float) -> Array:
	await process_frame
	var inicio := Time.get_ticks_usec()
	var quadros := 0
	var logica := 0.0
	while Time.get_ticks_usec() - inicio < int(segundos * 1000000.0):
		await process_frame
		quadros += 1
		logica += Performance.get_monitor(Performance.TIME_PROCESS)
	var passou := float(Time.get_ticks_usec() - inicio) / 1000000.0
	return [float(quadros) / passou, logica / float(maxi(quadros, 1)) * 1000.0]


func _contadores() -> String:
	return "%d chamadas, %d objetos, %d mil triângulos, %.0f MB de vídeo" % [
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		roundi(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0,
	]


func _linha(nome: String) -> void:
	var medida: Array = await _cronometrar(2.5)
	print("  %-34s %6.1f qps  lógica %.2f ms  | %s" % [nome, medida[0], medida[1], _contadores()])


func _medir(nome: String) -> void:
	await create_timer(3.0).timeout
	var campo: CampoDePlantas = _cena.get("_campo")
	print("\n== %s: %d plantas em %d lotes ==" % [nome, campo.quantas(), campo.lotes()])
	var suporte: Object = _cena.get("_suporte_da_camera")
	print("  distância da câmera: %.0f m, sombra das plantas %s" % [suporte.call("distancia"), "ligada" if campo.com_sombra() else "desligada"])
	if _argumentos.has("--vento-das-plantas"):
		_cena.set_meta("sombra_das_plantas_fixa", true)
		campo.definir_vento(true)
		await _linha("com o vento das plantas")
		campo.definir_vento(false)
		await _linha("sem o vento das plantas")
		_cena.remove_meta("sombra_das_plantas_fixa")
	if _argumentos.has("--sombra-das-plantas"):
		# Compara a mesma vista com e sem a sombra das plantas.
		_cena.set_meta("sombra_das_plantas_fixa", true)
		campo.definir_sombra(true)
		await _linha("com a sombra das plantas")
		campo.definir_sombra(false)
		await _linha("sem a sombra das plantas")
		_cena.remove_meta("sombra_das_plantas_fixa")
	await _linha("câmera padrão")
	if _argumentos.has("--pecas-de-longe"):
		# A mesma vista de longe com os pés e com uma peça por canteiro.
		for _i in 2:
			suporte.call("aproximar", 1.6)
		await create_timer(1.5).timeout
		_cena.set_meta("sombra_das_plantas_fixa", true)
		var titulo := "a %.0f m" % float(suporte.call("distancia"))
		campo.definir_de_longe(false)
		await _linha(titulo + ", com os pés")
		if _opcao("foto") != "":
			root.get_texture().get_image().save_png(_opcao("foto") + "_pes.png")
		campo.definir_de_longe(true)
		await _linha(titulo + ", com as peças (%d)" % campo.pecas())
		if _opcao("foto") != "":
			root.get_texture().get_image().save_png(_opcao("foto") + "_pecas.png")
		return
	if _argumentos.has("--teto-de-longe"):
		# Quanto se ganharia, no máximo, trocando as plantas por outra coisa
		# de longe: a mesma vista sem planta nenhuma.
		for passos: int in [0, 2, 2]:
			for _i in passos:
				suporte.call("aproximar", 1.6)
			await create_timer(1.5).timeout
			var titulo := "a %.0f m" % float(suporte.call("distancia"))
			await _linha(titulo + ", com as plantas")
			campo.visible = false
			await _linha(titulo + ", sem as plantas")
			campo.visible = true
		return
	var foto := _opcao("foto")
	if foto != "":
		# Para comparar a olho o antes e o depois de uma mudança de malha.
		root.get_texture().get_image().save_png(foto + "_padrao.png")
		for _i in 2:
			suporte.call("aproximar", 0.6)
		await create_timer(1.5).timeout
		await _linha("câmera a meio caminho (%.0f m)" % float(suporte.call("distancia")))
		root.get_texture().get_image().save_png(foto + "_meio.png")
		for _i in 2:
			suporte.call("aproximar", 0.6)
		await create_timer(1.5).timeout
		await _linha("câmera mais perto")
		root.get_texture().get_image().save_png(foto + "_perto.png")
		for _i in 4:
			suporte.call("aproximar", 1.0 / 0.6)
		await create_timer(1.5).timeout
	if _argumentos.has("--rapido"):
		return
	var tela := root
	var sol: DirectionalLight3D = _cena.get("_sol")
	var msaa := tela.msaa_3d
	tela.msaa_3d = Viewport.MSAA_DISABLED
	await _linha("sem suavização (MSAA)")
	tela.msaa_3d = msaa
	var sombra := sol.shadow_enabled
	sol.shadow_enabled = false
	await _linha("sem sombra")
	sol.shadow_enabled = sombra
	var escala := tela.scaling_3d_scale
	tela.scaling_3d_scale = escala * 0.5
	await _linha("metade da resolução 3D")
	tela.scaling_3d_scale = escala
	var chao := _cena.get_node_or_null("Chao") as MeshInstance3D
	if chao != null:
		var material := chao.material_override
		var liso := StandardMaterial3D.new()
		liso.albedo_color = Color(0.41, 0.67, 0.27)
		chao.material_override = liso
		await _linha("chão de uma cor só")
		chao.material_override = material
	var hud := _cena.get("_hud") as CanvasItem
	if hud != null:
		hud.visible = false
		await _linha("sem a interface")
		hud.visible = true
	for _i in 12:
		suporte.call("aproximar", 1.6)
	await create_timer(1.5).timeout
	await _linha("câmera no afastamento máximo")
	for _i in 30:
		suporte.call("aproximar", 0.6)
	await create_timer(1.5).timeout
	await _linha("câmera no zoom máximo")


## Enche de canteiros maduros (e alguns crescendo) tudo o que é do jogador.
func _plantar_tudo() -> int:
	var fazenda: Farm = _cena.get("_fazenda")
	var agora: float = _cena.get("_relogio")
	var passo := fazenda.tamanho_do_canteiro
	var area := fazenda.limites_da_area()
	var upc := fazenda.unidades_por_casa
	var canteiros := 0
	for y in range(area.position.y * upc, area.end.y * upc, passo.y):
		for x in range(area.position.x * upc, area.end.x * upc, passo.x):
			var canto := Vector2i(x, y)
			if not fazenda.colocar_terra(canto, agora).get("ok", false):
				continue
			var cultura: String = _opcao("cultura", CULTURAS[canteiros % CULTURAS.size()])
			fazenda.sementes[cultura] = 99
			# Um em cada cinco ainda está crescendo. Com --cultura, todos
			# maduros; com --crescendo, todos na metade do caminho.
			var quando := agora - (20.0 if canteiros % 5 == 4 and _opcao("cultura") == "" else 1000000.0)
			if _argumentos.has("--crescendo"):
				quando = agora - float(fazenda._culturas[cultura].get("tempo_crescimento_s", 60.0)) * 0.5
			if _argumentos.has("--so-terra"):
				if _argumentos.has("--sem-arar"):
					fazenda._casas[canto]["sem_arar"] = true
				canteiros += 1
				continue
			if fazenda.plantar(canto, cultura, quando).get("ok", false):
				canteiros += 1
	return canteiros


func _rodar() -> void:
	await process_frame
	var so := _opcao("so")
	print("Tela: %s" % [root.size])
	await _abrir()
	if so == "" or so == "nova":
		await _medir("Partida nova")
	var fazenda: Farm = _cena.get("_fazenda")
	fazenda.moedas = 2000000000
	fazenda.nivel = 40
	if so == "" or so == "quintal":
		var canteiros := _plantar_tudo()
		await _fechar()
		await _abrir()
		await _medir("Quintal cheio (%d canteiros)" % canteiros)
	if so == "" or so == "grande":
		fazenda = _cena.get("_fazenda")
		fazenda.moedas = 2000000000
		fazenda.nivel = 40
		var ids: Array = ["leste", "sul", "oeste", "norte", "nordeste", "sudeste", "sudoeste", "noroeste"]
		if _argumentos.has("--mapa-inteiro"):
			ids = fazenda.terrenos_a_venda()
		# Um terreno só pode ser comprado encostado no que já é do jogador.
		for _volta in 6:
			for id: String in ids:
				fazenda.comprar_terreno(id, _cena.get("_relogio"))
			if _argumentos.has("--mapa-inteiro"):
				ids = fazenda.terrenos_a_venda()
		var canteiros := _plantar_tudo()
		await _fechar()
		await _abrir()
		await _medir("Quintais vizinhos cheios (%d canteiros a mais)" % canteiros)
	LocalSaveRepository.new(SAVE).apagar()
	quit(0)
