class_name FarmHud
extends CanvasLayer
## Interface do quintal: recursos no topo (nível, XP, Moedinhas e
## Gemas), barra de ferramentas embaixo, botões da câmera, dica da ferramenta em
## uso, dica da primeira sessão, confirmação, avisos curtos, recompensas que
## voam, a loja (LojaFeirinha) e o depósito (JanelaDeposito).
##
## Não conhece as regras: só mostra o que a cena manda e avisa o que o jogador
## pediu, por sinais. Tudo é montado por código e funciona com clique e toque.

signal pediu_ferramenta(nome: String)
signal pediu_semente(cultura: String)
## O X do indicador da semente: larga a semente e volta para a mão livre.
signal pediu_largar_semente
## O jogador pegou uma semente do seletor e está levando até os tiles.
signal arrastou_semente(cultura: String, ponto: Vector2)
signal soltou_semente(cultura: String, ponto: Vector2)
signal pediu_loja
signal pediu_deposito
signal pediu_colher_tudo
signal pediu_cancelar
signal pediu_camera(acao: String)
signal respondeu_confirmacao(aceitou: bool)
signal pediu_amigos
signal pediu_voltar_da_visita
signal pediu_missoes
signal pediu_roleta
signal pediu_rankings
signal pediu_season
signal pediu_gemas
signal pediu_opcoes
signal pediu_conta
## O modo foto ligou ou desligou (pelo botão, pela tecla ou sozinho).
signal mudou_modo_foto(ligado: bool)
## Modo de edição (objeto na mão ou compra de casa): girar, guardar e sair.
signal pediu_girar
signal pediu_guardar
signal pediu_sair_da_edicao

const COR_FEITO := Color("3f8a24")
## Distância, em pixels, a partir da qual o aperto na semente vira arrasto.
const LIMIAR_DO_ARRASTO := 14.0
const COR_ATUAL := Color("f2b544")
const COR_PENDENTE := Color("e6d5b0")
## Distância do aviso até o alto da tela.
const ALTURA_DO_AVISO := 78.0
## Quanto tempo o botão de sair do modo foto fica na tela depois de um toque.
const TEMPO_DA_SAIDA_DA_FOTO := 3.0
## Quanto tempo a dica do modo foto fica na tela ao entrar.
const TEMPO_DA_DICA_DA_FOTO := 2.5
## Ferramentas da barra: nome que vai no sinal, ícone e chave do rótulo (data/textos.json).
const FERRAMENTAS: Array[Array] = [
	["nenhuma", "ponteiro", "ferramentas.andar"],
	["terra", "pa", "ferramentas.terra"],
	["plantar", "plantar", "ferramentas.plantar"],
	["colher", "foice", "ferramentas.colher"],
	["mover", "mover", "ferramentas.mover"],
	["excluir", "excluir", "ferramentas.excluir"],
]
## Botões da câmera, em duas colunas: ação que vai no sinal, ícone e chave da dica (data/textos.json).
const CAMERA: Array[Array] = [
	["zoom_mais", "mais", "camera.aproximar"],
	["zoom_menos", "menos", "camera.afastar"],
	["girar_esq", "girar_esq", "camera.girar_esquerda"],
	["girar_dir", "girar_dir", "camera.girar_direita"],
	["inclinar_cima", "inclinar_cima", "camera.olhar_de_cima"],
	["inclinar_baixo", "inclinar_baixo", "camera.olhar_de_lado"],
	["centralizar", "centralizar", "camera.voltar"],
	["modo", "camera_livre", "camera.modo_livre"],
	["tela_cheia", "tela_cheia", "camera.tela_cheia"],
	["foto", "foto", "camera.modo_foto"],
]

var loja: LojaFeirinha
var deposito: JanelaDeposito
var amigos: JanelaAmigos
var conta: JanelaConta
var aviso_de_convidado: AvisoDeConvidado
var saida: TelaDeSaida
var missoes: JanelaMissoes
var roleta: JanelaRoleta
var rankings: JanelaRankings
var season: JanelaSeason
var premium: LojaPremium
var opcoes: JanelaOpcoes
var obra: JanelaObra
var tutorial: PainelDoTutorial

var _raiz: Control
var _rotulo_moedas: Label
var _rotulo_gemas: Label
var _pilula_da_conexao: Control
var _rotulo_da_conexao: Label
var _figura_da_conexao: TextureRect
var _estado_do_salvamento := ""
var _pilula_da_conta: Control
var _rotulo_da_conta: Label
var _ponto_da_conta: Control
var _rotulo_do_nivel: Label
var _rotulo_do_xp: Label
var _barra_de_xp: ProgressBar
var _pilula_de_moedas: Control
var _moedas_mostradas := -1
var _tween_das_moedas: Tween
## Seletor de sementes, acima da barra, enquanto a ferramenta Plantar está em uso.
var _seletor: HBoxContainer
var _botoes_de_semente: Dictionary = {}
var _ferramenta_atual := ""
var _culturas: Array = []
var _semente_escolhida := ""
var _botoes_de_ferramenta: Dictionary = {}
var _semente_na_mao: PanelContainer
var _figura_da_semente_na_mao: TextureRect
var _nome_da_semente_na_mao: Label
var _contagem_da_semente_na_mao: Label
var _selo_da_contagem: PanelContainer
var _botao_cancelar: Button
## Alterna a câmera livre e a que segue o fazendeiro; verde quando segue.
var _botao_do_modo_da_camera: BotaoDeIcone
var _botao_do_deposito: BotaoDeIcone
var _botao_da_loja: BotaoDeIcone
var _botao_dos_amigos: BotaoDeIcone
var _selo_dos_amigos: PanelContainer
var _rotulo_do_selo_dos_amigos: Label
var _barra_de_ferramentas: HBoxContainer
var _botao_das_missoes: BotaoDeIcone
var _botao_das_gemas: BotaoDeIcone
var _atalhos: VBoxContainer
var _selo_da_season: PanelContainer
var _rotulo_do_selo_da_season: Label
var _selo_das_missoes: PanelContainer
var _rotulo_do_selo_das_missoes: Label
var _faixa_da_edicao: PanelContainer
var _rotulo_da_edicao: Label
var _botao_girar: Button
var _botao_guardar: Button
var _em_edicao := false
var _faixa_da_visita: PanelContainer
var _rotulo_da_visita: Label
var _em_visita := false
var _botao_colher_tudo: Button
var _dica: PanelContainer
var _rotulo_da_dica: Label
var _aviso: PanelContainer
## Semente que o jogador está arrastando ("" se nenhuma) e a figura que segue o dedo.
var _semente_no_ar := ""
var _aperto_na_semente := Vector2.ZERO
var _figura_no_ar: TextureRect
var _rotulo_do_aviso: Label
var _tween_do_aviso: Tween
var _confirmacao: Control
var _icone_da_confirmacao: TextureRect
var _titulo_da_confirmacao: Label
var _texto_da_confirmacao: Label
var _botao_confirmar: Button
var _cursor_falso: TextureRect
## Camada das recompensas que voam e dos popups acima do tile.
var _efeitos: Control
## Balão da primeira sessão, que aponta para um lugar da tela.
var _balao: PanelContainer
var _rotulo_do_balao: Label
var _seta_do_balao: Polygon2D
var _texto_do_balao := ""
var _tempo := 0.0
var _celebracao: Control
var _botao_das_opcoes: BotaoDeIcone
var _modo_foto := false
var _camada_da_foto: Control
var _saida_da_foto: Button
var _dica_da_foto: PanelContainer
var _tween_da_saida_da_foto: Tween
var _tween_da_dica_da_foto: Tween


