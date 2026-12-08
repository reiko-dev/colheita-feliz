extends Control
## Vitrine do tema Modern Organic: cena interna, fora do jogo, para aprovar a
## direção de arte antes de migrar as telas. Quatro páginas:
##   1. a composição da referência aprovada (HUD, Feirinha e barra) com os
##      valores de exemplo do documento (Nv 6, 94.275, 12, Milho 5, Cenoura 25);
##   2. a HUD completa do jogo, com tudo o que existe hoje;
##   3. a Feirinha completa (abas, grade, detalhe e quantidade);
##   4. os componentes soltos, com todos os estados.
##
## Os números e textos daqui são de exemplo: nada vem das regras do jogo.
## Rodar: godot --path . ui/showcase/vitrine_de_componentes.tscn -- --pagina=2
## As teclas 1 a 4 trocam de página.

const FUNDO := "res://ui/showcase/fundo_do_quintal.jpg"
const PAGINAS := 4
## Opções de encaixe do toldo da Feirinha (`-- --toldo=N`): arte, quanto sobra
## de cada lado da janela e quanto a barra de babados cai por cima dela.
const TOLDOS: Array[Dictionary] = [
	{"arte": "shop_awning_a", "sobra": 12.0, "queda": 10.0},
	{"arte": "shop_awning_b", "sobra": 0.0, "queda": 14.0},
	{"arte": "shop_awning_c", "sobra": 20.0, "queda": 24.0},
]
## Folga transparente em volta do toldo no arquivo (para a sombra), na largura de 1600.
const FOLGA_DO_TOLDO := 28.0
const FERRAMENTAS: Array[Array] = [
	["tool_walk", "ponteiro", "Andar"], ["tool_soil", "pa", "Terra"], ["tool_plant", "plantar", "Plantar"],
	["tool_harvest", "foice", "Colher"], ["tool_move", "mover", "Mover"], ["tool_delete", "excluir", "Excluir"],
]

var _toldo := 1
var _pagina := 1
var _palco: Control
var _fotos: Dictionary = {}


func _ready() -> void:
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--pagina="):
			_pagina = clampi(int(argumento.trim_prefix("--pagina=")), 1, PAGINAS)
		if argumento.begins_with("--toldo="):
			_toldo = clampi(int(argumento.trim_prefix("--toldo=")), 1, TOLDOS.size())
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fundo := TextureRect.new()
	fundo.texture = load(FUNDO)
	fundo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fundo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fundo)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_palco = Control.new()
	_palco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_palco)
	_palco.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await _fotografar()
	_mostrar()
	set_meta("pronta", true)


func _unhandled_key_input(evento: InputEvent) -> void:
	var tecla := evento as InputEventKey
	if tecla != null and tecla.pressed and tecla.keycode >= KEY_1 and tecla.keycode < KEY_1 + PAGINAS:
		_pagina = tecla.keycode - KEY_1 + 1
		_mostrar()


## Fotos das plantas maduras, tiradas dos modelos 3D do jogo.
func _fotografar() -> void:
	var fotografo := CropSnapshot.new()
	add_child(fotografo)
	var culturas := Regras.culturas()
	for id: String in culturas:
		var fotos := await fotografo.fotografar(culturas[id], [1.0], 384)
		if not fotos.is_empty():
			_fotos[id] = _aparar(fotos[0])
	fotografo.queue_free()


## Corta a sobra transparente em volta da foto, para a planta encher o card.
func _aparar(textura: Texture2D) -> Texture2D:
	var usado := textura.get_image().get_used_rect()
	if usado.size.x <= 0 or usado.size.y <= 0:
		return textura
	var lado := maxi(usado.size.x, usado.size.y) + 8
	var centro := usado.get_center()
	var recorte := AtlasTexture.new()
	recorte.atlas = textura
	@warning_ignore("integer_division")
	recorte.region = Rect2(centro.x - lado / 2, centro.y - lado / 2, lado, lado)
	return recorte


func _mostrar() -> void:
	for filho in _palco.get_children():
		filho.queue_free()
	match _pagina:
		1:
			_pagina_da_referencia()
		2:
			_pagina_da_hud_completa()
		3:
			_pagina_da_feirinha()
		4:
			_pagina_dos_componentes()


# --- Apoio ---

func _icone(nome_3d: String, antigo: String = "") -> Texture2D:
	var textura := Tokens.icone_3d(nome_3d)
	if textura == null and antigo != "":
		textura = Estilo.icone(antigo)
	return textura


## Ícone de produto da cultura (gerado no estilo da referência); sem ele, cai
## na foto do modelo 3D do jogo.
const PRODUTOS := {
	"milho": "crop_corn", "alface": "crop_lettuce", "rabanete": "crop_radish", "cenoura": "crop_carrot",
	"tomate": "crop_tomato", "batata": "crop_potato", "morango": "crop_strawberry", "trigo": "crop_wheat",
	"abobora": "crop_pumpkin", "arroz": "crop_rice",
}


