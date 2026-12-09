class_name JanelaRoleta
extends JanelaBase
## As duas roletas. Embaixo da roda ficam dois botões lado a lado (Vitor,
## 2026-12-09, design A em hud-nova/roleta/botoes-v3): o de anúncio mostra
## quando volta ("Em 56 s") e, apagado, explica num balão ao toque; o de
## Gemas mostra só a Gema e o preço. No de anúncio o jogador vê um anúncio e
## ganha na hora um prêmio pequeno. Na de Gemas ele
## paga em Gemas, cada giro do dia mais caro que o anterior, por prêmios
## maiores. Cada uma dá um giro grátis por dia. Quem sorteia, cobra e limita é
## o servidor.
##
## Visual (Vitor, 2026-12-08, hud-nova/roleta/ROLETA_REFERENCIA.png): toldo e
## placa da Feirinha no alto; à esquerda a roda dourada com lâmpadas num
## cavalete, os contadores e o botão; à direita o "Painel de recompensas" com o
## histórico recente e a chance de cada prêmio. As fatias são desenhadas aqui
## (qualquer número de prêmios); aro, cavalete, ponteiro e miolo são artes em
## assets/ui/roleta. Moeda, Gema e XP usam os mesmos ícones das outras telas.
##
## O anúncio só começa pelo botão desta janela. Nada aqui abre sozinho.

signal pediu_giro
## O jogador aceitou o preço que o botão mostrava (0 no giro grátis).
signal pediu_giro_de_gemas(custo: int)

const ANUNCIO := "anuncio"
const GEMAS := "gemas"

const CORES: Array[Color] = [
	Color("f5c13d"), Color("4fa83d"), Color("f4e7c9"), Color("f08a3a"),
	Color("62bfe3"), Color("f2b632"), Color("3f9a3a"), Color("d9503f"),
]
const VOLTAS := 5.0
## Prêmio com chance até aqui (em %) ganha brilho na roda e na lista.
const CHANCE_RARA := 6.0
## Linhas do histórico no painel; o resto fica na janela "Ver mais".
const HISTORICO_MAXIMO := 5
## Quantos prêmios a janela "Ver mais" guarda, do mais novo para trás.
const HISTORICO_COMPLETO := 100
## Opções de prêmios por página na janela "Ver mais".
const POR_PAGINA: Array[int] = [10, 20, 25]

const LARGURA := 1000.0
const ALTURA := 524.0
const ARTES := "res://assets/ui/roleta/%s.png"
const ARTES_DA_FEIRINHA := "res://assets/ui/feirinha/%s.png"
const PANO_DO_TOLDO := 1600.0
const FOLGA_DO_TOLDO := 28.0
const SOBRA_DO_TOLDO := 12.0
const QUEDA_DO_TOLDO := 10.0
const LARGURA_DA_PLACA := 400.0
## Geometria da arte do aro (1024 px): centro e raio de dentro, onde as
## fatias terminam. Aro fino (metade da largura, Vitor 2026-12-09, Codex).
const CENTRO_DO_ARO := Vector2(512.0, 512.0) / 1024.0
const RAIO_DE_DENTRO := 383.0 / 1024.0
const RAIO_DE_FORA := 431.0 / 1024.0

## {"estado": "ok" | "carregando" | "sem_conexao", "premios": [{id, nome,
## itens, chance_pct}], "restantes", "por_dia", "falta_s" (para o próximo
## giro), "pendente" (bool), "simulado" (bool), "indisponivel" (bool),
## "gratis_restantes", "por_hora", "restantes_na_hora", "saldo_de_gemas",
## "gemas": {"ligada", "premios", "gratis_restantes", "custo",
## "proximos_custos"}}.
var _dados: Dictionary = {"estado": "carregando"}
var _aba := ANUNCIO
var _ocupada := false
var _angulo := 0.0
var _resultado := ""
## [{"itens": {...}, "em": segundos unix}], do mais novo para o mais velho.
var _historico: Array = []
var _agora := 0.0
var _por_pagina := 10
var _pagina := 0

var _rotulo_da_escada: Label
var _roda: Control
var _legenda: VBoxContainer
var _lista_do_historico: VBoxContainer
var _rotulo_dos_giros: Label
var _rotulo_da_hora: Label
var _separador_da_hora: Control
var _icone_da_hora: TextureRect
var _icone_dos_giros: TextureRect
## Botões de girar: anúncio e Gemas. `_botao` aponta para o da roleta que
## está na roda.
var _botao_do_anuncio: Button
var _botao_de_gemas: Button
var _botao: Button
## O que cada botão quer dizer por extenso (vai no balão e nos testes).
var _dica_do_anuncio := ""
var _dica_de_gemas := ""
var _balao: PanelContainer
var _faixa_dos_contadores: Control
var _texto_do_balao: Label
var _tempo_do_balao: SceneTreeTimer
var _ver_mais: Button
var _janela_do_historico: Control
var _lista_completa: VBoxContainer
var _rotulo_da_pagina: Label
var _anterior: Button
var _proxima: Button
var _botoes_por_pagina: HBoxContainer
var _anuncio: Control
var _barra_do_anuncio: ProgressBar
var _rotulo_do_anuncio: Label
var _anuncio_rodando := false
var _texturas: Dictionary = {}


func _init() -> void:
	super._init("roleta", Textos.t("roleta.titulo"), 0.0, 0.0)
	# O painel creme da JanelaBase dá lugar à moldura com toldo da Feirinha.
	var antigo := get_child(1)
	remove_child(antigo)
	antigo.queue_free()
	_montar_moldura()
	_montar_janela_do_historico()
	_montar_anuncio()
	_atualizar()


# --- O que a cena manda ---

func definir(dados: Dictionary) -> void:
	_dados = dados
	_atualizar()


## Últimos prêmios de roleta: [{"itens": {...}, "em": segundos}], qualquer
## ordem. `agora` é o relógio do jogo, para o "Há 2 min".
func definir_historico(historico: Array, agora: float) -> void:
	var lista := historico.duplicate()
	lista.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("em", 0.0)) > float(b.get("em", 0.0)))
	_historico = lista.slice(0, HISTORICO_COMPLETO)
	_agora = agora
	_montar_historico()
	if historico_completo_aberto():
		_montar_pagina()


func definir_ocupada(ocupada: bool) -> void:
	_ocupada = ocupada
	_atualizar()


func mostrar_resultado(texto: String) -> void:
	_resultado = texto
	_atualizar()


## Troca de roleta. Não troca no meio de um giro.
func mostrar_aba(qual: String) -> void:
	if _ocupada or qual == _aba or (qual == GEMAS and not _tem_roleta_de_gemas()):
		return
	_aba = qual
	_resultado = ""
	_angulo = 0.0
	_atualizar()


func aba_atual() -> String:
	return _aba


## Mesmo efeito de tocar no botão da roleta que está na roda.
func girar() -> void:
	if _botao.disabled:
		return
	_esconder_balao()
	_resultado = ""
	if _aba == GEMAS:
		pediu_giro_de_gemas.emit(int(_roleta_de_gemas().get("custo", 0)))
	else:
		pediu_giro.emit()


