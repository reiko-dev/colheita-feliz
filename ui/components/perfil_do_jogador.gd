class_name PerfilDoJogador
extends Control
## Perfil do alto à esquerda (layout E5): retrato do fazendeiro dentro da
## moldura, o nível num brasão pendurado embaixo do retrato e, ao lado, o
## cartão com o nome e a barra de XP. Abaixo, solto, o aviso de sincronia, que
## só aparece quando o progresso não está chegando ao servidor.
##
## A moldura enfeita o bloco inteiro (aro, brasão e cartão). Cada moldura é
## uma pasta em assets/ui/molduras/<id>/ com aro.png (centro vazio),
## brasao.png e cartao.png (esticado pelo meio). Ver MOLDURAS.

signal tocado

const RETRATO := "res://assets/ui/avatar/retrato_fazendeiro.png"
const ESTRELA := "res://assets/ui/feirinha/stat_star.png"
const PASTA := "res://assets/ui/molduras/%s/%s.png"

## Medidas de cada moldura, em pixels lógicos (1280x720). `aro`: lado do
## quadro do aro; `furo` e `furo_centro`: tamanho e centro do retrato atrás
## do furo, em fração do aro; `brasao`: tamanho
## do brasão; `cartao_margens`: margens do NinePatch do cartão, em pixels da
## arte (esquerda, cima, direita, baixo); `brilho`: força do halo atrás do
## retrato (0 desliga).
const MOLDURAS := {
	"lenda": {
		"aro": 112.0, "furo_centro": Vector2(0.491, 0.525), "furo": Vector2(0.62, 0.63), "brasao": Vector2(36, 45), "brasao_desce": 0.80,
		"cartao_margens": [115, 0, 200, 0], "cartao_altura": 74.0,
		"texto": Color("fff6e7"), "numero": Color("fff6e7"), "contorno": Color("17300f"), "brilho": 0.0,
	},
	# A básica, de quem começa: madeira clara e creme, sem louros nem joia.
	"iniciante": {
		"aro": 112.0, "furo_centro": Vector2(0.49, 0.528), "furo": Vector2(0.63, 0.63),
		"brasao": Vector2(34, 42), "brasao_desce": 0.78,
		"cartao_margens": [115, 0, 120, 0], "cartao_altura": 74.0,
		"texto": Color("2f4a2c"), "numero": Color("2f4a2c"), "contorno": Color("17300f"), "brilho": 0.0,
	},
	"colheita": {
		"aro": 112.0, "furo_centro": Vector2(0.49, 0.528), "furo": Vector2(0.63, 0.63),
		"brasao": Vector2(34, 42), "brasao_desce": 0.78,
		"cartao_margens": [115, 0, 120, 0], "cartao_altura": 74.0,
		"texto": Color("2f4a2c"), "numero": Color("2f4a2c"), "contorno": Color("17300f"), "brilho": 0.0,
	},
	"natal": {
		"aro": 112.0, "furo_centro": Vector2(0.49, 0.528), "furo": Vector2(0.63, 0.63),
		"brasao": Vector2(34, 42), "brasao_desce": 0.78,
		"cartao_margens": [115, 0, 120, 0], "cartao_altura": 74.0,
		"texto": Color("2f4a2c"), "numero": Color("2f4a2c"), "contorno": Color("17300f"), "brilho": 0.0,
	},
}

## Segundos de falha seguida antes de mostrar o aviso, para não piscar a cada
## oscilação da rede.
const ESPERA_DO_AVISO := 4.0

var moldura := "iniciante"

var _aro: TextureRect
var _retrato: TextureRect
var _brasao: TextureRect
var _numero: Label
var _cartao: NinePatchRect
var _nome: Label
var _barra: ProgressBar
var _texto_xp: Label
var _ponto: Control
var _aviso: PanelContainer
var _aviso_titulo: Label
var _aviso_detalhe: Label
var _tween: Tween
var _falha_desde := -1.0
var _estado := ""
var _xp_alvo := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_montar()


func _medidas() -> Dictionary:
	return MOLDURAS.get(moldura, MOLDURAS["iniciante"])


