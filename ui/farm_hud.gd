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
## Toque no Arar do snackbar de terra sem arar.
signal pediu_arar_pelo_aviso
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
## Uma opção do menu de ações que abre ao tocar numa plantação ou construção:
## "mover", "excluir" ou "abrir".
signal escolheu_acao(acao: String)
## O modo foto ligou ou desligou (pelo botão, pela tecla ou sozinho).
signal mudou_modo_foto(ligado: bool)
## Modo de edição (objeto na mão ou compra de casa): girar, guardar e sair.
signal pediu_girar
signal pediu_guardar
signal pediu_sair_da_edicao
## Barrinha do celular junto do fantasma (Vitor, 2026-12-11): ✓ e ✗.
signal pediu_confirmar_lugar
signal pediu_cancelar_lugar

const COR_FEITO := Color("3f8a24")
## Distância, em pixels, a partir da qual o aperto na semente vira arrasto.
const LIMIAR_DO_ARRASTO := 14.0
const COR_ATUAL := Color("f2b544")
const COR_PENDENTE := Color("e6d5b0")
## Distância do aviso até o alto da tela.
const ALTURA_DO_AVISO := 78.0
## Quanto tempo o botão de sair do modo foto fica na tela depois de um toque.
const TEMPO_DA_SAIDA_DA_FOTO := 3.0
## Quanto tempo a dica da ferramenta (snackbar) fica na tela, em segundos.
const TEMPO_DA_DICA_DE_ACAO := 3.0
## Quanto tempo a dica do modo foto fica na tela ao entrar.
const TEMPO_DA_DICA_DA_FOTO := 2.5
## Ferramentas do speed dial: nome que vai no sinal, ícone e chave do rótulo
## (data/textos.json). A barra de baixo saiu (Vitor, 2026-12-10): Andar e
## Plantar deixaram de ser botões. Sem ferramenta o toque anda; plantar começa
## tocando na terra arada ou com a semente comprada na Feirinha.
const FERRAMENTAS: Array[Array] = [
	["terra", "pa", "ferramentas.preparar"],
	["arar", "ancinho", "ferramentas.arar"],
	["colher", "foice", "ferramentas.colher"],
	["mover", "mover", "ferramentas.mover"],
	["excluir", "excluir", "ferramentas.excluir"],
]
## Botões do leque da câmera (speed dial), da esquerda para cima: ação que vai no sinal, ícone e chave da dica (data/textos.json).
## Girar, inclinar e centralizar saíram da grade (Vitor, 2026-12-08): arrastar,
## dois dedos, teclado e a câmera que segue o fazendeiro já fazem isso. As ações
## continuam existindo em `pediu_camera`.
const CAMERA: Array[Array] = [
	["zoom_mais", "cam_aproximar", "camera.aproximar", "camera.card_aproximar"],
	["zoom_menos", "cam_afastar", "camera.afastar", "camera.card_afastar"],
	["modo", "cam_seguir", "camera.modo_livre", "camera.card_seguir"],
	["tela_cheia", "cam_tela_cheia", "camera.tela_cheia", "camera.card_tela_cheia"],
	["foto", "cam_foto", "camera.modo_foto", "camera.card_foto"],
]
## Speed dial em cards (Vitor, 2026-12-09, cards-1; reorganizado em
## 2026-12-10): o "+" no canto abre uma grade de 3 colunas e 4 fileiras de
## cards iguais aos do canto de baixo à esquerda. Na ordem de leitura (Vitor,
## 2026-12-13): Preparar, Arar, Colher, Mover, Excluir, Tela cheia, Foto,
## Opções, Seguir, Afastar, Aproximar e o X. Só o X fecha.
const LADO_DO_CARD_DA_CAMERA := 84.0
const VAO_DOS_CARDS_DA_CAMERA := 8.0
const COLUNAS_DO_SPEED_DIAL := 3
const FILEIRAS_DO_SPEED_DIAL := 4
## Na Web o gatilho (+ / X) tem metade do tamanho de um card (Vitor, 2026-12-10).
const ESCALA_DO_GATILHO_NA_WEB := 0.5
## Lado do X e do + no gatilho, em fração do lado do card. O + é menor porque,
## do mesmo lado, ele parece bem maior que o X (Vitor, 2026-12-10).
const FRACAO_DO_XIS_NO_GATILHO := 0.8
const FRACAO_DO_MAIS_NO_GATILHO := 0.72
const TEMPO_DA_TROCA_DO_GATILHO := 0.24
## Ordem dos cards no speed dial: ação e lugar (coluna, fileira; 0 = de cima).
## A ordem é a de saída na animação, do mais perto do gatilho ao mais longe.
## "ferramenta:x" é uma ferramenta, "opcoes" o card das Opções e o resto uma
## ação da câmera (CAMERA).
const LUGARES_DO_SPEED_DIAL: Array[Array] = [
	["zoom_mais", Vector2i(1, 3)],
	["zoom_menos", Vector2i(0, 3)],
	["modo", Vector2i(2, 2)],
	["opcoes", Vector2i(1, 2)],
	["foto", Vector2i(0, 2)],
	["tela_cheia", Vector2i(2, 1)],
	["ferramenta:excluir", Vector2i(1, 1)],
	["ferramenta:mover", Vector2i(0, 1)],
	["ferramenta:colher", Vector2i(2, 0)],
	["ferramenta:arar", Vector2i(1, 0)],
	["ferramenta:terra", Vector2i(0, 0)],
]
const ESCALONAMENTO_DO_MENU_DA_CAMERA := 0.018
const TEMPO_DO_BOTAO_DA_CAMERA := 0.2
const ESCALONAMENTO_DO_FECHAR_DA_CAMERA := 0.014
const TEMPO_DO_FECHAR_DA_CAMERA := 0.14

var loja: LojaFeirinha
var deposito: JanelaDeposito
var amigos: JanelaAmigos
## "Chegaram presentes!": aparece ao entrar quando há presentes esperando.
var caixa_de_presentes: JanelaCaixaDePresentes
var conta: JanelaConta
var molduras: JanelaMolduras
var aviso_de_convidado: AvisoDeConvidado
var aviso_beta: AvisoBeta
var saida: TelaDeSaida
var missoes: JanelaMissoes
var roleta: JanelaRoleta
var rankings: JanelaRankings
var season: JanelaSeason
var premium: LojaPremium
var opcoes: JanelaOpcoes
var obra: JanelaObra
var estabulo: JanelaEstabulo
var tutorial: PainelDoTutorial

var _raiz: Control
var _rotulo_moedas: Label
var _rotulo_gemas: Label
var _texto_da_conexao := ""
var _estado_do_salvamento := ""
var _conta_visivel := false
var _perfil: PerfilDoJogador
var _lugares: GridContainer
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
var _barra_de_ferramentas: Control
var _botao_das_missoes: BotaoDeIcone
var _botao_das_gemas: BotaoDeIcone
var _indice_dos_recursos := -1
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
var _maduros := 0
## Dica da ferramenta em uso, em estilo snackbar: aparece ao trocar de ação e
## some sozinha depois de TEMPO_DA_DICA_DE_ACAO. Pode ser desligada nas Opções.
var _dica: PanelContainer
var _rotulo_da_dica: Label
var _dicas_de_acao_ligadas := true
## A dica atual sem os números (a contagem de sementes muda a cada plantio e
## não deve fazer a dica voltar).
var _assinatura_da_dica := ""
var _tween_da_dica: Tween
## O seletor de sementes se recolhe depois do primeiro plantio com a semente
## escolhida; volta ao pegar Plantar de novo ou tocar no indicador da semente.
var _seletor_recolhido := false
var _aviso: PanelContainer
## Snackbar "Essa terra precisa ser arada antes." com Arar e X (Vitor, 2026-12-13,
## modelo A: cartão creme igual ao indicador da semente na mão).
var _aviso_de_arar: PanelContainer
var _tween_do_aviso_de_arar: Tween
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
var _texto_do_balao := ""
var _tempo := 0.0
var _celebracao: Control
var _botao_das_opcoes: BotaoDeIcone
## Speed dial da câmera: um gatilho no canto e os botões em leque.
var _gatilho_da_camera: BotaoDeIcone
var _leque_da_camera: Control
var _menu_da_camera_aberto := false
## Menu de ações (Mover, Excluir, Abrir) junto do ponto tocado (Vitor, 2026-12-10).
var _menu_de_acoes: PanelContainer
var _barrinha: HBoxContainer
var _titulo_do_menu_de_acoes: Label
var _opcoes_do_menu_de_acoes: HBoxContainer
## Painel "Info" do menu de uma plantação que cresce (proposta B2, Vitor,
## 2026-12-14): o próprio menu cresce para baixo com fase, tempo que falta,
## hora da colheita e barra. `_detalhes_do_menu` devolve o estado na hora.
var _secao_de_detalhes: VBoxContainer
var _detalhes_do_menu := Callable()
var _botao_info: BotaoDeIcone
var _seta_do_info: SetaDoInfo
var _icone_dos_detalhes: TextureRect
var _fase_dos_detalhes: Label
var _rotulo_fica_pronta: Label
var _tempo_dos_detalhes: Label
var _hora_dos_detalhes: Label
var _barra_dos_detalhes: ProgressBar
var _porcentagem_dos_detalhes: Label
var _proxima_atualizacao_dos_detalhes := 0.0
## Gatilho do speed dial com metade do tamanho: na Web (Vitor, 2026-12-10).
## Os testes podem ligar antes do HUD entrar na árvore.
var gatilho_pequeno := OS.has_feature("web") or OS.get_cmdline_user_args().has("--gatilho-web")
var _tamanho_da_figura_do_gatilho := 46.0
var _animacao_do_menu_da_camera: Tween
var _modo_foto := false
var _camada_da_foto: Control
var _saida_da_foto: Button
var _dica_da_foto: PanelContainer
var _tween_da_saida_da_foto: Tween
var _tween_da_dica_da_foto: Tween