## Os contadores, como aparecem na faixa escura (giros do dia e da hora).
func texto_dos_giros() -> String:
	if _rotulo_da_hora.visible:
		return _rotulo_dos_giros.text + "\n" + _rotulo_da_hora.text
	return _rotulo_dos_giros.text


func texto_da_escada() -> String:
	return _rotulo_da_escada.text


func pode_girar() -> bool:
	return not _botao.disabled


func texto_do_botao() -> String:
	return _dica_de_gemas if _botao == _botao_de_gemas else _dica_do_anuncio


## O que está escrito em cada botão (curto).
func rotulo_do_anuncio() -> String:
	return _botao_do_anuncio.text


func rotulo_de_gemas() -> String:
	return _botao_de_gemas.text


func botao_de_gemas_visivel() -> bool:
	return _botao_de_gemas.visible


## Mesmo efeito de tocar no botão de anúncio: troca a roda para a roleta de
## anúncio e gira; apagado, explica no balão quando volta.
func tocar_no_anuncio() -> void:
	if _ocupada:
		return
	if _aba != ANUNCIO:
		mostrar_aba(ANUNCIO)
	if _botao_do_anuncio.disabled:
		_mostrar_balao(_dica_do_anuncio, _botao_do_anuncio)
		return
	girar()


## Mesmo efeito de tocar no botão de Gemas. Se a roda está na roleta de
## anúncio, o primeiro toque só troca a roda (o jogador vê os prêmios antes
## de gastar Gemas); o segundo gira.
func tocar_em_gemas() -> void:
	if _ocupada or not _tem_roleta_de_gemas():
		return
	if _aba != GEMAS:
		mostrar_aba(GEMAS)
		if not _botao_de_gemas.disabled:
			_mostrar_balao(Textos.t("roleta.toque_de_novo"), _botao_de_gemas)
		return
	# Sem Gemas bastantes o botão já diz "5/7": nada de balão (Vitor).
	if _botao_de_gemas.disabled:
		return
	girar()


func texto_do_balao() -> String:
	return _texto_do_balao.text if _balao.visible else ""


## O último prêmio (o jogador vê num aviso rápido e no histórico).
func texto_do_resultado() -> String:
	return _resultado


func anuncio_na_tela() -> bool:
	return _anuncio.visible


## Linhas que o painel mostra (no máximo HISTORICO_MAXIMO).
func linhas_do_historico() -> int:
	return mini(_historico.size(), HISTORICO_MAXIMO)


## Quantos prêmios a janela "Ver mais" tem (no máximo HISTORICO_COMPLETO).
func total_do_historico() -> int:
	return _historico.size()


func ver_mais_visivel() -> bool:
	return _ver_mais.visible


## Abre a janela com o histórico inteiro, paginado.
func abrir_historico_completo() -> void:
	_pagina = 0
	_montar_pagina()
	_janela_do_historico.visible = true


func fechar_historico_completo() -> void:
	_janela_do_historico.visible = false


func historico_completo_aberto() -> bool:
	return _janela_do_historico != null and _janela_do_historico.visible


func definir_por_pagina(quantos: int) -> void:
	_por_pagina = quantos
	_pagina = 0
	_montar_pagina()


func ir_para_a_pagina(pagina: int) -> void:
	_pagina = clampi(pagina, 0, paginas() - 1)
	_montar_pagina()


func paginas() -> int:
	return maxi(1, ceili(float(_historico.size()) / float(_por_pagina)))


func pagina_atual() -> int:
	return _pagina


func linhas_da_pagina() -> int:
	return _lista_completa.get_child_count() if _historico.size() > 0 else 0


## Gira a roda até a fatia `indice` parar embaixo do ponteiro. Corrotina.
func girar_ate(indice: int) -> void:
	var quantos := maxi(1, _premios().size())
	var fatia := TAU / quantos
	var alvo := -(indice + 0.5) * fatia
	var destino := alvo - TAU * VOLTAS
	_angulo = fposmod(_angulo, TAU)
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		_definir_angulo(destino)
		return
	var tween := create_tween()
	tween.tween_method(_definir_angulo, _angulo, destino, 3.2).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	await tween.finished
	Som.tocar("roleta_premio")


## O anúncio simulado: um aviso com contagem, sem botão de pular. Devolve
## verdadeiro quando a contagem chega ao fim. Corrotina.
func mostrar_anuncio_simulado(segundos: float) -> bool:
	if not is_inside_tree():
		return false
	_anuncio_rodando = true
	_anuncio.visible = true
	_barra_do_anuncio.max_value = maxf(0.1, segundos)
	var inicio := Time.get_ticks_msec()
	var passou := 0.0
	while passou < segundos and is_inside_tree():
		_barra_do_anuncio.value = passou
		_rotulo_do_anuncio.text = Textos.t("roleta.anuncio_falta", maxi(1, ceili(segundos - passou)))
		await get_tree().process_frame
		passou = (Time.get_ticks_msec() - inicio) / 1000.0
	_anuncio.visible = false
	_anuncio_rodando = false
	return passou >= segundos


func _pode_fechar() -> bool:
	return not _anuncio_rodando


## Esc e o X fecham primeiro a janela do histórico, se ela estiver aberta.
func fechar() -> void:
	if historico_completo_aberto():
		fechar_historico_completo()
		return
	super.fechar()


# --- Montagem ---

func _arte(nome: String, pasta: String = ARTES) -> Texture2D:
	var caminho := pasta % nome
	if not _texturas.has(caminho):
		_texturas[caminho] = load(caminho) as Texture2D if ResourceLoader.exists(caminho) else null
	return _texturas[caminho]


