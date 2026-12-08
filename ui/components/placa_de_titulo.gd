class_name PlacaDeTitulo
extends PanelContainer
## Placa do título de uma janela: verde-floresta opaco em cápsula, aro metálico
## dourado e, se pedido, os dois rebites laterais da Feirinha.

var _rotulo: Label
var _rebites := true


func _init(titulo: String = "", rebites: bool = true, largura: float = 330.0) -> void:
	_rebites = rebites
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(largura, Tokens.ALTURA_DA_PLACA)
	add_theme_stylebox_override("panel", MaterialDeUI.placa().com_margem(52.0 if rebites else 34.0, 4.0))
	_rotulo = Pecas.rotulo_no_escuro(titulo, Tokens.LETRA_TITULO_DE_JANELA)
	_rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rotulo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_rotulo)


func definir_titulo(titulo: String) -> void:
	_rotulo.text = titulo


func _draw() -> void:
	if not _rebites:
		return
	for x: float in [28.0, size.x - 28.0]:
		var centro := Vector2(x, size.y * 0.5)
		draw_circle(centro + Vector2(0.0, 1.5), 6.5, Color(0.05, 0.1, 0.06, 0.5), true, -1.0, true)
		draw_circle(centro, 6.0, Tokens.OURO_SOMBRA, true, -1.0, true)
		draw_circle(centro, 5.0, Tokens.OURO, true, -1.0, true)
		draw_circle(centro + Vector2(-1.2, -1.4), 2.6, Tokens.OURO_BRILHO, true, -1.0, true)
