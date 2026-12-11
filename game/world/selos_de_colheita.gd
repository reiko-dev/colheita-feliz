class_name SelosDeColheita
extends Node3D
## Os selos que flutuam acima dos canteiros maduros: um círculo creme com a
## foto da cultura, sempre de frente para a câmera e por cima das plantas,
## para o milho alto não esconder o selo do canteiro de trás.
##
## Todos os selos de uma cultura são desenhados juntos (um MultiMesh por
## cultura): cem canteiros prontos custam uma chamada de desenho por cultura,
## e não cem. O balanço no ar é do shader; daqui só sai o pulo de entrada e o
## encolher da saída, que mexem em poucos selos por vez.

const SHADER: Shader = preload("res://shaders/selo_de_colheita.gdshader")
## Lado da textura do selo, em pixels, e do selo no mundo, em metros.
const LADO_PX := 128
const LADO_M := 0.85
const COR_FUNDO := Color("fbf6ea")
## Verde de "pronto", o mesmo da ferramenta em uso na barra.
const COR_BORDA := Color("3f8a24")
const COR_SOMBRA := Color(0.29, 0.18, 0.10, 0.35)
## De quantas em quantas vagas o lote de uma cultura cresce.
const PASSO := 32
const TEMPO_DE_SUBIDA := 0.18
const TEMPO_DE_ASSENTO := 0.22
const TEMPO_DE_SAIDA := 0.16

static var _texturas: Dictionary = {}
static var _quadrado: QuadMesh

## Cultura -> {"no", "lote", "material", "selos" (números, na ordem das vagas), "tem_foto"}.
var _grupos: Dictionary = {}
## Número do selo -> {"cultura", "vaga", "posicao", "fase", "tamanho", "tempo", "saindo"}.
var _selos: Dictionary = {}
## Canteiro -> número do selo que está em cima dele (os que estão saindo não contam).
var _por_casa: Dictionary = {}
## Números dos selos que estão entrando ou saindo.
var _animando: Array[int] = []
var _proximo := 1


func _init() -> void:
	set_process(false)


func tem(casa: Vector2i) -> bool:
	return _por_casa.has(casa)


## Quantos selos estão em cima de canteiros (sem os que estão saindo).
func quantos() -> int:
	return _por_casa.size()


func casas() -> Array:
	return _por_casa.keys()


## Onde o selo do canteiro está no mundo.
func posicao_de(casa: Vector2i) -> Vector3:
	var selo: Dictionary = _selos.get(_por_casa.get(casa, 0), {})
	return selo.get("posicao", Vector3.ZERO)


## A cultura que o selo do canteiro mostra, ou vazio.
func cultura_de(casa: Vector2i) -> String:
	var selo: Dictionary = _selos.get(_por_casa.get(casa, 0), {})
	return String(selo.get("cultura", ""))


## Quantas chamadas de desenho os selos custam (uma por cultura à mostra).
func lotes() -> int:
	return _grupos.size()


## Põe o selo do canteiro, com um pulo de entrada. `foto` é a foto da planta
## madura; nula usa o ícone de estrela até a foto chegar (ver `definir_foto`).
func por(casa: Vector2i, cultura: String, foto: Texture2D, posicao: Vector3) -> void:
	tirar(casa)
	var grupo := _grupo(cultura, foto)
	var lote: MultiMesh = grupo["lote"]
	var lista: Array = grupo["selos"]
	var numero := _proximo
	_proximo += 1
	var selo := {
		"cultura": cultura, "vaga": lista.size(), "posicao": posicao,
		"fase": posicao.x * 1.3 + posicao.z * 0.7, "tamanho": 0.01, "tempo": 0.0, "saindo": false,
	}
	_selos[numero] = selo
	_por_casa[casa] = numero
	lista.append(numero)
	if lista.size() > lote.instance_count:
		# Mudar o tamanho apaga o que estava no lote: tudo é escrito de novo.
		lote.instance_count = lista.size() - 1 + PASSO
		for outro: int in lista:
			_escrever(_selos[outro], lote)
	else:
		_escrever(selo, lote)
	lote.visible_instance_count = lista.size()
	_animando.append(numero)
	set_process(true)


## O selo do canteiro encolhe e some.
func tirar(casa: Vector2i) -> void:
	if not _por_casa.has(casa):
		return
	var numero: int = _por_casa[casa]
	_por_casa.erase(casa)
	var selo: Dictionary = _selos[numero]
	selo["saindo"] = true
	selo["tempo"] = 0.0
	selo["de"] = selo["tamanho"]
	if not _animando.has(numero):
		_animando.append(numero)
	set_process(true)


## Todos os selos saem.
func limpar() -> void:
	for casa: Vector2i in _por_casa.keys():
		tirar(casa)


