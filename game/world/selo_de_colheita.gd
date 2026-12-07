class_name SeloDeColheita
extends Sprite3D
## Selo que flutua acima do tile quando a plantação está madura: um círculo
## creme com a foto da cultura. Sempre de frente para a câmera e por cima das
## plantas, para o milho alto não esconder o selo do tile de trás.
##
## Entra com um pulo, balança devagar no ar e some encolhendo.

## Lado da textura do selo, em pixels.
const LADO_PX := 128
const COR_FUNDO := Color("fbf6ea")
## Verde de "pronto", o mesmo da ferramenta em uso na barra.
const COR_BORDA := Color("3f8a24")
const COR_SOMBRA := Color(0.29, 0.18, 0.10, 0.35)

static var _texturas: Dictionary = {}

var _altura_base := 0.0
var _tempo := 0.0
var _fase := 0.0
var _saindo := false


func _init() -> void:
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true
	render_priority = 10
	shaded = false
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pixel_size = 0.85 / float(LADO_PX)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = CameraRig.CAMADA_DA_INTERFACE


## `foto` é a foto da planta madura; nula usa o ícone de estrela.
## `id` separa as texturas guardadas por cultura.
func configurar(id: String, foto: Texture2D, posicao: Vector3) -> void:
	texture = textura_do_selo(id, foto)
	_altura_base = posicao.y
	position = posicao
	_fase = posicao.x * 1.3 + posicao.z * 0.7
	scale = Vector3.ONE * 0.01
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3.ONE * 1.15, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Encolhe e se apaga.
func sair() -> void:
	if _saindo:
		return
	_saindo = true
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3.ONE * 0.01, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)


func saindo() -> bool:
	return _saindo


func _process(delta: float) -> void:
	_tempo += delta
	position.y = _altura_base + sin(_tempo * 2.4 + _fase) * 0.06


## Monta a textura uma vez por cultura: sombra, borda marrom, fundo creme e a foto no meio.
static func textura_do_selo(id: String, foto: Texture2D) -> Texture2D:
	var chave := id if foto != null else id + "#sem_foto"
	if _texturas.has(chave):
		return _texturas[chave]
	var imagem := Image.create(LADO_PX, LADO_PX, false, Image.FORMAT_RGBA8)
	imagem.fill(Color(0, 0, 0, 0))
	var centro := Vector2(LADO_PX * 0.5, LADO_PX * 0.5 - 3.0)
	var raio := LADO_PX * 0.5 - 8.0
	for y in LADO_PX:
		for x in LADO_PX:
			var ponto := Vector2(x + 0.5, y + 0.5)
			var cor := Color(0, 0, 0, 0)
			var sombra := ponto.distance_to(centro + Vector2(0, 5)) - raio
			if sombra < 1.0:
				cor = COR_SOMBRA
				cor.a *= clampf(1.0 - sombra, 0.0, 1.0)
			var d := ponto.distance_to(centro) - raio
			if d < 1.0:
				var dentro := COR_BORDA if d > -6.0 else COR_FUNDO
				cor = cor.blend(Color(dentro, clampf(1.0 - d, 0.0, 1.0)))
			imagem.set_pixel(x, y, cor)

	var figura: Image = null
	if foto != null:
		figura = foto.get_image()
	if figura == null:
		figura = Estilo.icone("estrela").get_image()
	if figura != null:
		figura = figura.duplicate()
		if figura.is_compressed():
			figura.decompress()
		figura.convert(Image.FORMAT_RGBA8)
		# A foto tem margem transparente: recorta só a planta, quadrada.
		var usado := figura.get_used_rect()
		if usado.size.x > 0 and usado.size.y > 0:
			var lado_usado := maxi(usado.size.x, usado.size.y)
			var quadrado := Rect2i(usado.get_center() - Vector2i(lado_usado, lado_usado) / 2, Vector2i(lado_usado, lado_usado))
			var recorte := Image.create(lado_usado, lado_usado, false, Image.FORMAT_RGBA8)
			recorte.blit_rect(figura, quadrado, Vector2i.ZERO)
			figura = recorte
		var lado := int(raio * 1.45)
		figura.resize(lado, lado, Image.INTERPOLATE_LANCZOS)
		var canto := Vector2i(int(centro.x) - lado / 2, int(centro.y) - lado / 2)
		imagem.blend_rect(figura, Rect2i(Vector2i.ZERO, figura.get_size()), canto)

	imagem.generate_mipmaps()
	var textura := ImageTexture.create_from_image(imagem)
	_texturas[chave] = textura
	return textura