func _foto(id: String) -> Texture2D:
	var produto := Tokens.icone_3d(String(PRODUTOS.get(id, "")))
	if produto != null:
		return produto
	return _fotos.get(id, Estilo.icone("semente"))


func _por(no: Control, posicao: Vector2, tamanho: Vector2 = Vector2.ZERO) -> Control:
	_palco.add_child(no)
	no.position = posicao
	if tamanho != Vector2.ZERO:
		no.size = tamanho
	else:
		no.reset_size()
	return no


func _linha(separacao: int = 8) -> HBoxContainer:
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", separacao)
	return linha


func _coluna(separacao: int = 8) -> VBoxContainer:
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", separacao)
	return coluna


func _recursos(nivel: int, xp: int, para_subir: int, moedas: String, gemas: String) -> HBoxContainer:
	var linha := _linha(14)
	var nivel_e_xp := NivelEXp.new()
	nivel_e_xp.mostrar(nivel, xp, para_subir)
	linha.add_child(nivel_e_xp)
	var caixa_de_moedas := Pecas.contador(_icone("currency_gold", "moeda"), moedas, 173.0)
	caixa_de_moedas.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(caixa_de_moedas)
	var caixa_de_gemas := Pecas.contador(_icone("currency_gem", "gema"), gemas, 133.0)
	caixa_de_gemas.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(caixa_de_gemas)
	return linha


## As ferramentas ficam sobre uma bandeja creme, como na referência.
func _barra(selecionada: String, lado: float, selo: int = 0) -> Control:
	var bandeja := Pecas.painel(MaterialDeUI.bandeja().com_margem(9.0, 9.0))
	var barra := _linha(7)
	bandeja.add_child(barra)
	for item: Array in FERRAMENTAS:
		var botao := BotaoDeFerramenta.new(_icone(String(item[0]), String(item[1])), String(item[2]), lado)
		botao.selecionado = String(item[2]) == selecionada
		barra.add_child(botao)
		if botao.selecionado and selo > 0:
			botao.definir_selo(selo)
	return bandeja


func _centralizar_embaixo(no: Control, margem: float) -> void:
	_palco.add_child(no)
	no.reset_size()
	no.position = Vector2((size.x - no.size.x) * 0.5, size.y - no.size.y - margem)


# --- Página 1: a referência aprovada ---

func _pagina_da_referencia() -> void:
	_por(_recursos(6, 333, 1000, "94.275", "12"), Vector2(28.0, 8.0))

	var largura_do_painel := 380.0
	var x := (size.x - largura_do_painel) * 0.5
	var painel := Pecas.painel(MaterialDeUI.painel().com_margem(22.0, 22.0))
	_por(painel, Vector2(x, 203.0), Vector2(largura_do_painel, 315.0))
	var corpo := _coluna(14)
	painel.add_child(corpo)
	var cards := _linha(11)
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	corpo.add_child(cards)
	cards.add_child(CardDeItem.new(_foto("milho"), "Milho", "5", _icone("currency_gold", "moeda")))
	cards.add_child(CardDeItem.new(_foto("cenoura"), "Cenoura", "25", _icone("currency_gold", "moeda")))
	var comprar := Pecas.botao_de_acao("Comprar", true)
	comprar.custom_minimum_size.x = 303.0
	comprar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	corpo.add_child(comprar)

	var placa := PlacaDeTitulo.new("Feirinha")
	_por(placa, Vector2((size.x - 330.0) * 0.5, 89.0))

	_centralizar_embaixo(_barra("Plantar", Tokens.LADO_DA_FERRAMENTA, 2), 26.0)


# --- Página 2: a HUD completa do jogo ---

func _pilula_clara(icone: Texture2D, texto: String) -> PanelContainer:
	var material := MaterialDeUI.secundario()
	var caixa := Pecas.painel(material.com_margens(8.0, 3.0, 14.0, 4.0))
	var linha := _linha(6)
	caixa.add_child(linha)
	linha.add_child(Pecas.imagem(icone, 24.0))
	linha.add_child(Pecas.rotulo(texto, Tokens.LETRA_LEGENDA, Tokens.TEXTO_NO_CLARO, Tokens.PESO_FORTE))
	return caixa


func _botao_pequeno(icone_antigo: String, lado: float = 46.0) -> Button:
	var botao := Button.new()
	botao.custom_minimum_size = Vector2(lado, lado)
	for estado: String in ["normal", "hover", "pressed"]:
		var material := MaterialDeUI.ferramenta(estado)
		material.raio = 14.0
		botao.add_theme_stylebox_override(estado, material)
	botao.icon = Estilo.icone(icone_antigo)
	botao.expand_icon = true
	botao.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	botao.add_theme_constant_override("icon_max_width", roundi(lado * 0.56))
	Pecas.dar_vida(botao)
	return botao