func _init() -> void:
	layer = 2

	var tema := Theme.new()
	tema.default_font_size = 17

	_raiz = Control.new()
	_raiz.name = "Raiz"
	_raiz.theme = tema
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_raiz)
	_raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(AjusteDoTeclado.new(self))

	_montar_balao()
	_montar_recursos()
	_montar_camera()
	_montar_ferramentas()
	_montar_atalhos()

	_efeitos = Control.new()
	_efeitos.name = "Efeitos"
	_efeitos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(_efeitos)
	_efeitos.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	loja = LojaFeirinha.new()
	loja.name = "Loja"
	_raiz.add_child(loja)
	loja.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	deposito = JanelaDeposito.new()
	deposito.name = "Deposito"
	_raiz.add_child(deposito)
	deposito.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	amigos = JanelaAmigos.new()
	amigos.name = "Amigos"
	_raiz.add_child(amigos)
	amigos.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	missoes = JanelaMissoes.new()
	missoes.name = "Missoes"
	_raiz.add_child(missoes)
	missoes.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	roleta = JanelaRoleta.new()
	roleta.name = "Roleta"
	rankings = JanelaRankings.new()
	rankings.name = "Rankings"
	season = JanelaSeason.new()
	season.name = "Season"
	premium = LojaPremium.new()
	premium.name = "Premium"
	opcoes = JanelaOpcoes.new()
	opcoes.name = "Opcoes"
	conta = JanelaConta.new()
	obra = JanelaObra.new()
	for janela: Control in [roleta, rankings, season, premium, opcoes, obra, conta]:
		_raiz.add_child(janela)
		janela.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Som de abrir e fechar em todas as janelas.
	for janela: Control in [loja, deposito, amigos, missoes, roleta, rankings, season, premium, opcoes, obra, conta]:
		janela.visibility_changed.connect(func() -> void: Som.tocar("abrir" if janela.visible else "fechar"))

	tutorial = PainelDoTutorial.new()
	tutorial.name = "Tutorial"
	_raiz.add_child(tutorial)
	_raiz.move_child(tutorial, _efeitos.get_index())

	_montar_faixa_da_visita()
	_montar_faixa_da_edicao()
	_montar_figura_no_ar()
	_montar_confirmacao()
	_montar_aviso()
	_montar_celebracao()

	# Por cima de tudo: o aviso de convidado e a tela de saída. A janela da
	# conta e a confirmação sobem junto, porque abrem a partir deles.
	saida = TelaDeSaida.new()
	_raiz.add_child(saida)
	saida.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	aviso_de_convidado = AvisoDeConvidado.new()
	_raiz.add_child(aviso_de_convidado)
	aviso_de_convidado.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_raiz.move_child(conta, -1)
	_raiz.move_child(_confirmacao, -1)

	_cursor_falso = TextureRect.new()
	_cursor_falso.name = "CursorFalso"
	_cursor_falso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor_falso.visible = false
	_raiz.add_child(_cursor_falso)

	_montar_modo_foto()


# --- O que a cena manda mostrar ---

## `dados` traz: moedas, gemas, nivel, xp, xp_para_subir, deposito e
## capacidade (0 quer dizer sem limite).
func atualizar_recursos(dados: Dictionary) -> void:
	var moedas := int(dados.get("moedas", 0))
	if _moedas_mostradas < 0 or not is_inside_tree():
		_definir_moedas_mostradas(moedas)
	elif moedas != _moedas_mostradas:
		# O número corre até o valor novo, em vez de pular.
		if _tween_das_moedas != null and _tween_das_moedas.is_valid():
			_tween_das_moedas.kill()
		_tween_das_moedas = create_tween()
		_tween_das_moedas.tween_method(_definir_moedas_mostradas, _moedas_mostradas, moedas, 0.5)
	_rotulo_gemas.text = Textos.numero_curto(int(dados.get("gemas", 0)))
	_rotulo_do_nivel.text = str(int(dados.get("nivel", 1)))
	var para_subir := maxi(1, int(dados.get("xp_para_subir", 1)))
	var xp := int(dados.get("xp", 0))
	_barra_de_xp.max_value = para_subir
	_barra_de_xp.value = xp
	_rotulo_do_xp.text = Textos.t("hud.xp", [xp, para_subir])
	var capacidade := int(dados.get("capacidade", 0))
	var guardado := int(dados.get("deposito", 0))
	_botao_do_deposito.definir_texto("%d/%d" % [guardado, capacidade] if capacidade > 0 else Textos.t("ferramentas.deposito"))
	_botao_do_deposito.tooltip_text = Textos.t("hud.deposito_dica", guardado)


## Uma entrada por cultura: {id, nome, sementes, colhido, foto (Texture2D ou nulo)}.
## `escolhida` é a semente da ferramenta Plantar.
func atualizar_culturas(culturas: Array, escolhida: String) -> void:
	_culturas = culturas
	_semente_escolhida = escolhida
	_reconstruir_seletor()


## Mostra o botão "Colher tudo" quando há tile maduro esperando.
func definir_colher_tudo(maduros: int) -> void:
	if _em_visita:
		_botao_colher_tudo.visible = false
		return
	_botao_colher_tudo.visible = maduros > 1 and not _em_edicao
	_botao_colher_tudo.text = Textos.t("ferramentas.colher_tudo_contagem", maduros)


## Destaca a ferramenta em uso na barra e mostra a dica dela. Dica vazia some.
func definir_ferramenta(nome: String, dica: String = "") -> void:
	for chave: String in _botoes_de_ferramenta:
		var botao: BotaoDeIcone = _botoes_de_ferramenta[chave]
		botao.ativo = chave == nome
	_rotulo_da_dica.text = dica
	_dica.visible = dica != "" and not _em_edicao
	_ferramenta_atual = nome
	_seletor.visible = nome == "plantar" and _culturas.size() > 1 and not _em_visita and not _em_edicao
	_atualizar_semente_na_mao()


## O selo de salvamento, ao lado dos recursos. `estado` é "salvo", "enviando",
## "sem_conexao", "servidor_com_problema" ou vazio (esconde: jogo só no aparelho, ou ainda sem resposta).
func definir_salvamento(estado: String, pendentes: int = 0) -> void:
	_estado_do_salvamento = estado
	_pilula_da_conexao.visible = estado != ""
	match estado:
		"salvo":
			_figura_da_conexao.texture = Estilo.icone("nuvem_ok")
			_rotulo_da_conexao.text = Textos.t("avisos.salvo")
		"enviando":
			_figura_da_conexao.texture = Estilo.icone("nuvem_enviando")
			_rotulo_da_conexao.text = Textos.t("avisos.enviando")
		"sem_conexao":
			_figura_da_conexao.texture = Estilo.icone("nuvem_sem")
			_rotulo_da_conexao.text = Textos.t("avisos.sem_conexao_com_fila", pendentes) if pendentes > 0 else Textos.t("avisos.sem_conexao")
		"servidor_com_problema":
			_figura_da_conexao.texture = Estilo.icone("nuvem_sem")
			_rotulo_da_conexao.text = Textos.t("avisos.servidor_com_problema_com_fila", pendentes) if pendentes > 0 else Textos.t("avisos.servidor_com_problema")


func estado_do_salvamento() -> String:
	return _estado_do_salvamento


## O botão da conta, no alto. `nome` vazio mostra "Conta"; `convidado` liga o
## ponto de atenção.
func definir_conta(visivel: bool, nome: String = "", convidado: bool = false) -> void:
	_pilula_da_conta.visible = visivel
	_rotulo_da_conta.text = Textos.t("conta.convidado") if convidado else (nome if nome != "" else Textos.t("conta.titulo"))
	_ponto_da_conta.visible = convidado


func texto_da_conta() -> String:
	return _rotulo_da_conta.text if _pilula_da_conta.visible else ""


## Mostra ou esconde o botão Amigos (o jogo só tem amigos com servidor).
func definir_amigos_visivel(visivel: bool) -> void:
	_botao_dos_amigos.visible = visivel


## Número no canto do botão Amigos: presentes, pedidos e ajudas por ver.
func definir_novidades(quantas: int) -> void:
	_rotulo_do_selo_dos_amigos.text = str(quantas)
	_selo_dos_amigos.visible = quantas > 0


## Mostra ou esconde o que só existe com servidor na Fase 3: os atalhos da
## roleta, dos rankings e da Season, e o "+" das Gemas.
func definir_premium_visivel(visivel: bool) -> void:
	_atalhos.visible = visivel
	_botao_das_gemas.visible = visivel


func premium_visivel() -> bool:
	return _atalhos.visible


## Número no canto do botão Season: recompensas do passe e missões prontas.
func definir_selo_da_season(quantas: int) -> void:
	_rotulo_do_selo_da_season.text = str(quantas)
	_selo_da_season.visible = quantas > 0


func selo_da_season() -> int:
	return int(_rotulo_do_selo_da_season.text) if _selo_da_season.visible else 0


## Número no canto do botão Missões: recompensas prontas para resgatar.
func definir_recompensas(quantas: int) -> void:
	_rotulo_do_selo_das_missoes.text = str(quantas)
	_selo_das_missoes.visible = quantas > 0


func recompensas_mostradas() -> int:
	return int(_rotulo_do_selo_das_missoes.text) if _selo_das_missoes.visible else 0


## Modo de edição: some a barra de ferramentas e aparece a faixa com o que
## fazer e os botões Girar, Guardar e Cancelar. Texto vazio sai do modo.
func definir_edicao(texto: String, pode_girar: bool = false, pode_guardar: bool = false) -> void:
	_em_edicao = texto != ""
	_rotulo_da_edicao.text = texto
	_faixa_da_edicao.visible = _em_edicao and not _em_visita
	_botao_girar.visible = pode_girar
	_botao_guardar.visible = pode_guardar
	_barra_de_ferramentas.visible = not _em_visita and not _em_edicao
	if _em_edicao:
		_seletor.visible = false
		_semente_na_mao.visible = false
		_botao_colher_tudo.visible = false
		_dica.visible = false


