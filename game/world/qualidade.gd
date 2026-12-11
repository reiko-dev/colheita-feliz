class_name Qualidade
extends Node
## Qualidade gráfica: escolhe sozinha o que o aparelho aguenta e ajusta a
## resolução do 3D enquanto o jogo roda, para segurar os quadros por segundo.
##
## O que pesa num celular fraco, na ordem: a quantidade de pixels do 3D (o
## navegador entrega a tela na resolução cheia do aparelho, duas ou três vezes
## a de um monitor comum), a suavização de serrilhado (MSAA) e a sombra do
## sol. Cada nível limita essas três coisas. A interface (2D) continua sempre
## na resolução cheia, então os textos e botões não perdem nitidez.
##
## No modo automático o nível inicial sai do aparelho (placa de vídeo, núcleos
## e memória). Depois disso a resolução do 3D desce quando o jogo fica abaixo
## de `QPS_BAIXO` e volta a subir quando sobra folga. Se nem na resolução
## mínima do nível o jogo anda, o nível desce.

signal mudou

enum Nivel { BAIXA, MEDIA, ALTA }

## Valor guardado quando o jogador deixa o jogo escolher.
const AUTOMATICA := -1
const SECAO := "graficos"
const CHAVE_DO_NIVEL := "qualidade"
const CHAVE_DO_PAINEL := "desempenho"
## O nível a que o modo automático chegou neste aparelho, para a próxima
## abertura já começar nele.
## A versão 1 ("medido") rebaixava o computador até o nível baixo numa
## fazenda pesada e guardava isso para sempre: o que ficou guardado é ignorado.
const CHAVE_DO_MEDIDO := "medido_2"
## No computador o 3D nunca fica com menos pontos que a janela tem (um ponto
## do 3D por ponto lógico da tela) nem abaixo desta fração da resolução cheia.
## Menos que isso, numa tela grande, aparece borrado e serrilhado.
const ESCALA_MINIMA_NO_COMPUTADOR := 0.75
## Limite de pixels do 3D no computador, por nível (o da tabela é o do celular).
const PIXELS_NO_COMPUTADOR := {Nivel.BAIXA: 2100000.0, Nivel.MEDIA: 4200000.0, Nivel.ALTA: 8400000.0}

## Por nível: quantos pixels o 3D pode ter, a menor escala a que a resolução
## dinâmica desce, a suavização, o lado do mapa de sombra, o filtro da sombra
## e a partir de quantos pixels de erro o motor troca a malha pela simplificada.
const NIVEIS := {
	Nivel.BAIXA: {
		"pixels": 900000.0, "escala_minima": 0.7, "msaa": Viewport.MSAA_DISABLED,
		"sombra": 1024, "filtro": RenderingServer.SHADOW_QUALITY_HARD, "lod": 2.0,
		"sombra_das_plantas": 28.0, "vento_das_plantas": 35.0,
		"pecas_de_longe": 110.0,
	},
	Nivel.MEDIA: {
		"pixels": 1600000.0, "escala_minima": 0.75, "msaa": Viewport.MSAA_2X,
		"sombra": 2048, "filtro": RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, "lod": 1.25,
		"sombra_das_plantas": 45.0, "vento_das_plantas": 50.0,
		"pecas_de_longe": 140.0,
	},
	Nivel.ALTA: {
		"pixels": 3800000.0, "escala_minima": 0.8, "msaa": Viewport.MSAA_4X,
		"sombra": 4096, "filtro": RenderingServer.SHADOW_QUALITY_SOFT_LOW, "lod": 1.0,
		"sombra_das_plantas": 55.0, "vento_das_plantas": 60.0,
		"pecas_de_longe": 170.0,
	},
}

## Abaixo disto, por `JANELAS_PARA_DESCER` segundos seguidos, a resolução desce.
const QPS_BAIXO := 45.0
## Acima disto, por `JANELAS_PARA_SUBIR` segundos seguidos, ela tenta subir.
const QPS_BOM := 57.0
const JANELAS_PARA_DESCER := 2
const JANELAS_PARA_SUBIR := 8
const PASSO_PARA_BAIXO := 0.85
const PASSO_PARA_CIMA := 1.1
## Depois de abrir o jogo, as fotos e os shaders ainda estão sendo preparados:
## a medição só começa a valer passado este tempo.
const ESPERA_INICIAL_S := 6.0
## Um quadro mais longo que isto é um tranco (janela abrindo, shader novo) e
## não diz nada sobre a resolução: o segundo em que ele caiu não conta.
const TRANCO_S := 0.25
## Se baixar a resolução duas vezes não melhorou os quadros em pelo menos
## isto, o gargalo não é a quantidade de pixels (navegador limitado a 30
## quadros, processador ocupado): a resolução volta e fica quieta um tempo.
const GANHO_MINIMO := 1.08
const DESCANSO_SEM_GANHO_S := 90.0