func _pagina_da_hud_completa() -> void:
	# Alto à esquerda: recursos e, embaixo, conta e salvamento.
	var topo := _coluna(8)
	_por(topo, Vector2(20.0, 8.0))
	topo.add_child(_recursos(8, 1500, 2000, "1.250", "7"))
	var segunda := _linha(8)
	topo.add_child(segunda)
	segunda.add_child(_pilula_clara(Estilo.icone("conta"), "Vitor"))
	segunda.add_child(_pilula_clara(Estilo.icone("nuvem_ok"), "Salvo"))
	topo.reset_size()

	# Alto à direita: roleta, rankings e Season.
	var atalhos := _coluna(8)
	for item: Array in [["hud_wheel", "roleta", "Roleta", 0], ["hud_trophy", "trofeu", "Rankings", 0], ["hud_pass", "passe", "Season", 3]]:
		var botao := BotaoDeFerramenta.new(_icone(String(item[0]), String(item[1])), String(item[2]), 76.0)
		atalhos.add_child(botao)
		botao.definir_selo(int(item[3]))
	_por(atalhos, Vector2(size.x - 76.0 - 16.0, 12.0))

	# Embaixo à esquerda: os lugares (Feirinha, Depósito, Missões, Amigos).
	var lugares := GridContainer.new()
	lugares.columns = 2
	lugares.add_theme_constant_override("h_separation", 8)
	lugares.add_theme_constant_override("v_separation", 8)
	for item: Array in [["hud_market", "loja", "Feirinha", 0], ["hud_barn", "deposito", "38/60", 0], ["hud_missions", "estrela", "Missões", 2], ["hud_friends", "amigos", "Amigos", 1]]:
		var botao := BotaoDeFerramenta.new(_icone(String(item[0]), String(item[1])), String(item[2]), 88.0)
		lugares.add_child(botao)
		botao.definir_selo(int(item[3]))
	_palco.add_child(lugares)
	lugares.reset_size()
	lugares.position = Vector2(16.0, size.y - lugares.size.y - 20.0)

	# Embaixo à direita: câmera e opções, com símbolos vetoriais.
	var camera := GridContainer.new()
	camera.columns = 2
	camera.add_theme_constant_override("h_separation", 6)
	camera.add_theme_constant_override("v_separation", 6)
	for nome: String in ["mais", "menos", "girar_esq", "girar_dir", "centralizar", "camera_livre", "tela_cheia", "foto", "opcoes"]:
		camera.add_child(_botao_pequeno(nome))
	_palco.add_child(camera)
	camera.reset_size()
	camera.position = Vector2(size.x - camera.size.x - 16.0, size.y - camera.size.y - 20.0)

	# Embaixo no meio: semente na mão, dica e a barra.
	var meio := _coluna(10)
	meio.alignment = BoxContainer.ALIGNMENT_END
	var semente := Pecas.painel(MaterialDeUI.card_escolhido(Tokens.CAPSULA).com_margens(8.0, 6.0, 8.0, 7.0))
	semente.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var linha_da_semente := _linha(10)
	semente.add_child(linha_da_semente)
	linha_da_semente.add_child(Pecas.imagem(_foto("milho"), 46.0))
	var textos := _coluna(-4)
	textos.alignment = BoxContainer.ALIGNMENT_CENTER
	textos.add_child(Pecas.rotulo("Plantando", Tokens.LETRA_LEGENDA, Tokens.SUCESSO, Tokens.PESO_FORTE))
	textos.add_child(Pecas.rotulo("Milho", 20))
	linha_da_semente.add_child(textos)
	var contagem := Pecas.painel(MaterialDeUI.pilula(true).com_margem(12.0, 3.0))
	contagem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	contagem.add_child(Pecas.rotulo_no_escuro("7 sementes", Tokens.LETRA_CORPO))
	linha_da_semente.add_child(contagem)
	var largar := BotaoFechar.new(38.0)
	largar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha_da_semente.add_child(largar)
	meio.add_child(semente)
	var dica := Pecas.dica("Toque na terra para plantar milho.")
	dica.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	meio.add_child(dica)
	var barra := _barra("Plantar", 112.0)
	barra.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	meio.add_child(barra)
	_centralizar_embaixo(meio, 20.0)

	# Aviso curto no alto.
	var aviso := Pecas.painel(MaterialDeUI.card(Tokens.CAPSULA).com_margem(24.0, 8.0))
	aviso.add_child(Pecas.rotulo("Comprou 3 sementes de milho.", 20))
	_palco.add_child(aviso)
	aviso.reset_size()
	aviso.position = Vector2((size.x - aviso.size.x) * 0.5, 84.0)


# --- Página 3: a Feirinha completa ---

func _numero(titulo: String, valor: String, figura: Texture2D = null) -> PanelContainer:
	var caixa := Pecas.painel(MaterialDeUI.rebaixo(12.0).com_margem(8.0, 5.0))
	caixa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var linha := _linha(6)
	linha.alignment = BoxContainer.ALIGNMENT_CENTER
	caixa.add_child(linha)
	if figura != null:
		linha.add_child(Pecas.imagem(figura, 32.0))
	var coluna := _coluna(-3)
	linha.add_child(coluna)
	coluna.add_child(Pecas.rotulo(titulo, 12, Tokens.TEXTO_FRACO_NO_CLARO, Tokens.PESO_FORTE))
	coluna.add_child(Pecas.rotulo(valor, 16))
	return caixa