## Mesma moldura da Feirinha: o toldo cai por cima do alto do painel e a placa
## do título fica no meio dele, com folhas dos dois lados.
func _montar_moldura() -> void:
	var toldo := _arte("shop_awning", ARTES_DA_FEIRINHA)
	var escala := (LARGURA + SOBRA_DO_TOLDO * 2.0) / PANO_DO_TOLDO
	var borda := FOLGA_DO_TOLDO * escala
	var altura_da_arte := (toldo.get_height() if toldo != null else 216) * escala
	var altura_do_toldo := altura_da_arte - borda * 2.0
	var alto_da_janela := altura_do_toldo - QUEDA_DO_TOLDO

	var centro := CenterContainer.new()
	centro.name = "Centro"
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centro.offset_top = 40.0
	var moldura := Control.new()
	moldura.name = "Moldura"
	moldura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	moldura.custom_minimum_size = Vector2(LARGURA, alto_da_janela + ALTURA)
	centro.add_child(moldura)

	var painel := Pecas.painel(MaterialDeUI.painel().com_margens(16.0, 10.0 + QUEDA_DO_TOLDO, 16.0, 14.0))
	painel.name = "Painel"
	painel.mouse_filter = Control.MOUSE_FILTER_STOP
	moldura.add_child(painel)
	painel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	painel.offset_top = alto_da_janela

	var conteudo := VBoxContainer.new()
	conteudo.add_theme_constant_override("separation", 8)
	painel.add_child(conteudo)
	var colunas := HBoxContainer.new()
	colunas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	colunas.add_theme_constant_override("separation", 16)
	conteudo.add_child(colunas)
	_montar_lado_da_roda(colunas)
	_montar_painel_de_recompensas(colunas)

	if toldo != null:
		var pano := Pecas.imagem(toldo, 0.0)
		pano.stretch_mode = TextureRect.STRETCH_SCALE
		moldura.add_child(pano)
		pano.anchor_right = 1.0
		pano.offset_left = -SOBRA_DO_TOLDO - borda
		pano.offset_right = SOBRA_DO_TOLDO + borda
		pano.offset_top = -borda
		pano.offset_bottom = altura_da_arte - borda

	var meio_do_toldo := altura_do_toldo * 0.5 - 8.0
	var enfeites := Control.new()
	enfeites.mouse_filter = Control.MOUSE_FILTER_IGNORE
	moldura.add_child(enfeites)
	enfeites.anchor_left = 0.5
	enfeites.anchor_right = 0.5
	enfeites.offset_top = meio_do_toldo
	enfeites.offset_bottom = meio_do_toldo
	var maco := _arte("leaf_cluster", ARTES_DA_FEIRINHA)
	if maco != null:
		_solta(enfeites, maco, Vector2(-LARGURA_DA_PLACA * 0.5 - 86.0, -32.0), 64.0, false)
		_solta(enfeites, maco, Vector2(LARGURA_DA_PLACA * 0.5 - 24.0, -32.0), 64.0, true)
	var placa := PlacaDeTitulo.new(Textos.t("roleta.titulo"), false, LARGURA_DA_PLACA)
	placa.name = "Placa"
	enfeites.add_child(placa)
	placa.position = Vector2(-LARGURA_DA_PLACA * 0.5, -38.0)
	placa.size = Vector2(LARGURA_DA_PLACA, 76.0)
	var icone := _arte("icone_roleta")
	if icone != null:
		_solta(enfeites, icone, Vector2(-LARGURA_DA_PLACA * 0.5 - 30.0, -36.0), 72.0, false)

	var fechar_botao := BotaoFechar.new(48.0)
	fechar_botao.name = "Fechar"
	fechar_botao.tooltip_text = Textos.t("comum.fechar")
	fechar_botao.pressed.connect(fechar)
	moldura.add_child(fechar_botao)
	fechar_botao.anchor_left = 1.0
	fechar_botao.anchor_right = 1.0
	fechar_botao.offset_left = -58.0
	fechar_botao.offset_right = -10.0
	fechar_botao.offset_top = meio_do_toldo - 24.0
	fechar_botao.offset_bottom = meio_do_toldo + 24.0


func _solta(pai: Control, textura: Texture2D, posicao: Vector2, lado: float, espelhada: bool) -> void:
	var figura := Pecas.imagem(textura, 0.0)
	figura.flip_h = espelhada
	pai.add_child(figura)
	figura.position = posicao
	figura.size = Vector2(lado, lado)


## Esquerda: abas, a roda no cavalete, os contadores e o botão.
func _montar_lado_da_roda(pai: Control) -> void:
	var coluna := VBoxContainer.new()
	coluna.custom_minimum_size.x = 440.0
	coluna.add_theme_constant_override("separation", 6)
	pai.add_child(coluna)

	_roda = Control.new()
	_roda.name = "Roda"
	_roda.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_roda.custom_minimum_size = Vector2(440.0, 290.0)
	_roda.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roda.draw.connect(_desenhar_roda)
	coluna.add_child(_roda)

	# Faixa escura com os contadores do dia e da hora.
	var faixa := Pecas.painel(MaterialDeUI.capsula_do_hud().com_margem(18.0, 6.0))
	faixa.name = "Contadores"
	_faixa_dos_contadores = faixa
	faixa.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	coluna.add_child(faixa)
	var linha := HBoxContainer.new()
	linha.alignment = BoxContainer.ALIGNMENT_CENTER
	linha.add_theme_constant_override("separation", 8)
	faixa.add_child(linha)
	_icone_dos_giros = Pecas.imagem(_arte("icone_giros"), 24.0)
	linha.add_child(_icone_dos_giros)
	_rotulo_dos_giros = Pecas.rotulo_no_escuro("", 16, Tokens.PESO_FORTE)
	_rotulo_dos_giros.name = "Giros"
	linha.add_child(_rotulo_dos_giros)
	_separador_da_hora = ColorRect.new()
	(_separador_da_hora as ColorRect).color = Color(Tokens.OURO, 0.7)
	_separador_da_hora.custom_minimum_size = Vector2(2.0, 20.0)
	_separador_da_hora.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(_separador_da_hora)
	_icone_da_hora = Pecas.imagem(_arte("icone_relogio"), 24.0)
	linha.add_child(_icone_da_hora)
	_rotulo_da_hora = Pecas.rotulo_no_escuro("", 16, Tokens.PESO_FORTE)
	_rotulo_da_hora.name = "NaHora"
	linha.add_child(_rotulo_da_hora)

	# Na roleta de Gemas, os próximos preços do dia.
	_rotulo_da_escada = Pecas.rotulo("", 13, Tokens.TEXTO_FRACO_NO_CLARO, Tokens.PESO_SEMI)
	_rotulo_da_escada.name = "Escada"
	_rotulo_da_escada.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rotulo_da_escada.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rotulo_da_escada.visible = false
	coluna.add_child(_rotulo_da_escada)

	# Anúncio e Gemas lado a lado; sem abas em cima da roda.
	var botoes := HBoxContainer.new()
	botoes.name = "BotoesDeGiro"
	botoes.add_theme_constant_override("separation", 14)
	coluna.add_child(botoes)
	_botao_do_anuncio = _botao_de_giro("GirarComAnuncio", Estilo.icone("video"))
	_botao_do_anuncio.pressed.connect(tocar_no_anuncio)
	botoes.add_child(_botao_do_anuncio)
	_botao_de_gemas = _botao_de_giro("GirarComGemas", Tokens.icone_3d("currency_gem"))
	_botao_de_gemas.add_theme_constant_override("icon_max_width", 40)
	_botao_de_gemas.pressed.connect(tocar_em_gemas)
	botoes.add_child(_botao_de_gemas)
	_botao = _botao_do_anuncio

	_balao = Pecas.painel(MaterialDeUI.card().com_margem(16.0, 8.0))
	_balao.name = "Balao"
	_balao.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_balao.visible = false
	_balao.top_level = true
	_balao.z_index = 5
	_texto_do_balao = Pecas.rotulo("", 15, Tokens.TEXTO_NO_CLARO, Tokens.PESO_FORTE)
	_balao.add_child(_texto_do_balao)
	var seta := Control.new()
	seta.name = "Seta"
	seta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seta.draw.connect(func() -> void:
		var largura := _balao.size.x
		var meio := largura * 0.5
		seta.draw_colored_polygon(PackedVector2Array([Vector2(meio - 9.0, 0.0), Vector2(meio + 9.0, 0.0), Vector2(meio, 10.0)]), Color("fff8e8")))
	_balao.add_child(seta)
	add_child(_balao)