func em_edicao() -> bool:
	return _em_edicao


func texto_da_edicao() -> String:
	return _rotulo_da_edicao.text if _em_edicao else ""


func novidades_mostradas() -> int:
	return int(_rotulo_do_selo_dos_amigos.text) if _selo_dos_amigos.visible else 0


## Modo visita: some a barra de ferramentas e aparece a faixa com o nome do
## amigo, quantas regas restam e o botão de voltar. Texto vazio sai do modo.
func definir_visita(texto: String) -> void:
	_em_visita = texto != ""
	_rotulo_da_visita.text = texto
	_faixa_da_visita.visible = _em_visita
	_barra_de_ferramentas.visible = not _em_visita and not _em_edicao
	if _em_visita:
		_faixa_da_edicao.visible = false
		_seletor.visible = false
		_semente_na_mao.visible = false
		_botao_colher_tudo.visible = false
		_dica.visible = false


func em_visita() -> bool:
	return _em_visita


func texto_da_visita() -> String:
	return _rotulo_da_visita.text if _em_visita else ""


func texto_da_conexao() -> String:
	return _rotulo_da_conexao.text if _estado_do_salvamento in ["sem_conexao", "servidor_com_problema"] else ""


## O botão some sem sair do lugar, para a barra não andar debaixo do dedo.
func definir_cancelar_visivel(visivel: bool) -> void:
	_botao_cancelar.modulate.a = 1.0 if visivel else 0.0
	_botao_cancelar.disabled = not visivel
	_botao_cancelar.mouse_filter = Control.MOUSE_FILTER_STOP if visivel else Control.MOUSE_FILTER_IGNORE


## Aviso curto no alto da tela, que some sozinho.
## Mostra no botão qual é o modo da câmera agora.
func mostrar_modo_da_camera(seguindo: bool) -> void:
	if _botao_do_modo_da_camera == null:
		return
	_botao_do_modo_da_camera.definir_figura(Estilo.icone("camera_seguindo" if seguindo else "camera_livre"), 28.0)
	_botao_do_modo_da_camera.ativo = seguindo
	_botao_do_modo_da_camera.tooltip_text = Textos.t("camera.modo_seguindo" if seguindo else "camera.modo_livre")


## O botão que alterna o modo da câmera, para os testes.
func botao_do_modo_da_camera() -> BotaoDeIcone:
	return _botao_do_modo_da_camera


func mostrar_aviso(texto: String) -> void:
	if _tween_do_aviso != null and _tween_do_aviso.is_valid():
		_tween_do_aviso.kill()
	_rotulo_do_aviso.text = texto
	# O painel encolhe para o texto novo e volta para o meio da tela.
	_aviso.size = _aviso.get_combined_minimum_size()
	_aviso.position = Vector2((_raiz.size.x - _aviso.size.x) * 0.5, ALTURA_DO_AVISO)
	_aviso.modulate.a = 1.0
	_aviso.visible = true
	_tween_do_aviso = create_tween()
	_tween_do_aviso.tween_interval(2.4)
	_tween_do_aviso.tween_property(_aviso, "modulate:a", 0.0, 0.4)
	_tween_do_aviso.tween_callback(_aviso.hide)


## Abre a caixa de confirmação. A resposta sai em `respondeu_confirmacao`.
## `perigo` deixa o botão do sim vermelho (para o que não tem volta).
func pedir_confirmacao(titulo: String, texto: String, rotulo_do_sim: String, nome_do_icone: String = "excluir", perigo: bool = true) -> void:
	_icone_da_confirmacao.texture = Estilo.icone(nome_do_icone)
	var cor := Estilo.CORAL if perigo else Estilo.VERDE
	var labio := Estilo.CORAL_ESCURO if perigo else Estilo.VERDE_ESCURO
	_botao_confirmar.add_theme_stylebox_override("normal", Estilo.com_margem(Estilo.caixa(cor, 14, 4, labio), 20.0, 8.0))
	_botao_confirmar.add_theme_stylebox_override("hover", Estilo.com_margem(Estilo.caixa(cor.lightened(0.06), 14, 4, labio), 20.0, 8.0))
	_botao_confirmar.add_theme_stylebox_override("pressed", Estilo.com_margem(Estilo.caixa(cor.darkened(0.08), 14, 2, labio), 20.0, 8.0))
	_titulo_da_confirmacao.text = titulo
	_texto_da_confirmacao.text = texto
	_botao_confirmar.text = rotulo_do_sim
	_confirmacao.visible = true


func confirmacao_aberta() -> bool:
	return _confirmacao.visible


## Mesmo efeito de tocar num dos botões da confirmação. A demonstração usa isso.
func responder_confirmacao(aceitou: bool) -> void:
	if not _confirmacao.visible:
		return
	_confirmacao.visible = false
	respondeu_confirmacao.emit(aceitou)


## Verdadeiro enquanto a loja, o depósito ou a confirmação cobrem o jogo.
func tem_janela_aberta() -> bool:
	return loja.aberta() or deposito.aberta() or amigos.aberta() or missoes.aberta() or _confirmacao.visible \
			or roleta.aberta() or rankings.aberta() or season.aberta() or premium.aberta() or opcoes.aberta() \
			or conta.aberta() or aviso_de_convidado.aberta() or saida.aberta() or obra.aberta()


## Tecla Esc: fecha só a janela que está por cima de todas, como o X dela, e
## diz se havia alguma. Sem janela aberta devolve falso e a cena decide o que
## o Esc faz (largar a semente, sair da ferramenta).
##
## A ordem vem da árvore: o último filho visível de `_raiz` é o que aparece na
## frente. Casos especiais:
## - confirmação: responde "não";
## - aviso de convidado: nos detalhes volta ao resumo, no resumo continua como
##   convidado (o mesmo que o botão Continuar);
## - tela de saída (Entrar ou Jogar como convidado): não faz nada, porque as
##   duas saídas dela mexem na sessão e precisam de um toque de verdade;
## - janela que se segura aberta (a roleta durante um anúncio): fica aberta,
##   mas o Esc não passa para o jogo.
func fechar_janela_de_cima() -> bool:
	for indice in range(_raiz.get_child_count() - 1, -1, -1):
		var janela := _raiz.get_child(indice) as Control
		if janela == null or not janela.visible:
			continue
		if janela == _confirmacao:
			responder_confirmacao(false)
			return true
		if janela == saida:
			return true
		if janela == aviso_de_convidado:
			if aviso_de_convidado.nos_detalhes():
				aviso_de_convidado.mostrar_resumo()
			else:
				aviso_de_convidado.continuar()
			return true
		if janela in [loja, deposito, amigos, missoes, roleta, rankings, season, premium, opcoes, obra, conta]:
			janela.call("fechar")
			return true
	return false


## Desenha um cursor na tela, para a gravação da demonstração, que não tem mouse.
## `ponta` é o ponto do desenho que fica em cima de `posicao`. Textura nula some.
func definir_cursor_falso(textura: Texture2D, posicao: Vector2 = Vector2.ZERO, ponta: Vector2 = Vector2.ZERO) -> void:
	_cursor_falso.visible = textura != null
	if textura != null:
		_cursor_falso.texture = textura
		_cursor_falso.size = textura.get_size()
		_cursor_falso.position = posicao - ponta


# --- Montagem ---

