class_name SetaDoInfo
extends Control
## Chevron pequeno no canto de baixo do card Info do menu de ações: aponta para
## baixo quando a gaveta de detalhes está recolhida e para cima quando aberta.

var para_cima := false:
	set(valor):
		para_cima = valor
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pai := get_parent() as Control
	var lado := pai.custom_minimum_size.x if pai != null else 72.0
	size = Vector2(10.0, 7.0)
	position = Vector2(lado - 17.0, lado - 19.0)


func _draw() -> void:
	var botao := get_parent() as BotaoDeIcone
	var cor := Tokens.TEXTO_NO_ESCURO if botao != null and botao.ativo else Tokens.TEXTO_NO_CLARO
	var pontos := PackedVector2Array([Vector2(0.0, 6.0), Vector2(5.0, 1.0), Vector2(10.0, 6.0)]) if para_cima \
			else PackedVector2Array([Vector2(0.0, 1.0), Vector2(5.0, 6.0), Vector2(10.0, 1.0)])
	draw_polyline(pontos, cor, 2.5, true)