## Botão de girar com o mesmo verde da ação; apagado fica cinza. Ele recebe
## o toque mesmo apagado, para explicar no balão por que não gira.
func _botao_de_giro(nome: String, icone: Texture2D) -> Button:
	var botao := Pecas.botao_de_acao("")
	botao.name = nome
	botao.icon = icone
	botao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	botao.custom_minimum_size.y = 60.0
	botao.add_theme_font_size_override("font_size", 26)
	botao.add_theme_constant_override("icon_max_width", 30)
	botao.add_theme_constant_override("h_separation", 12)
	botao.gui_input.connect(func(evento: InputEvent) -> void:
		var toque := evento is InputEventScreenTouch and (evento as InputEventScreenTouch).pressed
		var clique := evento is InputEventMouseButton and (evento as InputEventMouseButton).pressed and (evento as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
		if botao.disabled and (toque or clique):
			if botao == _botao_do_anuncio:
				tocar_no_anuncio()
			else:
				tocar_em_gemas())
	return botao


func _mostrar_balao(texto: String, botao: Control) -> void:
	if texto == "":
		return
	_texto_do_balao.text = texto
	_balao.reset_size()
	_balao.visible = true
	await get_tree().process_frame
	if not is_instance_valid(botao):
		return
	_balao.reset_size()
	var caixa := botao.get_global_rect()
	_balao.global_position = Vector2(caixa.get_center().x - _balao.size.x * 0.5, caixa.position.y - _balao.size.y - 12.0)
	var seta := _balao.get_node("Seta") as Control
	seta.position = Vector2(0.0, _balao.size.y - 1.0)
	seta.size = Vector2(_balao.size.x, 10.0)
	seta.queue_redraw()
	_tempo_do_balao = get_tree().create_timer(3.0)
	var este := _tempo_do_balao
	await este.timeout
	if este == _tempo_do_balao:
		_esconder_balao()


func _esconder_balao() -> void:
	_tempo_do_balao = null
	if _balao != null:
		_balao.visible = false


## Direita: placa "Recompensas", as chances de cada prêmio e o histórico.
func _montar_painel_de_recompensas(pai: Control) -> void:
	var quadro := Pecas.painel(MaterialDeUI.card().com_margens(12.0, 10.0, 12.0, 10.0))
	quadro.name = "PainelDeRecompensas"
	quadro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pai.add_child(quadro)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 5)
	quadro.add_child(coluna)

	var cabeca := HBoxContainer.new()
	cabeca.alignment = BoxContainer.ALIGNMENT_CENTER
	cabeca.add_theme_constant_override("separation", 4)
	coluna.add_child(cabeca)
	var ramo := _arte("leaf_sprig", ARTES_DA_FEIRINHA)
	if ramo != null:
		var esquerda := Pecas.imagem(ramo, 30.0)
		esquerda.flip_h = true
		cabeca.add_child(esquerda)
	var placa := Pecas.painel(MaterialDeUI.placa().com_margem(22.0, 3.0))
	placa.add_child(Pecas.rotulo_no_escuro(Textos.t("roleta.painel"), 18))
	cabeca.add_child(placa)
	if ramo != null:
		cabeca.add_child(Pecas.imagem(ramo, 30.0))

	# Sem quadro de texto (Vitor, 2026-12-09): o prêmio sai num aviso
	# rápido e já entra no histórico. Chances em cima, histórico embaixo.
	coluna.add_child(_titulo_de_secao(Textos.t("roleta.chances"), "icone_chances"))
	var quadro_da_legenda := Pecas.painel(_fundo_da_lista())
	coluna.add_child(quadro_da_legenda)
	_legenda = VBoxContainer.new()
	_legenda.name = "Legenda"
	_legenda.add_theme_constant_override("separation", 0)
	quadro_da_legenda.add_child(_legenda)

	# Mais ar entre as chances e o histórico (Vitor, 2026-12-09: +8 px).
	var respiro := Control.new()
	respiro.custom_minimum_size = Vector2(0.0, 8.0)
	coluna.add_child(respiro)
	var titulo_do_historico := _titulo_de_secao(Textos.t("roleta.historico"), "icone_relogio")
	coluna.add_child(titulo_do_historico)
	_ver_mais = Pecas.pilula(Textos.t("roleta.ver_mais"), false, 28.0)
	_ver_mais.name = "VerMais"
	_ver_mais.add_theme_font_size_override("font_size", 13)
	_ver_mais.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ver_mais.pressed.connect(abrir_historico_completo)
	titulo_do_historico.add_child(_ver_mais)
	var quadro_do_historico := Pecas.painel(_fundo_da_lista())
	quadro_do_historico.size_flags_vertical = Control.SIZE_EXPAND_FILL
	coluna.add_child(quadro_do_historico)
	_lista_do_historico = VBoxContainer.new()
	_lista_do_historico.name = "Historico"
	_lista_do_historico.add_theme_constant_override("separation", 0)
	quadro_do_historico.add_child(_lista_do_historico)
	_montar_historico()


## Etiqueta marrom de uma seção, com ícone, e um fio dourado até a borda.
func _titulo_de_secao(texto: String, icone: String) -> Control:
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 8)
	var etiqueta := Pecas.painel(_etiqueta_marrom())
	linha.add_child(etiqueta)
	var dentro := HBoxContainer.new()
	dentro.add_theme_constant_override("separation", 6)
	etiqueta.add_child(dentro)
	var figura := _arte(icone)
	if figura != null:
		dentro.add_child(Pecas.imagem(figura, 22.0))
	dentro.add_child(Pecas.rotulo_no_escuro(texto, 16))
	var fio := ColorRect.new()
	fio.color = Color(Tokens.OURO, 0.6)
	fio.custom_minimum_size.y = 2.0
	fio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fio.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(fio)
	return linha


static func _etiqueta_marrom() -> StyleBoxFlat:
	var caixa := StyleBoxFlat.new()
	caixa.bg_color = Color("7d4d24")
	caixa.set_corner_radius_all(12)
	caixa.border_color = Color("5c3517")
	# Borda igual nos 4 lados: com a de baixo mais grossa, o Godot vazava
	# faixas verticais até o fim da tela em algumas larguras. O "pé" mais
	# escuro vem da sombra.
	caixa.set_border_width_all(1)
	caixa.shadow_color = Color("5c3517")
	caixa.shadow_size = 1
	caixa.shadow_offset = Vector2(0, 2)
	caixa.content_margin_left = 10.0
	caixa.content_margin_right = 14.0
	caixa.content_margin_top = 2.0
	caixa.content_margin_bottom = 3.0
	caixa.anti_aliasing_size = 1.0
	return caixa


static func _fundo_da_lista() -> StyleBoxFlat:
	var caixa := StyleBoxFlat.new()
	caixa.bg_color = Color("fbf1df")
	caixa.set_corner_radius_all(12)
	caixa.border_color = Color("e6cfa8")
	caixa.set_border_width_all(1)
	caixa.content_margin_left = 6.0
	caixa.content_margin_right = 10.0
	caixa.content_margin_top = 3.0
	caixa.content_margin_bottom = 3.0
	caixa.anti_aliasing_size = 1.0
	return caixa


