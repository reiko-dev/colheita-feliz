class_name Vitrine3D
extends TextureRect
## O palco 3D do painel da loja. Com uma semente escolhida, a planta cresce da
## muda até a colheita, para um pouco madura e recomeça; com uma construção ou
## decoração, o modelo gira devagar. Câmera em perspectiva, de três quartos.
##
## Um único SubViewport pequeno para a loja toda: trocar de item só troca o que
## está no palco. Quando a loja fecha (ou o painel some), o viewport para de
## desenhar e o relógio da animação para, para não gastar nada no Web e no
## Android.

## Avisa a fase que a planta está mostrando, para o painel acender o rótulo.
signal fase_mudou(indice: int)

## Segundos da muda até a planta pronta, seja qual for o tempo real da cultura.
const DURACAO_DO_CRESCIMENTO := 4.2
## Segundos parada madura antes de recomeçar.
const PAUSA_MADURA := 1.8
## Graus por segundo do giro. A planta gira mais devagar que os objetos.
const GIRO_DO_OBJETO := 22.0
const GIRO_DA_PLANTA := 9.0
## Câmera: abertura e direção (de cima, de três quartos).
const ABERTURA := 30.0
const DIRECAO_DA_CAMERA := Vector3(0.72, 0.55, 1.0)
## Teto de pixels do viewport, por lado, para não pesar em tela muito densa.
const LADO_MAXIMO_PX := 720
const COR_DA_TERRA := Color(0.55, 0.38, 0.24)
const COR_DA_GRAMA := Color(0.47, 0.70, 0.30)

var _palco: SubViewport
var _camera: Camera3D
var _giro: Node3D
var _chao: MeshInstance3D
var _material_do_chao: StandardMaterial3D
## O que está no palco agora: a planta ou o modelo.
var _conteudo: Node3D
var _planta: CropPlant
var _chave := ""
var _inicios: Array = []
var _duracao_real := 15.0
var _relogio := 0.0
var _fase := -1
var _medidas := Vector2.ONE
## Alturas (início e fim) de cada fase, para a câmera acompanhar a planta.
var _alturas: Array[Vector2] = []
var _maior_altura := 1.0
## Fração de zoom atual da câmera na planta (0 = enquadra a muda, 1 = a madura).
var _zoom := 1.0


func _init() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_palco = SubViewport.new()
	_palco.name = "Palco3D"
	_palco.own_world_3d = true
	_palco.transparent_bg = true
	_palco.msaa_3d = Viewport.MSAA_4X
	_palco.size = Vector2i(320, 200)
	_palco.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_palco)

	var ambiente := Environment.new()
	ambiente.background_mode = Environment.BG_CLEAR_COLOR
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.ambient_light_color = Color(0.62, 0.68, 0.92)
	ambiente.ambient_light_energy = 0.5

	var sol := DirectionalLight3D.new()
	sol.light_color = Color(1.0, 0.92, 0.78)
	sol.light_energy = 1.15
	sol.rotation_degrees = Vector3(-42.0, 25.0, 0.0)
	# Sem sombra projetada: no viewport pequeno ela custa mais do que mostra.
	sol.shadow_enabled = false
	_palco.add_child(sol)

	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.fov = ABERTURA
	_camera.environment = ambiente
	_camera.near = 0.05
	_camera.far = 100.0
	_palco.add_child(_camera)

	_giro = Node3D.new()
	_giro.name = "Giro"
	_palco.add_child(_giro)

	# Um disco de chão sob o item: terra para a semente, grama para o resto.
	var disco := CylinderMesh.new()
	disco.top_radius = 1.0
	disco.bottom_radius = 1.0
	disco.height = 0.06
	disco.radial_segments = 48
	disco.rings = 1
	_material_do_chao = StandardMaterial3D.new()
	_material_do_chao.roughness = 1.0
	disco.material = _material_do_chao
	_chao = MeshInstance3D.new()
	_chao.mesh = disco
	_chao.position.y = -0.03
	_chao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_giro.add_child(_chao)

	texture = _palco.get_texture()
	resized.connect(_acertar_tamanho)


