extends SceneTree
## Mockups do canto de cima à esquerda da HUD (nível, XP, avatar e aviso de
## sincronização), desenhados com as peças reais da direção Modern Organic por
## cima da cena do jogo. Só para escolher a opção; não muda o jogo.
##
## Uso: godot --path . --rendering-driver opengl3 --windowed --resolution 1920x1080 \
##        -s tools/mockups/topo_hud.gd -- --fotos=<pasta>

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://mockup_topo_hud.json"
const RETRATO := "res://assets/ui/avatar/retrato_fazendeiro.png"
const ESTRELA := "res://assets/ui/feirinha/stat_star.png"

const NIVEL := 8
const XP := 1800
const PARA_SUBIR := 12800
const NOME := "Reiko"
const FILA := 3

var _fotos := "/tmp/mockups"
var _cena: Node
var _camada: CanvasLayer


func _init() -> void:
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--fotos="):
			_fotos = argumento.trim_prefix("--fotos=")
	DirAccess.make_dir_recursive_absolute(_fotos)
	LocalSaveRepository.new(SAVE).apagar()
	_rodar()


func _esperar(segundos: float) -> void:
	await create_timer(segundos).timeout


func _foto(nome: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_fotos, nome])


func _rodar() -> void:
	await process_frame
	_cena = (load(CENA) as PackedScene).instantiate()
	_cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE]))
	root.add_child(_cena)
	await _esperar(0.8)
	var hud: FarmHud = _cena.get("_hud")
	# Limpa o alto: some o canto atual e o tutorial, ficam moedas e gemas.
	for nome in ["Topo"]:
		var no := hud.find_child(nome, true, false) as CanvasItem
		if no != null:
			no.visible = false
	for filho in hud.find_children("*", "PainelDoTutorial", true, false):
		(filho as CanvasItem).visible = false
	var tutorial := hud.find_child("Tutorial", true, false) as CanvasItem
	if tutorial != null:
		tutorial.visible = false
	await _esperar(0.3)
	await _foto("00-sem-canto")

	_camada = CanvasLayer.new()
	_camada.layer = 50
	root.add_child(_camada)
	var raiz := Control.new()
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_camada.add_child(raiz)

	var opcoes := {
		"A-cartao": _opcao_cartao,
		"B-anel": _opcao_anel,
		"C-faixa": _opcao_faixa,
		"D-minima": _opcao_minima,
	}
	for chave: String in opcoes:
		for offline in [false, true]:
			for filho in raiz.get_children():
				filho.queue_free()
			await process_frame
			var bloco: Control = (opcoes[chave] as Callable).call(offline)
			raiz.add_child(bloco)
			bloco.position = Vector2(14, 14)
			await _esperar(0.25)
			await _foto("%s-%s" % [chave, "offline" if offline else "normal"])
	quit()


# --- Peças comuns ---

## Retrato redondo do fazendeiro com aro de ouro.
func _avatar(lado: float, aro: float = 3.0) -> Control:
	var caixa := _Desenho.new()
	caixa.custom_minimum_size = Vector2(lado, lado)
	caixa.size = Vector2(lado, lado)
	caixa.desenho = func(c: Control) -> void:
		var centro := c.size * 0.5
		var r := lado * 0.5
		c.draw_circle(centro + Vector2(0, 2.5), r + 0.5, Color(Tokens.SOMBRA, 0.25))
		c.draw_circle(centro, r, Tokens.OURO_CORES[2])
		c.draw_circle(centro - Vector2(0, 0.8), r - 1.0, Tokens.OURO_CORES[1])
		c.draw_circle(centro, r - aro, Tokens.OURO_SOMBRA.darkened(0.3))
		c.draw_circle(centro, r - aro - 1.0, Color("7fae5a"))
	var foto := TextureRect.new()
	foto.texture = load(RETRATO)
	foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	foto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