## Placas que não aguentam mais que o nível baixo.
const PLACAS_FRACAS := [
	"swiftshader", "llvmpipe", "software", "powervr", "videocore", "sgx",
	"mali-4", "mali-t", "mali-g3", "mali-g51", "mali-g52", "mali-g57",
	"adreno (tm) 3", "adreno (tm) 4", "adreno (tm) 5", "adreno (tm) 60", "adreno (tm) 61",
	"intel(r) hd graphics", "intel hd graphics",
]
## Placas integradas de computador: nível médio.
const PLACAS_MEDIAS := ["intel", "uhd graphics", "iris", "radeon(tm) graphics", "radeon graphics", "vega"]
## Celulares topo de linha: podem ir no nível alto.
const PLACAS_FORTES_DE_CELULAR := ["adreno (tm) 73", "adreno (tm) 74", "adreno (tm) 75", "adreno (tm) 8", "mali-g71", "mali-g72", "mali-g9", "immortalis", "xclipse"]

## O que o jogador escolheu: AUTOMATICA ou um Nivel.
var escolha := AUTOMATICA
## O nível em uso agora.
var nivel := Nivel.ALTA
## Desligada nos testes e nas fotos: a imagem não muda sozinha.
var dinamica := true
var painel_ligado := false

var _tela: Viewport
## Verdadeiro quando o nível veio de uma medição guardada neste aparelho.
var _medido := false
## Celular ou computador, e a densidade da tela: mudam os limites de resolução.
## Variáveis para os testes poderem simular os dois.
var em_celular := aparelho_e_celular()
var pontos_por_ponto_logico := pontos_por_ponto_logico_do_aparelho()
var _caminho := ""
## Parte da escala que a resolução dinâmica controla (1 = o teto do nível).
var _fator := 1.0
var _tempo := 0.0
var _quadros := 0
var _teve_tranco := false
var _idade := 0.0
var _janelas_baixas := 0
var _janelas_boas := 0
var _espera_para_subir := JANELAS_PARA_SUBIR
var _qps := 0.0
## Quadros por segundo e fator de quando a descida começou, e quantos passos
## ela já deu, para saber se baixar a resolução está adiantando.
var _qps_antes_de_descer := 0.0
var _fator_antes_de_descer := 1.0
var _descidas := 0
var _descanso := 0.0
var _painel: Label
var _camada: CanvasLayer


## `caminho` é o arquivo de opções do aparelho. `forcar` fixa um nível
## ("baixa", "media", "alta") sem olhar o arquivo, para testes e medições.
func _init(caminho: String = "", forcar: String = "") -> void:
	_caminho = caminho
	var arquivo := ConfigFile.new()
	if caminho != "" and arquivo.load(caminho) == OK:
		escolha = int(arquivo.get_value(SECAO, CHAVE_DO_NIVEL, AUTOMATICA))
		painel_ligado = bool(arquivo.get_value(SECAO, CHAVE_DO_PAINEL, false))
		if escolha == AUTOMATICA and arquivo.has_section_key(SECAO, CHAVE_DO_MEDIDO):
			nivel = clampi(int(arquivo.get_value(SECAO, CHAVE_DO_MEDIDO, Nivel.ALTA)), Nivel.BAIXA, Nivel.ALTA) as Nivel
			_medido = true
	if forcar != "":
		escolha = nivel_pelo_nome(forcar)
		dinamica = false
	if escolha != AUTOMATICA:
		nivel = clampi(escolha, Nivel.BAIXA, Nivel.ALTA) as Nivel


func _ready() -> void:
	_tela = get_viewport()
	_ler_endereco()
	if escolha == AUTOMATICA and not _medido:
		nivel = nivel_do_aparelho()
	_tela.size_changed.connect(_aplicar_escala)
	_aplicar()
	_mostrar_painel()