## Arte própria da Feirinha (toldo, tábua, palco, ramos). Sem o arquivo, a
## peça simplesmente não aparece.
func _arte(nome: String) -> Texture2D:
	var caminho := "res://assets/ui/feirinha/%s.png" % nome
	return load(caminho) as Texture2D if ResourceLoader.exists(caminho) else null


func _figura_solta(textura: Texture2D, posicao: Vector2, tamanho: Vector2, espelhada: bool = false) -> TextureRect:
	var figura := Pecas.imagem(textura, 0.0)
	figura.flip_h = espelhada
	_por(figura, posicao, tamanho)
	return figura


## Botão redondo de virar página, com a seta desenhada.
func _seta(para_a_direita: bool) -> Button:
	var botao := Button.new()
	botao.custom_minimum_size = Vector2(44.0, 44.0)
	for estado: String in ["normal", "hover", "pressed"]:
		var material := MaterialDeUI.ferramenta(estado)
		material.raio = Tokens.CAPSULA
		botao.add_theme_stylebox_override(estado, material)
	Pecas.dar_vida(botao)
	var lado := 1.0 if para_a_direita else -1.0
	botao.draw.connect(func() -> void:
		var centro := botao.size * 0.5 + Vector2(lado * 1.5, 0.0)
		var pontos := PackedVector2Array([centro + Vector2(-4.5 * lado, -7.5), centro + Vector2(3.5 * lado, 0.0), centro + Vector2(-4.5 * lado, 7.5)])
		botao.draw_polyline(pontos, Tokens.TEXTO_NO_CLARO, 3.4, true))
	return botao


## Fio dourado com um losango na ponta de dentro, dos dois lados do nome.
func _fio(losango_na_direita: bool) -> Control:
	var fio := Control.new()
	fio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fio.custom_minimum_size.y = 12.0
	fio.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fio.draw.connect(func() -> void:
		var y := fio.size.y * 0.5
		var ponta := fio.size.x - 6.0 if losango_na_direita else 6.0
		var fim := 0.0 if losango_na_direita else fio.size.x
		fio.draw_line(Vector2(ponta, y), Vector2(fim, y), Color(Tokens.OURO, 0.0), 1.5, true)
		var pontos := PackedVector2Array([Vector2(ponta, y), Vector2(fim, y)])
		fio.draw_polyline_colors(pontos, PackedColorArray([Tokens.OURO, Color(Tokens.OURO, 0.0)]), 1.6, true)
		var l := 4.0
		fio.draw_colored_polygon(PackedVector2Array([Vector2(ponta - l, y), Vector2(ponta, y - l), Vector2(ponta + l, y), Vector2(ponta, y + l)]), Tokens.OURO))
	return fio


