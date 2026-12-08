class_name MaterialDeUI
extends StyleBox
## Superfície opaca do tema Modern Organic: degradê vertical suave, aro (claro
## ou metálico), linha de brilho em cima e sombra quente embaixo. É um StyleBox,
## então serve em qualquer Button, PanelContainer ou ProgressBar, e o custo é
## só do componente: nada de ler a tela, desfoque de fundo ou shader.
##
## Cada camada é um StyleBoxFlat (que dá a borda suavizada) com uma malha de
## degradê por cima, meio pixel para dentro.

## Raio dos cantos. Negativo (Tokens.CAPSULA) vira metade da altura.
var raio := 20.0
## Degradê do miolo, de cima para baixo.
var cores: Array[Color] = [Color.WHITE]
var paradas: Array[float] = [0.0]
## Aro: largura e degradê. Largura zero não desenha aro.
var aro := 0.0
var cores_do_aro: Array[Color] = []
var paradas_do_aro: Array[float] = []
## Linha escura fina entre o aro e o miolo (o chanfro do metal).
var chanfro := Color(0, 0, 0, 0)
## Linha de luz no alto do miolo.
var brilho := Color(0, 0, 0, 0)
## Sombra: deslocamento para baixo, espalhamento e opacidade.
var sombra_y := 0.0
var sombra_tamanho := 0.0
var sombra_alfa := 0.0
## Halo em volta (só a ferramenta selecionada usa).
var halo := Color(0, 0, 0, 0)
var halo_tamanho := 0.0
## Luz do aro que vaza para dentro do miolo, em pixels (o aro aceso da seleção).
var luz_de_dentro := Color(0, 0, 0, 0)
var luz_de_dentro_tamanho := 0.0
## Dois reflexos quase brancos no aro: no alto e embaixo, ao centro.
var reflexos := false

var _plano := StyleBoxFlat.new()
var _anel := StyleBoxFlat.new()


func _init() -> void:
	_plano.anti_aliasing = true
	_plano.anti_aliasing_size = 1.0
	_anel.draw_center = false
	_anel.anti_aliasing = true
	_anel.anti_aliasing_size = 1.0


func com_margem(horizontal: float, vertical: float) -> MaterialDeUI:
	content_margin_left = horizontal
	content_margin_right = horizontal
	content_margin_top = vertical
	content_margin_bottom = vertical
	return self


func com_margens(esquerda: float, cima: float, direita: float, baixo: float) -> MaterialDeUI:
	content_margin_left = esquerda
	content_margin_top = cima
	content_margin_right = direita
	content_margin_bottom = baixo
	return self


func _draw(item: RID, area: Rect2) -> void:
	if area.size.x <= 0.0 or area.size.y <= 0.0:
		return
	var r := _raio_para(area)
	if halo.a > 0.0 and halo_tamanho > 0.0:
		# Duas camadas: um clarão largo e fraco e outro curto e forte, junto ao aro.
		_plano_com(Color(halo, 0.0), r, Color(halo, halo.a * 0.55), halo_tamanho, 0.0).draw(item, area)
		_plano_com(Color(halo, 0.0), r, halo, halo_tamanho * 0.45, 0.0).draw(item, area)
	var cor_de_fora := _meio(cores_do_aro) if aro > 0.0 else _meio(cores)
	var cor_da_sombra := Color(Tokens.SOMBRA, sombra_alfa)
	_plano_com(cor_de_fora, r, cor_da_sombra, sombra_tamanho, sombra_y).draw(item, area)
	if aro > 0.0:
		_degrade(item, area.grow(-0.5), r - 0.5, cores_do_aro, paradas_do_aro)
		var dentro := area.grow(-aro)
		var raio_de_dentro := maxf(0.0, r - aro)
		if chanfro.a > 0.0:
			_plano_com(chanfro, raio_de_dentro + 1.0, Color(0, 0, 0, 0), 0.0, 0.0).draw(item, dentro.grow(1.0))
		_plano_com(_meio(cores), raio_de_dentro, Color(0, 0, 0, 0), 0.0, 0.0).draw(item, dentro)
		_degrade(item, dentro.grow(-0.5), raio_de_dentro - 0.5, cores, paradas)
		_luz(item, dentro, raio_de_dentro)
		if luz_de_dentro.a > 0.0 and luz_de_dentro_tamanho > 0.0:
			var passos := ceili(luz_de_dentro_tamanho)
			for i in passos:
				var forca := 1.0 - float(i) / float(passos)
				_anel.border_color = Color(luz_de_dentro, luz_de_dentro.a * forca * forca)
				_anel.set_border_width_all(2)
				_anel.set_corner_radius_all(roundi(maxf(0.0, raio_de_dentro - float(i))))
				_anel.corner_detail = 12
				_anel.draw(item, dentro.grow(-float(i)))
		if reflexos:
			_reflexo(item, area, r, true)
			_reflexo(item, area, r, false)
	else:
		_degrade(item, area.grow(-0.5), r - 0.5, cores, paradas)
		_luz(item, area, r)