func _init() -> void:
	layer = 2

	var tema := Theme.new()
	tema.default_font = Tokens.fonte(Tokens.PESO_FORTE)
	tema.default_font_size = 17

	_raiz = Control.new()
	_raiz.name = "Raiz"
	_raiz.theme = tema
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_raiz)
	_raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(AjusteDoTeclado.new(self))

	_montar_recursos()
	_montar_camera()
	_montar_menu_de_acoes()
	_montar_barrinha()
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
	molduras = JanelaMolduras.new()
	obra = JanelaObra.new()
	estabulo = JanelaEstabulo.new()
	caixa_de_presentes = JanelaCaixaDePresentes.new()
	caixa_de_presentes.name = "CaixaDePresentes"
	for janela: Control in [roleta, rankings, season, premium, opcoes, obra, estabulo, conta, molduras, caixa_de_presentes]:
		_raiz.add_child(janela)
		janela.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Com a roleta aberta, moedas e Gemas ficam na frente dela (Vitor,
	# 2026-12-09): o jogador vê o saldo sem o botão repetir.
	roleta.visibility_changed.connect(_recursos_na_frente_da_roleta)
	# Som de abrir e fechar em todas as janelas.
	for janela: Control in [loja, deposito, amigos, missoes, roleta, rankings, season, premium, opcoes, obra, estabulo, conta, molduras, caixa_de_presentes]:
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
	aviso_beta = AvisoBeta.new()
	_raiz.add_child(aviso_beta)
	aviso_beta.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	_perfil.mostrar_nivel(int(dados.get("nivel", 1)), int(dados.get("xp", 0)), int(dados.get("xp_para_subir", 1)), is_inside_tree())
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


## Mostra o botão "Colher tudo" quando há tile maduro esperando e a
## ferramenta Colher está na mão.
func definir_colher_tudo(maduros: int) -> void:
	_maduros = maduros
	_botao_colher_tudo.text = Textos.t("ferramentas.colher_tudo_contagem", maduros)
	_atualizar_colher_tudo()


func _atualizar_colher_tudo() -> void:
	_botao_colher_tudo.visible = _maduros > 1 and _ferramenta_atual == "colher" \
			and not _em_visita and not _em_edicao


## Destaca a ferramenta em uso na barra e mostra a dica dela como snackbar.
## A dica só aparece quando muda de sentido (outra ferramenta, outra semente,
## outro passo do Mover); só a contagem mudando atualiza o texto sem reabrir.
func definir_ferramenta(nome: String, dica: String = "") -> void:
	for chave: String in _botoes_de_ferramenta:
		var botao: BotaoDeIcone = _botoes_de_ferramenta[chave]
		botao.ativo = chave == nome
	_ferramenta_atual = nome
	if nome != "plantar" and _aviso_de_arar != null:
		esconder_aviso_de_arar()
	_rotulo_da_dica.text = dica
	var assinatura := _sem_numeros(nome + "|" + dica) if dica != "" else ""
	if assinatura != _assinatura_da_dica:
		_assinatura_da_dica = assinatura
		if assinatura == "" or _em_edicao or _em_visita or not _dicas_de_acao_ligadas:
			_esconder_dica_de_acao()
		else:
			_mostrar_dica_de_acao()
	_atualizar_seletor()
	_atualizar_colher_tudo()
	_atualizar_semente_na_mao()


## Liga ou desliga as dicas de ação (opção "Dicas de ação" nas Opções).
func definir_dicas_de_acao(ligadas: bool) -> void:
	_dicas_de_acao_ligadas = ligadas
	if not ligadas:
		_esconder_dica_de_acao()


func dicas_de_acao_ligadas() -> bool:
	return _dicas_de_acao_ligadas


## Texto da dica de ação na tela, ou vazio se ela não está aparecendo.
func texto_da_dica_de_acao() -> String:
	return _rotulo_da_dica.text if _dica.visible else ""


## Abre o seletor de sementes (ao pegar Plantar ou tocar no indicador).
func abrir_seletor_de_sementes() -> void:
	_seletor_recolhido = false
	_atualizar_seletor()


## Recolhe o seletor: chamado depois do primeiro plantio com a semente escolhida.
func recolher_seletor_de_sementes() -> void:
	_seletor_recolhido = true
	_atualizar_seletor()


func seletor_de_sementes_visivel() -> bool:
	return _seletor.visible


func _mostrar_dica_de_acao() -> void:
	if _tween_da_dica != null and _tween_da_dica.is_valid():
		_tween_da_dica.kill()
	_dica.visible = true
	_dica.modulate.a = 0.0
	_tween_da_dica = create_tween()
	_tween_da_dica.tween_property(_dica, "modulate:a", 1.0, 0.18)
	_tween_da_dica.tween_interval(TEMPO_DA_DICA_DE_ACAO)
	_tween_da_dica.tween_property(_dica, "modulate:a", 0.0, 0.35)
	_tween_da_dica.tween_callback(func() -> void: _dica.visible = false)


func _esconder_dica_de_acao() -> void:
	if _tween_da_dica != null and _tween_da_dica.is_valid():
		_tween_da_dica.kill()
	_dica.visible = false


static func _sem_numeros(texto: String) -> String:
	var limpo := ""
	for letra in texto:
		if not (letra >= "0" and letra <= "9"):
			limpo += letra
	return limpo


## As sementes liberadas no nível do jogador (cada plantio paga a semente na
## hora); some na visita, na edição e depois do primeiro plantio com a
## semente escolhida.
func _atualizar_seletor() -> void:
	# Durante o arrasto o botão de origem não pode sumir: ele segura o mouse
	# até soltar. A arrumação vem depois de soltar.
	if _semente_no_ar != "":
		return
	var com_semente := 0
	for cultura: Dictionary in _culturas:
		var id := String(cultura["id"])
		var tem := bool(cultura.get("liberada", int(cultura["sementes"]) > 0))
		if _botoes_de_semente.has(id):
			(_botoes_de_semente[id] as Control).visible = tem
		if tem:
			com_semente += 1
	_seletor.visible = _ferramenta_atual == "plantar" and com_semente > 0 and not _seletor_recolhido \
			and not _em_visita and not _em_edicao


## O selo de salvamento, ao lado dos recursos. `estado` é "salvo", "enviando",
## "sem_conexao", "servidor_com_problema" ou vazio (esconde: jogo só no aparelho, ou ainda sem resposta).
func definir_salvamento(estado: String, pendentes: int = 0) -> void:
	_estado_do_salvamento = estado
	var titulo := ""
	match estado:
		"sem_conexao":
			titulo = Textos.t("avisos.sem_conexao")
		"servidor_com_problema":
			titulo = Textos.t("avisos.servidor_com_problema")
	var detalhe := ""
	if titulo != "" and pendentes > 0:
		detalhe = Textos.t("avisos.fila_para_salvar_um") if pendentes == 1 else Textos.t("avisos.fila_para_salvar", pendentes)
	_texto_da_conexao = titulo
	_perfil.mostrar_sincronia(estado, titulo, detalhe)


func estado_do_salvamento() -> String:
	return _estado_do_salvamento


## O botão da conta, no alto. `nome` vazio mostra "Conta"; `convidado` liga o
## ponto de atenção.
func definir_conta(visivel: bool, nome: String = "", convidado: bool = false) -> void:
	_conta_visivel = visivel
	var texto := Textos.t("conta.convidado") if convidado else (nome if nome != "" else Textos.t("conta.titulo"))
	_perfil.mostrar_nome(texto if visivel else Textos.t("hud.fazendeiro"), convidado and visivel)


## Moldura do perfil no alto da tela.
func usar_moldura(id: String) -> void:
	_perfil.usar_moldura(id)


func moldura() -> String:
	return _perfil.moldura_atual()


## O que o perfil mostra agora, para a prévia da janela de molduras.
func dados_do_perfil() -> Dictionary:
	return {"nome": _perfil.nome(), "nivel": int(_perfil.texto_do_nivel()), "xp": _perfil.xp(), "xp_para_subir": _perfil.xp_para_subir()}


func texto_da_conta() -> String:
	return _perfil.nome() if _conta_visivel else ""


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
	_lugares.visible = _barra_de_ferramentas.visible
	if _em_edicao:
		_seletor.visible = false
		_semente_na_mao.visible = false
		_botao_colher_tudo.visible = false
		_esconder_dica_de_acao()
		_assinatura_da_dica = ""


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
	# Na fazenda de um amigo não há ferramenta: os cards delas ficam apagados.
	for chave: String in _botoes_de_ferramenta:
		(_botoes_de_ferramenta[chave] as BotaoDeIcone).disabled = _em_visita
	_barra_de_ferramentas.visible = not _em_visita and not _em_edicao
	_lugares.visible = _barra_de_ferramentas.visible
	if _em_visita:
		_faixa_da_edicao.visible = false
		_seletor.visible = false
		_semente_na_mao.visible = false
		_botao_colher_tudo.visible = false
		_esconder_dica_de_acao()
		_assinatura_da_dica = ""


func em_visita() -> bool:
	return _em_visita


func texto_da_visita() -> String:
	return _rotulo_da_visita.text if _em_visita else ""


func texto_da_conexao() -> String:
	return _texto_da_conexao if _estado_do_salvamento in ["sem_conexao", "servidor_com_problema"] else ""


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
	# O card mantém o chapéu no alvo; seguindo, ele fica verde com aro dourado.
	_botao_do_modo_da_camera.ativo = seguindo
	_botao_do_modo_da_camera.tooltip_text = Textos.t("camera.modo_seguindo" if seguindo else "camera.modo_livre")


## O botão que alterna o modo da câmera, para os testes.
func botao_do_modo_da_camera() -> BotaoDeIcone:
	return _botao_do_modo_da_camera


func _recursos_na_frente_da_roleta() -> void:
	var recursos := _raiz.get_node_or_null("Recursos") as Control
	if recursos == null:
		return
	if roleta.visible:
		if recursos.get_index() < roleta.get_index():
			_indice_dos_recursos = recursos.get_index()
			_raiz.move_child(recursos, roleta.get_index())
	elif _indice_dos_recursos >= 0:
		_raiz.move_child(recursos, _indice_dos_recursos)
		_indice_dos_recursos = -1


## Moedas e Gemas estão desenhadas por cima da roleta aberta?
func recursos_na_frente_da_roleta() -> bool:
	var recursos := _raiz.get_node_or_null("Recursos") as Control
	return recursos != null and recursos.get_index() > roleta.get_index()


func mostrar_aviso(texto: String) -> void:
	if _tween_do_aviso != null and _tween_do_aviso.is_valid():
		_tween_do_aviso.kill()
	_rotulo_do_aviso.text = texto
	# Por cima das janelas (o prêmio da roleta aparece com ela aberta).
	_raiz.move_child(_aviso, -1)
	# O painel encolhe para o texto novo e volta para o meio da tela.
	_aviso.size = _aviso.get_combined_minimum_size()
	# Com uma janela aberta, o aviso desce para o pé da tela, longe do título dela.
	var altura := _raiz.size.y - _aviso.size.y - 10.0 if tem_janela_aberta() else ALTURA_DO_AVISO
	_aviso.position = Vector2((_raiz.size.x - _aviso.size.x) * 0.5, altura)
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
	for estado: String in ["normal", "hover", "pressed"]:
		_botao_confirmar.add_theme_stylebox_override(estado, Estilo.material_de_botao("perigo" if perigo else "acao", estado))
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
			or conta.aberta() or molduras.aberta() or aviso_de_convidado.aberta() or aviso_beta.aberta() or saida.aberta() or obra.aberta() \
			or caixa_de_presentes.aberta() or estabulo.aberta()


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
		if janela == _menu_de_acoes:
			fechar_menu_de_acoes()
			return true
		if janela == saida:
			return true
		if janela == aviso_de_convidado:
			if aviso_de_convidado.nos_detalhes():
				aviso_de_convidado.mostrar_resumo()
			else:
				aviso_de_convidado.continuar()
			return true
		if janela in [loja, deposito, amigos, missoes, roleta, rankings, season, premium, opcoes, obra, estabulo, conta, molduras, aviso_beta, caixa_de_presentes]:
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
	# No canto de cima à esquerda: o perfil (retrato na moldura, nível,
	# nome e XP) e, embaixo dele, o aviso de sincronia quando falha.
	var topo := Control.new()
	topo.name = "Topo"
	topo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(topo)
	topo.position = Vector2(8, 8)
	_perfil = PerfilDoJogador.new()
	_perfil.name = "Perfil"
	_perfil.mostrar_nome(Textos.t("hud.fazendeiro"), false)
	_perfil.tocado.connect(func() -> void: pediu_conta.emit())
	topo.add_child(_perfil)

	# No canto de cima à direita: moedas e gemas.
	var linha := HBoxContainer.new()
	linha.name = "Recursos"
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_theme_constant_override("separation", 10)
	_raiz.add_child(linha)
	linha.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	linha.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	linha.offset_top = 22.0
	linha.offset_bottom = 22.0 + Tokens.ALTURA_DO_CONTADOR

	_rotulo_moedas = _criar_recurso(linha, "moeda", Textos.t("comum.moedinhas"))
	_pilula_de_moedas = _rotulo_moedas.get_parent().get_parent()
	_rotulo_gemas = _criar_recurso(linha, "gema", Textos.t("comum.gemas"))
	# O "+" ao lado das Gemas abre a loja de Gemas. Só aparece com servidor.
	_botao_das_gemas = BotaoDeIcone.new("mais", "", 32.0, 18.0)
	_botao_das_gemas.name = "BotaoDasGemas"
	_botao_das_gemas.tooltip_text = Textos.t("hud.gemas_dica")
	_botao_das_gemas.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_botao_das_gemas.visible = false
	_botao_das_gemas.pressed.connect(func() -> void: pediu_gemas.emit())
	(_rotulo_gemas.get_parent() as Control).add_child(_botao_das_gemas)
	(_rotulo_gemas.get_parent() as Control).mouse_filter = Control.MOUSE_FILTER_PASS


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
	# Ficam embaixo das moedas e gemas, que moram no mesmo canto.
	_atalhos.offset_top = 22.0 + Tokens.ALTURA_DO_CONTADOR + 12.0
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
			_selo_da_season = _criar_selo(botao, Vector2(-10.0, -8.0))
			_rotulo_do_selo_da_season = _selo_da_season.get_node("Valor")


func _definir_moedas_mostradas(valor: int) -> void:
	_moedas_mostradas = valor
	_rotulo_moedas.text = Textos.numero_curto(valor)


func _criar_recurso(pai: Control, nome_do_icone: String, dica: String) -> Label:
	var figura := Tokens.icone_3d(String(BotaoDeIcone.ICONES_3D.get(nome_do_icone, "")))
	var pilula := Pecas.contador(figura if figura != null else Estilo.icone(nome_do_icone), "0")
	pilula.tooltip_text = dica
	pilula.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pai.add_child(pilula)
	var rotulo: Label = pilula.find_child("Valor", true, false)
	rotulo.custom_minimum_size.x = 44.0
	return rotulo


## Selo vermelho de notificação, no canto de um botão. Nasce escondido.
func _criar_selo(dono: Control, posicao: Vector2) -> PanelContainer:
	var selo := Pecas.selo("")
	selo.custom_minimum_size = Vector2(24.0, 24.0)
	selo.add_theme_stylebox_override("panel", MaterialDeUI.selo().com_margens(6.0, 0.0, 6.0, 1.0))
	(selo.get_node("Valor") as Label).add_theme_font_size_override("font_size", 14)
	selo.visible = false
	dono.add_child(selo)
	selo.position = posicao
	return selo


func _montar_camera() -> void:
	# Só o gatilho "+" fica no canto; ao tocar, os cards saem de dentro dele,
	# um depois do outro, e assentam na grade em cima e à esquerda dele. O
	# mesmo botão, já com X, recolhe.
	var menu := Control.new()
	menu.name = "MenuDaCamera"
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(menu)
	menu.anchor_left = 1.0
	menu.anchor_top = 1.0
	menu.anchor_right = 1.0
	menu.anchor_bottom = 1.0
	var passo := LADO_DO_CARD_DA_CAMERA + VAO_DOS_CARDS_DA_CAMERA
	var largura := passo * COLUNAS_DO_SPEED_DIAL - VAO_DOS_CARDS_DA_CAMERA
	var altura := passo * FILEIRAS_DO_SPEED_DIAL - VAO_DOS_CARDS_DA_CAMERA
	menu.offset_left = -16.0 - largura
	menu.offset_top = -16.0 - altura
	menu.offset_right = -16.0
	menu.offset_bottom = -16.0

	_leque_da_camera = Control.new()
	_leque_da_camera.name = "Camera"
	_leque_da_camera.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(_leque_da_camera)
	_leque_da_camera.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var da_camera := {}
	for item: Array in CAMERA:
		da_camera[String(item[0])] = item
	var das_ferramentas := {}
	for item: Array in FERRAMENTAS:
		das_ferramentas[String(item[0])] = item
	for lugar: Array in LUGARES_DO_SPEED_DIAL:
		var acao := String(lugar[0])
		var botao: BotaoDeIcone
		if acao.begins_with("ferramenta:"):
			var nome := acao.trim_prefix("ferramenta:")
			var item: Array = das_ferramentas[nome]
			botao = BotaoDeIcone.new(String(item[1]), Textos.t(String(item[2])), LADO_DO_CARD_DA_CAMERA, 44.0)
			botao.name = "Ferramenta_" + nome
			botao.pressed.connect(func() -> void: pediu_ferramenta.emit(nome))
			_botoes_de_ferramenta[nome] = botao
		elif acao == "opcoes":
			# Opções (som e tutorial), sempre à mão.
			botao = BotaoDeIcone.new("cam_opcoes", Textos.t("camera.card_opcoes"), LADO_DO_CARD_DA_CAMERA, 44.0)
			botao.name = "BotaoDasOpcoes"
			botao.tooltip_text = Textos.t("opcoes.titulo")
			botao.pressed.connect(func() -> void: pediu_opcoes.emit())
			_botao_das_opcoes = botao
		else:
			var item: Array = da_camera[acao]
			botao = BotaoDeIcone.new(String(item[1]), Textos.t(String(item[3])), LADO_DO_CARD_DA_CAMERA, 44.0)
			botao.tooltip_text = Textos.t(String(item[2]))
			# O menu só fecha pelo X (Vitor): tocar num card não recolhe.
			botao.pressed.connect(func() -> void: pediu_camera.emit(acao))
			if acao == "modo":
				botao.name = "BotaoDoModoDaCamera"
				_botao_do_modo_da_camera = botao
		botao.set_meta("lugar", lugar[1])
		_leque_da_camera.add_child(botao)

	# O gatilho fica na casa de baixo à direita, encostado no canto da tela.
	# Na Web ele tem metade do tamanho.
	var lado_do_gatilho := LADO_DO_CARD_DA_CAMERA * (ESCALA_DO_GATILHO_NA_WEB if gatilho_pequeno else 1.0)
	_tamanho_da_figura_do_gatilho = 46.0 * lado_do_gatilho / LADO_DO_CARD_DA_CAMERA
	_gatilho_da_camera = BotaoDeIcone.new("cam_abrir", "", lado_do_gatilho, _tamanho_da_figura_do_gatilho)
	_gatilho_da_camera.name = "GatilhoDaCamera"
	_gatilho_da_camera.pressed.connect(alternar_menu_da_camera)
	menu.add_child(_gatilho_da_camera)
	_gatilho_da_camera.custom_minimum_size = Vector2.ONE * lado_do_gatilho
	_gatilho_da_camera.size = Vector2.ONE * lado_do_gatilho
	_gatilho_da_camera.position = Vector2(largura, altura) - _gatilho_da_camera.size
	_gatilho_da_camera.pivot_offset = _gatilho_da_camera.size * 0.5
	_montar_simbolos_do_gatilho(lado_do_gatilho)

	for botao: Control in _leque_da_camera.get_children():
		botao.size = Vector2.ONE * LADO_DO_CARD_DA_CAMERA
		botao.pivot_offset = botao.size * 0.5
		botao.position = _centro_do_gatilho() - botao.size * 0.5
		botao.scale = Vector2.ONE * 0.3
		botao.modulate.a = 0.0
		botao.visible = false


## Menu de ações: uma bandeja creme com o nome do que foi tocado e um card
## para cada ação. Aparece em cima do ponto tocado; tocar fora, Esc ou mexer
## a câmera fecha.
const ACOES_DO_MENU := {
	"info": ["info", "acoes.info"],
	"abrir": ["cam_opcoes", "acoes.abrir"],
	"mover": ["mover", "acoes.mover"],
	"excluir": ["excluir", "acoes.excluir"],
	"estabulo": ["estabulo", "acoes.guardar_no_estabulo"],
}
const LADO_DO_CARD_DO_MENU_DE_ACOES := 72.0


func _montar_menu_de_acoes() -> void:
	_menu_de_acoes = Pecas.painel(MaterialDeUI.bandeja().com_margem(8.0, 8.0))
	_menu_de_acoes.name = "MenuDeAcoes"
	_menu_de_acoes.visible = false
	_raiz.add_child(_menu_de_acoes)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 6)
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_de_acoes.add_child(coluna)
	_titulo_do_menu_de_acoes = Pecas.rotulo("", 15)
	_titulo_do_menu_de_acoes.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(_titulo_do_menu_de_acoes)
	_opcoes_do_menu_de_acoes = HBoxContainer.new()
	_opcoes_do_menu_de_acoes.alignment = BoxContainer.ALIGNMENT_CENTER
	_opcoes_do_menu_de_acoes.add_theme_constant_override("separation", 6)
	_opcoes_do_menu_de_acoes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.add_child(_opcoes_do_menu_de_acoes)
	_montar_secao_de_detalhes(coluna)