## Uma linha das listas: ícone, nome e o texto da direita. `rara` ganha fundo
## dourado claro.
func _linha_da_lista(itens: Dictionary, nome: String, direita: String, rara: bool, direita_fraca: bool) -> Control:
	var fundo := PanelContainer.new()
	var caixa := StyleBoxFlat.new()
	caixa.bg_color = Color("fde6a6", 0.85) if rara else Color(0.0, 0.0, 0.0, 0.0)
	caixa.set_corner_radius_all(8)
	caixa.border_color = Color("ead9b8")
	caixa.border_width_bottom = 1
	caixa.content_margin_left = 4.0
	caixa.content_margin_right = 4.0
	fundo.add_theme_stylebox_override("panel", caixa)
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 8)
	fundo.add_child(linha)
	var figura := _figura_da_lista(itens)
	var icone := Pecas.imagem(figura, 20.0)
	linha.add_child(icone)
	var rotulo := Pecas.rotulo(nome, 13, Tokens.TEXTO_NO_CLARO, Tokens.PESO_FORTE)
	rotulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rotulo.clip_text = true
	linha.add_child(rotulo)
	var cor := Tokens.TEXTO_FRACO_NO_CLARO if direita_fraca else Tokens.TEXTO_NO_CLARO
	linha.add_child(Pecas.rotulo(direita, 12 if direita_fraca else 13, cor, Tokens.PESO_SEMI if direita_fraca else Tokens.PESO_EXTRA))
	return fundo


func _montar_historico() -> void:
	if _lista_do_historico == null:
		return
	JanelaBase.limpar(_lista_do_historico)
	_ver_mais.visible = _historico.size() > HISTORICO_MAXIMO
	if _historico.is_empty():
		var vazio := Pecas.rotulo(Textos.t("roleta.historico_vazio"), 14, Tokens.TEXTO_FRACO_NO_CLARO, Tokens.PESO_SEMI)
		vazio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		# Centrado também na altura do quadro vazio.
		vazio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		vazio.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_lista_do_historico.add_child(vazio)
		return
	for entrada: Dictionary in _historico.slice(0, HISTORICO_MAXIMO):
		_lista_do_historico.add_child(_linha_do_historico(entrada))


func _linha_do_historico(entrada: Dictionary) -> Control:
	var itens: Dictionary = entrada.get("itens", {}) if typeof(entrada.get("itens")) == TYPE_DICTIONARY else {}
	var em := float(entrada.get("em", 0.0))
	var quando := _ha_quanto(maxf(0.0, _agora - em)) if em > 0.0 else ""
	return _linha_da_lista(itens, _nome_do_premio({"itens": itens}), quando, false, true)


## A janela "Ver mais": todos os prêmios guardados, de página em página.
func _montar_janela_do_historico() -> void:
	_janela_do_historico = Control.new()
	_janela_do_historico.name = "HistoricoCompleto"
	_janela_do_historico.visible = false
	add_child(_janela_do_historico)
	_janela_do_historico.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var veu := ColorRect.new()
	veu.color = Color(0.08, 0.06, 0.03, 0.55)
	veu.mouse_filter = Control.MOUSE_FILTER_STOP
	veu.gui_input.connect(func(evento: InputEvent) -> void:
		var toque := evento as InputEventMouseButton
		if toque != null and toque.pressed and toque.button_index == MOUSE_BUTTON_LEFT:
			fechar_historico_completo())
	_janela_do_historico.add_child(veu)
	veu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centro := CenterContainer.new()
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_janela_do_historico.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var cartao := Pecas.painel(MaterialDeUI.card().com_margens(18.0, 14.0, 18.0, 14.0))
	cartao.custom_minimum_size = Vector2(560.0, 0.0)
	centro.add_child(cartao)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 10)
	cartao.add_child(coluna)

	var topo := HBoxContainer.new()
	topo.add_theme_constant_override("separation", 10)
	coluna.add_child(topo)
	var placa := Pecas.painel(MaterialDeUI.placa().com_margem(22.0, 3.0))
	placa.add_child(Pecas.rotulo_no_escuro(Textos.t("roleta.historico_completo"), 18))
	placa.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	topo.add_child(placa)
	var vazio := Control.new()
	vazio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topo.add_child(vazio)
	var fechar_botao := BotaoFechar.new(40.0)
	fechar_botao.name = "FecharHistorico"
	fechar_botao.pressed.connect(fechar_historico_completo)
	topo.add_child(fechar_botao)

	var quadro := Pecas.painel(_fundo_da_lista())
	var rolagem := ScrollContainer.new()
	rolagem.custom_minimum_size = Vector2(0.0, 330.0)
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	quadro.add_child(rolagem)
	coluna.add_child(quadro)
	_lista_completa = VBoxContainer.new()
	_lista_completa.name = "ListaCompleta"
	_lista_completa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista_completa.add_theme_constant_override("separation", 0)
	rolagem.add_child(_lista_completa)

	var rodape := HBoxContainer.new()
	rodape.add_theme_constant_override("separation", 8)
	coluna.add_child(rodape)
	rodape.add_child(Pecas.rotulo(Textos.t("roleta.por_pagina"), 14, Tokens.TEXTO_NO_CLARO, Tokens.PESO_FORTE))
	_botoes_por_pagina = HBoxContainer.new()
	_botoes_por_pagina.add_theme_constant_override("separation", 6)
	rodape.add_child(_botoes_por_pagina)
	var meio := Control.new()
	meio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rodape.add_child(meio)
	_anterior = Pecas.pilula("‹", false, 34.0)
	_anterior.name = "PaginaAnterior"
	_anterior.custom_minimum_size.x = 44.0
	_anterior.pressed.connect(func() -> void: ir_para_a_pagina(_pagina - 1))
	rodape.add_child(_anterior)
	_rotulo_da_pagina = Pecas.rotulo("", 15, Tokens.TEXTO_NO_CLARO, Tokens.PESO_EXTRA)
	_rotulo_da_pagina.name = "Pagina"
	_rotulo_da_pagina.custom_minimum_size.x = 64.0
	_rotulo_da_pagina.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rodape.add_child(_rotulo_da_pagina)
	_proxima = Pecas.pilula("›", false, 34.0)
	_proxima.name = "ProximaPagina"
	_proxima.custom_minimum_size.x = 44.0
	_proxima.pressed.connect(func() -> void: ir_para_a_pagina(_pagina + 1))
	rodape.add_child(_proxima)