func _montar() -> void:
	var m := _medidas()
	var lado: float = m["aro"]
	var altura_do_cartao: float = m["cartao_altura"]
	var largura_do_cartao := 250.0
	custom_minimum_size = Vector2(lado * 0.5 + largura_do_cartao, lado + 10.0)

	# Cartão atrás, começando no meio do retrato.
	_cartao = NinePatchRect.new()
	_cartao.name = "Cartao"
	_cartao.texture = _textura(moldura, "cartao")
	var margens: Array = m["cartao_margens"]
	_cartao.patch_margin_left = margens[0]
	_cartao.patch_margin_top = margens[1]
	_cartao.patch_margin_right = margens[2]
	_cartao.patch_margin_bottom = margens[3]
	_cartao.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
	_cartao.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cartao)
	_cartao.position = Vector2(lado * 0.5, (lado - altura_do_cartao) * 0.5 - 4.0)
	_cartao.size = Vector2(largura_do_cartao, altura_do_cartao)
	# A arte é grande; o NinePatch desenha as margens em tamanho real, então a
	# escala do cartão inteiro reduz para caber na altura.
	var escala := altura_do_cartao / float(_cartao.texture.get_height()) if _cartao.texture != null else 1.0
	_cartao.scale = Vector2(escala, escala)
	_cartao.size = Vector2(largura_do_cartao / escala, altura_do_cartao / escala)

	var conteudo := VBoxContainer.new()
	conteudo.name = "NomeEXp"
	conteudo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	conteudo.add_theme_constant_override("separation", 0)
	conteudo.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(conteudo)
	conteudo.position = Vector2(lado * 0.5 + lado * 0.5 + 2.0, _cartao.position.y + 6.0)
	conteudo.size = Vector2(largura_do_cartao - lado * 0.5 - 22.0, altura_do_cartao - 14.0)

	_nome = Pecas.rotulo("", 21, m["texto"], Tokens.PESO_EXTRA)
	_nome.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_nome.clip_text = true
	conteudo.add_child(_nome)
	var linha := HBoxContainer.new()
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_theme_constant_override("separation", 4)
	conteudo.add_child(linha)
	var estrela := Pecas.imagem(load(ESTRELA), 24.0)
	estrela.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(estrela)
	_barra = ProgressBar.new()
	_barra.show_percentage = false
	_barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_barra.custom_minimum_size = Vector2(0, 17)
	_barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_barra.add_theme_stylebox_override("background", MaterialDeUI.trilho_de_xp())
	_barra.add_theme_stylebox_override("fill", MaterialDeUI.preenchimento_de_xp())
	linha.add_child(_barra)
	_texto_xp = Pecas.rotulo("", 13, Tokens.TEXTO_NO_ESCURO)
	_texto_xp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_texto_xp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_texto_xp.add_theme_color_override("font_outline_color", m["contorno"])
	_texto_xp.add_theme_constant_override("outline_size", 5)
	_barra.add_child(_texto_xp)
	_texto_xp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_texto_xp.offset_right = -8.0
	_texto_xp.offset_top = -1.0
	_texto_xp.offset_bottom = -1.0

	# Retrato atrás do furo do aro.
	var furo: Vector2 = (m["furo"] as Vector2) * lado
	_retrato = TextureRect.new()
	_retrato.name = "Retrato"
	_retrato.texture = load(RETRATO)
	_retrato.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_retrato.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_retrato.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_retrato.material = _mascara_redonda()
	add_child(_retrato)
	_retrato.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_retrato.size = furo
	_retrato.position = (m["furo_centro"] as Vector2) * lado - furo * 0.5

	_aro = TextureRect.new()
	_aro.name = "Aro"
	_aro.texture = _textura(moldura, "aro")
	_aro.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_aro.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_aro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_aro)
	_aro.size = Vector2(lado, lado)

	var tamanho_do_brasao: Vector2 = m["brasao"]
	_brasao = TextureRect.new()
	_brasao.name = "Brasao"
	_brasao.texture = _textura(moldura, "brasao")
	_brasao.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_brasao.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_brasao.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_brasao)
	_brasao.size = tamanho_do_brasao
	_brasao.position = Vector2(lado * 0.5 - tamanho_do_brasao.x * 0.5, lado * float(m["brasao_desce"]) - tamanho_do_brasao.y * 0.35)
	_numero = Pecas.rotulo("1", 20, m["numero"], Tokens.PESO_EXTRA)
	_numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_numero.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_brasao.add_child(_numero)
	_numero.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_numero.offset_bottom = -tamanho_do_brasao.y * 0.12

	# Pontinho vermelho de convidado, no alto do retrato.
	_ponto = Panel.new()
	_ponto.name = "Ponto"
	_ponto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ponto.add_theme_stylebox_override("panel", Estilo.caixa(Tokens.PERIGO, 7))
	add_child(_ponto)
	_ponto.size = Vector2(14, 14)
	_ponto.position = Vector2(lado * 0.78, lado * 0.16)
	_ponto.visible = false

	# Área de toque: retrato e cartão abrem a conta.
	var toque := Control.new()
	toque.name = "Toque"
	toque.mouse_filter = Control.MOUSE_FILTER_STOP
	toque.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_child(toque)
	toque.position = Vector2.ZERO
	toque.size = Vector2(lado * 0.5 + largura_do_cartao, lado)
	toque.gui_input.connect(func(evento: InputEvent) -> void:
		var botao := evento as InputEventMouseButton
		if botao != null and not botao.pressed and botao.button_index == MOUSE_BUTTON_LEFT:
			tocado.emit())
	_toque = toque

	# Aviso de sincronia, solto, embaixo do retrato.
	_aviso = Pecas.painel(MaterialDeUI.chip(Tokens.CAPSULA).com_margens(10.0, 4.0, 14.0, 5.0))
	_aviso.name = "AvisoDeSincronia"
	_aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_aviso)
	_aviso.position = Vector2(2.0, lado + 8.0)
	var linha_do_aviso := HBoxContainer.new()
	linha_do_aviso.add_theme_constant_override("separation", 8)
	linha_do_aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aviso.add_child(linha_do_aviso)
	var nuvem := Pecas.imagem(Estilo.icone("nuvem_sem"), 26.0)
	nuvem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha_do_aviso.add_child(nuvem)
	var textos := VBoxContainer.new()
	textos.add_theme_constant_override("separation", -3)
	textos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha_do_aviso.add_child(textos)
	_aviso_titulo = Pecas.rotulo("", 15, Tokens.TEXTO_NO_CLARO, Tokens.PESO_EXTRA)
	textos.add_child(_aviso_titulo)
	_aviso_detalhe = Pecas.rotulo("", 12, Tokens.TEXTO_FRACO_NO_CLARO, Tokens.PESO_SEMI)
	textos.add_child(_aviso_detalhe)
	_aviso.visible = false