## A gaveta que o Info abre embaixo dos cards: fio dourado, ícone da cultura,
## fase, "Fica pronta em", o tempo em verde (o maior texto), a hora da
## colheita e a barra com a porcentagem.
func _montar_secao_de_detalhes(coluna: VBoxContainer) -> void:
	_secao_de_detalhes = VBoxContainer.new()
	_secao_de_detalhes.name = "DetalhesDaPlantacao"
	_secao_de_detalhes.visible = false
	_secao_de_detalhes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_secao_de_detalhes.add_theme_constant_override("separation", 8)
	coluna.add_child(_secao_de_detalhes)
	var fio := ColorRect.new()
	fio.color = Tokens.OURO
	fio.custom_minimum_size = Vector2(0.0, 2.0)
	fio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_secao_de_detalhes.add_child(fio)
	var linha := HBoxContainer.new()
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_theme_constant_override("separation", 10)
	_secao_de_detalhes.add_child(linha)
	_icone_dos_detalhes = Pecas.imagem(null, 62.0)
	_icone_dos_detalhes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(_icone_dos_detalhes)
	var textos := VBoxContainer.new()
	textos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	textos.add_theme_constant_override("separation", 0)
	textos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha.add_child(textos)
	_fase_dos_detalhes = Pecas.rotulo("", 15)
	textos.add_child(_fase_dos_detalhes)
	_rotulo_fica_pronta = Pecas.rotulo(Textos.t("acoes.detalhes.fica_pronta"), 14, Tokens.TEXTO_FRACO_NO_CLARO, Tokens.PESO_SEMI)
	textos.add_child(_rotulo_fica_pronta)
	_tempo_dos_detalhes = Pecas.rotulo("", 22, Tokens.SUCESSO, Tokens.PESO_EXTRA)
	textos.add_child(_tempo_dos_detalhes)
	_hora_dos_detalhes = Pecas.rotulo("", 14, Tokens.TEXTO_FRACO_NO_CLARO, Tokens.PESO_SEMI)
	textos.add_child(_hora_dos_detalhes)
	_barra_dos_detalhes = ProgressBar.new()
	_barra_dos_detalhes.show_percentage = false
	_barra_dos_detalhes.min_value = 0.0
	_barra_dos_detalhes.max_value = 100.0
	_barra_dos_detalhes.custom_minimum_size = Vector2(0.0, 22.0)
	_barra_dos_detalhes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_barra_dos_detalhes.add_theme_stylebox_override("background", Estilo.caixa(Tokens.CREME_SOMBRA.lerp(Tokens.CARD, 0.55), 11))
	_barra_dos_detalhes.add_theme_stylebox_override("fill", Estilo.caixa(Tokens.ACAO_TOPO, 11))
	_secao_de_detalhes.add_child(_barra_dos_detalhes)
	_porcentagem_dos_detalhes = Pecas.rotulo("", 14)
	_porcentagem_dos_detalhes.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_porcentagem_dos_detalhes.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_barra_dos_detalhes.add_child(_porcentagem_dos_detalhes)
	_porcentagem_dos_detalhes.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Barrinha do celular (Vitor, 2026-12-11): no toque, o objeto não é colocado