## Mostra a cultura `id` (de data/culturas.json) crescendo em loop.
func mostrar_cultura(id: String) -> void:
	var chave := "cultura:" + id
	if chave == _chave:
		return
	var cultura: Dictionary = Regras.culturas().get(id, {})
	var fases: Array = cultura.get("fases", [])
	if fases.is_empty():
		limpar()
		return
	_trocar_conteudo(chave)
	_inicios.clear()
	_alturas.clear()
	var maior_altura := 0.0
	var maior_largura := 0.0
	for fase: Dictionary in fases:
		_inicios.append(float(fase.get("inicio", 0.0)))
		var altura := float(fase.get("altura_final", 1.0))
		_alturas.append(Vector2(float(fase.get("altura_inicial", altura)), altura))
		maior_altura = maxf(maior_altura, altura)
		maior_largura = maxf(maior_largura, altura * CropPlant.largura_por_altura(String(fase.get("modelo", ""))))
	_duracao_real = float(cultura.get("tempo_crescimento_s", 15.0))
	_planta = CropPlant.new()
	_planta.name = "Planta"
	_planta.configurar(cultura)
	_giro.add_child(_planta)
	# A câmera chega bem perto da muda: as partículas da planta, feitas para a
	# distância da fazenda, ficariam grandes demais aqui.
	for filho in _planta.get_children():
		if filho is CPUParticles3D:
			(filho as CPUParticles3D).scale_amount_min *= 0.45
			(filho as CPUParticles3D).scale_amount_max *= 0.45
	_conteudo = _planta
	_material_do_chao.albedo_color = COR_DA_TERRA
	_maior_altura = maior_altura
	_enquadrar(maior_altura, maior_largura)
	_recomecar_crescimento()


## Mostra o modelo GLB `caminho` girando devagar. `altura` em metros, como no
## terreno; o enquadramento se ajusta ao tamanho.
func mostrar_modelo(caminho: String, altura: float = 1.0) -> void:
	var chave := "modelo:" + caminho
	if chave == _chave:
		return
	if caminho == "" or not ResourceLoader.exists(caminho):
		limpar()
		return
	_trocar_conteudo(chave)
	var tamanho: Vector3 = ModeloGlb.carregar(caminho)["tamanho"] * altura
	_conteudo = ModeloGlb.instanciar(caminho, altura)
	_giro.add_child(_conteudo)
	_material_do_chao.albedo_color = COR_DA_GRAMA
	_enquadrar(tamanho.y, maxf(tamanho.x, tamanho.z))
	_giro.rotation.y = deg_to_rad(-20.0)


## Mostra o galinheiro montado por código (GalinheiroDeCodigo), pronto,
## girando como os modelos.
func mostrar_galinheiro() -> void:
	if _chave == "codigo:galinheiro":
		return
	_trocar_conteudo("codigo:galinheiro")
	var lado := GalinheiroDeCodigo.LADO_DO_DESENHO
	_conteudo = GalinheiroDeCodigo.montar(GalinheiroDeCodigo.PRONTO, lado)
	_giro.add_child(_conteudo)
	_material_do_chao.albedo_color = COR_DA_GRAMA
	_enquadrar(GalinheiroDeCodigo.altura(GalinheiroDeCodigo.PRONTO, lado), maxf(lado.x, lado.y))
	_giro.rotation.y = deg_to_rad(-20.0)


## Esvazia o palco.
func limpar() -> void:
	_trocar_conteudo("")
	_chao.visible = false


func tem_conteudo() -> bool:
	return _conteudo != null


## Fase que a planta está mostrando, ou -1 sem planta. Para os testes.
func fase() -> int:
	return _fase


func _trocar_conteudo(chave: String) -> void:
	_chave = chave
	if _conteudo != null:
		_giro.remove_child(_conteudo)
		_conteudo.queue_free()
	_conteudo = null
	_planta = null
	_fase = -1
	_relogio = 0.0
	_giro.rotation = Vector3.ZERO
	_chao.visible = true