## Na Web, `?qualidade=baixa` (ou media, alta) e `?desempenho=1` no endereço
## valem para a visita, sem mexer no que está guardado. Serve para testar um
## nível num aparelho sem abrir as Opções.
func _ler_endereco() -> void:
	if not OS.has_feature("web"):
		return
	var busca := String(JavaScriptBridge.eval("window.location.search || ''", true))
	for parte in busca.trim_prefix("?").split("&", false):
		var par := parte.split("=")
		if par.size() < 2:
			continue
		if par[0] == "qualidade" and nivel_pelo_nome(par[1]) != AUTOMATICA:
			escolha = nivel_pelo_nome(par[1])
			nivel = escolha as Nivel
		elif par[0] == "desempenho":
			painel_ligado = par[1] != "0"


static func nivel_pelo_nome(nome: String) -> int:
	match nome.to_lower():
		"baixa", "0":
			return Nivel.BAIXA
		"media", "média", "1":
			return Nivel.MEDIA
		"alta", "2":
			return Nivel.ALTA
	return AUTOMATICA


static func nome_do_nivel(qual: int) -> String:
	match qual:
		Nivel.BAIXA:
			return "baixa"
		Nivel.MEDIA:
			return "media"
		Nivel.ALTA:
			return "alta"
	return "automatica"


## O nível de partida para um aparelho. `movel` diz se é celular ou tablet;
## `placa` é o nome da placa de vídeo; `nucleos` e `memoria_gb` valem 0 quando
## o aparelho não informa.
static func nivel_sugerido(movel: bool, placa: String, nucleos: int, memoria_gb: float) -> Nivel:
	var nome := placa.to_lower()
	for fraca: String in PLACAS_FRACAS:
		if nome.contains(fraca):
			return Nivel.BAIXA
	if movel:
		if (nucleos > 0 and nucleos <= 4) or (memoria_gb > 0.0 and memoria_gb <= 3.0):
			return Nivel.BAIXA
		for forte: String in PLACAS_FORTES_DE_CELULAR:
			if nome.contains(forte):
				return Nivel.ALTA
		return Nivel.MEDIA
	if nucleos > 0 and nucleos <= 2:
		return Nivel.BAIXA
	for media: String in PLACAS_MEDIAS:
		if nome.contains(media):
			return Nivel.MEDIA
	return Nivel.ALTA


static func aparelho_e_celular() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


## Quantos pontos da tela cabem num ponto lógico (2 numa tela Retina, 1,5 num
## Windows com escala de 150%).
static func pontos_por_ponto_logico_do_aparelho() -> float:
	if OS.has_feature("web"):
		var lido: Variant = JavaScriptBridge.eval("window.devicePixelRatio || 1", true)
		return maxf(float(lido) if lido != null else 1.0, 1.0)
	return maxf(DisplayServer.screen_get_scale(), 1.0)


## Lê o aparelho e devolve o nível de partida dele.
static func nivel_do_aparelho() -> Nivel:
	var movel := aparelho_e_celular()
	var nucleos := OS.get_processor_count()
	var memoria := 0.0
	if OS.has_feature("web"):
		# Só o Chrome informa a memória, e arredondada (no máximo 8).
		var lida: Variant = JavaScriptBridge.eval("navigator.deviceMemory || 0", true)
		memoria = float(lida) if lida != null else 0.0
	else:
		memoria = float(OS.get_memory_info().get("physical", 0)) / 1073741824.0
	return nivel_sugerido(movel, RenderingServer.get_video_adapter_name(), nucleos, memoria)


## O jogador escolheu nas Opções: AUTOMATICA ou um Nivel. Fica guardado.
func escolher(qual: int) -> void:
	escolha = qual if qual == AUTOMATICA else clampi(qual, Nivel.BAIXA, Nivel.ALTA)
	if escolha == AUTOMATICA:
		nivel = nivel_do_aparelho()
	else:
		nivel = escolha as Nivel
	_fator = 1.0
	_zerar_medicao()
	_guardar(CHAVE_DO_NIVEL, escolha)
	_apagar_medido()
	_aplicar()


func ligar_painel(ligado: bool) -> void:
	painel_ligado = ligado
	_guardar(CHAVE_DO_PAINEL, ligado)
	_mostrar_painel()