## na hora. O fantasma fica onde o dedo tocou e a barrinha aparece em cima dele:
## ✓ coloca, ↻ gira, ✗ desiste. O ✗ fica sempre na ponta direita, e o ↻ não
## aparece para canteiro (terra arada ou plantação).
func _montar_barrinha() -> void:
	_barrinha = HBoxContainer.new()
	_barrinha.name = "Barrinha"
	_barrinha.visible = false
	_barrinha.add_theme_constant_override("separation", 12)
	_barrinha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(_barrinha)
	for qual: String in ["confirmar", "girar", "cancelar"]:
		var botao := BotaoDaBarrinha.new(qual)
		_barrinha.add_child(botao)
		match qual:
			"confirmar":
				botao.pressed.connect(func() -> void: pediu_confirmar_lugar.emit())
			"girar":
				botao.pressed.connect(func() -> void: pediu_girar.emit())
			_:
				botao.pressed.connect(func() -> void: pediu_cancelar_lugar.emit())


func mostrar_barrinha(ponto: Vector2, com_girar: bool) -> void:
	_barrinha.get_node("Barrinha_girar").visible = com_girar
	_barrinha.reset_size()
	_barrinha.visible = true
	posicionar_barrinha(ponto)


## `ponto` é o alto do fantasma na tela; a barrinha fica centrada logo acima.
func posicionar_barrinha(ponto: Vector2) -> void:
	if not _barrinha.visible:
		return
	var tamanho := _barrinha.get_combined_minimum_size()
	_barrinha.size = tamanho
	var tela := _raiz.size
	var lugar := ponto - Vector2(tamanho.x * 0.5, tamanho.y + 16.0)
	lugar.x = clampf(lugar.x, 12.0, tela.x - tamanho.x - 12.0)
	lugar.y = clampf(lugar.y, 70.0, tela.y - tamanho.y - 12.0)
	_barrinha.position = lugar


