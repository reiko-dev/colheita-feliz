class_name BotaoDaBarrinha
extends Button
## Botão redondo da barrinha que acompanha o fantasma no celular (Vitor,
## 2026-12-11): ✓ coloca, ↻ gira, ✗ desiste. O símbolo é desenhado à mão para
## não depender de a fonte do jogo ter esses caracteres.

const LADO := 64.0

## "confirmar", "girar" ou "cancelar".
var simbolo := "confirmar"
var cor := Color("46a85a")


func _init(qual: String = "confirmar") -> void:
	simbolo = qual
	match qual:
		"confirmar":
			cor = Color("46a85a")
		"girar":
			cor = Color("e9a52a")
		_:
			cor = Color("d2463c")
	name = "Barrinha_" + qual
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(LADO, LADO)
	flat = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	for estado in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(estado, StyleBoxEmpty.new())


func _draw() -> void:
	var centro := size * 0.5
	var raio := minf(size.x, size.y) * 0.5 - 2.0
	var fundo := cor.darkened(0.15) if button_pressed or is_pressed() else cor
	# Sombra, círculo e borda branca.
	draw_circle(centro + Vector2(0, 3), raio, Color(0, 0, 0, 0.22))
	draw_circle(centro, raio, fundo)
	draw_arc(centro, raio - 1.5, 0.0, TAU, 48, Color.WHITE, 3.0, true)
	var r := raio * 0.42
	var branco := Color.WHITE
	match simbolo:
		"confirmar":
			draw_polyline(PackedVector2Array([centro + Vector2(-r, 0.05 * r), centro + Vector2(-0.3 * r, 0.7 * r), centro + Vector2(r, -0.6 * r)]), branco, 6.0, true)
		"girar":
			draw_arc(centro, r, deg_to_rad(-60.0), deg_to_rad(230.0), 24, branco, 5.0, true)
			var ponta := centro + Vector2(cos(deg_to_rad(-60.0)), sin(deg_to_rad(-60.0))) * r
			draw_colored_polygon(PackedVector2Array([ponta + Vector2(-9, -6), ponta + Vector2(7, -9), ponta + Vector2(3, 8)]), branco)
		_:
			draw_line(centro + Vector2(-r, -r) * 0.8, centro + Vector2(r, r) * 0.8, branco, 6.0, true)
			draw_line(centro + Vector2(-r, r) * 0.8, centro + Vector2(r, -r) * 0.8, branco, 6.0, true)
