extends Control
## Painel do estábulo. Os valores e as autorizações sempre vêm de Farm.
signal entregar
signal pedir(id: String)
signal comprar(id: String, quantidade: int)
signal soltar(indice: int)
signal sair

const PASTA := "res://assets/ui/colonial/"
const TINTA := Color("502c16")
const PAPEL := Color("fff4d9")
const VERDE := Color("568d31")
const AZUL := Color("158da0")
const OURO := Color("ffce60")
const ICONES := ["tijolo", "cimento", "tabua", "ferradura", "sela"]
var dados := {}
var quadro := Control.new()
var angulo := 0
var cavalos := false
var pagina := 0
var compra := ""
var quantidade := 1
var vertical := false


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(quadro)
	resized.connect(montar)


func definir(info: Dictionary) -> void:
	if dados == info:
		return
	if dados.get("etapa", -1) != info["etapa"] or dados.get("canto") != info["canto"]:
		reiniciar()
	dados = info.duplicate(true)
	montar()


func reiniciar() -> void:
	compra = ""
	angulo = 0
	cavalos = false
	pagina = 0
	dados = {}


func inserir(no: Control, r: Rect2) -> void:
	quadro.add_child(no)
	no.position = r.position
	no.size = r.size
	if not no is Button:
		no.mouse_filter = MOUSE_FILTER_IGNORE


func fundo(r: Rect2, cor: Color, raio := 6) -> void:
	inserir(Estilo.painel(Estilo.caixa(cor, raio)), r)