func _get_draw_rect(area: Rect2) -> Rect2:
	var folga := maxf(sombra_tamanho + sombra_y, halo_tamanho)
	return area.grow(folga)


func _raio_para(area: Rect2) -> float:
	var limite := minf(area.size.x, area.size.y) * 0.5
	return limite if raio < 0.0 else minf(raio, limite)


func _plano_com(cor: Color, r: float, cor_da_sombra: Color, tamanho: float, desloca: float) -> StyleBoxFlat:
	_plano.bg_color = cor
	_plano.set_corner_radius_all(roundi(r))
	_plano.corner_detail = 12
	_plano.shadow_color = cor_da_sombra
	_plano.shadow_size = roundi(tamanho)
	_plano.shadow_offset = Vector2(0.0, desloca)
	return _plano


static func _meio(lista: Array[Color]) -> Color:
	if lista.is_empty():
		return Color.WHITE
	@warning_ignore("integer_division")
	return lista[lista.size() / 2]


static func _cor_em(lista: Array[Color], pontos: Array[float], t: float) -> Color:
	if lista.size() == 1 or t <= pontos[0]:
		return lista[0]
	for i in range(1, lista.size()):
		if t <= pontos[i]:
			var trecho := maxf(0.0001, pontos[i] - pontos[i - 1])
			return lista[i - 1].lerp(lista[i], (t - pontos[i - 1]) / trecho)
	return lista[lista.size() - 1]


## Quanto a borda entra, na altura `y` a partir do alto, num canto de raio `r`.
static func _recuo(y: float, altura: float, r: float) -> float:
	var d := minf(y, altura - y)
	if d >= r or r <= 0.0:
		return 0.0
	var falta := r - d
	return r - sqrt(maxf(0.0, r * r - falta * falta))


## Malha em faixas horizontais: o degradê sai exato e os cantos, redondos.
func _degrade(item: RID, area: Rect2, r: float, lista: Array[Color], pontos: Array[float]) -> void:
	if lista.size() < 2 or area.size.x <= 0.0 or area.size.y <= 0.0:
		return
	r = clampf(r, 0.0, minf(area.size.x, area.size.y) * 0.5)
	var alturas: Array[float] = [0.0, area.size.y]
	var passos := 10
	for i in range(1, passos + 1):
		var d := r * (1.0 - cos(PI * 0.5 * float(i) / float(passos)))
		alturas.append(d)
		alturas.append(area.size.y - d)
	for ponto in pontos:
		alturas.append(ponto * area.size.y)
	alturas.sort()
	var vertices := PackedVector2Array()
	var tons := PackedColorArray()
	var indices := PackedInt32Array()
	var anterior := -1.0
	for y in alturas:
		if y - anterior < 0.01:
			continue
		anterior = y
		var recuo := _recuo(y, area.size.y, r)
		var cor := _cor_em(lista, pontos, y / area.size.y)
		vertices.append(area.position + Vector2(recuo, y))
		vertices.append(area.position + Vector2(area.size.x - recuo, y))
		tons.append(cor)
		tons.append(cor)
	@warning_ignore("integer_division")
	var linhas := vertices.size() / 2
	for i in linhas - 1:
		var a := i * 2
		indices.append_array([a, a + 1, a + 3, a, a + 3, a + 2])
	if indices.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(item, indices, vertices, tons)