func _pagina_da_feirinha() -> void:
	_por(_recursos(6, 333, 1000, "1.250", "12"), Vector2(28.0, 6.0))
	var veu := ColorRect.new()
	veu.color = Tokens.VEU
	_por(veu, Vector2.ZERO, size)

	var encaixe: Dictionary = TOLDOS[_toldo - 1]
	var queda := float(encaixe["queda"])
	var largura := 1084.0
	var altura := 520.0 + queda
	var x := (size.x - largura) * 0.5
	var y := 166.0
	# A janela sobe por trás do toldo; a margem de cima cresce com a queda dele.
	var painel := Pecas.painel(MaterialDeUI.painel().com_margens(14.0, 12.0 + queda, 12.0, 14.0))
	_por(painel, Vector2(x, y), Vector2(largura, altura))
	var colunas := _linha(10)
	painel.add_child(colunas)
	var folha := _arte("leaf_single")
	var ramo := _arte("leaf_sprig")

	# Lateral: as categorias, uma embaixo da outra, cada uma com o seu ícone.
	var lateral := _coluna(9)
	lateral.custom_minimum_size.x = 200.0
	colunas.add_child(lateral)
	var respiro := Control.new()
	respiro.custom_minimum_size.y = 6.0
	lateral.add_child(respiro)
	var categorias: Array[Array] = [
		["tool_plant", "Sementes"], ["cat_buildings", "Construções"], ["cat_materials", "Materiais"],
		["cat_decor", "Decoração"], ["cat_expansions", "Expansões"], ["cat_tools", "Ferramentas"],
	]
	for categoria: Array in categorias:
		var figura := Tokens.icone_3d(String(categoria[0]))
		if figura == null:
			figura = _arte(String(categoria[0]))
		var botao := BotaoDeCategoria.new(figura, String(categoria[1]))
		botao.selecionado = String(categoria[1]) == "Sementes"
		lateral.add_child(botao)
	var enfeite_da_lateral := Pecas.imagem(_arte("leaf_flourish"), 0.0)
	enfeite_da_lateral.size_flags_vertical = Control.SIZE_EXPAND_FILL
	enfeite_da_lateral.custom_minimum_size = Vector2(150.0, 30.0)
	lateral.add_child(enfeite_da_lateral)

	# Meio: filtros, grade de cards e paginação, dentro de um quadro próprio.
	var quadro := Pecas.painel(MaterialDeUI.card().com_margens(12.0, 12.0, 12.0, 10.0))
	quadro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	colunas.add_child(quadro)
	var meio := _coluna(8)
	quadro.add_child(meio)
	var filtros := _linha(8)
	meio.add_child(filtros)
	for nome: String in ["Todas", "Frutas", "Hortaliças", "Grãos"]:
		filtros.add_child(Pecas.pilula(nome, nome == "Todas", 34.0))
	var ponta := Pecas.imagem(ramo, 34.0)
	ponta.custom_minimum_size.x = 70.0
	ponta.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	ponta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filtros.add_child(ponta)
	var grade := GridContainer.new()
	grade.columns = 4
	grade.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grade.add_theme_constant_override("h_separation", 8)
	grade.add_theme_constant_override("v_separation", 8)
	meio.add_child(grade)
	var moeda := _icone("currency_gold", "moeda")
	var itens: Array[Array] = [
		["milho", "Milho", "5", ""], ["alface", "Alface", "9", ""], ["rabanete", "Rabanete", "18", ""], ["cenoura", "Cenoura", "36", ""],
		["tomate", "Tomate", "60", ""], ["batata", "Batata", "96", ""], ["morango", "Morango", "152", "Nível 7"], ["trigo", "Trigo", "222", "Nível 9"],
	]
	for item: Array in itens:
		var card := CardDeItem.new(_foto(String(item[0])), String(item[1]), String(item[2]), moeda, String(item[3]), Vector2(113.0, 184.0))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.escolhido = String(item[0]) == "milho"
		grade.add_child(card)
		if card.escolhido and folha != null:
			# A folhinha no canto marca o card escolhido.
			var marca := Pecas.imagem(folha, 34.0)
			card.add_child(marca)
			marca.position = Vector2(-9.0, -11.0)
			marca.size = Vector2(34.0, 34.0)
	var paginas := _linha(18)
	paginas.alignment = BoxContainer.ALIGNMENT_CENTER
	meio.add_child(paginas)
	var ramo_esquerdo := Pecas.imagem(ramo, 44.0)
	ramo_esquerdo.custom_minimum_size.x = 84.0
	ramo_esquerdo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	ramo_esquerdo.flip_h = true
	paginas.add_child(ramo_esquerdo)
	paginas.add_child(_seta(false))
	var pagina := Pecas.rotulo("1 / 2", 20)
	pagina.custom_minimum_size.x = 64.0
	pagina.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	paginas.add_child(pagina)
	paginas.add_child(_seta(true))
	var ramo_direito := Pecas.imagem(ramo, 44.0)
	ramo_direito.custom_minimum_size.x = 84.0
	ramo_direito.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	paginas.add_child(ramo_direito)

	# Detalhe do item escolhido.
	var detalhe := Pecas.painel(MaterialDeUI.card().com_margens(13.0, 13.0, 13.0, 14.0))
	detalhe.custom_minimum_size.x = 358.0
	colunas.add_child(detalhe)
	var coluna := _coluna(7)
	detalhe.add_child(coluna)
	var palco := Control.new()
	palco.custom_minimum_size.y = 184.0
	palco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	coluna.add_child(palco)
	var cenario := _arte("shop_stage_2")
	if cenario != null:
		var fundo := Pecas.imagem(cenario, 0.0)
		fundo.stretch_mode = TextureRect.STRETCH_SCALE
		palco.add_child(fundo)
		fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		var liso := Pecas.painel(MaterialDeUI.rebaixo(16.0, Color("f0dcae")))
		palco.add_child(liso)
		liso.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var produto := Pecas.imagem(_foto("milho"), 0.0)
	palco.add_child(produto)
	produto.anchor_left = 0.24
	produto.anchor_right = 0.76
	produto.anchor_top = 0.03
	produto.anchor_bottom = 0.93
	var categoria_do_item := _linha(5)
	categoria_do_item.alignment = BoxContainer.ALIGNMENT_CENTER
	if folha != null:
		categoria_do_item.add_child(Pecas.imagem(folha, 20.0))
	categoria_do_item.add_child(Pecas.rotulo("Grãos", 15, Tokens.TEXTO_NO_CLARO, Tokens.PESO_FORTE))
	coluna.add_child(categoria_do_item)
	var nome_do_item := _linha(12)
	nome_do_item.add_child(_fio(true))
	nome_do_item.add_child(Pecas.rotulo("Milho", 30))
	nome_do_item.add_child(_fio(false))
	coluna.add_child(nome_do_item)
	var numeros := _linha(6)
	coluna.add_child(numeros)
	numeros.add_child(_numero("Cresce em", "5 min", _arte("stat_sprout")))
	var cesta := _arte("stat_basket")
	numeros.add_child(_numero("Colhe", "9 por tile", cesta if cesta != null else _arte("stat_crate")))
	numeros.add_child(_numero("XP", "+4", _arte("stat_star")))
	var quantidade := _linha(6)
	coluna.add_child(quantidade)
	quantidade.add_child(Pecas.pilula("−", false, 38.0))
	var numero := Pecas.rotulo("3", 24)
	numero.custom_minimum_size.x = 36.0
	numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	quantidade.add_child(numero)
	quantidade.add_child(Pecas.pilula("+", false, 38.0))
	var folga := Control.new()
	folga.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quantidade.add_child(folga)
	# Os atalhos somam à quantidade que já está escolhida (3 e "+5" dá 8).
	for atalho: String in ["+5", "+10", "+100", "Máx"]:
		var soma := Pecas.pilula(atalho, false, 38.0)
		for estado: String in ["normal", "hover", "pressed"]:
			soma.add_theme_stylebox_override(estado, MaterialDeUI.pilula(false, estado).com_margem(11.0, 4.0))
		quantidade.add_child(soma)
	var comprar := Pecas.botao_de_acao("", false)
	comprar.custom_minimum_size.y = 58.0
	var dizeres := _linha(10)
	dizeres.alignment = BoxContainer.ALIGNMENT_CENTER
	dizeres.mouse_filter = Control.MOUSE_FILTER_IGNORE
	comprar.add_child(dizeres)
	dizeres.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dizeres.add_child(Pecas.rotulo_no_escuro("Comprar por 15", 24))
	var moeda_do_botao := Pecas.imagem(moeda, 32.0)
	moeda_do_botao.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dizeres.add_child(moeda_do_botao)
	coluna.add_child(comprar)

	# A janela pode ter crescido com o conteúdo: mede de novo e centraliza, para
	# o toldo cobrir a largura inteira dela.
	largura = maxf(largura, painel.get_combined_minimum_size().x)
	x = (size.x - largura) * 0.5
	painel.position.x = x
	painel.size.x = largura

	# Toldo listrado: cai por cima do alto da janela, que sobe por trás dele.
	var toldo := _arte(String(encaixe["arte"]))
	if toldo == null:
		toldo = _arte("shop_awning_a")
	var pe_do_toldo := y + queda
	var altura_do_toldo := 70.0
	if toldo != null:
		var largura_do_toldo := largura + float(encaixe["sobra"]) * 2.0
		var escala := largura_do_toldo / 1600.0
		var borda := FOLGA_DO_TOLDO * escala
		var tamanho := Vector2(toldo.get_width(), toldo.get_height()) * escala
		altura_do_toldo = tamanho.y - borda * 2.0
		var figura_do_toldo := _figura_solta(toldo, Vector2(x - float(encaixe["sobra"]) - borda, pe_do_toldo + borda - tamanho.y), tamanho)
		figura_do_toldo.stretch_mode = TextureRect.STRETCH_SCALE

	# Placa do título com folhas: um maço de cada lado e uma folha junto ao nome.
	var largura_da_placa := 352.0
	var centro := Vector2(size.x * 0.5, pe_do_toldo - altura_do_toldo * 0.5 - 8.0)
	var maco := _arte("leaf_cluster")
	if maco != null:
		_figura_solta(maco, centro + Vector2(-largura_da_placa * 0.5 - 40.0, -32.0), Vector2(64.0, 64.0))
		_figura_solta(maco, centro + Vector2(largura_da_placa * 0.5 - 24.0, -32.0), Vector2(64.0, 64.0), true)
	var placa := PlacaDeTitulo.new("Feirinha", false, largura_da_placa)
	placa.custom_minimum_size.y = 76.0
	_por(placa, centro - Vector2(largura_da_placa * 0.5, 38.0))
	if folha != null:
		_figura_solta(folha, centro + Vector2(-140.0, -17.0), Vector2(34.0, 34.0))
		_figura_solta(folha, centro + Vector2(106.0, -17.0), Vector2(34.0, 34.0), true)
	var fechar := BotaoFechar.new(48.0)
	_por(fechar, Vector2(x + largura - 58.0, centro.y - 24.0))


