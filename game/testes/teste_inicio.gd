extends Node3D
## O quintal: a cena do jogo na Fase 1A.
##
## A área jogável é uma grade de casas, formada pelos terrenos do jogador. Não
## existe lote pronto: o jogador escolhe a ferramenta Terra, toca na casa e o
## personagem vai até lá preparar o tile. Depois planta, espera crescer, colhe
## com a foice, vende no depósito, escolhe a semente na loja e compra o terreno
## vizinho. Um tile pode ser levado para outra casa (Mover) ou apagado de vez
## (Excluir).
##
## Cada toque vira uma ordem na fila. O personagem anda até a casa, desviando
## da plantação, trabalha pelo tempo da ação com o indicador de carregamento
## acima da cabeça, e só quando o anel fecha é que o efeito e o custo são
## aplicados. Tocar de novo numa casa que está na fila cancela aquela ordem.
## As regras ficam em core/farm.gd; aqui fica só a apresentação.
##
## O relógio do jogo é a hora do sistema, e o estado é salvo depois de cada
## operação (SaveRepository): fechar e abrir de novo mostra tudo como estava,
## com o que amadureceu nesse tempo.
##
## Sem ordem na fila, o personagem anda livre: toque na grama ou use as setas
## (e WASD, com a câmera seguindo; na câmera livre, WASD move a câmera). A câmera gira, inclina e aproxima (ver game/world/camera_rig.gd).
##
## Argumentos depois de `--`: `--demo` roda a demonstração sozinha, para
## gravar; `--sem-save` não lê nem grava o save; `--save=<caminho>` usa outro
## arquivo de save; `--novo` começa uma partida nova, apagando o save.

## A conta foi excluída e o aparelho voltou ao zero (só quando a cena não é
## a principal, como nos testes; na principal a cena recarrega).
signal conta_excluida
## O jogador saiu da conta, ou escolheu jogar como convidado na tela de saída
## (só quando a cena não é a principal, como nos testes).
signal saiu_da_conta
signal recomecou_como_convidado

const CAMINHO_CULTURAS := "res://data/culturas.json"
const CAMINHO_LOJA := "res://data/loja.json"
const CAMINHO_SOCIAL := "res://data/social.json"
const CAMINHO_LEGAL := "res://data/legal.json"
const SHADER_CHAO: Shader = preload("res://shaders/solo_e_grama.gdshader")
## O mesmo chão com o ruído lido de uma textura: níveis de qualidade baixo e médio.
const SHADER_CHAO_LEVE: Shader = preload("res://shaders/solo_e_grama_leve.gdshader")
const TEXTURA_DE_RUIDO: Texture2D = preload("res://assets/texturas/ruido.png")
const SHADER_GRADE: Shader = preload("res://shaders/grade_de_casas.gdshader")
## Raio, em metros, em que a grade aparece em volta do ponto apontado.
const RAIO_DA_GRADE := 6.0
const SHADER_MARCADOR: Shader = preload("res://shaders/marcador_de_casa.gdshader")
const SHADER_COR: Shader = preload("res://shaders/toon_cor.gdshader")

## Semente que a ferramenta Plantar usa no começo, se o jogador tiver.
const CULTURA_INICIAL := "milho"
## Pés por lado do tile, quando a cultura não diz (data/culturas.json).
const PLANTAS_POR_LADO := 3
## Texels da máscara do chão por unidade de 0,5 m: o canto de um canteiro pode
## cair em qualquer unidade.
const TEXELS_POR_UNIDADE := 1
const MARGEM_DA_MASCARA := 2
## Distância da cerca até a borda da área jogável, em metros.
const FOLGA_DA_CERCA := 0.45
## O personagem para a esta distância da borda do tile, do lado de fora.
const FOLGA_DE_TRABALHO := 0.35
## Distância mínima entre o personagem e a cerca no passeio livre.
const FOLGA_DO_PASSEIO := 0.45

const COR_VALIDO := Color(0.45, 0.92, 0.35)
const COR_INVALIDO := Color(0.96, 0.30, 0.24)
const COR_FILA := Color(1.0, 0.82, 0.30)
const COR_FOCO := Color(1.0, 1.0, 1.0)
const COR_ORIGEM := Color(0.24, 0.77, 0.73)

const ACAO_TERRA := "colocar_terra"
const ACAO_PLANTAR := "plantar"
## Arar de novo o canteiro que já foi colhido (Vitor, 2026-12-11).
const ACAO_ARAR := "arar"
const ACAO_COLHER := "colher"
const ACAO_MOVER := "mover"
const ACAO_EXCLUIR := "excluir"
## Regar a planta de um amigo, no modo visita.
const ACAO_AJUDAR := "ajudar"
## Abas da loja que não são de sementes (os nomes vêm de data/loja.json).
const ABA_CONSTRUCOES := "Construções"
const ABA_MATERIAIS := "Materiais"
const ABA_DECORACAO := "Decoração"
const ABA_ANIMAIS := "Animais"
const ABA_EXPANSOES := "Expansões"
const ABA_FERRAMENTAS := "Ferramentas"
## Id do item "uma casa de terreno" na aba Expansões.
const ITEM_CASA := "casa"
## Com a janela de amigos fechada, o selo do botão não busca novidades mais
## vezes do que isto, em milissegundos.
## Ao sair da conta, quanto tempo o jogo espera a fila subir antes de perguntar.
const ESPERA_DA_FILA_AO_SAIR_S := 8.0
const INTERVALO_DAS_NOVIDADES_MS := 30000

## De quanto em quanto tempo, em segundos, o HUD confere o que muda sozinho
## (tiles que amadurecem).
const INTERVALO_DE_CONFERENCIA := 0.25
## De quanto em quanto tempo os selos de colheita são conferidos, em segundos.
const INTERVALO_DOS_SELOS := 0.2
## De quanto em quanto tempo, no máximo, um canteiro parado é conferido, em segundos.
const ESPERA_MAXIMA_DAS_PLANTAS := 4.0
## Altura, em metros, de onde saem o popup e o produto da colheita.
const ALTURA_DA_RECOMPENSA := 1.1

## Lado do cursor do mouse, em pixels.
const LADO_DO_CURSOR := 48
## Lado do cursor de plantio (seta com a planta num disco), em pixels. Os
## navegadores aceitam cursor de até 128 px.
const LADO_DO_CURSOR_DE_PLANTIO := 72
## Com a barrinha aberta, um arrasto que começa até esta distância (pixels) do
## centro do fantasma arrasta o fantasma em vez da câmera.
const RAIO_PARA_PEGAR_O_FANTASMA := 90.0
## Arrasto menor que isto, em pixels, ainda conta como toque.
const LIMIAR_DE_ARRASTO := 8.0
## Faixa da borda da janela que leva a câmera livre, em fração da largura (nos
## lados) e da altura (em cima e embaixo).
const FAIXA_DA_BORDA := 0.05
## Bem na entrada da faixa a câmera já anda com esta fração da velocidade; no
## fim da janela, com toda.
const BORDA_FORCA_MINIMA := 0.35
const SEM_CASA := Vector2i(-99, -99)

enum Fase { PARADO, ANDANDO, TRABALHANDO }
## TERRA é o Preparar (pá): abre canteiro na grama. ARAR (ancinho) ara o
## canteiro colhido (Vitor, 2026-12-13).
enum Ferramenta { NENHUMA, TERRA, PLANTAR, COLHER, MOVER, EXCLUIR, ARAR }

## Nome de cada ferramenta na interface (o mesmo dos sinais do HUD).
const NOMES_DAS_FERRAMENTAS := {
	Ferramenta.NENHUMA: "nenhuma",
	Ferramenta.TERRA: "terra",
	Ferramenta.PLANTAR: "plantar",
	Ferramenta.COLHER: "colher",
	Ferramenta.MOVER: "mover",
	Ferramenta.EXCLUIR: "excluir",
	Ferramenta.ARAR: "arar",
}

var _config: Dictionary = {}
## Todas as culturas de data/culturas.json, por id.
var _culturas: Dictionary = {}
## Semente que a ferramenta Plantar usa agora.
var _cultura_escolhida := CULTURA_INICIAL
## Última semente comprada com a Feirinha aberta: vai para a mão quando ela fechar.
var _semente_da_compra := ""
## Fotos das fases de cada cultura (id -> Array de Texture2D), para a loja,
## o seletor de sementes e o cursor de plantio.
var _fotos: Dictionary = {}
var _fazenda: Farm
## Lado da casa (território), em metros.
var _tamanho := 2.0
## Unidades da grade fina por casa, e o lado da unidade em metros.
var _upc := Grade.UNIDADES_POR_CASA
var _lado := Grade.METROS_POR_UNIDADE
## Relógio do jogo: a hora do sistema, em segundos. É ele que as regras e as
## plantas recebem.
var _relogio := 0.0
## Segundos somados ao relógio. Só os testes usam, para o tempo passar depressa.
var _adianto := 0.0
var _demonstracao := false
var _repositorio: SaveRepository
## Liga o jogo ao servidor. Nulo quando o jogo roda só no aparelho
## (demonstração, testes, `--offline`, ou sem data/servidor.json).
var _sinc: Sincronizador
var _premium: Premium
## Havia um save no aparelho quando o jogo abriu.
var _save_existia := false
## O save do aparelho já foi conferido com o servidor alguma vez. Enquanto
## não, ele é progresso de antes da conta e sobe na primeira entrada.
var _save_ja_online := false
## A próxima diferença para o servidor é esperada (XP de uma rega, por
## exemplo): a fazenda é atualizada sem aviso.
var _mudanca_esperada := false
## Limites de data/social.json (o servidor é quem aplica; aqui é só texto).
var _social: Dictionary = {}
## Última resposta de `amigos()` e de `novidades()` do servidor.
var _dados_dos_amigos: Dictionary = {}
var _novidades: Dictionary = {}
## Ajudas recebidas já mostradas nesta sessão (o servidor só manda uma vez).
var _ajudas_da_sessao: Array = []
## Presentes recebidos nesta sessão: ficam na aba Presentes com Retribuir.
var _presentes_recebidos_da_sessao: Array = []
## A caixa "Chegaram presentes!" aparece uma vez por sessão.
var _caixa_de_presentes_mostrada := false
var _buscando_amigos := false
var _ultima_busca_de_novidades := -INTERVALO_DAS_NOVIDADES_MS
var _amigo_a_remover := ""
## O que o servidor disse da conta: {anonima, email, google}. Vazio até saber.
var _conta: Dictionary = {}
## Hora (do aparelho) da última vez em que o servidor confirmou a fazenda.
var _ultimo_envio := 0.0
## Depois de "Trocar de conta" a cena recarrega: a tela de saída já abre no
## passo de entrar. Variável da classe, para atravessar a recarga.
static var _abrir_entrar_ao_voltar := false
## Visita em curso: {"dono": cartão do amigo, "restantes": {hoje, nesta_fazenda},
## "por_planta": int, "ajudas": {casa -> quantas}}. Vazio quando o jogador
## está na própria fazenda.
var _visita: Dictionary = {}
## A fazenda do jogador enquanto ele visita um amigo (aí `_fazenda` é a do amigo).
var _minha_fazenda: Farm
## Parte de cada id de operação que muda a cada abertura do jogo.
var _semente_dos_ids := ""
var _contador_de_ids := 0
var _tempo_da_conferencia := 0.0
## Dicas da primeira sessão que o jogador já cumpriu (nome -> true).
var _dicas: Dictionary = {}
## O que fazer com a resposta da confirmação aberta.
var _ao_confirmar := Callable()

var _camera: Camera3D
var _suporte_da_camera: CameraRig
var _fazendeiro: Farmer
var _hud: FarmHud
## Canteiro do último snackbar de terra sem arar: o Arar dele ara esse canteiro.
var _casa_do_aviso_de_arar := SEM_CASA
var _indicador: ActionIndicator
var _camada_do_indicador: CanvasLayer
var _cerca: Cerca
var _cenario: Cenario
var _celeiro: Celeiro
## A ferramenta Mover pegou a construção do depósito, e não um tile.
var _movendo_deposito := false
## Construção ou decoração que o jogador está pondo ou mudando de lugar:
## {"tipo", "rot", "de", "obra"}. "de" é o canto de onde ela saiu, ou SEM_CASA
## se veio dos guardados. "obra" diz que é o lugar de uma obra nova: nada foi
## pago ainda, e sair não custa nada. Vazio quando não há nada na mão.
var _na_mao: Dictionary = {}
## Obra que espera a confirmação do jogador: {"tipo", "canto", "rot"}.
var _obra_a_iniciar: Dictionary = {}
## Canto da obra que a janela de obra está mostrando.
var _obra_aberta := SEM_CASA
## Canto do estábulo com a janela aberta, ou SEM_CASA.
var _estabulo_aberto := SEM_CASA
## Material de obra que vai junto com o presente para um amigo.
var _material_do_presente := ""
var _fotos_dos_materiais: Dictionary = {}
var _previa: ObjetoDoTerreno
## Verdadeiro enquanto o jogador escolhe casas para comprar, uma por toque.
var _comprando_casa := false
## Canto -> ObjetoDoTerreno do que está no chão.
var _objetos_no_mundo: Dictionary = {}
## As cercas do terreno (todas num nó só, com MultiMesh) e a prévia da cerca na mão.
var _cercas_no_mundo: CercasDoTerreno
var _previa_da_cerca: CercasDoTerreno
var _cerca_a_guardar := Cercas.SEM_CERCA
var _alvo_do_menu_cerca := Cercas.SEM_CERCA
## As arestas com cerca que barram o passo (refeitas a cada mudança nas cercas).
var _arestas_com_cerca: Dictionary = {}
var _raiz_dos_objetos: Node3D
var _fotos_dos_objetos: Dictionary = {}
var _objeto_a_guardar := SEM_CASA
## Terrenos do jogador que o cenário já levou em conta.
var _terrenos_do_cenario := "?"
## O arrasto de semente em curso já plantou em algum tile.
var _plantou_no_arrasto := false
## Opções de interface no mesmo arquivo do som (user://opcoes.cfg).
const SECAO_DA_INTERFACE := "interface"
const CHAVE_DAS_DICAS_DE_ACAO := "dicas_de_acao"
const CHAVE_DO_IMA := "ima"
## Já viu o aviso de versão beta neste aparelho (mostra uma vez só).
const CHAVE_DO_AVISO_BETA := "aviso_beta_visto"
## Moldura do perfil escolhida neste aparelho.
const CHAVE_DA_MOLDURA := "moldura"
## Última equipada que o servidor mandou, para seguir só quando muda.
var _moldura_do_servidor := ""
var _material_do_chao: ShaderMaterial
# id do terreno à venda -> Node3D com a placa e o contorno.
var _placas: Dictionary = {}
var _imagem_do_solo: Image
var _textura_do_solo: ImageTexture
## Qual canteiro ocupa cada texel da máscara (RG8, um número de 16 bits por
## canteiro, 0 = nenhum). O chão desenha uma linha de grama onde dois
## canteiros diferentes se encostam.
var _imagem_dos_canteiros: Image
var _textura_dos_canteiros: ImageTexture
var _canto_da_mascara := Vector2i.ZERO
var _material_da_grade: ShaderMaterial
var _opacidade_da_grade := 0.0
var _tween_da_grade: Tween
var _fantasma: MeshInstance3D
var _material_do_fantasma: ShaderMaterial
var _marcador_da_origem: MeshInstance3D
var _marcador_do_destino: MeshInstance3D
var _raiz_dos_marcadores: Node3D
var _raiz_das_plantas: Node3D
# Um selo por canteiro maduro, flutuando acima dele (desenhados em lote).
var _selos: SelosDeColheita
## Os selos são conferidos cinco vezes por segundo, e não a cada quadro.
var _tempo_dos_selos := 0.0
# Vector2i -> Array de CropPlant. As plantas de uma casa são criadas no
# primeiro plantio e reaproveitadas nos seguintes da mesma cultura.
var _plantas: Dictionary = {}
# Vector2i -> id da cultura das plantas criadas na casa.
var _cultura_das_plantas: Dictionary = {}
## Desenho em lote das plantas paradas.
var _campo: CampoDePlantas
## Verdadeiro enquanto várias ordens entram de uma vez.
var _interface_em_espera := false
## Casa -> instante (relógio do aparelho) da próxima atualização das plantas dela.
var _proxima_das_plantas: Dictionary = {}
## Casa -> instante até o qual as plantas dela são atualizadas todo quadro.
var _acordadas_ate: Dictionary = {}
var _relogio_das_plantas := 0.0

var _ferramenta := Ferramenta.NENHUMA
## Tile escolhido na ferramenta Mover, à espera do destino.
var _origem_do_movimento := SEM_CASA
## Tile à espera da resposta da confirmação de exclusão.
var _casa_a_excluir := SEM_CASA
## O alvo da ferramenta: o canto (em unidades) do canteiro sob o ponteiro, ou
## o canto onde um canteiro novo ficaria.
var _casa_em_foco := Vector2i.ZERO
## A unidade de 0,5 m sob o ponteiro, e o ponto do chão em metros (x, z).
var _unidade_em_foco := Vector2i.ZERO
var _ponto_em_foco := Vector2.ZERO
var _tem_foco := false
## Plantação madura ou construção com produção pronta sob o ponteiro, que o
## toque colhe sem a ferramenta Colher (Vitor, 2026-12-10). Vazio se não há.
## {"tipo": "canteiro" ou "objeto", "canto": Vector2i}.
var _colheita_automatica: Dictionary = {}
## O que o menu de ações aberto vai mover, excluir ou abrir.
## {"tipo": "canteiro", "objeto" ou "celeiro", "canto": Vector2i}.
var _alvo_do_menu: Dictionary = {}
var _ponteiro_do_ultimo_toque := Vector2.ZERO
## Ímã ligado (Opções): ao pôr algo, o canto puxa para a beira de quem está
## perto. Shift desliga enquanto estiver apertado.
var _ima := true
# nome da ferramenta -> {"textura": Texture2D, "ponta": Vector2}
var _cursores: Dictionary = {}

# Toque e arrasto.
var _apertou := false
## Onde está o mouse de verdade (não o emulado pelo toque), para a rolagem pela
## borda. `_ponteiro_na_janela` cai quando o mouse sai ou a janela perde o foco.
var _ponteiro := Vector2.ZERO
var _ponteiro_na_janela := false
var _botoes_do_ponteiro := 0
var _ponto_do_aperto := Vector2.ZERO
var _arrastando := false
var _toques: Dictionary = {}
var _distancia_dos_toques := 0.0
## Meio dos dois dedos no último quadro: arrastar com dois dedos gira a câmera.
var _meio_dos_toques := Vector2.ZERO
## O sol: o alcance da sombra cresce quando a câmera se afasta.
var _sol: DirectionalLight3D
var _qualidade: Qualidade
## Quanto cada clique da roda e cada toque nos botões + e - aproxima. Com o
## zoom indo de ~40 m a ~0,6 m, passos maiores evitam dezenas de cliques.
const PASSO_DA_RODA := 0.85
const PASSO_DO_BOTAO := 0.7
## Arquivo das opções do aparelho (som e modo da câmera).
var _caminho_das_opcoes := Som.CAMINHO_DAS_OPCOES
var _aviso_beta_pendente := false
## Direção que a demonstração manda o personagem andar, no lugar do teclado.
var _entrada_da_demonstracao := Vector2.ZERO

# Cada ordem: {"tipo": String, "casa": Vector2i, "marcador": Node3D}. A ordem
# de mover tem também "destino" e "marcador_do_destino".
var _fila: Array[Dictionary] = []
var _ordem: Dictionary = {}
var _fase := Fase.PARADO
var _tempo_da_acao := 0.0
var _duracao_da_acao := 1.0
var _velocidade_base := 3.0
var _som: Som
## Passo do tutorial mostrado da última vez (para tocar o som do passo novo).
var _passo_do_tutorial := "?"
## Barrinha do celular (Vitor, 2026-12-11): com o toque, o fantasma fica onde
## o dedo tocou e só o ✓ da barrinha coloca. `_lugar_pendente` diz se ela está
## aberta; `_chao_pendente` é o ponto do chão onde o fantasma ficou.
var _lugar_pendente := false
var _tipo_pendente := ""
var _chao_pendente := Vector3.ZERO
## Arrastando o fantasma com o dedo (o arrasto começou em cima dele).
var _arrastando_fantasma := false
## O último clique veio de um dedo (mouse emulado pelo toque).
var _clique_por_toque := false
## `-- --barrinha`: usa a barrinha também com o mouse (para testar no PC).
var _barrinha_sempre := false
## Durante o ✓ da barrinha o toque segue o caminho de sempre.
var _confirmando_lugar := false


func _ready() -> void:
	var argumentos := OS.get_cmdline_user_args()
	if has_meta("argumentos_de_teste"):
		# Os testes de cena passam os argumentos por aqui.
		argumentos = get_meta("argumentos_de_teste")
	_barrinha_sempre = "--barrinha" in argumentos
	if "--demo" in argumentos:
		# Demonstração para gravar: roda sozinha e ignora mouse e teclado.
		_demonstracao = true
		get_viewport().gui_disable_input = true
		# A gravação fica sempre em 16:9, mesmo que a janela mude de tamanho.
		get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP

	_config = Regras.jogo()
	var culturas := _carregar_json(CAMINHO_CULTURAS)
	_culturas = culturas
	if not _culturas.has(_cultura_escolhida) and not _culturas.is_empty():
		_cultura_escolhida = String(_culturas.keys()[0])
	_fazenda = Farm.new(_config, culturas)
	_social = _carregar_json(CAMINHO_SOCIAL)
	var area: Dictionary = _config.get("area_jogavel", {})
	_tamanho = float(area.get("tamanho_da_casa", 2.0))
	_upc = _fazenda.unidades_por_casa
	_lado = _tamanho / float(_upc)
	_semente_dos_ids = "%x%04x" % [int(Time.get_unix_time_from_system() * 1000.0), randi() % 65536]
	_relogio = _agora()

	_abrir_save(argumentos)
	_abrir_servidor(argumentos)
	_montar_som(argumentos)

	_montar_ambiente()
	_montar_qualidade(argumentos)
	_montar_chao()
	_montar_cenario()
	_montar_cerca()
	_montar_celeiro()
	_montar_objetos()
	_montar_grade_e_marcadores()
	_montar_fazendeiro()
	_montar_camera()
	_montar_interface(culturas)
	_preparar_cursores()
	_remontar_do_estado()
	_atualizar_placas()
	_atualizar_interface()
	_fotografar_tudo(culturas)

	_som.comecar_musica()
	_conferir_sessao_na_abertura()
	if _demonstracao:
		_rodar_demonstracao()


func _notification(o_que: int) -> void:
	# Mouse fora da janela, ou janela sem foco: a borda não leva a câmera.
	if o_que == NOTIFICATION_WM_MOUSE_EXIT or o_que == NOTIFICATION_WM_WINDOW_FOCUS_OUT \
			or o_que == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_ponteiro_na_janela = false
	# Fechar a janela, sair do aplicativo ou mandar para o fundo: salva antes.
	if o_que == NOTIFICATION_WM_CLOSE_REQUEST or o_que == NOTIFICATION_APPLICATION_PAUSED \
			or o_que == NOTIFICATION_WM_GO_BACK_REQUEST or o_que == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_salvar()
	# O jogo voltou para a frente: confere se algo mudou no servidor.
	if (o_que == NOTIFICATION_APPLICATION_RESUMED or o_que == NOTIFICATION_APPLICATION_FOCUS_IN) and _sinc != null:
		_sinc.conferir_agora()


# --- Relógio, save e ids de operação ---

## A hora do jogo. Com servidor, é a hora dele: o relógio do aparelho pode
## estar errado, e quem decide se a planta amadureceu é o servidor.
func _agora() -> float:
	var agora := Time.get_unix_time_from_system() + _adianto
	return _sinc.hora_do_servidor(agora) if _sinc != null else agora


## Id novo para uma operação econômica. O mesmo id nunca é aplicado duas vezes
## (Farm guarda os que já passaram).
func _novo_id() -> String:
	_contador_de_ids += 1
	return "%s-%d" % [_semente_dos_ids, _contador_de_ids]


## Escolhe onde o save fica e carrega o que houver. A demonstração e
## `--sem-save` usam um repositório que não guarda nada.
func _abrir_save(argumentos: PackedStringArray) -> void:
	if _demonstracao or "--sem-save" in argumentos:
		_repositorio = SaveRepository.new()
		return
	var caminho := LocalSaveRepository.CAMINHO_PADRAO
	for argumento in argumentos:
		if argumento.begins_with("--save="):
			caminho = argumento.trim_prefix("--save=")
	_repositorio = LocalSaveRepository.new(caminho)
	if "--novo" in argumentos:
		_repositorio.apagar()
	var save := SaveData.migrar(_repositorio.carregar())
	if save.is_empty():
		return
	_save_existia = true
	_save_ja_online = bool(save.get("online", false))
	_fazenda.carregar(save["fazenda"])
	var sessao: Dictionary = save.get("sessao", {})
	var escolhida := String(sessao.get("cultura_escolhida", _cultura_escolhida))
	if _culturas.has(escolhida):
		_cultura_escolhida = escolhida
	var dicas: Variant = sessao.get("dicas", {})
	if typeof(dicas) == TYPE_DICTIONARY:
		_dicas = (dicas as Dictionary).duplicate()


func _salvar() -> void:
	if _repositorio == null or _fazenda == null:
		return
	var sessao := {"cultura_escolhida": _cultura_escolhida, "dicas": _dicas}
	var save := SaveData.montar(_fazenda_do_jogador().para_dicionario(), sessao, _agora())
	if _save_ja_online:
		save["online"] = true
	_repositorio.salvar(save)
	if _sinc != null:
		_sinc.definir_sessao(sessao)


# --- Servidor ---

## Liga o jogo ao servidor, se houver um. Os testes entregam um servidor de
## mentira pela meta "servidor_de_teste"; fora isso, a demonstração, os testes
## de cena, `--sem-save` e `--offline` rodam só no aparelho.
func _abrir_servidor(argumentos: PackedStringArray) -> void:
	var servidor: Servidor = null
	if has_meta("servidor_de_teste"):
		servidor = get_meta("servidor_de_teste")
	elif _demonstracao or has_meta("argumentos_de_teste") or "--sem-save" in argumentos or "--offline" in argumentos:
		return
	else:
		var config := ServidorSupabase.ler_config()
		if config.is_empty():
			return
		servidor = ServidorSupabase.new(config)
		servidor.name = "Servidor"
		add_child(servidor)
		var telemetria := get_node_or_null("/root/Telemetria")
		if telemetria != null:
			telemetria.conectar(servidor)
	_sinc = Sincronizador.new()
	_sinc.name = "Sincronizador"
	_sinc.servidor = servidor
	for argumento in argumentos:
		if argumento.begins_with("--fila="):
			_sinc.caminho_da_fila = argumento.trim_prefix("--fila=")
	_sinc.fornecer_save = _save_para_migrar
	_sinc.estado_recebido.connect(_ao_receber_estado)
	_sinc.situacao_mudou.connect(_atualizar_conexao)
	_sinc.cliente_desatualizado.connect(_ao_ficar_desatualizado)
	_sinc.fila_guardada_a_parte.connect(func(_caminho: String) -> void: _hud.mostrar_aviso(Textos.t("versao.fila_guardada")))
	servidor.conta_trocada.connect(_ao_trocar_de_conta)
	servidor.sessao_venceu.connect(_ao_vencer_sessao)
	servidor.retorno_concluido.connect(_ao_concluir_retorno)
	add_child(_sinc)


## O save do aparelho que ainda não passou pelo servidor, para subir na
## primeira entrada da conta. Vazio se não há progresso de antes da conta.
## Também sobe quando há ações na fila: o jogador jogou nesta conta e o
## servidor nunca respondeu (a conta segue vazia, revisão 0). Sem isso a fila
## seria refeita em cima de uma fazenda nova, com o relógio de agora, e quase
## tudo seria recusado. O Sincronizador só usa o save se a revisão for 0.
func _save_para_migrar() -> Dictionary:
	var jogou_sem_resposta := _sinc != null and _sinc.pendentes() > 0
	if not jogou_sem_resposta and (not _save_existia or _save_ja_online):
		return {}
	var sessao := {"cultura_escolhida": _cultura_escolhida, "dicas": _dicas}
	return SaveData.montar(_fazenda_do_jogador().para_dicionario(), sessao, _agora())


## A fazenda do jogador, mesmo quando a tela mostra a de um amigo.
func _fazenda_do_jogador() -> Farm:
	return _minha_fazenda if _minha_fazenda != null else _fazenda


## Manda para o servidor uma ação que as regras do aparelho já aceitaram.
func _enviar(tipo: String, dados: Dictionary, id_op: String = "") -> void:
	if _sinc != null:
		_sinc.registrar(tipo, dados, id_op if id_op != "" else _novo_id())


## O servidor respondeu e não há ação esperando para subir. Se o aparelho
## mostra a mesma fazenda, só acerta o instante de cada plantio. Se mostra
## outra (ação recusada, ajuda de um amigo, outro aparelho), adota a do servidor.
func _ao_receber_estado(estado: Dictionary, houve_recusa: bool) -> void:
	var do_servidor: Variant = estado.get("fazenda")
	if typeof(do_servidor) != TYPE_DICTIONARY:
		return
	var primeira_vez := not _save_ja_online
	_save_ja_online = true
	_ultimo_envio = Time.get_unix_time_from_system()
	if primeira_vez and not _save_existia:
		# Aparelho sem save: as escolhas guardadas na conta voltam.
		_adotar_sessao(estado.get("sessao"))
	_relogio = _agora()
	var esperada := _mudanca_esperada
	_mudanca_esperada = false
	# Gemas que chegaram sem o jogador pedir nada nesta tela: a sorte de uma
	# venda ou um pagamento confirmado.
	var gemas_novas := int(do_servidor.get("gemas", 0)) - _fazenda_do_jogador().gemas
	if gemas_novas > 0 and not esperada and not primeira_vez:
		_hud.mostrar_aviso(Textos.t("avisos.gema_um") if gemas_novas == 1 else Textos.t("avisos.gema_varias", gemas_novas))
	if _minha_fazenda != null:
		# Visitando um amigo: a fazenda do jogador é acertada fora da tela.
		if Operacoes.resumo(do_servidor) != Operacoes.resumo(_minha_fazenda.para_dicionario()):
			_minha_fazenda.carregar(do_servidor)
			_atualizar_interface()
	elif Operacoes.resumo(do_servidor) == Operacoes.resumo(_fazenda.para_dicionario()):
		# Mesma fazenda: valem os instantes e os totais do servidor (plantio,
		# produção das construções e o que conta para as missões).
		_acertar_plantios(do_servidor)
		_fazenda.carregar(do_servidor)
		_atualizar_interface()
	elif _mesmo_terreno(do_servidor, _fazenda.para_dicionario()):
		# Só mudou o que o jogador tem (moedas, sementes, XP): nada a refazer.
		_acertar_plantios(do_servidor)
		_fazenda.carregar(do_servidor)
		_atualizar_interface()
		if houve_recusa:
			_hud.mostrar_aviso(Textos.t("avisos.sincronia_corrigida"))
	else:
		_adotar_fazenda(do_servidor)
		if houve_recusa:
			_hud.mostrar_aviso(Textos.t("avisos.sincronia_corrigida"))
		elif not primeira_vez and not esperada:
			_hud.mostrar_aviso(Textos.t("avisos.fazenda_atualizada"))
	_salvar()
	_conferir_novidades()


## Verdadeiro se as duas fazendas têm os mesmos terrenos, o mesmo celeiro e os
## mesmos tiles com as mesmas culturas (os três últimos campos do resumo).
func _mesmo_terreno(a: Dictionary, b: Dictionary) -> bool:
	return Operacoes.resumo_do_terreno(a) == Operacoes.resumo_do_terreno(b)


func _adotar_sessao(sessao: Variant) -> void:
	if typeof(sessao) != TYPE_DICTIONARY:
		return
	var escolhida := String(sessao.get("cultura_escolhida", _cultura_escolhida))
	if _culturas.has(escolhida):
		_cultura_escolhida = escolhida
	var dicas: Variant = sessao.get("dicas", {})
	if typeof(dicas) == TYPE_DICTIONARY and not (dicas as Dictionary).is_empty():
		_dicas = (dicas as Dictionary).duplicate()


## O instante do plantio é o do servidor (a ação chega lá um pouco depois do
## toque, ou bem depois se o jogador estava sem rede).
func _acertar_plantios(do_servidor: Dictionary) -> void:
	for item: Variant in do_servidor.get("casas", []):
		if typeof(item) != TYPE_DICTIONARY or String(item.get("cultura", "")) == "":
			continue
		var casa := Vector2i(int(item.get("x", 0)), int(item.get("y", 0)))
		var quando := float(item.get("plantado_em", 0.0))
		if _fazenda.estado_da_casa(casa) != Farm.Estado.PLANTADO or absf(_fazenda.plantado_em(casa) - quando) < 0.001:
			continue
		_fazenda.definir_plantado_em(casa, quando)
		_acordar_plantas(casa)
		if _plantas.has(casa):
			for planta: CropPlant in _plantas[casa]:
				planta.acertar_plantio(quando)


## Troca a fazenda do aparelho pela do servidor e refaz o que está na tela.
func _adotar_fazenda(do_servidor: Dictionary) -> void:
	_limpar_mundo()
	_fazenda.carregar(do_servidor)
	_montar_mundo()


## Tira da tela tudo o que depende da fazenda atual: ordens, terra, plantas,
## selos e a cor do terreno. Vem antes de trocar a fazenda.
func _limpar_mundo() -> void:
	_cancelar_tudo()
	_sair_da_edicao()
	_origem_do_movimento = SEM_CASA
	_movendo_deposito = false
	for canto: Vector2i in _objetos_no_mundo:
		(_objetos_no_mundo[canto] as Node3D).queue_free()
	_objetos_no_mundo.clear()
	for casa in _fazenda.casas_com_terra():
		_pintar_casa(casa, 0.0, false)
		_limpar_plantas(casa)
	_selos.limpar()
	for id in _fazenda.terrenos_do_jogador():
		_pintar_dono(_fazenda.retangulo_do_terreno(id), 0.0, false)


## Mostra a fazenda atual do zero. Vem depois de trocar a fazenda.
func _montar_mundo() -> void:
	for id in _fazenda.terrenos_do_jogador():
		_pintar_dono(_fazenda.retangulo_do_terreno(id), 1.0, false)
	_remontar_do_estado()
	_atualizar_cerca()
	_atualizar_placas()
	_atualizar_cenario()
	_fazendeiro.position = _prender_na_area(_fazendeiro.position)
	_tirar_o_fazendeiro_do_caminho()
	_atualizar_interface()


## O selo de salvamento do HUD: salvo, enviando ou sem conexão.
func _atualizar_conexao() -> void:
	if _sinc == null or _hud == null:
		return
	_hud.definir_salvamento(_estado_do_salvamento(), _sinc.pendentes())
	_mostrar_conta()


## "salvo", "enviando", "sem_conexao", "servidor_com_problema" (a internet
## responde, o servidor não), ou vazio enquanto não há o que dizer (nenhuma
## resposta ainda, ou o jogador saiu da conta).
func _estado_do_salvamento() -> String:
	if _sinc == null or not _sinc.tentou or _sinc.servidor.encerrada() != "":
		return ""
	if not _sinc.conectado:
		return "servidor_com_problema" if _sinc.falha_do_servidor else "sem_conexao"
	return "enviando" if _sinc.pendentes() > 0 else "salvo"

# --- Amigos, presentes, visita e rega ---
# Tudo aqui só existe com rede: as chamadas vão direto ao servidor, sem fila.

## Chama uma função do servidor e devolve a resposta dela. Sem rede, devolve
## {"ok": false, "motivo": "sem_conexao"}.
func _chamar_servidor(funcao: String, parametros: Dictionary = {}) -> Dictionary:
	if _sinc == null:
		return {"ok": false, "motivo": "sem_conexao"}
	var resposta: Dictionary = await _sinc.pedir(funcao, parametros)
	if not bool(resposta.get("ok", false)) or typeof(resposta.get("dados")) != TYPE_DICTIONARY:
		return {"ok": false, "motivo": "sem_conexao"}
	return resposta["dados"]


## Uma operação social (rega, presente): passa pelo mesmo caminho das outras
## no servidor, com id, mas não espera na fila.
func _operacao_social(tipo: String, dados: Dictionary, id_op: String = "") -> Dictionary:
	return await _chamar_servidor("aplicar_operacao", {
		"p_id": id_op if id_op != "" else _novo_id(), "p_tipo": tipo, "p_dados": dados,
	})


## O motivo de uma recusa do servidor, em texto para o jogador.
func _texto_social(resultado: Dictionary) -> String:
	var motivo := String(resultado.get("motivo", ""))
	if motivo == "apelido_invalido":
		return Textos.t("social.apelido_invalido", [int(resultado.get("minimo", 3)), int(resultado.get("maximo", 16))])
	if Textos.tem("social." + motivo):
		return Textos.t("social." + motivo)
	return Textos.t("social.outro")


func _nome_do_jogador(cartao: Variant) -> String:
	var apelido := String(cartao.get("apelido", "")) if typeof(cartao) == TYPE_DICTIONARY else ""
	return apelido if apelido != "" else Textos.t("amigos.sem_apelido")


func _abrir_amigos() -> void:
	if not _visita.is_empty() or _sinc == null:
		return
	_escolher_ferramenta(Ferramenta.NENHUMA)
	_hud.loja.fechar()
	_hud.deposito.fechar()
	_hud.amigos.abrir()
	_mostrar_amigos()
	_buscar_amigos()


## Busca a lista de amigos e as novidades e mostra na janela.
func _buscar_amigos() -> void:
	if _sinc == null or _buscando_amigos:
		return
	_buscando_amigos = true
	_mostrar_amigos()
	_buscar_conta()
	var amigos := await _chamar_servidor("amigos")
	var novidades := await _chamar_servidor("novidades")
	_buscando_amigos = false
	if amigos.has("amigos"):
		_dados_dos_amigos = amigos
	_guardar_novidades(novidades)
	_mostrar_amigos()
	# Ajuda mostrada com a janela aberta conta como vista.
	var ajudas: Array = _novidades.get("ajudas", [])
	if _hud.amigos.aberta() and not ajudas.is_empty():
		_ajudas_da_sessao.append_array(ajudas)
		_novidades["ajudas"] = []
		_atualizar_selo_dos_amigos()
		await _chamar_servidor("marcar_ajudas_vistas")


## Atualiza o número no botão Amigos, sem abrir a janela.
func _conferir_novidades() -> void:
	if _sinc == null or _hud.amigos.aberta():
		return
	var agora := Time.get_ticks_msec()
	if agora - _ultima_busca_de_novidades < INTERVALO_DAS_NOVIDADES_MS:
		return
	_ultima_busca_de_novidades = agora
	_guardar_novidades(await _chamar_servidor("novidades"))


func _guardar_novidades(novidades: Dictionary) -> void:
	if novidades.has("presentes"):
		_novidades = novidades
	_atualizar_selo_dos_amigos()
	if _hud.caixa_de_presentes.aberta():
		_hud.caixa_de_presentes.atualizar(_dados_da_caixa())
	_talvez_mostrar_caixa_de_presentes()


## "Chegaram presentes!": uma vez por sessão, quando há presentes esperando e
## nada mais cobre o jogo.
func _talvez_mostrar_caixa_de_presentes() -> void:
	if _caixa_de_presentes_mostrada or _sinc == null or not _visita.is_empty():
		return
	if (_novidades.get("presentes", []) as Array).is_empty() or _hud.tem_janela_aberta():
		return
	_caixa_de_presentes_mostrada = true
	# Para saber quem ainda pode ser retribuído hoje, a lista de amigos.
	if _dados_dos_amigos.is_empty():
		var amigos := await _chamar_servidor("amigos")
		if amigos.has("amigos"):
			_dados_dos_amigos = amigos
	if _hud.tem_janela_aberta():
		return
	_hud.caixa_de_presentes.mostrar(_dados_da_caixa())


func _dados_da_caixa() -> Dictionary:
	return {
		"presentes": _novidades.get("presentes", []),
		"amigos": _dados_dos_amigos.get("amigos", []),
		"agora": float(_novidades.get("agora", Time.get_unix_time_from_system())),
	}


func _atualizar_selo_dos_amigos() -> void:
	var presentes: Array = _novidades.get("presentes", [])
	var ajudas: Array = _novidades.get("ajudas", [])
	var pedidos_de_material: Array = _novidades.get("pedidos_de_material", [])
	_hud.definir_novidades(presentes.size() + ajudas.size() + pedidos_de_material.size() + int(_novidades.get("pedidos_de_amizade", 0)))


## Monta o que a janela de amigos mostra, com o que já se sabe.
func _mostrar_amigos() -> void:
	var presentes: Array = []
	for presente: Dictionary in _novidades.get("presentes", []):
		var linha := presente.duplicate()
		linha["nome_da_cultura"] = _nome_minusculo(String(presente.get("cultura", "")))
		linha["texto_do_material"] = _materiais_por_extenso({String(presente.get("material", "")): int(presente.get("material_quantidade", 0))})
		presentes.append(linha)
	var pedidos_de_material: Array = []
	for pedido: Dictionary in _novidades.get("pedidos_de_material", []):
		var linha := pedido.duplicate()
		linha["nome_do_material"] = _nome_do_material(String(pedido.get("material", "")), 1).to_lower()
		pedidos_de_material.append(linha)
	var ajudas: Array = []
	for ajuda: Dictionary in _ajudas_da_sessao + (_novidades.get("ajudas", []) as Array):
		var linha := ajuda.duplicate()
		linha["nome_da_cultura"] = _nome_com_artigo(String(ajuda.get("cultura", ""))).to_lower()
		ajudas.append(linha)
	var presentes_do_social: Dictionary = _social.get("presentes", {})
	var minha := _fazenda_do_jogador()
	var quanto_material := int(presentes_do_social.get("materiais_por_presente", 0))
	var materiais_do_presente: Array = []
	if quanto_material > 0:
		for id: String in minha.ids_dos_materiais():
			if int(minha.dados_do_material(id).get("nivel_minimo", 1)) <= minha.nivel:
				materiais_do_presente.append({"id": id, "nome": String(minha.dados_do_material(id).get("nome_plural", id))})
		if _material_do_presente == "" and not materiais_do_presente.is_empty():
			_material_do_presente = String(materiais_do_presente[0]["id"])
	var meus_pedidos: Array = []
	for material: Variant in _novidades.get("meus_pedidos_de_hoje", []):
		meus_pedidos.append({"material": String(material), "nome": _nome_do_material(String(material), 2)})
	var recebidos: Array = []
	for presente: Dictionary in _presentes_recebidos_da_sessao:
		var linha := presente.duplicate()
		linha["nome_da_cultura"] = _nome_minusculo(String(presente.get("cultura", "")))
		linha["texto_do_material"] = _materiais_por_extenso({String(presente.get("material", "")): int(presente.get("material_quantidade", 0))})
		recebidos.append(linha)
	_hud.amigos.atualizar({
		"agora": float(_novidades.get("agora", Time.get_unix_time_from_system())),
		"presentes_recebidos": recebidos,
		"meus_pedidos_de_hoje": meus_pedidos,
		"conectado": _sinc != null and _sinc.entrou and _sinc.conectado,
		"carregando": _buscando_amigos and _dados_dos_amigos.is_empty(),
		"jogador": _sinc.jogador if _sinc != null else {},
		"amigos": _dados_dos_amigos.get("amigos", []),
		"pedidos_recebidos": _dados_dos_amigos.get("pedidos_recebidos", []),
		"pedidos_de_material": pedidos_de_material,
		"pedidos_enviados": _dados_dos_amigos.get("pedidos_enviados", []),
		"presentes": presentes,
		"ajudas": ajudas,
		"presente": {
			"cultura": _cultura_do_presente(),
			"nome_da_cultura": _nome_minusculo(_cultura_do_presente()),
			"quantidade": int(presentes_do_social.get("sementes_por_presente", 2)),
			"material": _material_do_presente,
			"quantidade_de_material": quanto_material,
			"texto_do_material": _materiais_por_extenso({_material_do_presente: quanto_material}),
			"materiais": materiais_do_presente,
		},
	})


func _ao_escolher_material_do_presente(id: String) -> void:
	_material_do_presente = id
	_mostrar_amigos()


## A semente que o botão Presentear manda: a escolhida, se o jogador já a
## liberou; senão, a primeira liberada.
func _cultura_do_presente() -> String:
	var minha := _fazenda_do_jogador()
	if minha.nivel_minimo(_cultura_escolhida) <= minha.nivel:
		return _cultura_escolhida
	for id: String in _culturas:
		if minha.nivel_minimo(id) <= minha.nivel:
			return id
	return _cultura_escolhida


# --- Conta: vincular, entrar, sair e trocar ---

func _abrir_conta() -> void:
	if _sinc == null:
		return
	if _hud.saida.aberta():
		_ao_pedir_entrar_da_saida()
		return
	if not _visita.is_empty():
		return
	_escolher_ferramenta(Ferramenta.NENHUMA)
	for janela: Control in [_hud.loja, _hud.deposito, _hud.amigos, _hud.missoes, _hud.opcoes]:
		janela.call("fechar")
	_hud.aviso_de_convidado.fechar()
	_mostrar_conta()
	_hud.conta.abrir()
	_buscar_conta()


# --- Molduras do perfil ---

## Molduras que o jogador tem. A Iniciante é de todos; as outras vêm do
## servidor (jogador.molduras) quando ele passar a entregá-las.
func _molduras_do_jogador() -> Array:
	var tem: Array = ["iniciante"]
	if _sinc != null:
		var do_servidor: Variant = _sinc.jogador.get("molduras", [])
		if typeof(do_servidor) == TYPE_ARRAY:
			for id: Variant in do_servidor:
				if not String(id) in tem:
					tem.append(String(id))
	for id: Variant in get_meta("molduras_de_teste", []):
		if not String(id) in tem:
			tem.append(String(id))
	return tem


func _abrir_molduras() -> void:
	var dados := _hud.dados_do_perfil()
	dados["tem"] = _molduras_do_jogador()
	dados["equipada"] = _hud.moldura()
	_hud.molduras.definir(dados)
	_hud.conta.fechar()
	_hud.molduras.abrir()


func _ao_escolher_moldura(id: String) -> void:
	_hud.usar_moldura(id)
	_guardar_moldura(id)
	# O servidor guarda a equipada para os amigos e a visita verem. Sem rede,
	# fica a do aparelho e o servidor recebe na próxima escolha.
	if _sinc == null:
		return
	var resultado := await _chamar_servidor("definir_moldura", {"p_moldura": id})
	if resultado.get("ok", false):
		_sinc.jogador["moldura"] = id
		_moldura_do_servidor = id


func _guardar_moldura(id: String) -> void:
	var arquivo := ConfigFile.new()
	arquivo.load(_caminho_das_opcoes)
	arquivo.set_value(SECAO_DA_INTERFACE, CHAVE_DA_MOLDURA, id)
	arquivo.save(_caminho_das_opcoes)


## Quando o servidor diz uma equipada nova (escolhida em outro aparelho, ou a
## guardada perdeu a validade), o perfil segue o servidor.
func _seguir_moldura_do_servidor() -> void:
	if _sinc == null or _hud == null:
		return
	var do_servidor := String(_sinc.jogador.get("moldura", ""))
	if do_servidor == "" or do_servidor == _moldura_do_servidor:
		return
	_moldura_do_servidor = do_servidor
	if do_servidor in _molduras_do_jogador() and do_servidor != _hud.moldura():
		_hud.usar_moldura(do_servidor)
		_guardar_moldura(do_servidor)


## Monta o que a janela da conta e o botão do alto mostram, com o que já se sabe.
func _mostrar_conta() -> void:
	if _sinc == null or _hud == null:
		return
	_seguir_moldura_do_servidor()
	var sem_sessao := _sinc.servidor.encerrada() != ""
	var apelido := String(_sinc.jogador.get("apelido", ""))
	var convidado := not _conta.is_empty() and String(_conta.get("email", "")) == "" and not bool(_conta.get("google", false))
	_hud.definir_conta(true, "" if sem_sessao else apelido.left(14), convidado and not sem_sessao)
	var ultimo := ""
	if _ultimo_envio > 0.0:
		var hora := Time.get_time_dict_from_unix_time(int(_ultimo_envio) + int(Time.get_time_zone_from_system().get("bias", 0)) * 60)
		ultimo = "%02d:%02d" % [int(hora["hour"]), int(hora["minute"])]
	_hud.conta.atualizar({
		"conectado": _sinc.entrou and _sinc.conectado,
		"sem_sessao": sem_sessao,
		"jogador": _sinc.jogador,
		"conta": _conta,
		"salvamento": _estado_do_salvamento(),
		"pendentes": _sinc.pendentes(),
		"ultimo_envio": ultimo,
	})


func _buscar_conta() -> void:
	if _sinc == null or _sinc.servidor == null:
		return
	var conta: Dictionary = await _sinc.servidor.conta()
	if conta.get("ok", false):
		_conta = conta
		_mostrar_conta()


## Na abertura: quem saiu da conta vê a tela de saída; quem joga como
## convidado vê o aviso, para perceber na hora que não está na conta dele.
func _conferir_sessao_na_abertura() -> void:
	if _sinc == null or _demonstracao:
		_hud.definir_conta(false)
		return
	var servidor := _sinc.servidor
	if servidor.encerrada() != "":
		_mostrar_tela_de_saida(servidor.encerrada())
		return
	var avisar := not has_meta("servidor_de_teste") or bool(get_meta("com_aviso_de_convidado", false))
	var guardada := servidor.conta_guardada()
	if not guardada.is_empty():
		_conta = guardada
	_mostrar_conta()
	if avisar and bool(guardada.get("anonima", false)):
		_hud.aviso_de_convidado.abrir()
	await _buscar_conta()
	# O aparelho não sabia (ou sabia errado) e o servidor respondeu.
	if avisar and guardada.is_empty() and bool(_conta.get("anonima", false)) and not _hud.tem_janela_aberta():
		_hud.aviso_de_convidado.abrir()
	elif not bool(_conta.get("anonima", true)):
		_hud.aviso_de_convidado.fechar()


func _mostrar_tela_de_saida(motivo: String) -> void:
	_sair_da_visita()
	_cancelar_tudo()
	_escolher_ferramenta(Ferramenta.NENHUMA)
	for janela: Control in [_hud.loja, _hud.deposito, _hud.amigos, _hud.missoes, _hud.opcoes, _hud.conta, _hud.roleta, _hud.rankings, _hud.season, _hud.premium]:
		janela.call("fechar")
	_hud.aviso_de_convidado.fechar()
	_conta = {}
	_hud.definir_salvamento("")
	_hud.saida.abrir(motivo)
	_mostrar_conta()
	if _abrir_entrar_ao_voltar:
		_abrir_entrar_ao_voltar = false
		_ao_pedir_entrar_da_saida()


func _texto_da_conta(resultado: Dictionary) -> String:
	var chave := "conta.erros." + String(resultado.get("erro", "outro"))
	return Textos.t(chave) if Textos.tem(chave) else Textos.t("conta.erros.outro")


func _ao_pedir_codigo(email: String, modo: String) -> void:
	var resultado: Dictionary = await _sinc.servidor.pedir_codigo(email, modo)
	if resultado.get("ok", false):
		_hud.conta.codigo_enviado()
	else:
		_hud.conta.mostrar_mensagem(_texto_da_conta(resultado), true)


func _ao_confirmar_codigo(email: String, codigo: String, modo: String) -> void:
	var resultado: Dictionary = await _sinc.servidor.confirmar_codigo(email, codigo, modo)
	if not resultado.get("ok", false):
		_hud.conta.mostrar_mensagem(_texto_da_conta(resultado), true)
		return
	_hud.conta.fechar_passo()
	_hud.conta.mostrar_mensagem(Textos.t("conta.entrou") if modo == Servidor.MODO_ENTRAR else Textos.t("conta.email_vinculado", email))
	await _buscar_conta()


func _ao_pedir_google(modo: String) -> void:
	_hud.conta.mostrar_mensagem(Textos.t("conta.esperando_google"))
	var resultado: Dictionary = await _sinc.servidor.usar_google(modo)
	if not resultado.get("ok", false):
		var texto := _texto_da_conta(resultado)
		_hud.conta.mostrar_mensagem(texto, String(resultado.get("erro", "")) != "saindo_para_o_google")
		return
	_hud.conta.fechar_passo()
	_hud.conta.mostrar_mensagem(Textos.t("conta.entrou") if modo == Servidor.MODO_ENTRAR else Textos.t("conta.google_vinculado"))
	await _buscar_conta()


func _ao_desistir_da_conta() -> void:
	if _sinc != null and _sinc.servidor != null:
		_sinc.servidor.cancelar_google()


## Na Web, a página voltou do Google e a entrada não deu certo.
func _ao_concluir_retorno() -> void:
	var resultado: Dictionary = _sinc.servidor.resultado_do_retorno
	if resultado.get("ok", false) or _hud == null:
		return
	var chave := "conta.erros." + String(resultado.get("erro", ""))
	_hud.mostrar_aviso(Textos.t(chave) if Textos.tem(chave) and Textos.t(chave) != "" else Textos.t("avisos.retorno_do_google_falhou"))


## O convidado quer entrar numa conta que já existe: a fazenda de convidado
## fica para trás, então o jogo pergunta antes.
func _ao_pedir_entrar() -> void:
	_ao_confirmar = _ao_responder_entrar
	_hud.pedir_confirmacao(Textos.t("conta.entrar_titulo"), Textos.t("conta.entrar_texto", _fazenda_do_jogador().nivel), Textos.t("conta.entrar_sim"), "conta")


func _ao_responder_entrar(aceitou: bool) -> void:
	if aceitou:
		_hud.conta.abrir_passo(Servidor.MODO_ENTRAR)


func _ao_pedir_detalhes_do_convidado() -> void:
	_hud.conta.fechar()
	_hud.aviso_de_convidado.mostrar_detalhes()


func _ao_pedir_sair() -> void:
	_pedir_saida(false)


func _ao_pedir_troca() -> void:
	_pedir_saida(true)


## Sair (ou trocar de conta): pergunta, manda o que falta da fila e só então
## esquece a sessão do aparelho.
func _pedir_saida(trocar: bool) -> void:
	if not _sinc.conectado:
		# Sem rede não dá para garantir que tudo chegou nem entrar em outra conta.
		_hud.conta.mostrar_mensagem(Textos.t("conta.so_com_internet"), true)
		return
	_ao_confirmar = _ao_responder_saida.bind(trocar)
	if trocar:
		_hud.pedir_confirmacao(Textos.t("conta.trocar_titulo"), Textos.t("conta.trocar_texto"), Textos.t("conta.trocar_sim"), "conta", false)
	else:
		_hud.pedir_confirmacao(Textos.t("conta.sair_titulo"), Textos.t("conta.sair_texto"), Textos.t("conta.sair_sim"), "conta", false)


func _ao_responder_saida(aceitou: bool, trocar: bool, mesmo_com_fila: bool = false) -> void:
	if not aceitou:
		return
	_hud.conta.mostrar_mensagem(Textos.t("conta.saindo"))
	_cancelar_tudo()
	_salvar()
	if not mesmo_com_fila:
		# Dá um tempo para a fila subir: o que está nela ainda não é da conta.
		var limite := Time.get_ticks_msec() + int(ESPERA_DA_FILA_AO_SAIR_S * 1000.0)
		while _sinc.pendentes() > 0 and _sinc.conectado and Time.get_ticks_msec() < limite:
			await get_tree().process_frame
		if _sinc.pendentes() > 0:
			_hud.conta.mostrar_mensagem("")
			_ao_confirmar = _ao_responder_saida.bind(trocar, true)
			_hud.pedir_confirmacao(Textos.t("conta.sair_titulo"), Textos.t("conta.sair_texto_com_fila", _sinc.pendentes()), Textos.t("conta.sair_sim"), "conta")
			return
	await _sinc.servidor.sair()
	_sinc.recomecar()
	if _repositorio != null:
		_repositorio.apagar()
	_abrir_entrar_ao_voltar = trocar
	if get_tree().current_scene == self:
		# A fazenda da conta sai da tela: o jogo recomeça na tela de saída.
		_repositorio = null
		get_tree().reload_current_scene()
	else:
		# Nos testes a cena não é a principal: mostra a tela e avisa.
		_mostrar_tela_de_saida(Servidor.MOTIVO_SAIU)
		saiu_da_conta.emit()


## O servidor recusou a sessão de uma conta vinculada: o jogador entra de novo.
func _ao_vencer_sessao() -> void:
	if _hud != null and not _hud.saida.aberta():
		_mostrar_tela_de_saida(Servidor.MOTIVO_VENCEU)


func _ao_pedir_entrar_da_saida() -> void:
	_mostrar_conta()
	_hud.conta.abrir_passo(Servidor.MODO_ENTRAR)


func _ao_pedir_convidado_da_saida() -> void:
	_ao_confirmar = _ao_responder_convidado_da_saida
	_hud.pedir_confirmacao(Textos.t("saida.convidado_titulo"), Textos.t("saida.convidado_texto"), Textos.t("saida.convidado_sim"), "conta", false)


## Jogar como convidado depois de sair: uma conta nova e uma fazenda do zero.
## O save do aparelho é apagado antes, para a fazenda da conta antiga não
## subir para a conta nova.
func _ao_responder_convidado_da_saida(aceitou: bool) -> void:
	if not aceitou:
		return
	_hud.saida.fechar()
	_hud.conta.fechar()
	_sinc.servidor.esquecer_sessao()
	_sinc.recomecar()
	if _repositorio != null:
		_repositorio.apagar()
	if get_tree().current_scene == self:
		_repositorio = null
		get_tree().reload_current_scene()
	else:
		_save_existia = false
		_save_ja_online = true
		_mudanca_esperada = true
		_mostrar_conta()
		_buscar_conta()
		recomecou_como_convidado.emit()


# --- Privacidade: documentos e exclusão da conta ---

## Abre a política de privacidade ou os termos no navegador. Os endereços vêm
## de data/legal.json; sem endereço, avisa em vez de abrir uma página vazia.
func _ao_pedir_documento(qual: String) -> void:
	var url := String(_carregar_json(CAMINHO_LEGAL).get(qual, ""))
	if url == "":
		_hud.conta.mostrar_mensagem(Textos.t("conta.documento_indisponivel"), true)
		return
	OS.shell_open(url)


func _ao_pedir_exclusao_da_conta() -> void:
	_ao_confirmar = _ao_responder_exclusao_da_conta
	_hud.pedir_confirmacao(Textos.t("conta.excluir_titulo"), Textos.t("conta.excluir_texto"), Textos.t("conta.excluir_sim"))


func _ao_responder_exclusao_da_conta(aceitou: bool) -> void:
	if not aceitou:
		return
	_hud.conta.mostrar_mensagem(Textos.t("conta.excluindo"))
	var resultado := await _chamar_servidor("excluir_conta", {"p_confirmacao": "EXCLUIR", "p_origem": "jogo"})
	if not resultado.get("ok", false):
		var chave := "conta.erros_da_exclusao." + String(resultado.get("motivo", "outro"))
		_hud.conta.mostrar_mensagem(Textos.t(chave) if Textos.tem(chave) else Textos.t("conta.erros_da_exclusao.outro"), true)
		return
	_recomecar_do_zero()


## A conta foi excluída no servidor: apaga o que ficou neste aparelho (save,
## fila e sessão) e começa uma partida nova, com uma conta anônima nova.
func _recomecar_do_zero() -> void:
	_sair_da_visita()
	_cancelar_tudo()
	_hud.conta.fechar()
	_sinc.servidor.esquecer_sessao()
	_sinc.recomecar()
	if _repositorio != null:
		_repositorio.apagar()
	_repositorio = null
	if get_tree().current_scene == self:
		get_tree().reload_current_scene()
	else:
		# Nos testes a cena não é a principal: só avisa.
		conta_excluida.emit()


## O jogador entrou em outra conta: a fazenda deste aparelho dá lugar à da
## conta, sem subir nada do que estava aqui.
func _ao_trocar_de_conta() -> void:
	_sair_da_visita()
	_cancelar_tudo()
	_save_ja_online = true
	_mudanca_esperada = true
	_conta = {}
	_dados_dos_amigos = {}
	_novidades = {}
	_ajudas_da_sessao = []
	_presentes_recebidos_da_sessao = []
	_caixa_de_presentes_mostrada = false
	_atualizar_selo_dos_amigos()
	_sinc.recomecar()
	_hud.saida.fechar()
	_hud.aviso_de_convidado.fechar()
	_mostrar_conta()
	_buscar_amigos()


func _ao_pedir_apelido(apelido: String) -> void:
	var resultado := await _chamar_servidor("definir_apelido", {"p_apelido": apelido})
	if resultado.get("ok", false):
		_sinc.jogador["apelido"] = String(resultado.get("apelido", apelido))
		_hud.amigos.mostrar_mensagem(Textos.t("amigos.apelido_salvo", String(_sinc.jogador["apelido"])))
	else:
		_hud.amigos.mostrar_mensagem(_texto_social(resultado), true)
	_mostrar_amigos()


func _ao_pedir_amizade(quem: String) -> void:
	var resultado := await _chamar_servidor("pedir_amizade", {"p_quem": quem})
	if not resultado.get("ok", false):
		_hud.amigos.mostrar_mensagem(_texto_social(resultado), true)
		return
	var nome := _nome_do_jogador(resultado.get("jogador"))
	_hud.amigos.limpar_campo_do_amigo()
	_hud.amigos.mostrar_mensagem(Textos.t("amigos.agora_sao_amigos" if resultado.get("aceita", false) else "amigos.pedido_enviado", nome))
	await _buscar_amigos()


func _ao_responder_pedido(amizade: String, aceitar: bool) -> void:
	var resultado := await _chamar_servidor("responder_amizade", {"p_amizade": amizade, "p_aceitar": aceitar})
	if not resultado.get("ok", false):
		_hud.amigos.mostrar_mensagem(_texto_social(resultado), true)
	elif aceitar:
		_hud.amigos.mostrar_mensagem(Textos.t("amigos.agora_sao_amigos", _nome_do_jogador(resultado.get("jogador"))))
	else:
		_hud.amigos.mostrar_mensagem(Textos.t("amigos.pedido_recusado"))
	await _buscar_amigos()


func _ao_pedir_remocao(jogador: String, apelido: String) -> void:
	_amigo_a_remover = jogador
	_ao_confirmar = _ao_responder_remocao
	_hud.pedir_confirmacao(Textos.t("amigos.remover_titulo"), Textos.t("amigos.remover_texto", apelido), Textos.t("amigos.remover"))


func _ao_responder_remocao(aceitou: bool) -> void:
	var jogador := _amigo_a_remover
	_amigo_a_remover = ""
	if not aceitou or jogador == "":
		return
	var resultado := await _chamar_servidor("remover_amigo", {"p_jogador": jogador})
	if resultado.get("ok", false):
		_hud.amigos.mostrar_mensagem(Textos.t("amigos.amigo_removido"))
	else:
		_hud.amigos.mostrar_mensagem(_texto_social(resultado), true)
	await _buscar_amigos()


func _ao_pedir_presente(jogador: String) -> void:
	var dados := {"amigo": jogador, "cultura": _cultura_do_presente()}
	if _material_do_presente != "":
		dados["material"] = _material_do_presente
	var resultado := await _operacao_social("enviar_presente", dados)
	if resultado.get("ok", false):
		var junto := _materiais_por_extenso({String(resultado.get("material", "")): int(resultado.get("material_quantidade", 0))})
		if junto != "":
			_hud.amigos.mostrar_mensagem(Textos.t("amigos.presente_enviado_com_material", [int(resultado.get("quantidade", 0)), _nome_minusculo(String(resultado.get("cultura", ""))), junto]))
		else:
			_hud.amigos.mostrar_mensagem(Textos.t("amigos.presente_enviado", [int(resultado.get("quantidade", 0)), _nome_minusculo(String(resultado.get("cultura", "")))]))
	else:
		_hud.amigos.mostrar_mensagem(_texto_social(resultado), true)
	await _buscar_amigos()


func _ao_pedir_receber(presente: String) -> void:
	await _receber_presente(presente, true)
	await _buscar_amigos()


## Recebe um presente da caixa: as sementes e o material entram na hora no
## aparelho, como entraram no servidor. Devolve se deu certo.
func _receber_presente(presente: String, com_recado: bool) -> bool:
	var dados_do_presente: Dictionary = {}
	for item: Dictionary in _novidades.get("presentes", []):
		if String(item.get("id", "")) == presente:
			dados_do_presente = item
	var resultado := await _operacao_social("receber_presente", {"presente": presente})
	if not resultado.get("ok", false):
		if com_recado:
			_hud.amigos.mostrar_mensagem(_texto_social(resultado), true)
		return false
	var cultura := String(resultado.get("cultura", ""))
	var quantidade := int(resultado.get("quantidade", 0))
	var minha := _fazenda_do_jogador()
	if _culturas.has(cultura):
		minha.sementes[cultura] = minha.quantidade_de_sementes(cultura) + quantidade
	# E o material de obra que veio junto.
	var material := String(resultado.get("material", ""))
	var quanto_material := int(resultado.get("material_quantidade", 0))
	var tem_material := quanto_material > 0 and not minha.dados_do_material(material).is_empty()
	if tem_material:
		minha.materiais[material] = minha.quantos_materiais(material) + quanto_material
	if com_recado:
		if tem_material and quantidade <= 0:
			# Só material: atendeu um pedido de material.
			_hud.amigos.mostrar_mensagem(Textos.t("amigos.material_recebido", _materiais_por_extenso({material: quanto_material})))
		elif tem_material:
			_hud.amigos.mostrar_mensagem(Textos.t("amigos.presente_recebido_com_material", [quantidade, _nome_minusculo(cultura), _materiais_por_extenso({material: quanto_material})]))
		else:
			_hud.amigos.mostrar_mensagem(Textos.t("amigos.presente_recebido", [quantidade, _nome_minusculo(cultura)]))
	# Fica na aba Presentes, com Retribuir, até o fim da sessão.
	var recebido := dados_do_presente.duplicate()
	recebido["cultura"] = cultura
	recebido["quantidade"] = quantidade
	recebido["material"] = material
	recebido["material_quantidade"] = quanto_material
	_presentes_recebidos_da_sessao.push_front(recebido)
	var restantes: Array = []
	for item: Dictionary in _novidades.get("presentes", []):
		if String(item.get("id", "")) != presente:
			restantes.append(item)
	_novidades["presentes"] = restantes
	_atualizar_interface()
	_salvar()
	return true


## "Receber todos": recebe a caixa inteira de uma vez.
func _ao_receber_todos() -> void:
	var quantos := 0
	for item: Dictionary in (_novidades.get("presentes", []) as Array).duplicate():
		if await _receber_presente(String(item.get("id", "")), false):
			quantos += 1
	if quantos > 0:
		_hud.amigos.mostrar_mensagem(Textos.t("amigos.presentes_recebidos", quantos))
	await _buscar_amigos()


## Manda um presente (as sementes e o material escolhido) para um amigo. Não
## busca a lista de novo: quem chama faz isso no fim.
func _enviar_presente_para(jogador: String, material: String = "") -> Dictionary:
	var dados := {"amigo": jogador, "cultura": _cultura_do_presente()}
	var escolhido := material if material != "" and not _fazenda_do_jogador().dados_do_material(material).is_empty() else _material_do_presente
	if escolhido != "":
		dados["material"] = escolhido
	return await _operacao_social("enviar_presente", dados)


## "Enviar para N": o mesmo presente para vários amigos.
func _ao_pedir_presente_para_varios(jogadores: Array) -> void:
	var quantos := 0
	var recusa: Dictionary = {}
	for jogador: Variant in jogadores:
		var resultado := await _enviar_presente_para(String(jogador))
		if resultado.get("ok", false):
			quantos += 1
		else:
			recusa = resultado
	if quantos > 0:
		Som.tocar("dica")
		_hud.amigos.mostrar_mensagem(Textos.t("amigos.enviado_para_varios", quantos) if quantos > 1 else Textos.t("amigos.presente_enviado", [int((_social.get("presentes", {}) as Dictionary).get("sementes_por_presente", 2)), _nome_minusculo(_cultura_do_presente())]))
	elif not recusa.is_empty():
		_hud.amigos.mostrar_mensagem(_texto_social(recusa), true)
	await _buscar_amigos()


## Retribuir: devolve ao amigo um presente com o mesmo material que ele mandou.
func _ao_retribuir(jogador: String, material: String) -> void:
	var resultado := await _enviar_presente_para(jogador, material)
	var nome := _nome_do_jogador(_cartao_do_amigo(jogador))
	if resultado.get("ok", false):
		Som.tocar("dica")
		if _hud.amigos.aberta():
			_hud.amigos.mostrar_mensagem(Textos.t("amigos.retribuido", nome))
		else:
			_hud.mostrar_aviso(Textos.t("amigos.retribuido", nome))
	elif _hud.amigos.aberta():
		_hud.amigos.mostrar_mensagem(_texto_social(resultado), true)
	else:
		_hud.mostrar_aviso(_texto_social(resultado))
	await _buscar_amigos()
	if _hud.caixa_de_presentes.aberta():
		_hud.caixa_de_presentes.atualizar(_dados_da_caixa())


## "Receber tudo e retribuir N", da caixa que aparece ao entrar.
func _ao_receber_tudo_da_caixa(retribuir: Array) -> void:
	var recebidos := 0
	for item: Dictionary in (_novidades.get("presentes", []) as Array).duplicate():
		if await _receber_presente(String(item.get("id", "")), false):
			recebidos += 1
	for pedido: Dictionary in retribuir:
		await _enviar_presente_para(String(pedido.get("jogador", "")), String(pedido.get("material", "")))
	if recebidos > 0:
		Som.tocar("dica")
		_hud.mostrar_aviso(Textos.t("amigos.presentes_recebidos", recebidos))
	await _buscar_amigos()


func _cartao_do_amigo(jogador: String) -> Dictionary:
	for amigo: Dictionary in _dados_dos_amigos.get("amigos", []):
		if String(amigo.get("id", "")) == jogador:
			return amigo
	for presente: Dictionary in _presentes_recebidos_da_sessao + (_novidades.get("presentes", []) as Array):
		var de: Variant = presente.get("de", {})
		if typeof(de) == TYPE_DICTIONARY and String((de as Dictionary).get("id", "")) == jogador:
			return de
	return {}


## Pede aos amigos um material da obra. Cada amigo pode mandar um, de graça.
func _ao_pedir_material_aos_amigos(material: String) -> void:
	if not _visita.is_empty() or _sinc == null:
		return
	var resultado := await _chamar_servidor("pedir_material", {"p_material": material})
	var ja_pedido := String(resultado.get("motivo", "")) == "pedido_ja_feito"
	if resultado.get("ok", false) or ja_pedido:
		var meus: Array = _novidades.get("meus_pedidos_de_hoje", [])
		if not meus.has(material):
			meus.append(material)
		_novidades["meus_pedidos_de_hoje"] = meus
		if resultado.get("ok", false):
			Som.tocar("dica")
			_hud.mostrar_aviso(Textos.t("obra.pedido_enviado", _nome_do_material(material, 2).to_lower()))
		else:
			_hud.mostrar_aviso(Textos.t("social.pedido_ja_feito"))
	else:
		_hud.mostrar_aviso(_texto_social(resultado))
	if _hud.obra.aberta():
		_atualizar_obra()


## Manda ao amigo o material que ele pediu (de graça, uma vez por pedido).
func _ao_mandar_material(pedido: String) -> void:
	var resultado := await _chamar_servidor("mandar_material", {"p_pedido": pedido})
	if resultado.get("ok", false):
		_hud.amigos.mostrar_mensagem(Textos.t("amigos.material_mandado", [
			_materiais_por_extenso({String(resultado.get("material", "")): int(resultado.get("material_quantidade", 0))}),
			_nome_do_jogador(resultado.get("para"))]))
	else:
		_hud.amigos.mostrar_mensagem(_texto_social(resultado), true)
	await _buscar_amigos()


func _ao_pedir_visita(jogador: String) -> void:
	if not _visita.is_empty():
		return
	var resultado := await _chamar_servidor("visitar", {"p_dono": jogador})
	if not resultado.get("ok", false) or typeof(resultado.get("fazenda")) != TYPE_DICTIONARY:
		_hud.amigos.mostrar_mensagem(_texto_social(resultado), true)
		return
	_entrar_na_visita(resultado)


## Troca a tela pela fazenda do amigo. Lá só dá para andar e regar.
func _entrar_na_visita(dados: Dictionary) -> void:
	_hud.amigos.fechar()
	_escolher_ferramenta(Ferramenta.NENHUMA)
	_limpar_mundo()
	_minha_fazenda = _fazenda
	_fazenda = Farm.new(_config, _culturas)
	_fazenda.carregar(dados["fazenda"])
	var ajudas: Dictionary = {}
	for item: Variant in (dados["fazenda"] as Dictionary).get("casas", []):
		if typeof(item) == TYPE_DICTIONARY:
			ajudas[Vector2i(int(item.get("x", 0)), int(item.get("y", 0)))] = int(item.get("ajudas", 0))
	_visita = {
		"dono": dados.get("dono", {}),
		"restantes": dados.get("ajudas_restantes", {}),
		"por_planta": int(dados.get("ajudas_por_planta", 0)),
		"ajudas": ajudas,
	}
	_relogio = _agora()
	_montar_mundo()
	_enquadrar_area()
	_atualizar_faixa_da_visita()


func _sair_da_visita() -> void:
	if _visita.is_empty():
		return
	_limpar_mundo()
	_fazenda = _minha_fazenda
	_minha_fazenda = null
	_visita = {}
	_hud.definir_visita("")
	_montar_mundo()
	_enquadrar_area()
	# O XP das regas entra sem aviso na próxima conferência.
	_mudanca_esperada = true
	if _sinc != null:
		_sinc.conferir_agora()


## Quantas regas o jogador ainda pode fazer nesta fazenda hoje.
func _regas_restantes() -> int:
	var restantes: Dictionary = _visita.get("restantes", {})
	return mini(int(restantes.get("hoje", 0)), int(restantes.get("nesta_fazenda", 0)))


func _atualizar_faixa_da_visita() -> void:
	var nome := _nome_do_jogador(_visita.get("dono"))
	var regas := _regas_restantes()
	_hud.definir_visita(Textos.t("visita.faixa", [nome, regas]) if regas > 0 else Textos.t("visita.faixa_sem_regas", nome))


func _ao_tocar_na_visita(ponto_da_tela: Vector2) -> void:
	# Tocar de novo numa casa que está na fila cancela aquela ordem.
	if _tem_foco and _tem_ordem_na_casa(_casa_em_foco) and _cancelar_ordem_da_casa(_casa_em_foco):
		return
	if _tem_foco and _fazenda.estado_da_casa(_casa_em_foco) == Farm.Estado.PLANTADO:
		_pedir(ACAO_AJUDAR, _casa_em_foco)
	elif not _ocupado():
		_andar_ate(_ponto_no_chao(ponto_da_tela))


## Texto do motivo para não regar a casa agora, ou vazio se pode. `na_fila`
## são as regas já pedidas e ainda não feitas.
func _recusa_ao_ajudar(casa: Vector2i, na_fila: int) -> String:
	if _visita.is_empty():
		return Textos.t("social.outro")
	if _fazenda.estado_da_casa(casa) != Farm.Estado.PLANTADO:
		return Textos.t("visita.so_planta_crescendo")
	if _fazenda.esta_madura(casa, _relogio):
		return Textos.t("social.ja_madura")
	var ajudas: Dictionary = _visita.get("ajudas", {})
	if int(ajudas.get(casa, 0)) >= int(_visita.get("por_planta", 0)):
		return Textos.t("social.planta_ja_ajudada")
	var restantes: Dictionary = _visita.get("restantes", {})
	if int(restantes.get("hoje", 0)) - na_fila <= 0:
		return Textos.t("social.limite_diario")
	if int(restantes.get("nesta_fazenda", 0)) - na_fila <= 0:
		return Textos.t("social.limite_da_fazenda")
	return ""


## O personagem regou: o servidor decide se valeu e de quanto foi a ajuda.
func _ajudar(casa: Vector2i, id_op: String) -> void:
	var dono := String((_visita.get("dono", {}) as Dictionary).get("id", ""))
	var cultura := _fazenda.cultura_da_casa(casa)
	_soltar_poeira(_centro_da_casa(casa))
	var resultado := await _operacao_social(ACAO_AJUDAR, {"dono": dono, "x": casa.x, "y": casa.y}, id_op)
	if _visita.is_empty() or String((_visita.get("dono", {}) as Dictionary).get("id", "")) != dono:
		# O jogador já foi embora.
		return
	if not resultado.get("ok", false):
		_hud.mostrar_aviso(_texto_social(resultado))
		return
	if typeof(resultado.get("restantes")) == TYPE_DICTIONARY:
		_visita["restantes"] = resultado["restantes"]
	var ajudas: Dictionary = _visita["ajudas"]
	ajudas[casa] = int(ajudas.get(casa, 0)) + 1
	if _fazenda.estado_da_casa(casa) == Farm.Estado.PLANTADO:
		var quando := float(resultado.get("plantado_em", _fazenda.plantado_em(casa)))
		_fazenda.definir_plantado_em(casa, quando)
		_acordar_plantas(casa)
		if _plantas.has(casa):
			for planta: CropPlant in _plantas[casa]:
				planta.acertar_plantio(quando)
	_hud.mostrar_aviso(Textos.t("visita.regou", [
		_nome_com_artigo(cultura).to_lower(), _tempo_curto(float(resultado.get("segundos_reduzidos", 0.0))), int(resultado.get("xp", 0)),
	]))
	_atualizar_faixa_da_visita()


## "8 s", "3 min", "2 h".
func _tempo_curto(segundos: float) -> String:
	if segundos < 60.0:
		return Textos.t("formas.segundos", maxi(1, roundi(segundos)))
	if segundos < 3600.0:
		return Textos.t("formas.minutos_curto", roundi(segundos / 60.0))
	return Textos.t("formas.horas", roundi(segundos / 3600.0))


## Mostra no mundo o que veio do save: a terra de cada tile e as plantas, já
## na fase em que estão agora.
func _remontar_do_estado() -> void:
	_posicionar_celeiro()
	_celeiro.definir_nivel(_fazenda.nivel_do_deposito)
	_sincronizar_objetos()
	for casa in _fazenda.casas_com_terra():
		_pintar_casa(casa, 1.0, false)
		if _fazenda.estado_da_casa(casa) == Farm.Estado.PLANTADO:
			for planta: CropPlant in _plantas_da_casa(casa, _fazenda.cultura_da_casa(casa)):
				planta.plantar_ja_crescida(_fazenda.plantado_em(casa), _relogio)
	_enviar_solo()


func _exit_tree() -> void:
	Input.set_custom_mouse_cursor(null)


func _process(delta: float) -> void:
	_relogio = _agora()
	_ler_teclado(delta)
	_rolar_pela_borda(delta)
	_ajustar_sombra_a_distancia()
	_conduzir_ordem(delta)

	_atualizar_plantas(delta)

	_tempo_da_conferencia += delta
	if _tempo_da_conferencia >= INTERVALO_DE_CONFERENCIA:
		_tempo_da_conferencia = 0.0
		_conferir_o_que_muda_sozinho()
		_talvez_mostrar_aviso_beta()

	_tempo_dos_selos += delta
	if _tempo_dos_selos >= INTERVALO_DOS_SELOS:
		_tempo_dos_selos = 0.0
		_atualizar_selos()
	_acompanhar_lugar_pendente()
	_atualizar_fantasma()
	_posicionar_indicador()
	_atualizar_dica()
	if _demonstracao:
		_mostrar_cursor_da_demonstracao()


## As plantas que estão animando são atualizadas todo quadro. As de uma casa
## em que todas estão paradas (desenhadas em lote, ou sem nada plantado)
## passam a ser vistas de tempos em tempos: é o que deixa uma fazenda grande leve.
func _atualizar_plantas(delta: float) -> void:
	var agora_real := Time.get_ticks_msec() * 0.001
	# O relógio do jogo deu um salto (servidor, teste): todas voltam a ser vistas.
	if absf(_relogio - _relogio_das_plantas - delta) > 1.0:
		_proxima_das_plantas.clear()
	_relogio_das_plantas = _relogio
	for casa: Vector2i in _plantas:
		if agora_real < float(_proxima_das_plantas.get(casa, 0.0)):
			continue
		var parada := true
		var crescendo := false
		for planta: CropPlant in _plantas[casa]:
			planta.atualizar(_relogio, delta)
			parada = parada and (planta.em_lote() or planta.estado == CropPlant.Estado.VAZIA)
			crescendo = crescendo or planta.estado == CropPlant.Estado.CRESCENDO
		if parada and agora_real >= float(_acordadas_ate.get(casa, 0.0)):
			# Canteiro maduro e parado não muda mais sozinho: é conferido de
			# longe em longe. O que cresce é conferido a tempo de não perder a
			# troca de fase, e no máximo a cada `ESPERA_MAXIMA_DAS_PLANTAS`.
			var espera := ESPERA_MAXIMA_DAS_PLANTAS
			if crescendo:
				var duracao := float(_dados_da_cultura(String(_cultura_das_plantas.get(casa, ""))).get("tempo_crescimento_s", 15.0))
				espera = duracao / 300.0
				for planta: CropPlant in _plantas[casa]:
					espera = minf(espera, planta.segundos_ate_mudar())
				espera = clampf(espera, 0.05, ESPERA_MAXIMA_DAS_PLANTAS)
			# Um pouco de acaso: canteiros plantados juntos não acordam todos
			# no mesmo quadro (com centenas deles, era um tranco a cada meio
			# segundo). Só para menos: o canteiro nunca dorme além da troca
			# de fase nem do teto.
			if espera > 0.2:
				espera *= randf_range(0.75, 1.0)
			_proxima_das_plantas[casa] = agora_real + espera


## Faz as plantas da casa voltarem a ser atualizadas todo quadro por um tempo:
## algo vai mudar nelas (plantio, colheita, limpeza).
func _acordar_plantas(casa: Vector2i) -> void:
	_proxima_das_plantas.erase(casa)
	_acordadas_ate[casa] = Time.get_ticks_msec() * 0.001 + 1.5


## Tiles que amadurecem mudam sem toque do jogador.
func _conferir_o_que_muda_sozinho() -> void:
	# As missões viram pelo relógio (o do servidor, quando há um).
	if _fazenda_do_jogador().renovar_missoes(_relogio):
		_salvar()
		_atualizar_interface()
	if not _visita.is_empty():
		return
	_atualizar_producao()
	_hud.definir_recompensas(_fazenda.recompensas_prontas(_relogio))
	_hud.definir_colher_tudo(_maduras_sem_ordem().size())
	if not _dicas.get("cresceu", false) and _alguma_casa_madura():
		_cumprir_dica("cresceu")


## Guarda onde o mouse está antes da interface consumir o movimento: a
## rolagem pela borda precisa saber dele também em cima do HUD.
func _input(evento: InputEvent) -> void:
	var movimento := evento as InputEventMouseMotion
	if movimento == null:
		return
	# O toque também gera movimento de mouse (emulado): esse não rola a borda.
	_ponteiro_na_janela = movimento.device != InputEvent.DEVICE_ID_EMULATION
	_ponteiro = movimento.position
	_botoes_do_ponteiro = movimento.button_mask


func _unhandled_input(evento: InputEvent) -> void:
	if _demonstracao:
		return

	# Dois dedos na tela: aproximar e afastar. Com um dedo só, o Godot emula o
	# mouse, e o toque segue pelo caminho do clique, mais abaixo.
	var toque := evento as InputEventScreenTouch
	if toque != null:
		if toque.pressed:
			_toques[toque.index] = toque.position
		else:
			_toques.erase(toque.index)
		if _toques.size() >= 2:
			_arrastando = true
			_distancia_dos_toques = _distancia_entre_toques()
			_meio_dos_toques = _meio_entre_toques()
		return
	var dedo := evento as InputEventScreenDrag
	if dedo != null:
		_toques[dedo.index] = dedo.position
		if _toques.size() >= 2:
			var distancia := _distancia_entre_toques()
			if _distancia_dos_toques > 1.0 and distancia > 1.0:
				_aproximar_camera(_distancia_dos_toques / distancia)
			_distancia_dos_toques = distancia
			# Os dois dedos andando juntos giram e inclinam a câmera.
			var meio := _meio_entre_toques()
			_suporte_da_camera.arrastar(meio - _meio_dos_toques)
			_meio_dos_toques = meio
		return

	var ampliacao := evento as InputEventMagnifyGesture
	if ampliacao != null:
		_aproximar_camera(1.0 / maxf(0.01, ampliacao.factor))
		return
	var rolagem := evento as InputEventPanGesture
	if rolagem != null:
		_aproximar_camera(1.0 + clampf(rolagem.delta.y, -4.0, 4.0) * 0.04)
		return

	var movimento := evento as InputEventMouseMotion
	if movimento != null:
		var dois_dedos := _toques.size() >= 2
		var botoes_de_giro := MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE
		if dois_dedos:
			pass
		elif (movimento.button_mask & botoes_de_giro) != 0:
			_suporte_da_camera.arrastar(movimento.relative)
		elif _apertou and (movimento.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			# Arrastar com o botão esquerdo, ou com o dedo, passeia pela fazenda
			# na câmera livre e gira em volta do fazendeiro quando ela o segue.
			# Um arrasto curto ainda vale como toque.
			if not _arrastando and movimento.position.distance_to(_ponto_do_aperto) > LIMIAR_DE_ARRASTO:
				_arrastando = true
			if _arrastando and _arrastando_fantasma:
				# O dedo arrasta o fantasma (e a barrinha vai junto).
				_chao_pendente = _ponto_no_chao(movimento.position)
			elif _arrastando:
				_hud.fechar_menu_de_acoes()
				if _suporte_da_camera.seguindo:
					_suporte_da_camera.arrastar(movimento.relative)
				else:
					_suporte_da_camera.deslocar(movimento.relative, get_viewport().get_visible_rect().size.y)
		else:
			_apertou = false
		if not _lugar_pendente:
			_atualizar_foco(movimento.position)
		return

	var botao := evento as InputEventMouseButton
	if botao != null:
		match botao.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if botao.pressed:
					_aproximar_camera(PASSO_DA_RODA)
			MOUSE_BUTTON_WHEEL_DOWN:
				if botao.pressed:
					_aproximar_camera(1.0 / PASSO_DA_RODA)
			MOUSE_BUTTON_LEFT:
				if botao.pressed:
					_apertou = true
					_ponto_do_aperto = botao.position
					_arrastando = _toques.size() >= 2
					_clique_por_toque = botao.device == InputEvent.DEVICE_ID_EMULATION or _barrinha_sempre
					# Com a barrinha aberta, o arrasto que começa no fantasma move o fantasma.
					_arrastando_fantasma = _lugar_pendente and \
							_camera.unproject_position(_chao_pendente).distance_to(botao.position) < RAIO_PARA_PEGAR_O_FANTASMA
				elif _apertou:
					# O toque vale na soltura, e só se não virou arrasto.
					_apertou = false
					if not _arrastando:
						if _hud.em_modo_foto():
							# No modo foto, tocar não mexe na fazenda: só
							# mostra o botão de sair por uns segundos.
							_hud.mostrar_saida_da_foto()
						else:
							_atualizar_foco(botao.position)
							_ao_tocar(botao.position)
					_arrastando_fantasma = false
		get_viewport().set_input_as_handled()
		return

	var tecla := evento as InputEventKey
	if tecla != null and tecla.pressed and not tecla.echo:
		match tecla.physical_keycode:
			KEY_ESCAPE:
				# Com janela aberta, o Esc fecha só a de cima e para aí. Sem
				# janela, recolhe o leque da câmera, sai do modo foto; fora dele, larga a semente ou a
				# ferramenta da mão.
				if _hud.fechar_janela_de_cima():
					pass
				elif _hud.menu_da_camera_aberto():
					_hud.fechar_menu_da_camera()
				elif _hud.em_modo_foto():
					_hud.sair_do_modo_foto()
				else:
					_escolher_ferramenta(Ferramenta.NENHUMA)
				get_viewport().set_input_as_handled()
			KEY_H, KEY_F2:
				# Modo foto: esconde e mostra a interface. Não liga por cima
				# de uma janela aberta.
				_hud.alternar_modo_foto()
				get_viewport().set_input_as_handled()
			KEY_R:
				_ao_pedir_girar()
			KEY_F11:
				_alternar_tela_cheia()
			KEY_HOME:
				_suporte_da_camera.centralizar()


## Zoom pedido pelo jogador (roda, pinça, gesto do trackpad, teclas Z e X,
## botões + e -). Com uma janela de diálogo aberta o zoom do jogo fica parado:
## a roda e os dedos servem só para a janela (rolar a lista, por exemplo).
func _aproximar_camera(fator: float) -> void:
	if _hud.tem_janela_aberta():
		return
	_suporte_da_camera.aproximar(fator)


func _meio_entre_toques() -> Vector2:
	var pontos := _toques.values()
	if pontos.size() < 2:
		return Vector2.ZERO
	var primeiro: Vector2 = pontos[0]
	var segundo: Vector2 = pontos[1]
	return (primeiro + segundo) * 0.5


func _distancia_entre_toques() -> float:
	var pontos := _toques.values()
	if pontos.size() < 2:
		return 0.0
	var primeiro: Vector2 = pontos[0]
	var segundo: Vector2 = pontos[1]
	return primeiro.distance_to(segundo)


## Teclado: as setas andam com o fazendeiro; WASD também anda quando a câmera
## segue o fazendeiro e, na câmera livre, passeia com a câmera. Q e E giram a
## câmera, R e F inclinam, Z e X aproximam e afastam.
func _ler_teclado(delta: float) -> void:
	var entrada := _entrada_da_demonstracao
	if not _demonstracao and not _hud.tem_janela_aberta():
		var wasd := Vector2(_eixo(KEY_D, KEY_A), _eixo(KEY_W, KEY_S))
		var setas := Vector2(_eixo(KEY_RIGHT, KEY_LEFT), _eixo(KEY_UP, KEY_DOWN))
		if _suporte_da_camera.seguindo:
			entrada = (wasd + setas).limit_length(1.0)
		else:
			# Câmera livre: WASD passeia com a câmera (como a borda da tela) e
			# as setas continuam andando com o fazendeiro.
			entrada = setas.limit_length(1.0)
			if wasd != Vector2.ZERO:
				_suporte_da_camera.rolar_pela_borda(Vector2(wasd.x, -wasd.y), delta, get_viewport().get_visible_rect().size.y)
		var giro := _eixo(KEY_E, KEY_Q)
		if giro != 0.0:
			_suporte_da_camera.girar(giro * 1.8 * delta)
		var inclinacao := _eixo(KEY_R, KEY_F)
		if inclinacao != 0.0:
			_suporte_da_camera.inclinar(inclinacao * 0.9 * delta)
		var aproximacao := _eixo(KEY_X, KEY_Z)
		if aproximacao != 0.0:
			_aproximar_camera(pow(3.2, aproximacao * delta))

	# O personagem só anda livre quando não tem ordem para cumprir.
	if entrada == Vector2.ZERO or _ocupado():
		_fazendeiro.direcao_manual = Vector3.ZERO
		return
	if _fazendeiro.esta_andando():
		_fazendeiro.parar()
		_marcador_do_destino.visible = false
	_fazendeiro.direcao_manual = _suporte_da_camera.direcao_no_chao(entrada)


## Câmera livre no computador: o mouse na faixa da borda da janela (5% de cada
## lado) leva a câmera para lá, mais rápido quanto mais perto do fim da janela.
func _rolar_pela_borda(delta: float) -> void:
	var direcao := _direcao_da_borda()
	if direcao != Vector2.ZERO:
		_suporte_da_camera.rolar_pela_borda(direcao, delta, get_viewport().get_visible_rect().size.y)


func _direcao_da_borda() -> Vector2:
	if _demonstracao or not _ponteiro_na_janela or _suporte_da_camera.seguindo:
		return Vector2.ZERO
	# Arrastando ou girando, quem manda é o arrasto.
	if _botoes_do_ponteiro != 0 or _toques.size() > 0 or _hud.tem_janela_aberta():
		return Vector2.ZERO
	# Em cima de um botão do HUD (a barra de baixo, os da câmera), não rola:
	# senão a câmera fugiria enquanto o jogador escolhe uma ferramenta.
	var sobre := get_viewport().gui_get_hovered_control()
	if sobre != null and sobre.mouse_filter == Control.MOUSE_FILTER_STOP:
		return Vector2.ZERO
	var tela := get_viewport().get_visible_rect().size
	if tela.x <= 0.0 or tela.y <= 0.0:
		return Vector2.ZERO
	return Vector2(
		_forca_da_borda(_ponteiro.x, tela.x),
		_forca_da_borda(_ponteiro.y, tela.y)
	).limit_length(1.0)


## -1 a 1 num eixo: negativo no começo (esquerda, em cima), positivo no fim.
func _forca_da_borda(posicao: float, tamanho: float) -> float:
	var faixa := tamanho * FAIXA_DA_BORDA
	if posicao < 0.0 or posicao > tamanho or faixa <= 0.0:
		return 0.0
	var antes := faixa - posicao
	var depois := posicao - (tamanho - faixa)
	if antes > 0.0:
		return -lerpf(BORDA_FORCA_MINIMA, 1.0, antes / faixa)
	if depois > 0.0:
		return lerpf(BORDA_FORCA_MINIMA, 1.0, depois / faixa)
	return 0.0


## Perto, a sombra fica nítida (alcance de 60 m); longe, o alcance acompanha a
## câmera, para as construções não perderem a sombra.
func _ajustar_sombra_a_distancia() -> void:
	if _sol == null or _suporte_da_camera == null:
		return
	var distancia: float = _suporte_da_camera.distancia()
	_sol.directional_shadow_max_distance = maxf(60.0, distancia * 1.6)
	if _campo != null and _camera != null and distancia > 0.0:
		# A janela mede pixels reais, mesmo com o HUD redimensionado.
		var altura := get_window().size.y
		var pixels := altura / (2.0 * distancia * tan(deg_to_rad(_camera.fov) * 0.5))
		var planos: Array[Plane] = []
		if pixels > 280.0:
			planos = _camera.get_frustum()
		_campo.atualizar_trigo(pixels, _camera.global_transform, distancia, planos)
	# De longe as plantas deixam de fazer sombra (com folga, para não ficar
	# ligando e desligando na beira do limite).
	if _campo != null and _qualidade != null and not has_meta("sombra_das_plantas_fixa"):
		var alcance := _qualidade.alcance_da_sombra_das_plantas()
		if _campo.com_sombra() and distancia > alcance * 1.1:
			_campo.definir_sombra(false)
		elif not _campo.com_sombra() and distancia < alcance * 0.9:
			_campo.definir_sombra(true)
		var do_vento := _qualidade.alcance_do_vento_das_plantas()
		if _campo.com_vento() and distancia > do_vento * 1.1:
			_campo.definir_vento(false)
		elif not _campo.com_vento() and distancia < do_vento * 0.9:
			_campo.definir_vento(true)
		# Para o painel de desempenho: o zoom e o que está ligado nas plantas.
		_qualidade.linha_da_cena = "câmera a %.0f m (zoom %d%%) · plantas: %s, %s, %s" % [
			distancia, roundi(100.0 * float(_suporte_da_camera.distancia_padrao()) / maxf(distancia, 0.01)),
			"com sombra" if _campo.com_sombra() else "sem sombra",
			"com vento" if _campo.com_vento() else "sem vento",
			"peças de longe" if _campo.de_longe() else "pés",
		]
		var das_pecas := _qualidade.distancia_das_pecas_de_longe()
		if not _campo.de_longe() and distancia > das_pecas * 1.1:
			_campo.definir_de_longe(true)
		elif _campo.de_longe() and distancia < das_pecas * 0.9:
			_campo.definir_de_longe(false)


func _eixo(positiva: Key, negativa: Key) -> float:
	var valor := 0.0
	if Input.is_physical_key_pressed(positiva):
		valor += 1.0
	if Input.is_physical_key_pressed(negativa):
		valor -= 1.0
	return valor


func _alternar_tela_cheia() -> void:
	var modo := DisplayServer.window_get_mode()
	if modo == DisplayServer.WINDOW_MODE_FULLSCREEN or modo == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _ao_pedir_camera(acao: String) -> void:
	match acao:
		"zoom_mais":
			_aproximar_camera(PASSO_DO_BOTAO)
		"zoom_menos":
			_aproximar_camera(1.0 / PASSO_DO_BOTAO)
		"girar_esq":
			_suporte_da_camera.girar(deg_to_rad(-30.0))
		"girar_dir":
			_suporte_da_camera.girar(deg_to_rad(30.0))
		"inclinar_cima":
			_suporte_da_camera.inclinar(deg_to_rad(10.0))
		"inclinar_baixo":
			_suporte_da_camera.inclinar(deg_to_rad(-10.0))
		"centralizar":
			_suporte_da_camera.centralizar()
		"modo":
			_alternar_modo_da_camera()
		"tela_cheia":
			_alternar_tela_cheia()
		"foto":
			_hud.entrar_no_modo_foto()


## Modo foto: o HUD some sozinho; aqui some o que é do jogo no mundo (placas
## "À venda", selos, marcadores da fila, indicador de ação, grade, cursor da
## ferramenta). A ferramenta e o que estava na mão continuam escolhidos e
## voltam ao sair.
func _ao_mudar_modo_foto(ligado: bool) -> void:
	_camada_do_indicador.visible = not ligado
	_suporte_da_camera.mostrar_interface_no_mundo(not ligado)
	_raiz_dos_marcadores.visible = not ligado
	var grade := not ligado and (_ferramenta == Ferramenta.TERRA or _ferramenta == Ferramenta.MOVER \
			or not _na_mao.is_empty() or _comprando_casa)
	_animar_grade(1.0 if grade else 0.0)
	_aplicar_cursor()
	_atualizar_fantasma()


## Troca entre a câmera livre e a que segue o fazendeiro, e guarda a escolha.
func _alternar_modo_da_camera() -> void:
	_suporte_da_camera.seguindo = not _suporte_da_camera.seguindo
	_suporte_da_camera.salvar_modo(_caminho_das_opcoes)
	_hud.mostrar_modo_da_camera(_suporte_da_camera.seguindo)
	_hud.mostrar_aviso(Textos.t("camera.aviso_seguindo" if _suporte_da_camera.seguindo else "camera.aviso_livre"))


# --- Toques e ordens ---

func _ao_tocar(ponto_da_tela: Vector2) -> void:
	if not _visita.is_empty():
		_ao_tocar_na_visita(ponto_da_tela)
		return
	_ponteiro_do_ultimo_toque = ponto_da_tela
	# Com o menu de ações aberto, tocar fora só fecha o menu.
	if _hud.menu_de_acoes_aberto():
		_hud.fechar_menu_de_acoes()
		return
	if _talvez_abrir_barrinha(ponto_da_tela):
		return
	if not _na_mao.is_empty():
		_ao_tocar_com_objeto_na_mao()
		return
	if _comprando_casa:
		_ao_tocar_para_comprar_casa(ponto_da_tela)
		return
	# Terreno vizinho à venda: o toque abre a compra, com qualquer ferramenta.
	var terreno := _terreno_a_venda_em(_fazenda.casa_da_unidade(_casa_sob(ponto_da_tela)))
	if terreno != "":
		_pedir_compra_do_terreno(terreno)
		return
	# Tocar de novo numa casa que está na fila cancela aquela ordem.
	if _tem_foco and _tem_ordem_na_casa(_casa_em_foco) and _cancelar_ordem_da_casa(_casa_em_foco):
		return
	# O celeiro: com a ferramenta Mover ele é pego; com as outras, abre o depósito.
	if _toque_no_celeiro(ponto_da_tela) and not _movendo_deposito:
		if _ferramenta == Ferramenta.MOVER and _origem_do_movimento == SEM_CASA:
			_movendo_deposito = true
			_atualizar_interface()
		elif _ferramenta != Ferramenta.MOVER:
			# Menu de ações (Vitor, 2026-12-10): abrir o depósito ou mover.
			_abrir_menu_de_acoes(ponto_da_tela, {"tipo": "celeiro", "canto": _fazenda.retangulo_do_deposito().position},
					Textos.t("ferramentas.deposito"), ["abrir", "mover"])
		return
	# Plantação madura ou produção pronta: o toque colhe com qualquer
	# ferramenta menos Mover e Excluir (Vitor, 2026-12-10).
	var automatica := _alvo_da_colheita_automatica(ponto_da_tela)
	if not automatica.is_empty():
		if String(automatica["tipo"]) == "canteiro":
			_pedir(ACAO_COLHER, automatica["canto"])
		elif String(automatica["tipo"]) == "arar":
			_pedir(ACAO_ARAR, automatica["canto"])
		elif String(automatica["tipo"]) == "abrigo":
			_escovar_abrigo(automatica["canto"])
		else:
			_coletar_producao(automatica["canto"])
		_colheita_automatica = _alvo_da_colheita_automatica(ponto_da_tela)
		_aplicar_cursor()
		return
	# Cerca: Mover pega, Excluir guarda, e sem isso abre o menu.
	var cerca := _cerca_sob(ponto_da_tela)
	if cerca != Cercas.SEM_CERCA and _origem_do_movimento == SEM_CASA and not _movendo_deposito \
			and _objeto_sob(ponto_da_tela) == SEM_CASA:
		_ao_tocar_na_cerca(cerca)
		return
	# Construção ou decoração: Mover pega, Excluir guarda, e sem isso recolhe.
	var canto_do_objeto := _objeto_sob(ponto_da_tela)
	if canto_do_objeto != SEM_CASA and _origem_do_movimento == SEM_CASA and not _movendo_deposito:
		_ao_tocar_no_objeto(canto_do_objeto)
		return
	# Plantação que ainda cresce: o toque abre o menu com Mover e Excluir
	# (Vitor, 2026-12-10), com qualquer ferramenta menos Mover e Excluir.
	if _ferramenta != Ferramenta.MOVER and _ferramenta != Ferramenta.EXCLUIR and _tem_foco:
		var canteiro := _fazenda.canteiro_em(_unidade_em_foco)
		if canteiro != Farm.SEM_CASA and _fazenda.estado_da_casa(canteiro) == Farm.Estado.PLANTADO:
			# Info abre embaixo dos cards quanto falta para colher (Vitor, 2026-12-14).
			_abrir_menu_de_acoes(ponto_da_tela, {"tipo": "canteiro", "canto": canteiro},
					_nome_da_cultura(_fazenda.cultura_da_casa(canteiro)), ["info", "mover", "excluir"],
					func() -> Dictionary: return _fazenda.crescimento_da_casa(canteiro, _agora()))
			return
	match _ferramenta:
		Ferramenta.ARAR:
			if _tem_foco and _visita.is_empty():
				_pedir(ACAO_ARAR, _casa_em_foco)
		Ferramenta.TERRA:
			if _tem_foco and _visita.is_empty() and _fazenda.precisa_arar(_casa_em_foco):
				_pedir(ACAO_ARAR, _casa_em_foco)
			elif _tem_foco:
				_pedir(ACAO_TERRA, _casa_em_foco)
			else:
				_hud.mostrar_aviso(_texto_da_recusa({"motivo": Farm.RECUSA_FORA_DA_AREA}))
		Ferramenta.PLANTAR:
			if _tem_foco:
				_pedir(ACAO_PLANTAR, _casa_em_foco)
		Ferramenta.COLHER:
			if _tem_foco:
				_pedir(ACAO_COLHER, _casa_em_foco)
		Ferramenta.MOVER:
			_ao_tocar_para_mover()
		Ferramenta.EXCLUIR:
			_ao_tocar_para_excluir()
		_:
			_ao_tocar_sem_ferramenta(ponto_da_tela)


## Sem ferramenta, o toque leva o fazendeiro até lá (pedido do Vitor,
## 2026-12-07). Preparar, colher, mover e excluir pedem a ferramenta do speed
## dial. Como o botão Plantar saiu (Vitor, 2026-12-10), tocar na terra arada
## vazia pega a semente (ferramenta Plantar com o seletor aberto); o próximo
## toque planta.
func _ao_tocar_sem_ferramenta(ponto_da_tela: Vector2) -> void:
	if _visita.is_empty() and _tem_foco and _fazenda.estado_da_casa(_casa_em_foco) == Farm.Estado.TERRA:
		# Plantar paga com moedas (PR 54): a terra arada sempre pega a semente.
		_escolher_ferramenta(Ferramenta.PLANTAR)
		return
	if not _ocupado():
		_andar_ate(_ponto_no_chao(ponto_da_tela))


func _ao_tocar_para_mover() -> void:
	if _movendo_deposito:
		_ao_tocar_para_mover_o_deposito()
		return
	if not _tem_foco:
		return
	if _origem_do_movimento == SEM_CASA:
		if _fazenda.estado_da_casa(_casa_em_foco) == Farm.Estado.LIVRE:
			_hud.mostrar_aviso(Textos.t("avisos.mover_sem_tile"))
		else:
			_origem_do_movimento = _casa_em_foco
			_atualizar_interface()
		return
	if _casa_em_foco == _origem_do_movimento:
		# Tocar de novo no mesmo tile desiste dele.
		_origem_do_movimento = SEM_CASA
		_atualizar_interface()
		return
	if _pedir(ACAO_MOVER, _origem_do_movimento, _casa_em_foco):
		_origem_do_movimento = SEM_CASA
		_atualizar_interface()


## Com o celeiro na mão, o toque escolhe a casa do canto de cima e da esquerda.
## Ele muda de lugar na hora, sem o personagem ir até lá.
func _ao_tocar_para_mover_o_deposito() -> void:
	if not _tem_foco:
		_movendo_deposito = false
		_atualizar_interface()
		return
	var canto := _canto_do_deposito()
	if canto == _fazenda.retangulo_do_deposito().position:
		# Tocar no lugar onde ele já está desiste do movimento.
		_movendo_deposito = false
		_atualizar_interface()
		return
	var recusa := _recusa_ao_mover_o_deposito(canto)
	if recusa != "":
		_hud.mostrar_aviso(recusa)
		return
	_fazenda.mover_deposito(canto)
	_enviar(Operacoes.MOVER_DEPOSITO, Operacoes.casa(canto))
	_movendo_deposito = false
	_posicionar_celeiro()
	_celeiro.pular()
	_soltar_poeira(_celeiro.position)
	# Se o celeiro caiu em cima do personagem, ele sai para o lado.
	_tirar_o_fazendeiro_do_caminho()
	_atualizar_interface()
	_salvar()


## O celeiro centrado no ponteiro, puxado para dentro da área se fosse sair
## pela borda.
func _canto_do_deposito() -> Vector2i:
	return _canto_que_cabe(_fazenda.retangulo_do_deposito().size, "deposito", true)


## Canto de algo com `tamanho` unidades centrado no ponteiro, puxado para
## dentro da área se fosse sair por uma borda.
func _canto_que_cabe(tamanho: Vector2i, tipo: String, deposito: bool = false) -> Vector2i:
	var ignorar := Farm.SEM_CASA
	if not _na_mao.is_empty():
		ignorar = _na_mao["de"]
	var canto := _canto_centrado(tamanho, tipo, ignorar, deposito)
	var passo := maxi(1, _fazenda.passo_de(tipo))
	for _i in tamanho.x:
		if _fazenda.unidade_na_area(canto + Vector2i(tamanho.x - 1, 0)):
			break
		canto.x -= passo
	for _i in tamanho.x:
		if _fazenda.unidade_na_area(canto):
			break
		canto.x += passo
	for _i in tamanho.y:
		if _fazenda.unidade_na_area(canto + Vector2i(0, tamanho.y - 1)):
			break
		canto.y -= passo
	for _i in tamanho.y:
		if _fazenda.unidade_na_area(canto):
			break
		canto.y += passo
	return canto


func _recusa_ao_mover_o_deposito(canto: Vector2i) -> String:
	if _tem_ordem_no_retangulo(Rect2i(canto, _fazenda.retangulo_do_deposito().size)):
		return Textos.t("recusas.fila_no_lugar")
	var resultado := _fazenda.pode_mover_deposito(canto)
	if resultado["ok"]:
		return ""
	if resultado["motivo"] == Farm.RECUSA_CASA_OCUPADA:
		return Textos.t("recusas.deposito_sem_terra")
	return Textos.t("recusas.deposito_nao_cabe")


## Se o personagem ficou numa casa onde não pode pisar (o celeiro ou uma
## construção caiu em cima dele), vai para a casa livre mais perto.
func _tirar_o_fazendeiro_do_caminho() -> void:
	var casa := _casa_do_ponto(_fazendeiro.position)
	if not _casa_barra_o_passo(casa):
		return
	var limites := _limites_em_unidades()
	var melhor := SEM_CASA
	var menor := INF
	for x in range(limites.position.x, limites.end.x):
		for y in range(limites.position.y, limites.end.y):
			var outra := Vector2i(x, y)
			if not _fazenda.unidade_na_area(outra) or _casa_bloqueada(outra):
				continue
			var distancia := Vector2(outra - casa).length_squared()
			if distancia < menor:
				menor = distancia
				melhor = outra
	if melhor != SEM_CASA:
		_fazendeiro.position = _centro_da_unidade(melhor)


func _ao_tocar_para_excluir() -> void:
	if not _tem_foco:
		return
	var recusa := _recusa_ao_pedir(ACAO_EXCLUIR, _casa_em_foco)
	if recusa != "":
		_hud.mostrar_aviso(recusa)
		return
	_casa_a_excluir = _casa_em_foco
	var texto := Textos.t("confirmacao.excluir_texto")
	if _fazenda.estado_da_casa(_casa_em_foco) == Farm.Estado.PLANTADO:
		texto = Textos.t("confirmacao.excluir_texto_plantado", _nome_com_artigo(_fazenda.cultura_da_casa(_casa_em_foco)).to_lower())
	_ao_confirmar = _ao_responder_exclusao
	_hud.pedir_confirmacao(Textos.t("confirmacao.excluir_titulo"), texto, Textos.t("confirmacao.excluir"))


## O servidor pede um cliente mais novo (a grade mudou). A fila fica guardada
## no aparelho; o jogador recarrega a página (Web) ou atualiza na loja.
func _ao_ficar_desatualizado() -> void:
	var android := OS.get_name() == "Android"
	_ao_confirmar = func(aceitou: bool) -> void:
		if aceitou:
			_recarregar_o_jogo()
	_hud.pedir_confirmacao(Textos.t("versao.desatualizado_titulo"),
			Textos.t("versao.desatualizado_texto_android" if android else "versao.desatualizado_texto"),
			Textos.t("versao.atualizar" if android else "versao.recarregar"), "conta", false)


func _recarregar_o_jogo() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.location.reload();")
	elif OS.get_name() == "Android":
		OS.shell_open("https://play.google.com/store/apps/details?id=dev.reiko.colheitafeliz")


func _ao_responder_confirmacao(aceitou: bool) -> void:
	var resposta := _ao_confirmar
	_ao_confirmar = Callable()
	if resposta.is_valid():
		resposta.call(aceitou)


func _ao_responder_exclusao(aceitou: bool) -> void:
	var casa := _casa_a_excluir
	_casa_a_excluir = SEM_CASA
	if aceitou and casa != SEM_CASA:
		_pedir(ACAO_EXCLUIR, casa)


## Coloca uma ordem na fila, se ela for possível. Devolve se entrou.
func _pedir(tipo: String, casa: Vector2i, destino: Vector2i = SEM_CASA) -> bool:
	var recusa := _recusa_ao_pedir(tipo, casa, destino)
	if recusa != "":
		Som.tocar("erro")
		# Plantar em terra sem arar: snackbar com Arar e X (Vitor, 2026-12-13).
		if tipo == ACAO_PLANTAR and _visita.is_empty() and not _tem_ordem_na_casa(casa) and _fazenda.precisa_arar(casa):
			_casa_do_aviso_de_arar = casa
			_hud.mostrar_aviso_de_arar()
		else:
			_hud.mostrar_aviso(recusa)
		return false
	# O id nasce com o toque: mesmo que a ordem seja concluída duas vezes por
	# engano, as regras aplicam uma só.
	var ordem := {"tipo": tipo, "casa": casa, "marcador": _criar_marcador(casa), "id_op": _novo_id()}
	if tipo == ACAO_PLANTAR:
		# A semente sai da escolha feita na hora do toque, mesmo que o jogador
		# troque de semente antes de o personagem chegar.
		ordem["cultura"] = _cultura_escolhida
		# Primeiro plantio com a semente escolhida: o seletor sai da frente.
		_hud.recolher_seletor_de_sementes()
	if tipo == ACAO_MOVER:
		ordem["destino"] = destino
		ordem["marcador_do_destino"] = _criar_marcador(destino)
	_fila.append(ordem)
	# Ordem nova interrompe o passeio livre.
	_marcador_do_destino.visible = false
	_atualizar_interface()
	return true


## Texto do motivo para não aceitar a ordem agora, ou vazio se pode. Leva em
## conta as sementes já comprometidas com ordens que estão na fila.
func _recusa_ao_pedir(tipo: String, casa: Vector2i, destino: Vector2i = SEM_CASA) -> String:
	if _tem_ordem_na_casa(casa):
		return Textos.t("recusas.casa_na_fila")
	if tipo == ACAO_AJUDAR:
		return _recusa_ao_ajudar(casa, _pendentes(ACAO_AJUDAR))
	if not _visita.is_empty():
		return Textos.t("visita.so_regar")
	match tipo:
		ACAO_TERRA:
			var lugar := _fazenda.pode_colocar_terra(casa)
			if not lugar["ok"]:
				return _texto_do_lugar(lugar, _fazenda.retangulo_do_canteiro(casa), "recusas.deposito_nessa_casa_use_mover")
		ACAO_ARAR:
			var aragem := _fazenda.pode_arar(casa)
			if not aragem["ok"]:
				return _texto_da_recusa(aragem, tipo)
		ACAO_PLANTAR:
			var plantio := _fazenda.pode_plantar(casa, _cultura_escolhida)
			if not plantio["ok"]:
				return _texto_da_recusa(plantio)
			# Sem semente guardada livre, o plantio é pago com as moedas que a
			# fila ainda não prometeu a outros plantios.
			if _sementes_livres(_cultura_escolhida) <= 0:
				var pagamento := _fazenda.pode_pagar_plantio(_cultura_escolhida, _moedas_livres())
				if not pagamento["ok"]:
					return _texto_da_recusa(pagamento)
		ACAO_COLHER:
			var colheita := _fazenda.pode_colher(casa, _relogio)
			if not colheita["ok"]:
				return _texto_da_recusa(colheita)
			# Conta o espaço já prometido às colheitas que estão na fila.
			if int(colheita["quantidade"]) > _espaco_livre_no_deposito():
				return _texto_da_recusa({"motivo": Farm.RECUSA_DEPOSITO_CHEIO})
		ACAO_MOVER:
			if _tem_ordem_na_casa(destino):
				return Textos.t("recusas.destino_na_fila")
			var movimento := _fazenda.pode_mover_tile(casa, destino)
			if not movimento["ok"]:
				if movimento["motivo"] == Farm.RECUSA_SEM_TERRA:
					return _texto_da_recusa(movimento, tipo)
				return _texto_do_lugar(movimento, _fazenda.retangulo_do_canteiro(destino), "recusas.deposito_nessa_casa")
		ACAO_EXCLUIR:
			var exclusao := _fazenda.pode_remover_tile(casa)
			if not exclusao["ok"]:
				return _texto_da_recusa(exclusao, tipo)
	return ""


## Texto da recusa de um lugar: diz quando é o depósito ou uma construção que
## está no caminho.
func _texto_do_lugar(recusa: Dictionary, retangulo: Rect2i, texto_do_deposito: String) -> String:
	if recusa["motivo"] == Farm.RECUSA_CASA_OCUPADA:
		if _fazenda.deposito_ocupa_casas() and _fazenda.retangulo_do_deposito().intersects(retangulo):
			return Textos.t(texto_do_deposito)
		for x in range(retangulo.position.x, retangulo.end.x):
			for y in range(retangulo.position.y, retangulo.end.y):
				if _fazenda.casa_tem_objeto(Vector2i(x, y)):
					return Textos.t("recusas.objeto_nessa_casa")
	return _texto_da_recusa(recusa)


func _conduzir_ordem(delta: float) -> void:
	match _fase:
		Fase.PARADO:
			if not _fila.is_empty():
				_ordem = _fila.pop_front()
				_fase = Fase.ANDANDO
				_fazendeiro.direcao_manual = Vector3.ZERO
				_fazendeiro.seguir(_caminho_ate(_ponto_de_trabalho(_ordem["casa"]), _ordem["casa"]))
		Fase.TRABALHANDO:
			_tempo_da_acao += delta
			_indicador.definir_progresso(_tempo_da_acao / _duracao_da_acao)
			if _tempo_da_acao >= _duracao_da_acao:
				_concluir_ordem()


func _ao_chegar() -> void:
	if _fase != Fase.ANDANDO:
		# Era um passeio livre, e não uma ordem.
		_marcador_do_destino.visible = false
		return
	var tipo := String(_ordem["tipo"])
	var casa: Vector2i = _ordem["casa"]
	# Confere de novo: o estado pode ter mudado durante a caminhada.
	var conferencia := _consultar(_ordem)
	if not conferencia.get("ok", false):
		_hud.mostrar_aviso(String(conferencia["texto"]) if conferencia.has("texto") else _texto_da_recusa(conferencia, tipo))
		_encerrar_ordem()
		return

	var acoes: Dictionary = _config.get("acoes", {})
	var acao: Dictionary = acoes.get(tipo, {})
	if tipo == ACAO_AJUDAR:
		acao = {"nome": Textos.t("visita.regando"), "duracao_s": 1.0}
	# As ferramentas compradas na loja encurtam a ação.
	_duracao_da_acao = maxf(0.05, float(acao.get("duracao_s", 1.0)) * _fazenda_do_jogador().fator_da_acao(tipo))
	var animacao := tipo
	if tipo == ACAO_ARAR:
		_animar_sem_arar(casa, false, _duracao_da_acao)
	_tempo_da_acao = 0.0
	_fase = Fase.TRABALHANDO
	_fazendeiro.olhar_para(_centro_da_casa(casa))
	_fazendeiro.trabalhar(animacao)
	if tipo == ACAO_AJUDAR:
		Som.tocar("regar")
	_indicador.mostrar(tipo, String(acao.get("nome", tipo)))
	_posicionar_indicador()


## O anel fechou: só agora o efeito e o custo são aplicados.
func _concluir_ordem() -> void:
	var tipo := String(_ordem["tipo"])
	var casa: Vector2i = _ordem["casa"]
	var id_op := String(_ordem.get("id_op", ""))
	var resultado := {"ok": false, "motivo": ""}
	match tipo:
		ACAO_TERRA:
			resultado = _fazenda.colocar_terra(casa, _relogio, id_op)
			if resultado["ok"]:
				_animar_terra(casa, true)
				_soltar_poeira(_centro_da_casa(casa))
				_cumprir_dica("terra")
		ACAO_ARAR:
			resultado = _fazenda.arar(casa, _relogio, id_op)
			if resultado["ok"]:
				Som.tocar("enxada")
				_soltar_poeira(_centro_da_casa(casa))
		ACAO_PLANTAR:
			resultado = _fazenda.plantar(casa, _cultura_da_ordem(_ordem), _relogio, id_op)
			if resultado["ok"]:
				Som.tocar("plantar")
				_cumprir_dica("plantou")
				# Com o poço, a planta já nasce adiantada.
				_mostrar_plantio(casa, _fazenda.plantado_em(casa))
		ACAO_COLHER:
			resultado = _fazenda.colher(casa, _relogio, id_op)
			if resultado["ok"] and not resultado.get("repetida", false):
				Som.tocar("colher")
				_cumprir_dica("colheu")
				_animar_sem_arar(casa, true)
				_mostrar_colheita(casa)
				_mostrar_recompensa(casa, resultado)
		ACAO_MOVER:
			var destino: Vector2i = _ordem["destino"]
			var plantado := _fazenda.estado_da_casa(casa) == Farm.Estado.PLANTADO
			var plantado_em := _fazenda.plantado_em(casa)
			resultado = _fazenda.mover_tile(casa, destino)
			if resultado["ok"]:
				Som.tocar("colocar")
				# O tile sai de uma casa e nasce na outra. O que estava
				# plantado vai junto, com o mesmo tempo de crescimento.
				_animar_terra(casa, false)
				_animar_terra(destino, true)
				_soltar_poeira(_centro_da_casa(casa))
				_soltar_poeira(_centro_da_casa(destino))
				_limpar_plantas(casa)
				if plantado:
					_mostrar_plantio(destino, plantado_em)
		ACAO_EXCLUIR:
			resultado = _fazenda.remover_tile(casa)
			if resultado["ok"]:
				_animar_terra(casa, false)
				_soltar_poeira(_centro_da_casa(casa))
				_limpar_plantas(casa)
				_hud.mostrar_aviso(Textos.t("avisos.tile_excluido"))
		ACAO_AJUDAR:
			# Quem decide é o servidor; a resposta chega depois e acerta a planta.
			_ajudar(casa, id_op)
			resultado = {"ok": true, "repetida": true}

	if resultado["ok"]:
		if not resultado.get("repetida", false):
			_enviar_ordem(tipo, casa, id_op)
		_indicador.concluir()
		_salvar()
	else:
		_indicador.cancelar()
		Som.tocar("erro")
		_hud.mostrar_aviso(_texto_da_recusa(resultado, tipo))
	_encerrar_ordem()


## Manda para o servidor a ordem que o personagem acabou de cumprir.
func _enviar_ordem(tipo: String, casa: Vector2i, id_op: String) -> void:
	var dados := Operacoes.casa(casa)
	match tipo:
		ACAO_TERRA:
			_enviar(Operacoes.COLOCAR_TERRA, dados, id_op)
		ACAO_ARAR:
			_enviar(Operacoes.ARAR, dados, id_op)
		ACAO_PLANTAR:
			dados["cultura"] = _cultura_da_ordem(_ordem)
			_enviar(Operacoes.PLANTAR, dados, id_op)
		ACAO_COLHER:
			_enviar(Operacoes.COLHER, dados, id_op)
		ACAO_MOVER:
			var destino: Vector2i = _ordem["destino"]
			dados["para_x"] = destino.x
			dados["para_y"] = destino.y
			_enviar(Operacoes.MOVER_TILE, dados, id_op)
		ACAO_EXCLUIR:
			_enviar(Operacoes.REMOVER_TILE, dados, id_op)


## Popup acima do tile, produto voando para o depósito e, se subiu de nível, a
## celebração.
func _mostrar_recompensa(casa: Vector2i, resultado: Dictionary) -> void:
	if String(resultado.get("achado", "")) != "":
		_hud.mostrar_aviso(Textos.t("obra.achado", _materiais_por_extenso({String(resultado["achado"]): 1})))
	var cultura := String(resultado["cultura"])
	var ponto := _camera.unproject_position(_centro_da_casa(casa) + Vector3.UP * ALTURA_DA_RECOMPENSA)
	var foto := _foto_madura(cultura)
	_hud.mostrar_recompensa(ponto, foto, int(resultado["quantidade"]), int(resultado.get("xp", 0)))
	_hud.voar(foto if foto != null else Estilo.icone("milho"), ponto, "deposito", int(resultado["quantidade"]))
	if int(resultado.get("niveis_ganhos", 0)) > 0:
		_celebrar_nivel()


func _celebrar_nivel() -> void:
	var novidades: Array = []
	for id: String in _culturas:
		if _fazenda.nivel_minimo(id) == _fazenda.nivel:
			novidades.append(Textos.t("nivel.novidade_semente", _nome_minusculo(id)))
	for indice in _fazenda.quantidade_de_estagios():
		if indice > 0 and _fazenda.nivel_do_estagio(indice) == _fazenda.nivel:
			novidades.append(Textos.t("nivel.novidade_estagio", _fazenda.nome_do_estagio(indice).to_lower()))
	for tipo: String in _fazenda.tipos_de_objeto():
		var dados := _fazenda.dados_do_objeto(tipo)
		if int(dados.get("nivel_minimo", 1)) == _fazenda.nivel and _fazenda.nivel > 1:
			novidades.append(Textos.t("nivel.novidade_item", String(dados.get("nome", tipo)).to_lower()))
	for id: String in _fazenda.ids_das_ferramentas():
		var dados := _fazenda.dados_da_ferramenta(id)
		if int(dados.get("nivel_minimo", 1)) == _fazenda.nivel:
			novidades.append(Textos.t("nivel.novidade_item", String(dados.get("nome", id)).to_lower()))
	Som.tocar("nivel")
	_hud.celebrar_nivel(_fazenda.nivel, novidades)
	# Nível novo pode liberar terreno: as placas mudam.
	_atualizar_placas()


func _encerrar_ordem() -> void:
	_soltar_marcadores(_ordem)
	_ordem = {}
	_fazendeiro.trabalhando = false
	_fase = Fase.PARADO
	_atualizar_interface()


## Cancela a ação em andamento e esvazia a fila. Nada é aplicado nem cobrado.
func _cancelar_tudo() -> void:
	for ordem in _fila:
		_soltar_marcadores(ordem)
	_fila.clear()
	_soltar_marcadores(_ordem)
	_ordem = {}
	_fazendeiro.parar()
	_indicador.cancelar()
	_fase = Fase.PARADO
	_atualizar_interface()


## Cancela só a ordem que usa a casa, esteja ela na fila ou em andamento.
## Nada é aplicado nem cobrado. Devolve se havia ordem.
func _cancelar_ordem_da_casa(casa: Vector2i) -> bool:
	if _ordem_usa_a_casa(_ordem, casa):
		_soltar_marcadores(_ordem)
		_ordem = {}
		_fazendeiro.parar()
		_indicador.cancelar()
		_fase = Fase.PARADO
	else:
		var achou := false
		for i in _fila.size():
			if _ordem_usa_a_casa(_fila[i], casa):
				_soltar_marcadores(_fila[i])
				_fila.remove_at(i)
				achou = true
				break
		if not achou:
			return false
	_hud.mostrar_aviso(Textos.t("avisos.ordem_cancelada"))
	_atualizar_interface()
	return true


func _consultar(ordem: Dictionary) -> Dictionary:
	var casa: Vector2i = ordem["casa"]
	match String(ordem["tipo"]):
		ACAO_TERRA:
			return _fazenda.pode_colocar_terra(casa, _relogio)
		ACAO_ARAR:
			return _fazenda.pode_arar(casa)
		ACAO_PLANTAR:
			return _fazenda.pode_plantar(casa, _cultura_da_ordem(ordem))
		ACAO_COLHER:
			return _fazenda.pode_colher(casa, _relogio)
		ACAO_MOVER:
			return _fazenda.pode_mover_tile(casa, ordem["destino"])
		ACAO_EXCLUIR:
			return _fazenda.pode_remover_tile(casa)
		ACAO_AJUDAR:
			# A ordem em curso ainda conta em `_pendentes`; ela não se barra.
			var recusa := _recusa_ao_ajudar(casa, _pendentes(ACAO_AJUDAR) - 1)
			return {"ok": true} if recusa == "" else {"ok": false, "motivo": "", "texto": recusa}
	return {"ok": false, "motivo": ""}


func _ocupado() -> bool:
	return not _fila.is_empty() or not _ordem.is_empty()


## Quantas ordens de um tipo ainda não foram aplicadas, contando a que está em andamento.
func _pendentes(tipo: String) -> int:
	var total := 0
	for ordem in _fila:
		if ordem["tipo"] == tipo:
			total += 1
	if not _ordem.is_empty() and _ordem["tipo"] == tipo:
		total += 1
	return total


## Moedas que os plantios na fila vão gastar: cada um paga a semente na hora,
## menos os que usam semente guardada (essas são gastas primeiro).
func _moedas_comprometidas() -> int:
	var por_cultura := {}
	var ordens: Array = _fila.duplicate()
	if not _ordem.is_empty():
		ordens.append(_ordem)
	for ordem: Dictionary in ordens:
		if ordem["tipo"] == ACAO_PLANTAR:
			var cultura := _cultura_da_ordem(ordem)
			por_cultura[cultura] = int(por_cultura.get(cultura, 0)) + 1
	var total := 0
	for cultura: String in por_cultura:
		var pagos := maxi(0, int(por_cultura[cultura]) - _fazenda.quantidade_de_sementes(cultura))
		total += pagos * _fazenda.preco_da_semente(cultura)
	return total


## Moedas do jogador que ainda não estão prometidas a plantios na fila. É o
## saldo que aparece no alto: o toque na terra já desconta a semente.
func _moedas_livres() -> int:
	return _fazenda.moedas - _moedas_comprometidas()


## Sementes de uma cultura que ainda não estão prometidas a ordens de plantio na fila.
func _sementes_livres(cultura: String) -> int:
	var total := _fazenda.quantidade_de_sementes(cultura)
	var ordens: Array = _fila.duplicate()
	if not _ordem.is_empty():
		ordens.append(_ordem)
	for ordem: Dictionary in ordens:
		if ordem["tipo"] == ACAO_PLANTAR and _cultura_da_ordem(ordem) == cultura:
			total -= 1
	return total


## Espaço do depósito que ainda não está prometido às colheitas da fila.
func _espaco_livre_no_deposito() -> int:
	var total := _fazenda.espaco_no_deposito()
	var ordens: Array = _fila.duplicate()
	if not _ordem.is_empty():
		ordens.append(_ordem)
	for ordem: Dictionary in ordens:
		if ordem["tipo"] == ACAO_COLHER:
			var cultura := _dados_da_cultura(_fazenda.cultura_da_casa(ordem["casa"]))
			total -= int(cultura.get("colheita_por_tile", 0))
	return total


## Tiles maduros que ainda não têm ordem na fila.
func _maduras_sem_ordem() -> Array[Vector2i]:
	var lista: Array[Vector2i] = []
	var com_ordem := _canteiros_com_ordem()
	for casa in _fazenda.casas_maduras(_relogio):
		if not com_ordem.has(casa):
			lista.append(casa)
	return lista


## Os canteiros em que alguma ordem (a atual ou da fila) vai mexer, como
## conjunto. Para quem pergunta por muitos canteiros de uma vez: perguntar um
## a um com `_tem_ordem_na_casa` percorre a fila inteira a cada pergunta, e
## com "Colher tudo" numa fazenda grande isso travava o jogo.
func _canteiros_com_ordem() -> Dictionary:
	var canteiros := {}
	if _ordem.is_empty() and _fila.is_empty():
		return canteiros
	var ordens: Array = _fila.duplicate()
	ordens.append(_ordem)
	for ordem: Dictionary in ordens:
		if ordem.is_empty():
			continue
		for canto: Vector2i in [ordem["casa"], ordem.get("destino", SEM_CASA)]:
			if canto == SEM_CASA:
				continue
			var lugar := _fazenda.retangulo_do_canteiro(canto)
			for x in range(lugar.position.x, lugar.end.x):
				for y in range(lugar.position.y, lugar.end.y):
					var canteiro := _fazenda.canteiro_em(Vector2i(x, y))
					if canteiro != Farm.SEM_CASA:
						canteiros[canteiro] = true
	return canteiros


## "Colher tudo": põe na fila todos os tiles maduros, na ordem que deixa o
## caminho curto. O que não cabe no depósito fica para depois, com aviso.
func _ao_pedir_colher_tudo() -> void:
	if not _visita.is_empty():
		return
	var maduras := _maduras_sem_ordem()
	if maduras.is_empty():
		_hud.mostrar_aviso(Textos.t("avisos.nenhuma_pronta"))
		return
	var entraram := 0
	_interface_em_espera = true
	# O espaço é contado uma vez e descontado a cada ordem aceita.
	var espaco := _espaco_livre_no_deposito()
	for casa in Caminho.rota_curta(_casa_do_ponto(_fazendeiro.position), maduras):
		var rende := int(_dados_da_cultura(_fazenda.cultura_da_casa(casa)).get("colheita_por_tile", 0))
		if rende > espaco:
			continue
		if _pedir(ACAO_COLHER, casa):
			entraram += 1
			espaco -= rende
	_interface_em_espera = false
	_atualizar_interface()
	var ficaram := maduras.size() - entraram
	if ficaram > 0:
		var quantos := Textos.t("avisos.tile_ficou") if ficaram == 1 else Textos.t("avisos.tiles_ficaram", ficaram)
		_hud.mostrar_aviso(Textos.t("avisos.deposito_cheio_sobrou", quantos))


func _cultura_da_ordem(ordem: Dictionary) -> String:
	return String(ordem.get("cultura", _cultura_escolhida))


func _dados_da_cultura(id: String) -> Dictionary:
	return _culturas.get(id, {})


func _nome_da_cultura(id: String) -> String:
	return String(_dados_da_cultura(id).get("nome", id))


## Nome em minúscula, para o meio da frase: "semente de cenoura".
func _nome_minusculo(id: String) -> String:
	return _nome_da_cultura(id).to_lower()


## "O milho", "A cenoura": artigo de data/culturas.json, no começo da frase.
func _nome_com_artigo(id: String) -> String:
	var artigo := String(_dados_da_cultura(id).get("artigo", "o"))
	return "%s %s" % [artigo.capitalize(), _nome_minusculo(id)]


## Verdadeiro se a casa é a origem ou o destino de alguma ordem pendente.
func _tem_ordem_na_casa(casa: Vector2i) -> bool:
	if _ordem_usa_a_casa(_ordem, casa):
		return true
	for ordem in _fila:
		if _ordem_usa_a_casa(ordem, casa):
			return true
	return false


func _ordem_usa_a_casa(ordem: Dictionary, casa: Vector2i) -> bool:
	return _ordem_toca(ordem, _fazenda.retangulo_do_canteiro(casa))


## Verdadeiro se o canteiro da ordem (ou o destino dele, no Mover) cruza o retângulo.
func _ordem_toca(ordem: Dictionary, retangulo: Rect2i) -> bool:
	if ordem.is_empty():
		return false
	if _fazenda.retangulo_do_canteiro(ordem["casa"]).intersects(retangulo):
		return true
	var destino: Vector2i = ordem.get("destino", SEM_CASA)
	return destino != SEM_CASA and _fazenda.retangulo_do_canteiro(destino).intersects(retangulo)


func _tem_ordem_no_retangulo(retangulo: Rect2i) -> bool:
	if _ordem_toca(_ordem, retangulo):
		return true
	for ordem in _fila:
		if _ordem_toca(ordem, retangulo):
			return true
	return false


func _alguma_casa_madura() -> bool:
	for casa in _fazenda.casas_com_terra():
		if _fazenda.esta_madura(casa, _relogio):
			return true
	return false


## `tipo` muda o texto quando o mesmo motivo vale para ações diferentes.
func _texto_da_recusa(resultado: Dictionary, tipo: String = "") -> String:
	match String(resultado.get("motivo", "")):
		Farm.RECUSA_FORA_DA_AREA:
			return Textos.t("recusas.fora_da_area")
		Farm.RECUSA_CASA_OCUPADA:
			return Textos.t("recusas.casa_ocupada")
		Farm.RECUSA_FORA_DO_PASSO:
			return Textos.t("recusas.fora_do_passo")
		Farm.RECUSA_CERCA_DE_OUTRO_MODELO:
			return Textos.t("recusas.cerca_de_outro_modelo")
		Farm.RECUSA_NAO_E_CERCA:
			return Textos.t("recusas.nao_e_cerca")
		Farm.RECUSA_SEM_MOEDAS:
			return Textos.t("recusas.sem_moedas", _moedas_por_extenso(int(resultado.get("falta", 0))))
		Farm.RECUSA_SEM_SEMENTE:
			var nome := _nome_minusculo(_cultura_escolhida)
			if _fazenda.moedas < _fazenda.preco_da_semente(_cultura_escolhida) and _total_colhido() > 0:
				return Textos.t("recusas.sem_semente_vender", nome)
			return Textos.t("recusas.sem_semente", nome)
		Farm.RECUSA_SEM_COLHEITA:
			return Textos.t("recusas.sem_colheita")
		Farm.RECUSA_SEM_TERRA:
			if tipo == ACAO_MOVER:
				return Textos.t("recusas.sem_tile_mover")
			if tipo == ACAO_EXCLUIR:
				return Textos.t("recusas.sem_tile_excluir")
			return Textos.t("recusas.sem_terra")
		Farm.RECUSA_JA_PLANTADO:
			return Textos.t("recusas.ja_plantado")
		Farm.RECUSA_JA_ARADO:
			return Textos.t("recusas.ja_arado")
		Farm.RECUSA_PRECISA_ARAR:
			return Textos.t("recusas.precisa_arar")
		Farm.RECUSA_NADA_PLANTADO:
			return Textos.t("recusas.nada_plantado")
		Farm.RECUSA_DEPOSITO_CHEIO:
			return Textos.t("recusas.deposito_cheio")
		Farm.RECUSA_DEPOSITO_NO_MAXIMO:
			return Textos.t("recusas.deposito_no_maximo")
		Farm.RECUSA_NIVEL_BAIXO:
			return Textos.t("recusas.nivel_baixo", int(resultado.get("nivel", 1)))
		Farm.RECUSA_TERRENO_DISTANTE:
			return Textos.t("recusas.terreno_distante")
		Farm.RECUSA_TERRENO_JA_COMPRADO:
			return Textos.t("recusas.terreno_ja_comprado")
		Farm.RECUSA_FORA_DO_MAPA:
			return Textos.t("recusas.fora_do_mapa")
		Farm.RECUSA_LIMITE_ATINGIDO:
			return Textos.t("recusas.limite_atingido", int(resultado.get("limite", 1)))
		Farm.RECUSA_SEM_OBJETO:
			return Textos.t("recusas.sem_objeto")
		Farm.RECUSA_NADA_A_COLETAR:
			if resultado.has("falta"):
				return Textos.t("recusas.nada_a_coletar_falta", _tempo_curto(float(resultado["falta"])))
			return Textos.t("recusas.nada_a_coletar")
		Farm.RECUSA_JA_TEM:
			return Textos.t("recusas.ja_tem")
		Farm.RECUSA_EM_OBRA, Farm.RECUSA_PRECISA_DE_OBRA, Farm.RECUSA_OBRA_CONCLUIDA, Farm.RECUSA_ETAPA_ERRADA, \
				Farm.RECUSA_SEM_MATERIAL, Farm.RECUSA_MATERIAL_DESCONHECIDO, Farm.RECUSA_QUANTIDADE_INVALIDA:
			return Textos.t("recusas." + String(resultado["motivo"]))
		Farm.RECUSA_ABRIGO_CHEIO:
			return Textos.t("recusas.abrigo_cheio", int(resultado.get("vagas", 0)))
		Farm.RECUSA_NAO_E_ABRIGO, Farm.RECUSA_NAO_E_ANIMAL, Farm.RECUSA_ABRIGO_NAO_GUARDA, Farm.RECUSA_NIVEL_MAXIMO:
			return Textos.t("recusas." + String(resultado["motivo"]))
		Farm.RECUSA_MISSAO_INCOMPLETA:
			return Textos.t("recusas.missao_incompleta")
		Farm.RECUSA_JA_RESGATADA, Farm.RECUSA_CONQUISTA_COMPLETA:
			return Textos.t("recusas.ja_resgatada")
		Farm.RECUSA_MISSAO_DESCONHECIDA:
			return Textos.t("recusas.missao_vencida")
		Farm.RECUSA_AINDA_CRESCENDO:
			var cultura := String(resultado.get("cultura", ""))
			var quem := _nome_com_artigo(cultura) if cultura != "" else Textos.t("recusas.a_planta")
			return Textos.t("recusas.ainda_crescendo", [quem, ceili(float(resultado.get("falta", 0.0)))])
	return Textos.t("recusas.generica")


func _moedas_por_extenso(valor: int) -> String:
	return Textos.t("formas.moeda_um") if valor == 1 else Textos.t("formas.moeda_varias", valor)


# --- Ferramentas, cursores e interface ---

func _ao_pedir_ferramenta(nome: String) -> void:
	var pedida: Variant = NOMES_DAS_FERRAMENTAS.find_key(nome)
	if pedida == null:
		return
	var ferramenta: Ferramenta = pedida
	# Tocar de novo na ferramenta em uso larga a ferramenta.
	_escolher_ferramenta(Ferramenta.NENHUMA if ferramenta == _ferramenta else ferramenta)


func _escolher_ferramenta(ferramenta: Ferramenta) -> void:
	if not _visita.is_empty():
		# Na fazenda de um amigo não há ferramenta: só regar.
		ferramenta = Ferramenta.NENHUMA
	# Escolher outra ferramenta (ou nenhuma) descarta a semente que esperava
	# a Feirinha fechar para ir para a mão.
	_semente_da_compra = ""
	_sair_da_edicao()
	_movendo_deposito = false
	_ferramenta = ferramenta
	if ferramenta == Ferramenta.PLANTAR and _sementes_livres(_cultura_escolhida) <= 0 \
			and _fazenda.nivel < _fazenda.nivel_minimo(_cultura_escolhida):
		# A escolhida ainda não foi liberada (pode vir de outra conta): volta
		# para a primeira cultura liberada.
		for id: String in _culturas:
			if _fazenda.nivel >= _fazenda.nivel_minimo(id):
				_escolher_semente(id)
				break
	if ferramenta == Ferramenta.PLANTAR:
		_hud.abrir_seletor_de_sementes()
	_origem_do_movimento = SEM_CASA
	# A grade aparece quando a escolha é de casa: colocar e mover.
	_animar_grade(1.0 if ferramenta == Ferramenta.TERRA or ferramenta == Ferramenta.MOVER else 0.0)
	_aplicar_cursor()
	_atualizar_interface()


func _dica_da_ferramenta() -> String:
	match _ferramenta:
		Ferramenta.TERRA:
			return Textos.t("dicas.terra")
		Ferramenta.PLANTAR:
			var guardadas := _sementes_livres(_cultura_escolhida)
			if guardadas > 0:
				return Textos.t("dicas.plantar_guardadas", [_nome_minusculo(_cultura_escolhida), guardadas])
			return Textos.t("dicas.plantar", [_nome_minusculo(_cultura_escolhida), _moedas_por_extenso(_fazenda.preco_da_semente(_cultura_escolhida))])
		Ferramenta.COLHER:
			return Textos.t("dicas.colher")
		Ferramenta.ARAR:
			return Textos.t("dicas.arar")
		Ferramenta.MOVER:
			if _movendo_deposito:
				return Textos.t("dicas.mover_deposito")
			if _origem_do_movimento == SEM_CASA:
				return Textos.t("dicas.mover_origem")
			return Textos.t("dicas.mover_destino")
		Ferramenta.EXCLUIR:
			return Textos.t("dicas.excluir")
	return ""


## Cursores das ferramentas, a partir dos ícones. O de plantar começa com o
## broto e troca para a planta madura quando a foto do modelo 3D fica pronta.
func _preparar_cursores() -> void:
	_cursores["nenhuma"] = _cursor_da_textura(Estilo.icone("ponteiro"), Vector2(0.23, 0.11))
	# Preparar, Colher e Arar usam os mesmos ícones 3D do speed dial. A ponta
	# fica onde a ferramenta trabalha (pixels no desenho de 256 px): bico da pá,
	# ponta da lâmina da foice e ponta do dente do meio do ancinho.
	_cursores["terra"] = _cursor_3d("tool_soil", Vector2(52.0, 220.0))
	_cursores["plantar"] = _cursor_com_planta(Estilo.icone("semente"))
	if _cursores["plantar"].is_empty():
		_cursores["plantar"] = _cursor_da_textura(Estilo.icone("plantar"), Vector2(0.5, 0.84))
	_cursores["colher"] = _cursor_3d("tool_harvest", Vector2(58.0, 58.0))
	_cursores["arar"] = _cursor_3d("tool_rake", Vector2(84.0, 222.0))
	_cursores["mover"] = _cursor_da_textura(Estilo.icone("mover"), Vector2(0.5, 0.5))
	_cursores["excluir"] = _cursor_da_textura(Estilo.icone("excluir"), Vector2(0.5, 0.5))


## `ponta` é o ponto do desenho que marca o clique, de 0 a 1 nos dois eixos.
func _cursor_da_textura(textura: Texture2D, ponta: Vector2) -> Dictionary:
	if textura == null:
		return {}
	var imagem := textura.get_image()
	if imagem == null:
		return {}
	if imagem.is_compressed():
		imagem.decompress()
	imagem.convert(Image.FORMAT_RGBA8)
	imagem.resize(LADO_DO_CURSOR, LADO_DO_CURSOR, Image.INTERPOLATE_LANCZOS)
	return {"textura": ImageTexture.create_from_image(imagem), "ponta": ponta * float(LADO_DO_CURSOR)}


## Cursor a partir de um ícone 3D (assets/ui/icones3d, 256 px). Corta a sobra
## transparente em volta para a ferramenta encher o cursor; `ponta_em_px` é o
## ponto do clique no desenho original. Sem o ícone 3D, cai no vetorial.
func _cursor_3d(nome: String, ponta_em_px: Vector2) -> Dictionary:
	var textura := Tokens.icone_3d(nome)
	if textura == null:
		return {}
	var imagem := textura.get_image()
	if imagem == null:
		return {}
	if imagem.is_compressed():
		imagem.decompress()
	imagem.convert(Image.FORMAT_RGBA8)
	var usado := imagem.get_used_rect()
	var lado := maxi(usado.size.x, usado.size.y)
	var canto := Vector2i(usado.position.x - (lado - usado.size.x) / 2, usado.position.y - (lado - usado.size.y) / 2)
	var quadrado := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	quadrado.blit_rect(imagem, Rect2i(canto, Vector2i(lado, lado)), Vector2i.ZERO)
	quadrado.resize(LADO_DO_CURSOR, LADO_DO_CURSOR, Image.INTERPOLATE_LANCZOS)
	var ponta := (ponta_em_px - Vector2(canto)) / float(lado) * float(LADO_DO_CURSOR)
	ponta = ponta.clamp(Vector2.ZERO, Vector2.ONE * float(LADO_DO_CURSOR - 1))
	return {"textura": ImageTexture.create_from_image(quadrado), "ponta": ponta}


func _cursor_atual() -> Dictionary:
	if String(_colheita_automatica.get("tipo", "")) == "arar":
		return _cursores.get("arar", {})
	if not _colheita_automatica.is_empty():
		return _cursores.get("colher", {})
	return _cursores.get(NOMES_DAS_FERRAMENTAS[_ferramenta], {})


func _aplicar_cursor() -> void:
	if _demonstracao:
		return
	var cursor := _cursor_atual()
	if _hud != null and _hud.em_modo_foto():
		# No modo foto a ferramenta continua escolhida, mas o cursor dela some.
		cursor = {}
	if (_ferramenta == Ferramenta.NENHUMA and _colheita_automatica.is_empty()) or cursor.is_empty():
		# Sem ferramenta, vale a seta do sistema.
		Input.set_custom_mouse_cursor(null)
		return
	Input.set_custom_mouse_cursor(cursor["textura"], Input.CURSOR_ARROW, cursor["ponta"])


## Na gravação não existe mouse: um cursor desenhado acompanha a casa em foco.
func _mostrar_cursor_da_demonstracao() -> void:
	var cursor := _cursor_atual()
	if not _tem_foco or cursor.is_empty() or _hud.tem_janela_aberta():
		_hud.definir_cursor_falso(null)
		return
	var ponto := _camera.unproject_position(_centro_da_casa(_casa_em_foco))
	_hud.definir_cursor_falso(cursor["textura"], ponto, cursor["ponta"])


## Fotografa as fases de cada cultura a partir do modelo 3D: as fotos viram as
## miniaturas da loja, e a da planta madura vira o cursor de plantio.
func _fotografar_culturas(culturas: Dictionary) -> void:
	var fotografo: CropSnapshot = null
	var mudou := false
	for id: String in culturas:
		var cultura: Dictionary = culturas[id]
		var progressos := CropSnapshot.progressos_das_fotos(cultura)
		var fotos := CropSnapshot.fotos_prontas_da_cultura(id, progressos.size())
		var da_hora := fotos.is_empty()
		if da_hora:
			if fotografo == null:
				fotografo = CropSnapshot.new()
				fotografo.name = "Fotografo"
				add_child(fotografo)
			fotos = await fotografo.fotografar(cultura, progressos)
		_fotos[id] = fotos
		_hud.loja.definir_miniaturas(id, fotos)
		if id == _cultura_escolhida:
			_atualizar_cursor_de_plantio()
		if da_hora:
			# A foto demorou: a interface mostra cada uma assim que chega.
			_atualizar_interface()
		else:
			mudou = true
	if mudou:
		_atualizar_interface()
	if fotografo != null:
		fotografo.queue_free()


## O cursor de plantio é a seta com a planta madura da semente escolhida num
## disco ao lado: a ponta da seta marca o tile, e a planta diz o que vai nele.
func _atualizar_cursor_de_plantio() -> void:
	var madura := _foto_madura(_cultura_escolhida)
	var cursor := _cursor_com_planta(madura if madura != null else Estilo.icone("semente"))
	if cursor.is_empty():
		cursor = _cursor_da_textura(Estilo.icone("plantar"), Vector2(0.5, 0.84))
	_cursores["plantar"] = cursor
	_aplicar_cursor()


func _cursor_com_planta(planta: Texture2D) -> Dictionary:
	var seta_tex := Estilo.icone("ponteiro")
	if planta == null or seta_tex == null:
		return {}
	var lado := LADO_DO_CURSOR_DE_PLANTIO
	var tela := Image.create_empty(lado, lado, false, Image.FORMAT_RGBA8)
	# Disco creme com aro verde no canto de baixo à direita.
	var raio := lado * 0.33
	var centro := Vector2(lado - raio - 1.0, lado - raio - 1.0)
	var aro := 3.0
	for y in lado:
		for x in lado:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(centro)
			if d > raio + 0.5:
				continue
			var cor := Estilo.VERDE if d > raio - aro else Estilo.CREME
			cor.a = clampf(raio + 0.5 - d, 0.0, 1.0)
			tela.set_pixel(x, y, cor)
	var lado_da_planta := int((raio - aro) * 2.0 * 0.92)
	var foto := _imagem_rgba(planta, lado_da_planta, true)
	if foto != null:
		var canto := Vector2i(centro - Vector2(lado_da_planta, lado_da_planta) * 0.5)
		tela.blend_rect(foto, Rect2i(Vector2i.ZERO, foto.get_size()), canto)
	# A seta por cima, no canto de cima à esquerda; a ponta dela é o clique.
	var lado_da_seta := int(lado * 0.62)
	var seta := _imagem_rgba(seta_tex, lado_da_seta)
	if seta != null:
		tela.blend_rect(seta, Rect2i(Vector2i.ZERO, seta.get_size()), Vector2i.ZERO)
	return {"textura": ImageTexture.create_from_image(tela), "ponta": Vector2(0.23, 0.11) * float(lado_da_seta)}


## A imagem da textura em `lado` x `lado`. Com `recortar`, corta antes a
## margem transparente, para a planta ocupar o disco todo, sem distorcer.
func _imagem_rgba(textura: Texture2D, lado: int, recortar: bool = false) -> Image:
	var imagem := textura.get_image()
	if imagem == null:
		return null
	imagem = imagem.duplicate()
	if imagem.is_compressed():
		imagem.decompress()
	imagem.convert(Image.FORMAT_RGBA8)
	if recortar:
		var usado := imagem.get_used_rect()
		if usado.size.x > 0 and usado.size.y > 0:
			imagem = imagem.get_region(usado)
		var escala := float(lado) / float(maxi(imagem.get_width(), imagem.get_height()))
		var largura := maxi(1, roundi(imagem.get_width() * escala))
		var altura := maxi(1, roundi(imagem.get_height() * escala))
		imagem.resize(largura, altura, Image.INTERPOLATE_LANCZOS)
		var quadro := Image.create_empty(lado, lado, false, Image.FORMAT_RGBA8)
		quadro.blit_rect(imagem, Rect2i(Vector2i.ZERO, imagem.get_size()), Vector2i((lado - largura) / 2, (lado - altura) / 2))
		return quadro
	imagem.resize(lado, lado, Image.INTERPOLATE_LANCZOS)
	return imagem


func _foto_madura(id: String) -> Texture2D:
	var fotos: Array = _fotos.get(id, [])
	if fotos.is_empty():
		return null
	return fotos[fotos.size() - 1]


## Troca a semente da ferramenta Plantar.
func _escolher_semente(id: String) -> void:
	if not _culturas.has(id) or id == _cultura_escolhida:
		return
	_cultura_escolhida = id
	_atualizar_cursor_de_plantio()
	_atualizar_interface()
	_salvar()


## A semente arrastada planta em cada tile vazio por onde passa. Quem decide
## se pode é a mesma regra do toque, então a fila e as sementes são respeitadas.
func _ao_arrastar_semente(id: String, ponto_da_tela: Vector2) -> void:
	if not _visita.is_empty():
		return
	if id != _cultura_escolhida:
		_escolher_semente(id)
	_atualizar_foco(ponto_da_tela)
	if _tem_foco and _fazenda.estado_da_casa(_casa_em_foco) == Farm.Estado.TERRA \
			and _recusa_ao_pedir(ACAO_PLANTAR, _casa_em_foco) == "":
		_pedir(ACAO_PLANTAR, _casa_em_foco)
		_plantou_no_arrasto = true


## Ao soltar: se o arrasto não plantou nada, diz por que não deu na casa do fim.
func _ao_soltar_semente(id: String, ponto_da_tela: Vector2) -> void:
	_ao_arrastar_semente(id, ponto_da_tela)
	if not _plantou_no_arrasto:
		if not _tem_foco or _fazenda.estado_da_casa(_casa_em_foco) == Farm.Estado.LIVRE:
			_hud.mostrar_aviso(Textos.t("avisos.solte_a_semente"))
		else:
			var recusa := _recusa_ao_pedir(ACAO_PLANTAR, _casa_em_foco)
			if recusa != "":
				_hud.mostrar_aviso(recusa)
	_plantou_no_arrasto = false


func _abrir_loja() -> void:
	if not _visita.is_empty():
		return
	_escolher_ferramenta(Ferramenta.NENHUMA)
	_hud.deposito.fechar()
	_hud.missoes.fechar()
	_atualizar_interface()
	_hud.loja.abrir()
	# No passo das construções, a loja já abre nessa aba.
	if _passo_atual_do_tutorial() == "construcoes":
		_hud.loja.mostrar_aba(ABA_CONSTRUCOES)
		_cumprir_dica("construcoes")


func _abrir_deposito() -> void:
	if not _visita.is_empty():
		return
	_escolher_ferramenta(Ferramenta.NENHUMA)
	_hud.loja.fechar()
	_hud.missoes.fechar()
	_atualizar_interface()
	_hud.deposito.abrir()


## A semente comprada fica na mão: a ferramenta Plantar entra em uso, o
## cursor mostra a planta e o HUD mostra a semente com o X para largar.
func _por_semente_comprada_na_mao() -> void:
	var cultura := _semente_da_compra
	_semente_da_compra = ""
	if cultura == "" or not _visita.is_empty():
		return
	_escolher_semente(cultura)
	_escolher_ferramenta(Ferramenta.PLANTAR)
	# A semente já foi escolhida na Feirinha: só o indicador "Plantando" (com
	# o X) aparece, sem o seletor de sementes (Vitor, 2026-12-10). Tocar no
	# indicador ainda abre o seletor para trocar.
	_hud.recolher_seletor_de_sementes()


## A Feirinha fechou (X, toque fora ou Esc): a última semente comprada nela
## vai para a mão. Quem fecha a loja para abrir outra coisa escolhe uma
## ferramenta antes, e isso descarta a semente pendente.
func _ao_fechar_loja() -> void:
	_por_semente_comprada_na_mao()


## A loja vai fechar para outra coisa ir para a mão (construção, decoração,
## expansão): a semente comprada antes não entra no lugar dela.
func _largar_semente_da_compra() -> void:
	_semente_da_compra = ""


## A Feirinha só mostra as sementes: escolher uma põe a ferramenta Plantar
## na mão com ela, e cada toque numa terra pronta desconta o preço da semente
## das moedas (não existe mais compra de semente para guardar).
func _ao_pedir_compra(cultura: String, _quantidade: int = 1) -> void:
	if not _culturas.has(cultura):
		return
	if _fazenda.quantidade_de_sementes(cultura) <= 0 and _fazenda.nivel < _fazenda.nivel_minimo(cultura):
		_hud.mostrar_aviso(_texto_da_recusa({"motivo": Farm.RECUSA_NIVEL_BAIXO, "nivel": _fazenda.nivel_minimo(cultura)}))
		return
	Som.tocar("comprar")
	_cumprir_dica("comprou")
	_semente_da_compra = cultura
	if _hud.loja.aberta():
		# Fechar a loja põe a semente na mão (ver _ao_fechar_loja).
		_hud.loja.fechar()
	else:
		_por_semente_comprada_na_mao()
	_atualizar_interface()
	_salvar()


## Venda de um produto, pela linha dele no depósito.
func _ao_pedir_venda(cultura: String, quantidade: int) -> void:
	var id_op := _novo_id()
	var resultado := _fazenda.vender(cultura, quantidade, _relogio, id_op)
	if not resultado["ok"]:
		_hud.mostrar_aviso(_texto_da_recusa(resultado))
		return
	_enviar(Operacoes.VENDER, {"cultura": cultura, "quantidade": quantidade}, id_op)
	_depois_da_venda(quantidade, int(resultado["valor"]))


## Venda em lote: tudo o que está guardado, de todas as culturas.
func _ao_pedir_venda_total() -> void:
	var id_op := _novo_id()
	var resultado := _fazenda.vender_tudo(_relogio, id_op)
	if not resultado["ok"]:
		_hud.mostrar_aviso(_texto_da_recusa(resultado))
		return
	_enviar(Operacoes.VENDER_TUDO, {}, id_op)
	_depois_da_venda(int(resultado["quantidade"]), int(resultado["valor"]))


func _ao_pedir_melhoria_do_deposito() -> void:
	var id_op := _novo_id()
	var resultado := _fazenda.melhorar_deposito(_relogio, id_op)
	if not resultado["ok"]:
		_hud.mostrar_aviso(_texto_da_recusa(resultado))
		return
	_enviar(Operacoes.MELHORAR_DEPOSITO, {}, id_op)
	_celeiro.definir_nivel(_fazenda.nivel_do_deposito)
	_celeiro.pular()
	_hud.mostrar_aviso(Textos.t("avisos.deposito_melhorado", [_fazenda.nivel_do_deposito, _fazenda.capacidade_do_deposito()]))
	_atualizar_interface()
	_salvar()


## O que a janela do depósito mostra sobre o nível e a próxima melhoria.
func _melhoria_do_deposito() -> Dictionary:
	var proxima := _fazenda.proxima_melhoria_do_deposito()
	return {
		"nivel": _fazenda.nivel_do_deposito,
		"nivel_maximo": _fazenda.nivel_maximo_do_deposito(),
		"proxima": proxima,
		"tem_moedas": not proxima.is_empty() and _fazenda.moedas >= int(proxima["moedas"]),
	}


func _depois_da_venda(quantidade: int, valor: int) -> void:
	Som.tocar("moedas")
	_cumprir_dica("vendeu")
	var de := _hud.deposito.ponto_central() if _hud.deposito.aberta() else _hud.ponto_do_alvo("deposito")
	_hud.voar(Estilo.icone("moeda"), de, "moedas", clampi(valor / 3, 3, 8))
	_hud.mostrar_aviso(Textos.t("avisos.vendeu", [quantidade, _moedas_por_extenso(valor)]))
	_atualizar_interface()
	_salvar()


func _total_colhido() -> int:
	return _fazenda.ocupacao_do_deposito()


## Uma linha por cultura para o seletor de sementes e o depósito.
func _resumo_das_culturas() -> Array:
	var lista: Array = []
	for id: String in _culturas:
		lista.append({
			"id": id,
			"nome": _nome_da_cultura(id),
			"sementes": maxi(0, _sementes_livres(id)),
			"custo": _fazenda.preco_da_semente(id),
			"liberada": _fazenda.nivel >= _fazenda.nivel_minimo(id) or _sementes_livres(id) > 0,
			"colhido": _fazenda.quantidade_colhida(id),
			"quantidade": _fazenda.quantidade_colhida(id),
			"preco": _fazenda.preco_de_venda(id),
			"foto": _foto_madura(id),
		})
	return lista


## O histórico de Farm, com uma frase pronta em cada transação.
func _historico_com_texto() -> Array:
	var lista: Array = []
	for transacao: Dictionary in _fazenda.historico:
		var item := transacao.duplicate()
		var quantidade := int(transacao.get("quantidade", 0))
		var cultura := String(transacao.get("cultura", ""))
		match String(transacao.get("tipo", "")):
			Farm.TIPO_COMPRA:
				item["texto"] = Textos.t("historico.compra", [quantidade, _nome_minusculo(cultura)])
			Farm.TIPO_PLANTIO:
				item["texto"] = Textos.t("historico.plantio", _nome_minusculo(cultura))
			Farm.TIPO_COLHEITA:
				item["texto"] = Textos.t("historico.colheita", [quantidade, _nome_minusculo(cultura), int(transacao.get("xp", 0))])
			Farm.TIPO_VENDA:
				item["texto"] = Textos.t("historico.venda", [quantidade, _nome_minusculo(cultura)]) if cultura != "" \
						else Textos.t("historico.venda_tudo", quantidade)
			Farm.TIPO_TILE:
				item["texto"] = Textos.t("historico.tile")
			Farm.TIPO_MELHORIA:
				item["texto"] = Textos.t("historico.melhoria", int(transacao.get("nivel", 0)))
			Farm.TIPO_EXPANSAO:
				if transacao.has("terreno"):
					item["texto"] = Textos.t("historico.expansao", _fazenda.nome_do_terreno(String(transacao.get("terreno", ""))).to_lower())
				else:
					item["texto"] = Textos.t("historico.casa")
			Farm.TIPO_OBJETO:
				item["texto"] = Textos.t("historico.objeto", _nome_do_objeto(String(transacao.get("objeto", ""))).to_lower())
			Farm.TIPO_OBRA:
				item["texto"] = Textos.t("historico.obra_iniciada", _nome_do_objeto(String(transacao.get("objeto", ""))).to_lower())
			Farm.TIPO_ENTREGA:
				var obra := _nome_do_objeto(String(transacao.get("objeto", ""))).to_lower()
				if bool(transacao.get("concluida", false)):
					item["texto"] = Textos.t("historico.obra_concluida", obra)
				elif bool(transacao.get("avancou", false)):
					item["texto"] = Textos.t("historico.etapa_concluida", obra)
				else:
					item["texto"] = Textos.t("historico.entrega_de_material", [quantidade, obra])
			Farm.TIPO_MATERIAL:
				item["texto"] = Textos.t("historico.compra_material", [quantidade, _nome_do_material(String(transacao.get("material", "")), quantidade).to_lower()])
			Farm.TIPO_FERRAMENTA:
				var ferramenta := _fazenda.dados_da_ferramenta(String(transacao.get("ferramenta", "")))
				item["texto"] = Textos.t("historico.ferramenta", String(ferramenta.get("nome", "")).to_lower())
			Farm.TIPO_MELHORIA_DO_ABRIGO:
				item["texto"] = Textos.t("historico.melhoria_do_abrigo", [_nome_do_objeto(String(transacao.get("objeto", ""))).to_lower(), int(transacao.get("nivel", 0))])
			Farm.TIPO_PRODUCAO:
				item["texto"] = Textos.t("historico.producao", [quantidade, _nome_do_objeto(String(transacao.get("objeto", ""))).to_lower()])
			Farm.TIPO_MISSAO:
				item["texto"] = Textos.t("historico.missao")
			Farm.TIPO_CONQUISTA:
				item["texto"] = Textos.t("historico.conquista")
			"meta_coletiva":
				item["texto"] = Textos.t("historico.meta")
			"recompensa", "diaria_do_assinante", "passe", "passe_premium", "missao_da_season", "roleta_de_gemas":
				item["texto"] = Textos.t("historico." + String(transacao.get("tipo", "")))
			_:
				item["texto"] = String(transacao.get("tipo", ""))
		lista.append(item)
	return lista


func _atualizar_interface() -> void:
	if _interface_em_espera:
		# Várias ordens de uma vez ("Colher tudo"): a interface é refeita uma
		# vez só, no fim.
		return
	# Os recursos no alto são sempre os do jogador, mesmo numa visita.
	var minha := _fazenda_do_jogador()
	_hud.atualizar_recursos({
		# O toque na terra já desconta a semente: o saldo no alto não conta
		# as moedas prometidas aos plantios da fila.
		"moedas": minha.moedas - (_moedas_comprometidas() if _visita.is_empty() else 0),
		"gemas": minha.gemas,
		"nivel": minha.nivel,
		"xp": minha.xp,
		"xp_para_subir": minha.xp_para_subir(),
		"deposito": minha.ocupacao_do_deposito(),
		"capacidade": minha.capacidade_do_deposito(),
	})
	var resumo := _resumo_das_culturas()
	_hud.atualizar_culturas(resumo, _cultura_escolhida)
	_hud.loja.atualizar_saldo(_moedas_livres(), _fazenda.gemas, _fazenda.nivel)
	_hud.deposito.definir_materiais(_materiais_por_extenso(minha.materiais))
	_hud.deposito.atualizar(resumo, _fazenda.capacidade_do_deposito(), _historico_com_texto(), _melhoria_do_deposito())
	_atualizar_obra()
	_hud.definir_ferramenta(NOMES_DAS_FERRAMENTAS[_ferramenta], _dica_da_ferramenta())
	_hud.definir_edicao(_texto_da_edicao(), not _na_mao.is_empty(), not _na_mao.is_empty() and _na_mao["de"] != SEM_CASA)
	_atualizar_loja()
	_atualizar_missoes()
	_hud.definir_recompensas(minha.recompensas_prontas(_relogio) if _visita.is_empty() else 0)
	_fazendeiro.velocidade = _velocidade_base * minha.fator_de_velocidade()
	_hud.definir_cancelar_visivel(_ocupado())
	_hud.definir_colher_tudo(_maduras_sem_ordem().size())
	if _hud.roleta.aberta():
		_hud.roleta.definir_historico(_historico_da_roleta(), _relogio)


## Prêmios de roleta no histórico da fazenda (o servidor manda com hora):
## roleta de Gemas e prêmio de anúncio da roleta.
func _historico_da_roleta() -> Array:
	var lista: Array = []
	for transacao: Dictionary in _fazenda_do_jogador().historico:
		var tipo := String(transacao.get("tipo", ""))
		if tipo != "roleta_de_gemas" and not (tipo == "recompensa" and String(transacao.get("origem", "")).contains("roleta")):
			continue
		var itens := {}
		for chave: String in ["moedas", "gemas", "xp", "sementes", "objetos"]:
			if transacao.has(chave):
				itens[chave] = transacao[chave]
		lista.append({"itens": itens, "em": float(transacao.get("em", 0.0))})
	return lista


func _animar_grade(alvo: float) -> void:
	if _tween_da_grade != null and _tween_da_grade.is_valid():
		_tween_da_grade.kill()
	_tween_da_grade = create_tween()
	_tween_da_grade.tween_method(_definir_opacidade_da_grade, _opacidade_da_grade, alvo, 0.2)


func _definir_opacidade_da_grade(valor: float) -> void:
	_opacidade_da_grade = valor
	_material_da_grade.set_shader_parameter("opacidade", valor)


# --- Foco, tile fantasma e marcadores ---

func _atualizar_foco(ponto_da_tela: Vector2) -> void:
	_unidade_em_foco = _casa_sob(ponto_da_tela)
	var no_chao := _ponto_no_chao(ponto_da_tela)
	_ponto_em_foco = Vector2(no_chao.x, no_chao.z)
	if _material_da_grade != null:
		_material_da_grade.set_shader_parameter("centro_foco", _ponto_em_foco)
	_tem_foco = _fazenda.unidade_na_area(_unidade_em_foco)
	_casa_em_foco = _alvo_da_ferramenta()
	var antes := _colheita_automatica
	_colheita_automatica = _alvo_da_colheita_automatica(ponto_da_tela)
	if String(_colheita_automatica.get("tipo", "")) in ["canteiro", "arar"]:
		# A plantação pronta (ou o canteiro a arar) vira o alvo.
		_casa_em_foco = _colheita_automatica["canto"]
	if antes.is_empty() != _colheita_automatica.is_empty():
		_aplicar_cursor()


## Colheita automática (Vitor, 2026-12-10): com qualquer ferramenta menos
## Mover e Excluir, a plantação madura ou a construção com produção pronta sob
## o ponteiro mostra o cursor de colher, e o toque colhe ou recolhe.
func _alvo_da_colheita_automatica(ponto_da_tela: Vector2) -> Dictionary:
	if not _visita.is_empty() or not _na_mao.is_empty() or _comprando_casa or _movendo_deposito:
		return {}
	if _ferramenta == Ferramenta.MOVER or _ferramenta == Ferramenta.EXCLUIR:
		return {}
	var canto_do_objeto := _objeto_sob(ponto_da_tela)
	if canto_do_objeto != SEM_CASA:
		if not _fazenda.em_obra(canto_do_objeto) and _fazenda.producao_pronta(canto_do_objeto, _relogio) > 0:
			return {"tipo": "objeto", "canto": canto_do_objeto}
		# Estábulo com cavalo pronto: o toque escova todos (2026-12-14).
		if _fazenda.animais_prontos(canto_do_objeto, _relogio) > 0:
			return {"tipo": "abrigo", "canto": canto_do_objeto}
		return {}
	if not _fazenda.unidade_na_area(_unidade_em_foco):
		return {}
	var canteiro := _fazenda.canteiro_em(_unidade_em_foco)
	if canteiro != Farm.SEM_CASA and _fazenda.estado_da_casa(canteiro) == Farm.Estado.PLANTADO \
			and _fazenda.esta_madura(canteiro, _relogio) and not _tem_ordem_na_casa(canteiro):
		return {"tipo": "canteiro", "canto": canteiro}
	# Sem ferramenta, o canteiro colhido mostra o ancinho e o clique ara
	# (Vitor, 2026-12-13).
	if _ferramenta == Ferramenta.NENHUMA and canteiro != Farm.SEM_CASA and _fazenda.precisa_arar(canteiro) \
			and not _tem_ordem_na_casa(canteiro):
		return {"tipo": "arar", "canto": canteiro}
	return {}


## O canteiro que a ferramenta mira: o que está sob o ponteiro ou, ao pôr
## terra ou escolher o destino do Mover, o lugar de um canteiro novo centrado
## no ponteiro.
func _alvo_da_ferramenta() -> Vector2i:
	var pondo := _ferramenta == Ferramenta.TERRA or (_ferramenta == Ferramenta.MOVER and _origem_do_movimento != SEM_CASA)
	# Com o Preparar ou o Arar sobre um canteiro colhido, o alvo é ele.
	if (_ferramenta == Ferramenta.TERRA or _ferramenta == Ferramenta.ARAR) and _visita.is_empty():
		var colhido := _fazenda.canteiro_em(_unidade_em_foco)
		if colhido != Farm.SEM_CASA and _fazenda.precisa_arar(colhido):
			return colhido
	if not pondo:
		var canteiro := _fazenda.canteiro_em(_unidade_em_foco)
		if canteiro != Farm.SEM_CASA:
			return canteiro
		if _ferramenta != Ferramenta.TERRA:
			return _unidade_em_foco
	var ignorar := _origem_do_movimento if _ferramenta == Ferramenta.MOVER else Farm.SEM_CASA
	return _canto_centrado(_fazenda.tamanho_do_canteiro, "canteiro", ignorar)


## Canto de algo com `tamanho` unidades centrado no ponteiro, no passo do tipo
## e, com o ímã, encostado na beira de um vizinho a menos de `ima_m` metros.
func _canto_centrado(tamanho: Vector2i, tipo: String, ignorar: Vector2i = Farm.SEM_CASA, ignorar_deposito: bool = false) -> Vector2i:
	var ideal := _ponto_em_foco / _lado - Vector2(tamanho) * 0.5
	var passo := _fazenda.passo_de(tipo)
	var canto := Grade.ao_passo(Vector2i(roundi(ideal.x), roundi(ideal.y)), passo)
	if _ima and not Input.is_key_pressed(KEY_SHIFT):
		canto = _puxar_pelo_ima(canto, ideal, tamanho, passo, ignorar, ignorar_deposito)
	return canto


## O ímã: compara o canto ideal (com fração) com as beiras dos canteiros,
## construções e do depósito perto dele, eixo por eixo.
func _puxar_pelo_ima(canto: Vector2i, ideal: Vector2, tamanho: Vector2i, passo: int, ignorar: Vector2i, ignorar_deposito: bool) -> Vector2i:
	var alcance := float(_fazenda.posicionamento().get("ima_m", 0.4)) / _lado
	var perto := Rect2i(canto - tamanho - Vector2i(2, 2), tamanho * 3 + Vector2i(4, 4))
	var melhor := Vector2(alcance + 0.001, alcance + 0.001)
	var puxado := canto
	for vizinho: Rect2i in _fazenda.retangulos_perto(perto, ignorar, ignorar_deposito):
		for x: int in [vizinho.position.x, vizinho.end.x, vizinho.position.x - tamanho.x, vizinho.end.x - tamanho.x]:
			if Grade.no_passo(Vector2i(x, 0), passo) and absf(ideal.x - x) < melhor.x:
				melhor.x = absf(ideal.x - x)
				puxado.x = x
		for y: int in [vizinho.position.y, vizinho.end.y, vizinho.position.y - tamanho.y, vizinho.end.y - tamanho.y]:
			if Grade.no_passo(Vector2i(0, y), passo) and absf(ideal.y - y) < melhor.y:
				melhor.y = absf(ideal.y - y)
				puxado.y = y
	return puxado


func _casa_sob(ponto_da_tela: Vector2) -> Vector2i:
	# Tocar no selo de pronto vale como tocar no tile dele.
	# Só os selos perto do ponto apontado são projetados na tela: com
	# centenas de canteiros prontos, projetar todos a cada movimento do
	# ponteiro pesava.
	var apontado := _ponto_no_chao(ponto_da_tela)
	var alcance := 6.0 + 0.05 * float(_suporte_da_camera.distancia())
	for casa: Vector2i in _selos.casas():
		var onde := _selos.posicao_de(casa)
		if absf(onde.x - apontado.x) > alcance or absf(onde.z - apontado.z) > alcance:
			continue
		if not _camera.is_position_behind(onde) and _camera.unproject_position(onde).distance_to(ponto_da_tela) < 30.0:
			return casa + _fazenda.tamanho_do_canteiro / 2
	var origem := _camera.project_ray_origin(ponto_da_tela)
	var direcao := _camera.project_ray_normal(ponto_da_tela)
	# O milho alto esconde parte da casa de trás. Se o raio passa por um pé já
	# crescido, o toque é nele, e não no chão que aparece atrás.
	var no_alto := _casa_no_plano(origem, direcao, 0.6)
	var canteiro_no_alto := _fazenda.canteiro_em(no_alto)
	if canteiro_no_alto != Farm.SEM_CASA and _fazenda.estado_da_casa(canteiro_no_alto) == Farm.Estado.PLANTADO:
		var cultura := _dados_da_cultura(_fazenda.cultura_da_casa(canteiro_no_alto))
		var duracao := float(cultura.get("tempo_crescimento_s", 15.0))
		# Só vale para planta alta: cenoura e alface não escondem a casa de trás.
		if _altura_madura(cultura) >= 0.9 \
				and CropGrowth.progresso(_fazenda.plantado_em(canteiro_no_alto), _relogio, duracao) >= 0.6:
			return no_alto
	return _casa_no_plano(origem, direcao, 0.0)


func _altura_madura(cultura: Dictionary) -> float:
	var fases: Array = cultura.get("fases", [])
	if fases.is_empty():
		return 0.0
	var ultima: Dictionary = fases[fases.size() - 1]
	return float(ultima.get("altura_final", 1.0)) * (1.0 - float(ultima.get("enterrar", 0.0)))


func _casa_no_plano(origem: Vector3, direcao: Vector3, altura: float) -> Vector2i:
	if absf(direcao.y) < 0.0001:
		return Vector2i(-1, -1)
	var ponto := origem + direcao * ((altura - origem.y) / direcao.y)
	return Vector2i(floori(ponto.x / _lado), floori(ponto.z / _lado))


## Ponto do chão embaixo de um ponto da tela.
func _ponto_no_chao(ponto_da_tela: Vector2) -> Vector3:
	var origem := _camera.project_ray_origin(ponto_da_tela)
	var direcao := _camera.project_ray_normal(ponto_da_tela)
	if direcao.y > -0.0001:
		return _fazendeiro.position
	return origem + direcao * (-origem.y / direcao.y)


## Passeio livre: o personagem vai até o ponto, sem ordem na fila.
func _andar_ate(ponto: Vector3) -> void:
	var destino := _prender_na_area(ponto)
	_marcador_do_destino.position = Vector3(destino.x, 0.035, destino.z)
	_marcador_do_destino.visible = true
	_fazendeiro.seguir(_caminho_ate(destino, _casa_do_ponto(destino)))


## A unidade da grade fina sob o ponto.
func _casa_do_ponto(ponto: Vector3) -> Vector2i:
	return Vector2i(floori(ponto.x / _lado), floori(ponto.z / _lado))


## Verdadeiro se o personagem não deve pisar na unidade: tem plantação nela.
func _casa_bloqueada(casa: Vector2i) -> bool:
	var canteiro := _fazenda.canteiro_em(casa)
	return (canteiro != Farm.SEM_CASA and _fazenda.estado_da_casa(canteiro) == Farm.Estado.PLANTADO) \
			or _fazenda.casa_e_do_deposito(casa) or _fazenda.casa_tem_objeto(casa)


## Verdadeiro se o passeio pelo teclado não entra na casa: o celeiro e as
## construções. Plantação não segura o passo: pelas setas ele atravessa a roça.
func _casa_barra_o_passo(casa: Vector2i) -> bool:
	return _fazenda.casa_e_do_deposito(casa) or _fazenda.casa_tem_objeto(casa)


## Pontos por onde o personagem passa para chegar a `destino` sem pisar na
## plantação. `alvo` é a casa da ordem (ou a do destino, no passeio): ela e a
## casa onde ele está valem como livres. Sem caminho, vai em linha reta.
func _caminho_ate(destino: Vector3, alvo: Vector2i) -> Array[Vector3]:
	var partida := _casa_do_ponto(_fazendeiro.position)
	var chegada := _casa_do_ponto(_prender_na_area(destino))
	var limites := _limites_em_unidades().grow(2)
	var livre := func(casa: Vector2i) -> bool:
		return limites.has_point(casa) and _fazenda.unidade_na_area(casa) and not _casa_bloqueada(casa)
	var casas := Caminho.achar_na_regiao(partida, chegada, limites, livre, _arestas_com_cerca, true)
	if casas.is_empty():
		return [destino]
	var ultima: Vector2i = casas[casas.size() - 1]
	if ultima != chegada:
		# O destino está do outro lado de uma cerca. Perto dele, o personagem
		# para na beira e trabalha dali; longe (ele está cercado), passa por
		# cima da cerca: nunca fica preso.
		if Vector2(ultima - chegada).length() > 3.0:
			return [destino]
		destino = _centro_da_unidade(ultima)
	var pontos: Array[Vector3] = [_fazendeiro.position]
	for i in range(1, casas.size() - 1):
		pontos.append(_centro_da_unidade(casas[i]))
	pontos.append(destino)
	# O canteiro da ordem vale como livre: o personagem trabalha na borda dele.
	var do_alvo := _fazenda.retangulo_do_canteiro(alvo) if _fazenda.estado_da_casa(alvo) != Farm.Estado.LIVRE else Rect2i(alvo, Vector2i.ONE)
	var bloqueada := func(casa: Vector2i) -> bool:
		return casa != partida and not do_alvo.has_point(casa) and casa != chegada and _casa_bloqueada(casa)
	var curto := Caminho.encurtar(pontos, _lado, bloqueada, 0.3, _arestas_com_cerca)
	curto.remove_at(0)
	return curto


## O ponto permitido mais próximo: dentro dos terrenos do jogador, com a
## folga do passeio até a cerca.
func _prender_na_area(ponto: Vector3) -> Vector3:
	var folga := maxf(0.0, FOLGA_DA_CERCA - FOLGA_DO_PASSEIO)
	var melhor := ponto
	var menor := INF
	for id in _fazenda.terrenos_do_jogador():
		var casas := _fazenda.retangulo_do_terreno(id)
		var minimo := Vector2(casas.position) * _tamanho - Vector2(folga, folga)
		var maximo := Vector2(casas.end) * _tamanho + Vector2(folga, folga)
		var preso := Vector3(clampf(ponto.x, minimo.x, maximo.x), 0.0, clampf(ponto.z, minimo.y, maximo.y))
		var distancia := Vector2(preso.x - ponto.x, preso.z - ponto.z).length_squared()
		if distancia < menor:
			menor = distancia
			melhor = preso
	return melhor


# --- Terrenos vizinhos e expansão ---

## Id do terreno à venda que contém a casa, ou vazio.
func _terreno_a_venda_em(casa: Vector2i) -> String:
	if _fazenda.dentro_da_area(casa):
		return ""
	for id in _fazenda.terrenos_a_venda():
		if _fazenda.retangulo_do_terreno(id).has_point(casa):
			return id
	return ""


## Toque num terreno vizinho: mostra o custo e pergunta, ou diz o que falta.
func _pedir_compra_do_terreno(id: String) -> void:
	if _hud.tem_janela_aberta():
		return
	var custo := _fazenda.custo_do_terreno(id)
	var nome := _fazenda.nome_do_terreno(id)
	var consulta := _fazenda.pode_comprar_terreno(id, _relogio)
	if not consulta["ok"]:
		_hud.mostrar_aviso(Textos.t("avisos.terreno_consulta", [
			nome, _moedas_por_extenso(int(custo["moedas"])), int(custo["nivel"]),
			_texto_da_recusa(consulta, "expansao"),
		]))
		return
	var casas := _fazenda.retangulo_do_terreno(id)
	_ao_confirmar = _ao_responder_compra_do_terreno.bind(id)
	_hud.pedir_confirmacao(
		Textos.t("confirmacao.terreno_titulo", nome.to_lower()),
		Textos.t("confirmacao.terreno_texto", [_moedas_por_extenso(int(custo["moedas"])), casas.size.x, casas.size.y]),
		Textos.t("confirmacao.terreno_sim"),
		"placa",
		false
	)


func _ao_responder_compra_do_terreno(aceitou: bool, id: String) -> void:
	if aceitou:
		_comprar_terreno(id)


func _comprar_terreno(id: String) -> void:
	var id_op := _novo_id()
	var resultado := _fazenda.comprar_terreno(id, _relogio, id_op)
	if not resultado["ok"]:
		_hud.mostrar_aviso(_texto_da_recusa(resultado, "expansao"))
		return
	_enviar(Operacoes.COMPRAR_TERRENO, {"terreno": id}, id_op)
	Som.tocar("expansao")
	var casas := _fazenda.retangulo_do_terreno(id)
	# O terreno ganha cor aos poucos, a cerca muda de lugar e a câmera abre.
	var tween := create_tween()
	tween.tween_method(func(valor: float) -> void: _pintar_dono(casas, valor), 0.0, 1.0, 0.9) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for x in range(casas.position.x, casas.end.x):
		for y in range(casas.position.y, casas.end.y):
			if (x + y) % 2 == 0:
				_soltar_poeira(_centro_da_casa_do_terreno(Vector2i(x, y)))
	_atualizar_cerca()
	_atualizar_placas()
	_atualizar_cenario()
	_enquadrar_area()
	_cumprir_dica("expandiu")
	_hud.mostrar_aviso(Textos.t("avisos.terreno_comprado", _fazenda.nome_do_terreno(id).to_lower()))
	_atualizar_interface()
	_salvar()


## Uma placa "À venda" com o preço no meio de cada terreno que dá para comprar,
## e o contorno dele no chão.
func _atualizar_placas() -> void:
	for id: String in _placas:
		(_placas[id] as Node3D).queue_free()
	_placas.clear()
	if not _visita.is_empty():
		# Na fazenda de um amigo nada está à venda.
		return
	for id in _fazenda.terrenos_a_venda():
		var consulta := _fazenda.pode_comprar_terreno(id, _relogio)
		if not consulta["ok"] and consulta["motivo"] == Farm.RECUSA_TERRENO_DISTANTE:
			continue
		var custo := _fazenda.custo_do_terreno(id)
		# Terreno de um estágio que o nível ainda não libera: sem placa, para o
		# mapa não encher de placas que não dá para usar.
		if int(custo["nivel"]) > _fazenda.nivel + 1:
			continue
		var casas := _fazenda.retangulo_do_terreno(id)
		var centro := Vector3(
			(casas.position.x + casas.size.x * 0.5) * _tamanho, 0.0, (casas.position.y + casas.size.y * 0.5) * _tamanho
		)
		var raiz := Node3D.new()
		raiz.name = "Terreno_" + id
		raiz.position = centro
		add_child(raiz)

		var material := ShaderMaterial.new()
		material.shader = SHADER_MARCADOR
		material.set_shader_parameter("cor", Color(1.0, 1.0, 1.0, 0.55))
		material.set_shader_parameter("preenchimento", 0.06)
		material.set_shader_parameter("raio", 0.12)
		var plano := PlaneMesh.new()
		plano.size = Vector2(casas.size) * _tamanho - Vector2(0.5, 0.5)
		var contorno := MeshInstance3D.new()
		contorno.mesh = plano
		contorno.material_override = material
		contorno.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		contorno.position.y = 0.03
		contorno.layers = CameraRig.CAMADA_DA_INTERFACE
		raiz.add_child(contorno)

		var placa := Sprite3D.new()
		placa.texture = Estilo.icone("placa")
		placa.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		placa.shaded = false
		placa.pixel_size = 1.5 / 128.0
		placa.position.y = 0.75
		placa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		placa.layers = CameraRig.CAMADA_DA_INTERFACE
		raiz.add_child(placa)

		var texto := Label3D.new()
		texto.text = Textos.t("terreno.placa", [int(custo["moedas"]), int(custo["nivel"])])
		texto.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		texto.no_depth_test = true
		texto.font = Estilo.fonte_forte()
		texto.font_size = 36
		texto.outline_size = 12
		texto.modulate = Color("fff4e0")
		texto.outline_modulate = Color("4a2e1a")
		texto.pixel_size = 0.011
		texto.position.y = 2.55
		texto.layers = CameraRig.CAMADA_DA_INTERFACE
		raiz.add_child(texto)
		_placas[id] = raiz


## Leva a câmera para o meio da área do jogador, com ela inteira no quadro.
func _enquadrar_area() -> void:
	var casas := _fazenda.limites_da_area()
	var centro := Vector3(
		(casas.position.x + casas.size.x * 0.5) * _tamanho, 0.0, (casas.position.y + casas.size.y * 0.5) * _tamanho
	)
	_suporte_da_camera.configurar(centro, maxf(casas.size.x, casas.size.y) * _tamanho)


# --- Dicas da primeira sessão ---

func _cumprir_dica(nome: String) -> void:
	if _dicas.get(nome, false):
		return
	_dicas[nome] = true
	_salvar()


## O tutorial da primeira sessão (core/tutorial.gd): um passo por vez, do
## primeiro tile de terra até a primeira expansão, passando por vender,
## comprar, missões, construções e roleta. O balão aponta para o lugar do
## passo (no cenário ou num botão) e o painel no alto mostra quanto falta.
## Cada passo some de vez quando o jogador faz o que ele pede.
func _atualizar_dica() -> void:
	var passo := _passo_atual_do_tutorial()
	if passo != _passo_do_tutorial:
		var anterior := _passo_do_tutorial
		_passo_do_tutorial = passo
		if anterior != "?" and anterior != "" and passo == "" and not _dicas.get(Tutorial.PULADO, false):
			_concluir_tutorial()
		elif anterior != "?" and passo != "":
			Som.tocar("dica")
	if passo == "" or _demonstracao or not _visita.is_empty():
		_hud.esconder_dica()
		_hud.tutorial.esconder()
		return
	var progresso := Tutorial.progresso(_dicas, _tutorial_online())
	# No último passo, sem nível para o terreno, não há onde apontar: a frase
	# vai no painel.
	var placa := _placa_do_tutorial() if passo == "expandiu" else ""
	var falta_nivel := passo == "expandiu" and (placa == "" or _fazenda.nivel < int(_fazenda.custo_do_terreno(placa).get("nivel", 1)))
	_hud.tutorial.mostrar(progresso.x, progresso.y, _frase_da_expansao() if falta_nivel else "")
	if _hud.tem_janela_aberta() or _hud.em_edicao():
		_hud.esconder_dica()
		return
	var acima_do_personagem := _camera.unproject_position(_fazendeiro.global_position + Vector3.UP * 2.1)
	match passo:
		"terra":
			if not _fazenda.casas_com_terra().is_empty():
				# Já tem terra (save antigo ou tutorial recomeçado): o passo
				# está cumprido, nada de pedir Terra sem casa livre.
				_cumprir_dica("terra")
				_hud.esconder_dica()
			elif _ocupado():
				# Já pediu: o fazendeiro está indo. O balão sai da frente.
				_hud.esconder_dica()
			elif _ferramenta == Ferramenta.TERRA:
				_hud.mostrar_dica(Textos.t("dicas.toque_no_chao"), acima_do_personagem)
			else:
				_hud.mostrar_dica(Textos.t("dicas.escolha_a_terra"), _hud.ponto_do_botao("terra"))
		"plantou":
			var vazia := _primeira_casa(Farm.Estado.TERRA)
			if vazia == SEM_CASA or _ocupado():
				_hud.esconder_dica()
			elif _ferramenta != Ferramenta.PLANTAR:
				_hud.mostrar_dica(Textos.t("dicas.escolha_plantar"), _camera.unproject_position(_centro_da_casa(vazia) + Vector3.UP * 0.4))
			else:
				_hud.mostrar_dica(Textos.t("dicas.toque_para_plantar"), _camera.unproject_position(_centro_da_casa(vazia) + Vector3.UP * 0.4))
		"colheu":
			var maduras := _maduras_sem_ordem()
			if maduras.is_empty():
				_hud.esconder_dica()
			elif _ferramenta == Ferramenta.MOVER or _ferramenta == Ferramenta.EXCLUIR:
				_hud.mostrar_dica(Textos.t("dicas.escolha_colher"), _hud.ponto_do_botao("colher"))
			else:
				# Colheita automática: tocar na plantação pronta já colhe.
				var altura := _altura_madura(_dados_da_cultura(_fazenda.cultura_da_casa(maduras[0]))) + 1.25
				_hud.mostrar_dica(Textos.t("dicas.pronto_para_colher"), _camera.unproject_position(_centro_da_casa(maduras[0]) + Vector3.UP * altura))
		"vendeu":
			if _fazenda.ocupacao_do_deposito() > 0:
				_hud.mostrar_dica(Textos.t("dicas.venda_no_deposito"), _hud.ponto_do_botao("deposito"))
			else:
				_hud.esconder_dica()
		"comprou":
			_hud.mostrar_dica(Textos.t("dicas.compre_sementes"), _hud.ponto_do_botao("loja"))
		"missoes":
			_hud.mostrar_dica(Textos.t("dicas.veja_as_missoes"), _hud.ponto_do_botao("missoes"))
		"construcoes":
			_hud.mostrar_dica(Textos.t("dicas.conheca_as_construcoes"), _hud.ponto_do_botao("loja"))
		"roleta":
			_hud.mostrar_dica(Textos.t("dicas.gire_a_roleta"), _hud.ponto_do_botao("roleta"))
		"expandiu":
			if falta_nivel:
				_hud.esconder_dica()
			else:
				var no: Node3D = _placas[placa]
				_hud.mostrar_dica(_frase_da_expansao(), _camera.unproject_position(no.global_position + Vector3.UP * 1.6))
		_:
			_hud.esconder_dica()


func _passo_atual_do_tutorial() -> String:
	return Tutorial.passo_atual(_dicas, _tutorial_online())


## A roleta só entra no tutorial com o jogo online (é quando ela aparece).
func _tutorial_online() -> bool:
	return _hud != null and _hud.premium_visivel()


## O terreno vizinho mais barato que tem placa, para o último passo. Vazio se
## não há nenhum à venda.
func _placa_do_tutorial() -> String:
	var melhor := ""
	var menor := 0
	for id: String in _placas:
		var custo := int(_fazenda.custo_do_terreno(id).get("moedas", 0))
		if melhor == "" or custo < menor:
			melhor = id
			menor = custo
	return melhor


## Frase do último passo: o que falta para comprar o primeiro terreno.
func _frase_da_expansao() -> String:
	var placa := _placa_do_tutorial()
	if placa == "":
		return Textos.t("dicas.suba_de_nivel", _fazenda.nivel_do_estagio(mini(1, _fazenda.quantidade_de_estagios() - 1)))
	var custo := _fazenda.custo_do_terreno(placa)
	if _fazenda.nivel < int(custo.get("nivel", 1)):
		return Textos.t("dicas.suba_de_nivel", int(custo.get("nivel", 1)))
	var falta := int(custo.get("moedas", 0)) - _fazenda.moedas
	if falta > 0:
		return Textos.t("dicas.junte_moedas", _moedas_por_extenso(falta))
	return Textos.t("dicas.compre_o_terreno")


func _concluir_tutorial() -> void:
	_dicas[Tutorial.FIM] = true
	Som.tocar("recompensa")
	_hud.mostrar_aviso(Textos.t("tutorial.concluido"))
	_salvar()


func _pular_tutorial() -> void:
	if Tutorial.encerrado(_dicas):
		return
	_dicas[Tutorial.PULADO] = true
	_passo_do_tutorial = ""
	_hud.esconder_dica()
	_hud.tutorial.esconder()
	_hud.mostrar_aviso(Textos.t("tutorial.pulado"))
	_salvar()


func _rever_tutorial() -> void:
	_dicas = Tutorial.recomecar(_dicas)
	_passo_do_tutorial = "?"
	_hud.mostrar_aviso(Textos.t("tutorial.recomecado"))
	_salvar()


# --- Som e opções ---

func _montar_som(argumentos: PackedStringArray) -> void:
	var caminho := Som.CAMINHO_DAS_OPCOES
	if has_meta("argumentos_de_teste") or _demonstracao:
		caminho = "user://opcoes_de_teste.cfg"
	for argumento in argumentos:
		if argumento.begins_with("--opcoes="):
			caminho = argumento.trim_prefix("--opcoes=")
	_caminho_das_opcoes = caminho
	_som = Som.new(caminho)
	_som.name = "Som"
	add_child(_som)


func _abrir_opcoes() -> void:
	_escolher_ferramenta(Ferramenta.NENHUMA)
	_hud.loja.fechar()
	_hud.deposito.fechar()
	_hud.missoes.fechar()
	var opcoes := _som.opcoes.duplicate()
	opcoes[CHAVE_DAS_DICAS_DE_ACAO] = _hud.dicas_de_acao_ligadas()
	opcoes[CHAVE_DO_IMA] = _ima
	opcoes[Qualidade.CHAVE_DO_NIVEL] = _qualidade.escolha
	opcoes[Qualidade.CHAVE_DO_PAINEL] = _qualidade.painel_ligado
	_hud.opcoes.mostrar(opcoes, not Tutorial.encerrado(_dicas))
	_hud.opcoes.abrir()


func _ao_mudar_opcao(chave: String, valor: Variant) -> void:
	if chave == Qualidade.CHAVE_DO_NIVEL:
		_qualidade.escolher(int(valor))
		return
	if chave == Qualidade.CHAVE_DO_PAINEL:
		_qualidade.ligar_painel(bool(valor))
		return
	if chave == CHAVE_DO_IMA:
		_ima = bool(valor)
		var do_ima := ConfigFile.new()
		do_ima.load(_caminho_das_opcoes)
		do_ima.set_value(SECAO_DA_INTERFACE, CHAVE_DO_IMA, _ima)
		do_ima.save(_caminho_das_opcoes)
		return
	if chave == CHAVE_DAS_DICAS_DE_ACAO:
		_hud.definir_dicas_de_acao(bool(valor))
		var arquivo := ConfigFile.new()
		arquivo.load(_caminho_das_opcoes)
		arquivo.set_value(SECAO_DA_INTERFACE, CHAVE_DAS_DICAS_DE_ACAO, bool(valor))
		arquivo.save(_caminho_das_opcoes)
		return
	_som.definir(chave, valor)


## Lê do aparelho se as dicas de ação (snackbar da ferramenta) estão ligadas.
func _carregar_opcoes_da_interface() -> void:
	var arquivo := ConfigFile.new()
	var ligadas := true
	var viu_o_beta := false
	if arquivo.load(_caminho_das_opcoes) == OK:
		ligadas = bool(arquivo.get_value(SECAO_DA_INTERFACE, CHAVE_DAS_DICAS_DE_ACAO, true))
		_ima = bool(arquivo.get_value(SECAO_DA_INTERFACE, CHAVE_DO_IMA, true))
		viu_o_beta = bool(arquivo.get_value(SECAO_DA_INTERFACE, CHAVE_DO_AVISO_BETA, false))
	_hud.definir_dicas_de_acao(ligadas)
	var moldura := String(arquivo.get_value(SECAO_DA_INTERFACE, CHAVE_DA_MOLDURA, "iniciante"))
	if moldura in _molduras_do_jogador():
		_hud.usar_moldura(moldura)
	# Os testes de cena não veem o aviso, a não ser que peçam.
	var pode := not (_demonstracao or has_meta("servidor_de_teste") or has_meta("argumentos_de_teste"))
	_aviso_beta_pendente = not viu_o_beta and (pode or bool(get_meta("com_aviso_beta", false)))


## O jogador leu o aviso de versão beta: não mostra de novo neste aparelho.
func _ao_entender_o_beta() -> void:
	var arquivo := ConfigFile.new()
	arquivo.load(_caminho_das_opcoes)
	arquivo.set_value(SECAO_DA_INTERFACE, CHAVE_DO_AVISO_BETA, true)
	arquivo.save(_caminho_das_opcoes)


## Mostra o aviso de versão beta quando nada mais cobre o jogo (depois do
## aviso de convidado, por exemplo).
func _talvez_mostrar_aviso_beta() -> void:
	if not _aviso_beta_pendente or _hud == null or _hud.tem_janela_aberta() or _hud.em_modo_foto():
		return
	_aviso_beta_pendente = false
	_escolher_ferramenta(Ferramenta.NENHUMA)
	_hud.aviso_beta.abrir()


## Cada batida da enxada: o som e um pouco de terra espirrando na casa.
func _ao_golpear_a_terra() -> void:
	if _fase != Fase.TRABALHANDO or _ordem.is_empty() or String(_ordem.get("tipo", "")) != ACAO_TERRA:
		return
	Som.tocar("enxada")
	var casa: Vector2i = _ordem["casa"]
	_soltar_poeira(_centro_da_casa(casa), 8)


## Primeira casa com tile no estado pedido, na ordem de leitura. SEM_CASA se
## não tem.
func _primeira_casa(estado: Farm.Estado) -> Vector2i:
	var melhor := SEM_CASA
	for casa in _fazenda.casas_com_terra():
		if _fazenda.estado_da_casa(casa) != estado or _tem_ordem_na_casa(casa):
			continue
		if melhor == SEM_CASA or casa.y < melhor.y or (casa.y == melhor.y and casa.x < melhor.x):
			melhor = casa
	return melhor


## Põe um selo com a foto da cultura acima de cada tile maduro e tira dos que
## não estão mais maduros (colhidos, excluídos, movidos) ou já têm colheita na fila.
func _atualizar_selos() -> void:
	var com_ordem := _canteiros_com_ordem()
	for casa: Vector2i in _selos.casas():
		if not _fazenda.esta_madura(casa, _relogio) or com_ordem.has(casa):
			_selos.tirar(casa)
			continue
		# A foto da cultura pode chegar depois do selo: troca a estrela pela foto.
		var id := _selos.cultura_de(casa)
		_selos.definir_foto(id, _foto_madura(id))
	if not _visita.is_empty():
		# Na fazenda de um amigo não há o que colher: nada de selo.
		return
	for casa in _fazenda.casas_com_terra():
		if _selos.tem(casa) or com_ordem.has(casa) or not _fazenda.esta_madura(casa, _relogio):
			continue
		var id := _fazenda.cultura_da_casa(casa)
		var altura := _altura_madura(_dados_da_cultura(id)) + 0.55
		_selos.por(casa, id, _foto_madura(id), _centro_da_casa(casa) + Vector3(0.0, altura, 0.0))


func _atualizar_fantasma() -> void:
	var mostrar := _tem_foco and not _hud.tem_janela_aberta()
	var cor := COR_FOCO
	var preenchimento := 0.10
	if mostrar:
		var tem_tile := _fazenda.estado_da_casa(_casa_em_foco) != Farm.Estado.LIVRE
		# Com a colheita automática, o destaque é o da ferramenta Colher.
		var tipo_automatico := String(_colheita_automatica.get("tipo", ""))
		var ferramenta_do_destaque := _ferramenta
		if tipo_automatico == "canteiro":
			ferramenta_do_destaque = Ferramenta.COLHER
		elif tipo_automatico == "arar":
			ferramenta_do_destaque = Ferramenta.ARAR
		match ferramenta_do_destaque:
			Ferramenta.ARAR:
				# Arar: verde no canteiro colhido, vermelho no resto do canteiro.
				cor = COR_VALIDO if _recusa_ao_pedir(ACAO_ARAR, _casa_em_foco) == "" else COR_INVALIDO
				preenchimento = 0.30
				mostrar = tem_tile
			Ferramenta.TERRA:
				# Tile fantasma: verde onde cabe, vermelho onde não cabe. Sobre um
				# canteiro colhido, verde: o toque ara de novo.
				var acao_da_terra := ACAO_ARAR if _fazenda.precisa_arar(_casa_em_foco) else ACAO_TERRA
				cor = COR_VALIDO if _recusa_ao_pedir(acao_da_terra, _casa_em_foco) == "" else COR_INVALIDO
				preenchimento = 0.38
			Ferramenta.PLANTAR:
				cor = COR_VALIDO if _recusa_ao_pedir(ACAO_PLANTAR, _casa_em_foco) == "" else COR_INVALIDO
				preenchimento = 0.30
				mostrar = tem_tile
			Ferramenta.COLHER:
				cor = COR_VALIDO if _recusa_ao_pedir(ACAO_COLHER, _casa_em_foco) == "" else COR_INVALIDO
				preenchimento = 0.30
				mostrar = _fazenda.estado_da_casa(_casa_em_foco) == Farm.Estado.PLANTADO
			Ferramenta.MOVER:
				if _movendo_deposito:
					pass
				elif _origem_do_movimento == SEM_CASA:
					cor = COR_ORIGEM
					preenchimento = 0.30
					mostrar = tem_tile
				else:
					var cabe := _recusa_ao_pedir(ACAO_MOVER, _origem_do_movimento, _casa_em_foco) == ""
					cor = COR_VALIDO if cabe else COR_INVALIDO
					preenchimento = 0.38
					mostrar = _casa_em_foco != _origem_do_movimento
			Ferramenta.EXCLUIR:
				cor = COR_INVALIDO
				preenchimento = 0.34
				mostrar = tem_tile
			_:
				# Com Andar o toque só leva o fazendeiro: nada a destacar.
				mostrar = false

	_fantasma.scale = Vector3.ONE
	if _movendo_deposito and _tem_foco and not _hud.tem_janela_aberta():
		# Fantasma do tamanho do celeiro, no lugar para onde ele iria.
		var canto := _canto_do_deposito()
		var lugar := _unidades_em_metros(Rect2i(canto, _fazenda.retangulo_do_deposito().size))
		_fantasma.visible = true
		_fantasma.scale = Vector3(lugar.size.x / _tamanho, 1.0, lugar.size.y / _tamanho)
		_fantasma.position = Vector3(lugar.get_center().x, 0.04, lugar.get_center().y)
		_material_do_fantasma.set_shader_parameter("cor", COR_VALIDO if _recusa_ao_mover_o_deposito(canto) == "" else COR_INVALIDO)
		_material_do_fantasma.set_shader_parameter("preenchimento", 0.38)
		mostrar = false
	elif not _na_mao.is_empty() and bool(_na_mao.get("cerca", false)) and not _hud.tem_janela_aberta():
		# Cerca na mão: uma faixa fina na linha da grade, verde ou vermelha,
		# e a prévia da peça já encaixada no que existe.
		var chave := _cerca_no_foco()
		var comprimento := float(_fazenda.regras_da_cerca(String(_na_mao["tipo"]))["comprimento"]) * _lado
		var meio := _centro_da_cerca(chave, String(_na_mao["tipo"]))
		var largura := 0.22
		_fantasma.visible = true
		_fantasma.scale = Vector3(comprimento / _tamanho, 1.0, largura / _tamanho) if chave.z == 0 else Vector3(largura / _tamanho, 1.0, comprimento / _tamanho)
		_fantasma.position = Vector3(meio.x, 0.04, meio.z)
		_material_do_fantasma.set_shader_parameter("cor", COR_VALIDO if _recusa_ao_por_cerca(chave) == "" else COR_INVALIDO)
		_material_do_fantasma.set_shader_parameter("preenchimento", 0.5)
		_atualizar_previa_da_cerca(chave)
		mostrar = false
	elif not _na_mao.is_empty() and not _hud.tem_janela_aberta():
		# Fantasma do tamanho do item na mão, com a prévia dele em cima.
		var tamanho_do_item := _fazenda.tamanho_do_objeto(String(_na_mao["tipo"]), int(_na_mao["rot"]))
		var canto_do_item := _canto_que_cabe(tamanho_do_item, String(_na_mao["tipo"]))
		var lugar_do_item := _unidades_em_metros(Rect2i(canto_do_item, tamanho_do_item))
		_fantasma.visible = true
		_fantasma.scale = Vector3(lugar_do_item.size.x / _tamanho, 1.0, lugar_do_item.size.y / _tamanho)
		_fantasma.position = Vector3(lugar_do_item.get_center().x, 0.04, lugar_do_item.get_center().y)
		_material_do_fantasma.set_shader_parameter("cor", COR_VALIDO if _tem_foco and _recusa_ao_por_objeto(canto_do_item) == "" else COR_INVALIDO)
		_material_do_fantasma.set_shader_parameter("preenchimento", 0.38)
		if _previa != null:
			_previa.position = Vector3(lugar_do_item.get_center().x, 0.0, lugar_do_item.get_center().y)
		mostrar = false
	elif _comprando_casa and not _hud.tem_janela_aberta():
		var casa_do_terreno := _fazenda.casa_da_unidade(_unidade_em_foco)
		var centro_da_casa := _centro_da_casa_do_terreno(casa_do_terreno)
		_fantasma.visible = not _fazenda.dentro_da_area(casa_do_terreno)
		_fantasma.position = Vector3(centro_da_casa.x, 0.04, centro_da_casa.z)
		_material_do_fantasma.set_shader_parameter("cor", COR_VALIDO if _fazenda.pode_comprar_casa(casa_do_terreno)["ok"] else COR_INVALIDO)
		_material_do_fantasma.set_shader_parameter("preenchimento", 0.38)
		mostrar = false
	else:
		_fantasma.visible = mostrar
	if mostrar:
		# Casa em foco da ferramenta: a cor é a dela (verde onde dá, vermelho
		# onde não dá). O fantasma do item e o do celeiro já pintaram a sua
		# acima e não podem ser repintados aqui.
		var centro := _centro_da_casa(_casa_em_foco)
		_fantasma.position = Vector3(centro.x, 0.04, centro.z)
		_material_do_fantasma.set_shader_parameter("cor", cor)
		_material_do_fantasma.set_shader_parameter("preenchimento", preenchimento)
	# No modo foto não aparece nada do jogo: nem a casa em foco, nem o item na mão.
	var foto := _hud.em_modo_foto()
	if foto:
		_fantasma.visible = false
	if _previa != null:
		_previa.visible = not foto
	if _previa_da_cerca != null:
		_previa_da_cerca.visible = not foto

	_marcador_da_origem.visible = _origem_do_movimento != SEM_CASA
	if _marcador_da_origem.visible:
		var origem := _centro_da_casa(_origem_do_movimento)
		_marcador_da_origem.position = Vector3(origem.x, 0.045, origem.z)


func _criar_marcador(casa: Vector2i) -> Node3D:
	var material := ShaderMaterial.new()
	material.shader = SHADER_MARCADOR
	material.set_shader_parameter("cor", COR_FILA)
	material.set_shader_parameter("preenchimento", 0.14)
	var marcador := _criar_quadrado(material)
	var centro := _centro_da_casa(casa)
	marcador.position = Vector3(centro.x, 0.03, centro.z)
	_raiz_dos_marcadores.add_child(marcador)
	return marcador


func _soltar_marcadores(ordem: Dictionary) -> void:
	for chave: String in ["marcador", "marcador_do_destino"]:
		var marcador: Node3D = ordem.get(chave)
		if marcador != null and is_instance_valid(marcador):
			marcador.queue_free()


func _criar_quadrado(material: Material, lado: float = 0.0) -> MeshInstance3D:
	var plano := PlaneMesh.new()
	plano.size = Vector2.ONE * (lado if lado > 0.0 else _tamanho * 0.94)
	var quadrado := MeshInstance3D.new()
	quadrado.mesh = plano
	quadrado.material_override = material
	quadrado.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return quadrado


func _posicionar_indicador() -> void:
	if not _indicador.visible:
		return
	var cabeca := _fazendeiro.global_position + Vector3.UP * Farmer.ALTURA_DA_CABECA
	_indicador.position = _camera.unproject_position(cabeca) - Vector2(0.0, 82.0)


# --- Mundo ---

## Centro do canteiro com o canto em `casa` (unidades).
func _centro_da_casa(casa: Vector2i) -> Vector3:
	var centro := _unidades_em_metros(_fazenda.retangulo_do_canteiro(casa)).get_center()
	return Vector3(centro.x, 0.0, centro.y)


## Centro de uma casa do território (casas de 2 m).
func _centro_da_casa_do_terreno(casa: Vector2i) -> Vector3:
	return Vector3((casa.x + 0.5) * _tamanho, 0.0, (casa.y + 0.5) * _tamanho)


func _centro_da_unidade(unidade: Vector2i) -> Vector3:
	return Vector3((unidade.x + 0.5) * _lado, 0.0, (unidade.y + 0.5) * _lado)


## Retângulo de casas em metros (x e z).
func _em_metros(casas: Rect2i) -> Rect2:
	return Rect2(Vector2(casas.position) * _tamanho, Vector2(casas.size) * _tamanho)


## Retângulo de unidades (canteiro, construção, depósito) em metros.
func _unidades_em_metros(unidades: Rect2i) -> Rect2:
	return Rect2(Vector2(unidades.position) * _lado, Vector2(unidades.size) * _lado)


## A área do jogador em unidades (o retângulo que cobre os terrenos).
func _limites_em_unidades() -> Rect2i:
	var casas := _fazenda.limites_da_area()
	return Rect2i(casas.position * _upc, casas.size * _upc)


## Ponto na borda do tile onde o personagem para para trabalhar. Prefere um lado
## que não pise em plantação, dentro da área, do lado da câmera e perto.
func _ponto_de_trabalho(casa: Vector2i) -> Vector3:
	var centro := _centro_da_casa(casa)
	var melhor := centro
	var menor_custo := INF
	var lado_da_camera := _suporte_da_camera.lado_da_camera()
	var tamanho := _fazenda.tamanho_do_canteiro
	for lado: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
		# A unidade logo do lado de fora do meio daquela borda.
		var vizinha := casa + tamanho / 2 + Vector2i(lado.x * (tamanho.x / 2 + (1 if lado.x < 0 else 0)), lado.y * (tamanho.y / 2 + (1 if lado.y < 0 else 0)))
		var ponto := centro + Vector3(lado.x, 0.0, lado.y) * (tamanho.x * _lado * 0.5 + FOLGA_DE_TRABALHO)
		var custo := ponto.distance_to(_fazendeiro.position)
		if not _fazenda.unidade_na_area(vizinha):
			custo += 60.0
		elif _casa_bloqueada(vizinha):
			custo += 100.0
		if Vector3(lado.x, 0.0, lado.y).dot(lado_da_camera) < -0.01:
			# Do lado de trás ele ficaria escondido pelo milho.
			custo += 1.5
		if custo < menor_custo:
			menor_custo = custo
			melhor = ponto
	return melhor


## Plantas da casa para a cultura pedida. Se a casa tinha outra cultura, as
## plantas antigas saem e entram as novas, no arranjo da cultura nova.
## Sem cultura, devolve as que existem.
func _plantas_da_casa(casa: Vector2i, id: String = "") -> Array:
	_acordar_plantas(casa)
	if _plantas.has(casa) and (id == "" or _cultura_das_plantas.get(casa, "") == id):
		return _plantas[casa]
	if _plantas.has(casa):
		for antiga: CropPlant in _plantas[casa]:
			antiga.queue_free()
		_plantas.erase(casa)
		_cultura_das_plantas.erase(casa)
	if id == "":
		return []
	var cultura := _dados_da_cultura(id)
	var por_lado := maxi(1, int(cultura.get("plantas_por_lado", PLANTAS_POR_LADO)))
	var tremor := 0.05 * 3.0 / float(por_lado)
	var lista: Array = []
	var gerador := RandomNumberGenerator.new()
	gerador.seed = hash(casa)
	for linha in por_lado:
		for coluna in por_lado:
			var planta := CropPlant.new()
			planta.name = "%s_%d_%d_%d_%d" % [id.capitalize(), casa.x, casa.y, linha, coluna]
			planta.position = Vector3(
				casa.x * _lado + (coluna + 0.5) / float(por_lado) * _tamanho
						+ gerador.randf_range(-tremor, tremor),
				0.0,
				casa.y * _lado + (linha + 0.5) / float(por_lado) * _tamanho
			)
			planta.rotation.y = gerador.randf_range(0.0, TAU)
			planta.campo = _campo
			planta.configurar(cultura)
			_raiz_das_plantas.add_child(planta)
			lista.append(planta)
	_plantas[casa] = lista
	_cultura_das_plantas[casa] = id
	return lista


## As mudas aparecem em onda, todas com o mesmo instante de plantio da
## regra. O instante pode estar no passado: é o caso do tile que foi movido.
func _mostrar_plantio(casa: Vector2i, plantado_em: float) -> void:
	var lista := _plantas_da_casa(casa, _fazenda.cultura_da_casa(casa))
	for i in lista.size():
		var planta: CropPlant = lista[i]
		planta.limpar()
		get_tree().create_timer(float(i) * 0.05).timeout.connect(planta.plantar.bind(plantado_em))


## Tira as plantas da casa na hora, sem colheita.
func _limpar_plantas(casa: Vector2i) -> void:
	if not _plantas.has(casa):
		return
	_acordar_plantas(casa)
	for planta: CropPlant in _plantas[casa]:
		planta.limpar()


func _mostrar_colheita(casa: Vector2i) -> void:
	var lista := _plantas_da_casa(casa)
	for i in lista.size():
		get_tree().create_timer(float(i) * 0.04).timeout.connect(_colher_planta.bind(lista[i]))


func _colher_planta(planta: CropPlant) -> void:
	if not planta.colher():
		# O canteiro podia estar dormindo quando amadureceu: a planta acerta
		# o relógio antes de desistir da animação.
		planta.atualizar(_relogio, 0.0)
		if not planta.colher():
			planta.limpar()


## A terra aparece ou some aos poucos, em vez de trocar de uma vez.
func _animar_terra(casa: Vector2i, entrando: bool) -> void:
	var de := 0.0 if entrando else 1.0
	var tween := create_tween()
	tween.tween_method(func(valor: float) -> void: _pintar_casa(casa, valor), de, 1.0 - de, 0.35) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Pinta a terra do canteiro com o canto em `casa` (unidades) no canal R da
## máscara, e no canal B a fase do sulco dele: as linhas de plantio seguem as
## plantas do canteiro, mesmo fora da grade de casas. `enviar` falso deixa
## para mandar a textura depois, quando são muitos canteiros de uma vez.
func _pintar_casa(casa: Vector2i, valor: float, enviar: bool = true) -> void:
	var retangulo := _fazenda.retangulo_do_canteiro(casa)
	var base := (retangulo.position - _canto_da_mascara * _upc) * TEXELS_POR_UNIDADE
	var fase := fposmod(casa.y * _lado / (_tamanho / float(PLANTAS_POR_LADO)), 1.0)
	var seco := 1.0 if _fazenda.precisa_arar(casa) else 0.0
	var numero := _numero_do_canteiro(casa) if valor > 0.0 else Color(0.0, 0.0, 0.0)
	for dx in retangulo.size.x * TEXELS_POR_UNIDADE:
		for dy in retangulo.size.y * TEXELS_POR_UNIDADE:
			var cor := _imagem_do_solo.get_pixel(base.x + dx, base.y + dy)
			cor.r = valor
			if valor > 0.0:
				cor.b = fase
				cor.a = seco
			_imagem_do_solo.set_pixel(base.x + dx, base.y + dy, cor)
			_imagem_dos_canteiros.set_pixel(base.x + dx, base.y + dy, numero)
	if enviar:
		_enviar_solo()


## Número do canteiro na textura de canteiros, tirado do canto (16 bits,
## nunca 0). Dois vizinhos só repetiriam o número com 1 chance em 65 mil, e
## aí a linha de grama entre eles não apareceria.
func _numero_do_canteiro(casa: Vector2i) -> Color:
	var numero := posmod(hash(casa), 65535) + 1
	return Color8(numero >> 8, numero & 255, 0)


## Manda para a placa de vídeo a máscara do solo e a textura de canteiros.
func _enviar_solo() -> void:
	_textura_do_solo.update(_imagem_do_solo)
	_textura_dos_canteiros.update(_imagem_dos_canteiros)


## O canteiro colhido passa a barro claro (precisa arar) ou volta a terra
## arada, aos poucos. Canal A da máscara.
func _animar_sem_arar(casa: Vector2i, secando: bool, duracao: float = 0.5) -> void:
	var de := 0.0 if secando else 1.0
	var tween := create_tween()
	tween.tween_method(func(valor: float) -> void: _pintar_sem_arar(casa, valor), de, 1.0 - de, duracao) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _pintar_sem_arar(casa: Vector2i, valor: float, enviar: bool = true) -> void:
	var retangulo := _fazenda.retangulo_do_canteiro(casa)
	var base := (retangulo.position - _canto_da_mascara * _upc) * TEXELS_POR_UNIDADE
	for dx in retangulo.size.x * TEXELS_POR_UNIDADE:
		for dy in retangulo.size.y * TEXELS_POR_UNIDADE:
			var cor := _imagem_do_solo.get_pixel(base.x + dx, base.y + dy)
			cor.a = valor
			_imagem_do_solo.set_pixel(base.x + dx, base.y + dy, cor)
	if enviar:
		_enviar_solo()


## Pinta o terreno como do jogador no canal G da máscara (de 0 a 1).
func _pintar_dono(casas: Rect2i, valor: float, enviar: bool = true) -> void:
	var base := (casas.position - _canto_da_mascara) * _upc * TEXELS_POR_UNIDADE
	for dx in casas.size.x * _upc * TEXELS_POR_UNIDADE:
		for dy in casas.size.y * _upc * TEXELS_POR_UNIDADE:
			var cor := _imagem_do_solo.get_pixel(base.x + dx, base.y + dy)
			cor.g = valor
			_imagem_do_solo.set_pixel(base.x + dx, base.y + dy, cor)
	if enviar:
		_enviar_solo()


func _soltar_poeira(posicao: Vector3, quantidade: int = 22) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	var malha := QuadMesh.new()
	malha.size = Vector2(0.14, 0.14)
	malha.material = material
	var curva := Curve.new()
	curva.add_point(Vector2(0.0, 1.0))
	curva.add_point(Vector2(1.0, 0.0))

	var poeira := CPUParticles3D.new()
	poeira.emitting = false
	poeira.one_shot = true
	poeira.amount = quantidade
	poeira.lifetime = 0.7
	poeira.explosiveness = 0.9
	poeira.mesh = malha
	poeira.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	poeira.emission_box_extents = Vector3(_tamanho * 0.4, 0.02, _tamanho * 0.4)
	poeira.direction = Vector3.UP
	poeira.spread = 40.0
	poeira.initial_velocity_min = 1.2
	poeira.initial_velocity_max = 2.4
	poeira.gravity = Vector3(0.0, -6.0, 0.0)
	poeira.scale_amount_min = 0.6
	poeira.scale_amount_max = 1.4
	poeira.scale_amount_curve = curva
	poeira.color = Color(0.62, 0.42, 0.27)
	poeira.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	poeira.position = posicao + Vector3.UP * 0.05
	add_child(poeira)
	poeira.emitting = true
	get_tree().create_timer(2.0).timeout.connect(poeira.queue_free)


# --- Montagem da cena ---

func _carregar_json(caminho: String) -> Dictionary:
	var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	if typeof(dados) != TYPE_DICTIONARY:
		push_error("Não consegui ler %s" % caminho)
		return {}
	return dados


func _montar_ambiente() -> void:
	var ambiente := Environment.new()
	ambiente.background_mode = Environment.BG_COLOR
	ambiente.background_color = Color(0.99, 0.86, 0.66)
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.ambient_light_color = Color(0.62, 0.68, 0.92)
	ambiente.ambient_light_energy = 0.5
	ambiente.tonemap_mode = Environment.TONE_MAPPER_FILMIC

	var mundo := WorldEnvironment.new()
	mundo.name = "Ambiente"
	mundo.environment = ambiente
	add_child(mundo)

	var sol := DirectionalLight3D.new()
	sol.name = "Sol"
	sol.light_color = Color(1.0, 0.92, 0.78)
	sol.light_energy = 1.15
	sol.shadow_enabled = true
	sol.shadow_bias = 0.06
	sol.shadow_normal_bias = 1.2
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sol.directional_shadow_max_distance = 60.0
	sol.rotation_degrees = Vector3(-42.0, -55.0, 0.0)
	add_child(sol)
	_sol = sol


## A qualidade gráfica (resolução do 3D, suavização e sombra) se ajusta ao
## aparelho. Nos testes de cena e na demonstração fica fixa no nível alto,
## para as fotos saírem sempre iguais; `--qualidade=baixa` (media, alta)
## força um nível.
func _montar_qualidade(argumentos: PackedStringArray) -> void:
	var forcar := ""
	if has_meta("argumentos_de_teste") or _demonstracao:
		forcar = "alta"
	for argumento in argumentos:
		if argumento.begins_with("--qualidade="):
			forcar = argumento.trim_prefix("--qualidade=")
	_qualidade = Qualidade.new(_caminho_das_opcoes, forcar)
	_qualidade.name = "Qualidade"
	add_child(_qualidade)


## Chão único. A máscara cobre o mapa inteiro (os terrenos do jogador e os que
## estão à venda), com uma margem. Começa sem terra: cada tile colocado pinta a
## sua casa. Os terrenos do jogador já vêm marcados como dele.
func _montar_chao() -> void:
	var mapa := _fazenda.limites_do_mapa()
	_canto_da_mascara = mapa.position - Vector2i(MARGEM_DA_MASCARA, MARGEM_DA_MASCARA)
	var casas_na_mascara := mapa.size + Vector2i(MARGEM_DA_MASCARA, MARGEM_DA_MASCARA) * 2

	_imagem_do_solo = Image.create_empty(
		casas_na_mascara.x * _upc * TEXELS_POR_UNIDADE,
		casas_na_mascara.y * _upc * TEXELS_POR_UNIDADE,
		false,
		Image.FORMAT_RGBA8
	)
	_imagem_do_solo.fill(Color(0.0, 0.0, 0.0, 0.0))
	for id in _fazenda.terrenos_do_jogador():
		_pintar_dono_sem_textura(_fazenda.retangulo_do_terreno(id))
	_textura_do_solo = ImageTexture.create_from_image(_imagem_do_solo)
	_imagem_dos_canteiros = Image.create_empty(_imagem_do_solo.get_width(), _imagem_do_solo.get_height(), false, Image.FORMAT_RG8)
	_textura_dos_canteiros = ImageTexture.create_from_image(_imagem_dos_canteiros)

	_material_do_chao = ShaderMaterial.new()
	_material_do_chao.set_shader_parameter("textura_de_ruido", TEXTURA_DE_RUIDO)
	_aplicar_qualidade_ao_chao()
	_qualidade.mudou.connect(_aplicar_qualidade_ao_chao)
	_material_do_chao.set_shader_parameter("mascara_solo", _textura_do_solo)
	_material_do_chao.set_shader_parameter("canteiros", _textura_dos_canteiros)
	_material_do_chao.set_shader_parameter("metros_por_texel", _lado / float(TEXELS_POR_UNIDADE))
	_material_do_chao.set_shader_parameter("origem_grade", Vector2(_canto_da_mascara) * _tamanho)
	_material_do_chao.set_shader_parameter("tamanho_grade", Vector2(casas_na_mascara) * _tamanho)
	var passo := _tamanho / float(PLANTAS_POR_LADO)
	_material_do_chao.set_shader_parameter("passo_sulco", passo)
	_material_do_chao.set_shader_parameter("deslocamento_sulco", passo * 0.5)

	var plano := PlaneMesh.new()
	# Grande o bastante para a câmera bem afastada não ver a borda do chão.
	plano.size = Vector2(4000.0, 4000.0)

	var chao := MeshInstance3D.new()
	chao.name = "Chao"
	chao.mesh = plano
	chao.material_override = _material_do_chao
	chao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var centro := _em_metros(mapa).get_center()
	chao.position = Vector3(centro.x, 0.0, centro.y)
	add_child(chao)


## No nível alto o chão calcula o ruído em cada pixel; nos outros, lê de uma
## textura, que é bem mais barato para a placa de vídeo.
func _aplicar_qualidade_ao_chao() -> void:
	var shader := SHADER_CHAO if _qualidade.nivel == Qualidade.Nivel.ALTA else SHADER_CHAO_LEVE
	if _material_do_chao.shader != shader:
		_material_do_chao.shader = shader


## Marca o terreno como do jogador antes de a textura existir.
func _pintar_dono_sem_textura(casas: Rect2i) -> void:
	var base := (casas.position - _canto_da_mascara) * _upc * TEXELS_POR_UNIDADE
	_imagem_do_solo.fill_rect(Rect2i(base, casas.size * _upc * TEXELS_POR_UNIDADE), Color(0.0, 1.0, 0.0, 0.0))


## Flores, pedras, arbustos e árvores em volta do mapa.
func _montar_cenario() -> void:
	_cenario = Cenario.new()
	_cenario.name = "Cenario"
	add_child(_cenario)
	_atualizar_cenario()


## Cerca baixa que segue o contorno dos terrenos do jogador.
func _montar_cerca() -> void:
	_cerca = Cerca.new()
	_cerca.name = "Cerca"
	add_child(_cerca)
	_atualizar_cerca()


func _atualizar_cerca() -> void:
	var retangulos: Array[Rect2i] = []
	for id in _fazenda.terrenos_do_jogador():
		retangulos.append(_fazenda.retangulo_do_terreno(id))
	_cerca.montar(retangulos, _tamanho, FOLGA_DA_CERCA)


func _montar_celeiro() -> void:
	var lado := Vector2(_fazenda.retangulo_do_deposito().size) * _lado
	_celeiro = Celeiro.new(lado if _fazenda.deposito_ocupa_casas() else Vector2(4.0, 4.0))
	_celeiro.name = "Celeiro"
	_celeiro.visible = _fazenda.deposito_ocupa_casas()
	add_child(_celeiro)
	_posicionar_celeiro()


func _posicionar_celeiro() -> void:
	var lugar := _unidades_em_metros(_fazenda.retangulo_do_deposito())
	_celeiro.position = Vector3(lugar.get_center().x, 0.0, lugar.get_center().y)


## Verdadeiro se o toque acerta o celeiro: o raio da câmera cruza a caixa dele.
func _toque_no_celeiro(ponto_da_tela: Vector2) -> bool:
	if not _fazenda.deposito_ocupa_casas():
		return false
	var lugar := _unidades_em_metros(_fazenda.retangulo_do_deposito()).grow(-_tamanho * 0.3)
	var caixa := AABB(Vector3(lugar.position.x, 0.0, lugar.position.y), Vector3(lugar.size.x, _celeiro.altura() * 0.85, lugar.size.y))
	var origem := _camera.project_ray_origin(ponto_da_tela)
	var direcao := _camera.project_ray_normal(ponto_da_tela)
	return caixa.intersects_ray(origem, direcao) != null


func _montar_grade_e_marcadores() -> void:
	# Linhas da grade, visíveis só quando a ferramenta pede a escolha de uma casa.
	_material_da_grade = ShaderMaterial.new()
	_material_da_grade.shader = SHADER_GRADE
	_material_da_grade.set_shader_parameter("tamanho_da_casa", _tamanho)
	_material_da_grade.set_shader_parameter("tamanho_da_unidade", _lado)
	# Só em volta do ponto apontado: a grade toda num quintal grande vira ruído.
	_material_da_grade.set_shader_parameter("raio_foco", RAIO_DA_GRADE)
	_material_da_grade.set_shader_parameter("opacidade", 0.0)
	# A grade cobre o mapa todo e só aparece onde o terreno é do jogador.
	_material_da_grade.set_shader_parameter("mascara_solo", _textura_do_solo)
	_material_da_grade.set_shader_parameter("origem_grade", _material_do_chao.get_shader_parameter("origem_grade"))
	_material_da_grade.set_shader_parameter("tamanho_grade", _material_do_chao.get_shader_parameter("tamanho_grade"))
	var mapa := _em_metros(_fazenda.limites_do_mapa())
	var plano := PlaneMesh.new()
	plano.size = mapa.size + Vector2(0.06, 0.06)
	var grade := MeshInstance3D.new()
	grade.name = "Grade"
	grade.mesh = plano
	grade.material_override = _material_da_grade
	grade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grade.position = Vector3(mapa.get_center().x, 0.02, mapa.get_center().y)
	add_child(grade)

	_raiz_dos_marcadores = Node3D.new()
	_raiz_dos_marcadores.name = "Marcadores"
	add_child(_raiz_dos_marcadores)

	_material_do_fantasma = ShaderMaterial.new()
	_material_do_fantasma.shader = SHADER_MARCADOR
	_fantasma = _criar_quadrado(_material_do_fantasma)
	_fantasma.name = "Fantasma"
	_fantasma.visible = false
	add_child(_fantasma)

	# Tile escolhido na ferramenta Mover, enquanto espera o destino.
	var material_da_origem := ShaderMaterial.new()
	material_da_origem.shader = SHADER_MARCADOR
	material_da_origem.set_shader_parameter("cor", COR_ORIGEM)
	material_da_origem.set_shader_parameter("preenchimento", 0.34)
	_marcador_da_origem = _criar_quadrado(material_da_origem)
	_marcador_da_origem.name = "OrigemDoMovimento"
	_marcador_da_origem.visible = false
	add_child(_marcador_da_origem)

	# Ponto para onde o personagem vai no passeio livre.
	var material_do_destino := ShaderMaterial.new()
	material_do_destino.shader = SHADER_MARCADOR
	material_do_destino.set_shader_parameter("cor", COR_FOCO)
	material_do_destino.set_shader_parameter("preenchimento", 0.45)
	_marcador_do_destino = _criar_quadrado(material_do_destino, 0.5)
	_marcador_do_destino.name = "DestinoDoPasseio"
	_marcador_do_destino.visible = false
	add_child(_marcador_do_destino)

	_raiz_das_plantas = Node3D.new()
	_raiz_das_plantas.name = "Plantas"
	add_child(_raiz_das_plantas)
	_selos = SelosDeColheita.new()
	_selos.name = "Selos"
	add_child(_selos)
	_campo = CampoDePlantas.new()
	_campo.name = "CampoDePlantas"
	add_child(_campo)


## Câmera em órbita. Começa com a área do jogador inteira no quadro.
func _montar_camera() -> void:
	_suporte_da_camera = CameraRig.new()
	_suporte_da_camera.name = "SuporteDaCamera"
	_suporte_da_camera.seguir = _fazendeiro
	_suporte_da_camera.carregar_modo(_caminho_das_opcoes)
	add_child(_suporte_da_camera)
	_enquadrar_area()
	_camera = _suporte_da_camera.camera
	_camera.make_current()


func _montar_fazendeiro() -> void:
	var personagem: Dictionary = _config.get("personagem", {})
	_fazendeiro = Farmer.new()
	_fazendeiro.name = "Fazendeiro"
	_velocidade_base = float(personagem.get("velocidade_m_s", 3.0))
	_fazendeiro.velocidade = _velocidade_base
	var inicial := _em_metros(_fazenda.retangulo_do_terreno(Farm.ID_DO_TERRENO_INICIAL))
	_fazendeiro.position = Vector3(inicial.get_center().x + _tamanho * 0.5, 0.0, inicial.get_center().y + _tamanho * 0.5)
	_fazendeiro.rotation.y = deg_to_rad(45.0)
	# Ele anda livre até perto da cerca, não passa dela e não pisa na plantação.
	_fazendeiro.prender = _prender_na_area
	_fazendeiro.pode_pisar = func(ponto: Vector3) -> bool: return not _casa_barra_o_passo(_casa_do_ponto(ponto))
	# A cerca segura o corpo dele um pouco antes da linha (0,15 m).
	_fazendeiro.pode_ir = func(de: Vector3, para: Vector3) -> bool:
		if _arestas_com_cerca.is_empty() or de.distance_squared_to(para) < 0.0000001:
			return true
		return not Caminho.reta_cruza_cerca(de, para + (para - de).normalized() * 0.15, _lado, _arestas_com_cerca)
	_fazendeiro.chegou.connect(_ao_chegar)
	_fazendeiro.golpe_de_enxada.connect(_ao_golpear_a_terra)
	add_child(_fazendeiro)


## Fase 3: roleta de anúncio, rankings, Season e loja de Gemas. Tudo vive no
## servidor, então só aparece com o jogo online e fora de uma visita.
func _montar_premium(culturas: Dictionary) -> void:
	for id: String in culturas:
		JanelaBase.nomes["cultura:" + id] = String((culturas[id] as Dictionary).get("nome", id))
	for id: Variant in _fazenda.tipos_de_objeto():
		JanelaBase.nomes["objeto:" + String(id)] = String(_fazenda.dados_do_objeto(String(id)).get("nome", id))
	_hud.definir_premium_visivel(_sinc != null)
	if _sinc == null:
		return
	_premium = Premium.new()
	_premium.name = "Premium"
	_premium.configurar(
		_hud, _chamar_servidor,
		func(tipo: String, dados: Dictionary) -> Dictionary: return await _operacao_social(tipo, dados),
		_chamar_funcao,
		_ao_mudar_no_servidor,
		func() -> bool: return _visita.is_empty() and _sinc != null,
		func() -> String: return String(_sinc.jogador.get("id", "")) if _sinc != null else "")
	add_child(_premium)


## Chama uma função de borda (pagamentos). Mesmo formato de `_chamar_servidor`.
func _chamar_funcao(nome: String, corpo: Dictionary = {}) -> Dictionary:
	if _sinc == null:
		return {"ok": false, "motivo": "sem_conexao"}
	var resposta: Dictionary = await _sinc.pedir_funcao(nome, corpo)
	if not bool(resposta.get("ok", false)) or typeof(resposta.get("dados")) != TYPE_DICTIONARY:
		return {"ok": false, "motivo": "sem_conexao"}
	return resposta["dados"]


## Algo mudou a fazenda direto no servidor (prêmio da roleta, passe, compra):
## busca o estado novo sem o aviso de "fazenda atualizada".
func _ao_mudar_no_servidor() -> void:
	_mudanca_esperada = true
	if _sinc != null:
		_sinc.conferir_agora()


func _montar_interface(culturas: Dictionary) -> void:
	# O indicador fica numa camada abaixo do HUD, para não cobrir os painéis.
	var camada := CanvasLayer.new()
	camada.name = "IndicadorDeAcao"
	camada.layer = 1
	add_child(camada)
	_camada_do_indicador = camada
	_indicador = ActionIndicator.new()
	camada.add_child(_indicador)

	_hud = FarmHud.new()
	_hud.name = "Hud"
	add_child(_hud)
	_carregar_opcoes_da_interface()
	_hud.pediu_ferramenta.connect(_ao_pedir_ferramenta)
	_hud.pediu_semente.connect(_escolher_semente)
	_hud.pediu_largar_semente.connect(_escolher_ferramenta.bind(Ferramenta.NENHUMA))
	_hud.pediu_arar_pelo_aviso.connect(func() -> void:
		if _casa_do_aviso_de_arar != SEM_CASA:
			_pedir(ACAO_ARAR, _casa_do_aviso_de_arar)
		_casa_do_aviso_de_arar = SEM_CASA)
	_hud.arrastou_semente.connect(_ao_arrastar_semente)
	_hud.soltou_semente.connect(_ao_soltar_semente)
	_hud.pediu_loja.connect(_abrir_loja)
	_hud.pediu_deposito.connect(_abrir_deposito)
	_hud.pediu_colher_tudo.connect(_ao_pedir_colher_tudo)
	_hud.deposito.pediu_venda.connect(_ao_pedir_venda)
	_hud.deposito.pediu_venda_total.connect(_ao_pedir_venda_total)
	_hud.deposito.pediu_melhoria.connect(_ao_pedir_melhoria_do_deposito)
	_hud.pediu_cancelar.connect(_cancelar_tudo)
	_hud.pediu_camera.connect(_ao_pedir_camera)
	_hud.mudou_modo_foto.connect(_ao_mudar_modo_foto)
	_hud.mostrar_modo_da_camera(_suporte_da_camera.seguindo)
	_hud.respondeu_confirmacao.connect(_ao_responder_confirmacao)
	_hud.loja.pediu_compra.connect(_ao_pedir_compra)
	_hud.loja.fechou.connect(_ao_fechar_loja)
	_hud.loja.pediu_item.connect(_ao_pedir_item)
	_hud.loja.pediu_colocar.connect(_ao_pedir_colocar)
	_hud.obra.pediu_soltar.connect(func(i: int) -> void: _soltar_animal(_obra_aberta, i))
	_hud.obra.pediu_entregar.connect(_ao_pedir_entregar)
	_hud.obra.pediu_comprar.connect(_ao_pedir_comprar_material)
	_hud.obra.pediu_aos_amigos.connect(_ao_pedir_material_aos_amigos)
	_hud.obra.fechou.connect(func() -> void: _obra_aberta = SEM_CASA)
	_hud.estabulo.pediu_escovar.connect(func() -> void: _escovar_abrigo(_estabulo_aberto))
	_hud.estabulo.pediu_soltar.connect(_ao_pedir_soltar_do_estabulo)
	_hud.estabulo.pediu_melhorar.connect(_ao_pedir_melhorar_estabulo)
	_hud.estabulo.fechou.connect(func() -> void: _estabulo_aberto = SEM_CASA)
	_hud.amigos.escolheu_material.connect(_ao_escolher_material_do_presente)
	_hud.pediu_missoes.connect(_abrir_missoes)
	_hud.missoes.pediu_missao.connect(_ao_pedir_missao)
	_hud.missoes.pediu_conquista.connect(_ao_pedir_conquista)
	_hud.missoes.pediu_meta.connect(_ao_pedir_meta)
	_hud.pediu_girar.connect(_ao_pedir_girar)
	_hud.pediu_confirmar_lugar.connect(_confirmar_lugar)
	_hud.pediu_cancelar_lugar.connect(_cancelar_lugar)
	_hud.pediu_guardar.connect(_ao_pedir_guardar)
	_hud.pediu_sair_da_edicao.connect(_sair_da_edicao)
	_hud.pediu_opcoes.connect(_abrir_opcoes)
	_hud.opcoes.mudou.connect(_ao_mudar_opcao)
	_hud.opcoes.pediu_rever_tutorial.connect(_rever_tutorial)
	_hud.opcoes.pediu_pular_tutorial.connect(_pular_tutorial)
	_hud.opcoes.pediu_aviso_beta.connect(func() -> void: _hud.aviso_beta.abrir())
	_hud.aviso_beta.entendeu.connect(_ao_entender_o_beta)
	_hud.tutorial.pediu_pular.connect(_pular_tutorial)
	# Os passos do tutorial que se cumprem só de abrir uma janela.
	_hud.missoes.visibility_changed.connect(func() -> void:
		if _hud.missoes.aberta():
			_cumprir_dica("missoes"))
	_hud.roleta.visibility_changed.connect(func() -> void:
		if _hud.roleta.aberta():
			_hud.roleta.definir_historico(_historico_da_roleta(), _relogio)
			_cumprir_dica("roleta"))
	_hud.definir_amigos_visivel(_sinc != null)
	_montar_premium(culturas)
	_hud.pediu_amigos.connect(_abrir_amigos)
	_hud.pediu_voltar_da_visita.connect(_sair_da_visita)
	_hud.amigos.pediu_apelido.connect(_ao_pedir_apelido)
	_hud.amigos.pediu_amizade.connect(_ao_pedir_amizade)
	_hud.amigos.respondeu_pedido.connect(_ao_responder_pedido)
	_hud.amigos.pediu_remocao.connect(_ao_pedir_remocao)
	_hud.amigos.pediu_presente.connect(_ao_pedir_presente)
	_hud.amigos.pediu_receber.connect(_ao_pedir_receber)
	_hud.amigos.pediu_receber_todos.connect(_ao_receber_todos)
	_hud.amigos.pediu_presente_para_varios.connect(_ao_pedir_presente_para_varios)
	_hud.amigos.pediu_retribuir.connect(_ao_retribuir)
	_hud.caixa_de_presentes.pediu_receber_tudo.connect(_ao_receber_tudo_da_caixa)
	_hud.caixa_de_presentes.pediu_retribuir.connect(_ao_retribuir)
	_hud.amigos.pediu_mandar_material.connect(_ao_mandar_material)
	_hud.amigos.pediu_visita.connect(_ao_pedir_visita)
	_hud.pediu_conta.connect(_abrir_conta)
	_hud.escolheu_acao.connect(_ao_escolher_acao)
	_hud.conta.pediu_codigo.connect(_ao_pedir_codigo)
	_hud.conta.confirmou_codigo.connect(_ao_confirmar_codigo)
	_hud.conta.pediu_google.connect(_ao_pedir_google)
	_hud.conta.desistiu_da_conta.connect(_ao_desistir_da_conta)
	_hud.conta.pediu_entrar.connect(_ao_pedir_entrar)
	_hud.conta.pediu_sair.connect(_ao_pedir_sair)
	_hud.conta.pediu_troca.connect(_ao_pedir_troca)
	_hud.conta.pediu_detalhes.connect(_ao_pedir_detalhes_do_convidado)
	_hud.conta.pediu_exclusao_da_conta.connect(_ao_pedir_exclusao_da_conta)
	_hud.conta.pediu_documento.connect(_ao_pedir_documento)
	_hud.conta.pediu_molduras.connect(_abrir_molduras)
	_hud.molduras.escolheu.connect(_ao_escolher_moldura)
	_hud.aviso_de_convidado.pediu_entrar.connect(_abrir_conta)
	_hud.saida.pediu_entrar.connect(_ao_pedir_entrar_da_saida)
	_hud.saida.pediu_convidado.connect(_ao_pedir_convidado_da_saida)

	var dados_da_loja := _carregar_json(CAMINHO_LOJA)
	_hud.loja.configurar(dados_da_loja, _itens_da_loja(dados_da_loja, culturas))


## Junta a vitrine (data/loja.json) com as regras (data/culturas.json). Só a
## cultura que existe nas regras fica à venda; as outras aparecem como "Em breve".
func _itens_da_loja(dados_da_loja: Dictionary, culturas: Dictionary) -> Array:
	var itens: Array = []
	var sementes: Array = dados_da_loja.get("sementes", [])
	for semente: Dictionary in sementes:
		var item := semente.duplicate()
		var id := String(item.get("id", ""))
		item["disponivel"] = culturas.has(id)
		if culturas.has(id):
			var cultura: Dictionary = culturas[id]
			item["nome"] = String(cultura.get("nome", item.get("nome", id)))
			item["preco"] = _fazenda.preco_da_semente(id)
			item["tempo_s"] = float(cultura.get("tempo_crescimento_s", 0.0))
			item["colheita"] = int(cultura.get("colheita_por_tile", 0))
			item["xp"] = _fazenda.xp_da_colheita(id)
			item["ganho"] = _fazenda.ganho_da_colheita(id)
			item["nivel_minimo"] = _fazenda.nivel_minimo(id)
			var nomes: Array = []
			var fases: Array = cultura.get("fases", [])
			for fase: Dictionary in fases:
				nomes.append(String(fase.get("nome", "")))
			item["fases"] = nomes
		itens.append(item)
	return itens


# --- Construções e decorações ---

func _montar_objetos() -> void:
	_raiz_dos_objetos = Node3D.new()
	_raiz_dos_objetos.name = "Objetos"
	add_child(_raiz_dos_objetos)
	_cercas_no_mundo = CercasDoTerreno.new()
	_cercas_no_mundo.name = "CercasDoJogador"
	_cercas_no_mundo.lado = _lado
	add_child(_cercas_no_mundo)


func _nome_do_objeto(tipo: String) -> String:
	return String(_fazenda.dados_do_objeto(tipo).get("nome", tipo))


## Deixa no mundo um nó para cada item que a fazenda tem no terreno.
func _sincronizar_objetos() -> void:
	var vistos := {}
	for item: Dictionary in _fazenda.objetos():
		var canto := Vector2i(int(item["x"]), int(item["y"]))
		var tipo := String(item["tipo"])
		var rot := int(item["rot"])
		vistos[canto] = true
		var etapa := _fazenda.etapa_da_obra(canto)
		var etapas := _fazenda.etapas_da_obra(tipo).size()
		var atual: ObjetoDoTerreno = _objetos_no_mundo.get(canto)
		var nivel_do_abrigo := _fazenda.nivel_do_abrigo(canto)
		if atual != null and atual.tipo == tipo and atual.rot == rot and int(atual.get_meta("nivel_do_abrigo", 0)) == nivel_do_abrigo:
			# A obra andou: o canteiro muda na hora, com um pulinho.
			if atual.etapa_mostrada() != etapa:
				atual.definir_obra(etapa, etapas)
				atual.pular()
				_soltar_poeira(atual.position)
			continue
		var subiu_de_nivel := atual != null and atual.tipo == tipo and int(atual.get_meta("nivel_do_abrigo", 0)) > 0
		if atual != null:
			atual.queue_free()
		var novo := _criar_objeto(tipo, canto, rot)
		novo.definir_obra(etapa, etapas)
		if subiu_de_nivel:
			novo.pular()
			_soltar_poeira(novo.position)
		_objetos_no_mundo[canto] = novo
	for canto: Vector2i in _objetos_no_mundo.keys():
		if not vistos.has(canto):
			(_objetos_no_mundo[canto] as Node3D).queue_free()
			_objetos_no_mundo.erase(canto)
	_atualizar_producao()
	_sincronizar_cercas()


## As peças de cerca no formato de CercasDoTerreno. `sem` é a chave de uma que
## fica de fora (a que está na mão, sendo movida).
func _pecas_de_cerca(sem: Vector3i = Cercas.SEM_CERCA) -> Array:
	var pecas: Array = []
	for item: Dictionary in _fazenda.cercas():
		var chave := Vector3i(int(item["x"]), int(item["y"]), int(item["eixo"]))
		if chave != sem:
			pecas.append({"chave": chave, "regras": _fazenda.regras_da_cerca(String(item["tipo"]))})
	return pecas


## Redesenha as cercas. Os encaixes e os postes saem das posições.
func _sincronizar_cercas() -> void:
	if _cercas_no_mundo == null:
		return
	var movendo := Cercas.SEM_CERCA
	if not _na_mao.is_empty() and bool(_na_mao.get("cerca", false)):
		movendo = _na_mao["cerca_de"]
	_cercas_no_mundo.montar(_pecas_de_cerca(movendo))
	_arestas_com_cerca = _fazenda.arestas_que_barram()


func _montar_objeto(tipo: String, canto: Vector2i, rot: int) -> ObjetoDoTerreno:
	var lado := Vector2(_fazenda.tamanho_do_objeto(tipo)) * _lado
	var dados := _fazenda.dados_do_objeto(tipo)
	# Abrigo (estábulo): cada nível tem o seu modelo.
	var nivel_do_abrigo := _fazenda.nivel_do_abrigo(canto)
	if nivel_do_abrigo > 0:
		var modelo_do_nivel := String((_fazenda.niveis_do_abrigo(tipo)[nivel_do_abrigo - 1] as Dictionary).get("modelo", ""))
		if modelo_do_nivel != "":
			dados = dados.duplicate()
			dados["modelo"] = modelo_do_nivel
			dados["nivel_do_abrigo"] = nivel_do_abrigo
	var no := ObjetoDoTerreno.new(tipo, dados, lado, rot)
	no.set_meta("nivel_do_abrigo", nivel_do_abrigo)
	return no


func _criar_objeto(tipo: String, canto: Vector2i, rot: int) -> ObjetoDoTerreno:
	var no := _montar_objeto(tipo, canto, rot)
	no.name = "%s_%d_%d" % [tipo.capitalize(), canto.x, canto.y]
	_raiz_dos_objetos.add_child(no)
	var lugar := _unidades_em_metros(Rect2i(canto, _fazenda.tamanho_do_objeto(tipo, rot)))
	no.position = Vector3(lugar.get_center().x, 0.0, lugar.get_center().y)
	return no


## O selo em cima de cada construção que tem o que recolher.
func _atualizar_producao() -> void:
	for canto: Vector2i in _objetos_no_mundo:
		var no: ObjetoDoTerreno = _objetos_no_mundo[canto]
		if _fazenda.dados_do_objeto(no.tipo).has("producao"):
			no.definir_producao(_fazenda.producao_pronta(canto, _relogio) if _visita.is_empty() else 0, Estilo.icone("moeda"))
		elif _fazenda.e_abrigo(no.tipo):
			no.atualizar_abrigo(_fazenda, canto)
			no.definir_producao(_fazenda.animais_prontos(canto, _relogio) if _visita.is_empty() else 0, Estilo.icone("moeda"))


## Canto do item que o toque acerta, ou SEM_CASA. Vale o raio da câmera contra
## a caixa de cada item e, se não acertar nenhuma, a casa no chão.
func _objeto_sob(ponto_da_tela: Vector2) -> Vector2i:
	var origem := _camera.project_ray_origin(ponto_da_tela)
	var direcao := _camera.project_ray_normal(ponto_da_tela)
	var melhor := SEM_CASA
	var menor := INF
	for canto: Vector2i in _objetos_no_mundo:
		var no: ObjetoDoTerreno = _objetos_no_mundo[canto]
		if not no.visible:
			continue
		var lugar := _unidades_em_metros(Rect2i(canto, _fazenda.tamanho_do_objeto(no.tipo, no.rot))).grow(-_tamanho * 0.15)
		var caixa := AABB(Vector3(lugar.position.x, 0.0, lugar.position.y), Vector3(lugar.size.x, maxf(0.3, no.altura() * 0.9), lugar.size.y))
		var acerto: Variant = caixa.intersects_ray(origem, direcao)
		if acerto != null and origem.distance_squared_to(acerto) < menor:
			menor = origem.distance_squared_to(acerto)
			melhor = canto
	if melhor != SEM_CASA:
		return melhor
	var no_chao := _fazenda.canto_do_objeto_em(_casa_no_plano(origem, direcao, 0.0))
	return no_chao if no_chao != Farm.SEM_CASA else SEM_CASA


## Chave da cerca que o toque acerta, ou Cercas.SEM_CERCA: a aresta com cerca
## mais perto do ponto do chão, a menos de 0,2 m.
func _cerca_sob(ponto_da_tela: Vector2) -> Vector3i:
	if _fazenda.cercas().is_empty():
		return Cercas.SEM_CERCA
	var ponto := _ponto_no_chao(ponto_da_tela)
	var p := Vector2(ponto.x, ponto.z) / _lado
	var melhor := Cercas.SEM_CERCA
	var menor := 0.4 # unidades (0,2 m)
	var base := Vector2i(floori(p.x), floori(p.y))
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var no := base + Vector2i(dx, dy)
			for aresta: Vector3i in [Vector3i(no.x, no.y, 0), Vector3i(no.x, no.y, 1)]:
				var chave := _fazenda.cerca_na_aresta(aresta)
				if chave == Cercas.SEM_CERCA:
					continue
				var pontas := Cercas.pontas_da_aresta(aresta)
				var distancia := Geometry2D.get_closest_point_to_segment(p, Vector2(pontas[0]), Vector2(pontas[1])).distance_to(p)
				if distancia < menor:
					menor = distancia
					melhor = chave
	return melhor


## Toque numa cerca: Mover pega, Excluir guarda; sem essas, abre o menu.
func _ao_tocar_na_cerca(chave: Vector3i) -> void:
	var tipo := _fazenda.cerca_em(chave)
	if tipo == "":
		return
	match _ferramenta:
		Ferramenta.MOVER:
			_por_na_mao(tipo, chave.z, SEM_CASA, false, chave)
		Ferramenta.EXCLUIR:
			_pedir_para_guardar_cerca(chave)
		_:
			_abrir_menu_de_acoes(_ponteiro_do_ultimo_toque, {"tipo": "cerca", "canto": Vector2i(chave.x, chave.y), "chave": chave}, _nome_do_objeto(tipo), ["mover", "excluir"])


func _pedir_para_guardar_cerca(chave: Vector3i) -> void:
	_cerca_a_guardar = chave
	_ao_confirmar = _ao_responder_guardar_cerca
	_hud.pedir_confirmacao(
		Textos.t("confirmacao.guardar_titulo", _nome_do_objeto(_fazenda.cerca_em(chave)).to_lower()),
		Textos.t("confirmacao.guardar_texto"), Textos.t("confirmacao.guardar_sim"), "deposito", false
	)


func _ao_responder_guardar_cerca(aceitou: bool) -> void:
	var chave := _cerca_a_guardar
	_cerca_a_guardar = Cercas.SEM_CERCA
	if aceitou and chave != Cercas.SEM_CERCA:
		_guardar_cerca(chave)


func _guardar_cerca(chave: Vector3i) -> void:
	var resultado := _fazenda.guardar_cerca(chave)
	if not resultado["ok"]:
		_hud.mostrar_aviso(_texto_da_recusa(resultado))
		return
	_enviar(Operacoes.GUARDAR_CERCA, {"x": chave.x, "y": chave.y, "eixo": chave.z})
	_soltar_poeira(_centro_da_cerca(chave, String(resultado["objeto"])))
	_sincronizar_cercas()
	_hud.mostrar_aviso(Textos.t("avisos.objeto_guardado", _nome_do_objeto(String(resultado["objeto"]))))
	_atualizar_interface()
	_salvar()


## Meio da peça de cerca, em metros.
func _centro_da_cerca(chave: Vector3i, tipo: String) -> Vector3:
	var comprimento := int(_fazenda.regras_da_cerca(tipo)["comprimento"])
	var meio := Vector2(chave.x, chave.y) + (Vector2(comprimento * 0.5, 0.0) if chave.z == 0 else Vector2(0.0, comprimento * 0.5))
	return Vector3(meio.x * _lado, 0.0, meio.y * _lado)


## Com a cerca na mão: a chave (nó de início e eixo) mais perto do ponteiro.
## A peça fica centrada no ponteiro, na linha da grade mais próxima.
func _cerca_no_foco() -> Vector3i:
	var tipo := String(_na_mao["tipo"])
	var eixo := int(_na_mao["rot"]) % 2
	var comprimento := float(_fazenda.regras_da_cerca(tipo)["comprimento"])
	var p := _ponto_em_foco / _lado
	if eixo == 0:
		return Vector3i(roundi(p.x - comprimento * 0.5), roundi(p.y), 0)
	return Vector3i(roundi(p.x), roundi(p.y - comprimento * 0.5), 1)


## Texto do motivo para a cerca da mão não caber em `chave`, ou vazio.
func _recusa_ao_por_cerca(chave: Vector3i) -> String:
	var tipo := String(_na_mao["tipo"])
	var de: Vector3i = _na_mao["cerca_de"]
	var resultado: Dictionary
	if de == Cercas.SEM_CERCA and _fazenda.quantos_guardados(tipo) <= 0:
		# Vai comprar no toque: vale o lugar e se dá para comprar.
		var motivo := _fazenda.motivo_da_cerca(tipo, Vector2i(chave.x, chave.y), chave.z)
		resultado = {"ok": true} if motivo == "" else {"ok": false, "motivo": motivo}
		if resultado["ok"]:
			resultado = _fazenda.pode_comprar_objeto(tipo)
	elif de == Cercas.SEM_CERCA:
		resultado = _fazenda.pode_colocar_cerca(tipo, Vector2i(chave.x, chave.y), chave.z)
	else:
		resultado = _fazenda.pode_mover_cerca(de, Vector2i(chave.x, chave.y), chave.z)
	if resultado["ok"]:
		return ""
	if resultado["motivo"] == Farm.RECUSA_CASA_OCUPADA:
		return Textos.t("recusas.cerca_sem_espaco")
	if resultado["motivo"] == Farm.RECUSA_FORA_DA_AREA:
		return Textos.t("recusas.objeto_nao_cabe")
	return _texto_da_recusa(resultado)


## Prévia da cerca na mão: mostra a peça já com o encaixe (os postes que o
## terreno já tem no lugar não aparecem de novo).
func _atualizar_previa_da_cerca(chave: Vector3i) -> void:
	if _previa_da_cerca == null:
		return
	var regras := _fazenda.regras_da_cerca(String(_na_mao["tipo"]))
	var existentes := _cercas_no_mundo.nos_com_poste()
	var ja_tem := {}
	for no: Vector2i in existentes:
		if String(existentes[no]) == String(regras["conexao"]):
			ja_tem[no] = existentes[no]
	_previa_da_cerca.montar([{"chave": chave, "regras": regras}], ja_tem)


## Toque com a cerca na mão: põe (ou move) ali. Com mais guardadas, a próxima
## já vem para a mão: é assim que se faz um cercado sem voltar à loja.
func _ao_tocar_com_cerca_na_mao() -> void:
	var tipo := String(_na_mao["tipo"])
	var de: Vector3i = _na_mao["cerca_de"]
	var chave := _cerca_no_foco()
	var recusa := _recusa_ao_por_cerca(chave)
	if recusa != "":
		_hud.mostrar_aviso(recusa)
		return
	var no := Vector2i(chave.x, chave.y)
	if de == Cercas.SEM_CERCA and _fazenda.quantos_guardados(tipo) <= 0:
		# Posicionamento contínuo: acabaram as guardadas, então este toque
		# compra mais uma e já põe. A cobrança é deste toque, peça por peça.
		var id_op := _novo_id()
		var compra := _fazenda.comprar_objeto(tipo, _relogio, id_op)
		if not compra["ok"]:
			_hud.mostrar_aviso(_texto_da_recusa(compra))
			return
		_enviar(Operacoes.COMPRAR_OBJETO, {"objeto": tipo}, id_op)
		Som.tocar("comprar")
		if int(compra.get("niveis_ganhos", 0)) > 0:
			_celebrar_nivel()
	if de == Cercas.SEM_CERCA:
		_fazenda.colocar_cerca(tipo, no, chave.z, _relogio)
		_enviar(Operacoes.COLOCAR_CERCA, {"objeto": tipo, "x": no.x, "y": no.y, "eixo": chave.z})
	elif chave != de:
		_fazenda.mover_cerca(de, no, chave.z)
		_enviar(Operacoes.MOVER_CERCA, {"x": de.x, "y": de.y, "eixo": de.z, "para_x": no.x, "para_y": no.y, "para_eixo": chave.z})
	var eixo := chave.z
	_sair_da_edicao()
	_sincronizar_cercas()
	_soltar_poeira(_centro_da_cerca(chave, tipo))
	Som.tocar("colocar")
	_cumprir_dica("colocou_objeto")
	_salvar()
	if de == Cercas.SEM_CERCA and (_fazenda.quantos_guardados(tipo) > 0 or _fazenda.pode_comprar_objeto(tipo)["ok"]):
		_por_na_mao(tipo, eixo, SEM_CASA)
	else:
		_atualizar_interface()


func _ao_tocar_no_objeto(canto: Vector2i) -> void:
	var objeto := _fazenda.objeto_em(canto)
	if objeto.is_empty():
		return
	var tipo := String(objeto["tipo"])
	match _ferramenta:
		Ferramenta.MOVER:
			_por_na_mao(tipo, int(objeto["rot"]), canto)
		Ferramenta.EXCLUIR:
			if _fazenda.e_abrigo(tipo) and not _fazenda.em_obra(canto):
				_hud.mostrar_aviso(Textos.t("recusas.abrigo_nao_guarda"))
				return
			_objeto_a_guardar = canto
			_ao_confirmar = _ao_responder_guardar
			_hud.pedir_confirmacao(
				Textos.t("confirmacao.guardar_titulo", _nome_do_objeto(tipo).to_lower()),
				Textos.t("confirmacao.guardar_texto"), Textos.t("confirmacao.guardar_sim"), "deposito", false
			)
		_:
			# A produção pronta já foi recolhida no toque (colheita
			# automática). Aqui o toque abre o menu de ações: Abrir (a obra),
			# Mover e Excluir (Vitor, 2026-12-10).
			var acoes: Array = ["abrir"] if _fazenda.em_obra(canto) or _fazenda.e_abrigo(tipo) else []
			# Cavalo com estábulo pronto no terreno: dá para guardar lá.
			var abrigo := _fazenda.abrigo_pronto()
			if abrigo != Farm.SEM_CASA and _fazenda.animal_do_abrigo(String(_fazenda.objeto_em(abrigo)["tipo"]), tipo):
				acoes.append("estabulo")
			acoes.append("mover")
			# O estábulo pronto não vai para os guardados.
			if not (_fazenda.e_abrigo(tipo) and not _fazenda.em_obra(canto)):
				acoes.append("excluir")
			_abrir_menu_de_acoes(_ponteiro_do_ultimo_toque, {"tipo": "objeto", "canto": canto}, _nome_do_objeto(tipo), acoes)


func _abrir_menu_de_acoes(ponto_da_tela: Vector2, alvo: Dictionary, titulo: String, acoes: Array, detalhes: Callable = Callable()) -> void:
	_alvo_do_menu = alvo
	_hud.abrir_menu_de_acoes(ponto_da_tela, titulo, acoes, detalhes)


## Uma opção do menu de ações: faz no alvo o mesmo que a ferramenta faria.
func _ao_escolher_acao(acao: String) -> void:
	if _alvo_do_menu.is_empty() or not _visita.is_empty():
		return
	var tipo := String(_alvo_do_menu["tipo"])
	var canto: Vector2i = _alvo_do_menu["canto"]
	_alvo_do_menu_cerca = _alvo_do_menu.get("chave", Cercas.SEM_CERCA)
	_alvo_do_menu = {}
	match tipo:
		"canteiro":
			if _fazenda.estado_da_casa(canto) == Farm.Estado.LIVRE:
				return
			if acao == "mover":
				_escolher_ferramenta(Ferramenta.MOVER)
				_origem_do_movimento = canto
				_atualizar_interface()
			elif acao == "excluir":
				_casa_em_foco = canto
				_tem_foco = true
				_ao_tocar_para_excluir()
		"objeto":
			var objeto := _fazenda.objeto_em(canto)
			if objeto.is_empty():
				return
			var nome_do_tipo := String(objeto["tipo"])
			match acao:
				"abrir":
					if _fazenda.em_obra(canto):
						_abrir_obra(canto)
					else:
						_abrir_estabulo(canto)
				"estabulo":
					_guardar_no_estabulo(canto)
				"mover":
					_por_na_mao(nome_do_tipo, int(objeto["rot"]), canto)
				"excluir":
					_objeto_a_guardar = canto
					_ao_confirmar = _ao_responder_guardar
					_hud.pedir_confirmacao(
						Textos.t("confirmacao.guardar_titulo", _nome_do_objeto(nome_do_tipo).to_lower()),
						Textos.t("confirmacao.guardar_texto"), Textos.t("confirmacao.guardar_sim"), "deposito", false
					)
		"cerca":
			var chave: Vector3i = _alvo_do_menu_cerca
			if _fazenda.cerca_em(chave) == "":
				return
			if acao == "mover":
				_por_na_mao(_fazenda.cerca_em(chave), chave.z, SEM_CASA, false, chave)
			elif acao == "excluir":
				_pedir_para_guardar_cerca(chave)
		"celeiro":
			if acao == "abrir":
				_abrir_deposito()
			elif acao == "mover":
				_escolher_ferramenta(Ferramenta.MOVER)
				_movendo_deposito = true
				_atualizar_interface()


# --- Obras por etapas ---

func _nome_do_material(id: String, quantidade: int = 1) -> String:
	var dados := _fazenda_do_jogador().dados_do_material(id)
	return String(dados.get("nome", id)) if quantidade == 1 else String(dados.get("nome_plural", dados.get("nome", id)))


## "8 tábuas, 6 pregos", na ordem de data/construcoes.json. Vazio se não há nada.
func _materiais_por_extenso(quantidades: Dictionary) -> String:
	var partes: Array = []
	for id: String in _fazenda_do_jogador().ids_dos_materiais():
		var quanto := int(quantidades.get(id, 0))
		if quanto > 0:
			partes.append("%d %s" % [quanto, _nome_do_material(id, quanto).to_lower()])
	return ", ".join(partes)


## Um quadradinho com a cor do material, para a loja (não há ícone de material).
func _foto_do_material(id: String) -> Texture2D:
	if not _fotos_dos_materiais.has(id):
		var lado := 96
		var imagem := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
		var cor := Color.html(String(_fazenda.dados_do_material(id).get("cor", "c98f4e")))
		for y in lado:
			for x in lado:
				var borda := x < 6 or y < 6 or x >= lado - 6 or y >= lado - 6
				@warning_ignore("integer_division")
				var veio := (y / 16) % 2 == 0
				imagem.set_pixel(x, y, cor.darkened(0.45) if borda else (cor if veio else cor.darkened(0.1)))
		_fotos_dos_materiais[id] = ImageTexture.create_from_image(imagem)
	return _fotos_dos_materiais[id]


func _abrir_obra(canto: Vector2i) -> void:
	if not _visita.is_empty() or not _fazenda.em_obra(canto):
		return
	_escolher_ferramenta(Ferramenta.NENHUMA)
	_hud.loja.fechar()
	_hud.deposito.fechar()
	_obra_aberta = canto
	_atualizar_obra()
	_hud.obra.abrir()


## Manda para a janela de obra como a obra aberta está agora. Se ela terminou
## ou saiu dali (a fazenda do servidor chegou diferente), a janela fecha.
func _atualizar_obra() -> void:
	if _obra_aberta == SEM_CASA:
		return
	var situacao := _fazenda.situacao_da_obra(_obra_aberta) if _visita.is_empty() else {}
	if situacao.is_empty():
		_obra_aberta = SEM_CASA
		_hud.obra.fechar()
		return
	var tipo := String(situacao["tipo"])
	var dados := _fazenda.dados_do_objeto(tipo)
	var achados: Array = _config.get("construcoes", {}).get("achados", {}).get("materiais", [])
	var itens: Array = []
	var fecha := true
	for item: Dictionary in situacao["itens"]:
		var id := String(item["id"])
		var material := _fazenda.dados_do_material(id)
		# Material sai por Gemas (Vitor, 2026-12-13); "moedas" só em config antiga.
		var em_gemas := int(material.get("gemas", 0)) > 0
		var preco := int(material.get("gemas", 0)) if em_gemas else int(material.get("moedas", 0))
		var comprar := maxi(0, int(item["falta"]) - int(item["tem"]))
		if comprar > 0:
			fecha = false
		var como := ""
		if em_gemas:
			como = Textos.t("obra.como_achado_e_amigos") if achados.has(id) else Textos.t("obra.como_amigos")
			como += Textos.t("obra.como_gemas", preco)
		else:
			como = Textos.t("obra.como_feirinha", _moedas_por_extenso(preco))
			if achados.has(id):
				como += Textos.t("obra.como_achado")
		var linha := item.duplicate()
		linha.merge({
			"singular": _nome_do_material(id, 1), "pode_unitario": comprar > 0 and _fazenda.pode_comprar_material(id, 1)["ok"],
			"nome": _nome_do_material(id, 2), "cor": String(material.get("cor", "c98f4e")), "preco": preco, "gemas": em_gemas,
			"comprar": comprar, "pode_comprar": comprar > 0 and _fazenda.pode_comprar_material(id, comprar)["ok"],
			"como_obter": como,
			# Pedir aos amigos (um por material por dia) só com conexão.
			"pode_pedir": _visita.is_empty() and _sinc != null and _sinc.entrou and _sinc.conectado,
			"ja_pediu": (_novidades.get("meus_pedidos_de_hoje", []) as Array).has(id),
		})
		itens.append(linha)
	var nomes: Array = []
	for etapa: Dictionary in _fazenda.etapas_da_obra(tipo):
		nomes.append(String(etapa.get("nome", "")))
	var ultima := int(situacao["etapa"]) + 1 >= int(situacao["etapas"])
	var texto_do_botao := Textos.t("obra.faltam_materiais")
	if bool(situacao["pode_entregar"]):
		texto_do_botao = Textos.t("obra.entregar")
		if fecha:
			texto_do_botao = Textos.t("obra.entregar_e_terminar") if ultima else Textos.t("obra.entregar_e_concluir")
	var animais: Array = []
	for animal: Dictionary in _fazenda.animais_no_abrigo(_obra_aberta):
		animais.append(_nome_do_objeto(String(animal.tipo)))
	_hud.obra.definir({
		"colonial": _fazenda.abrigo_por_etapa(tipo), "canto": _obra_aberta,
		"animais": animais, "vagas": _fazenda.vagas_do_abrigo(_obra_aberta), "gemas": _fazenda.gemas,
		"nome": _nome_do_objeto(tipo), "etapa": int(situacao["etapa"]), "etapas": int(situacao["etapas"]),
		"nome_da_etapa": String(situacao["nome"]), "nomes_das_etapas": nomes,
		"beneficio": String(dados.get("descricao", "")), "itens": itens,
		"pode_entregar": bool(situacao["pode_entregar"]), "texto_do_botao": texto_do_botao,
	})


## Entrega à obra aberta o que o jogador tem dos materiais da etapa.
func _ao_pedir_entregar() -> void:
	var canto := _obra_aberta
	if canto == SEM_CASA or not _visita.is_empty():
		return
	var etapa := _fazenda.etapa_da_obra(canto)
	var tipo := String(_fazenda.objeto_em(canto).get("tipo", ""))
	var id_op := _novo_id()
	var resultado := _fazenda.entregar_material(canto, _relogio, id_op, etapa)
	if not resultado["ok"]:
		_hud.mostrar_aviso(_texto_da_recusa(resultado))
		return
	# A etapa vai junto: se a ação ficar na fila e a obra já tiver andado, o
	# servidor recusa em vez de entregar na etapa seguinte.
	_enviar(Operacoes.ENTREGAR_MATERIAL, {"x": canto.x, "y": canto.y, "etapa": etapa}, id_op)
	var etapas := _fazenda.etapas_da_obra(tipo)
	if bool(resultado["concluida"]):
		Som.tocar("expansao")
		_hud.obra.fechar()
		_hud.mostrar_aviso(Textos.t("obra.concluida", _nome_do_objeto(tipo)))
	elif bool(resultado["avancou"]):
		Som.tocar("colocar")
		_hud.mostrar_aviso(Textos.t("obra.etapa_concluida", [String(etapas[etapa].get("nome", "")), String(etapas[etapa + 1].get("nome", "")).to_lower()]))
	else:
		Som.tocar("colocar")
		_hud.mostrar_aviso(Textos.t("obra.entregou", _materiais_por_extenso(resultado["entregues"])))
	_sincronizar_objetos()
	_atualizar_interface()
	_salvar()


func _ao_pedir_comprar_material(id: String, quantidade: int) -> void:
	if not _visita.is_empty():
		return
	var id_op := _novo_id()
	var resultado := _fazenda.comprar_material(id, quantidade, _relogio, id_op)
	if not resultado["ok"]:
		_hud.mostrar_aviso(_texto_da_recusa(resultado))
		return
	_enviar(Operacoes.COMPRAR_MATERIAL, {"material": id, "quantidade": quantidade}, id_op)
	Som.tocar("comprar")
	_hud.mostrar_aviso(Textos.t("obra.material_comprado", _materiais_por_extenso({id: quantidade})))
	_atualizar_interface()
	_salvar()


## O jogador confirmou (ou não) a obra no lugar escolhido. Só aqui o custo
## inicial é cobrado e o lugar fica reservado.
func _ao_responder_obra(aceitou: bool) -> void:
	var pedido := _obra_a_iniciar
	_obra_a_iniciar = {}
	if not aceitou or pedido.is_empty():
		# Continua com a obra na mão: dá para escolher outro lugar ou sair.
		return
	var tipo := String(pedido["tipo"])
	var canto: Vector2i = pedido["canto"]
	var rot := int(pedido["rot"])
	var id_op := _novo_id()
	var resultado := _fazenda.iniciar_obra(tipo, canto, rot, _relogio, id_op)
	if not resultado["ok"]:
		_hud.mostrar_aviso(_texto_da_recusa(resultado))
		return
	_enviar(Operacoes.INICIAR_OBRA, {"objeto": tipo, "x": canto.x, "y": canto.y, "rot": rot}, id_op)
	_sair_da_edicao()
	_sincronizar_objetos()
	if _objetos_no_mundo.has(canto):
		var no: ObjetoDoTerreno = _objetos_no_mundo[canto]
		no.pular()
		_soltar_poeira(no.position)
	_tirar_o_fazendeiro_do_caminho()
	Som.tocar("colocar")
	_cumprir_dica("colocou_objeto")
	_hud.mostrar_aviso(Textos.t("obra.iniciada"))
	_atualizar_interface()
	_salvar()


func _ao_responder_guardar(aceitou: bool) -> void:
	var canto := _objeto_a_guardar
	_objeto_a_guardar = SEM_CASA
	if aceitou and canto != SEM_CASA:
		_guardar_objeto(canto)


func _guardar_objeto(canto: Vector2i) -> void:
	var resultado := _fazenda.guardar_objeto(canto)
	if not resultado["ok"]:
		_hud.mostrar_aviso(_texto_da_recusa(resultado))
		return
	_enviar(Operacoes.GUARDAR_OBJETO, Operacoes.casa(canto))
	if _objetos_no_mundo.has(canto):
		_soltar_poeira((_objetos_no_mundo[canto] as Node3D).position)
	_sincronizar_objetos()
	_hud.mostrar_aviso(Textos.t("avisos.objeto_guardado", _nome_do_objeto(String(resultado["objeto"]))))
	_atualizar_interface()
	_salvar()


## Recolhe o que a construção produziu: as moedas e o XP entram na hora.
func _coletar_producao(canto: Vector2i) -> void:
	var id_op := _novo_id()
	var resultado := _fazenda.coletar_producao(canto, _relogio, id_op)
	if not resultado["ok"]:
		_hud.mostrar_aviso(_texto_da_recusa(resultado))
		return
	_enviar(Operacoes.COLETAR_PRODUCAO, Operacoes.casa(canto), id_op)
	Som.tocar("colher")
	var producao: Dictionary = _fazenda.dados_do_objeto(String(resultado["objeto"])).get("producao", {})
	var quantidade := int(resultado["quantidade"])
	var nome := String(producao.get("nome", "")) if quantidade == 1 else String(producao.get("nome_plural", ""))
	if resultado.has("cresceu"):
		# O potrinho cresceu: o nó vira o cavalo novo.
		_hud.mostrar_aviso(Textos.t("avisos.potro_cresceu", [_nome_do_objeto(String(resultado["cresceu"])).to_lower(), int(resultado["xp"])]))
		_sincronizar_objetos()
		_depois_de_ganhar(resultado)
		return
	var aviso := Textos.t("avisos.producao_recolhida", [quantidade, nome, _moedas_por_extenso(int(resultado["moedas"])), int(resultado["xp"])])
	if resultado.has("filhote"):
		aviso += " " + Textos.t("avisos.potro_nasceu")
		_atualizar_loja()
	if resultado.has("material"):
		aviso += " " + Textos.t("avisos.achou_material", _materiais_por_extenso({String(resultado["material"]): int(resultado.get("materiais_achados", 1))}))
	_hud.mostrar_aviso(aviso)
	if _objetos_no_mundo.has(canto):
		var no: ObjetoDoTerreno = _objetos_no_mundo[canto]
		no.pular()
		_hud.voar(Estilo.icone("moeda"), _camera.unproject_position(no.global_position + Vector3.UP * no.altura()), "moedas", quantidade)
	_atualizar_producao()
	_depois_de_ganhar(resultado)


# --- Estábulo (2026-12-14) ---

## Guarda o cavalo do terreno no estábulo pronto.
func _guardar_no_estabulo(animal: Vector2i) -> void:
	var abrigo := _fazenda.abrigo_pronto()
	if abrigo == Farm.SEM_CASA or not _visita.is_empty():
		return
	var de: Vector3 = (_objetos_no_mundo[animal] as Node3D).position if _objetos_no_mundo.has(animal) else Vector3.ZERO
	var resultado := _fazenda.guardar_no_abrigo(animal, abrigo)
	if not resultado["ok"]:
		_hud.mostrar_aviso(_texto_da_recusa(resultado))
		return
	_enviar(Operacoes.GUARDAR_NO_ABRIGO, {"x": animal.x, "y": animal.y, "abrigo_x": abrigo.x, "abrigo_y": abrigo.y})
	Som.tocar("colocar")
	_soltar_poeira(de)
	_sincronizar_objetos()
	if _objetos_no_mundo.has(abrigo):
		(_objetos_no_mundo[abrigo] as ObjetoDoTerreno).pular()
	_hud.mostrar_aviso(Textos.t("avisos.guardou_no_estabulo", _nome_do_objeto(String(resultado["objeto"]))))
	_atualizar_estabulo()
	_atualizar_interface()
	_salvar()


func _abrir_estabulo(canto: Vector2i) -> void:
	if not _visita.is_empty() or _fazenda.nivel_do_abrigo(canto) <= 0:
		return
	_escolher_ferramenta(Ferramenta.NENHUMA)
	_hud.loja.fechar()
	_hud.deposito.fechar()
	_estabulo_aberto = canto
	_atualizar_estabulo()
	_hud.estabulo.abrir()


## Manda para a janela do estábulo como ele está agora. Se ele saiu dali,
## a janela fecha.
func _atualizar_estabulo() -> void:
	if _estabulo_aberto == SEM_CASA:
		return
	var canto := _estabulo_aberto
	if _fazenda.nivel_do_abrigo(canto) <= 0 or _fazenda.em_obra(canto) or not _visita.is_empty():
		_estabulo_aberto = SEM_CASA
		_hud.estabulo.fechar()
		return
	var tipo := String(_fazenda.objeto_em(canto)["tipo"])
	var animais: Array = []
	for animal: Dictionary in _fazenda.estado_dos_animais(canto, _relogio):
		var situacao := ""
		if bool(animal["cresce"]):
			situacao = Textos.t("estabulo.cresce_pronto") if bool(animal["pronto"]) else Textos.t("estabulo.cresce", _tempo_curto(float(animal["falta"])))
		elif bool(animal["pronto"]):
			situacao = Textos.t("estabulo.pronto", _moedas_por_extenso(int(animal["moedas"])))
		else:
			situacao = Textos.t("estabulo.falta", _tempo_curto(float(animal["falta"])))
		animais.append({"nome": _nome_do_objeto(String(animal["tipo"])), "pronto": bool(animal["pronto"]), "situacao": situacao})
	var prontos := _fazenda.animais_prontos(canto, _relogio)
	var melhoria := {}
	var niveis := _fazenda.niveis_do_abrigo(tipo)
	var nivel := _fazenda.nivel_do_abrigo(canto)
	if nivel < niveis.size():
		var custo := _fazenda.pode_melhorar_abrigo(canto)
		var proximo: Dictionary = niveis[nivel]
		var receita: Dictionary = proximo.get("materiais", {})
		var itens: Array = []
		for id: String in _fazenda.ids_dos_materiais():
			if receita.has(id):
				itens.append({"nome": _nome_do_material(id, 2), "cor": String(_fazenda.dados_do_material(id).get("cor", "c98f4e")),
					"precisa": int(receita[id]), "tem": _fazenda.quantos_materiais(id)})
		var motivo := ""
		match String(custo.get("motivo", "")):
			Farm.RECUSA_SEM_MOEDAS:
				motivo = Textos.t("estabulo.falta_moedas", _moedas_por_extenso(int(custo.get("falta", 0))))
			Farm.RECUSA_SEM_MATERIAL:
				var falta := int(custo.get("falta", 0))
				motivo = Textos.t("estabulo.falta_material", [falta, _nome_do_material(String(custo.get("material", "")), falta).to_lower()])
		melhoria = {"nivel": nivel + 1, "vagas": int(proximo.get("vagas", 0)), "moedas": int(proximo.get("moedas", 0)),
			"itens": itens, "pode": bool(custo["ok"]), "motivo": motivo}
	_hud.estabulo.definir({
		"nome": _nome_do_objeto(tipo), "nivel": nivel, "niveis": niveis.size(), "vagas": _fazenda.vagas_do_abrigo(canto),
		"animais": animais, "pode_escovar": prontos > 0,
		"texto_do_escovar": Textos.t("estabulo.escovar_n", prontos) if prontos > 0 else Textos.t("estabulo.nada_pronto"),
		"melhoria": melhoria,
	})


## Escova todos os cavalos prontos do estábulo: moedas e XP na hora.
func _escovar_abrigo(canto: Vector2i) -> void:
	if canto == SEM_CASA or not _visita.is_empty():
		return
	var id_op := _novo_id()
	var resultado := _fazenda.escovar_abrigo(canto, _relogio, id_op)
	if not resultado["ok"]:
		_hud.mostrar_aviso(_texto_da_recusa(resultado))
		return
	_enviar(Operacoes.ESCOVAR_ABRIGO, Operacoes.casa(canto), id_op)
	Som.tocar("colher")
	var quantos := int(resultado["animais"])
	var aviso := Textos.t("avisos.escovou_estabulo_um", [_moedas_por_extenso(int(resultado["moedas"])), int(resultado["xp"])]) if quantos == 1 \
			else Textos.t("avisos.escovou_estabulo", [quantos, _moedas_por_extenso(int(resultado["moedas"])), int(resultado["xp"])])
	for novo: String in resultado.get("cresceram", []):
		aviso += " " + Textos.t("avisos.potro_cresceu_no_estabulo", _nome_do_objeto(novo).to_lower())
	if resultado.has("filhote"):
		aviso += " " + (Textos.t("avisos.potro_nasceu") if int(resultado.get("filhotes_nos_guardados", 0)) > 0 else Textos.t("avisos.potro_nasceu_no_estabulo"))
		_atualizar_loja()
	if resultado.has("material"):
		aviso += " " + Textos.t("avisos.achou_material", _materiais_por_extenso({String(resultado["material"]): int(resultado.get("materiais_achados", 1))}))
	_hud.mostrar_aviso(aviso)
	if _objetos_no_mundo.has(canto):
		var no: ObjetoDoTerreno = _objetos_no_mundo[canto]
		no.pular()
		if int(resultado["moedas"]) > 0:
			_hud.voar(Estilo.icone("moeda"), _camera.unproject_position(no.global_position + Vector3.UP * no.altura()), "moedas", maxi(1, quantos))
	_atualizar_producao()
	_atualizar_estabulo()
	_depois_de_ganhar(resultado)


func _ao_pedir_soltar_do_estabulo(indice: int) -> void:
	_soltar_animal(_estabulo_aberto, indice)


func _soltar_animal(canto: Vector2i, indice: int) -> void:
	if canto == SEM_CASA or not _visita.is_empty():
		return
	var resultado := _fazenda.soltar_do_abrigo(canto, indice)
	if not resultado["ok"]:
		_hud.mostrar_aviso(_texto_da_recusa(resultado))
		return
	_enviar(Operacoes.SOLTAR_DO_ABRIGO, {"x": canto.x, "y": canto.y, "indice": indice})
	Som.tocar("colocar")
	_hud.mostrar_aviso(Textos.t("avisos.soltou_do_estabulo", _nome_do_objeto(String(resultado["objeto"]))))
	_atualizar_producao()
	_atualizar_estabulo()
	_atualizar_interface()
	_salvar()


func _ao_pedir_melhorar_estabulo() -> void:
	var canto := _estabulo_aberto
	if canto == SEM_CASA or not _visita.is_empty():
		return
	var id_op := _novo_id()
	var resultado := _fazenda.melhorar_abrigo(canto, _relogio, id_op)
	if not resultado["ok"]:
		_hud.mostrar_aviso(_texto_da_recusa(resultado))
		return
	_enviar(Operacoes.MELHORAR_ABRIGO, Operacoes.casa(canto), id_op)
	Som.tocar("expansao")
	_hud.mostrar_aviso(Textos.t("avisos.estabulo_melhorado", [int(resultado["nivel"]), int(resultado["vagas"])]))
	_sincronizar_objetos()
	_atualizar_estabulo()
	_atualizar_interface()
	_salvar()


## Fecha uma ação que deu moedas ou XP: nível, interface e save.
func _depois_de_ganhar(resultado: Dictionary) -> void:
	if int(resultado.get("niveis_ganhos", 0)) > 0:
		_celebrar_nivel()
	_atualizar_interface()
	_salvar()


# --- Modo de edição: item na mão e compra de casas ---

## Pega um item para pôr no terreno. `de` é o canto de onde ele sai, ou
## SEM_CASA se vem dos guardados.
func _por_na_mao(tipo: String, rot: int, de: Vector2i, obra: bool = false, cerca_de: Vector3i = Cercas.SEM_CERCA) -> void:
	if not _visita.is_empty():
		return
	_escolher_ferramenta(Ferramenta.NENHUMA)
	if _fazenda.e_cerca(tipo):
		# Cerca: o "giro" é o eixo (0 corre para leste, 1 para o sul).
		_na_mao = {"tipo": tipo, "rot": posmod(rot, 2), "de": SEM_CASA, "obra": false, "cerca": true, "cerca_de": cerca_de}
		_previa_da_cerca = CercasDoTerreno.new()
		_previa_da_cerca.name = "PreviaDaCerca"
		_previa_da_cerca.lado = _lado
		_previa_da_cerca.virar_previa()
		add_child(_previa_da_cerca)
		_sincronizar_cercas()
		_animar_grade(1.0)
		_atualizar_interface()
		return
	_na_mao = {"tipo": tipo, "rot": posmod(rot, 4), "de": de, "obra": obra}
	if de != SEM_CASA and _objetos_no_mundo.has(de):
		(_objetos_no_mundo[de] as Node3D).visible = false
	_previa = _montar_objeto(tipo, de, rot)
	if de != SEM_CASA:
		_previa.atualizar_abrigo(_fazenda, de)
	_previa.name = "Previa"
	_previa.virar_previa()
	_raiz_dos_objetos.add_child(_previa)
	var inicio := _unidades_em_metros(Rect2i(de if de != SEM_CASA else _casa_do_ponto(_fazendeiro.position), _fazenda.tamanho_do_objeto(tipo, rot)))
	_previa.position = Vector3(inicio.get_center().x, 0.0, inicio.get_center().y)
	_animar_grade(1.0)
	_atualizar_interface()


func _entrar_na_compra_de_casa() -> void:
	if not _visita.is_empty():
		return
	_escolher_ferramenta(Ferramenta.NENHUMA)
	_comprando_casa = true
	_animar_grade(1.0)
	_atualizar_interface()


## Larga o que está na mão sem mudar nada e sai da compra de casas.
func _sair_da_edicao() -> void:
	if _na_mao.is_empty() and not _comprando_casa:
		return
	if not _na_mao.is_empty():
		var de: Vector2i = _na_mao["de"]
		if de != SEM_CASA and _objetos_no_mundo.has(de):
			(_objetos_no_mundo[de] as Node3D).visible = true
	if _previa != null:
		_previa.queue_free()
		_previa = null
	var com_cerca := bool(_na_mao.get("cerca", false))
	if _previa_da_cerca != null:
		_previa_da_cerca.queue_free()
		_previa_da_cerca = null
	_na_mao = {}
	if com_cerca:
		# A cerca que estava sendo movida volta a aparecer no lugar.
		_sincronizar_cercas()
	_comprando_casa = false
	if _material_da_grade != null:
		_animar_grade(0.0)
	if _hud != null:
		_atualizar_interface()


func _texto_da_edicao() -> String:
	if not _na_mao.is_empty() and bool(_na_mao.get("obra", false)):
		return Textos.t("edicao.obra", _nome_do_objeto(String(_na_mao["tipo"])).to_lower())
	if not _na_mao.is_empty() and bool(_na_mao.get("cerca", false)) and _na_mao["cerca_de"] == Cercas.SEM_CERCA:
		var tipo := String(_na_mao["tipo"])
		var guardadas := _fazenda.quantos_guardados(tipo)
		if guardadas > 0:
			return Textos.t("edicao.cerca_guardadas", [_nome_do_objeto(tipo).to_lower(), guardadas])
		return Textos.t("edicao.cerca_comprando", [_nome_do_objeto(tipo).to_lower(), _moedas_por_extenso(int(_fazenda.dados_do_objeto(tipo).get("moedas", 0)))])
	if not _na_mao.is_empty():
		return Textos.t("edicao.por", _nome_do_objeto(String(_na_mao["tipo"])).to_lower())
	if _comprando_casa:
		return Textos.t("edicao.casa", _moedas_por_extenso(_fazenda.preco_da_casa()))
	return ""


func _ao_pedir_girar() -> void:
	if _na_mao.is_empty():
		return
	if bool(_na_mao.get("cerca", false)):
		_na_mao["rot"] = 1 - int(_na_mao["rot"])
		return
	_na_mao["rot"] = posmod(int(_na_mao["rot"]) + 1, 4)
	if _previa != null:
		_previa.definir_giro(int(_na_mao["rot"]))


## Botão Guardar da faixa de edição: o item que saiu do terreno vai para os guardados.
func _ao_pedir_guardar() -> void:
	if not _na_mao.is_empty() and bool(_na_mao.get("cerca", false)):
		var chave: Vector3i = _na_mao["cerca_de"]
		if chave == Cercas.SEM_CERCA:
			return
		_sair_da_edicao()
		_guardar_cerca(chave)
		return
	if _na_mao.is_empty() or _na_mao["de"] == SEM_CASA:
		return
	var de: Vector2i = _na_mao["de"]
	_sair_da_edicao()
	_guardar_objeto(de)


## Texto do motivo para o item da mão não caber com o canto em `canto`, ou vazio.
func _recusa_ao_por_objeto(canto: Vector2i) -> String:
	var tipo := String(_na_mao["tipo"])
	var rot := int(_na_mao["rot"])
	var de: Vector2i = _na_mao["de"]
	var casas := Rect2i(canto, _fazenda.tamanho_do_objeto(tipo, rot))
	for x in range(casas.position.x, casas.end.x):
		for y in range(casas.position.y, casas.end.y):
			if _tem_ordem_na_casa(Vector2i(x, y)):
				return Textos.t("recusas.fila_no_lugar")
	var resultado: Dictionary
	if bool(_na_mao.get("obra", false)):
		resultado = _fazenda.pode_iniciar_obra(tipo, canto, rot)
	elif de == SEM_CASA:
		resultado = _fazenda.pode_colocar_objeto(tipo, canto, rot)
	else:
		resultado = _fazenda.pode_mover_objeto(de, canto, rot)
	if resultado["ok"]:
		return ""
	if resultado["motivo"] == Farm.RECUSA_CASA_OCUPADA:
		return Textos.t("recusas.objeto_sem_espaco")
	if resultado["motivo"] == Farm.RECUSA_FORA_DA_AREA:
		return Textos.t("recusas.objeto_nao_cabe")
	return _texto_da_recusa(resultado)


## Com um item na mão, o toque escolhe a casa do canto de cima e da esquerda.
## Ele aparece na hora, sem o personagem ir até lá.
func _ao_tocar_com_objeto_na_mao() -> void:
	if bool(_na_mao.get("cerca", false)):
		_ao_tocar_com_cerca_na_mao()
		return
	if not _tem_foco:
		_hud.mostrar_aviso(Textos.t("recusas.objeto_nao_cabe"))
		return
	var tipo := String(_na_mao["tipo"])
	var rot := int(_na_mao["rot"])
	var de: Vector2i = _na_mao["de"]
	var canto := _canto_que_cabe(_fazenda.tamanho_do_objeto(tipo, rot), tipo)
	var recusa := _recusa_ao_por_objeto(canto)
	if recusa != "":
		_hud.mostrar_aviso(recusa)
		return
	if bool(_na_mao.get("obra", false)):
		# Obra nova: o lugar está escolhido, falta o jogador confirmar. Até
		# aqui nada foi cobrado nem reservado.
		_obra_a_iniciar = {"tipo": tipo, "canto": canto, "rot": rot}
		_ao_confirmar = _ao_responder_obra
		_hud.pedir_confirmacao(
			Textos.t("obra.confirmar_titulo"),
			Textos.t("obra.confirmar_texto", [_nome_do_objeto(tipo).to_lower(), _moedas_por_extenso(int(_fazenda.dados_do_objeto(tipo).get("moedas", 0)))]),
			Textos.t("obra.confirmar_sim"), "pa", false
		)
		return
	if de == SEM_CASA:
		_fazenda.colocar_objeto(tipo, canto, rot, _relogio)
		_enviar(Operacoes.COLOCAR_OBJETO, {"objeto": tipo, "x": canto.x, "y": canto.y, "rot": rot})
	elif canto != de or rot != int(_fazenda.objeto_em(de).get("rot", 0)):
		_fazenda.mover_objeto(de, canto, rot)
		_enviar(Operacoes.MOVER_OBJETO, {"x": de.x, "y": de.y, "para_x": canto.x, "para_y": canto.y, "rot": rot})
	_sair_da_edicao()
	_sincronizar_objetos()
	if _objetos_no_mundo.has(canto):
		var no: ObjetoDoTerreno = _objetos_no_mundo[canto]
		no.visible = true
		no.pular()
		_soltar_poeira(no.position)
	_tirar_o_fazendeiro_do_caminho()
	Som.tocar("colocar")
	_cumprir_dica("colocou_objeto")
	_salvar()
	# Com mais do mesmo item guardado, ele já vem para a mão: é assim que se
	# planta uma fileira de flores sem voltar à loja.
	if de == SEM_CASA and _fazenda.quantos_guardados(tipo) > 0:
		_por_na_mao(tipo, rot, SEM_CASA)
	else:
		_atualizar_interface()


## Na compra de casas, cada toque numa casa vizinha da área compra aquela casa.
func _ao_tocar_para_comprar_casa(ponto_da_tela: Vector2) -> void:
	var casa := _fazenda.casa_da_unidade(_casa_sob(ponto_da_tela))
	if _fazenda.dentro_da_area(casa):
		_hud.mostrar_aviso(Textos.t("recusas.terreno_ja_comprado"))
		return
	var id_op := _novo_id()
	var resultado := _fazenda.comprar_casa(casa, _relogio, id_op)
	if not resultado["ok"]:
		_hud.mostrar_aviso(_texto_da_recusa(resultado))
		return
	_enviar(Operacoes.COMPRAR_CASA, Operacoes.casa(casa), id_op)
	Som.tocar("expansao")
	var casas := Rect2i(casa, Vector2i.ONE)
	var tween := create_tween()
	tween.tween_method(func(valor: float) -> void: _pintar_dono(casas, valor), 0.0, 1.0, 0.5) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_soltar_poeira(_centro_da_casa_do_terreno(casa))
	_atualizar_cerca()
	_atualizar_placas()
	_atualizar_cenario()
	_cumprir_dica("expandiu")
	_atualizar_interface()
	_salvar()


# --- Loja: construções, decoração, expansões e ferramentas ---

func _atualizar_loja() -> void:
	if not _visita.is_empty():
		return
	var construcoes: Array = []
	var decoracoes: Array = []
	var animais: Array = []
	for tipo: String in _fazenda.tipos_de_objeto():
		var dados := _fazenda.dados_do_objeto(tipo)
		var animal := String(dados.get("tipo", "")) == "animal"
		# Cercas ficam em Decoração (Vitor, 2026-12-11).
		var cerca := String(dados.get("tipo", "")) == "cerca"
		var decoracao := String(dados.get("tipo", "")) == "decoracao" or cerca
		var tem := _fazenda.quantos_tem(tipo)
		var guardados := _fazenda.quantos_guardados(tipo)
		var tamanho := _fazenda.tamanho_do_objeto(tipo)
		# Item pago em Gemas (os cavalos, menos o alazão): o preço é em Gemas.
		var em_gemas := int(dados.get("gemas", 0)) > 0
		var preco := int(dados.get("gemas", 0)) if em_gemas else int(dados.get("moedas", 0))
		var com_obra := _fazenda.tem_obra(tipo)
		var item := {
			"id": tipo, "nome": String(dados.get("nome", tipo)), "preco": preco, "gemas": em_gemas,
			"categoria": Textos.t("loja.categoria_animal") if animal else (Textos.t("loja.categoria_decoracao") if decoracao else Textos.t("loja.categoria_construcao")),
			"descricao": String(dados.get("descricao", Textos.t("loja.descricao_decoracao"))),
			"nivel_minimo": int(dados.get("nivel_minimo", 1)), "foto": _fotos_dos_objetos.get(tipo),
			"modelo": String(dados.get("modelo", "")), "altura": float(dados.get("altura", 1.0)),
			"modelo_por_codigo": String(dados.get("modelo_por_codigo", "")),
			"numeros": [
				[Textos.t("loja.ocupa"), Textos.t("loja.casas_lado", [tamanho.x, tamanho.y])],
				[Textos.t("loja.voce_tem"), Textos.t("loja.de_limite", [tem, int(dados.get("limite", 0))])],
			],
			"botao": _botao_da_compra(_fazenda.pode_comprar_objeto(tipo), preco, "loja.comprar_por", em_gemas),
		}
		if cerca:
			# Cerca: o que importa é o comprimento da peça e o XP da compra.
			var metros := float(_fazenda.regras_da_cerca(tipo)["comprimento"]) * _lado
			item["numeros"] = [
				[Textos.t("loja.comprimento"), Textos.t("loja.metros", String.num(metros, 1).replace(".", ","))],
				[Textos.t("loja.xp"), "+%d" % int(dados.get("xp", 0))],
				[Textos.t("loja.voce_tem"), Textos.t("loja.de_limite", [tem, int(dados.get("limite", 0))])],
			]
		if animal:
			# Animal: de quanto em quanto tempo escova e o que rende. O
			# potrinho não é vendido: nasce do garanhão.
			var producao: Dictionary = dados.get("producao", {})
			if not producao.is_empty():
				item["numeros"] = [
					[Textos.t("loja.escovar_a_cada"), _texto_de_horas_ou_dias(float(producao.get("intervalo_s", 0)))],
					[Textos.t("loja.rende"), Textos.t("loja.rende_valor", [int(producao.get("moedas", 0)), int(producao.get("xp", 0))])],
					[Textos.t("loja.voce_tem"), Textos.t("loja.de_limite", [tem, int(dados.get("limite", 0))])],
				]
			if bool(dados.get("so_nasce", false)):
				item["numeros"] = [
					[Textos.t("loja.potro_titulo"), Textos.t("loja.potro_info")],
					[Textos.t("loja.voce_tem"), Textos.t("loja.de_limite", [tem, int(dados.get("limite", 0))])],
				]
				item["botao"] = {"texto": Textos.t("loja.potro_info"), "ativo": false}
				item["preco"] = -1
				item["rodape"] = Textos.t("loja.potro_rodape")
		if tem > 0:
			item["selo"] = Textos.t("loja.selo_tem", tem)
		if com_obra:
			# Prédio com obra: custo para começar, nível, materiais de cada
			# etapa e o benefício de quando ficar pronto.
			item["numeros"] = [
				[Textos.t("loja.custo_inicial"), str(preco)],
				[Textos.t("loja.nivel"), str(int(dados.get("nivel_minimo", 1)))],
				[Textos.t("loja.voce_tem"), Textos.t("loja.de_limite", [tem, int(dados.get("limite", 0))])],
			]
			var linhas: Array = []
			var etapas := _fazenda.etapas_da_obra(tipo)
			for i in etapas.size():
				linhas.append(Textos.t("loja.etapa_linha", [i + 1, String(etapas[i].get("nome", "")), _materiais_por_extenso(etapas[i].get("materiais", {}))]))
			item["lista_titulo"] = Textos.t("loja.etapas_titulo")
			item["lista"] = linhas
			item["botao"] = _botao_da_compra(_fazenda.pode_pagar_obra(tipo), preco, "loja.iniciar_obra_por")
			for objeto: Dictionary in _fazenda.objetos():
				if String(objeto["tipo"]) == tipo and objeto.has("obra"):
					item["selo"] = Textos.t("loja.selo_em_obra")
		if guardados > 0:
			item["segundo_botao"] = {"texto": Textos.t("loja.por_no_terreno", guardados)}
		if animal:
			animais.append(item)
		else:
			(decoracoes if decoracao else construcoes).append(item)
	_hud.loja.definir_itens(ABA_CONSTRUCOES, construcoes)
	_hud.loja.definir_itens(ABA_ANIMAIS, animais)
	_hud.loja.definir_itens(ABA_DECORACAO, decoracoes)

	# Materiais de obra: um por toque aqui; a janela da obra compra o que falta.
	var usos := {}
	for tipo: String in _fazenda.tipos_de_objeto():
		for etapa: Dictionary in _fazenda.etapas_da_obra(tipo):
			for id: String in etapa.get("materiais", {}):
				if not usos.has(id):
					usos[id] = []
				if not (usos[id] as Array).has(_nome_do_objeto(tipo).to_lower()):
					(usos[id] as Array).append(_nome_do_objeto(tipo).to_lower())
	var materiais: Array = []
	for id: String in _fazenda.ids_dos_materiais():
		var dados := _fazenda.dados_do_material(id)
		var em_gemas := int(dados.get("gemas", 0)) > 0
		var preco := int(dados.get("gemas", 0)) if em_gemas else int(dados.get("moedas", 0))
		var tem := _fazenda.quantos_materiais(id)
		var item := {
			"id": id, "nome": String(dados.get("nome", id)), "preco": preco, "gemas": em_gemas,
			"categoria": Textos.t("loja.categoria_material"),
			"descricao": Textos.t("loja.material_descricao", ", ".join(usos[id])) if usos.has(id) else Textos.t("loja.material_sem_uso"),
			"nivel_minimo": int(dados.get("nivel_minimo", 1)), "foto": _foto_do_material(id),
			"numeros": [[Textos.t("loja.voce_tem"), str(tem)]],
			"botao": _botao_da_compra(_fazenda.pode_comprar_material(id, 1), preco, "loja.comprar_por", em_gemas),
		}
		if tem > 0:
			item["selo"] = Textos.t("loja.selo_tem", tem)
		materiais.append(item)
	_hud.loja.definir_itens(ABA_MATERIAIS, materiais)

	var ferramentas: Array = []
	for id: String in _fazenda.ids_das_ferramentas():
		var dados := _fazenda.dados_da_ferramenta(id)
		var preco := int(dados.get("moedas", 0))
		var botao := _botao_da_compra(_fazenda.pode_comprar_ferramenta(id), preco)
		var item := {
			"id": id, "nome": String(dados.get("nome", id)), "preco": preco,
			"categoria": Textos.t("loja.categoria_ferramenta"), "descricao": String(dados.get("descricao", "")),
			"nivel_minimo": int(dados.get("nivel_minimo", 1)), "icone": String(dados.get("icone", "pa")),
			"botao": botao,
		}
		if _fazenda.tem_ferramenta(id):
			item["selo"] = Textos.t("loja.selo_comprada")
			item["botao"] = {"texto": Textos.t("loja.selo_comprada"), "ativo": false}
		ferramentas.append(item)
	_hud.loja.definir_itens(ABA_FERRAMENTAS, ferramentas)

	var area := _fazenda.casas_da_area()
	var estagio := _fazenda.nome_do_estagio(_fazenda.estagio_atual())
	var expansoes: Array = [{
		"id": ITEM_CASA, "nome": Textos.t("loja.casa_nome"), "preco": _fazenda.preco_da_casa(),
		"categoria": Textos.t("loja.categoria_casa"), "descricao": Textos.t("loja.casa_descricao"),
		"nivel_minimo": 1, "icone": "placa",
		"numeros": [[Textos.t("loja.sua_area"), Textos.t("loja.casas", area)], [Textos.t("loja.estagio"), estagio]],
		"botao": {"texto": Textos.t("loja.casa_botao"), "ativo": true},
	}]
	var blocos: Array = []
	for id in _fazenda.terrenos_a_venda():
		var consulta := _fazenda.pode_comprar_terreno(id, _relogio)
		if not consulta["ok"] and consulta["motivo"] == Farm.RECUSA_TERRENO_DISTANTE:
			continue
		var custo := _fazenda.custo_do_terreno(id)
		var casas := _fazenda.retangulo_do_terreno(id)
		blocos.append({
			"id": id, "nome": _fazenda.nome_do_terreno(id), "preco": int(custo["moedas"]),
			"categoria": _fazenda.nome_do_estagio(_fazenda.estagio_do_terreno(id)),
			"descricao": Textos.t("loja.bloco_descricao", int(_config.get("territorio", {}).get("desconto_do_bloco_pct", 0))),
			"nivel_minimo": int(custo["nivel"]), "icone": "placa",
			"numeros": [[Textos.t("loja.tamanho"), Textos.t("loja.casas_lado", [casas.size.x, casas.size.y])], [Textos.t("loja.casas_novas"), str(int(custo["casas"]))]],
			"botao": _botao_da_compra(consulta, int(custo["moedas"])),
		})
	blocos.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["preco"]) < int(b["preco"]))
	expansoes.append_array(blocos)
	_hud.loja.definir_itens(ABA_EXPANSOES, expansoes)


## O botão de comprar de um item, a partir da consulta às regras.
## "4 h" até um dia; dali em diante "3 dias".
func _texto_de_horas_ou_dias(segundos: float) -> String:
	var horas := roundi(segundos / 3600.0)
	if horas >= 24 and horas % 24 == 0:
		var dias := horas / 24
		return Textos.t("loja.um_dia") if dias == 1 else Textos.t("loja.dias", dias)
	return Textos.t("loja.horas", horas)


func _botao_da_compra(consulta: Dictionary, preco: int, texto: String = "loja.comprar_por", em_gemas: bool = false) -> Dictionary:
	if consulta["ok"]:
		return {"texto": Textos.t(texto, preco), "ativo": true, "moeda": true, "gemas": em_gemas}
	match String(consulta.get("motivo", "")):
		Farm.RECUSA_SEM_GEMAS:
			return {"texto": Textos.t("loja.faltam_gemas", int(consulta.get("falta", 0))), "ativo": false}
		Farm.RECUSA_SEM_MOEDAS:
			return {"texto": Textos.t("loja.faltam", _moedas_por_extenso(int(consulta.get("falta", 0)))), "ativo": false}
		Farm.RECUSA_LIMITE_ATINGIDO:
			return {"texto": Textos.t("loja.limite", int(consulta.get("limite", 1))), "ativo": false}
		Farm.RECUSA_NIVEL_BAIXO:
			return {"texto": Textos.t("loja.libera_no_nivel", int(consulta.get("nivel", 1))), "ativo": false}
	return {"texto": _texto_da_recusa(consulta), "ativo": false}


func _ao_pedir_item(aba: String, id: String) -> void:
	match aba:
		ABA_MATERIAIS:
			_ao_pedir_comprar_material(id, 1)
		ABA_CONSTRUCOES, ABA_DECORACAO, ABA_ANIMAIS:
			if _fazenda.tem_obra(id):
				# Prédio com obra: nada é cobrado aqui. O jogador escolhe o
				# lugar e confirma; sair da escolha não custa nada.
				var consulta := _fazenda.pode_pagar_obra(id)
				if not consulta["ok"]:
					_hud.mostrar_aviso(_texto_da_recusa(consulta))
					return
				_largar_semente_da_compra()
				_hud.loja.fechar()
				_por_na_mao(id, 0, SEM_CASA, true)
				return
			var id_op := _novo_id()
			var resultado := _fazenda.comprar_objeto(id, _relogio, id_op)
			if not resultado["ok"]:
				_hud.mostrar_aviso(_texto_da_recusa(resultado))
				return
			_enviar(Operacoes.COMPRAR_OBJETO, {"objeto": id}, id_op)
			Som.tocar("comprar")
			if int(resultado.get("niveis_ganhos", 0)) > 0:
				_celebrar_nivel()
			_salvar()
			# O item comprado já vem para a mão: o jogador escolhe onde pôr.
			_largar_semente_da_compra()
			_hud.loja.fechar()
			_por_na_mao(id, 0, SEM_CASA)
		ABA_FERRAMENTAS:
			var id_op := _novo_id()
			var resultado := _fazenda.comprar_ferramenta(id, _relogio, id_op)
			if not resultado["ok"]:
				_hud.mostrar_aviso(_texto_da_recusa(resultado))
				return
			_enviar(Operacoes.COMPRAR_FERRAMENTA, {"ferramenta": id}, id_op)
			Som.tocar("comprar")
			_hud.mostrar_aviso(Textos.t("avisos.ferramenta_comprada", String(_fazenda.dados_da_ferramenta(id).get("nome", id))))
			_atualizar_interface()
			_salvar()
		ABA_EXPANSOES:
			_largar_semente_da_compra()
			_hud.loja.fechar()
			if id == ITEM_CASA:
				_entrar_na_compra_de_casa()
			else:
				_comprar_terreno(id)


func _ao_pedir_colocar(id: String) -> void:
	if _fazenda.quantos_guardados(id) <= 0:
		return
	_largar_semente_da_compra()
	_hud.loja.fechar()
	_por_na_mao(id, 0, SEM_CASA)


# --- Missões, conquistas e meta da semana ---

func _abrir_missoes() -> void:
	if not _visita.is_empty():
		return
	_escolher_ferramenta(Ferramenta.NENHUMA)
	_hud.loja.fechar()
	_hud.deposito.fechar()
	_fazenda.renovar_missoes(_relogio)
	_atualizar_interface()
	_hud.missoes.abrir()
	_buscar_meta()


func _atualizar_missoes() -> void:
	var minha := _fazenda_do_jogador()
	var periodos := {}
	for tipo in Missoes.TIPOS:
		var lista: Array = []
		for missao: Dictionary in minha.missoes_do_periodo(tipo):
			var item := missao.duplicate()
			item["texto"] = _texto_da_missao(tipo, missao)
			lista.append(item)
		periodos[tipo] = {"falta_s": maxf(0.0, minha.fim_do_periodo(tipo) - _relogio), "lista": lista}
	var conquistas: Array = []
	for conquista: Dictionary in minha.situacao_das_conquistas():
		var item := conquista.duplicate()
		var texto := String(item.get("texto", ""))
		item["texto"] = texto % int(item.get("alvo", 0)) if texto.contains("%d") else texto
		conquistas.append(item)
	_hud.missoes.atualizar(periodos, conquistas)


## O texto de uma missão vem do modelo dela em data/missoes.json.
func _texto_da_missao(tipo: String, missao: Dictionary) -> String:
	var regras: Dictionary = _config.get("missoes", {})
	var periodos: Dictionary = regras.get("periodos", {})
	var periodo: Dictionary = periodos.get(tipo, {})
	for modelo: Variant in periodo.get("modelos", []):
		if typeof(modelo) == TYPE_DICTIONARY and String(modelo.get("id", "")) == String(missao.get("id", "")):
			var texto := String(modelo.get("texto", ""))
			return texto % int(missao.get("alvo", 0)) if texto.contains("%d") else texto
	return String(missao.get("id", ""))


func _ao_pedir_missao(periodo: String, id: String) -> void:
	var id_op := _novo_id()
	var resultado := _fazenda.resgatar_missao(periodo, id, _relogio, id_op)
	if not resultado["ok"]:
		_hud.mostrar_aviso(_texto_da_recusa(resultado))
		return
	_enviar(Operacoes.RESGATAR_MISSAO, {"periodo": periodo, "missao": id}, id_op)
	_mostrar_premio(resultado)


func _ao_pedir_conquista(id: String) -> void:
	var id_op := _novo_id()
	var resultado := _fazenda.resgatar_conquista(id, _relogio, id_op)
	if not resultado["ok"]:
		_hud.mostrar_aviso(_texto_da_recusa(resultado))
		return
	_enviar(Operacoes.RESGATAR_CONQUISTA, {"conquista": id}, id_op)
	_mostrar_premio(resultado)


func _mostrar_premio(resultado: Dictionary) -> void:
	Som.tocar("recompensa")
	_hud.mostrar_aviso(Textos.t("avisos.premio", [_moedas_por_extenso(int(resultado.get("moedas", 0))), int(resultado.get("xp", 0))]))
	_hud.voar(Estilo.icone("moeda"), _hud.missoes.get_global_rect().get_center(), "moedas", 6)
	_depois_de_ganhar(resultado)


## A meta da semana vive no servidor: soma o que o jogador e os amigos colheram.
func _buscar_meta() -> void:
	if _sinc == null:
		_hud.missoes.definir_meta({"estado": "sem_conexao"})
		return
	_hud.missoes.definir_meta({"estado": "carregando"})
	var resposta := await _chamar_servidor("meta_coletiva")
	if not resposta.get("ok", false):
		_hud.missoes.definir_meta({"estado": "sem_conexao"})
		return
	var meta := resposta.duplicate()
	var regras: Dictionary = (_config.get("missoes", {}) as Dictionary).get("meta_coletiva", {})
	var texto := String(regras.get("texto", ""))
	meta["estado"] = "ok"
	meta["texto"] = texto % int(meta.get("alvo", 0)) if texto.contains("%d") else texto
	meta["falta_s"] = maxf(0.0, float(meta.get("fim", 0.0)) - float(meta.get("agora", _relogio)))
	_hud.missoes.definir_meta(meta)


func _ao_pedir_meta() -> void:
	var resultado := await _operacao_social("resgatar_meta", {})
	if not resultado.get("ok", false):
		_hud.mostrar_aviso(_texto_social(resultado))
		return
	_hud.mostrar_aviso(Textos.t("avisos.premio", [_moedas_por_extenso(int(resultado.get("moedas", 0))), int(resultado.get("xp", 0))]))
	_hud.voar(Estilo.icone("moeda"), _hud.missoes.get_global_rect().get_center(), "moedas", 8)
	# As moedas e o XP chegam com a próxima conferência.
	_mudanca_esperada = true
	if _sinc != null:
		_sinc.conferir_agora()
	_buscar_meta()


# --- Cenário do estágio ---

## O mato em volta recua a cada estágio: fica fora do retângulo do estágio
## seguinte ao que o jogador já alcançou, e muda de cara em cada um.
func _atualizar_cenario() -> void:
	if _cenario == null:
		return
	var estagio := _fazenda.estagio_atual()
	var terrenos := ",".join(_fazenda.terrenos_do_jogador())
	if terrenos == _terrenos_do_cenario:
		return
	_terrenos_do_cenario = terrenos
	var livre := _fazenda.limite_do_estagio(mini(estagio + 1, _fazenda.quantidade_de_estagios() - 1))
	if livre.size.x <= 0:
		livre = _fazenda.limites_do_mapa()
	var do_jogador: Array[Rect2] = []
	for id in _fazenda.terrenos_do_jogador():
		do_jogador.append(_em_metros(_fazenda.retangulo_do_terreno(id)))
	_cenario.montar(_em_metros(_fazenda.limites_do_mapa()), _em_metros(livre), estagio, do_jogador)


# --- Fotos para a loja ---

func _fotografar_tudo(culturas: Dictionary) -> void:
	# As construções primeiro: é uma foto só de cada, e as culturas demoram.
	# Quem tem foto pronta no projeto não passa pelo palco 3D.
	var fotografo: CropSnapshot = null
	for tipo: String in _fazenda.tipos_de_objeto():
		var foto := CropSnapshot.foto_pronta_do_objeto(tipo)
		if foto == null:
			if fotografo == null:
				fotografo = CropSnapshot.new()
				fotografo.name = "FotografoDeObjetos"
				add_child(fotografo)
			foto = await fotografo.fotografar_objeto(_fazenda.dados_do_objeto(tipo))
		if foto != null:
			_fotos_dos_objetos[tipo] = foto
	if fotografo != null:
		fotografo.queue_free()
	_atualizar_interface()
	await _fotografar_culturas(culturas)


# --- Demonstração ---

## Roteiro para gravar: três tiles onde o "jogador" escolhe, compra na loja,
## plantio, câmera e passeio enquanto o milho cresce, um tile movido com o que
## estava plantado, colheita e um tile excluído com confirmação.
func _rodar_demonstracao() -> void:
	var casas: Array[Vector2i] = [Vector2i(8, 8), Vector2i(12, 8), Vector2i(4, 16)]
	var destino := Vector2i(16, 16)

	await _esperar(1.5)
	_escolher_ferramenta(Ferramenta.TERRA)
	await _esperar(0.8)
	for casa in casas:
		await _focar(casa, 0.6)
		_pedir(ACAO_TERRA, casa)
	# Mostra o fantasma vermelho numa casa que já está na fila.
	await _focar(casas[1], 0.8)
	_tem_foco = false
	await _esperar_ficar_livre()
	_escolher_ferramenta(Ferramenta.NENHUMA)

	await _esperar(0.6)
	_abrir_loja()
	await _esperar(1.8)
	for i in 2:
		_hud.loja.definir_quantidade(_hud.loja.quantidade() + 1)
		await _esperar(0.5)
	await _esperar(0.9)
	_hud.loja.confirmar_compra()
	await _esperar(0.8)
	# A Feirinha fica aberta depois da compra; a demonstração fecha.
	_hud.loja.fechar()

	await _esperar(1.0)
	_escolher_ferramenta(Ferramenta.PLANTAR)
	await _esperar(0.6)
	for casa in casas:
		await _focar(casa, 0.5)
		_pedir(ACAO_PLANTAR, casa)
	_tem_foco = false
	await _esperar_ficar_livre()
	_escolher_ferramenta(Ferramenta.NENHUMA)

	# Enquanto cresce: gira, inclina, aproxima e passeia com o personagem.
	await _esperar(0.4)
	_suporte_da_camera.girar(deg_to_rad(60.0))
	await _esperar(1.2)
	_suporte_da_camera.inclinar(deg_to_rad(-18.0))
	await _esperar(1.0)
	_suporte_da_camera.aproximar(0.45)
	await _esperar(1.0)
	_entrada_da_demonstracao = Vector2(1.0, 0.0)
	await _esperar(1.3)
	_entrada_da_demonstracao = Vector2(0.0, 1.0)
	await _esperar(1.0)
	_entrada_da_demonstracao = Vector2.ZERO
	await _esperar(0.4)
	_suporte_da_camera.centralizar()
	await _esperar(1.4)

	# Mover: o tile vai para outra casa com o milho que já estava crescendo.
	_escolher_ferramenta(Ferramenta.MOVER)
	await _focar(casas[2], 0.9)
	_ao_tocar_para_mover()
	await _focar(destino, 1.0)
	_ao_tocar_para_mover()
	_tem_foco = false
	await _esperar_ficar_livre()
	_escolher_ferramenta(Ferramenta.NENHUMA)
	casas[2] = destino

	# Espera crescer: todas as casas maduras.
	while not casas.all(func(casa: Vector2i) -> bool: return _fazenda.esta_madura(casa, _relogio)):
		await get_tree().process_frame
	await _esperar(1.2)
	_escolher_ferramenta(Ferramenta.COLHER)
	for casa: Vector2i in [casas[0], casas[1]]:
		await _focar(casa, 0.5)
		_pedir(ACAO_COLHER, casa)
	_tem_foco = false
	await _esperar_ficar_livre()
	_escolher_ferramenta(Ferramenta.NENHUMA)

	# Vender: abre o depósito e vende tudo de uma vez.
	await _esperar(1.2)
	_abrir_deposito()
	await _esperar(1.8)
	_hud.deposito.vender_tudo()
	await _esperar(1.6)
	_hud.deposito.fechar()
	await _esperar(0.6)

	# Excluir: o tile que sobrou, ainda com milho, some de vez.
	await _esperar(0.5)
	_escolher_ferramenta(Ferramenta.EXCLUIR)
	await _focar(casas[2], 0.9)
	_ao_tocar_para_excluir()
	await _esperar(2.4)
	_hud.responder_confirmacao(true)
	_tem_foco = false
	await _esperar_ficar_livre()
	_escolher_ferramenta(Ferramenta.NENHUMA)


## Leva o "mouse" da demonstração até a casa e espera.
func _focar(casa: Vector2i, segundos: float) -> void:
	_casa_em_foco = casa
	_unidade_em_foco = casa + _fazenda.tamanho_do_canteiro / 2
	var centro := _centro_da_casa(casa)
	_ponto_em_foco = Vector2(centro.x, centro.z)
	_tem_foco = true
	await _esperar(segundos)


func _esperar(segundos: float) -> void:
	await get_tree().create_timer(segundos).timeout


func _esperar_ficar_livre() -> void:
	while _ocupado():
		await get_tree().process_frame


# --- Barrinha do celular (Vitor, 2026-12-11) ---

## "objeto" quando o toque vai pôr no terreno algo NOVO (decoração, obra ou
## cerca comprada ou tirada dos guardados), que é quando a barrinha aparece.
## Arar e mover (objeto, cerca, celeiro, canteiro) seguem direto no toque
## (Vitor, 2026-12-11). Vazio se nada.
func _colocacao_em_andamento(_ponto_da_tela: Vector2) -> String:
	if not _visita.is_empty() or _na_mao.is_empty():
		return ""
	if bool(_na_mao.get("cerca", false)):
		return "objeto" if _na_mao.get("cerca_de", Cercas.SEM_CERCA) == Cercas.SEM_CERCA else ""
	return "objeto" if _na_mao["de"] == SEM_CASA else ""


## No toque, em vez de colocar na hora, deixa o fantasma onde o dedo tocou e
## abre a barrinha. Tocar de novo com ela aberta leva o fantasma para lá.
func _talvez_abrir_barrinha(ponto_da_tela: Vector2) -> bool:
	if _confirmando_lugar or not _clique_por_toque:
		return false
	var qual := _colocacao_em_andamento(ponto_da_tela)
	if qual == "" and not _lugar_pendente:
		return false
	if qual == "":
		_fechar_barrinha()
		return false
	_chao_pendente = _ponto_no_chao(ponto_da_tela)
	_lugar_pendente = true
	_tipo_pendente = qual
	_hud.fechar_menu_de_acoes()
	_hud.mostrar_barrinha(_topo_do_fantasma_na_tela(), qual == "objeto")
	return true


## Todo quadro, com a barrinha aberta: o fantasma fica no ponto do chão
## escolhido (a câmera pode andar) e a barrinha segue em cima dele.
func _acompanhar_lugar_pendente() -> void:
	if not _lugar_pendente:
		return
	var ponto := _camera.unproject_position(_chao_pendente)
	if not _ainda_colocando() or _hud.tem_janela_aberta():
		_fechar_barrinha()
		return
	_atualizar_foco(ponto)
	_hud.posicionar_barrinha(_topo_do_fantasma_na_tela())


## O que abriu a barrinha continua na mão?
func _ainda_colocando() -> bool:
	if not _visita.is_empty():
		return false
	return _tipo_pendente == "objeto" and not _na_mao.is_empty()


func _topo_do_fantasma_na_tela() -> Vector2:
	var centro := _camera.unproject_position(_chao_pendente)
	if _fantasma == null or not _fantasma.visible:
		return centro - Vector2(0, 40)
	# O canto mais alto na tela do retângulo do fantasma.
	var meio := _fantasma.global_position
	var meia := Vector3(_fantasma.scale.x, 0, _fantasma.scale.z) * _tamanho * 0.5
	var mais_alto := centro.y
	for canto: Vector3 in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1)]:
		mais_alto = minf(mais_alto, _camera.unproject_position(meio + canto * meia).y)
	return Vector2(centro.x, mais_alto)


func _fechar_barrinha() -> void:
	_lugar_pendente = false
	_arrastando_fantasma = false
	if _hud != null:
		_hud.esconder_barrinha()


## ✓: coloca no lugar do fantasma, pelo mesmo caminho do toque de sempre.
func _confirmar_lugar() -> void:
	if not _lugar_pendente:
		return
	var ponto := _camera.unproject_position(_chao_pendente)
	_fechar_barrinha()
	_confirmando_lugar = true
	_atualizar_foco(ponto)
	_ao_tocar(ponto)
	_confirmando_lugar = false


## ✗: desiste. Larga o que estava na mão, como o Esc.
func _cancelar_lugar() -> void:
	_fechar_barrinha()
	_escolher_ferramenta(Ferramenta.NENHUMA)
