class_name ObjetoDoTerreno
extends Node3D
## Uma construção ou decoração que o jogador pôs no terreno (data/construcoes.json).
##
## A origem fica no centro das casas ocupadas, no chão. O modelo é ajustado
## para caber nas casas e não passar da altura do item. `rot` conta quartos
## de volta. Construção que produz mostra um selo com o que já dá para recolher.

## Quanto das casas ocupadas o modelo pode cobrir.
const OCUPACAO := 0.9
## Animações dos animais que ficam em laço.
const ANIMACOES_DO_ANIMAL := ["parado", "pastando", "andando"]

var tipo := ""
var rot := 0

var _altura := 1.0
var _altura_do_modelo := 1.0
var _corpo: Node3D
var _selo: Node3D
var _rotulo_do_selo: Label3D
var _producao := 0
var _dados: Dictionary = {}
var _lado := Vector2(2.0, 2.0)
var _modelo: Node3D
var _canteiro: CanteiroDeObra
var _placa: Label3D
## Etapa da obra que o nó mostra (-1 = prédio pronto).
var _etapa := -1
## Animal: o tocador das animações do GLB (parado, pastando, andando).
var _tocador: AnimationPlayer


## `dados` é o item de data/construcoes.json e `lado` o tamanho, em metros,
## das casas ocupadas com o item sem giro.
func _init(tipo_: String = "", dados: Dictionary = {}, lado: Vector2 = Vector2(2.0, 2.0), rot_: int = 0) -> void:
	tipo = tipo_
	_dados = dados
	_lado = lado
	_corpo = Node3D.new()
	_corpo.name = "Corpo"
	add_child(_corpo)
	var caminho := String(dados.get("modelo", ""))
	if String(dados.get("modelo_por_codigo", "")) == "galinheiro":
		# Montado por código, já no tamanho das casas (GalinheiroDeCodigo).
		_altura_do_modelo = GalinheiroDeCodigo.altura(GalinheiroDeCodigo.PRONTO, lado)
		_altura = _altura_do_modelo
		_modelo = GalinheiroDeCodigo.montar(GalinheiroDeCodigo.PRONTO, lado)
		_modelo.name = "Modelo"
		_corpo.add_child(_modelo)
	elif caminho != "" and ResourceLoader.exists(caminho):
		var modelo := ModeloGlb.carregar(caminho)
		var tamanho: Vector3 = modelo["tamanho"]
		var altura := maxf(0.1, float(dados.get("altura", 1.0)))
		# "enche": o modelo enche as casas vistas de cima, sem folga e sem o
		# teto de altura. "giro_do_modelo": quartos de volta do modelo dentro
		# das casas (o banco deita para ficar mais largo que fundo).
		var enche := bool(dados.get("enche", false))
		var giro_do_modelo := posmod(int(dados.get("giro_do_modelo", 0)), 4)
		var base := Vector2(tamanho.x, tamanho.z)
		if giro_do_modelo % 2 == 1:
			base = Vector2(base.y, base.x)
		var ocupacao := 1.0 if enche else OCUPACAO
		# Altura 1 no modelo ajustado: a escala é a altura final, limitada pelo que cabe.
		var cabe := minf(lado.x * ocupacao / maxf(base.x, 0.001), lado.y * ocupacao / maxf(base.y, 0.001))
		_altura_do_modelo = cabe if enche else minf(altura, cabe)
		_altura = _altura_do_modelo
		if tipo == "estabulo":
			# A mesma escala nos cinco níveis deixa a construção crescer dentro das 6×6 casas.
			var ajuste: Transform3D = modelo["ajuste"]
			var escala := minf(lado.x, lado.y) / 7.0
			_altura = minf(cabe, escala / ajuste.basis.x.length())
			_altura_do_modelo = _altura
			_modelo = EstabuloVisual.new(caminho, _altura, int(dados.get("nivel_do_abrigo", 1)))
		elif bool(dados.get("animado", false)):
			_modelo = ModeloGlb.instanciar_animado(caminho, _altura)
			_iniciar_animacao()
		else:
			_modelo = ModeloGlb.instanciar(caminho, _altura)
		_modelo.name = "Modelo"
		_modelo.rotation.y = -giro_do_modelo * PI * 0.5
		_corpo.add_child(_modelo)
	else:
		_altura_do_modelo = maxf(0.1, float(dados.get("altura", 1.0)))
	definir_giro(rot_)


func atualizar_abrigo(fazenda: Farm, canto: Vector2i) -> void:
	if _modelo is EstabuloVisual:
		_modelo.atualizar(fazenda, canto)


## Animal (cavalo): fica parado e de vez em quando pasta. Cada um começa num
## ponto diferente do ciclo, para os cavalos não se mexerem juntos.
func _iniciar_animacao() -> void:
	_tocador = ModeloGlb.achar_tocador(_modelo)
	if _tocador == null:
		return
	for nome in ANIMACOES_DO_ANIMAL:
		if _tocador.has_animation(nome):
			_tocador.get_animation(nome).loop_mode = Animation.LOOP_LINEAR
	if not _tocador.has_animation("parado"):
		return
	_tocador.play("parado")
	_tocador.seek(randf() * _tocador.current_animation_length, true)
	_tocador.speed_scale = randf_range(0.9, 1.1)
	var relogio := Timer.new()
	relogio.name = "TrocaDeAnimacao"
	relogio.wait_time = randf_range(6.0, 12.0)
	relogio.autostart = true
	relogio.timeout.connect(func() -> void: _trocar_animacao(relogio))
	add_child(relogio)


