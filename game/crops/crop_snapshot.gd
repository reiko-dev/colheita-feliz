class_name CropSnapshot
extends Node
## Fotografa uma cultura a partir do modelo 3D, com fundo transparente. Serve
## para o cursor de plantio e para as miniaturas da loja: assim não existe
## sprite separado para manter igual ao modelo.

## Tempo para a planta assentar depois da troca de fase, antes da foto.
const ESPERA_S := 0.75
const DIRECAO_DA_CAMERA := Vector3(0.55, 0.42, 1.0)
## As fotos já tiradas ficam no projeto (tools/gerar_fotos.gd): o jogo abre
## sem montar um palco 3D para cada cultura, o que num celular eram dezenas
## de segundos de trancos e todos os modelos na memória de vídeo de uma vez.
## Cultura ou item sem foto pronta continua sendo fotografado na hora.
const PASTA_DAS_FOTOS := "res://assets/ui/fotos/"


static func caminho_da_foto_da_cultura(id: String, fase: int) -> String:
	return "%sculturas/%s_%d.png" % [PASTA_DAS_FOTOS, id, fase]


static func caminho_da_foto_do_objeto(tipo: String) -> String:
	return "%sobjetos/%s.png" % [PASTA_DAS_FOTOS, tipo]


## As fotos prontas das `fases` primeiras fases da cultura, ou lista vazia se
## faltar alguma.
static func fotos_prontas_da_cultura(id: String, fases: int) -> Array[Texture2D]:
	var fotos: Array[Texture2D] = []
	for fase in fases:
		var caminho := caminho_da_foto_da_cultura(id, fase)
		var foto := (load(caminho) as Texture2D) if ResourceLoader.exists(caminho) else null
		if foto == null:
			return []
		fotos.append(foto)
	return fotos


static func foto_pronta_do_objeto(tipo: String) -> Texture2D:
	var caminho := caminho_da_foto_do_objeto(tipo)
	return (load(caminho) as Texture2D) if ResourceLoader.exists(caminho) else null


## O ponto de cada fase em que a foto é tirada: a fase no seu maior tamanho.
static func progressos_das_fotos(cultura: Dictionary) -> Array:
	var fases: Array = cultura.get("fases", [])
	var progressos: Array = []
	for i in fases.size():
		var proxima := 1.0
		if i + 1 < fases.size():
			var seguinte: Dictionary = fases[i + 1]
			proxima = float(seguinte.get("inicio", 1.0)) - 0.02
		progressos.append(proxima)
	return progressos


## Devolve uma textura quadrada por progresso pedido (0.0 a 1.0), na ordem.
func fotografar(cultura: Dictionary, progressos: Array, lado_px: int = 256) -> Array[Texture2D]:
	var fotos: Array[Texture2D] = []
	var duracao := float(cultura.get("tempo_crescimento_s", 15.0))

	var palco := SubViewport.new()
	palco.own_world_3d = true
	palco.transparent_bg = true
	palco.size = Vector2i(lado_px, lado_px)
	palco.msaa_3d = Viewport.MSAA_4X
	palco.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(palco)

	var ambiente := Environment.new()
	ambiente.background_mode = Environment.BG_CLEAR_COLOR
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.ambient_light_color = Color(0.62, 0.68, 0.92)
	ambiente.ambient_light_energy = 0.5

	var sol := DirectionalLight3D.new()
	sol.light_color = Color(1.0, 0.92, 0.78)
	sol.light_energy = 1.15
	sol.rotation_degrees = Vector3(-42.0, 25.0, 0.0)
	palco.add_child(sol)

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.environment = ambiente
	camera.near = 0.1
	camera.far = 50.0
	palco.add_child(camera)

	var planta := CropPlant.new()
	planta.configurar(cultura)
	palco.add_child(planta)

	for progresso: float in progressos:
		# Só a parte acima do chão entra na foto.
		var altura := _altura(cultura, progresso) * (1.0 - _enterrar(cultura, progresso))
		var alvo := Vector3(0.0, altura * 0.5, 0.0)
		# A foto cabe a planta inteira, pela altura ou pela largura, o que for maior.
		var largura := _altura(cultura, progresso) * _largura(cultura, progresso)
		camera.size = maxf(0.3, maxf(altura, largura * 0.8) * 1.3)
		camera.look_at_from_position(alvo + DIRECAO_DA_CAMERA.normalized() * 10.0, alvo, Vector3.UP)

		planta.limpar()
		planta.plantar(-progresso * duracao)
		var passado := 0.0
		while passado < ESPERA_S:
			var delta := get_process_delta_time()
			planta.atualizar(0.0, delta)
			passado += maxf(delta, 0.001)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		fotos.append(ImageTexture.create_from_image(palco.get_texture().get_image()))

	palco.queue_free()
	return fotos


