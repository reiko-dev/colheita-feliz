class_name BotaoFechar
extends Button
## X discreto de fechar janela: disco creme com o X desenhado em marrom.

func _init(lado: float = 44.0) -> void:
	custom_minimum_size = Vector2(lado, lado)
	for estado: String in ["normal", "hover", "pressed"]:
		var material := MaterialDeUI.ferramenta(estado)
		material.raio = Tokens.CAPSULA
		add_theme_stylebox_override(estado, material)
	Pecas.dar_vida(self)


func _draw() -> void:
	var centro := size * 0.5
	var braco := size.x * 0.17
	for sentido: float in [1.0, -1.0]:
		draw_line(centro - Vector2(braco, braco * sentido), centro + Vector2(braco, braco * sentido), Tokens.TEXTO_NO_CLARO, 3.2, true)