func esconder_barrinha() -> void:
	if _barrinha != null:
		_barrinha.visible = false


func barrinha_aberta() -> bool:
	return _barrinha != null and _barrinha.visible


## Botões visíveis da barrinha, da esquerda para a direita.
func botoes_da_barrinha() -> Array[String]:
	var lista: Array[String] = []
	for filho in _barrinha.get_children():
		if (filho as Control).visible:
			lista.append(String(filho.name).trim_prefix("Barrinha_"))
	return lista


## Abre o menu em cima de `ponto` (tela) com as `acoes` na ordem dada.
## `detalhes`, se válido, devolve o crescimento da plantação na hora
## (Farm.crescimento_da_casa): com ele a ação "info" abre e recolhe a gaveta de
## detalhes em vez de fechar o menu.
func abrir_menu_de_acoes(ponto: Vector2, titulo: String, acoes: Array, detalhes: Callable = Callable()) -> void:
	for filho in _opcoes_do_menu_de_acoes.get_children():
		_opcoes_do_menu_de_acoes.remove_child(filho)
		filho.queue_free()
	_botao_info = null
	_seta_do_info = null
	_detalhes_do_menu = detalhes
	_secao_de_detalhes.visible = false
	for acao: String in acoes:
		if acao == "info" and not detalhes.is_valid():
			continue
		var dados: Array = ACOES_DO_MENU[acao]
		var botao := BotaoDeIcone.new(String(dados[0]), Textos.t(String(dados[1])), LADO_DO_CARD_DO_MENU_DE_ACOES, 36.0)
		botao.name = "Acao_" + acao
		if acao == "info":
			_botao_info = botao
			_seta_do_info = SetaDoInfo.new()
			botao.add_child(_seta_do_info)
			botao.pressed.connect(alternar_detalhes_do_menu)
		else:
			botao.pressed.connect(func() -> void:
				fechar_menu_de_acoes()
				escolheu_acao.emit(acao))
		_opcoes_do_menu_de_acoes.add_child(botao)
	_titulo_do_menu_de_acoes.text = titulo
	_titulo_do_menu_de_acoes.visible = titulo != ""
	_menu_de_acoes.reset_size()
	var tamanho := _menu_de_acoes.get_combined_minimum_size()
	_menu_de_acoes.size = tamanho
	var tela := _raiz.size
	var lugar := ponto - Vector2(tamanho.x * 0.5, tamanho.y + 24.0)
	if lugar.y < 70.0:
		# Sem espaço em cima: abre embaixo do ponto.
		lugar.y = ponto.y + 24.0
	lugar.x = clampf(lugar.x, 12.0, tela.x - tamanho.x - 12.0)
	lugar.y = clampf(lugar.y, 12.0, tela.y - tamanho.y - 12.0)
	_menu_de_acoes.position = lugar
	_menu_de_acoes.pivot_offset = Vector2(tamanho.x * 0.5, tamanho.y)
	_menu_de_acoes.visible = true
	_menu_de_acoes.scale = Vector2.ONE * 0.85
	_menu_de_acoes.modulate.a = 0.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_menu_de_acoes, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_menu_de_acoes, "modulate:a", 1.0, 0.1)


func fechar_menu_de_acoes() -> void:
	_menu_de_acoes.visible = false
	_detalhes_do_menu = Callable()


## Info abre a gaveta embaixo dos cards; tocar de novo recolhe. O topo do menu
## fica parado e a gaveta cresce para baixo; se não couber, o menu sobe só o
## que faltar.
func alternar_detalhes_do_menu() -> void:
	if not _detalhes_do_menu.is_valid():
		return
	var abrir := not _secao_de_detalhes.visible
	_secao_de_detalhes.visible = abrir
	if _botao_info != null:
		_botao_info.ativo = abrir
	if _seta_do_info != null:
		_seta_do_info.para_cima = abrir
	if abrir:
		_atualizar_detalhes_do_menu()
	var largura_antes := _menu_de_acoes.size.x
	_menu_de_acoes.reset_size()
	var tamanho := _menu_de_acoes.get_combined_minimum_size()
	_menu_de_acoes.size = tamanho
	var tela := _raiz.size
	var lugar := _menu_de_acoes.position
	lugar.x -= (tamanho.x - largura_antes) * 0.5
	lugar.x = clampf(lugar.x, 12.0, tela.x - tamanho.x - 12.0)
	lugar.y = clampf(lugar.y, 12.0, tela.y - tamanho.y - 12.0)
	_menu_de_acoes.position = lugar
	_menu_de_acoes.pivot_offset = Vector2(tamanho.x * 0.5, 0.0)
	if abrir:
		_secao_de_detalhes.modulate.a = 0.0
		var tween := create_tween()
		tween.tween_property(_secao_de_detalhes, "modulate:a", 1.0, 0.14)