func _montar_recursos() -> void:
	var linha := HBoxContainer.new()
	linha.name = "Recursos"
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_theme_constant_override("separation", 10)
	# Duas linhas no canto: os recursos e, embaixo, a conta e o salvamento.
	var topo := VBoxContainer.new()
	topo.name = "Topo"
	topo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	topo.add_theme_constant_override("separation", 8)
	_raiz.add_child(topo)
	topo.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 16)
	topo.add_child(linha)
	var linha_da_conta := HBoxContainer.new()
	linha_da_conta.name = "ContaESalvamento"
	linha_da_conta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha_da_conta.add_theme_constant_override("separation", 10)
	topo.add_child(linha_da_conta)

	# Nível: a estrela com o número e, ao lado, a barra de XP.
	var estilo := Estilo.caixa(Estilo.CREME, 22, 3)
	estilo.content_margin_left = 8.0
	estilo.content_margin_right = 14.0
	estilo.content_margin_top = 5.0
	estilo.content_margin_bottom = 8.0
	var pilula := Estilo.painel(estilo)
	pilula.name = "Nivel"
	pilula.tooltip_text = Textos.t("hud.nivel_dica")
	linha.add_child(pilula)
	var conteudo := HBoxContainer.new()
	conteudo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	conteudo.add_theme_constant_override("separation", 8)
	pilula.add_child(conteudo)
	var estrela := Estilo.imagem(Estilo.icone("estrela"), 34.0)
	conteudo.add_child(estrela)
	var coluna := VBoxContainer.new()
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.alignment = BoxContainer.ALIGNMENT_CENTER
	coluna.add_theme_constant_override("separation", 1)
	conteudo.add_child(coluna)
	var linha_do_nivel := HBoxContainer.new()
	linha_do_nivel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha_do_nivel.add_theme_constant_override("separation", 8)
	coluna.add_child(linha_do_nivel)
	linha_do_nivel.add_child(Estilo.rotulo(Textos.t("hud.nivel"), 15, Estilo.MARROM, true))
	_rotulo_do_nivel = Estilo.rotulo("1", 19, Estilo.MARROM_ESCURO, true)
	_rotulo_do_nivel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha_do_nivel.add_child(_rotulo_do_nivel)
	_rotulo_do_xp = Estilo.rotulo(Textos.t("hud.xp_inicial"), 13, Estilo.CINZA, true)
	linha_do_nivel.add_child(_rotulo_do_xp)
	_barra_de_xp = ProgressBar.new()
	_barra_de_xp.show_percentage = false
	_barra_de_xp.custom_minimum_size = Vector2(132.0, 10.0)
	_barra_de_xp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_barra_de_xp.add_theme_stylebox_override("background", Estilo.caixa(Estilo.CREME_ESCURO, 5))
	_barra_de_xp.add_theme_stylebox_override("fill", Estilo.caixa(Color("f2b544"), 5))
	coluna.add_child(_barra_de_xp)

	_rotulo_moedas = _criar_recurso(linha, "moeda", Textos.t("comum.moedinhas"))
	_pilula_de_moedas = _rotulo_moedas.get_parent().get_parent()
	_rotulo_gemas = _criar_recurso(linha, "gema", Textos.t("comum.gemas"))
	# O "+" ao lado das Gemas abre a loja de Gemas. Só aparece com servidor.
	_botao_das_gemas = BotaoDeIcone.new("mais", "", 36.0, 20.0)
	_botao_das_gemas.name = "BotaoDasGemas"
	_botao_das_gemas.tooltip_text = Textos.t("hud.gemas_dica")
	_botao_das_gemas.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_botao_das_gemas.visible = false
	_botao_das_gemas.pressed.connect(func() -> void: pediu_gemas.emit())
	(_rotulo_gemas.get_parent() as Control).add_child(_botao_das_gemas)
	(_rotulo_gemas.get_parent() as Control).mouse_filter = Control.MOUSE_FILTER_PASS

	# Selo de salvamento (ao lado da conta): diz se o progresso já chegou ao
	# servidor. Tocar abre a conta.
	# A conta: quem está jogando. Convidado ganha um ponto de atenção.
	var pilula_da_conta := _criar_pilula_de_toque(linha_da_conta, "BotaoDaConta", "conta", 28.0, Textos.t("hud.conta_dica"))
	_pilula_da_conta = pilula_da_conta[0]
	_rotulo_da_conta = pilula_da_conta[2]
	_rotulo_da_conta.text = Textos.t("conta.titulo")
	_pilula_da_conta.visible = false
	var ponto := Panel.new()
	ponto.name = "Ponto"
	ponto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ponto.custom_minimum_size = Vector2(12.0, 12.0)
	ponto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ponto.add_theme_stylebox_override("panel", Estilo.caixa(Estilo.CORAL, 6))
	ponto.visible = false
	(_rotulo_da_conta.get_parent() as Control).add_child(ponto)
	_ponto_da_conta = ponto

	var selo := _criar_pilula_de_toque(linha_da_conta, "Conexao", "nuvem_ok", 26.0, Textos.t("hud.salvamento_dica"))
	_pilula_da_conexao = selo[0]
	_figura_da_conexao = selo[1]
	_rotulo_da_conexao = selo[2]
	_pilula_da_conexao.visible = false


## Pílula do alto que se toca (abre a conta): devolve [pílula, figura, rótulo].
func _criar_pilula_de_toque(pai: Control, nome: String, icone: String, lado: float, dica: String) -> Array:
	var estilo := Estilo.caixa(Estilo.CREME, 22, 3)
	estilo.content_margin_left = 10.0
	estilo.content_margin_right = 14.0
	estilo.content_margin_top = 4.0
	estilo.content_margin_bottom = 7.0
	var pilula := Estilo.painel(estilo)
	pilula.name = nome
	pilula.tooltip_text = dica
	pilula.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pilula.mouse_filter = Control.MOUSE_FILTER_STOP
	pilula.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pilula.gui_input.connect(func(evento: InputEvent) -> void:
		var botao := evento as InputEventMouseButton
		if botao != null and not botao.pressed and botao.button_index == MOUSE_BUTTON_LEFT:
			pediu_conta.emit())
	pai.add_child(pilula)
	var conteudo := HBoxContainer.new()
	conteudo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	conteudo.add_theme_constant_override("separation", 6)
	pilula.add_child(conteudo)
	var figura := Estilo.imagem(Estilo.icone(icone), lado)
	conteudo.add_child(figura)
	var rotulo := Estilo.rotulo("", 14, Estilo.MARROM, true)
	conteudo.add_child(rotulo)
	return [pilula, figura, rotulo]


## Os atalhos da Fase 3, no alto à direita: roleta, rankings e Season. Só
## aparecem quando o jogo está ligado ao servidor.
func _montar_atalhos() -> void:
	_atalhos = VBoxContainer.new()
	_atalhos.name = "Atalhos"
	_atalhos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_atalhos.add_theme_constant_override("separation", 8)
	_atalhos.visible = false
	_raiz.add_child(_atalhos)
	_atalhos.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_atalhos.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	for item: Array in [
		["roleta", "ferramentas.roleta", pediu_roleta, "BotaoDaRoleta"],
		["trofeu", "ferramentas.rankings", pediu_rankings, "BotaoDosRankings"],
		["passe", "ferramentas.season", pediu_season, "BotaoDaSeason"],
	]:
		var botao := BotaoDeIcone.new(String(item[0]), Textos.t(String(item[1])), 68.0, 36.0)
		botao.name = String(item[3])
		var sinal: Signal = item[2]
		botao.pressed.connect(func() -> void: sinal.emit())
		_atalhos.add_child(botao)
		if String(item[0]) == "passe":
			_selo_da_season = Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.CORAL, 11), 7.0, 1.0))
			_selo_da_season.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_selo_da_season.visible = false
			botao.add_child(_selo_da_season)
			_selo_da_season.position = Vector2(-8.0, -6.0)
			_rotulo_do_selo_da_season = Estilo.rotulo("", 13, Color.WHITE, true)
			_selo_da_season.add_child(_rotulo_do_selo_da_season)


func _definir_moedas_mostradas(valor: int) -> void:
	_moedas_mostradas = valor
	_rotulo_moedas.text = Textos.numero_curto(valor)


func _criar_recurso(pai: Control, nome_do_icone: String, dica: String) -> Label:
	var estilo := Estilo.caixa(Estilo.CREME, 22, 3)
	estilo.content_margin_left = 8.0
	estilo.content_margin_right = 16.0
	estilo.content_margin_top = 5.0
	estilo.content_margin_bottom = 8.0
	var pilula := Estilo.painel(estilo)
	pilula.tooltip_text = dica
	pilula.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pai.add_child(pilula)
	var linha := HBoxContainer.new()
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_theme_constant_override("separation", 8)
	pilula.add_child(linha)
	linha.add_child(Estilo.imagem(Estilo.icone(nome_do_icone), 30.0))
	var rotulo := Estilo.rotulo("0", 20, Estilo.MARROM, true)
	rotulo.custom_minimum_size.x = 26.0
	linha.add_child(rotulo)
	return rotulo


func _montar_camera() -> void:
	var grade := GridContainer.new()
	grade.name = "Camera"
	grade.columns = 2
	grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grade.add_theme_constant_override("h_separation", 8)
	grade.add_theme_constant_override("v_separation", 8)
	_raiz.add_child(grade)
	grade.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grade.grow_vertical = Control.GROW_DIRECTION_BEGIN
	grade.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	for item: Array in CAMERA:
		var acao := String(item[0])
		var botao := BotaoDeIcone.new(String(item[1]), "", 48.0, 28.0)
		botao.tooltip_text = Textos.t(String(item[2]))
		botao.pressed.connect(func() -> void: pediu_camera.emit(acao))
		grade.add_child(botao)
		if acao == "modo":
			botao.name = "BotaoDoModoDaCamera"
			_botao_do_modo_da_camera = botao
	# Opções (som e tutorial) no fim da grade da câmera, sempre à mão.
	var botao_das_opcoes := BotaoDeIcone.new("opcoes", "", 48.0, 30.0)
	botao_das_opcoes.name = "BotaoDasOpcoes"
	botao_das_opcoes.tooltip_text = Textos.t("opcoes.titulo")
	botao_das_opcoes.pressed.connect(func() -> void: pediu_opcoes.emit())
	grade.add_child(botao_das_opcoes)
	_botao_das_opcoes = botao_das_opcoes


