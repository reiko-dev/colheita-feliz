class_name AjusteDoTeclado
extends Node
## Sobe a camada da interface quando o teclado do celular cobre o campo de
## texto com foco (e-mail, código, apelido), e desce de volta quando o teclado
## fecha.
##
## No Android nativo o teclado abre por cima do jogo, sem encolher a janela;
## com o celular deitado ele cobre o meio da tela, onde ficam as janelas. Na
## Web isso não acontece (a página encolhe acima do teclado, pela meta viewport
## do preset) e a altura do teclado vem 0, então aqui nada muda.

## Espaço entre a base do campo e o topo do teclado, em pixels da interface.
const FOLGA := 16.0

var _camada: CanvasLayer
var _deslocamento := 0.0


func _init(camada: CanvasLayer) -> void:
	name = "AjusteDoTeclado"
	_camada = camada


func _process(_delta: float) -> void:
	var alvo := _deslocamento_agora()
	if is_equal_approx(alvo, _deslocamento):
		return
	_deslocamento = alvo
	_camada.offset.y = -alvo


## Quanto subir a interface para a base do campo (em pixels da interface, sem
## o deslocamento já aplicado) ficar FOLGA acima do teclado. A altura do
## teclado vem em pixels da janela; `escala` converte para os da interface.
static func deslocamento_para(base_do_campo: float, altura_visivel: float, altura_do_teclado: float, escala: float) -> float:
	if altura_do_teclado <= 0.0:
		return 0.0
	var topo_do_teclado := altura_visivel - altura_do_teclado * escala
	return maxf(0.0, base_do_campo + FOLGA - topo_do_teclado)


func _deslocamento_agora() -> float:
	# Na Web o motor não sabe a altura do teclado: perguntar só escreve um
	# aviso no console do navegador, e num celular eram dois avisos por quadro.
	if OS.has_feature("web") or not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		return 0.0
	var altura_do_teclado := float(DisplayServer.virtual_keyboard_get_height())
	if altura_do_teclado <= 0.0:
		return 0.0
	var viewport := _camada.get_viewport()
	if viewport == null:
		return 0.0
	var foco := viewport.gui_get_focus_owner()
	if not (foco is LineEdit or foco is TextEdit) or not _camada.is_ancestor_of(foco):
		return 0.0
	var visivel := viewport.get_visible_rect().size
	var janela := Vector2(DisplayServer.window_get_size())
	if janela.y <= 0.0:
		return 0.0
	# A posição global do controle não inclui o offset da CanvasLayer.
	var base_do_campo := (foco as Control).get_global_rect().end.y
	return deslocamento_para(base_do_campo, visivel.y, altura_do_teclado, visivel.y / janela.y)