func detalhes_do_menu_abertos() -> bool:
	return menu_de_acoes_aberto() and _secao_de_detalhes.visible


## Texto que a gaveta mostra agora (testes): [fase, tempo, hora, porcentagem].
func textos_dos_detalhes() -> Array[String]:
	return [_fase_dos_detalhes.text, _tempo_dos_detalhes.text, _hora_dos_detalhes.text, _porcentagem_dos_detalhes.text]


func _atualizar_detalhes_do_menu() -> void:
	if not _detalhes_do_menu.is_valid():
		return
	var estado: Dictionary = _detalhes_do_menu.call()
	if estado.is_empty():
		# A plantação saiu (colhida, excluída): o menu não tem mais o que mostrar.
		fechar_menu_de_acoes()
		return
	var cultura := String(estado.get("cultura", ""))
	var icone := Tokens.icone_de_cultura(cultura)
	_icone_dos_detalhes.texture = icone
	_icone_dos_detalhes.visible = icone != null
	_fase_dos_detalhes.text = Textos.t("acoes.detalhes.fase", String(estado.get("fase", "")))
	var falta := float(estado.get("falta", 0.0))
	var pronta := falta <= 0.0
	_rotulo_fica_pronta.visible = not pronta
	_hora_dos_detalhes.visible = not pronta
	if pronta:
		_tempo_dos_detalhes.text = Textos.t("acoes.detalhes.pronta")
	else:
		_tempo_dos_detalhes.text = Textos.tempo_restante(falta)
		var agora := Time.get_unix_time_from_system()
		_hora_dos_detalhes.text = Textos.quando_fica_pronta(agora + falta, agora)
	var progresso := clampf(float(estado.get("progresso", 0.0)), 0.0, 1.0)
	_barra_dos_detalhes.value = progresso * 100.0
	_porcentagem_dos_detalhes.text = "%d%%" % floori(progresso * 100.0)


func menu_de_acoes_aberto() -> bool:
	return _menu_de_acoes != null and _menu_de_acoes.visible


func acoes_do_menu() -> Array[String]:
	var lista: Array[String] = []
	for filho in _opcoes_do_menu_de_acoes.get_children():
		if not filho.is_queued_for_deletion():
			lista.append(String(filho.name).trim_prefix("Acao_"))
	return lista


## Centro do gatilho, nas coordenadas do leque.
func _centro_do_gatilho() -> Vector2:
	return _gatilho_da_camera.position + _gatilho_da_camera.size * 0.5


## Centro do card `indice` quando o menu está aberto, pelo lugar dele em
## LUGARES_DO_SPEED_DIAL.
func _lugar_no_leque(indice: int, _total: int = 0) -> Vector2:
	var lugar: Vector2i = _leque_da_camera.get_child(indice).get_meta("lugar")
	var passo := LADO_DO_CARD_DA_CAMERA + VAO_DOS_CARDS_DA_CAMERA
	return Vector2(lugar.x * passo, lugar.y * passo) + Vector2.ONE * LADO_DO_CARD_DA_CAMERA * 0.5


func alternar_menu_da_camera() -> void:
	if _menu_da_camera_aberto:
		fechar_menu_da_camera()
	else:
		abrir_menu_da_camera()


## Abre o leque. `animar` falso põe tudo no lugar na hora (testes e capturas).
func abrir_menu_da_camera(animar: bool = true) -> void:
	if _leque_da_camera == null or _menu_da_camera_aberto:
		return
	_menu_da_camera_aberto = true
	_trocar_animacao_do_menu_da_camera()
	_gatilho_da_camera.definir_figura(Tokens.icone_3d("cam_close"), _tamanho_da_figura_do_gatilho)
	var botoes := _leque_da_camera.get_children()
	for indice in botoes.size():
		var botao := botoes[indice] as Control
		botao.visible = true
		var destino := _lugar_no_leque(indice) - botao.size * 0.5
		if not animar:
			botao.position = destino
			botao.scale = Vector2.ONE
			botao.modulate.a = 1.0
	if not animar:
		_pousar_simbolos_do_gatilho(true)
		return
	var tween := create_tween().set_parallel(true)
	_animacao_do_menu_da_camera = tween
	_animar_simbolos_do_gatilho(tween, true)
	for indice in botoes.size():
		var botao := botoes[indice] as Control
		var destino := _lugar_no_leque(indice) - botao.size * 0.5
		var espera := ESCALONAMENTO_DO_MENU_DA_CAMERA * indice
		tween.tween_property(botao, "position", destino, TEMPO_DO_BOTAO_DA_CAMERA).set_delay(espera).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(botao, "scale", Vector2.ONE, TEMPO_DO_BOTAO_DA_CAMERA).set_delay(espera).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(botao, "modulate:a", 1.0, TEMPO_DO_BOTAO_DA_CAMERA * 0.6).set_delay(espera)


## Recolhe o leque, na ordem inversa, para dentro do gatilho.
func fechar_menu_da_camera(animar: bool = true) -> void:
	if _leque_da_camera == null or not _menu_da_camera_aberto:
		return
	_menu_da_camera_aberto = false
	_trocar_animacao_do_menu_da_camera()
	_gatilho_da_camera.definir_figura(Tokens.icone_3d("cam_open"), _tamanho_da_figura_do_gatilho)
	var botoes := _leque_da_camera.get_children()
	var origem := _centro_do_gatilho()
	if not animar:
		for botao: Control in botoes:
			botao.position = origem - botao.size * 0.5
			botao.scale = Vector2.ONE * 0.3
			botao.modulate.a = 0.0
			botao.visible = false
		_pousar_simbolos_do_gatilho(false)
		return
	var tween := create_tween().set_parallel(true)
	_animacao_do_menu_da_camera = tween
	_animar_simbolos_do_gatilho(tween, false)
	var ultimo := botoes.size() - 1
	for indice in botoes.size():
		var botao := botoes[indice] as Control
		var espera := ESCALONAMENTO_DO_FECHAR_DA_CAMERA * (ultimo - indice)
		tween.tween_property(botao, "position", origem - botao.size * 0.5, TEMPO_DO_FECHAR_DA_CAMERA).set_delay(espera).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tween.tween_property(botao, "scale", Vector2.ONE * 0.3, TEMPO_DO_FECHAR_DA_CAMERA).set_delay(espera).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tween.tween_property(botao, "modulate:a", 0.0, TEMPO_DO_FECHAR_DA_CAMERA).set_delay(espera)
	tween.chain().tween_callback(func() -> void:
		if not _menu_da_camera_aberto:
			for botao: Control in botoes:
				botao.visible = false)


## + e X do gatilho, um em cima do outro (Vitor, 2026-12-10): o + tem o mesmo
## tamanho visual do X e a troca é um giro de 45° com os dois se cruzando,
## como se o + virasse o X.
func _montar_simbolos_do_gatilho(lado: float) -> void:
	# A figura própria do botão fica invisível: ela só guarda qual é o símbolo
	# da vez (figura()), e os dois símbolos de verdade ficam por cima.
	_gatilho_da_camera.self_modulate.a = 1.0
	var figura_propria: Control = _gatilho_da_camera.find_children("*", "TextureRect", true, false)[0]
	figura_propria.modulate.a = 0.0
	for dados: Array in [["SimboloMais", "cam_open", FRACAO_DO_MAIS_NO_GATILHO], ["SimboloXis", "cam_close", FRACAO_DO_XIS_NO_GATILHO]]:
		var simbolo := TextureRect.new()
		simbolo.name = String(dados[0])
		simbolo.texture = Tokens.icone_3d(String(dados[1]))
		simbolo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		simbolo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		simbolo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lado_do_simbolo := lado * float(dados[2])
		simbolo.size = Vector2.ONE * lado_do_simbolo
		simbolo.position = Vector2.ONE * (lado - lado_do_simbolo) * 0.5
		simbolo.pivot_offset = simbolo.size * 0.5
		_gatilho_da_camera.add_child(simbolo)
	_pousar_simbolos_do_gatilho(false)


func _simbolo_do_gatilho(nome: String) -> Control:
	return _gatilho_da_camera.get_node(nome) as Control