func _montar_ferramentas() -> void:
	# Coluna de baixo: a dica da ferramenta em uso e, embaixo dela, a barra.
	var coluna := VBoxContainer.new()
	coluna.name = "Ferramentas"
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.alignment = BoxContainer.ALIGNMENT_END
	coluna.add_theme_constant_override("separation", 10)
	_raiz.add_child(coluna)
	coluna.grow_horizontal = Control.GROW_DIRECTION_BOTH
	coluna.grow_vertical = Control.GROW_DIRECTION_BEGIN
	coluna.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 14)

	_montar_semente_na_mao(coluna)

	_dica = Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.MARROM_ESCURO, 18), 18.0, 8.0))
	_dica.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dica.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_dica.visible = false
	coluna.add_child(_dica)
	_rotulo_da_dica = Estilo.rotulo("", 17, Estilo.TOLDO_CLARO)
	_dica.add_child(_rotulo_da_dica)

	_seletor = HBoxContainer.new()
	_seletor.name = "SeletorDeSementes"
	_seletor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seletor.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_seletor.add_theme_constant_override("separation", 8)
	_seletor.visible = false
	coluna.add_child(_seletor)

	_botao_colher_tudo = Estilo.botao_de_texto(Textos.t("ferramentas.colher_tudo"), Estilo.VERDE, Estilo.VERDE_ESCURO, Color.WHITE)
	_botao_colher_tudo.name = "ColherTudo"
	_botao_colher_tudo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_botao_colher_tudo.icon = Estilo.icone("foice")
	_botao_colher_tudo.add_theme_constant_override("icon_max_width", 26)
	_botao_colher_tudo.tooltip_text = Textos.t("ferramentas.colher_tudo_dica")
	_botao_colher_tudo.visible = false
	_botao_colher_tudo.pressed.connect(func() -> void: pediu_colher_tudo.emit())
	coluna.add_child(_botao_colher_tudo)

	var barra := HBoxContainer.new()
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barra.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	barra.add_theme_constant_override("separation", 10)
	coluna.add_child(barra)

	for item: Array in FERRAMENTAS:
		var nome := String(item[0])
		var botao := BotaoDeIcone.new(String(item[1]), Textos.t(String(item[2])), 76.0, 42.0)
		botao.pressed.connect(func() -> void: pediu_ferramenta.emit(nome))
		barra.add_child(botao)
		_botoes_de_ferramenta[nome] = botao

	var espaco := Control.new()
	espaco.custom_minimum_size.x = 8.0
	espaco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barra.add_child(espaco)

	_botao_do_deposito = BotaoDeIcone.new("deposito", Textos.t("ferramentas.deposito"), 76.0, 42.0)
	_botao_do_deposito.name = "BotaoDoDeposito"
	_botao_do_deposito.pressed.connect(func() -> void: pediu_deposito.emit())
	barra.add_child(_botao_do_deposito)

	_botao_da_loja = BotaoDeIcone.new("loja", Textos.t("ferramentas.loja"), 76.0, 42.0)
	_botao_da_loja.name = "BotaoDaLoja"
	_botao_da_loja.pressed.connect(func() -> void: pediu_loja.emit())
	barra.add_child(_botao_da_loja)

	_botao_das_missoes = BotaoDeIcone.new("estrela", Textos.t("ferramentas.missoes"), 76.0, 42.0)
	_botao_das_missoes.name = "BotaoDasMissoes"
	_botao_das_missoes.pressed.connect(func() -> void: pediu_missoes.emit())
	barra.add_child(_botao_das_missoes)
	_selo_das_missoes = Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.CORAL, 11), 7.0, 1.0))
	_selo_das_missoes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_selo_das_missoes.visible = false
	_botao_das_missoes.add_child(_selo_das_missoes)
	_selo_das_missoes.position = Vector2(50.0, -6.0)
	_rotulo_do_selo_das_missoes = Estilo.rotulo("", 13, Color.WHITE, true)
	_selo_das_missoes.add_child(_rotulo_do_selo_das_missoes)

	# Amigos: só aparece quando o jogo está ligado ao servidor.
	_botao_dos_amigos = BotaoDeIcone.new("amigos", Textos.t("ferramentas.amigos"), 76.0, 42.0)
	_botao_dos_amigos.name = "BotaoDosAmigos"
	_botao_dos_amigos.visible = false
	_botao_dos_amigos.pressed.connect(func() -> void: pediu_amigos.emit())
	barra.add_child(_botao_dos_amigos)
	_selo_dos_amigos = Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.CORAL, 11), 7.0, 1.0))
	_selo_dos_amigos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_selo_dos_amigos.visible = false
	_botao_dos_amigos.add_child(_selo_dos_amigos)
	_selo_dos_amigos.position = Vector2(50.0, -6.0)
	_rotulo_do_selo_dos_amigos = Estilo.rotulo("", 13, Color.WHITE, true)
	_selo_dos_amigos.add_child(_rotulo_do_selo_dos_amigos)
	_barra_de_ferramentas = barra

	_botao_cancelar = BotaoDeIcone.new("fechar", Textos.t("ferramentas.cancelar"), 76.0, 34.0)
	_botao_cancelar.tooltip_text = Textos.t("ferramentas.cancelar_dica")
	_botao_cancelar.pressed.connect(func() -> void: pediu_cancelar.emit())
	barra.add_child(_botao_cancelar)
	definir_cancelar_visivel(false)


## Indicador da semente na mão: foto da planta, nome, quantas sementes sobram
## e um X para largar. Aparece sempre que a ferramenta Plantar está em uso, com
## mouse ou com toque, para ficar claro o que o próximo toque vai plantar.
func _montar_semente_na_mao(coluna: VBoxContainer) -> void:
	var estilo := Estilo.com_margem(Estilo.caixa(Estilo.CREME, 26, 4, Estilo.VERDE_ESCURO), 10.0, 6.0)
	estilo.border_color = Estilo.VERDE
	estilo.border_width_left = 3
	estilo.border_width_top = 3
	estilo.border_width_right = 3
	_semente_na_mao = Estilo.painel(estilo)
	_semente_na_mao.name = "SementeNaMao"
	_semente_na_mao.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_semente_na_mao.mouse_filter = Control.MOUSE_FILTER_STOP
	_semente_na_mao.visible = false
	coluna.add_child(_semente_na_mao)

	var linha := HBoxContainer.new()
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_theme_constant_override("separation", 10)
	_semente_na_mao.add_child(linha)

	# A foto fica num disco verde-claro, para destacar do fundo creme.
	var disco := Estilo.painel(Estilo.caixa(Estilo.VERDE_CLARO, 26))
	disco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disco.custom_minimum_size = Vector2(52.0, 52.0)
	linha.add_child(disco)
	_figura_da_semente_na_mao = Estilo.imagem(Estilo.icone("semente"), 48.0)
	disco.add_child(_figura_da_semente_na_mao)

	var textos := VBoxContainer.new()
	textos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	textos.alignment = BoxContainer.ALIGNMENT_CENTER
	textos.add_theme_constant_override("separation", -2)
	linha.add_child(textos)
	textos.add_child(Estilo.rotulo(Textos.t("hud.plantando"), 14, Estilo.VERDE_TEXTO, true))
	_nome_da_semente_na_mao = Estilo.rotulo("", 20, Estilo.MARROM_ESCURO, true)
	textos.add_child(_nome_da_semente_na_mao)

	_selo_da_contagem = Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.VERDE, 12), 10.0, 3.0))
	_selo_da_contagem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_selo_da_contagem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(_selo_da_contagem)
	_contagem_da_semente_na_mao = Estilo.rotulo("", 15, Color.WHITE, true)
	_selo_da_contagem.add_child(_contagem_da_semente_na_mao)

	var largar := BotaoDeIcone.new("fechar", "", 44.0, 24.0)
	largar.name = "LargarSemente"
	largar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	largar.tooltip_text = Textos.t("hud.largar_semente_dica")
	largar.pressed.connect(func() -> void: pediu_largar_semente.emit())
	linha.add_child(largar)


