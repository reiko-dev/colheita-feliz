class_name BotaoDeIcone
extends Button
## Botão quadrado com um ícone e, se quiser, um nome embaixo. Creme quando
## neutro; verde-floresta com aro dourado aceso quando `ativo` está ligado: é
## assim que a barra mostra a ferramenta em uso.

## Ícones que já têm versão 3D (assets/ui/icones3d). Os outros seguem vetoriais.
const ICONES_3D := {
	"ponteiro": "tool_walk", "pa": "tool_soil", "ancinho": "tool_rake", "plantar": "tool_plant", "foice": "tool_harvest",
	"mover": "tool_move", "excluir": "tool_delete", "deposito": "hud_barn", "loja": "hud_market",
	"missoes": "hud_missions", "amigos": "hud_friends", "moeda": "currency_gold", "gema": "currency_gem",
	# Cards do menu da câmera (Codex, 2026-12-09).
	"cam_aproximar": "cam_zoom_in", "cam_afastar": "cam_zoom_out", "cam_seguir": "cam_follow",
	"cam_tela_cheia": "cam_fullscreen", "cam_foto": "cam_photo", "cam_opcoes": "cam_options",
	"cam_abrir": "cam_open", "cam_fechar": "cam_close",
	# Card Info do menu da plantação (Codex, 2026-12-14).
	"info": "info",
	# Guardar no estábulo (2026-12-14): o ícone da aba Animais.
	"estabulo": "cat_animals",
}

var ativo := false:
	set(valor):
		ativo = valor
		_aplicar_estilo()

## Creme com aro dourado aceso e clarão (o gatilho do leque da câmera).
var dourado := false:
	set(valor):
		dourado = valor
		_aplicar_estilo()

var _rotulo: Label
var _raio := 18
var _lado := 72.0
var _coluna: VBoxContainer
var _figura: TextureRect


func _init(nome_do_icone: String = "", texto: String = "", lado: float = 72.0, lado_do_icone: float = 40.0) -> void:
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(lado, lado)
	_lado = lado
	_raio = roundi(lado * 0.2)

	var coluna := VBoxContainer.new()
	_coluna = coluna
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.alignment = BoxContainer.ALIGNMENT_CENTER
	coluna.add_theme_constant_override("separation", -2)
	add_child(coluna)
	coluna.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	coluna.offset_bottom = -3.0

	if nome_do_icone != "":
		var em_3d := Tokens.icone_3d(String(ICONES_3D.get(nome_do_icone, "")))
		# O ícone 3D traz a sombra dentro do quadro: ganha um pouco mais de lado.
		_figura = Estilo.imagem(em_3d, lado_do_icone * 1.22) if em_3d != null else Estilo.imagem(Estilo.icone(nome_do_icone), lado_do_icone)
		_figura.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		coluna.add_child(_figura)
	if texto != "":
		_rotulo = Pecas.rotulo(texto, 14 if lado >= 80.0 else 13)
		_rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_rotulo.clip_text = true
		coluna.add_child(_rotulo)
	Pecas.dar_vida(self)
	_aplicar_estilo()


## Troca a figura do botão (ou põe uma, se ele nasceu sem ícone).
func definir_figura(textura: Texture2D, lado: float) -> void:
	if _figura == null:
		_figura = Estilo.imagem(textura, lado)
		_figura.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_coluna.add_child(_figura)
		_coluna.move_child(_figura, 0)
		return
	_figura.texture = textura


## Deixa o botão redondo (os botões do leque da câmera).
func arredondar() -> void:
	_raio = roundi(_lado * 0.5)
	_aplicar_estilo()


## A figura que o botão mostra, ou nulo se ele não tem.
func figura() -> Texture2D:
	return _figura.texture if _figura != null else null


func definir_texto(texto: String) -> void:
	if _rotulo != null:
		_rotulo.text = texto


func _aplicar_estilo() -> void:
	for estado: String in ["normal", "hover", "pressed", "disabled"]:
		var material := MaterialDeUI.ferramenta_selecionada(estado) if ativo else MaterialDeUI.ferramenta(estado)
		material.raio = float(_raio)
		if dourado and not ativo:
			var aceso := MaterialDeUI.ferramenta_selecionada(estado)
			material.aro = aceso.aro
			material.cores_do_aro = aceso.cores_do_aro
			material.paradas_do_aro = aceso.paradas_do_aro
			material.halo = aceso.halo
			material.halo_tamanho = aceso.halo_tamanho * clampf(_lado / 100.0, 0.5, 1.0)
		if ativo:
			# Em botão pequeno o aro e o clarão encolhem junto.
			var escala := clampf(_lado / 100.0, 0.5, 1.0)
			material.aro = maxf(2.0, material.aro * escala)
			material.halo_tamanho *= escala
			material.luz_de_dentro_tamanho *= escala
		add_theme_stylebox_override(estado, material)
	if _rotulo != null:
		_rotulo.add_theme_color_override("font_color", Tokens.TEXTO_NO_ESCURO if ativo else Tokens.TEXTO_NO_CLARO)