func _pousar_simbolos_do_gatilho(aberto: bool) -> void:
	var mais := _simbolo_do_gatilho("SimboloMais")
	var xis := _simbolo_do_gatilho("SimboloXis")
	mais.modulate.a = 0.0 if aberto else 1.0
	mais.rotation = PI * 0.25 if aberto else 0.0
	mais.scale = Vector2.ONE
	xis.modulate.a = 1.0 if aberto else 0.0
	xis.rotation = 0.0 if aberto else -PI * 0.25
	xis.scale = Vector2.ONE
	_gatilho_da_camera.scale = Vector2.ONE


## O símbolo que sai gira 45° e some; o que entra vem girando dos -45° (ou
## +45°) e assenta com um leve repique. O card dá uma apertadinha.
func _animar_simbolos_do_gatilho(tween: Tween, abrindo: bool) -> void:
	var sai := _simbolo_do_gatilho("SimboloMais" if abrindo else "SimboloXis")
	var entra := _simbolo_do_gatilho("SimboloXis" if abrindo else "SimboloMais")
	var giro := PI * 0.25 if abrindo else -PI * 0.25
	sai.rotation = 0.0
	sai.modulate.a = 1.0
	entra.rotation = -giro
	entra.modulate.a = 0.0
	entra.scale = Vector2.ONE * 0.8
	var tempo := TEMPO_DA_TROCA_DO_GATILHO
	tween.tween_property(sai, "rotation", giro, tempo).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(sai, "modulate:a", 0.0, tempo * 0.6)
	tween.tween_property(entra, "rotation", 0.0, tempo).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(entra, "scale", Vector2.ONE, tempo).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(entra, "modulate:a", 1.0, tempo * 0.6).set_delay(tempo * 0.15)
	_gatilho_da_camera.scale = Vector2.ONE * 0.92
	tween.tween_property(_gatilho_da_camera, "scale", Vector2.ONE, tempo).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _trocar_animacao_do_menu_da_camera() -> void:
	if _animacao_do_menu_da_camera != null and _animacao_do_menu_da_camera.is_valid():
		_animacao_do_menu_da_camera.kill()
	_animacao_do_menu_da_camera = null


func menu_da_camera_aberto() -> bool:
	return _menu_da_camera_aberto


func gatilho_da_camera() -> BotaoDeIcone:
	return _gatilho_da_camera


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

	# A dica (snackbar) fica no alto da coluna: ao sumir, nada embaixo se mexe.
	_dica = Pecas.dica("")
	_dica.name = "DicaDeAcao"
	_dica.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dica.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_dica.visible = false
	coluna.add_child(_dica)
	_rotulo_da_dica = _dica.get_child(0)
	_rotulo_da_dica.add_theme_font_size_override("font_size", 17)

	_montar_aviso_de_arar(coluna)
	_montar_semente_na_mao(coluna)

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

	# Embaixo no centro só fica o "Cancelar", quando há algo em andamento. As
	# ferramentas foram para o speed dial (Vitor, 2026-12-10).
	var faixa := HBoxContainer.new()
	faixa.name = "Barra"
	faixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	faixa.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	coluna.add_child(faixa)
	_barra_de_ferramentas = faixa

	_botao_cancelar = BotaoDeIcone.new("fechar", Textos.t("ferramentas.cancelar"), 76.0, 30.0)
	_botao_cancelar.tooltip_text = Textos.t("ferramentas.cancelar_dica")
	_botao_cancelar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_botao_cancelar.pressed.connect(func() -> void: pediu_cancelar.emit())
	faixa.add_child(_botao_cancelar)
	definir_cancelar_visivel(false)

	# Os lugares do quintal (Feirinha, Depósito, Missões, Amigos), em grade no
	# canto de baixo à esquerda.
	_lugares = GridContainer.new()
	_lugares.name = "Lugares"
	_lugares.columns = 2
	_lugares.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lugares.add_theme_constant_override("h_separation", 8)
	_lugares.add_theme_constant_override("v_separation", 8)
	_raiz.add_child(_lugares)
	_lugares.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_lugares.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 16)

	_botao_da_loja = BotaoDeIcone.new("loja", Textos.t("ferramentas.loja"), 84.0, 44.0)
	_botao_da_loja.name = "BotaoDaLoja"
	_botao_da_loja.pressed.connect(func() -> void: pediu_loja.emit())
	_lugares.add_child(_botao_da_loja)

	_botao_do_deposito = BotaoDeIcone.new("deposito", Textos.t("ferramentas.deposito"), 84.0, 44.0)
	_botao_do_deposito.name = "BotaoDoDeposito"
	_botao_do_deposito.pressed.connect(func() -> void: pediu_deposito.emit())
	_lugares.add_child(_botao_do_deposito)

	_botao_das_missoes = BotaoDeIcone.new("missoes", Textos.t("ferramentas.missoes"), 84.0, 44.0)
	_botao_das_missoes.name = "BotaoDasMissoes"
	_botao_das_missoes.pressed.connect(func() -> void: pediu_missoes.emit())
	_lugares.add_child(_botao_das_missoes)
	_selo_das_missoes = _criar_selo(_botao_das_missoes, Vector2(64.0, -8.0))
	_rotulo_do_selo_das_missoes = _selo_das_missoes.get_node("Valor")

	# Amigos: só aparece quando o jogo está ligado ao servidor.
	_botao_dos_amigos = BotaoDeIcone.new("amigos", Textos.t("ferramentas.amigos"), 84.0, 44.0)
	_botao_dos_amigos.name = "BotaoDosAmigos"
	_botao_dos_amigos.visible = false
	_botao_dos_amigos.pressed.connect(func() -> void: pediu_amigos.emit())
	_lugares.add_child(_botao_dos_amigos)
	_selo_dos_amigos = _criar_selo(_botao_dos_amigos, Vector2(64.0, -8.0))
	_rotulo_do_selo_dos_amigos = _selo_dos_amigos.get_node("Valor")


const TEMPO_DO_AVISO_DE_ARAR := 5.0


func _montar_aviso_de_arar(coluna: VBoxContainer) -> void:
	var material := MaterialDeUI.card_escolhido(Tokens.CAPSULA)
	material.halo_tamanho = 0.0
	material._com_sombra(3.0, 7.0, 0.24)
	_aviso_de_arar = Estilo.painel(material.com_margens(8.0, 6.0, 8.0, 6.0))
	_aviso_de_arar.name = "AvisoDeArar"
	_aviso_de_arar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_aviso_de_arar.mouse_filter = Control.MOUSE_FILTER_STOP
	_aviso_de_arar.visible = false
	coluna.add_child(_aviso_de_arar)
	var linha := HBoxContainer.new()
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_theme_constant_override("separation", 12)
	_aviso_de_arar.add_child(linha)
	var disco := Estilo.painel(MaterialDeUI.rebaixo(24.0, Color("e8c9a0")))
	disco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disco.custom_minimum_size = Vector2(48.0, 48.0)
	linha.add_child(disco)
	var figura_do_aviso := Tokens.icone_3d("tool_rake")
	disco.add_child(Estilo.imagem(figura_do_aviso if figura_do_aviso != null else Estilo.icone("ancinho"), 40.0))
	var texto := Pecas.rotulo(Textos.t("recusas.precisa_arar"), 18)
	texto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(texto)
	var arar := Pecas.botao_de_acao(Textos.t("ferramentas.arar"))
	arar.name = "Arar"
	arar.custom_minimum_size.y = 44.0
	arar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	arar.pressed.connect(func() -> void:
		esconder_aviso_de_arar()
		pediu_arar_pelo_aviso.emit())
	linha.add_child(arar)
	var fechar := BotaoDeIcone.new("fechar", "", 44.0, 24.0)
	fechar.name = "Fechar"
	fechar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fechar.pressed.connect(esconder_aviso_de_arar)
	linha.add_child(fechar)


## Mostra o snackbar de terra sem arar no lugar da dica da ferramenta. Some
## sozinho depois de TEMPO_DO_AVISO_DE_ARAR, no Arar ou no X.
func mostrar_aviso_de_arar() -> void:
	_esconder_dica_de_acao()
	if _tween_do_aviso_de_arar != null and _tween_do_aviso_de_arar.is_valid():
		_tween_do_aviso_de_arar.kill()
	_aviso_de_arar.visible = true
	_aviso_de_arar.modulate.a = 0.0
	_tween_do_aviso_de_arar = create_tween()
	_tween_do_aviso_de_arar.tween_property(_aviso_de_arar, "modulate:a", 1.0, 0.18)
	_tween_do_aviso_de_arar.tween_interval(TEMPO_DO_AVISO_DE_ARAR)
	_tween_do_aviso_de_arar.tween_property(_aviso_de_arar, "modulate:a", 0.0, 0.35)
	_tween_do_aviso_de_arar.tween_callback(func() -> void: _aviso_de_arar.visible = false)