var _toque: Control


## Troca a moldura e remonta o bloco, mantendo nome, nível e sincronia.
func usar_moldura(id: String) -> void:
	if not MOLDURAS.has(id) or id == moldura:
		return
	var nome_atual := _nome.text
	var convidado := _ponto.visible
	var numero := _numero.text
	var valor := _barra.value
	var maximo := _barra.max_value
	var xp := _texto_xp.text
	var dica := _toque.tooltip_text
	var titulo := _aviso_titulo.text
	var detalhe := _aviso_detalhe.text
	moldura = id
	for filho in get_children():
		remove_child(filho)
		filho.queue_free()
	_montar()
	_nome.text = nome_atual
	_ponto.visible = convidado
	_numero.text = numero
	_barra.max_value = maximo
	_barra.value = valor
	_texto_xp.text = xp
	_toque.tooltip_text = dica
	_aviso_titulo.text = titulo
	_aviso_detalhe.text = detalhe
	_aviso_detalhe.visible = detalhe != ""
	_atualizar_aviso()


func moldura_atual() -> String:
	return moldura



## Só o retrato na moldura (aro e brasão com o número), sem o cartão: a peça
## que a janela de molduras mostra em cada card. `lado` é o lado do aro.
static func medalhao(id: String, lado: float, nivel: int = 1) -> Control:
	var m: Dictionary = MOLDURAS.get(id, MOLDURAS["iniciante"])
	var escala := lado / float(m["aro"])
	var raiz := Control.new()
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tamanho_do_brasao: Vector2 = (m["brasao"] as Vector2) * escala
	raiz.custom_minimum_size = Vector2(lado, lado * float(m["brasao_desce"]) + tamanho_do_brasao.y * 0.65)
	var furo: Vector2 = (m["furo"] as Vector2) * lado
	var retrato := TextureRect.new()
	retrato.texture = load(RETRATO)
	retrato.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	retrato.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	retrato.mouse_filter = Control.MOUSE_FILTER_IGNORE
	retrato.material = _mascara_redonda()
	raiz.add_child(retrato)
	retrato.size = furo
	retrato.position = (m["furo_centro"] as Vector2) * lado - furo * 0.5
	for peca: String in ["aro", "brasao"]:
		var imagem := TextureRect.new()
		imagem.name = peca.capitalize()
		imagem.texture = _textura(id, peca)
		imagem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		imagem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		imagem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		raiz.add_child(imagem)
		if peca == "aro":
			imagem.size = Vector2(lado, lado)
		else:
			imagem.size = tamanho_do_brasao
			imagem.position = Vector2(lado * 0.5 - tamanho_do_brasao.x * 0.5, lado * float(m["brasao_desce"]) - tamanho_do_brasao.y * 0.35)
			var numero := Pecas.rotulo(str(nivel), maxi(10, roundi(20.0 * escala)), m["numero"], Tokens.PESO_EXTRA)
			numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			numero.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			imagem.add_child(numero)
			numero.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			numero.offset_bottom = -tamanho_do_brasao.y * 0.12
	return raiz