## A escala do 3D em uso (1 = a resolução cheia da tela).
func escala() -> float:
	return _tela.scaling_3d_scale if _tela != null else 1.0


func quadros_por_segundo() -> float:
	return _qps


func _guardar(chave: String, valor: Variant) -> void:
	if _caminho == "":
		return
	var arquivo := ConfigFile.new()
	arquivo.load(_caminho)
	arquivo.set_value(SECAO, chave, valor)
	arquivo.save(_caminho)


func _apagar_medido() -> void:
	if _caminho == "":
		return
	var arquivo := ConfigFile.new()
	if arquivo.load(_caminho) == OK and arquivo.has_section_key(SECAO, CHAVE_DO_MEDIDO):
		arquivo.erase_section_key(SECAO, CHAVE_DO_MEDIDO)
		arquivo.save(_caminho)


func _aplicar() -> void:
	if _tela == null:
		return
	var regra: Dictionary = NIVEIS[nivel]
	_tela.msaa_3d = regra["msaa"]
	if not em_celular and _tela.msaa_3d == Viewport.MSAA_DISABLED:
		# Numa tela grande o serrilhado aparece muito: o computador nunca
		# fica sem suavização.
		_tela.msaa_3d = Viewport.MSAA_2X
	_tela.mesh_lod_threshold = regra["lod"]
	RenderingServer.directional_shadow_atlas_set_size(int(regra["sombra"]), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(regra["filtro"])
	_aplicar_escala()
	mudou.emit()


## Até que distância da câmera (em metros) as plantas fazem sombra neste
## nível. Mais longe a sombra de cada pé tem um ou dois pontos da tela e custa
## desenhar a plantação inteira de novo.
func alcance_da_sombra_das_plantas() -> float:
	return float(NIVEIS[nivel]["sombra_das_plantas"])


## Até que distância da câmera as plantas balançam com o vento neste nível.
func alcance_do_vento_das_plantas() -> float:
	return float(NIVEIS[nivel]["vento_das_plantas"])


## A partir de que distância da câmera cada canteiro vira uma peça só.
func distancia_das_pecas_de_longe() -> float:
	return float(NIVEIS[nivel]["pecas_de_longe"])


## A conta da escala do 3D: o teto que cabe no limite de pixels, vezes o fator
## da resolução dinâmica, e no computador nunca abaixo do piso de nitidez.
static func escala_para(pixels: float, limite: float, fator: float, celular: bool, densidade: float) -> float:
	var teto := minf(1.0, sqrt(limite / maxf(pixels, 1.0)))
	var nova := clampf(teto * fator, 0.25, 1.0)
	if not celular:
		nova = maxf(nova, maxf(ESCALA_MINIMA_NO_COMPUTADOR, 1.0 / maxf(densidade, 1.0)))
	return nova


## A escala que deixa o 3D dentro do limite de pixels do nível, vezes o fator
## da resolução dinâmica.
func _aplicar_escala() -> void:
	if _tela == null:
		return
	var regra: Dictionary = NIVEIS[nivel]
	var tamanho := Vector2(_tela.get_visible_rect().size)
	if _tela is Window:
		tamanho = Vector2((_tela as Window).size)
	var pixels := maxf(tamanho.x * tamanho.y, 1.0)
	var limite := float(regra["pixels"]) if em_celular else float(PIXELS_NO_COMPUTADOR[nivel])
	var nova := escala_para(pixels, limite, _fator, em_celular, pontos_por_ponto_logico)
	# Em passos de 5%, para a tela não ser refeita por uma diferença mínima.
	nova = clampf(snappedf(nova, 0.05), 0.25, 1.0)
	if not is_equal_approx(_tela.scaling_3d_scale, nova):
		_tela.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		_tela.scaling_3d_scale = nova


func _zerar_medicao() -> void:
	_tempo = 0.0
	_quadros = 0
	_teve_tranco = false
	_janelas_baixas = 0
	_janelas_boas = 0
	_descidas = 0


func _process(delta: float) -> void:
	_idade += delta
	_tempo += delta
	_quadros += 1
	if delta > TRANCO_S:
		_teve_tranco = true
	if _tempo < 1.0:
		return
	var qps := float(_quadros) / _tempo
	var tranco := _teve_tranco
	_tempo = 0.0
	_quadros = 0
	_teve_tranco = false
	if not tranco:
		_qps = qps
	_atualizar_painel()
	if not dinamica or tranco or _idade < ESPERA_INICIAL_S:
		return
	# Janela sem foco ou aba escondida: o navegador segura os quadros de propósito.
	if not DisplayServer.window_is_focused():
		_janelas_baixas = 0
		_janelas_boas = 0
		return
	if _descanso > 0.0:
		_descanso -= 1.0
		return
	_ajustar(qps)


## Uma janela de um segundo foi medida: decide se a resolução desce ou sobe.
func _ajustar(qps: float) -> void:
	var regra: Dictionary = NIVEIS[nivel]
	var minimo := float(regra["escala_minima"])
	if qps < QPS_BAIXO:
		_janelas_boas = 0
		_janelas_baixas += 1
		if _janelas_baixas < JANELAS_PARA_DESCER:
			return
		_janelas_baixas = 0
		if _descidas == 0:
			_qps_antes_de_descer = qps
			_fator_antes_de_descer = _fator
		elif _descidas >= 2 and qps < _qps_antes_de_descer * GANHO_MINIMO:
			# Menos pixels não ajudou: devolve a nitidez e para de mexer.
			_fator = _fator_antes_de_descer
			_descidas = 0
			_descanso = DESCANSO_SEM_GANHO_S
			_aplicar_escala()
			return
		if _fator > minimo + 0.001:
			_fator = maxf(minimo, _fator * PASSO_PARA_BAIXO)
			_descidas += 1
			# Subir de novo fica mais difícil a cada queda: evita o vai e vem.
			_espera_para_subir = mini(_espera_para_subir * 2, 120)
			_aplicar_escala()
		elif escolha == AUTOMATICA and nivel > Nivel.BAIXA and em_celular:
			# Só o celular é rebaixado sozinho. No computador o nível fica o
			# que o aparelho sugere (ou o que o jogador escolher nas Opções).
			nivel = (nivel - 1) as Nivel
			_fator = 1.0
			_descidas = 0
			_guardar(CHAVE_DO_MEDIDO, nivel)
			_aplicar()
		return
	_janelas_baixas = 0
	if qps >= QPS_BOM:
		_descidas = 0
		_janelas_boas += 1
		if _janelas_boas >= _espera_para_subir and _fator < 1.0:
			_janelas_boas = 0
			_fator = minf(1.0, _fator * PASSO_PARA_CIMA)
			_aplicar_escala()
	else:
		_janelas_boas = 0


# --- Painel de desempenho ---

func _mostrar_painel() -> void:
	if not painel_ligado:
		if _camada != null:
			_camada.queue_free()
			_camada = null
			_painel = null
		return
	if _camada != null:
		return
	_camada = CanvasLayer.new()
	_camada.name = "PainelDeDesempenho"
	_camada.layer = 100
	add_child(_camada)
	_painel = Label.new()
	_painel.name = "Texto"
	_painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painel.add_theme_font_size_override("font_size", 14)
	_painel.add_theme_color_override("font_color", Color.WHITE)
	_painel.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	_painel.add_theme_constant_override("outline_size", 6)
	_painel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_painel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_painel.position += Vector2(8.0, -8.0)
	_camada.add_child(_painel)
	_atualizar_painel()


## O texto do painel: quadros por segundo, nível, resolução do 3D e o que o
## motor desenhou no último quadro.
## Linha a mais do painel, escrita por quem conhece a cena (zoom da câmera,
## estado das plantas).
var linha_da_cena := ""


func texto_do_painel() -> String:
	var tamanho := Vector2i.ZERO
	if _tela is Window:
		tamanho = (_tela as Window).size
	var modo := Textos.t("opcoes.qualidade_" + nome_do_nivel(nivel))
	if escolha == AUTOMATICA:
		modo += " (auto)"
	var texto := "%d qps · %s · 3D %d%% de %d×%d\n%d chamadas · %d mil triângulos · %s" % [
		roundi(_qps), modo, roundi(escala() * 100.0), tamanho.x, tamanho.y,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		roundi(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
		RenderingServer.get_video_adapter_name(),
	]
	if linha_da_cena != "":
		texto += "\n" + linha_da_cena
	return texto


func _atualizar_painel() -> void:
	if _painel != null:
		_painel.text = texto_do_painel()
