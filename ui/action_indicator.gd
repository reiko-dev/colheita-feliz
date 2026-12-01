class_name ActionIndicator
extends Control
## Indicador de carregamento que fica acima do personagem enquanto ele trabalha:
## um anel que enche no sentido horário, o ícone da ação no centro e o nome
## embaixo. Quem usa posiciona o controle na tela a cada quadro.

const RAIO := 30.0
const ESPESSURA := 7.0
const COR_FUNDO := Color(0.17, 0.11, 0.08, 0.88)
const COR_TRILHO := Color(1.0, 1.0, 1.0, 0.20)
const COR_ANEL := Color(1.0, 0.82, 0.30)

var _progresso := 0.0
var _tipo := ""
var _rotulo: Label
var _tween: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	_rotulo = Label.new()
	_rotulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rotulo.position = Vector2(-110.0, RAIO + 10.0)
	_rotulo.size = Vector2(220.0, 26.0)
	_rotulo.add_theme_font_size_override("font_size", 18)
	_rotulo.add_theme_color_override("font_color", Color(1.0, 0.97, 0.90))
	_rotulo.add_theme_color_override("font_outline_color", Color(0.17, 0.11, 0.08))
	_rotulo.add_theme_constant_override("outline_size", 7)
	add_child(_rotulo)


## Começa a mostrar a ação `tipo` (chave de data/jogo.json) com o nome `nome`.
func mostrar(tipo: String, nome: String) -> void:
	_parar_tween()
	_tipo = tipo
	_rotulo.text = nome
	_progresso = 0.0
	modulate.a = 1.0
	scale = Vector2(0.6, 0.6)
	visible = true
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2.ONE, 0.16) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()


## Fração concluída, de 0.0 a 1.0.
func definir_progresso(valor: float) -> void:
	_progresso = clampf(valor, 0.0, 1.0)
	queue_redraw()


## A ação terminou: o anel dá um pop e some.
func concluir() -> void:
	if not visible:
		return
	_parar_tween()
	_progresso = 1.0
	queue_redraw()
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2(1.3, 1.3), 0.10) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector2(0.2, 0.2), 0.14) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(self, "modulate:a", 0.0, 0.14)
	_tween.tween_callback(hide)


## A ação foi cancelada: some sem pop.
func cancelar() -> void:
	_parar_tween()
	visible = false


func _parar_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


func _draw() -> void:
	draw_circle(Vector2.ZERO, RAIO + ESPESSURA, COR_FUNDO)
	draw_arc(Vector2.ZERO, RAIO, 0.0, TAU, 64, COR_TRILHO, ESPESSURA, true)
	if _progresso > 0.0:
		var inicio := -PI * 0.5
		draw_arc(Vector2.ZERO, RAIO, inicio, inicio + TAU * _progresso, 64, COR_ANEL, ESPESSURA, true)
	match _tipo:
		"colocar_terra":
			_desenhar_terra()
		"plantar":
			_desenhar_broto()
		"colher":
			_desenhar_espiga()


func _desenhar_terra() -> void:
	draw_rect(Rect2(-14.0, -9.0, 28.0, 18.0), Color(0.55, 0.36, 0.23))
	for y: float in [-4.0, 1.0, 6.0]:
		draw_line(Vector2(-14.0, y), Vector2(14.0, y), Color(0.36, 0.22, 0.15), 2.0)


func _desenhar_broto() -> void:
	var verde := Color(0.50, 0.82, 0.32)
	draw_line(Vector2(0.0, 13.0), Vector2(0.0, -2.0), verde, 3.0, true)
	draw_circle(Vector2(-7.0, -6.0), 6.5, verde)
	draw_circle(Vector2(7.0, -8.0), 6.5, verde)


func _desenhar_espiga() -> void:
	var palha := Color(0.50, 0.82, 0.32)
	draw_colored_polygon(
		PackedVector2Array([Vector2(-11.0, 2.0), Vector2(0.0, 14.0), Vector2(11.0, 2.0), Vector2(0.0, 8.0)]),
		palha
	)
	var grao := Color(1.0, 0.80, 0.26)
	draw_circle(Vector2(0.0, 4.0), 7.0, grao)
	draw_circle(Vector2(0.0, -3.0), 6.5, grao)
	draw_circle(Vector2(0.0, -9.0), 5.0, grao)
