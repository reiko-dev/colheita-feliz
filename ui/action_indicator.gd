class_name ActionIndicator
extends Control
## Indicador de carregamento que fica acima do personagem enquanto ele trabalha:
## um anel que enche no sentido horário, o ícone da ação no centro e o nome
## embaixo. Quem usa posiciona o controle na tela a cada quadro.

const RAIO := 30.0
const ESPESSURA := 7.0
const LADO_DO_ICONE := 38.0
const COR_FUNDO := Color("fbf6ea")
const COR_TRILHO := Color("e6d5b0")
const COR_ANEL := Color("3f8a24")
## Ícone de cada ação (chave de data/jogo.json), em assets/ui/icones.
const ICONES := {
	"colocar_terra": "pa",
	"arar": "ancinho",
	"plantar": "plantar",
	"colher": "milho",
	"mover": "mover",
	"excluir": "excluir",
	"ajudar": "regador",
}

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
	if ICONES.has(_tipo):
		# Pá e ancinho usam os ícones 3D, iguais aos do speed dial e do cursor.
		var figura: Texture2D = Tokens.icone_3d(String(BotaoDeIcone.ICONES_3D.get(String(ICONES[_tipo]), ""))) if _tipo in ["colocar_terra", "arar"] else null
		if figura == null:
			figura = Estilo.icone(String(ICONES[_tipo]))
		if figura != null:
			draw_texture_rect(figura, Rect2(-LADO_DO_ICONE * 0.5, -LADO_DO_ICONE * 0.5, LADO_DO_ICONE, LADO_DO_ICONE), false)