## Foto de uma construção ou decoração (item de data/construcoes.json), ou
## nulo se o item não tem modelo.
func fotografar_objeto(dados: Dictionary, lado_px: int = 256) -> Texture2D:
	var caminho := String(dados.get("modelo", ""))
	var por_codigo := String(dados.get("modelo_por_codigo", "")) == "galinheiro"
	if not por_codigo and (caminho == "" or not ResourceLoader.exists(caminho)):
		return null
	var palco := SubViewport.new()
	palco.own_world_3d = true
	palco.transparent_bg = true
	palco.size = Vector2i(lado_px, lado_px)
	palco.msaa_3d = Viewport.MSAA_4X
	palco.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(palco)

	var ambiente := Environment.new()
	ambiente.background_mode = Environment.BG_CLEAR_COLOR
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.ambient_light_color = Color(0.62, 0.68, 0.92)
	ambiente.ambient_light_energy = 0.5
	var sol := DirectionalLight3D.new()
	sol.light_color = Color(1.0, 0.92, 0.78)
	sol.light_energy = 1.15
	sol.rotation_degrees = Vector3(-42.0, 25.0, 0.0)
	palco.add_child(sol)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.environment = ambiente
	camera.near = 0.1
	camera.far = 50.0
	palco.add_child(camera)

	var tamanho := Vector3.ONE
	if por_codigo:
		# Mesma escala dos modelos: altura 1.
		var altura := GalinheiroDeCodigo.altura(GalinheiroDeCodigo.PRONTO)
		var galinheiro := GalinheiroDeCodigo.montar(GalinheiroDeCodigo.PRONTO)
		galinheiro.scale = Vector3.ONE / altura
		palco.add_child(galinheiro)
		# Um pouco de folga: o cercado e o ninho vão até a beira das casas.
		tamanho = Vector3(GalinheiroDeCodigo.LADO_DO_DESENHO.x, altura, GalinheiroDeCodigo.LADO_DO_DESENHO.y) / altura * 1.12
	else:
		tamanho = ModeloGlb.carregar(caminho)["tamanho"]
		palco.add_child(ModeloGlb.instanciar(caminho, 1.0))
	var alvo := Vector3(0.0, 0.5, 0.0)
	camera.size = maxf(1.0, maxf(tamanho.x, tamanho.z) * 0.9) * 1.3
	camera.look_at_from_position(alvo + DIRECAO_DA_CAMERA.normalized() * 10.0, alvo, Vector3.UP)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var foto := ImageTexture.create_from_image(palco.get_texture().get_image())
	palco.queue_free()
	return foto


func _largura(cultura: Dictionary, progresso: float) -> float:
	var fases: Array = cultura.get("fases", [])
	if fases.is_empty():
		return 1.0
	var inicios: Array = []
	for fase: Dictionary in fases:
		inicios.append(float(fase.get("inicio", 0.0)))
	var atual: Dictionary = fases[CropGrowth.indice_da_fase(progresso, inicios)]
	return CropPlant.largura_por_altura(String(atual.get("modelo", "")))


func _enterrar(cultura: Dictionary, progresso: float) -> float:
	var fases: Array = cultura.get("fases", [])
	if fases.is_empty():
		return 0.0
	var inicios: Array = []
	for fase: Dictionary in fases:
		inicios.append(float(fase.get("inicio", 0.0)))
	var atual: Dictionary = fases[CropGrowth.indice_da_fase(progresso, inicios)]
	return clampf(float(atual.get("enterrar", 0.0)), 0.0, 0.95)


## Altura da planta no progresso pedido, pelas fases de data/culturas.json.
func _altura(cultura: Dictionary, progresso: float) -> float:
	var fases: Array = cultura.get("fases", [])
	if fases.is_empty():
		return 1.0
	var inicios: Array = []
	for fase: Dictionary in fases:
		inicios.append(float(fase.get("inicio", 0.0)))
	var indice := CropGrowth.indice_da_fase(progresso, inicios)
	var atual: Dictionary = fases[indice]
	return lerpf(
		float(atual.get("altura_inicial", 1.0)),
		float(atual.get("altura_final", 1.0)),
		CropGrowth.progresso_na_fase(progresso, inicios, indice)
	)