## Peça da moldura; sem a arte, usa a da Iniciante.
static func _textura(id: String, peca: String) -> Texture2D:
	var caminho := PASTA % [id, peca]
	if not ResourceLoader.exists(caminho):
		caminho = PASTA % ["iniciante", peca]
	return load(caminho) as Texture2D


static func _mascara_redonda() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
void fragment() {
	float d = distance(UV, vec2(0.5));
	vec4 cor = texture(TEXTURE, UV);
	vec3 fundo = mix(vec3(0.93, 0.89, 0.78), vec3(0.84, 0.80, 0.68), UV.y);
	COLOR = vec4(mix(fundo, cor.rgb, cor.a), 1.0 - smoothstep(0.48, 0.5, d));
}
"""
	material.shader = shader
	return material


## Nível e progresso. Com `animar`, a barra corre até o valor novo.
func mostrar_nivel(nivel: int, xp: int, xp_para_subir: int, animar: bool = false) -> void:
	var para_subir := maxi(1, xp_para_subir)
	_numero.text = str(nivel)
	_numero.add_theme_font_size_override("font_size", 20 if nivel < 100 else 16)
	_barra.max_value = para_subir
	_texto_xp.text = "%s/%s" % [Textos.numero_abreviado(xp), Textos.numero_abreviado(para_subir)]
	_toque.tooltip_text = "Nível %d\n%s de %s XP\nFaltam %s XP para o nível %d" % [
		nivel, Textos.numero_curto(xp), Textos.numero_curto(para_subir), Textos.numero_curto(maxi(0, para_subir - xp)), nivel + 1,
	]
	var alvo := clampi(xp, 0, para_subir)
	_xp_alvo = alvo
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if animar and is_inside_tree():
		_tween = create_tween()
		_tween.tween_property(_barra, "value", float(alvo), Tokens.TEMPO_XP).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_barra.value = alvo


func mostrar_nome(nome: String, convidado: bool) -> void:
	_nome.text = nome
	_ponto.visible = convidado


func nome() -> String:
	return _nome.text


func texto_do_nivel() -> String:
	return _numero.text


func xp() -> int:
	return roundi(_barra.value) if _tween == null or not _tween.is_valid() else _xp_alvo


func xp_para_subir() -> int:
	return roundi(_barra.max_value)


func texto_do_xp() -> String:
	return _texto_xp.text


## Estado da sincronia: só "sem_conexao" e "servidor_com_problema" mostram o
## aviso, e só depois de ESPERA_DO_AVISO segundos seguidos de falha.
func mostrar_sincronia(estado: String, titulo: String, detalhe: String) -> void:
	var falhou := estado in ["sem_conexao", "servidor_com_problema"]
	if falhou and _falha_desde < 0.0:
		_falha_desde = Time.get_ticks_msec() / 1000.0
	elif not falhou:
		_falha_desde = -1.0
	_estado = estado
	_aviso_titulo.text = titulo
	_aviso_detalhe.text = detalhe
	_aviso_detalhe.visible = detalhe != ""
	_atualizar_aviso()


func aviso_visivel() -> bool:
	return _aviso.visible


func _process(_delta: float) -> void:
	if _falha_desde >= 0.0 and not _aviso.visible:
		_atualizar_aviso()


func _atualizar_aviso() -> void:
	_aviso.visible = _falha_desde >= 0.0 and Time.get_ticks_msec() / 1000.0 - _falha_desde >= ESPERA_DO_AVISO
