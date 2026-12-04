class_name ObjetoDoTerreno
extends Node3D
## Uma construção ou decoração que o jogador pôs no terreno (data/construcoes.json).
##
## A origem fica no centro das casas ocupadas, no chão. O modelo é ajustado
## para caber nas casas e não passar da altura do item. `rot` conta quartos
## de volta. Construção que produz mostra um selo com o que já dá para recolher.

## Quanto das casas ocupadas o modelo pode cobrir.
const OCUPACAO := 0.9

var tipo := ""
var rot := 0

var _altura := 1.0
var _corpo: Node3D
var _selo: Node3D
var _rotulo_do_selo: Label3D
var _producao := 0


## `dados` é o item de data/construcoes.json e `lado` o tamanho, em metros,
## das casas ocupadas com o item sem giro.
func _init(tipo_: String = "", dados: Dictionary = {}, lado: Vector2 = Vector2(2.0, 2.0), rot_: int = 0) -> void:
	tipo = tipo_
	_corpo = Node3D.new()
	_corpo.name = "Corpo"
	add_child(_corpo)
	var caminho := String(dados.get("modelo", ""))
	if caminho != "" and ResourceLoader.exists(caminho):
		var modelo := ModeloGlb.carregar(caminho)
		var tamanho: Vector3 = modelo["tamanho"]
		var altura := maxf(0.1, float(dados.get("altura", 1.0)))
		# Altura 1 no modelo ajustado: a escala é a altura final, limitada pelo que cabe.
		var cabe := minf(lado.x * OCUPACAO / maxf(tamanho.x, 0.001), lado.y * OCUPACAO / maxf(tamanho.z, 0.001))
		_altura = minf(altura, cabe)
		var no := ModeloGlb.instanciar(caminho, _altura)
		no.name = "Modelo"
		_corpo.add_child(no)
	definir_giro(rot_)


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
	for filho in _corpo.get_children():
		var malha := filho as MeshInstance3D
		if malha != null:
			malha.transparency = 0.45
			malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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
		_selo.position.y = _altura + 0.55
		add_child(_selo)
		var figura := Sprite3D.new()
		figura.texture = textura
		figura.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		figura.shaded = false
		figura.no_depth_test = true
		figura.pixel_size = 0.7 / 128.0
		figura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
		_selo.add_child(_rotulo_do_selo)
	_selo.visible = true
	_rotulo_do_selo.text = str(quantas)


func producao_mostrada() -> int:
	return _producao
