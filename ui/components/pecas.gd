class_name Pecas
extends RefCounted
## Peças prontas do tema Modern Organic: rótulos, botões, cápsulas, selos e
## cards. Cada uma usa os Tokens e os materiais de MaterialDeUI; nenhuma conhece
## regra do jogo. Quem monta tela pede a peça aqui, em vez de pintar na mão.


static func rotulo(texto: String, tamanho: int = Tokens.LETRA_CORPO, cor: Color = Tokens.TEXTO_NO_CLARO, peso: int = Tokens.PESO_EXTRA) -> Label:
	var novo := Label.new()
	novo.text = texto
	novo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	novo.add_theme_font_override("font", Tokens.fonte(peso))
	novo.add_theme_font_size_override("font_size", tamanho)
	novo.add_theme_color_override("font_color", cor)
	return novo


## Rótulo sobre verde ou HUD escuro, com a sombra discreta que a direção admite.
static func rotulo_no_escuro(texto: String, tamanho: int = Tokens.LETRA_CORPO, peso: int = Tokens.PESO_EXTRA) -> Label:
	var novo := rotulo(texto, tamanho, Tokens.TEXTO_NO_ESCURO, peso)
	novo.add_theme_color_override("font_shadow_color", Color(0.06, 0.12, 0.07, 0.45))
	novo.add_theme_constant_override("shadow_offset_x", 0)
	novo.add_theme_constant_override("shadow_offset_y", 1)
	return novo


static func imagem(textura: Texture2D, lado: float) -> TextureRect:
	var figura := TextureRect.new()
	figura.texture = textura
	figura.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	figura.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	figura.custom_minimum_size = Vector2(lado, lado)
	figura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return figura


static func painel(material: StyleBox) -> PanelContainer:
	var caixa := PanelContainer.new()
	caixa.add_theme_stylebox_override("panel", material)
	return caixa


## Liga hover, aperto e soltura: a peça cresce 2% sob o mouse e encolhe ao
## toque, a partir do centro, sem empurrar as vizinhas.
static func dar_vida(botao: BaseButton) -> void:
	var animar := func(escala: float, tempo: float) -> void:
		if not botao.is_inside_tree() or botao.disabled:
			return
		botao.pivot_offset = botao.size * 0.5
		var tween := botao.create_tween()
		tween.tween_property(botao, "scale", Vector2.ONE * escala, tempo).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	botao.mouse_entered.connect(func() -> void: animar.call(Tokens.ESCALA_HOVER, Tokens.TEMPO_HOVER))
	botao.mouse_exited.connect(func() -> void: animar.call(1.0, Tokens.TEMPO_SOLTURA))
	botao.button_down.connect(func() -> void: animar.call(Tokens.ESCALA_APERTO, Tokens.TEMPO_APERTO))
	botao.button_up.connect(func() -> void: animar.call(1.0, Tokens.TEMPO_SOLTURA))


static func _botao_de_texto(texto: String, tamanho: int, altura: float, cor_do_texto: Color) -> Button:
	var botao := Button.new()
	botao.text = texto
	botao.custom_minimum_size = Vector2(0.0, altura)
	botao.add_theme_font_override("font", Tokens.fonte(Tokens.PESO_EXTRA))
	botao.add_theme_font_size_override("font_size", tamanho)
	for estado: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		botao.add_theme_color_override(estado, cor_do_texto)
	dar_vida(botao)
	return botao


static func _foco(no_escuro: bool, r: float = Tokens.CAPSULA) -> StyleBoxFlat:
	var foco := StyleBoxFlat.new()
	foco.draw_center = false
	foco.border_color = Tokens.FOCO_NO_ESCURO if no_escuro else Tokens.FOCO_NO_CLARO
	foco.set_border_width_all(3)
	foco.set_corner_radius_all(roundi(r) if r >= 0.0 else 100)
	foco.set_expand_margin_all(4.0)
	foco.anti_aliasing_size = 1.0
	return foco