void fragment() {
	float d = distance(UV, vec2(0.5));
	vec4 cor = texture(TEXTURE, UV);
	vec3 fundo = mix(vec3(0.62, 0.78, 0.45), vec3(0.42, 0.62, 0.33), UV.y);
	COLOR = vec4(mix(fundo, cor.rgb, cor.a), 1.0 - smoothstep(0.485, 0.5, d));
}
"""
	material.shader = shader
	foto.material = material
	caixa.add_child(foto)
	foto.position = Vector2.ONE * (aro + 1.0)
	foto.size = Vector2.ONE * (lado - 2.0 * (aro + 1.0))
	return caixa


func _barra_de_xp(largura: float, altura: float, com_texto: bool = true, tamanho: int = Tokens.LETRA_LEGENDA) -> ProgressBar:
	var barra := ProgressBar.new()
	barra.show_percentage = false
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barra.custom_minimum_size = Vector2(largura, altura)
	barra.add_theme_stylebox_override("background", MaterialDeUI.trilho_de_xp())
	barra.add_theme_stylebox_override("fill", MaterialDeUI.preenchimento_de_xp())
	barra.max_value = PARA_SUBIR
	barra.value = XP
	if com_texto:
		var texto := Pecas.rotulo(_xp_texto(), tamanho, Tokens.TEXTO_NO_ESCURO)
		texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		texto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		texto.add_theme_color_override("font_outline_color", Color("17300f"))
		texto.add_theme_constant_override("outline_size", 5)
		barra.add_child(texto)
		texto.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		texto.offset_top = -1.0
		texto.offset_bottom = -1.0
	return barra


func _xp_texto() -> String:
	return "%s/%s" % [Textos.numero_abreviado(XP), Textos.numero_abreviado(PARA_SUBIR)]


func _estrela(lado: float) -> TextureRect:
	return Pecas.imagem(load(ESTRELA), lado)


## Selo hexagonal pequeno só com o número.
func _hexa(largura: float, altura: float, so_numero: bool) -> MedalhaoDeNivel:
	var m := MedalhaoDeNivel.new(largura, altura)
	m.prefixo = "" if so_numero else "Nv"
	m.nivel = NIVEL
	m.size = Vector2(largura, altura)
	if so_numero:
		var rotulo := m.get_child(0) as Label
		rotulo.text = str(NIVEL)
		rotulo.add_theme_font_size_override("font_size", int(altura * 0.5))
	return m


## O aviso que só aparece quando a sincronização falha.
func _aviso_de_sincronia() -> Control:
	var material := MaterialDeUI.chip(Tokens.CAPSULA)
	var pilula := Pecas.painel(material.com_margens(8.0, 4.0, 12.0, 4.0))
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 6)
	pilula.add_child(linha)
	var bola := _Desenho.new()
	bola.custom_minimum_size = Vector2(24, 24)
	bola.desenho = func(c: Control) -> void:
		c.draw_circle(Vector2(12, 12), 12.0, Tokens.AVISO)
		c.draw_circle(Vector2(12, 11.4), 10.6, Color("e9b552"))
	var nuvem := Pecas.imagem(Estilo.icone("nuvem_sem"), 18.0)
	bola.add_child(nuvem)
	nuvem.position = Vector2(3, 3)
	linha.add_child(bola)
	var textos := VBoxContainer.new()
	textos.add_theme_constant_override("separation", -4)
	linha.add_child(textos)
	textos.add_child(Pecas.rotulo("Sem conexão", 14, Tokens.TEXTO_NO_CLARO, Tokens.PESO_EXTRA))
	textos.add_child(Pecas.rotulo("%d ações esperando para salvar" % FILA, 11, Tokens.TEXTO_FRACO_NO_CLARO, Tokens.PESO_SEMI))
	return pilula


## Pontinho de atenção (âmbar) com a nuvem cortada, para pôr sobre o avatar.
func _ponto_de_sincronia(lado: float = 22.0) -> Control:
	var bola := _Desenho.new()
	bola.custom_minimum_size = Vector2(lado, lado)
	bola.size = Vector2(lado, lado)
	bola.desenho = func(c: Control) -> void:
		var centro := Vector2(lado, lado) * 0.5
		c.draw_circle(centro + Vector2(0, 1.5), lado * 0.5, Color(Tokens.SOMBRA, 0.3))
		c.draw_circle(centro, lado * 0.5, Tokens.TEXTO_NO_ESCURO)
		c.draw_circle(centro, lado * 0.5 - 2.0, Tokens.AVISO)
	var nuvem := Pecas.imagem(Estilo.icone("nuvem_sem"), lado * 0.62)
	bola.add_child(nuvem)
	nuvem.position = Vector2.ONE * lado * 0.19
	return bola


func _nome(tamanho: int, cor: Color) -> Label:
	return Pecas.rotulo(NOME, tamanho, cor, Tokens.PESO_EXTRA)


# --- A: cartão de perfil creme ---
## Avatar redondo com o selo do nível no canto, nome e a barra com a estrela.
func _opcao_cartao(offline: bool) -> Control:
	var bloco := VBoxContainer.new()
	bloco.add_theme_constant_override("separation", 6)
	var cartao := Pecas.painel(MaterialDeUI.card(26.0).com_margens(8.0, 7.0, 16.0, 7.0))
	cartao.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bloco.add_child(cartao)
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 10)
	cartao.add_child(linha)
	var ancora := Control.new()
	ancora.custom_minimum_size = Vector2(64, 64)
	linha.add_child(ancora)
	ancora.add_child(_avatar(64.0))
	var hexa := _hexa(34.0, 28.0, true)
	ancora.add_child(hexa)
	hexa.position = Vector2(40, 40)
	if offline:
		var ponto := _ponto_de_sincronia()
		ancora.add_child(ponto)
		ponto.position = Vector2(-4, -4)
	var coluna := VBoxContainer.new()
	coluna.alignment = BoxContainer.ALIGNMENT_CENTER
	coluna.add_theme_constant_override("separation", 4)
	linha.add_child(coluna)
	var topo := HBoxContainer.new()
	topo.add_theme_constant_override("separation", 10)
	coluna.add_child(topo)
	var nome := _nome(19, Tokens.TEXTO_NO_CLARO)
	nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topo.add_child(nome)
	var xp := Pecas.rotulo(_xp_texto() + " XP", 13, Tokens.TEXTO_FRACO_NO_CLARO, Tokens.PESO_EXTRA)
	xp.size_flags_vertical = Control.SIZE_SHRINK_END
	topo.add_child(xp)
	var trilho := HBoxContainer.new()
	trilho.add_theme_constant_override("separation", 4)
	coluna.add_child(trilho)
	trilho.add_child(_estrela(24.0))
	var barra := _barra_de_xp(160.0, 12.0, false)
	barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trilho.add_child(barra)
	if offline:
		var aviso := _aviso_de_sincronia()
		aviso.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		bloco.add_child(aviso)
	return bloco


# --- B: anel de XP em volta do avatar ---
## O progresso é um anel verde em volta do retrato; o nível numa fita embaixo.
func _opcao_anel(offline: bool) -> Control:
	var bloco := Control.new()
	bloco.custom_minimum_size = Vector2(320, 120)
	var lado := 84.0
	var anel := _Desenho.new()
	anel.size = Vector2(lado + 14, lado + 14)
	anel.desenho = func(c: Control) -> void:
		var centro := c.size * 0.5
		var r := c.size.x * 0.5 - 4.0
		c.draw_circle(centro + Vector2(0, 3), r + 4.0, Color(Tokens.SOMBRA, 0.22))
		c.draw_circle(centro, r + 4.0, Tokens.HUD_BASE)
		c.draw_arc(centro, r, 0.0, TAU, 64, Tokens.XP_TRILHO.darkened(0.3), 6.0, true)
		var fim := -PI * 0.5 + TAU * float(XP) / PARA_SUBIR
		c.draw_arc(centro, r, -PI * 0.5, fim, 48, Tokens.XP, 6.0, true)
		c.draw_circle(centro + Vector2(cos(fim), sin(fim)) * r, 3.0, Color("d9ff9e"))
	bloco.add_child(anel)
	var avatar := _avatar(lado - 4.0, 2.5)
	bloco.add_child(avatar)
	avatar.position = Vector2(9, 9)
	# Fita do nível embaixo do anel.
	var fita := Pecas.painel(MaterialDeUI.placa().com_margens(12.0, 1.0, 12.0, 2.0))
	fita.add_child(Pecas.rotulo_no_escuro("Nv %d" % NIVEL, 17))
	bloco.add_child(fita)
	fita.position = Vector2(18, lado - 2)
	# Ao lado: nome e quanto falta, numa cápsula escura como a das moedas.
	var capsula := Pecas.painel(MaterialDeUI.capsula_do_hud().com_margens(22.0, 5.0, 16.0, 6.0))
	bloco.add_child(capsula)
	capsula.position = Vector2(lado + 2, 22)
	capsula.z_index = -1
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", -2)
	capsula.add_child(coluna)
	coluna.add_child(_nome(17, Tokens.TEXTO_NO_ESCURO))
	var xp := HBoxContainer.new()
	xp.add_theme_constant_override("separation", 4)
	coluna.add_child(xp)
	xp.add_child(_estrela(18.0))
	xp.add_child(Pecas.rotulo(_xp_texto() + " XP", 13, Tokens.TEXTO_FRACO_NO_ESCURO, Tokens.PESO_FORTE))
	if offline:
		var ponto := _ponto_de_sincronia(26.0)
		bloco.add_child(ponto)
		ponto.position = Vector2(lado - 14, 2)
		var aviso := _aviso_de_sincronia()
		bloco.add_child(aviso)
		aviso.position = Vector2(0, lado + 32)
	return bloco


# --- C: faixa escura, igual às moedas e gemas ---
## Avatar grande saindo da faixa; nome e selo de ouro em cima, barra embaixo.
func _opcao_faixa(offline: bool) -> Control:
	var bloco := Control.new()
	bloco.custom_minimum_size = Vector2(340, 110)
	var faixa := Pecas.painel(MaterialDeUI.capsula_do_hud().com_margens(66.0, 5.0, 14.0, 8.0))
	bloco.add_child(faixa)
	faixa.position = Vector2(14, 8)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 2)
	faixa.add_child(coluna)
	var topo := HBoxContainer.new()
	topo.add_theme_constant_override("separation", 8)
	coluna.add_child(topo)
	topo.add_child(_nome(17, Tokens.TEXTO_NO_ESCURO))
	var selo := Pecas.painel(MaterialDeUI.chip(Tokens.CAPSULA).com_margens(7.0, 0.0, 8.0, 0.0))
	selo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	selo.add_child(Pecas.rotulo("Nv %d" % NIVEL, 13, Tokens.TEXTO_NO_CLARO, Tokens.PESO_EXTRA))
	topo.add_child(selo)
	var trilho := HBoxContainer.new()
	trilho.add_theme_constant_override("separation", 4)
	coluna.add_child(trilho)
	var barra := _barra_de_xp(168.0, 20.0, true, 13)
	barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trilho.add_child(barra)
	trilho.add_child(_estrela(22.0))
	var avatar := _avatar(72.0)
	bloco.add_child(avatar)
	avatar.position = Vector2(0, 0)
	if offline:
		var ponto := _ponto_de_sincronia()
		bloco.add_child(ponto)
		ponto.position = Vector2(54, 54)
		var aviso := _aviso_de_sincronia()
		bloco.add_child(aviso)
		aviso.position = Vector2(8, 82)
	return bloco


# --- D: a de hoje, enxuta ---
## Mantém o medalhão e a barra de hoje, troca o chip do nome por um avatar
## redondo pequeno e põe a estrela no fim da barra.
func _opcao_minima(offline: bool) -> Control:
	var bloco := VBoxContainer.new()
	bloco.add_theme_constant_override("separation", 6)
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 6)
	bloco.add_child(linha)
	var ancora := Control.new()
	ancora.custom_minimum_size = Vector2(56, 63)
	linha.add_child(ancora)
	var avatar := _avatar(54.0)
	ancora.add_child(avatar)
	avatar.position = Vector2(0, 4)
	if offline:
		var ponto := _ponto_de_sincronia()
		ancora.add_child(ponto)
		ponto.position = Vector2(36, 40)
	var nivel := NivelEXp.new(170.0)
	nivel.mostrar(NIVEL, XP, PARA_SUBIR)
	linha.add_child(nivel)
	var estrela := _estrela(30.0)
	estrela.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(estrela)
	estrela.custom_minimum_size = Vector2(30, 30)
	# A estrela encosta no fim da barra.
	linha.add_theme_constant_override("separation", 4)
	if offline:
		var aviso := _aviso_de_sincronia()
		aviso.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		bloco.add_child(aviso)
	return bloco


## Control que desenha por uma função.
class _Desenho extends Control:
	var desenho: Callable

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if desenho.is_valid():
			desenho.call(self)