func texto(t: String, r: Rect2, fonte := 18, cor := TINTA) -> Label:
	var l := Estilo.rotulo(t, fonte, cor, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	inserir(l, r)
	return l


func imagem(tex: Texture2D, r: Rect2, preencher := false) -> void:
	var n := TextureRect.new()
	n.texture = tex
	n.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	n.stretch_mode = TextureRect.STRETCH_SCALE if preencher else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	inserir(n, r)


func botao(t: String, r: Rect2, cor: Color, acao: Callable, ativo := true) -> Button:
	var b := Button.new()
	b.text = t
	b.disabled = not ativo
	b.add_theme_font_override("font", Estilo.fonte_forte())
	b.add_theme_font_size_override("font_size", 17 if r.size.x > 115 else 15)
	for estado in ["normal", "hover", "pressed", "disabled", "focus"]:
		var c := cor
		match estado:
			"hover": c = cor.lightened(0.1)
			"pressed": c = cor.darkened(0.12)
			"disabled": c = Color("d7c7ab")
		b.add_theme_stylebox_override(estado, Estilo.caixa(c, 7, 3, c.darkened(0.32)))
		b.add_theme_color_override("font_" + estado + "_color", TINTA if c.get_luminance() > 0.4 else Color.WHITE)
	b.add_theme_color_override("font_color", TINTA if cor.get_luminance() > 0.4 else Color.WHITE)
	b.pressed.connect(acao)
	inserir(b, r)
	return b


## Desenha os símbolos sem depender dos glifos disponíveis na fonte Web.
func botao_de_navegacao(r: Rect2, direcao: int, acao: Callable) -> void:
	var fechar := direcao == 0
	var b := botao("", r, Color("b64230") if fechar else Color("f0dbab"), acao)
	b.tooltip_text = "Fechar" if fechar else ("Girar à esquerda" if direcao < 0 else "Girar à direita")
	b.draw.connect(func() -> void:
		var centro := b.size * 0.5 - Vector2(0, 1)
		for sinal in [-1, 1]:
			var ponta := Vector2(7, 7 * sinal)
			if fechar:
				b.draw_line(centro - ponta, centro + ponta, Color.WHITE, 3.5, true)
			else:
				b.draw_line(centro + Vector2(4 * direcao, 0), centro + Vector2(-4 * direcao, 8 * sinal), TINTA, 4, true)
	)


func montar() -> void:
	JanelaBase.limpar(quadro)
	if dados.is_empty() or size.x <= 0 or size.y <= 0:
		return
	vertical = size.x < size.y
	var dim := Vector2(440, 772) if vertical else Vector2(900, 526)
	var escala := minf((size.x - 16) / dim.x, (size.y - 16) / dim.y)
	quadro.size = dim
	quadro.scale = Vector2.ONE * escala
	quadro.position = (size - dim * escala) * 0.5
	var w := dim.x
	fundo(Rect2(Vector2.ZERO, dim), TINTA, 12)
	imagem(load(PASTA + "madeira.webp"), Rect2(4, 4, w - 8, dim.y - 8), true)
	fundo(Rect2(14, 101, w - 28, dim.y - 116), PAPEL)
	fundo(Rect2(16, 17, 105, 57), Color("62330cce"))
	texto("Nível %d/5" % (int(dados.etapa) + 1), Rect2(16, 19, 105, 25), 17, PAPEL)
	texto("Cavalos %d/%d" % [dados.animais.size(), dados.vagas], Rect2(16, 44, 105, 24), 14, PAPEL)
	var titulo := texto("Estábulo", Rect2(w/2-97, 6, 194, 72), 35 if vertical else 42, Color("ffe093"))
	titulo.add_theme_constant_override("outline_size", 8)
	titulo.add_theme_color_override("font_outline_color", TINTA)
	fundo(Rect2(w-120, 40, 98, 32), Color("62330cce"))
	imagem(Tokens.icone_3d("currency_gem"), Rect2(w-114, 43, 25, 24))
	texto(JanelaBase.numero(dados.gemas), Rect2(w-89, 42, 64, 28), 16, PAPEL)
	botao_de_navegacao(Rect2(w-44, 0, 42, 38), 0, sair.emit)
	var aba := 128 if vertical else 165
	for i in 3:
		var ativa := i == int(cavalos)
		botao(["Projeto","Cavalos","Estilos"][i], Rect2(w/2+(i-1.5)*aba, 81, aba-5, 40), OURO if ativa else Color("a36732"), mudar_aba.bind(i), i != 2)
	if cavalos:
		listar(w)
		return
	var largura := 368 if vertical else 406
	var x := 36
	var itens: Array = dados.itens
	var total := 0
	var disponivel := 0
	for item: Dictionary in itens:
		total += int(item.entregue)
		disponivel += mini(item.falta, item.tem)
	texto(dados.nome_da_etapa, Rect2(x, 130, largura-76, 31), 22).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	texto("%d/15" % total, Rect2(x+largura-70, 130, 70, 31))
	inserir(JanelaBase.barra(total, 15), Rect2(x, 169, largura, 13))
	var h := 159 if vertical else 245
	imagem(load(PASTA + "%d%d.webp" % [int(dados.etapa)+1,angulo]), Rect2(x+34, 187, largura-68, h))
	botao_de_navegacao(Rect2(x, 164+h/2.0, 42, 44), -1, girar.bind(-1))
	botao_de_navegacao(Rect2(x+largura-42, 164+h/2.0, 42, 44), 1, girar.bind(1))
	texto("Nível %d libera mais 5 vagas" % (int(dados.etapa)+2), Rect2(x, 189+h, largura, 34), 17)
	var y := 387 if vertical else 129
	x = 32 if vertical else 465
	largura = 376 if vertical else 405
	texto("Materiais necessários", Rect2(x, y, largura, 34), 21)
	for i in itens.size():
		var curto := itens.size() > 2
		var altura := 124 if curto else 248
		var coluna := (largura + 10) / 2.0
		cartao(itens[i], Rect2(x + (i%2)*coluna, y+40+floorf(i/2.0)*129, coluna-10, altura), curto)
	var acao := "Entregar %d %s" % [disponivel,"material" if disponivel == 1 else "materiais"]
	botao(acao if disponivel else "Sem materiais no depósito", Rect2(x,y+302,largura,48),VERDE,entregar.emit,disponivel > 0)
	if not compra.is_empty():
		for item: Dictionary in itens:
			if item.id == compra and item.comprar >= quantidade:
				confirmar(item)
				return
		compra = ""


func girar(delta: int) -> void:
	angulo = posmod(angulo + delta, 4)
	montar()


func mudar_aba(i: int) -> void:
	cavalos = i == 1
	montar()


func cartao(item: Dictionary, r: Rect2, curto: bool) -> void:
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	fundo(r, Color("dac398"))
	fundo(r.grow(-2),Color("fffdf3"))
	var i := ICONES.find(item.id)
	if i >= 0:
		var tex := AtlasTexture.new()
		tex.atlas = load(PASTA+"itens.webp")
		tex.region = Rect2((i%3)*256, floorf(i/3.0)*256, 256, 256)
		imagem(tex, Rect2(x+6,y+9,59,59) if curto else Rect2(x+w/2-42,y+30,84,84))
	var margem := 60 if curto else 0
	texto(item.singular,Rect2(x+margem,y+5,w-margem,25),17)
	var linha := y + (28 if curto else 112)
	texto("%d de %d" % [item.entregue,item.precisa],Rect2(x+margem,linha,w-margem,23),17)
	texto("%d no depósito" % item.tem,Rect2(x+margem,linha+22,w-margem,20),14)
	var pedir_r := Rect2(x+8,y+75,w/2-12,40) if curto else Rect2(x+10,y+161,w-20,36)
	var comprar_r := Rect2(x+w/2+4,y+75,w/2-12,40) if curto else Rect2(x+10,y+204,w-20,36)
	if item.comprar <= 0:
		texto("Entregue" if item.falta <= 0 else "Em estoque",Rect2(x,pedir_r.position.y,w,39),16,VERDE)
		return
	var texto_pedir := "Pedir" if curto else "Pedir mais"
	if item.ja_pediu:
		texto_pedir = "Enviado"
	var pedido := botao(texto_pedir,pedir_r,AZUL,pedir.emit.bind(item.id),item.pode_pedir and not item.ja_pediu)
	pedido.tooltip_text = item.como_obter
	var b := botao(("%d" if curto else "Comprar  %d") % item.preco,comprar_r,OURO,abrir_compra.bind(item.id))
	b.icon = Tokens.icone_3d("currency_gem")
	b.add_theme_constant_override("icon_max_width",22)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func abrir_compra(id: String) -> void:
	compra = id
	quantidade = 1
	montar()


func alterar(n: int) -> void:
	quantidade += n
	montar()


func confirmar(item: Dictionary) -> void:
	var veu := ColorRect.new()
	veu.color = Color("241607bd")
	inserir(veu,Rect2(Vector2.ZERO,quadro.size))
	veu.mouse_filter = MOUSE_FILTER_STOP
	var x := quadro.size.x/2-172
	var y := quadro.size.y/2-137
	fundo(Rect2(x,y,344,274),TINTA,14)
	fundo(Rect2(x+4,y+4,336,266),PAPEL,10)
	var custo := quantidade * int(item.preco)
	texto("Comprar " + item.singular.to_lower(),Rect2(x,y+15,344,32),23)
	texto("Faltam comprar %d  •  %d gema/un." % [item.comprar,item.preco],Rect2(x,y+52,344,24),16)
	botao("−",Rect2(x+62,y+88,52,46),AZUL,alterar.bind(-1),quantidade>1)
	texto(str(quantidade),Rect2(x+116,y+88,112,46),24)
	botao("+",Rect2(x+230,y+88,52,46),AZUL,alterar.bind(1),quantidade<item.comprar and custo+int(item.preco)<=dados.gemas)
	var saldo := int(dados.gemas)-custo
	texto("Saldo após a compra: %d gemas" % saldo if saldo>=0 else "Gemas insuficientes",Rect2(x,y+150,344,38),17)
	botao("Cancelar",Rect2(x+17,y+202,108,48),Color("e8cd97"),abrir_compra.bind(""))
	botao("Confirmar • %d %s" % [custo,"gema" if custo==1 else "gemas"],Rect2(x+133,y+202,194,48),OURO,pagar,saldo>=0 and item.pode_unitario)


func pagar() -> void:
	var id := compra
	compra = ""
	montar()
	if not id.is_empty():
		comprar.emit(id, quantidade)


func listar(w: float) -> void:
	var animais: Array = dados.animais
	pagina = clampi(pagina,0,maxi(0,ceili(animais.size()/4.0)-1))
	texto("Escovação disponível após a obra",Rect2(16,136,w-32,40),17)
	if animais.is_empty():
		texto("Nenhum cavalo guardado",Rect2(16,222,w-32,40))
	for i in range(pagina*4,mini(animais.size(),pagina*4+4)):
		var y := 181+(i%4)*57
		texto(animais[i],Rect2(26,y,w-170,46))
		botao("Soltar",Rect2(w-140,y,105,44),AZUL,soltar.emit.bind(i))
	if animais.size()>4:
		botao("Anterior",Rect2(38,425,128,43),AZUL,virar.bind(-1),pagina>0)
		botao("Próxima",Rect2(w-166,425,128,43),AZUL,virar.bind(1),pagina*4+4<animais.size())


func virar(delta: int) -> void:
	pagina += delta
	montar()
