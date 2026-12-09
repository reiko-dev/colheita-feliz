class_name FundoDoLeque
extends Control
## Sombra do speed dial da câmera (Vitor, 2026-12-09): nasce no canto
## inferior direito do gatilho e se espalha em círculo para cima e para a
## esquerda, até mais ou menos o botão do Modo foto. Sem fios dourados: a
## curva dos botões já mostra o arco. `progresso` (0 a 1) é o quanto ela já
## se abriu, para animar junto com os botões.

## As versões para o Vitor escolher: cor no centro e quanto ela pesa.
const VERSOES: Array[Dictionary] = [
	{"nome": "escura", "cor": Color(0.06, 0.08, 0.04), "forca": 0.8},
	{"nome": "clara", "cor": Color(0.06, 0.08, 0.04), "forca": 0.45},
	{"nome": "verde", "cor": Color("163a20"), "forca": 0.75},
]

## Canto de onde a sombra nasce, em coordenadas deste controle.
var origem := Vector2.ZERO:
	set(valor):
		origem = valor
		queue_redraw()
## Raio quando aberta de todo.
var alcance := 280.0:
	set(valor):
		alcance = valor
		queue_redraw()
var progresso := 0.0:
	set(valor):
		progresso = valor
		queue_redraw()
var versao := 0:
	set(valor):
		versao = clampi(valor, 0, VERSOES.size() - 1)
		queue_redraw()


var _texturas: Dictionary = {}


## Degradê radial calculado pixel a pixel numa imagem (polígonos com cor
## por vértice não apareciam na HUD, e o GradientTexture2D só fica pronto no
## quadro seguinte, depois do único _draw).
func _textura(indice: int) -> Texture2D:
	if _texturas.has(indice):
		return _texturas[indice]
	var dados: Dictionary = VERSOES[indice]
	var cor: Color = dados["cor"]
	var forca := float(dados["forca"])
	const LADO := 256
	var imagem := Image.create(LADO, LADO, false, Image.FORMAT_RGBA8)
	var centro := Vector2(LADO, LADO) * 0.5
	for y in LADO:
		for x in LADO:
			var t := clampf((Vector2(x + 0.5, y + 0.5) - centro).length() / (LADO * 0.5), 0.0, 1.0)
			# Queda suave (perto de uma gaussiana): forte no canto, some na borda.
			var alfa := forca * pow(1.0 - t, 2.0) * (1.0 + 2.0 * t)
			imagem.set_pixel(x, y, Color(cor, alfa))
	var textura := ImageTexture.create_from_image(imagem)
	_texturas[indice] = textura
	return textura


func _draw() -> void:
	var raio := alcance * clampf(progresso, 0.0, 1.0)
	if raio < 1.0:
		return
	draw_texture_rect(_textura(versao), Rect2(origem - Vector2(raio, raio), Vector2(raio, raio) * 2.0), false)