## Reflexo quase branco no meio do aro, em cima ou embaixo, que some para os lados.
func _reflexo(item: RID, area: Rect2, r: float, em_cima: bool) -> void:
	var y := area.position.y + aro * 0.5 if em_cima else area.end.y - aro * 0.5
	var meio := area.position.x + area.size.x * 0.5
	var alcance := maxf(4.0, area.size.x * 0.5 - r)
	var pontos := PackedVector2Array()
	var tons := PackedColorArray()
	for i in range(-6, 7):
		var t := float(i) / 6.0
		pontos.append(Vector2(meio + t * alcance, y))
		tons.append(Color(1.0, 0.99, 0.9, (0.95 if em_cima else 0.8) * (1.0 - t * t)))
	RenderingServer.canvas_item_add_polyline(item, pontos, tons, maxf(1.5, aro * 0.7), true)


## Fio de luz no alto do miolo, que some para os lados.
func _luz(item: RID, area: Rect2, r: float) -> void:
	if brilho.a <= 0.0 or area.size.x < 8.0:
		return
	var dentro := area.grow(-1.25)
	var raio_da_luz := clampf(r - 1.25, 0.0, minf(dentro.size.x, dentro.size.y) * 0.5)
	var pontos := PackedVector2Array()
	var tons := PackedColorArray()
	var passos := 8
	# Canto de cima à esquerda, de 200 a 270 graus.
	for i in range(passos + 1):
		var angulo := deg_to_rad(lerpf(205.0, 270.0, float(i) / float(passos)))
		pontos.append(dentro.position + Vector2(raio_da_luz, raio_da_luz) + Vector2(cos(angulo), sin(angulo)) * raio_da_luz)
		tons.append(Color(brilho, brilho.a * float(i) / float(passos)))
	for i in range(passos + 1):
		var angulo := deg_to_rad(lerpf(270.0, 335.0, float(i) / float(passos)))
		pontos.append(dentro.position + Vector2(dentro.size.x - raio_da_luz, raio_da_luz) + Vector2(cos(angulo), sin(angulo)) * raio_da_luz)
		tons.append(Color(brilho, brilho.a * (1.0 - float(i) / float(passos))))
	RenderingServer.canvas_item_add_polyline(item, pontos, tons, 1.5, true)


# --- Os materiais da direção de arte ---

static func _novo(r: float, lista: Array[Color], pontos: Array[float]) -> MaterialDeUI:
	var material := MaterialDeUI.new()
	material.raio = r
	material.cores = lista
	material.paradas = pontos
	return material


func _com_aro_claro(largura: float = 1.5) -> MaterialDeUI:
	aro = largura
	cores_do_aro = [Tokens.BRILHO, Color("f3e0c0")]
	paradas_do_aro = [0.0, 1.0]
	return self


func _com_aro_de_ouro(largura: float, brilhante: bool = false) -> MaterialDeUI:
	aro = largura
	cores_do_aro = Tokens.OURO_CORES.duplicate()
	paradas_do_aro = Tokens.OURO_PARADAS.duplicate()
	if brilhante:
		cores_do_aro = [Color("fff6d2"), Tokens.OURO_BRILHO, Color("f0c869"), Tokens.OURO, Color("ffe5a0")]
	chanfro = Color(Tokens.OURO_SOMBRA.darkened(0.25), 0.9)
	return self


