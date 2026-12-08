class_name NivelEXp
extends Control
## Nível e XP do alto da tela: o medalhão hexagonal por cima do começo do
## trilho, a barra verde-lima que enche de 0 a 100% de `xp / xp_para_subir` e,
## por cima dela, quanto de XP já tem e quanto o nível pede ("333/1K").
## Passar o mouse (ou tocar e segurar) mostra os números exatos e quanto falta.

var _medalhao: MedalhaoDeNivel
var _barra: ProgressBar
var _tween: Tween
## Claro com contorno verde-escuro, para ler bem sobre o verde-lima e o trilho.
var _texto: Label


func _init(largura_da_barra: float = 190.0) -> void:
	var altura := 63.0
	var largura_do_medalhao := 76.0
	custom_minimum_size = Vector2(largura_do_medalhao * 0.86 + largura_da_barra, altura)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var moldura := Pecas.painel(MaterialDeUI.capsula_do_hud().com_margens(largura_do_medalhao * 0.2 + 5.0, 6.0, 7.0, 7.0))
	moldura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(moldura)
	moldura.position = Vector2(largura_do_medalhao * 0.66, (altura - 39.0) * 0.5)
	moldura.size = Vector2(largura_da_barra + largura_do_medalhao * 0.2, 39.0)

	_barra = ProgressBar.new()
	_barra.show_percentage = false
	_barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_barra.size_flags_vertical = Control.SIZE_FILL
	_barra.add_theme_stylebox_override("background", MaterialDeUI.trilho_de_xp())
	_barra.add_theme_stylebox_override("fill", MaterialDeUI.preenchimento_de_xp())
	moldura.add_child(_barra)

	_texto = Pecas.rotulo("", Tokens.LETRA_LEGENDA, Tokens.TEXTO_NO_ESCURO)
	_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_texto.add_theme_color_override("font_outline_color", Color("17300f"))
	_texto.add_theme_constant_override("outline_size", 5)
	_barra.add_child(_texto)
	_texto.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_texto.offset_top = -1.0
	_texto.offset_bottom = -1.0

	_medalhao = MedalhaoDeNivel.new(largura_do_medalhao, altura)
	_medalhao.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_medalhao)


## Mostra o nível e o progresso. Com `animar`, a barra corre até o valor novo.
func mostrar(nivel: int, xp: int, xp_para_subir: int, animar: bool = false) -> void:
	var para_subir := maxi(1, xp_para_subir)
	_medalhao.nivel = nivel
	_barra.max_value = para_subir
	var alvo := clampi(xp, 0, para_subir)
	var texto := "%s/%s" % [Textos.numero_abreviado(xp), Textos.numero_abreviado(para_subir)]
	_texto.text = texto
	tooltip_text = "Nível %d\n%s de %s XP\nFaltam %s XP para o nível %d" % [
		nivel, Textos.numero_curto(xp), Textos.numero_curto(para_subir), Textos.numero_curto(maxi(0, para_subir - xp)), nivel + 1,
	]
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if animar and is_inside_tree():
		_tween = create_tween()
		_tween.tween_property(_barra, "value", float(alvo), Tokens.TEMPO_XP).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_barra.value = alvo


## O texto que a barra mostra, para os testes.
func texto() -> String:
	return _texto.text