# --- Página 4: componentes e estados ---

func _titulo(texto: String) -> Label:
	return Pecas.rotulo(texto, Tokens.LETRA_LEGENDA, Tokens.TEXTO_FRACO_NO_CLARO, Tokens.PESO_FORTE)


## Um botão parado num estado (hover, pressed), para a foto mostrar todos.
func _congelado(botao: Button, estado: String) -> Button:
	if estado == "disabled":
		botao.disabled = true
	else:
		botao.add_theme_stylebox_override("normal", botao.get_theme_stylebox(estado))
	botao.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return botao


func _pagina_dos_componentes() -> void:
	var folha := Pecas.painel(MaterialDeUI.painel().com_margem(24.0, 18.0))
	_por(folha, Vector2(16.0, 12.0), Vector2(size.x - 32.0, size.y - 24.0))
	var colunas := _linha(24)
	folha.add_child(colunas)

	# Coluna 1: cores, letras e superfícies.
	var a := _coluna(8)
	a.custom_minimum_size.x = 340.0
	colunas.add_child(a)
	a.add_child(_titulo("Paleta"))
	var paleta := GridContainer.new()
	paleta.columns = 10
	paleta.add_theme_constant_override("h_separation", 5)
	paleta.add_theme_constant_override("v_separation", 5)
	a.add_child(paleta)
	for cor: Color in [
		Tokens.CREME_TOPO, Tokens.CREME, Tokens.CARD, Tokens.CARD_BASE, Tokens.BRILHO, Tokens.FLORESTA, Tokens.FLORESTA_BASE, Tokens.HUD, Tokens.TEXTO_NO_CLARO, Tokens.TEXTO_FRACO_NO_CLARO,
		Tokens.ACAO_TOPO, Tokens.ACAO_MEIO, Tokens.ACAO_BASE, Tokens.XP, Tokens.OURO_BRILHO, Tokens.OURO, Tokens.OURO_SOMBRA, Tokens.PRECO_TOPO, Tokens.GEMA, Tokens.PERIGO,
	]:
		var amostra := StyleBoxFlat.new()
		amostra.bg_color = cor
		amostra.set_corner_radius_all(8)
		amostra.set_border_width_all(1)
		amostra.border_color = Color(Tokens.SOMBRA, 0.25)
		var quadro := Pecas.painel(amostra)
		quadro.custom_minimum_size = Vector2(33.0, 26.0)
		paleta.add_child(quadro)
	a.add_child(_titulo("Tipografia: Nunito 500, 600, 700 e 800"))
	a.add_child(Pecas.rotulo("Feirinha do Seu João", 30))
	a.add_child(Pecas.rotulo("Plantações e colheita: 1.234.567", 20, Tokens.TEXTO_NO_CLARO, Tokens.PESO_FORTE))
	a.add_child(Pecas.rotulo("Texto de apoio em peso 600, com acentuação.", 16, Tokens.TEXTO_NO_CLARO, Tokens.PESO_SEMI))
	a.add_child(Pecas.rotulo("Legenda 500: não há pêssego, só maçã.", 14, Tokens.TEXTO_FRACO_NO_CLARO, Tokens.PESO_MEDIO))
	a.add_child(_titulo("Superfícies: card, rebaixo, placa e HUD"))
	var superficies := _linha(10)
	a.add_child(superficies)
	var card := Pecas.painel(MaterialDeUI.card().com_margem(14.0, 10.0))
	card.add_child(Pecas.rotulo("Card", 16))
	superficies.add_child(card)
	var fundo := Pecas.painel(MaterialDeUI.rebaixo().com_margem(14.0, 10.0))
	fundo.add_child(Pecas.rotulo("Rebaixo", 16))
	superficies.add_child(fundo)
	var dica := Pecas.dica("Dica")
	superficies.add_child(dica)
	var placa_e_contador := _linha(10)
	a.add_child(placa_e_contador)
	var placa := PlacaDeTitulo.new("Depósito", false, 200.0)
	placa.custom_minimum_size.y = 50.0
	placa_e_contador.add_child(placa)
	var conta_moedas := Pecas.contador(_icone("currency_gold", "moeda"), "1.234.567")
	conta_moedas.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	placa_e_contador.add_child(conta_moedas)
	a.add_child(_titulo("Nível e XP: unidade, K, M e B"))
	var niveis := GridContainer.new()
	niveis.columns = 2
	niveis.add_theme_constant_override("h_separation", 8)
	niveis.add_theme_constant_override("v_separation", 2)
	a.add_child(niveis)
	for par: Array in [[1, 0, 20], [6, 333, 1000], [12, 1500, 2000], [40, 2340000, 5000000], [99, 1250000000, 3000000000]]:
		var nivel := NivelEXp.new(120.0)
		nivel.mostrar(int(par[0]), int(par[1]), int(par[2]))
		niveis.add_child(nivel)
	var dica_do_xp := Pecas.dica("Nível 6\n333 de 1.000 XP\nFaltam 667 XP para o nível 7")
	dica_do_xp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	niveis.add_child(dica_do_xp)

	# Coluna 2: botões e estados.
	var b := _coluna(8)
	b.custom_minimum_size.x = 380.0
	colunas.add_child(b)
	b.add_child(_titulo("Ação principal: normal, hover, apertado e desligado"))
	var acoes := GridContainer.new()
	acoes.columns = 2
	acoes.add_theme_constant_override("h_separation", 12)
	acoes.add_theme_constant_override("v_separation", 12)
	b.add_child(acoes)
	for estado: String in ["normal", "hover", "pressed", "disabled"]:
		acoes.add_child(_congelado(Pecas.botao_de_acao("Comprar"), estado))
	b.add_child(_titulo("Secundário e ação sem volta"))
	var outros := _linha(12)
	b.add_child(outros)
	outros.add_child(Pecas.botao_secundario("Cancelar"))
	outros.add_child(_congelado(Pecas.botao_secundario("Em breve"), "disabled"))
	outros.add_child(Pecas.botao_de_perigo("Excluir"))
	b.add_child(_titulo("Abas e filtros"))
	var pilulas := _linha(8)
	b.add_child(pilulas)
	pilulas.add_child(Pecas.pilula("Sementes", true))
	pilulas.add_child(Pecas.pilula("Construções", false))
	pilulas.add_child(_congelado(Pecas.pilula("Decoração", false), "hover"))
	b.add_child(_titulo("Preço, selo e fechar"))
	var miudos := _linha(14)
	b.add_child(miudos)
	var preco_em_moeda := Pecas.preco("25", _icone("currency_gold", "moeda"))
	preco_em_moeda.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	miudos.add_child(preco_em_moeda)
	var preco_em_gema := Pecas.preco("3", _icone("currency_gem", "gema"))
	preco_em_gema.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	miudos.add_child(preco_em_gema)
	for texto: String in ["2", "12", "99+"]:
		var selo := Pecas.selo(texto)
		selo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		miudos.add_child(selo)
	miudos.add_child(BotaoFechar.new())
	b.add_child(_titulo("Ferramenta: normal, hover, apertada, ativa, selo e desligada"))
	var ferramentas := _linha(10)
	b.add_child(ferramentas)
	var lado := 54.0
	for estado: String in ["normal", "hover", "pressed"]:
		ferramentas.add_child(_congelado(BotaoDeFerramenta.new(_icone("tool_soil", "pa"), "", lado), estado))
	var ativa := BotaoDeFerramenta.new(_icone("tool_plant", "plantar"), "", lado)
	ativa.selecionado = true
	ferramentas.add_child(ativa)
	var com_selo := BotaoDeFerramenta.new(_icone("tool_harvest", "foice"), "", lado)
	ferramentas.add_child(com_selo)
	com_selo.definir_selo(5)
	var desligada := BotaoDeFerramenta.new(_icone("tool_delete", "excluir"), "", lado)
	desligada.disabled = true
	desligada.modulate = Color(1, 1, 1, 0.6)
	ferramentas.add_child(desligada)
	b.add_child(_titulo("Confirmação"))
	var pergunta := Pecas.painel(MaterialDeUI.card().com_margem(18.0, 14.0))
	b.add_child(pergunta)
	var texto_da_pergunta := _coluna(10)
	pergunta.add_child(texto_da_pergunta)
	texto_da_pergunta.add_child(Pecas.rotulo("Excluir este tile?", 20))
	texto_da_pergunta.add_child(Pecas.rotulo("O que está plantado nele se perde.", 15, Tokens.TEXTO_FRACO_NO_CLARO, Tokens.PESO_SEMI))
	var respostas := _linha(10)
	respostas.alignment = BoxContainer.ALIGNMENT_END
	texto_da_pergunta.add_child(respostas)
	respostas.add_child(Pecas.botao_secundario("Cancelar"))
	respostas.add_child(Pecas.botao_de_perigo("Excluir"))

	# Coluna 3: cards.
	var c := _coluna(8)
	colunas.add_child(c)
	c.add_child(_titulo("Card: normal, escolhido e trancado"))
	var cards := _linha(10)
	c.add_child(cards)
	var moeda := _icone("currency_gold", "moeda")
	var lado_do_card := Vector2(118.0, 158.0)
	cards.add_child(CardDeItem.new(_foto("milho"), "Milho", "5", moeda, "", lado_do_card))
	var escolhido := CardDeItem.new(_foto("tomate"), "Tomate", "60", moeda, "", lado_do_card)
	escolhido.escolhido = true
	cards.add_child(escolhido)
	cards.add_child(CardDeItem.new(_foto("morango"), "Morango", "", moeda, "Nível 7", lado_do_card))
	c.add_child(_titulo("Ícones 3D"))
	var icones := GridContainer.new()
	icones.columns = 6
	icones.add_theme_constant_override("h_separation", 6)
	icones.add_theme_constant_override("v_separation", 6)
	c.add_child(icones)
	for nome: String in ["tool_walk", "tool_soil", "tool_plant", "tool_harvest", "tool_move", "tool_delete", "currency_gold", "currency_gem", "hud_barn", "hud_market", "hud_missions", "hud_friends"]:
		var quadro := Pecas.painel(MaterialDeUI.card(12.0).com_margem(4.0, 4.0))
		quadro.add_child(Pecas.imagem(_icone(nome, "semente"), 46.0))
		icones.add_child(quadro)
	c.add_child(_titulo("Culturas: ícones de produto"))
	var plantas := _linha(6)
	c.add_child(plantas)
	for id: String in ["milho", "alface", "cenoura", "tomate", "abobora", "trigo"]:
		var quadro := Pecas.painel(MaterialDeUI.card(12.0).com_margem(4.0, 4.0))
		quadro.add_child(Pecas.imagem(_foto(id), 46.0))
		plantas.add_child(quadro)