func esconder_aviso_de_arar() -> void:
	if _tween_do_aviso_de_arar != null and _tween_do_aviso_de_arar.is_valid():
		_tween_do_aviso_de_arar.kill()
	_aviso_de_arar.visible = false


func aviso_de_arar_visivel() -> bool:
	return _aviso_de_arar != null and _aviso_de_arar.visible


## Indicador da semente na mão: foto da planta, nome, o custo de cada plantio
## (ou quantas sementes guardadas sobram)
## e um X para largar. Aparece sempre que a ferramenta Plantar está em uso, com
## mouse ou com toque, para ficar claro o que o próximo toque vai plantar.
func _montar_semente_na_mao(coluna: VBoxContainer) -> void:
	var material := MaterialDeUI.card_escolhido(Tokens.CAPSULA)
	material.halo_tamanho = 0.0
	material._com_sombra(3.0, 7.0, 0.24)
	_semente_na_mao = Estilo.painel(material.com_margens(8.0, 5.0, 8.0, 5.0))
	_semente_na_mao.name = "SementeNaMao"
	_semente_na_mao.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_semente_na_mao.mouse_filter = Control.MOUSE_FILTER_STOP
	_semente_na_mao.visible = false
	_semente_na_mao.tooltip_text = Textos.t("hud.trocar_semente_dica")
	_semente_na_mao.gui_input.connect(func(evento: InputEvent) -> void:
		var clique := evento as InputEventMouseButton
		if clique != null and clique.pressed and clique.button_index == MOUSE_BUTTON_LEFT:
			if _seletor_recolhido:
				abrir_seletor_de_sementes()
			else:
				recolher_seletor_de_sementes())
	coluna.add_child(_semente_na_mao)

	var linha := HBoxContainer.new()
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_theme_constant_override("separation", 10)
	_semente_na_mao.add_child(linha)

	# A foto fica num disco verde-claro, para destacar do fundo creme.
	var disco := Estilo.painel(MaterialDeUI.rebaixo(26.0, Color("cfe0a8")))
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
	textos.add_child(Pecas.rotulo(Textos.t("hud.plantando"), 14, Tokens.SUCESSO, Tokens.PESO_FORTE))
	_nome_da_semente_na_mao = Pecas.rotulo("", 20)
	textos.add_child(_nome_da_semente_na_mao)

	_selo_da_contagem = Estilo.painel(MaterialDeUI.pilula(true).com_margem(12.0, 3.0))
	_selo_da_contagem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_selo_da_contagem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(_selo_da_contagem)
	_contagem_da_semente_na_mao = Pecas.rotulo_no_escuro("", 15)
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
	var foto: Texture2D = Tokens.icone_de_cultura(_semente_escolhida)
	if foto == null:
		foto = cultura.get("foto")
	_figura_da_semente_na_mao.texture = foto if foto != null else Estilo.icone("semente")
	_nome_da_semente_na_mao.text = String(cultura["nome"])
	# Sem semente guardada, mostra quanto cada plantio custa em moedas.
	var sementes := int(cultura["sementes"])
	var custo := int(cultura.get("custo", 0))
	if sementes == 1:
		_contagem_da_semente_na_mao.text = Textos.t("formas.semente_um")
	elif sementes > 1:
		_contagem_da_semente_na_mao.text = Textos.t("formas.semente_varias", sementes)
	else:
		var moedas := Textos.t("formas.moeda_um") if custo == 1 else Textos.t("formas.moeda_varias", custo)
		_contagem_da_semente_na_mao.text = Textos.t("hud.por_plantio", moedas)
	var fundo_da_contagem := MaterialDeUI.pilula(true)
	_selo_da_contagem.add_theme_stylebox_override("panel", fundo_da_contagem.com_margem(12.0, 3.0))


## O que o indicador da semente mostra, ou texto vazio se ele está escondido.
## Os testes usam isso.
func texto_da_semente_na_mao() -> String:
	if _semente_na_mao == null or not _semente_na_mao.visible:
		return ""
	return "%s · %s" % [_nome_da_semente_na_mao.text, _contagem_da_semente_na_mao.text]


## Um botão por cultura com a foto da planta madura, o nome e quantas
## sementes sobram. A semente escolhida fica verde. Cultura sem semente não
## aparece (ver _atualizar_seletor).
func _reconstruir_seletor() -> void:
	var ids: Array[String] = []
	for cultura: Dictionary in _culturas:
		ids.append(String(cultura["id"]))
	if ",".join(ids) != ",".join(_botoes_de_semente.keys()):
		for filho in _seletor.get_children():
			filho.queue_free()
		_botoes_de_semente.clear()
		for id in ids:
			var botao := BotaoDeIcone.new("semente", id, 76.0, 44.0)
			botao.name = "Semente_" + id
			botao.pressed.connect(func() -> void: pediu_semente.emit(id))
			botao.gui_input.connect(_ao_mexer_na_semente.bind(id, botao))
			_seletor.add_child(botao)
			_botoes_de_semente[id] = botao
	for cultura: Dictionary in _culturas:
		var id := String(cultura["id"])
		var botao: BotaoDeIcone = _botoes_de_semente[id]
		var foto: Texture2D = Tokens.icone_de_cultura(id)
		if foto == null:
			foto = cultura.get("foto")
		var sementes := int(cultura["sementes"])
		var custo := int(cultura.get("custo", 0))
		botao.definir_figura(foto if foto != null else Estilo.icone("semente"), 40.0)
		# Com semente guardada, o plantio sai de graça: o rótulo mostra quantas.
		botao.definir_texto(Textos.t("hud.semente_rotulo", [String(cultura["nome"]), sementes if sementes > 0 else custo]))
		botao.tooltip_text = Textos.t("hud.semente_dica_guardadas", [String(cultura["nome"]), sementes]) if sementes > 0 \
				else Textos.t("hud.semente_dica", [String(cultura["nome"]), custo])
		botao.ativo = id == _semente_escolhida
	_atualizar_seletor()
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
			_atualizar_seletor()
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
	_faixa_da_visita = Estilo.painel(MaterialDeUI.painel().com_margem(18.0, 10.0))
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
	_faixa_da_edicao = Estilo.painel(MaterialDeUI.painel().com_margem(18.0, 10.0))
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
	_aviso = Estilo.painel(MaterialDeUI.card(Tokens.CAPSULA).com_margem(26.0, 9.0))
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

	var painel := Estilo.painel(MaterialDeUI.painel().com_margem(28.0, 24.0))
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
## O que fazer no passo da vez do tutorial. Não há mais balão flutuante
## apontando (Vitor, 2026-12-09: ficava preso e atrapalhava): a frase vai no
## painel "Primeiros passos" do alto. `_ponto` fica por compatibilidade.
func mostrar_dica(texto: String, _ponto: Vector2 = Vector2.ZERO) -> void:
	_texto_do_balao = texto
	if tutorial != null and tutorial.visible:
		tutorial.definir_frase(texto)


func esconder_dica() -> void:
	_texto_do_balao = ""


## Texto da dica do tutorial (no painel), ou vazio se não há.
func texto_da_dica() -> String:
	return _texto_do_balao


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
		"camera":
			return _gatilho_da_camera
		"roleta", "rankings", "season":
			return _atalhos.get_node_or_null({"roleta": "BotaoDaRoleta", "rankings": "BotaoDosRankings", "season": "BotaoDaSeason"}[nome]) as Control
	# Com o speed dial fechado, a dica aponta para o gatilho dele.
	if _botoes_de_ferramenta.has(nome) and not _menu_da_camera_aberto:
		return _gatilho_da_camera
	return _botoes_de_ferramenta.get(nome)


func _process(delta: float) -> void:
	_tempo += delta
	# O tempo da gaveta Info corre ao vivo (os segundos mudam a cada segundo).
	if _tempo >= _proxima_atualizacao_dos_detalhes and detalhes_do_menu_abertos():
		_proxima_atualizacao_dos_detalhes = _tempo + 0.25
		_atualizar_detalhes_do_menu()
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