func _atualizar_semente_na_mao() -> void:
	if _semente_na_mao == null:
		return
	var cultura := {}
	for item: Dictionary in _culturas:
		if String(item["id"]) == _semente_escolhida:
			cultura = item
	_semente_na_mao.visible = _ferramenta_atual == "plantar" and not cultura.is_empty() \
			and not _em_visita and not _em_edicao
	if cultura.is_empty():
		return
	var foto: Texture2D = cultura.get("foto")
	_figura_da_semente_na_mao.texture = foto if foto != null else Estilo.icone("semente")
	_nome_da_semente_na_mao.text = String(cultura["nome"])
	var sementes := int(cultura["sementes"])
	if sementes <= 0:
		_contagem_da_semente_na_mao.text = Textos.t("hud.sem_sementes")
	elif sementes == 1:
		_contagem_da_semente_na_mao.text = Textos.t("formas.semente_um")
	else:
		_contagem_da_semente_na_mao.text = Textos.t("formas.semente_varias", sementes)
	_selo_da_contagem.add_theme_stylebox_override("panel", Estilo.com_margem(Estilo.caixa(Estilo.VERDE if sementes > 0 else Estilo.CORAL, 12), 10.0, 3.0))


## O que o indicador da semente mostra, ou texto vazio se ele está escondido.
## Os testes usam isso.
func texto_da_semente_na_mao() -> String:
	if _semente_na_mao == null or not _semente_na_mao.visible:
		return ""
	return "%s · %s" % [_nome_da_semente_na_mao.text, _contagem_da_semente_na_mao.text]


## Um botão por cultura com a foto da planta madura, o nome e quantas
## sementes sobram. A semente escolhida fica verde. Sem semente, o botão
## continua tocável: a recusa explica que falta comprar.
func _reconstruir_seletor() -> void:
	var ids: Array[String] = []
	for cultura: Dictionary in _culturas:
		ids.append(String(cultura["id"]))
	if ",".join(ids) != ",".join(_botoes_de_semente.keys()):
		for filho in _seletor.get_children():
			filho.queue_free()
		_botoes_de_semente.clear()
		for id in ids:
			var botao := BotaoDeIcone.new("semente", id, 86.0, 40.0)
			botao.name = "Semente_" + id
			botao.pressed.connect(func() -> void: pediu_semente.emit(id))
			botao.gui_input.connect(_ao_mexer_na_semente.bind(id, botao))
			_seletor.add_child(botao)
			_botoes_de_semente[id] = botao
	for cultura: Dictionary in _culturas:
		var id := String(cultura["id"])
		var botao: BotaoDeIcone = _botoes_de_semente[id]
		var foto: Texture2D = cultura.get("foto")
		var sementes := int(cultura["sementes"])
		botao.definir_figura(foto if foto != null else Estilo.icone("semente"), 40.0)
		botao.definir_texto(Textos.t("hud.semente_rotulo", [String(cultura["nome"]), sementes]))
		botao.tooltip_text = Textos.t("hud.semente_dica", [String(cultura["nome"]), sementes])
		botao.ativo = id == _semente_escolhida
		botao.modulate.a = 1.0 if sementes > 0 or botao.ativo else 0.6
	_seletor.visible = _ferramenta_atual == "plantar" and _culturas.size() > 1
	_atualizar_semente_na_mao()


## Arrastar a semente: o aperto começa no botão dela, e a figura segue o dedo
## até os tiles. Um arrasto curto continua valendo como toque no botão.
func _ao_mexer_na_semente(evento: InputEvent, id: String, botao: Control) -> void:
	var clique := evento as InputEventMouseButton
	if clique != null and clique.button_index == MOUSE_BUTTON_LEFT:
		if clique.pressed:
			_aperto_na_semente = clique.global_position
			_semente_no_ar = ""
		elif _semente_no_ar != "":
			var cultura := _semente_no_ar
			_semente_no_ar = ""
			_figura_no_ar.visible = false
			soltou_semente.emit(cultura, clique.global_position)
		return
	var movimento := evento as InputEventMouseMotion
	if movimento == null or (movimento.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
		return
	if _semente_no_ar == "" and movimento.global_position.distance_to(_aperto_na_semente) > LIMIAR_DO_ARRASTO:
		_semente_no_ar = id
		_figura_no_ar.texture = (botao as BotaoDeIcone).figura()
		_figura_no_ar.visible = true
	if _semente_no_ar != "":
		_figura_no_ar.position = movimento.global_position - _figura_no_ar.size * 0.5
		arrastou_semente.emit(_semente_no_ar, movimento.global_position)


func arrastando_semente() -> bool:
	return _semente_no_ar != ""


func _montar_figura_no_ar() -> void:
	_figura_no_ar = Estilo.imagem(Estilo.icone("semente"), 64.0)
	_figura_no_ar.name = "SementeNoAr"
	_figura_no_ar.visible = false
	_figura_no_ar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_figura_no_ar.size = Vector2(64.0, 64.0)
	_raiz.add_child(_figura_no_ar)


func _montar_faixa_da_visita() -> void:
	_faixa_da_visita = Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.CREME, 22, 4), 18.0, 8.0))
	_faixa_da_visita.name = "FaixaDaVisita"
	_faixa_da_visita.visible = false
	_raiz.add_child(_faixa_da_visita)
	_faixa_da_visita.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_faixa_da_visita.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_faixa_da_visita.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 16)
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 14)
	_faixa_da_visita.add_child(linha)
	linha.add_child(Estilo.imagem(Estilo.icone("regador"), 40.0))
	_rotulo_da_visita = Estilo.rotulo("", 18, Estilo.MARROM_ESCURO, true)
	linha.add_child(_rotulo_da_visita)
	var voltar := Estilo.botao_de_texto(Textos.t("visita.voltar"), Estilo.VERDE, Estilo.VERDE_ESCURO, Color.WHITE)
	voltar.name = "Voltar"
	voltar.pressed.connect(func() -> void: pediu_voltar_da_visita.emit())
	linha.add_child(voltar)


func _montar_faixa_da_edicao() -> void:
	_faixa_da_edicao = Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.CREME, 22, 4), 18.0, 8.0))
	_faixa_da_edicao.name = "FaixaDaEdicao"
	_faixa_da_edicao.visible = false
	_raiz.add_child(_faixa_da_edicao)
	_faixa_da_edicao.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_faixa_da_edicao.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_faixa_da_edicao.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 16)
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 12)
	_faixa_da_edicao.add_child(linha)
	linha.add_child(Estilo.imagem(Estilo.icone("mover"), 40.0))
	_rotulo_da_edicao = Estilo.rotulo("", 17, Estilo.MARROM_ESCURO, true)
	linha.add_child(_rotulo_da_edicao)
	_botao_girar = Estilo.botao_de_texto(Textos.t("edicao.girar"), Estilo.SOL, Estilo.SOL_ESCURO, Estilo.MARROM_ESCURO)
	_botao_girar.name = "Girar"
	_botao_girar.tooltip_text = Textos.t("edicao.girar_dica")
	_botao_girar.pressed.connect(func() -> void: pediu_girar.emit())
	linha.add_child(_botao_girar)
	_botao_guardar = Estilo.botao_de_texto(Textos.t("edicao.guardar"), Estilo.CREME_ESCURO, Estilo.AREIA, Estilo.MARROM_ESCURO)
	_botao_guardar.name = "Guardar"
	_botao_guardar.tooltip_text = Textos.t("edicao.guardar_dica")
	_botao_guardar.pressed.connect(func() -> void: pediu_guardar.emit())
	linha.add_child(_botao_guardar)
	var sair := Estilo.botao_de_texto(Textos.t("edicao.sair"), Estilo.VERDE, Estilo.VERDE_ESCURO, Color.WHITE)
	sair.name = "Sair"
	sair.pressed.connect(func() -> void: pediu_sair_da_edicao.emit())
	linha.add_child(sair)


func _montar_aviso() -> void:
	_aviso = Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.CREME, 20, 4), 22.0, 10.0))
	_aviso.name = "Aviso"
	_aviso.visible = false
	_aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(_aviso)
	_aviso.position = Vector2(0.0, ALTURA_DO_AVISO)
	_rotulo_do_aviso = Estilo.rotulo("", 20, Estilo.MARROM_ESCURO, true)
	_rotulo_do_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso.add_child(_rotulo_do_aviso)


