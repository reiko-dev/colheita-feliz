class_name NivelEXp
extends Control
## Nível e XP do alto da tela: o medalhão hexagonal por cima do começo do
## trilho, e a barra verde-lima que enche de 0 a 100% de `xp / xp_para_subir`.

var _medalhao: MedalhaoDeNivel
var _barra: ProgressBar
var _tween: Tween


func _init(largura_da_barra: float = 173.0) -> void:
	var altura := 63.0
	var largura_do_medalhao := 76.0
	custom_minimum_size = Vector2(largura_do_medalhao * 0.86 + largura_da_barra, altura)
	mouse_filter = Control.MOUSE_FILTER_PASS

	var moldura := Pecas.painel(MaterialDeUI.capsula_do_hud().com_margens(largura_do_medalhao * 0.2 + 5.0, 7.0, 8.0, 8.0))
	moldura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(moldura)
	moldura.position = Vector2(largura_do_medalhao * 0.66, (altura - 37.0) * 0.5)
	moldura.size = Vector2(largura_da_barra + largura_do_medalhao * 0.2, 37.0)

	_barra = ProgressBar.new()
	_barra.show_percentage = false
	_barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_barra.size_flags_vertical = Control.SIZE_FILL
	_barra.add_theme_stylebox_override("background", MaterialDeUI.trilho_de_xp())
	_barra.add_theme_stylebox_override("fill", MaterialDeUI.preenchimento_de_xp())
	moldura.add_child(_barra)

	_medalhao = MedalhaoDeNivel.new(largura_do_medalhao, altura)
	add_child(_medalhao)


## Mostra o nível e o progresso. Com `animar`, a barra corre até o valor novo.
func mostrar(nivel: int, xp: int, xp_para_subir: int, animar: bool = false) -> void:
	_medalhao.nivel = nivel
	_barra.max_value = maxi(1, xp_para_subir)
	var alvo := clampi(xp, 0, int(_barra.max_value))
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if animar and is_inside_tree():
		_tween = create_tween()
		_tween.tween_property(_barra, "value", float(alvo), Tokens.TEMPO_XP).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_barra.value = alvo