## A foto da cultura chegou depois do selo: troca a estrela pela foto.
func definir_foto(cultura: String, foto: Texture2D) -> void:
	if foto == null or not _grupos.has(cultura):
		return
	var grupo: Dictionary = _grupos[cultura]
	if bool(grupo["tem_foto"]):
		return
	grupo["tem_foto"] = true
	(grupo["material"] as ShaderMaterial).set_shader_parameter("figura", textura_do_selo(cultura, foto))


func _process(delta: float) -> void:
	var i := 0
	while i < _animando.size():
		var numero := _animando[i]
		var selo: Dictionary = _selos[numero]
		selo["tempo"] = float(selo["tempo"]) + delta
		var tempo := float(selo["tempo"])
		var acabou := false
		if bool(selo["saindo"]):
			var parte := clampf(tempo / TEMPO_DE_SAIDA, 0.0, 1.0)
			selo["tamanho"] = lerpf(float(selo["de"]), 0.01, parte * parte)
			acabou = parte >= 1.0
		elif tempo < TEMPO_DE_SUBIDA:
			var parte := tempo / TEMPO_DE_SUBIDA
			selo["tamanho"] = lerpf(0.01, 1.15, 1.0 - (1.0 - parte) * (1.0 - parte))
		else:
			var parte := clampf((tempo - TEMPO_DE_SUBIDA) / TEMPO_DE_ASSENTO, 0.0, 1.0)
			selo["tamanho"] = lerpf(1.15, 1.0, 1.0 - (1.0 - parte) * (1.0 - parte))
			acabou = parte >= 1.0
		if acabou and bool(selo["saindo"]):
			_apagar(numero)
			_animando.remove_at(i)
			continue
		_escrever(selo, (_grupos[selo["cultura"]] as Dictionary)["lote"])
		if acabou:
			_animando.remove_at(i)
			continue
		i += 1
	if _animando.is_empty():
		set_process(false)


func _escrever(selo: Dictionary, lote: MultiMesh) -> void:
	var vaga: int = selo["vaga"]
	lote.set_instance_transform(vaga, Transform3D(Basis.IDENTITY, selo["posicao"]))
	lote.set_instance_custom_data(vaga, Color(float(selo["tamanho"]), float(selo["fase"]), 0.0, 0.0))


## Tira o selo do lote. O da última vaga passa para o lugar dele.
func _apagar(numero: int) -> void:
	var selo: Dictionary = _selos[numero]
	var cultura := String(selo["cultura"])
	var grupo: Dictionary = _grupos[cultura]
	var lote: MultiMesh = grupo["lote"]
	var lista: Array = grupo["selos"]
	var vaga: int = selo["vaga"]
	var ultima := lista.size() - 1
	if vaga != ultima:
		var movido: int = lista[ultima]
		lista[vaga] = movido
		(_selos[movido] as Dictionary)["vaga"] = vaga
		_escrever(_selos[movido], lote)
	lista.remove_at(ultima)
	_selos.erase(numero)
	lote.visible_instance_count = lista.size()
	if lista.is_empty():
		(grupo["no"] as Node).queue_free()
		_grupos.erase(cultura)


func _grupo(cultura: String, foto: Texture2D) -> Dictionary:
	if _grupos.has(cultura):
		if foto != null:
			definir_foto(cultura, foto)
		return _grupos[cultura]
	if _quadrado == null:
		_quadrado = QuadMesh.new()
		_quadrado.size = Vector2(LADO_M, LADO_M)
	var lote := MultiMesh.new()
	lote.transform_format = MultiMesh.TRANSFORM_3D
	lote.use_custom_data = true
	lote.mesh = _quadrado
	lote.instance_count = PASSO
	lote.visible_instance_count = 0
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.render_priority = 10
	material.set_shader_parameter("figura", textura_do_selo(cultura, foto))
	var no := MultiMeshInstance3D.new()
	no.name = "Selos_" + cultura
	no.multimesh = lote
	no.material_override = material
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no.layers = CameraRig.CAMADA_DA_INTERFACE
	# Os selos mudam de lugar o tempo todo e são uma chamada só por cultura:
	# a caixa cobre o mapa inteiro e o motor não precisa refazer a conta.
	no.custom_aabb = AABB(Vector3(-2000.0, -10.0, -2000.0), Vector3(4000.0, 60.0, 4000.0))
	add_child(no)
	var grupo := {"no": no, "lote": lote, "material": material, "selos": [], "tem_foto": foto != null}
	_grupos[cultura] = grupo
	return grupo


## Monta a textura uma vez por cultura: sombra, borda verde, fundo creme e a foto no meio.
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