func _montar_pagina() -> void:
	if _lista_completa == null:
		return
	_pagina = clampi(_pagina, 0, paginas() - 1)
	JanelaBase.limpar(_lista_completa)
	if _historico.is_empty():
		var vazio := Pecas.rotulo(Textos.t("roleta.historico_vazio"), 14, Tokens.TEXTO_FRACO_NO_CLARO, Tokens.PESO_SEMI)
		vazio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_lista_completa.add_child(vazio)
	var inicio := _pagina * _por_pagina
	for entrada: Dictionary in _historico.slice(inicio, inicio + _por_pagina):
		_lista_completa.add_child(_linha_do_historico(entrada))
	_rotulo_da_pagina.text = "%d / %d" % [_pagina + 1, paginas()]
	_anterior.disabled = _pagina <= 0
	_proxima.disabled = _pagina >= paginas() - 1
	JanelaBase.limpar(_botoes_por_pagina)
	for quantos: int in POR_PAGINA:
		var botao := Pecas.pilula(str(quantos), quantos == _por_pagina, 34.0)
		botao.name = "PorPagina_%d" % quantos
		botao.custom_minimum_size.x = 48.0
		botao.pressed.connect(definir_por_pagina.bind(quantos))
		_botoes_por_pagina.add_child(botao)


static func _ha_quanto(segundos: float) -> String:
	if segundos < 60.0:
		return Textos.t("roleta.agora_mesmo")
	if segundos < 3600.0:
		return Textos.t("roleta.ha_min", floori(segundos / 60.0))
	if segundos < 86400.0:
		return Textos.t("roleta.ha_h", floori(segundos / 3600.0))
	return Textos.t("roleta.ha_dias", floori(segundos / 86400.0))


func _tem_roleta_de_gemas() -> bool:
	return bool(_roleta_de_gemas().get("ligada", false))


func _roleta_de_gemas() -> Dictionary:
	var dados: Variant = _dados.get("gemas", {})
	return dados if typeof(dados) == TYPE_DICTIONARY else {}


## Os prêmios da roleta que está na tela.
func _premios() -> Array:
	var premios: Variant = _roleta_de_gemas().get("premios", []) if _aba == GEMAS else _dados.get("premios", [])
	return premios if typeof(premios) == TYPE_ARRAY else []


func _atualizar() -> void:
	var estado := String(_dados.get("estado", "carregando"))
	if _aba == GEMAS and estado == "ok" and not _tem_roleta_de_gemas():
		_aba = ANUNCIO
	var premios := _premios()
	_botao = _botao_de_gemas if _aba == GEMAS else _botao_do_anuncio
	_botao_de_gemas.visible = estado == "ok" and _tem_roleta_de_gemas()
	JanelaBase.limpar(_legenda)
	for premio: Dictionary in premios:
		var chance := float(premio.get("chance_pct", 0.0))
		var itens: Dictionary = premio.get("itens", {}) if typeof(premio.get("itens")) == TYPE_DICTIONARY else {}
		_legenda.add_child(_linha_da_lista(itens, _nome_do_premio(premio), _porcentagem(chance), chance <= CHANCE_RARA, false))
	_roda.queue_redraw()
	_rotulo_da_escada.text = ""
	_rotulo_da_hora.text = ""
	_botao_do_anuncio.disabled = true
	_botao_do_anuncio.icon = Estilo.icone("video")
	_botao_do_anuncio.text = Textos.t("roleta.curto_girar")
	_botao_de_gemas.disabled = true
	_dica_do_anuncio = ""
	_dica_de_gemas = ""
	match estado:
		"carregando":
			_rotulo_dos_giros.text = Textos.t("roleta.carregando")
			_dica_do_anuncio = Textos.t("roleta.carregando")
		"sem_conexao":
			_rotulo_dos_giros.text = Textos.t("roleta.sem_conexao")
			_dica_do_anuncio = Textos.t("roleta.sem_conexao")
		_:
			_icone_dos_giros.texture = Tokens.icone_3d("currency_gem") if _aba == GEMAS else _arte("icone_giros")
			# Os dois botões sempre mostram o estado da sua roleta; os
			# contadores seguem a roleta que está na roda.
			_atualizar_gemas()
			var giros_de_gemas := _rotulo_dos_giros.text
			var escada := _rotulo_da_escada.text
			_rotulo_da_escada.text = ""
			_atualizar_anuncio()
			if _aba == GEMAS:
				_rotulo_dos_giros.text = giros_de_gemas
				_rotulo_da_hora.text = ""
				_rotulo_da_escada.text = escada
	# Sem a linha de preços dos próximos giros (Vitor): o espaço vai para a roda.
	_rotulo_da_escada.visible = false
	# Na roleta de Gemas o saldo já está no alto da tela e no botão ("5/7").
	_faixa_dos_contadores.visible = not (_aba == GEMAS and estado == "ok")
	var com_hora := _rotulo_da_hora.text != ""
	_rotulo_da_hora.visible = com_hora
	_separador_da_hora.visible = com_hora
	_icone_da_hora.visible = com_hora


func _atualizar_anuncio() -> void:
	var restantes := int(_dados.get("restantes", 0))
	var falta := float(_dados.get("falta_s", 0.0))
	var por_hora := int(_dados.get("por_hora", 0))
	var na_hora := int(_dados.get("restantes_na_hora", 0)) if _dados.get("restantes_na_hora") != null else -1
	_rotulo_dos_giros.text = Textos.t("roleta.giros", [restantes, int(_dados.get("por_dia", 0))])
	if por_hora > 0 and na_hora >= 0:
		_rotulo_da_hora.text = Textos.t("roleta.giros_na_hora", [na_hora, por_hora])
	var b := _botao_do_anuncio
	if bool(_dados.get("pendente", false)):
		_dica_do_anuncio = Textos.t("roleta.receber")
		b.text = Textos.t("roleta.curto_receber")
		b.icon = Estilo.icone("presente")
		b.disabled = _ocupada
	elif int(_dados.get("gratis_restantes", 0)) > 0:
		_dica_do_anuncio = Textos.t("roleta.girar_gratis")
		b.text = Textos.t("roleta.curto_gratis")
		b.icon = Estilo.icone("presente")
		b.disabled = _ocupada
	elif restantes <= 0:
		_dica_do_anuncio = Textos.t("roleta.volte_amanha")
		b.text = Textos.t("roleta.curto_amanha")
	elif bool(_dados.get("indisponivel", false)):
		_dica_do_anuncio = Textos.t("roleta.indisponivel")
		b.text = Textos.t("roleta.curto_indisponivel")
	elif falta > 0.0 and na_hora == 0:
		_dica_do_anuncio = Textos.t("roleta.espere_a_hora", _tempo_longo(falta))
		b.text = Textos.t("roleta.curto_espere", _tempo_curto(falta))
	elif falta > 0.0:
		_dica_do_anuncio = Textos.t("roleta.espere", _tempo_longo(falta))
		b.text = Textos.t("roleta.curto_espere", _tempo_curto(falta))
	else:
		_dica_do_anuncio = Textos.t("roleta.assistir")
		b.text = Textos.t("roleta.curto_girar")
		b.disabled = _ocupada
	if _balao != null and _balao.visible and b.disabled and _texto_do_balao.text != "" and _aba == ANUNCIO:
		_texto_do_balao.text = _dica_do_anuncio