func _com_sombra(desloca: float, tamanho: float, alfa: float) -> MaterialDeUI:
	sombra_y = desloca
	sombra_tamanho = tamanho
	sombra_alfa = alfa
	return self


## Soft Matte Cream: o painel das janelas.
static func painel() -> MaterialDeUI:
	var material := _novo(Tokens.RAIO_PAINEL, [Tokens.CREME_TOPO, Tokens.CREME_BASE], [0.0, 1.0])
	material.brilho = Color(Tokens.BRILHO, 0.55)
	return material._com_aro_claro(2.0)._com_sombra(5.0, 15.0, 0.22)


## Card de item: creme mais claro que o painel.
static func card(r: float = Tokens.RAIO_CARD) -> MaterialDeUI:
	var material := _novo(r, [Tokens.CARD_TOPO, Tokens.CARD_BASE], [0.0, 1.0])
	material.brilho = Color(Color.WHITE, 0.5)
	return material._com_aro_claro(1.5)._com_sombra(2.5, 6.0, 0.22)


## Card escolhido: mesma altura, aro verde-floresta com um clarão dourado em volta.
static func card_escolhido(r: float = Tokens.RAIO_CARD) -> MaterialDeUI:
	var material := card(r)
	material.cores = [Color("fbeed6"), Color("f1dfc0")]
	material.aro = 3.0
	material.cores_do_aro = [Color("3f7a4c"), Tokens.FLORESTA]
	material.paradas_do_aro = [0.0, 1.0]
	material.halo = Color(1.0, 0.8, 0.25, 0.85)
	material.halo_tamanho = 7.0
	return material


## Chip elevado dentro de um card (os números do item na Feirinha): um tom
## mais claro que o card, com brilho em cima e sombra curta embaixo.
static func chip(r: float = 14.0) -> MaterialDeUI:
	var material := _novo(r, [Tokens.CARD_TOPO.lightened(0.45), Tokens.CARD_TOPO.lerp(Tokens.CARD_BASE, 0.6)], [0.0, 1.0])
	material.brilho = Color(Color.WHITE, 0.75)
	return material._com_aro_claro(1.5)._com_sombra(3.0, 6.0, 0.3)


## Miolo rebaixado dentro de um card ou painel (palco, trilho, campo).
static func rebaixo(r: float = 14.0, cor: Color = Color("dcc09a")) -> MaterialDeUI:
	var material := _novo(r, [cor.darkened(0.05), cor], [0.0, 0.35])
	material.aro = 1.0
	material.cores_do_aro = [Color(Tokens.CREME_SOMBRA, 1.0), Tokens.BRILHO]
	material.paradas_do_aro = [0.0, 1.0]
	return material


## Botão neutro da barra de ferramentas.
static func ferramenta(estado: String = "normal") -> MaterialDeUI:
	var topo := Tokens.CARD_TOPO
	var base := Tokens.CARD_BASE
	match estado:
		"hover":
			topo = Color("f9e8cc")
			base = Color("eedabb")
		"pressed":
			topo = Tokens.CARD_BASE
			base = Color("e2c9a6")
		"disabled":
			topo = Color("e6dccb")
			base = Color("dcd1bf")
	var material := _novo(Tokens.RAIO_FERRAMENTA, [topo, base], [0.0, 1.0])
	material.brilho = Color(Color.WHITE, 0.55 if estado != "disabled" else 0.2)
	material._com_aro_claro(1.5)
	if estado == "pressed":
		return material._com_sombra(1.5, 4.0, 0.2)
	if estado == "disabled":
		return material._com_sombra(2.0, 5.0, 0.12)
	return material._com_sombra(4.0, 8.0, 0.24 if estado == "hover" else 0.22)