func _trocar_animacao(relogio: Timer) -> void:
	if _tocador == null:
		return
	var proxima := "pastando" if _tocador.current_animation == "parado" and randf() < 0.5 else "parado"
	if not _tocador.has_animation(proxima):
		return
	_tocador.play(proxima, 0.4)
	relogio.wait_time = randf_range(4.5, 9.0) if proxima == "pastando" else randf_range(6.0, 12.0)


## Animação que o animal está tocando ("" se não é animal).
func animacao_atual() -> String:
	return _tocador.current_animation if _tocador != null else ""


## Mostra o prédio em obra na etapa dada (0 é a primeira, de `total`), com o
## canteiro daquele tipo no lugar do modelo. Etapa -1: o prédio pronto.
func definir_obra(etapa: int, total: int = 0) -> void:
	if etapa == _etapa:
		return
	_etapa = etapa
	if _modelo is EstabuloVisual:
		return
	if _canteiro != null:
		_corpo.remove_child(_canteiro)
		_canteiro.queue_free()
		_canteiro = null
	if _modelo != null:
		_modelo.visible = etapa < 0
	if etapa < 0:
		_altura = _altura_do_modelo
		if _placa != null:
			_placa.visible = false
		return
	_canteiro = CanteiroDeObra.new(tipo, etapa, _lado, _altura_do_modelo)
	_corpo.add_child(_canteiro)
	_altura = _canteiro.altura
	if _placa == null:
		_placa = Label3D.new()
		_placa.name = "Placa"
		_placa.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_placa.no_depth_test = true
		_placa.font = Estilo.fonte_forte()
		_placa.font_size = 34
		_placa.outline_size = 12
		_placa.modulate = Color("fff4e0")
		_placa.outline_modulate = Color("4a2e1a")
		_placa.pixel_size = 0.009
		_placa.layers = CameraRig.CAMADA_DA_INTERFACE
		add_child(_placa)
	_placa.visible = true
	_placa.text = Textos.t("obra.placa", [etapa + 1, maxi(total, etapa + 1)])
	_placa.position = Vector3(0.0, _altura + 0.45, 0.0)


## Etapa da obra que o nó está mostrando (-1 = prédio pronto).
func etapa_mostrada() -> int:
	return _etapa


func texto_da_placa() -> String:
	return _placa.text if _placa != null and _placa.visible else ""


func altura() -> float:
	return _altura


func definir_giro(quartos: int) -> void:
	rot = posmod(quartos, 4)
	_corpo.rotation.y = -rot * PI * 0.5


## Pulinho de quando o item é posto, movido ou girado.
func pular() -> void:
	scale = Vector3(1.12, 0.82, 1.12)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Deixa o item meio transparente: é a prévia de onde ele vai ficar.
func virar_previa() -> void:
	# O animal tem a malha mais funda (dentro do esqueleto).
	for filho in _corpo.find_children("*", "MeshInstance3D", true, false):
		var malha := filho as MeshInstance3D
		if malha != null:
			malha.transparency = 0.45
			malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _placa != null:
		_placa.visible = false


## Quantas unidades a construção já tem para recolher. Zero esconde o selo.
func definir_producao(quantas: int, textura: Texture2D = null) -> void:
	if quantas == _producao and (_selo != null or quantas == 0):
		return
	_producao = quantas
	if quantas <= 0:
		if _selo != null:
			_selo.visible = false
		return
	if _selo == null:
		_selo = Node3D.new()
		_selo.name = "Producao"
		_selo.position.y = _altura_do_modelo + 0.55
		add_child(_selo)
		var figura := Sprite3D.new()
		figura.texture = textura
		figura.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		figura.shaded = false
		figura.no_depth_test = true
		figura.pixel_size = 0.7 / 128.0
		figura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		figura.layers = CameraRig.CAMADA_DA_INTERFACE
		_selo.add_child(figura)
		_rotulo_do_selo = Label3D.new()
		_rotulo_do_selo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_rotulo_do_selo.no_depth_test = true
		_rotulo_do_selo.font = Estilo.fonte_forte()
		_rotulo_do_selo.font_size = 40
		_rotulo_do_selo.outline_size = 12
		_rotulo_do_selo.modulate = Color("fff4e0")
		_rotulo_do_selo.outline_modulate = Color("4a2e1a")
		_rotulo_do_selo.pixel_size = 0.009
		_rotulo_do_selo.position = Vector3(0.0, 0.5, 0.0)
		_rotulo_do_selo.layers = CameraRig.CAMADA_DA_INTERFACE
		_selo.add_child(_rotulo_do_selo)
	_selo.visible = true
	_rotulo_do_selo.text = str(quantas)


func producao_mostrada() -> int:
	return _producao