## "56 s", "3 min", "1 h": o que cabe no botão. 59 min e alguns segundos
## já viram "1 h", nunca "60 min".
static func _tempo_curto(segundos: float) -> String:
	if segundos < 60.0:
		return Textos.t("formas.segundos", maxi(1, ceili(segundos)))
	if ceili(segundos / 60.0) < 60:
		return Textos.t("formas.minutos_curto", ceili(segundos / 60.0))
	return Textos.t("formas.horas", ceili(segundos / 3600.0))


## "56 segundos", "1 minuto", "2 horas": o tempo por extenso do balão.
static func _tempo_longo(segundos: float) -> String:
	if segundos < 60.0:
		var s := maxi(1, ceili(segundos))
		return Textos.t("roleta.segundos_um" if s == 1 else "roleta.segundos", s)
	if ceili(segundos / 60.0) < 60:
		var m := ceili(segundos / 60.0)
		return Textos.t("roleta.minutos_um" if m == 1 else "roleta.minutos", m)
	var h := ceili(segundos / 3600.0)
	return Textos.t("roleta.horas_um" if h == 1 else "roleta.horas", h)


func _atualizar_gemas() -> void:
	var roleta := _roleta_de_gemas()
	var saldo := int(_dados.get("saldo_de_gemas", 0))
	var custo := int(roleta.get("custo", 0))
	_rotulo_dos_giros.text = Textos.t("roleta.saldo", JanelaBase.numero(saldo))
	var proximos: Array = roleta.get("proximos_custos", []) if typeof(roleta.get("proximos_custos")) == TYPE_ARRAY else []
	if not proximos.is_empty():
		var partes: Array[String] = []
		for valor: Variant in proximos:
			partes.append(JanelaBase.numero(int(valor)))
		_rotulo_da_escada.text = Textos.t("roleta.escada", ", ".join(partes))
	var b := _botao_de_gemas
	b.icon = Tokens.icone_3d("currency_gem")
	if int(roleta.get("gratis_restantes", 0)) > 0:
		_dica_de_gemas = Textos.t("roleta.girar_gratis")
		b.text = Textos.t("roleta.curto_gratis")
		b.disabled = _ocupada
	elif saldo < custo:
		# "5/7": quantas Gemas o jogador tem do preço do giro (Vitor).
		_dica_de_gemas = Textos.t("roleta.faltam_gemas", [JanelaBase.numero(custo), JanelaBase.numero(custo - saldo)])
		b.text = "%s/%s" % [JanelaBase.numero(saldo), JanelaBase.numero(custo)]
	else:
		_dica_de_gemas = Textos.t("roleta.girar_por", JanelaBase.numero(custo))
		b.text = JanelaBase.numero(custo)
		b.disabled = _ocupada


func _nome_do_premio(premio: Dictionary) -> String:
	var texto := JanelaBase.itens_por_extenso(premio.get("itens", {}))
	return texto if texto != "" else String(premio.get("nome", ""))


func _porcentagem(valor: float) -> String:
	return ("%d%%" % roundi(valor)) if is_equal_approx(valor, roundf(valor)) else ("%.1f%%" % valor).replace(".", ",")


func _definir_angulo(valor: float) -> void:
	# Um tique a cada fatia que passa pelo ponteiro.
	var quantos := maxi(1, _premios().size())
	var fatia := TAU / quantos
	if floori(valor / fatia) != floori(_angulo / fatia):
		Som.tocar("roleta_tique")
	_angulo = valor
	_roda.queue_redraw()


# --- Prêmios: ícone, quantas cópias e o texto curto da fatia ---

## {"textura", "copias", "quantidade", "palavra"} do prêmio. Moeda, Gema e XP
## usam os ícones das outras telas; montes são cópias da mesma moeda ou Gema.
func _figura_do_premio(itens: Dictionary) -> Dictionary:
	var moedas := int(itens.get("moedas", 0))
	var gemas := int(itens.get("gemas", 0))
	var xp := int(itens.get("xp", 0))
	var sementes := int(itens.get("sementes_da_melhor", 0))
	var por_cultura: Variant = itens.get("sementes", {})
	if typeof(por_cultura) == TYPE_DICTIONARY:
		for cultura: String in por_cultura:
			sementes += int(por_cultura[cultura])
	if gemas > 0:
		return {"textura": Tokens.icone_3d("currency_gem"), "copias": 3 if gemas >= 3 else 1, "quantidade": gemas,
			"palavra": Textos.t("roleta.fatia_gema" if gemas == 1 else "roleta.fatia_gemas")}
	if moedas > 0:
		var copias := 2 if moedas < 50 else (3 if moedas < 150 else 5)
		return {"textura": Tokens.icone_3d("currency_gold"), "copias": copias, "quantidade": moedas, "palavra": Textos.t("roleta.fatia_moedas")}
	if xp > 0:
		return {"textura": _arte("stat_star", ARTES_DA_FEIRINHA), "copias": 1, "quantidade": xp, "palavra": Textos.t("roleta.fatia_xp")}
	if sementes > 0:
		return {"textura": _arte("premio_sementes_3" if sementes >= 3 else "premio_semente_1"), "copias": 1, "quantidade": sementes,
			"palavra": Textos.t("roleta.fatia_semente" if sementes == 1 else "roleta.fatia_sementes")}
	return {"textura": Estilo.icone("presente"), "copias": 1, "quantidade": 0, "palavra": ""}


## Ícone de uma linha das listas: um só (as sementes têm arte própria de 3).
func _figura_da_lista(itens: Dictionary) -> Texture2D:
	return _figura_do_premio(itens)["textura"]


# --- A roda ---

