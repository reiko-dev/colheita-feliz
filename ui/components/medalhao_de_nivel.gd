class_name MedalhaoDeNivel
extends Control
## Medalhão hexagonal do nível: verde-floresta, aro dourado e "Nv 6" em marfim.
## Só mostra; quem sabe do nível é a cena.

var nivel := 1:
	set(valor):
		nivel = valor
		if _rotulo != null:
			_rotulo.text = "%s %d" % [prefixo, nivel]
			# Com dois ou três dígitos a letra encolhe, para não encostar no aro.
			var tamanho := Tokens.LETRA_NIVEL if nivel < 10 else (20 if nivel < 100 else 17)
			_rotulo.add_theme_font_size_override("font_size", tamanho)

## Abreviação de "nível" antes do número.
var prefixo := "Nv"

var _rotulo: Label


func _init(largura: float = 76.0, altura: float = 63.0) -> void:
	custom_minimum_size = Vector2(largura, altura)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_rotulo = Pecas.rotulo_no_escuro("Nv 1", Tokens.LETRA_NIVEL)
	_rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rotulo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_rotulo)
	_rotulo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rotulo.offset_bottom = -2.0


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size)
	# Sombra curta e quente embaixo.
	_hexagono(area.grow(1.0), Vector2(0.0, 3.0), [Color(Tokens.SOMBRA, 0.22), Color(Tokens.SOMBRA, 0.22)])
	_hexagono(area, Vector2.ZERO, [Tokens.OURO_CORES[0], Tokens.OURO_CORES[3]])
	_hexagono(area.grow(-3.0), Vector2.ZERO, [Tokens.OURO_SOMBRA.darkened(0.3), Tokens.OURO_SOMBRA.darkened(0.3)])
	_hexagono(area.grow(-4.0), Vector2.ZERO, [Color("47604a"), Tokens.FLORESTA_BASE])


## Hexágono deitado (pontas para os lados), com as seis pontas arredondadas.
func _hexagono(area: Rect2, desloca: Vector2, cores: Array) -> void:
	var w := area.size.x
	var h := area.size.y
	var recuo := w * 0.2
	var cantos: Array[Vector2] = [
		Vector2(recuo, 0.0), Vector2(w - recuo, 0.0), Vector2(w, h * 0.5),
		Vector2(w - recuo, h), Vector2(recuo, h), Vector2(0.0, h * 0.5),
	]
	var raio := minf(w, h) * 0.14
	var pontos := PackedVector2Array()
	for i in cantos.size():
		var antes := cantos[(i + cantos.size() - 1) % cantos.size()]
		var canto := cantos[i]
		var depois := cantos[(i + 1) % cantos.size()]
		var a := canto + (antes - canto).normalized() * raio
		var b := canto + (depois - canto).normalized() * raio
		for passo in 7:
			var t := float(passo) / 6.0
			pontos.append(area.position + desloca + a.lerp(canto, t).lerp(canto.lerp(b, t), t))
	var tons := PackedColorArray()
	for ponto in pontos:
		tons.append((cores[0] as Color).lerp(cores[1] as Color, clampf((ponto.y - area.position.y - desloca.y) / h, 0.0, 1.0)))
	draw_polygon(pontos, tons)
	# O contorno suavizado tira o serrilhado das arestas.
	var fecho := pontos.duplicate()
	fecho.append(pontos[0])
	var tons_do_fecho := tons.duplicate()
	tons_do_fecho.append(tons[0])
	draw_polyline_colors(fecho, tons_do_fecho, 1.2, true)