## Põe a câmera para caber um item de `altura` por `largura` metros.
func _enquadrar(altura: float, largura: float) -> void:
	_medidas = Vector2(altura, largura)
	altura = maxf(altura, 0.2)
	largura = maxf(largura, 0.2)
	if _planta != null:
		# A câmera chega perto da muda e se afasta conforme a planta cresce,
		# sem nunca ir além de 45% da planta madura (a muda continua pequena).
		var fator := lerpf(0.45, 1.0, _zoom)
		altura *= fator
		largura *= fator
	var raio_do_chao := clampf(largura * 0.42, altura * 0.22, altura * 0.55)
	_chao.scale = Vector3(raio_do_chao, 1.0, raio_do_chao)
	var alvo := Vector3(0.0, altura * 0.45, 0.0)
	# Distância para a maior medida caber na abertura vertical, com folga.
	var proporcao := float(_palco.size.x) / maxf(float(_palco.size.y), 1.0)
	var meia_abertura := deg_to_rad(ABERTURA * 0.5)
	var pela_altura := (altura * 0.62) / tan(meia_abertura)
	var pela_largura := (largura * 0.62) / (tan(meia_abertura) * proporcao)
	var distancia := maxf(pela_altura, pela_largura) + largura * 0.4
	_camera.look_at_from_position(alvo + DIRECAO_DA_CAMERA.normalized() * distancia, alvo, Vector3.UP)


func _altura_no(progresso: float, indice: int) -> float:
	if indice < 0 or indice >= _alturas.size():
		return _maior_altura
	var inicio := float(_inicios[indice])
	var fim := float(_inicios[indice + 1]) if indice + 1 < _inicios.size() else 1.0
	var t := clampf((progresso - inicio) / maxf(fim - inicio, 0.0001), 0.0, 1.0)
	return lerpf(_alturas[indice].x, _alturas[indice].y, t)


func _recomecar_crescimento() -> void:
	_relogio = 0.0
	_zoom = 0.0
	_fase = -1
	if _planta == null:
		return
	_planta.limpar()
	_planta.plantar(0.0)


func _process(delta: float) -> void:
	var ativa := is_visible_in_tree() and _conteudo != null
	_palco.render_target_update_mode = SubViewport.UPDATE_ALWAYS if ativa else SubViewport.UPDATE_DISABLED
	if not ativa:
		return
	_relogio += delta
	if _planta != null:
		_giro.rotation.y += deg_to_rad(GIRO_DA_PLANTA) * delta
		if _relogio > DURACAO_DO_CRESCIMENTO + PAUSA_MADURA:
			_recomecar_crescimento()
		var progresso := clampf(_relogio / DURACAO_DO_CRESCIMENTO, 0.0, 1.0)
		_planta.atualizar(progresso * _duracao_real, delta)
		var indice := CropGrowth.indice_da_fase(progresso, _inicios)
		var alvo_do_zoom := clampf(_altura_no(progresso, indice) / maxf(_maior_altura, 0.01), 0.0, 1.0)
		# Na volta para a muda a câmera corta direto; crescendo, acompanha suave.
		_zoom = alvo_do_zoom if alvo_do_zoom < _zoom - 0.3 else lerpf(_zoom, alvo_do_zoom, 1.0 - exp(-4.0 * delta))
		_enquadrar(_medidas.x, _medidas.y)
		if indice != _fase:
			_fase = indice
			fase_mudou.emit(indice)
	else:
		_giro.rotation.y += deg_to_rad(GIRO_DO_OBJETO) * delta


## O viewport desenha na resolução real da tela (o projeto estica a interface
## com canvas_items), para o 3D não sair borrado nem serrilhado.
func _acertar_tamanho() -> void:
	var escala := 1.0
	if is_inside_tree():
		escala = get_viewport().get_final_transform().get_scale().x
	var alvo := (size * clampf(escala, 1.0, 3.0)).round()
	var maior := maxf(alvo.x, alvo.y)
	if maior > LADO_MAXIMO_PX:
		alvo *= LADO_MAXIMO_PX / maior
	var novo := Vector2i(maxi(int(alvo.x), 16), maxi(int(alvo.y), 16))
	if novo != _palco.size:
		_palco.size = novo
		if _conteudo != null:
			_enquadrar(_medidas.x, _medidas.y)