## Primary Green: a ação principal da tela. `grande` é o CTA da Feirinha.
static func botao_de_acao(texto: String, grande: bool = false) -> Button:
	var altura := Tokens.ALTURA_DO_CTA if grande else 50.0
	var botao := _botao_de_texto(texto, Tokens.LETRA_CTA if grande else 20, altura, Tokens.TEXTO_NO_ESCURO)
	botao.add_theme_color_override("font_disabled_color", Color("eef0e4"))
	botao.add_theme_color_override("font_shadow_color", Color(0.05, 0.15, 0.06, 0.45))
	botao.add_theme_constant_override("shadow_offset_y", 1)
	botao.add_theme_constant_override("shadow_offset_x", 0)
	var margem := 30.0 if grande else 24.0
	for estado: String in ["normal", "hover", "pressed", "disabled"]:
		botao.add_theme_stylebox_override(estado, MaterialDeUI.acao(estado).com_margem(margem, 6.0))
	botao.add_theme_stylebox_override("focus", _foco(false))
	return botao


static func botao_secundario(texto: String) -> Button:
	var botao := _botao_de_texto(texto, 20, 50.0, Tokens.TEXTO_NO_CLARO)
	botao.add_theme_color_override("font_disabled_color", Color("8f8674"))
	for estado: String in ["normal", "hover", "pressed", "disabled"]:
		botao.add_theme_stylebox_override(estado, MaterialDeUI.secundario(estado).com_margem(24.0, 6.0))
	botao.add_theme_stylebox_override("focus", _foco(false))
	return botao


static func botao_de_perigo(texto: String) -> Button:
	var botao := _botao_de_texto(texto, 20, 50.0, Tokens.TEXTO_NO_ESCURO)
	for estado: String in ["normal", "hover", "pressed"]:
		botao.add_theme_stylebox_override(estado, MaterialDeUI.perigo(estado).com_margem(24.0, 6.0))
	botao.add_theme_stylebox_override("focus", _foco(false))
	return botao


## Aba ou filtro em pílula.
static func pilula(texto: String, ligada: bool, altura: float = 40.0) -> Button:
	var botao := _botao_de_texto(texto, 17, altura, Tokens.TEXTO_NO_ESCURO if ligada else Tokens.TEXTO_NO_CLARO)
	for estado: String in ["normal", "hover", "pressed"]:
		botao.add_theme_stylebox_override(estado, MaterialDeUI.pilula(ligada, estado).com_margem(18.0, 4.0))
	botao.add_theme_stylebox_override("focus", _foco(ligada))
	return botao


## Price Pill: moeda (ou gema) e valor em marrom sobre ouro acetinado.
static func preco(valor: String, icone: Texture2D, tamanho: int = Tokens.LETRA_PRECO) -> PanelContainer:
	var caixa := painel(MaterialDeUI.preco().com_margens(8.0, 2.0, 16.0, 3.0))
	caixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var linha := HBoxContainer.new()
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.alignment = BoxContainer.ALIGNMENT_CENTER
	linha.add_theme_constant_override("separation", 8)
	caixa.add_child(linha)
	if icone != null:
		linha.add_child(imagem(icone, tamanho * 1.25))
	linha.add_child(rotulo(valor, tamanho))
	return caixa


## Contador do alto: cápsula escura, ícone à esquerda e valor que não dança.
static func contador(icone: Texture2D, valor: String, largura: float = 0.0) -> PanelContainer:
	var caixa := painel(MaterialDeUI.capsula_do_hud().com_margens(8.0, 2.0, 20.0, 3.0))
	caixa.custom_minimum_size = Vector2(largura, Tokens.ALTURA_DO_CONTADOR)
	var linha := HBoxContainer.new()
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_theme_constant_override("separation", 10)
	caixa.add_child(linha)
	if icone != null:
		linha.add_child(imagem(icone, 34.0))
	var numero := rotulo_no_escuro(valor, Tokens.LETRA_CONTADOR)
	numero.name = "Valor"
	numero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	linha.add_child(numero)
	return caixa


## Selo vermelho de notificação. Fica no canto de cima à direita do dono.
static func selo(texto: String) -> PanelContainer:
	var caixa := painel(MaterialDeUI.selo().com_margens(9.0, 0.0, 9.0, 1.0))
	caixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caixa.custom_minimum_size = Vector2(Tokens.LADO_DO_SELO, Tokens.LADO_DO_SELO)
	var numero := rotulo(texto, Tokens.LETRA_SELO, Tokens.TEXTO_NO_ESCURO)
	numero.name = "Valor"
	numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	numero.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caixa.add_child(numero)
	return caixa


## Dica curta: verde escuro opaco.
static func dica(texto: String) -> PanelContainer:
	var caixa := painel(MaterialDeUI.dica().com_margem(16.0, 8.0))
	caixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caixa.add_child(rotulo_no_escuro(texto, Tokens.LETRA_CORPO, Tokens.PESO_SEMI))
	return caixa