func _desenhar_roda() -> void:
	var area := _roda.size
	# A roda ocupa o alto; o cavalete fica atrás, com a base embaixo dela.
	var diametro := minf(area.x * 0.9, area.y / 1.02)
	var lado_do_aro := diametro / (RAIO_DE_FORA * 2.0)
	var centro := Vector2(area.x * 0.5, diametro * 0.5 + area.y * 0.035)
	var origem_do_aro := centro - CENTRO_DO_ARO * lado_do_aro
	var raio := RAIO_DE_DENTRO * lado_do_aro + 2.0

	var suporte := _arte("roleta_suporte")
	if suporte != null:
		var largura := diametro * 1.16
		var topo := centro.y - diametro * 0.08
		var fundo := minf(area.y, centro.y + diametro * 0.58)
		_roda.draw_texture_rect(suporte, Rect2(centro.x - largura * 0.5, topo - (fundo - topo) * 0.12, largura, (fundo - topo) * 1.12), false)

	var premios := _premios()
	var quantos := premios.size()
	if quantos == 0:
		_roda.draw_circle(centro, raio, Color("f4e7c9"), true, -1.0, true)
	var fatia := TAU / maxi(1, quantos)
	# O ponteiro fica no alto (-PI/2); a fatia 0 começa nele quando o ângulo é 0.
	for i in quantos:
		var de := -PI / 2.0 + _angulo + i * fatia
		var cor := CORES[i % CORES.size()]
		var pontos := PackedVector2Array([centro])
		var cores := PackedColorArray([cor.lightened(0.28)])
		for passo in 33:
			var a := de + fatia * passo / 32.0
			pontos.append(centro + Vector2(cos(a), sin(a)) * raio)
			cores.append(cor.darkened(0.06))
		_roda.draw_polygon(pontos, cores)
	for i in quantos:
		var de := -PI / 2.0 + _angulo + i * fatia
		_roda.draw_line(centro, centro + Vector2(cos(de), sin(de)) * raio, Color(Tokens.OURO_SOMBRA, 0.9), 3.0, true)
		_roda.draw_line(centro, centro + Vector2(cos(de), sin(de)) * raio, Tokens.OURO_BRILHO, 1.2, true)
	for i in quantos:
		var meio := -PI / 2.0 + _angulo + (i + 0.5) * fatia
		var premio: Dictionary = premios[i]
		var rara := float(premio.get("chance_pct", 100.0)) <= CHANCE_RARA
		# Preso à fatia, com o pé para o centro (Vitor): gira junto com a roda
		# e fica de cabeça para baixo do lado oposto ao ponteiro.
		_roda.draw_set_transform(centro + Vector2(cos(meio), sin(meio)) * raio * 0.62, meio + PI / 2.0, Vector2.ONE)
		_desenhar_premio(premio, Vector2.ZERO, raio, CORES[i % CORES.size()], rara)
		_roda.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var aro := _arte("roleta_aro")
	if aro != null:
		_roda.draw_texture_rect(aro, Rect2(origem_do_aro, Vector2(lado_do_aro, lado_do_aro)), false)
	else:
		_roda.draw_arc(centro, raio + 6.0, 0.0, TAU, 128, Tokens.OURO, 12.0, true)
	var miolo := _arte("roleta_miolo")
	# Trevo a 65% do tamanho de antes (Vitor, 2026-12-09).
	var lado_do_miolo := diametro * 0.22 * 0.65
	if miolo != null:
		_roda.draw_texture_rect(miolo, Rect2(centro - Vector2(lado_do_miolo, lado_do_miolo) * 0.5, Vector2(lado_do_miolo, lado_do_miolo)), false)
	var ponteiro := _arte("roleta_ponteiro")
	if ponteiro != null:
		var lado := diametro * 0.2
		var topo_do_aro := centro.y - diametro * 0.5
		_roda.draw_texture_rect(ponteiro, Rect2(centro.x - lado * 0.5, topo_do_aro - lado * 0.36, lado, lado), false)


## Em cada fatia: o ícone (ou um montinho de cópias), a quantidade e a palavra.
func _desenhar_premio(premio: Dictionary, onde: Vector2, raio: float, cor_da_fatia: Color, rara: bool) -> void:
	var itens: Dictionary = premio.get("itens", {}) if typeof(premio.get("itens")) == TYPE_DICTIONARY else {}
	var figura := _figura_do_premio(itens)
	var textura: Texture2D = figura["textura"]
	var lado := raio * 0.22
	var base := onde + Vector2(0.0, -lado * 0.42)
	if rara:
		for passo in 4:
			_roda.draw_circle(base, lado * (0.95 - passo * 0.17), Color(1.0, 0.93, 0.6, 0.16), true, -1.0, true)
	if textura != null:
		var deslocamentos: Array[Vector2] = [Vector2.ZERO]
		match int(figura["copias"]):
			2:
				deslocamentos = [Vector2(-0.2, 0.06), Vector2(0.2, -0.06)]
			3:
				deslocamentos = [Vector2(-0.26, 0.12), Vector2(0.26, 0.12), Vector2(0.0, -0.16)]
			5:
				deslocamentos = [Vector2(-0.34, 0.02), Vector2(0.0, 0.06), Vector2(0.34, 0.02), Vector2(-0.17, -0.28), Vector2(0.17, -0.28)]
		var lado_da_copia := lado * (1.0 if deslocamentos.size() == 1 else 0.72)
		for deslocamento: Vector2 in deslocamentos:
			var centro_da_copia := base + deslocamento * lado
			_roda.draw_texture_rect(textura, Rect2(centro_da_copia - Vector2(lado_da_copia, lado_da_copia) * 0.5, Vector2(lado_da_copia, lado_da_copia)), false)
	var quantidade := int(figura["quantidade"])
	if quantidade <= 0:
		return
	var clara := cor_da_fatia.get_luminance() > 0.62
	var cor_do_texto := Tokens.TEXTO_NO_CLARO if clara else Color.WHITE
	var contorno := Color(1.0, 1.0, 1.0, 0.55) if clara else Color("4a2a12", 0.9)
	var fonte := Tokens.fonte(Tokens.PESO_EXTRA)
	var tamanho := int(roundf(raio * 0.12))
	var texto := str(quantidade)
	var largura := fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho).x
	var linha := onde + Vector2(-largura * 0.5, lado * 0.42)
	_roda.draw_string_outline(fonte, linha, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho, 4, contorno)
	_roda.draw_string(fonte, linha, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho, cor_do_texto)
	var palavra := String(figura["palavra"])
	if palavra == "":
		return
	var pequeno := int(roundf(tamanho * 0.7))
	var largura_da_palavra := fonte.get_string_size(palavra, HORIZONTAL_ALIGNMENT_LEFT, -1, pequeno).x
	var linha_da_palavra := linha + Vector2(largura * 0.5 - largura_da_palavra * 0.5, pequeno * 1.05)
	_roda.draw_string_outline(fonte, linha_da_palavra, palavra, HORIZONTAL_ALIGNMENT_LEFT, -1, pequeno, 3, contorno)
	_roda.draw_string(fonte, linha_da_palavra, palavra, HORIZONTAL_ALIGNMENT_LEFT, -1, pequeno, cor_do_texto)


func _montar_anuncio() -> void:
	_anuncio = ColorRect.new()
	_anuncio.name = "AnuncioSimulado"
	(_anuncio as ColorRect).color = Color(0.08, 0.08, 0.1, 0.94)
	_anuncio.mouse_filter = Control.MOUSE_FILTER_STOP
	_anuncio.visible = false
	add_child(_anuncio)
	_anuncio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centro := CenterContainer.new()
	_anuncio.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var caixa := Estilo.painel(Estilo.com_margem(Estilo.caixa_com_borda(Color("fff1c9"), 22, Estilo.SOL_ESCURO, 3), 34.0, 26.0))
	caixa.custom_minimum_size = Vector2(520.0, 0.0)
	centro.add_child(caixa)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 12)
	caixa.add_child(coluna)
	var titulo := Estilo.rotulo(Textos.t("roleta.anuncio_titulo"), 26, Estilo.MARROM_ESCURO, true)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(titulo)
	var texto := Estilo.rotulo(Textos.t("roleta.anuncio_texto"), 16, Estilo.MARROM)
	texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coluna.add_child(texto)
	_barra_do_anuncio = JanelaBase.barra(0.0, 1.0)
	coluna.add_child(_barra_do_anuncio)
	_rotulo_do_anuncio = Estilo.rotulo("", 16, Estilo.CINZA, true)
	_rotulo_do_anuncio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(_rotulo_do_anuncio)