## Bandeja creme, um tom abaixo dos botões, onde a barra de ferramentas assenta.
static func bandeja() -> MaterialDeUI:
	var material := _novo(Tokens.RAIO_FERRAMENTA + 8.0, [Color("e6d3b3"), Color("dcc7a4")], [0.0, 1.0])
	material.aro = 1.5
	material.cores_do_aro = [Color("f3e4c8"), Color("cdb690")]
	material.paradas_do_aro = [0.0, 1.0]
	return material._com_sombra(5.0, 12.0, 0.28)


## Selected Tool: verde-floresta com o aro dourado aceso da referência: fio
## amarelo-ouro fino, reflexos claros em cima e embaixo e um clarão curto que
## vaza para fora e para dentro. Sem verde brilhando e sem bloom na tela.
static func ferramenta_selecionada(estado: String = "normal") -> MaterialDeUI:
	var topo := Color("3d6a48") if estado != "pressed" else Color("345a3d")
	var material := _novo(Tokens.RAIO_FERRAMENTA, [topo, Color("2f5a3c"), Color("264a33")], [0.0, 0.5, 1.0])
	material.aro = 4.0
	material.cores_do_aro = [Color("fff3a8"), Color("ffd94a"), Color("f6bc2c"), Color("ffcf3f"), Color("ffe98a")]
	material.paradas_do_aro = [0.0, 0.2, 0.55, 0.85, 1.0]
	material.reflexos = true
	material.luz_de_dentro = Color(1.0, 0.86, 0.35, 0.42)
	material.luz_de_dentro_tamanho = 8.0
	material.halo = Color(1.0, 0.86, 0.3, 0.9)
	material.halo_tamanho = 13.0
	return material._com_sombra(4.0, 8.0, 0.26)


## Forest Satin: a placa do título, com o aro metálico mais elaborado.
static func placa() -> MaterialDeUI:
	var material := _novo(Tokens.CAPSULA, [Tokens.FLORESTA_TOPO, Tokens.FLORESTA, Tokens.FLORESTA_BASE], [0.0, 0.5, 1.0])
	material.brilho = Color(Tokens.TEXTO_NO_ESCURO, 0.22)
	return material._com_aro_de_ouro(4.5)._com_sombra(3.5, 7.0, 0.27)


## Cápsula escura dos contadores do alto.
static func capsula_do_hud() -> MaterialDeUI:
	var material := _novo(Tokens.CAPSULA, [Tokens.HUD_TOPO, Tokens.HUD_BASE], [0.0, 1.0])
	material.brilho = Color(Tokens.TEXTO_NO_ESCURO, 0.16)
	return material._com_aro_de_ouro(2.0)._com_sombra(2.0, 5.0, 0.2)


## Primary Green: o CTA em cápsula com aro de ouro.
static func acao(estado: String = "normal") -> MaterialDeUI:
	var lista: Array[Color] = [Tokens.ACAO_TOPO, Tokens.ACAO_MEIO, Tokens.ACAO_BASE]
	match estado:
		"hover":
			lista = [Color("63a34a"), Color("38763a"), Color("275030")]
		"pressed":
			lista = [Color("3f7a35"), Color("2b5d2c"), Color("1f4124")]
		"disabled":
			lista = [Color("9fa58f"), Color("8b917d"), Color("7b816f")]
	var material := _novo(Tokens.CAPSULA, lista, [0.0, 0.5, 1.0])
	material.brilho = Color(Color.WHITE, 0.4 if estado != "disabled" else 0.15)
	if estado == "disabled":
		material.aro = 3.0
		material.cores_do_aro = [Color("d9d2bd"), Color("b5ad97")]
		material.paradas_do_aro = [0.0, 1.0]
		return material._com_sombra(2.0, 5.0, 0.12)
	material._com_aro_de_ouro(4.0)
	if estado == "pressed":
		return material._com_sombra(1.5, 4.0, 0.24)
	return material._com_sombra(4.0, 9.0, 0.28)


## Botão secundário: creme, para "Cancelar", "Voltar" e afins.
static func secundario(estado: String = "normal") -> MaterialDeUI:
	var material := ferramenta(estado)
	material.raio = Tokens.CAPSULA
	return material