func _montar_confirmacao() -> void:
	_confirmacao = Control.new()
	_confirmacao.name = "Confirmacao"
	_confirmacao.visible = false
	_raiz.add_child(_confirmacao)
	_confirmacao.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# O véu segura os toques: enquanto a pergunta está aberta, nada atrás responde.
	var veu := ColorRect.new()
	veu.color = Estilo.VEU
	veu.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirmacao.add_child(veu)
	veu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var centro := CenterContainer.new()
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_confirmacao.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var painel := Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.CREME, 26, 6), 28.0, 24.0))
	painel.custom_minimum_size.x = 460.0
	centro.add_child(painel)

	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 14)
	painel.add_child(coluna)

	var cabecalho := HBoxContainer.new()
	cabecalho.add_theme_constant_override("separation", 12)
	coluna.add_child(cabecalho)
	_icone_da_confirmacao = Estilo.imagem(Estilo.icone("excluir"), 44.0)
	cabecalho.add_child(_icone_da_confirmacao)
	_titulo_da_confirmacao = Estilo.rotulo("", 24, Estilo.MARROM_ESCURO, true)
	cabecalho.add_child(_titulo_da_confirmacao)

	_texto_da_confirmacao = Estilo.rotulo("", 18, Estilo.CINZA)
	_texto_da_confirmacao.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto_da_confirmacao.custom_minimum_size.x = 404.0
	coluna.add_child(_texto_da_confirmacao)

	var botoes := HBoxContainer.new()
	botoes.alignment = BoxContainer.ALIGNMENT_END
	botoes.add_theme_constant_override("separation", 12)
	coluna.add_child(botoes)
	var botao_nao := Estilo.botao_de_texto(Textos.t("confirmacao.cancelar"), Estilo.CREME_ESCURO, Estilo.AREIA, Estilo.MARROM)
	botao_nao.pressed.connect(responder_confirmacao.bind(false))
	botoes.add_child(botao_nao)
	_botao_confirmar = Estilo.botao_de_texto(Textos.t("confirmacao.excluir"), Estilo.CORAL, Estilo.CORAL_ESCURO, Color.WHITE)
	_botao_confirmar.pressed.connect(responder_confirmacao.bind(true))
	botoes.add_child(_botao_confirmar)


# --- Dica da primeira sessão ---

## Balão curto que aponta para `ponto` (em pixels da tela), no cenário ou num
## botão. Fica acima do ponto, com a seta para baixo, e balança de leve.
func mostrar_dica(texto: String, ponto: Vector2) -> void:
	if texto != _texto_do_balao:
		_texto_do_balao = texto
		_rotulo_do_balao.text = texto
		_balao.size = Vector2.ZERO
		_balao.modulate.a = 0.0
		create_tween().tween_property(_balao, "modulate:a", 1.0, 0.25)
	_balao.visible = true
	_balao.size = _balao.get_combined_minimum_size()
	var balanco := sin(_tempo * 3.2) * 4.0
	var topo := ponto.y - _balao.size.y - 18.0 + balanco
	# Sem espaço acima (um botão do alto da tela): o balão vai embaixo, com a
	# seta para cima.
	var embaixo := topo < 8.0
	if embaixo:
		topo = ponto.y + 18.0 - balanco
	var esquerda := clampf(ponto.x - _balao.size.x * 0.5, 8.0, maxf(8.0, _raiz.size.x - _balao.size.x - 8.0))
	_balao.position = Vector2(esquerda, maxf(8.0, topo))
	var x_da_seta := clampf(ponto.x - esquerda, 18.0, _balao.size.x - 18.0)
	if embaixo:
		_seta_do_balao.polygon = PackedVector2Array([Vector2(-11.0, 0.0), Vector2(11.0, 0.0), Vector2(0.0, -13.0)])
		_seta_do_balao.position = Vector2(x_da_seta, 2.0)
	else:
		_seta_do_balao.polygon = PackedVector2Array([Vector2(-11.0, 0.0), Vector2(11.0, 0.0), Vector2(0.0, 13.0)])
		_seta_do_balao.position = Vector2(x_da_seta, _balao.size.y - 2.0)


func esconder_dica() -> void:
	_balao.visible = false
	_texto_do_balao = ""


## Texto do balão da dica, ou vazio se ele está escondido.
func texto_da_dica() -> String:
	return _texto_do_balao if _balao.visible else ""


## Ponto do alto de um botão da barra, para a dica apontar para ele. `nome` é
## o de uma ferramenta, "deposito" ou "loja".
func ponto_do_botao(nome: String) -> Vector2:
	var botao := _botao(nome)
	if botao == null:
		return _raiz.size * 0.5
	var retangulo := botao.get_global_rect()
	return Vector2(retangulo.position.x + retangulo.size.x * 0.5, retangulo.position.y + 4.0)


func _botao(nome: String) -> Control:
	match nome:
		"deposito":
			return _botao_do_deposito
		"loja":
			return _botao_da_loja
		"missoes":
			return _botao_das_missoes
		"moedas":
			return _pilula_de_moedas
		"colher_tudo":
			return _botao_colher_tudo
		"opcoes":
			return _botao_das_opcoes
		"roleta", "rankings", "season":
			return _atalhos.get_node_or_null({"roleta": "BotaoDaRoleta", "rankings": "BotaoDosRankings", "season": "BotaoDaSeason"}[nome]) as Control
	return _botoes_de_ferramenta.get(nome)


func _montar_balao() -> void:
	_balao = Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.MARROM_ESCURO, 16), 16.0, 9.0))
	_balao.name = "DicaDaPrimeiraSessao"
	_balao.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_balao.visible = false
	_raiz.add_child(_balao)
	_rotulo_do_balao = Estilo.rotulo("", 18, Estilo.TOLDO_CLARO, true)
	_balao.add_child(_rotulo_do_balao)
	_seta_do_balao = Polygon2D.new()
	_seta_do_balao.polygon = PackedVector2Array([Vector2(-11.0, 0.0), Vector2(11.0, 0.0), Vector2(0.0, 13.0)])
	_seta_do_balao.color = Estilo.MARROM_ESCURO
	_balao.add_child(_seta_do_balao)


func _process(delta: float) -> void:
	_tempo += delta
	# Uma janela que abre sozinha no modo foto (aviso de convidado, sessão
	# vencida, subida de nível) não pode ficar escondida: a interface volta.
	if _modo_foto and tem_janela_aberta():
		sair_do_modo_foto()


# --- Recompensas ---

