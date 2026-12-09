class_name FundoDoLeque
extends Control
## Fundo do speed dial da câmera: um quarto de círculo verde-floresta
## translúcido, que some para as bordas, com fios dourados finos nos arcos
## onde os botões assentam. Desenhado por código, sem imagem.

## Centro do leque (o meio do gatilho), em coordenadas deste controle.
var centro := Vector2.ZERO:
	set(valor):
		centro = valor
		queue_redraw()
## Raios dos arcos dourados. O fundo vai um pouco além do maior.
var raios: Array[float] = []:
	set(valor):
		raios = valor
		queue_redraw()

const COR := Color("1f4a2c")
const PASSOS := 24



func _draw() -> void:
	if raios.is_empty():
		return
	var maior: float = raios.max()
	var alcance := maior + 70.0
	# Disco inteiro com degradê do centro (mais escuro) para a borda
	# (transparente). Círculo inteiro: a parte à direita e embaixo do gatilho
	# cai fora da tela.
	var pontos := PackedVector2Array([centro])
	var cores := PackedColorArray([Color(COR, 0.55)])
	for passo in PASSOS * 4 + 1:
		var angulo := TAU * float(passo) / float(PASSOS * 4)
		pontos.append(centro + Vector2(cos(angulo), sin(angulo)) * alcance)
		cores.append(Color(COR, 0.0))
	draw_polygon(pontos, cores)
	for raio: float in raios:
		draw_arc(centro, raio, deg_to_rad(178.0), deg_to_rad(272.0), 48, Color(Tokens.OURO, 0.8), 2.5, true)