## Ação sem volta: vermelho escuro, texto claro.
static func perigo(estado: String = "normal") -> MaterialDeUI:
	var lista: Array[Color] = [Color("d9453d"), Color("b92b27"), Tokens.PERIGO_ESCURO]
	if estado == "hover":
		lista = [Color("e2544b"), Color("c4322d"), Color("b02722")]
	elif estado == "pressed":
		lista = [Color("b8302b"), Color("9c2420"), Color("8a1d1a")]
	var material := _novo(Tokens.CAPSULA, lista, [0.0, 0.5, 1.0])
	material.brilho = Color(Color.WHITE, 0.35)
	material.aro = 2.0
	material.cores_do_aro = [Color("f6b0a4"), Color("8a1d1a")]
	material.paradas_do_aro = [0.0, 1.0]
	return material._com_sombra(1.5 if estado == "pressed" else 4.0, 8.0, 0.26)


## Price Pill: ouro acetinado, sem cara de segundo botão.
static func preco() -> MaterialDeUI:
	var material := _novo(Tokens.CAPSULA, [Tokens.PRECO_TOPO, Tokens.PRECO_BASE], [0.0, 1.0])
	material.brilho = Color(Color.WHITE, 0.55)
	material.aro = 1.0
	material.cores_do_aro = [Color("fde3a4"), Color("d9a23f")]
	material.paradas_do_aro = [0.0, 1.0]
	return material._com_sombra(2.0, 4.0, 0.18)


## Selo de notificação: vermelho com fio claro.
static func selo() -> MaterialDeUI:
	var material := _novo(Tokens.CAPSULA, [Color("f2554c"), Tokens.PERIGO], [0.0, 1.0])
	material.aro = 2.0
	material.cores_do_aro = [Color("fff6e7"), Color("f3dfc2")]
	material.paradas_do_aro = [0.0, 1.0]
	return material._com_sombra(1.5, 3.0, 0.3)


## Trilho rebaixado e preenchimento da barra de XP.
static func trilho_de_xp() -> MaterialDeUI:
	var material := _novo(Tokens.CAPSULA, [Tokens.XP_TRILHO.darkened(0.25), Tokens.XP_TRILHO], [0.0, 0.5])
	return material


static func preenchimento_de_xp() -> MaterialDeUI:
	var material := _novo(Tokens.CAPSULA, [Color("a3e653"), Tokens.XP, Color("6fbf22")], [0.0, 0.45, 1.0])
	material.brilho = Color(Color.WHITE, 0.45)
	return material


## Aba ou filtro em pílula: verde quando ligada, creme claro quando não.
static func pilula(ligada: bool, estado: String = "normal") -> MaterialDeUI:
	if ligada:
		var verde := _novo(Tokens.CAPSULA, [Tokens.FLORESTA_TOPO, Tokens.FLORESTA_BASE], [0.0, 1.0])
		verde.brilho = Color(Tokens.TEXTO_NO_ESCURO, 0.2)
		verde.aro = 2.5
		verde.cores_do_aro = [Color("ffe9a0"), Color("f2c046"), Color("c9952a"), Color("f2c046")]
		verde.paradas_do_aro = [0.0, 0.3, 0.75, 1.0]
		return verde._com_sombra(2.0, 4.0, 0.24)
	var clara := ferramenta(estado)
	clara.raio = Tokens.CAPSULA
	return clara._com_sombra(1.5, 3.0, 0.16)


## Dica ou aviso curto: verde escuro opaco, fio discreto.
static func dica() -> MaterialDeUI:
	var material := _novo(16.0, [Tokens.FLORESTA_TOPO, Tokens.FLORESTA_BASE], [0.0, 1.0])
	material.aro = 1.0
	material.cores_do_aro = [Color("5d7357"), Color("1c3021")]
	material.paradas_do_aro = [0.0, 1.0]
	return material._com_sombra(3.0, 7.0, 0.24)