## Popup acima do tile colhido: a foto do produto com a quantidade e o XP.
## Sobe um pouco e some sozinho.
func mostrar_recompensa(ponto: Vector2, foto: Texture2D, quantidade: int, xp: int) -> void:
	var popup := Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.CREME, 18, 3), 12.0, 6.0))
	popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var linha := HBoxContainer.new()
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_theme_constant_override("separation", 6)
	popup.add_child(linha)
	linha.add_child(Estilo.imagem(foto if foto != null else Estilo.icone("milho"), 30.0))
	linha.add_child(Estilo.rotulo("+%d" % quantidade, 20, Estilo.MARROM_ESCURO, true))
	if xp > 0:
		linha.add_child(Estilo.imagem(Estilo.icone("estrela"), 24.0))
		linha.add_child(Estilo.rotulo(Textos.t("hud.recompensa_xp", xp), 18, Estilo.MARROM, true))
	_efeitos.add_child(popup)
	popup.size = popup.get_combined_minimum_size()
	popup.position = ponto - Vector2(popup.size.x * 0.5, popup.size.y + 6.0)
	popup.pivot_offset = popup.size * 0.5
	popup.scale = Vector2(0.6, 0.6)
	var tween := popup.create_tween()
	tween.tween_property(popup, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(popup, "position:y", popup.position.y - 46.0, 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(popup, "modulate:a", 0.0, 0.35)
	tween.tween_callback(popup.queue_free)


## Figuras que voam de `de` até um lugar do HUD: "deposito" (o produto
## colhido) ou "moedas" (as moedas da venda). O alvo dá um pulinho na chegada.
func voar(textura: Texture2D, de: Vector2, alvo: String, quantas: int) -> void:
	var destino := _botao(alvo)
	if destino == null or textura == null:
		return
	var ate := destino.get_global_rect().get_center()
	var total := clampi(quantas, 1, 8)
	for i in total:
		var figura := Estilo.imagem(textura, 34.0)
		figura.size = Vector2(34.0, 34.0)
		figura.pivot_offset = figura.size * 0.5
		figura.visible = false
		_efeitos.add_child(figura)
		var partida := de + Vector2(randf_range(-22.0, 22.0), randf_range(-14.0, 14.0))
		# Curva com a barriga para cima, um pouco diferente para cada figura.
		var meio := partida.lerp(ate, 0.5) + Vector2(randf_range(-60.0, 60.0), -randf_range(70.0, 150.0))
		var mover := func(t: float) -> void:
			var a := partida.lerp(meio, t)
			var b := meio.lerp(ate, t)
			figura.position = a.lerp(b, t) - figura.size * 0.5
			figura.scale = Vector2.ONE * lerpf(1.0, 0.55, t)
		var tween := figura.create_tween()
		tween.tween_interval(float(i) * 0.07)
		tween.tween_callback(figura.show)
		tween.tween_method(mover, 0.0, 1.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		tween.tween_callback(_pular.bind(destino))
		tween.tween_callback(figura.queue_free)


## Ponto do meio de um lugar do HUD, em pixels da tela.
func ponto_do_alvo(alvo: String) -> Vector2:
	var destino := _botao(alvo)
	return destino.get_global_rect().get_center() if destino != null else _raiz.size * 0.5


func _pular(alvo: Control) -> void:
	alvo.pivot_offset = alvo.size * 0.5
	var tween := alvo.create_tween()
	tween.tween_property(alvo, "scale", Vector2(1.12, 1.12), 0.07)
	tween.tween_property(alvo, "scale", Vector2.ONE, 0.12)


# --- Subiu de nível ---

## Celebração curta no meio da tela. `novidades` lista o que o nível novo
## liberou (uma linha cada). Não segura os toques: o jogo continua embaixo.
func celebrar_nivel(nivel: int, novidades: Array = []) -> void:
	for filho in _celebracao.get_children():
		filho.queue_free()
	var centro := CenterContainer.new()
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_celebracao.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var painel := Estilo.painel(Estilo.com_margem(Estilo.caixa(Estilo.CREME, 28, 6), 36.0, 22.0))
	painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centro.add_child(painel)
	var coluna := VBoxContainer.new()
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.alignment = BoxContainer.ALIGNMENT_CENTER
	coluna.add_theme_constant_override("separation", 4)
	painel.add_child(coluna)
	var estrela := Estilo.imagem(Estilo.icone("estrela"), 84.0)
	estrela.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	coluna.add_child(estrela)
	var titulo := Estilo.rotulo(Textos.t("nivel.titulo", nivel), 36, Estilo.MARROM_ESCURO, true)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(titulo)
	for novidade: String in novidades:
		var linha := Estilo.rotulo(novidade, 18, Estilo.VERDE_TEXTO, true)
		linha.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		coluna.add_child(linha)

	var confete := CPUParticles2D.new()
	confete.one_shot = true
	confete.amount = 70
	confete.lifetime = 1.6
	confete.explosiveness = 0.95
	confete.direction = Vector2.UP
	confete.spread = 75.0
	confete.initial_velocity_min = 260.0
	confete.initial_velocity_max = 560.0
	confete.gravity = Vector2(0.0, 760.0)
	confete.scale_amount_min = 5.0
	confete.scale_amount_max = 10.0
	confete.angular_velocity_min = -360.0
	confete.angular_velocity_max = 360.0
	var cores := Gradient.new()
	cores.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	cores.colors = PackedColorArray([Color("f2b544"), Color("e0664c"), Color("3cc4bb"), Color("3f8a24"), Color("fff4e0")])
	confete.color_initial_ramp = cores
	confete.position = _raiz.size * Vector2(0.5, 0.56)
	_celebracao.add_child(confete)
	confete.emitting = true

	_celebracao.visible = true
	_celebracao.modulate.a = 1.0
	painel.pivot_offset = painel.get_combined_minimum_size() * 0.5
	painel.scale = Vector2(0.4, 0.4)
	var tween := _celebracao.create_tween()
	tween.tween_property(painel, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(2.0)
	tween.tween_property(_celebracao, "modulate:a", 0.0, 0.4)
	tween.tween_callback(_celebracao.hide)


func _montar_celebracao() -> void:
	_celebracao = Control.new()
	_celebracao.name = "Celebracao"
	_celebracao.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_celebracao.visible = false
	_raiz.add_child(_celebracao)
	_celebracao.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


# --- Modo foto ---

## O modo foto esconde a interface inteira para tirar fotos da fazenda. A
## câmera continua: arrastar, girar, zoom e seguir o fazendeiro. Sai pela tecla
## H, pelo Esc, ou tocando na tela, que mostra por alguns segundos um botão
## discreto de sair.
func _montar_modo_foto() -> void:
	# Fica fora de `_raiz`, que é o que some, e não segura toque nenhum: o
	# toque passa para a cena, que move a câmera ou chama mostrar_saida_da_foto.
	_camada_da_foto = Control.new()
	_camada_da_foto.name = "ModoFoto"
	_camada_da_foto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_camada_da_foto.visible = false
	add_child(_camada_da_foto)
	_camada_da_foto.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_saida_da_foto = Estilo.botao_de_texto(Textos.t("foto.sair"), Estilo.CREME, Estilo.AREIA, Estilo.MARROM_ESCURO)
	_saida_da_foto.name = "SairDoModoFoto"
	# O ícone vai já no tamanho final: o original de 128 px esticaria o botão.
	var figura := Estilo.icone("fechar").get_image()
	figura.resize(20, 20, Image.INTERPOLATE_LANCZOS)
	_saida_da_foto.icon = ImageTexture.create_from_image(figura)
	_saida_da_foto.add_theme_constant_override("h_separation", 10)
	_saida_da_foto.pressed.connect(sair_do_modo_foto)
	_camada_da_foto.add_child(_saida_da_foto)
	_saida_da_foto.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_saida_da_foto.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	_esconder_saida_da_foto_agora()

	_dica_da_foto = Estilo.painel(Estilo.com_margem(Estilo.caixa(Color(Estilo.MARROM_ESCURO, 0.78), 18), 16.0, 8.0))
	_dica_da_foto.name = "DicaDoModoFoto"
	_dica_da_foto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dica_da_foto.add_child(Estilo.rotulo(Textos.t("foto.dica"), 16, Estilo.CREME, true))
	_camada_da_foto.add_child(_dica_da_foto)
	_dica_da_foto.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_dica_da_foto.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 16)


## Liga o modo foto. Não liga por cima de uma janela aberta: ela precisa do
## jogador. Devolve se ligou.
func entrar_no_modo_foto() -> bool:
	if _modo_foto:
		return true
	if tem_janela_aberta():
		return false
	_modo_foto = true
	esconder_dica()
	_raiz.visible = false
	_camada_da_foto.visible = true
	_esconder_saida_da_foto_agora()
	# A dica aparece e some sozinha, para não sair nas fotos.
	if _tween_da_dica_da_foto != null:
		_tween_da_dica_da_foto.kill()
	_dica_da_foto.visible = true
	_dica_da_foto.modulate.a = 1.0
	_tween_da_dica_da_foto = create_tween()
	_tween_da_dica_da_foto.tween_interval(TEMPO_DA_DICA_DA_FOTO)
	_tween_da_dica_da_foto.tween_property(_dica_da_foto, "modulate:a", 0.0, 0.5)
	_tween_da_dica_da_foto.tween_callback(func() -> void: _dica_da_foto.visible = false)
	mudou_modo_foto.emit(true)
	return true


func sair_do_modo_foto() -> void:
	if not _modo_foto:
		return
	_modo_foto = false
	if _tween_da_dica_da_foto != null:
		_tween_da_dica_da_foto.kill()
	_esconder_saida_da_foto_agora()
	_camada_da_foto.visible = false
	_raiz.visible = true
	mudou_modo_foto.emit(false)


func alternar_modo_foto() -> void:
	if _modo_foto:
		sair_do_modo_foto()
	else:
		entrar_no_modo_foto()


func em_modo_foto() -> bool:
	return _modo_foto


## Um toque na tela no modo foto: mostra o botão de sair por alguns segundos.
func mostrar_saida_da_foto() -> void:
	if not _modo_foto:
		return
	if _tween_da_saida_da_foto != null:
		_tween_da_saida_da_foto.kill()
	_saida_da_foto.visible = true
	_saida_da_foto.mouse_filter = Control.MOUSE_FILTER_STOP
	_saida_da_foto.modulate.a = 1.0
	_tween_da_saida_da_foto = create_tween()
	_tween_da_saida_da_foto.tween_interval(TEMPO_DA_SAIDA_DA_FOTO)
	_tween_da_saida_da_foto.tween_property(_saida_da_foto, "modulate:a", 0.0, 0.4)
	_tween_da_saida_da_foto.tween_callback(_esconder_saida_da_foto_agora)


func saida_da_foto_visivel() -> bool:
	return _modo_foto and _saida_da_foto.visible and _saida_da_foto.modulate.a > 0.0


## O botão de sair do modo foto, para os testes.
func botao_de_sair_da_foto() -> Button:
	return _saida_da_foto


func _esconder_saida_da_foto_agora() -> void:
	if _tween_da_saida_da_foto != null:
		_tween_da_saida_da_foto.kill()
	_saida_da_foto.visible = false
	_saida_da_foto.mouse_filter = Control.MOUSE_FILTER_IGNORE
