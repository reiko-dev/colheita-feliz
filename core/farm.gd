class_name Farm
extends RefCounted
## Estado e regras da fazenda. Sem nós, sem cena, sem relógio.
##
## A área jogável é uma grade de casas de 2 m, formada pela união dos terrenos
## que o jogador tem. Em cima dela, o chão é posicionado na grade fina (ver
## Grade): unidades de 0,5 m, 4×4 por casa. Canteiros (os "tiles" de terra),
## construções e o depósito são retângulos de unidades, guardados pelo canto
## (menor x, menor y), que precisam caber inteiros na área e sem sobrepor nada.
## Não existe lote pronto: cada canteiro é colocado pelo jogador onde ele
## quiser. Cada ação tem uma função que só
## consulta (`pode_...`) e outra que aplica. As duas devolvem um dicionário com
## "ok" e, na recusa, "motivo" (uma das constantes RECUSA_*).
## Todos os números de balanceamento vêm de data/.
##
## Este é o único lugar em que moedas, sementes, colheita e XP mudam.
## Toda operação que mexe neles aceita um id de operação (`id_op`): repetir o
## mesmo id não aplica nada de novo e devolve "repetida". Cada operação
## aplicada entra no histórico de transações.
##
## Quem chama informa o instante atual (`agora`, em segundos). O crescimento é
## sempre calculado a partir de instantes guardados, nunca de contadores em
## memória.

enum Estado { LIVRE, TERRA, PLANTADO }

const RECUSA_FORA_DA_AREA := "fora_da_area"
const RECUSA_CASA_OCUPADA := "casa_ocupada"
const RECUSA_SEM_MOEDAS := "sem_moedas"
const RECUSA_SEM_SEMENTE := "sem_semente"
const RECUSA_SEM_TERRA := "sem_terra"
const RECUSA_JA_PLANTADO := "ja_plantado"
const RECUSA_NADA_PLANTADO := "nada_plantado"
const RECUSA_AINDA_CRESCENDO := "ainda_crescendo"
const RECUSA_SEM_COLHEITA := "sem_colheita"
const RECUSA_QUANTIDADE_INVALIDA := "quantidade_invalida"
const RECUSA_CULTURA_DESCONHECIDA := "cultura_desconhecida"
const RECUSA_DEPOSITO_CHEIO := "deposito_cheio"
const RECUSA_NIVEL_BAIXO := "nivel_baixo"
const RECUSA_TERRENO_DESCONHECIDO := "terreno_desconhecido"
const RECUSA_TERRENO_JA_COMPRADO := "terreno_ja_comprado"
const RECUSA_TERRENO_DISTANTE := "terreno_distante"
const RECUSA_DEPOSITO_NO_MAXIMO := "deposito_no_maximo"
const RECUSA_FORA_DO_MAPA := "fora_do_mapa"
const RECUSA_OBJETO_DESCONHECIDO := "objeto_desconhecido"
const RECUSA_LIMITE_ATINGIDO := "limite_atingido"
const RECUSA_SEM_OBJETO := "sem_objeto"
const RECUSA_NADA_A_COLETAR := "nada_a_coletar"
const RECUSA_FERRAMENTA_DESCONHECIDA := "ferramenta_desconhecida"
const RECUSA_JA_TEM := "ja_tem"
const RECUSA_MISSAO_DESCONHECIDA := "missao_desconhecida"
const RECUSA_MISSAO_INCOMPLETA := "missao_incompleta"
const RECUSA_JA_RESGATADA := "ja_resgatada"
const RECUSA_CONQUISTA_DESCONHECIDA := "conquista_desconhecida"
const RECUSA_CONQUISTA_COMPLETA := "conquista_completa"
const RECUSA_PRECISA_DE_OBRA := "precisa_de_obra"
const RECUSA_SEM_OBRA := "sem_obra"
const RECUSA_EM_OBRA := "em_obra"
const RECUSA_OBRA_CONCLUIDA := "obra_concluida"
const RECUSA_ETAPA_ERRADA := "etapa_errada"
const RECUSA_SEM_MATERIAL := "sem_material"
const RECUSA_MATERIAL_DESCONHECIDO := "material_desconhecido"
const RECUSA_FORA_DO_PASSO := "fora_do_passo"
const RECUSA_CERCA_DE_OUTRO_MODELO := "cerca_de_outro_modelo"
const RECUSA_NAO_E_CERCA := "nao_e_cerca"
## O item não é vendido: só nasce (o potrinho do garanhão).
const RECUSA_SO_NASCE := "so_nasce"
const RECUSA_SEM_GEMAS := "sem_gemas"
const RECUSA_JA_ARADO := "ja_arado"
const RECUSA_PRECISA_ARAR := "precisa_arar"
const RECUSA_NAO_E_ABRIGO := "nao_e_abrigo"
const RECUSA_NAO_E_ANIMAL := "nao_e_animal"
const RECUSA_ABRIGO_CHEIO := "abrigo_cheio"
const RECUSA_ABRIGO_NAO_GUARDA := "abrigo_nao_guarda"
const RECUSA_NIVEL_MAXIMO := "nivel_maximo"

const TIPO_TILE := "tile"
const TIPO_COMPRA := "compra_semente"
const TIPO_PLANTIO := "plantio"
const TIPO_COLHEITA := "colheita"
const TIPO_VENDA := "venda"
const TIPO_EXPANSAO := "expansao"
const TIPO_MELHORIA := "melhoria_do_deposito"
const TIPO_OBJETO := "compra_objeto"
const TIPO_FERRAMENTA := "compra_ferramenta"
const TIPO_PRODUCAO := "producao"
const TIPO_MISSAO := "missao"
const TIPO_CONQUISTA := "conquista"
const TIPO_OBRA := "obra_iniciada"
const TIPO_ENTREGA := "entrega_de_material"
const TIPO_MATERIAL := "compra_material"
const TIPO_MELHORIA_DO_ABRIGO := "melhoria_do_abrigo"

## Quantas transações e ids de operação ficam guardados.
const LIMITE_DO_HISTORICO := 120
const LIMITE_DE_OPERACOES := 400
const ID_DO_TERRENO_INICIAL := "inicial"
## Uma casa comprada sozinha entra na lista de terrenos como "casa:x:y".
const PREFIXO_DA_CASA := "casa:"
const SEM_CASA := Vector2i(-9999, -9999)

## Tamanho do terreno inicial, em casas, que começa na casa (0, 0).
var colunas := 6
var linhas := 6
var moedas := 0
var gemas := 0
## Bônus da assinatura, em porcentagem, como o servidor manda no estado:
## deposito_pct, xp_pct, colheita_pct e producao_velocidade_pct. Quem decide
## se o jogador tem bônus é o servidor; aqui eles só entram nas contas, para o
## aparelho prever o mesmo resultado. Nenhum deles conta na Season.
var bonus: Dictionary = {}
var nivel := 1
## XP acumulado dentro do nível atual.
var xp := 0
## Sementes e colheita guardadas, por id de cultura.
var sementes: Dictionary = {}
var colheita: Dictionary = {}
## Quantos tiles já foram colocados na vida da fazenda. Só sobe.
var tiles_colocados := 0
## Unidades da grade fina em cada lado de uma casa.
var unidades_por_casa := Grade.UNIDADES_POR_CASA
## Unidades que um canteiro ocupa.
var tamanho_do_canteiro := Vector2i(Grade.UNIDADES_POR_CASA, Grade.UNIDADES_POR_CASA)
## Nível da construção do depósito. Começa em 1.
var nivel_do_deposito := 1
## Transações aplicadas, da mais antiga para a mais nova.
var historico: Array[Dictionary] = []
## Totais da vida da fazenda: moedas_ganhas, colheitas, unidades_colhidas,
## unidades_vendidas, sementes_compradas, plantios, colhidas_<cultura>,
## casas_compradas, objetos_comprados, producao_coletada, missoes_resgatadas.
var estatisticas: Dictionary = {}
## Construções e decorações compradas que não estão no terreno: tipo -> quantas.
var guardados: Dictionary = {}
## Materiais de obra do jogador: {"tabua": 4, "prego": 2}.
var materiais: Dictionary = {}
## Ids das ferramentas compradas (data/construcoes.json).
var ferramentas: Array[String] = []
## Missões do dia, da semana e do mês: tipo -> {"periodo", "fim", "lista"}.
var missoes: Dictionary = {}
## Quantos marcos de cada conquista já foram resgatados: id -> quantos.
var conquistas: Dictionary = {}

var _culturas: Dictionary = {}
var _economia: Dictionary = {}
var _expansao: Dictionary = {}
var _territorio: Dictionary = {}
var _construcoes: Dictionary = {}
var _regras_das_missoes: Dictionary = {}
var _posicionamento: Dictionary = {}
# Todas as casas da área do jogador: Vector2i -> true. Refeito quando a lista
# de terrenos muda.
var _area: Dictionary = {}
var _estagio_atual := 0
# Construções e decorações no terreno: canto em unidades (Vector2i) ->
# {"tipo", "rot", "desde"}.
var _objetos: Dictionary = {}
# Unidade -> canto do objeto que a ocupa.
var _casas_dos_objetos: Dictionary = {}
# Cercas do terreno, pela chave Vector3i(x, y, eixo) do nó de início (ver
# Cercas) -> {"tipo", "desde"}.
var _cercas: Dictionary = {}
# Aresta da grade (Vector3i, ver Cercas.arestas) -> chave da cerca que passa nela.
var _arestas_das_cercas: Dictionary = {}
# Canteiros, pelo canto em unidades:
# Vector2i -> {"estado": Estado, "cultura": String, "plantado_em": float}
# e, depois de uma colheita, "sem_arar": true até o canteiro ser arado de novo.
var _casas: Dictionary = {}
# Unidade -> canto do canteiro que a ocupa.
var _unidades_dos_canteiros: Dictionary = {}
# Ids dos terrenos que o jogador tem, na ordem da compra. O primeiro é o inicial.
var _terrenos: Array[String] = [ID_DO_TERRENO_INICIAL]
## Canto (menor x e menor y) da construção do depósito, em unidades.
var _canto_do_deposito := Vector2i.ZERO
# Ids de operação já aplicados, na ordem, para repetir sem efeito.
var _operacoes: Array[String] = []
var _operacoes_vistas: Dictionary = {}


## `config` tem o formato de data/jogo.json e `culturas` o de data/culturas.json.
## As chaves "construcoes" e "missoes" de `config` trazem data/construcoes.json
## e data/missoes.json (ver Regras.carregar). Sem elas, a fazenda não tem
## construções, ferramentas nem missões.
func _init(config: Dictionary = {}, culturas: Dictionary = {}) -> void:
	var area: Dictionary = config.get("area_jogavel", {})
	colunas = int(area.get("colunas", 6))
	linhas = int(area.get("linhas", 6))
	_economia = config.get("economia", {})
	_expansao = config.get("expansao", {})
	_territorio = config.get("territorio", {})
	_construcoes = config.get("construcoes", {})
	_regras_das_missoes = config.get("missoes", {})
	_posicionamento = config.get("posicionamento", {})
	var grade: Dictionary = config.get("grade", {})
	unidades_por_casa = maxi(1, int(grade.get("unidades_por_casa", Grade.UNIDADES_POR_CASA)))
	var canteiro: Variant = grade.get("canteiro", [unidades_por_casa, unidades_por_casa])
	if typeof(canteiro) == TYPE_ARRAY and (canteiro as Array).size() >= 2:
		tamanho_do_canteiro = Vector2i(maxi(1, int(canteiro[0])), maxi(1, int(canteiro[1])))
	moedas = int(_economia.get("moedas_iniciais", 0))
	gemas = int(_economia.get("gemas_iniciais", 0))
	_culturas = culturas
	var sementes_iniciais: Dictionary = _economia.get("sementes_iniciais", {})
	for cultura: String in sementes_iniciais:
		if _culturas.has(cultura):
			sementes[cultura] = maxi(0, int(sementes_iniciais[cultura]))
	_canto_do_deposito = _canto_inicial_do_deposito()
	_refazer_area()


# --- Área jogável e terrenos ---

func dentro_da_area(casa: Vector2i) -> bool:
	return _area.has(casa)


# --- Grade fina: onde as coisas ficam ---

## A casa que contém a unidade.
func casa_da_unidade(unidade: Vector2i) -> Vector2i:
	return Grade.casa_da_unidade(unidade, unidades_por_casa)


func unidade_na_area(unidade: Vector2i) -> bool:
	return _area.has(casa_da_unidade(unidade))


## Todas as unidades do retângulo ficam em casas da área.
func retangulo_na_area(retangulo: Rect2i) -> bool:
	if retangulo.size.x <= 0 or retangulo.size.y <= 0:
		return false
	var casas := Grade.casas_do_retangulo(retangulo, unidades_por_casa)
	for x in range(casas.position.x, casas.end.x):
		for y in range(casas.position.y, casas.end.y):
			if not _area.has(Vector2i(x, y)):
				return false
	return true


## Unidades do canteiro com o canto em `canto`.
func retangulo_do_canteiro(canto: Vector2i) -> Rect2i:
	return Rect2i(canto, tamanho_do_canteiro)


## Canto do canteiro que ocupa a unidade, ou SEM_CASA.
func canteiro_em(unidade: Vector2i) -> Vector2i:
	return _unidades_dos_canteiros.get(unidade, SEM_CASA)


## Verdadeiro se há algo (canteiro, construção ou depósito) na unidade.
func unidade_ocupada(unidade: Vector2i) -> bool:
	return _unidades_dos_canteiros.has(unidade) or _casas_dos_objetos.has(unidade) or casa_e_do_deposito(unidade)


## De quantas em quantas unidades o canto pode ficar. `tipo` é "canteiro",
## "deposito" ou o id de uma construção. Nunca menos que o passo mínimo do
## jogo (posicionamento.passo_minimo), que serve para voltar atrás sem
## publicar um cliente novo.
func passo_de(tipo: String) -> int:
	var passo := 1
	match tipo:
		"canteiro", "deposito":
			var regra: Variant = _posicionamento.get(tipo, {})
			if typeof(regra) == TYPE_DICTIONARY:
				passo = int((regra as Dictionary).get("passo", 1))
		_:
			passo = int(dados_do_objeto(tipo).get("passo", 1))
	return maxi(maxi(1, passo), maxi(1, int(_posicionamento.get("passo_minimo", 1))))


## As regras de posicionamento de data/jogo.json (passo, ímã).
func posicionamento() -> Dictionary:
	return _posicionamento


## Os retângulos (em unidades) dos canteiros, construções e do depósito que
## cruzam `area`. O canteiro ou a construção com o canto em `ignorar` fica de
## fora (é o que está sendo movido), e o depósito com `ignorar_deposito`.
func retangulos_perto(area: Rect2i, ignorar: Vector2i = SEM_CASA, ignorar_deposito: bool = false) -> Array[Rect2i]:
	var lista: Array[Rect2i] = []
	for canto: Vector2i in _casas:
		var retangulo := retangulo_do_canteiro(canto)
		if canto != ignorar and retangulo.intersects(area):
			lista.append(retangulo)
	for canto: Vector2i in _objetos:
		var dados: Dictionary = _objetos[canto]
		var retangulo := Rect2i(canto, tamanho_do_objeto(String(dados["tipo"]), int(dados["rot"])))
		if canto != ignorar and retangulo.intersects(area):
			lista.append(retangulo)
	if not ignorar_deposito and deposito_ocupa_casas() and retangulo_do_deposito().intersects(area):
		lista.append(retangulo_do_deposito())
	return lista


## '' se o retângulo cabe livre, ou o motivo: fora_da_area quando alguma
## unidade sai da área, casa_ocupada quando alguma já tem algo. Os `ignorar_*`
## dizem o que não conta como ocupação (a própria coisa, ao mover).
func motivo_do_lugar(retangulo: Rect2i, ignorar_canteiro: Vector2i = SEM_CASA, ignorar_objeto: Vector2i = SEM_CASA, ignorar_deposito: bool = false) -> String:
	if not retangulo_na_area(retangulo):
		return RECUSA_FORA_DA_AREA
	if not ignorar_deposito and deposito_ocupa_casas() and retangulo.intersects(retangulo_do_deposito()):
		return RECUSA_CASA_OCUPADA
	for x in range(retangulo.position.x, retangulo.end.x):
		for y in range(retangulo.position.y, retangulo.end.y):
			var unidade := Vector2i(x, y)
			var canteiro: Vector2i = _unidades_dos_canteiros.get(unidade, SEM_CASA)
			if canteiro != SEM_CASA and canteiro != ignorar_canteiro:
				return RECUSA_CASA_OCUPADA
			var objeto: Vector2i = _casas_dos_objetos.get(unidade, SEM_CASA)
			if objeto != SEM_CASA and objeto != ignorar_objeto:
				return RECUSA_CASA_OCUPADA
	# Cerca que corta o retângulo por dentro (não na borda) também ocupa.
	if not _arestas_das_cercas.is_empty() and Cercas.corta_retangulo(retangulo, _arestas_das_cercas):
		return RECUSA_CASA_OCUPADA
	return ""


func _marcar_canteiro(canto: Vector2i) -> void:
	var retangulo := retangulo_do_canteiro(canto)
	for x in range(retangulo.position.x, retangulo.end.x):
		for y in range(retangulo.position.y, retangulo.end.y):
			_unidades_dos_canteiros[Vector2i(x, y)] = canto


func _desmarcar_canteiro(canto: Vector2i) -> void:
	var retangulo := retangulo_do_canteiro(canto)
	for x in range(retangulo.position.x, retangulo.end.x):
		for y in range(retangulo.position.y, retangulo.end.y):
			if _unidades_dos_canteiros.get(Vector2i(x, y), SEM_CASA) == canto:
				_unidades_dos_canteiros.erase(Vector2i(x, y))


## Quantas casas a área do jogador tem.
func casas_da_area() -> int:
	return _area.size()


## Id de terreno de uma casa comprada sozinha.
static func id_da_casa(casa: Vector2i) -> String:
	return "%s%d:%d" % [PREFIXO_DA_CASA, casa.x, casa.y]


## A casa de um id "casa:x:y", ou SEM_CASA se o id não é de casa.
static func casa_do_id(id: String) -> Vector2i:
	if not id.begins_with(PREFIXO_DA_CASA):
		return SEM_CASA
	var partes := id.trim_prefix(PREFIXO_DA_CASA).split(":")
	if partes.size() != 2 or not partes[0].is_valid_int() or not partes[1].is_valid_int():
		return SEM_CASA
	return Vector2i(int(partes[0]), int(partes[1]))


## Casas do terreno: posição do canto e tamanho. Vazio se o id não existe.
func retangulo_do_terreno(id: String) -> Rect2i:
	if id == ID_DO_TERRENO_INICIAL:
		return Rect2i(0, 0, colunas, linhas)
	var sozinha := casa_do_id(id)
	if sozinha != SEM_CASA:
		return Rect2i(sozinha, Vector2i.ONE)
	var definicao := _definicao_do_terreno(id)
	if definicao.is_empty():
		return Rect2i()
	var origem: Array = definicao.get("origem", [0, 0])
	return Rect2i(int(origem[0]), int(origem[1]), int(definicao.get("colunas", 0)), int(definicao.get("linhas", 0)))


func terrenos_do_jogador() -> Array[String]:
	return _terrenos.duplicate()


## Ids dos terrenos que ainda podem ser comprados, na ordem de data/jogo.json.
func terrenos_a_venda() -> Array[String]:
	var lista: Array[String] = []
	var definicoes: Array = _expansao.get("terrenos", [])
	for definicao: Dictionary in definicoes:
		var id := String(definicao.get("id", ""))
		if id != "" and not _terrenos.has(id) and _casas_livres_do_terreno(id) > 0:
			lista.append(id)
	return lista


func nome_do_terreno(id: String) -> String:
	return String(_definicao_do_terreno(id).get("nome", id))


## Retângulo que cobre todos os terrenos, comprados ou não: o limite do
## último estágio, ou a união dos terrenos quando não há estágios.
func limites_do_mapa() -> Rect2i:
	var limites := retangulo_do_terreno(ID_DO_TERRENO_INICIAL)
	var estagios := _estagios()
	if not estagios.is_empty():
		return limites.merge(_limite_do_estagio(estagios.size() - 1))
	var definicoes: Array = _expansao.get("terrenos", [])
	for definicao: Dictionary in definicoes:
		limites = limites.merge(retangulo_do_terreno(String(definicao.get("id", ""))))
	return limites


## Retângulo que cobre os terrenos do jogador.
func limites_da_area() -> Rect2i:
	var limites := retangulo_do_terreno(ID_DO_TERRENO_INICIAL)
	for id in _terrenos:
		limites = limites.merge(retangulo_do_terreno(id))
	return limites


# --- Estágios do território ---

## Os estágios de data/jogo.json, do quintal à grande fazenda. Cada um tem
## "id", "nome", "limite" ([x, y, colunas, linhas]) e "nivel_minimo".
func _estagios() -> Array:
	var lista: Variant = _territorio.get("estagios", [])
	return lista if typeof(lista) == TYPE_ARRAY else []


func quantidade_de_estagios() -> int:
	return _estagios().size()


func _limite_do_estagio(indice: int) -> Rect2i:
	var estagios := _estagios()
	if indice < 0 or indice >= estagios.size():
		return Rect2i()
	var limite: Variant = (estagios[indice] as Dictionary).get("limite", [])
	if typeof(limite) != TYPE_ARRAY or (limite as Array).size() < 4:
		return Rect2i()
	return Rect2i(int(limite[0]), int(limite[1]), int(limite[2]), int(limite[3]))


## Índice (a partir de 0) do estágio a que a casa pertence: o primeiro cujo
## limite a contém. -1 se a casa fica fora do mapa.
func estagio_da_casa(casa: Vector2i) -> int:
	var estagios := _estagios()
	for i in estagios.size():
		if _limite_do_estagio(i).has_point(casa):
			return i
	return -1


## Casas do estágio: do canto do limite até o fim dele. Vazio se não existe.
func limite_do_estagio(indice: int) -> Rect2i:
	return _limite_do_estagio(indice)


func nome_do_estagio(indice: int) -> String:
	var estagios := _estagios()
	if indice < 0 or indice >= estagios.size():
		return ""
	return String((estagios[indice] as Dictionary).get("nome", ""))


func nivel_do_estagio(indice: int) -> int:
	var estagios := _estagios()
	if indice < 0 or indice >= estagios.size():
		return 1
	return maxi(1, int((estagios[indice] as Dictionary).get("nivel_minimo", 1)))


## O estágio mais avançado em que o jogador já tem alguma casa.
func estagio_atual() -> int:
	return _estagio_atual


## Estágio de um terreno: o mais avançado entre os cantos dele.
func estagio_do_terreno(id: String) -> int:
	var casas := retangulo_do_terreno(id)
	if casas.size.x <= 0 or casas.size.y <= 0:
		return -1
	return maxi(estagio_da_casa(casas.position), estagio_da_casa(casas.end - Vector2i.ONE))


# --- Comprar território: casa a casa ou em bloco ---

## Casas compradas além do terreno inicial. É o que faz o preço subir.
func casas_compradas() -> int:
	return maxi(0, _area.size() - colunas * linhas)


## Preço da próxima casa para quem já comprou `ja_compradas`. A curva vem de
## data/jogo.json ("territorio.casa") e não é linear.
func preco_da_casa(ja_compradas: int = -1) -> int:
	var regra: Dictionary = _territorio.get("casa", {})
	var n := casas_compradas() if ja_compradas < 0 else ja_compradas
	var base := float(regra.get("moedas_base", 0))
	var escala := maxf(1.0, float(regra.get("escala", 1)))
	var expoente := float(regra.get("expoente", 1.0))
	return roundi(base * pow(1.0 + float(n) / escala, expoente))


## Soma do preço de `quantas` casas compradas uma atrás da outra.
func preco_de_casas(quantas: int) -> int:
	var total := 0
	var compradas := casas_compradas()
	for i in quantas:
		total += preco_da_casa(compradas + i)
	return total


## Custo de comprar o terreno inteiro: {"moedas", "nivel", "casas"}. Só as
## casas que o jogador ainda não tem entram na conta, e o bloco sai com o
## desconto de data/jogo.json ("territorio.desconto_do_bloco_pct").
func custo_do_terreno(id: String) -> Dictionary:
	var casas := _casas_livres_do_terreno(id)
	var desconto := clampi(int(_territorio.get("desconto_do_bloco_pct", 0)), 0, 100)
	@warning_ignore("integer_division")
	var valor := (preco_de_casas(casas) * (100 - desconto) + 50) / 100
	return {"moedas": valor, "nivel": nivel_do_estagio(estagio_do_terreno(id)), "casas": casas}


func pode_comprar_casa(casa: Vector2i) -> Dictionary:
	if dentro_da_area(casa):
		return _recusa(RECUSA_TERRENO_JA_COMPRADO)
	var estagio := estagio_da_casa(casa)
	if estagio < 0:
		return _recusa(RECUSA_FORA_DO_MAPA)
	if not _casa_encosta_na_area(casa):
		return _recusa(RECUSA_TERRENO_DISTANTE)
	if nivel < nivel_do_estagio(estagio):
		return _recusa(RECUSA_NIVEL_BAIXO, {"nivel": nivel_do_estagio(estagio)})
	var preco := preco_da_casa()
	if moedas < preco:
		return _recusa(RECUSA_SEM_MOEDAS, {"falta": preco - moedas})
	return _aceita({"moedas": preco})


## Compra uma casa vizinha da área: ela passa a ser do jogador.
func comprar_casa(casa: Vector2i, agora: float = 0.0, id_op: String = "") -> Dictionary:
	if _ja_aplicada(id_op):
		return _repetida()
	var resultado := pode_comprar_casa(casa)
	if not resultado["ok"]:
		return resultado
	moedas -= int(resultado["moedas"])
	_terrenos.append(id_da_casa(casa))
	_refazer_area()
	_somar_estatistica("casas_compradas", 1)
	_registrar(id_op, TIPO_EXPANSAO, agora, {"x": casa.x, "y": casa.y, "moedas": -int(resultado["moedas"])})
	return resultado


func pode_comprar_terreno(id: String, _agora: float = 0.0) -> Dictionary:
	if _terrenos.has(id):
		return _recusa(RECUSA_TERRENO_JA_COMPRADO)
	if _definicao_do_terreno(id).is_empty():
		return _recusa(RECUSA_TERRENO_DESCONHECIDO)
	if _casas_livres_do_terreno(id) <= 0:
		return _recusa(RECUSA_TERRENO_JA_COMPRADO)
	if not _encosta_na_area(retangulo_do_terreno(id)):
		return _recusa(RECUSA_TERRENO_DISTANTE)
	var custo := custo_do_terreno(id)
	if nivel < int(custo["nivel"]):
		return _recusa(RECUSA_NIVEL_BAIXO, {"nivel": int(custo["nivel"])})
	if moedas < int(custo["moedas"]):
		return _recusa(RECUSA_SEM_MOEDAS, {"falta": int(custo["moedas"]) - moedas})
	return _aceita({"terreno": id, "moedas": int(custo["moedas"]), "casas": int(custo["casas"])})


## Compra o terreno: ele passa a fazer parte da área jogável. As casas dele
## que tinham sido compradas sozinhas saem da lista, porque o bloco as cobre.
func comprar_terreno(id: String, agora: float = 0.0, id_op: String = "") -> Dictionary:
	if _ja_aplicada(id_op):
		return _repetida()
	var resultado := pode_comprar_terreno(id, agora)
	if not resultado["ok"]:
		return resultado
	moedas -= int(resultado["moedas"])
	var casas := retangulo_do_terreno(id)
	var restantes: Array[String] = []
	for outro in _terrenos:
		var sozinha := casa_do_id(outro)
		if sozinha == SEM_CASA or not casas.has_point(sozinha):
			restantes.append(outro)
	restantes.append(id)
	_terrenos = restantes
	_refazer_area()
	_somar_estatistica("casas_compradas", int(resultado["casas"]))
	_registrar(id_op, TIPO_EXPANSAO, agora, {"terreno": id, "moedas": -int(resultado["moedas"])})
	return resultado


# --- Consultas ---

func estado_da_casa(casa: Vector2i) -> Estado:
	if not _casas.has(casa):
		return Estado.LIVRE
	return _casas[casa]["estado"]


func cultura_da_casa(casa: Vector2i) -> String:
	if estado_da_casa(casa) != Estado.PLANTADO:
		return ""
	return _casas[casa]["cultura"]


func plantado_em(casa: Vector2i) -> float:
	if estado_da_casa(casa) != Estado.PLANTADO:
		return 0.0
	return _casas[casa]["plantado_em"]


## Como vai a plantação da casa, para o painel de detalhes do menu: cultura,
## nome da fase (de data/culturas.json), progresso de 0 a 1 e segundos que
## faltam. Casa sem plantação devolve vazio.
func crescimento_da_casa(casa: Vector2i, agora: float) -> Dictionary:
	if estado_da_casa(casa) != Estado.PLANTADO:
		return {}
	var cultura := cultura_da_casa(casa)
	var duracao := _duracao(cultura)
	var progresso := CropGrowth.progresso(plantado_em(casa), agora, duracao)
	var fases: Array = (_culturas.get(cultura, {}) as Dictionary).get("fases", [])
	var nome_da_fase := ""
	if not fases.is_empty():
		var inicios: Array = []
		for fase: Dictionary in fases:
			inicios.append(float(fase.get("inicio", 0.0)))
		nome_da_fase = String((fases[CropGrowth.indice_da_fase(progresso, inicios)] as Dictionary).get("nome", ""))
	return {
		"cultura": cultura,
		"fase": nome_da_fase,
		"progresso": progresso,
		"falta": CropGrowth.tempo_restante(plantado_em(casa), agora, duracao),
	}


## Acerta o instante do plantio de uma casa plantada. Serve para o jogo
## adotar o instante que o servidor gravou, sem mexer em mais nada.
func definir_plantado_em(casa: Vector2i, quando: float) -> void:
	if estado_da_casa(casa) == Estado.PLANTADO:
		_casas[casa]["plantado_em"] = quando


## Canteiro colhido que ainda não foi arado de novo (Vitor, 2026-12-11).
## Canteiro novo já vem arado.
func precisa_arar(casa: Vector2i) -> bool:
	return estado_da_casa(casa) == Estado.TERRA and bool(_casas[casa].get("sem_arar", false))


## Casas que já têm tile de terra, vazias ou plantadas.
func casas_com_terra() -> Array[Vector2i]:
	var lista: Array[Vector2i] = []
	for casa: Vector2i in _casas:
		lista.append(casa)
	return lista


## Casas com plantação pronta para colher no instante `agora`.
func casas_maduras(agora: float) -> Array[Vector2i]:
	var lista: Array[Vector2i] = []
	for casa: Vector2i in _casas:
		if esta_madura(casa, agora):
			lista.append(casa)
	return lista


func preco_da_semente(cultura: String) -> int:
	var dados: Dictionary = _culturas.get(cultura, {})
	return int(dados.get("preco_semente", 0))


## Moedas que cada unidade colhida rende na venda.
func preco_de_venda(cultura: String) -> int:
	var dados: Dictionary = _culturas.get(cultura, {})
	return int(dados.get("preco_venda", 0))


## Moedas que vender a colheita de um tile rende (colheita base x preço de
## venda, sem bônus), o "Ganha" do painel da semente na Feirinha.
func ganho_da_colheita(cultura: String) -> int:
	var dados: Dictionary = _culturas.get(cultura, {})
	return int(dados.get("colheita_por_tile", 0)) * preco_de_venda(cultura)


## XP que colher um tile da cultura rende.
func xp_da_colheita(cultura: String) -> int:
	var dados: Dictionary = _culturas.get(cultura, {})
	return int(dados.get("xp", 0))


func nivel_minimo(cultura: String) -> int:
	var dados: Dictionary = _culturas.get(cultura, {})
	return maxi(1, int(dados.get("nivel_minimo", 1)))


func quantidade_de_sementes(cultura: String) -> int:
	return int(sementes.get(cultura, 0))


func quantidade_colhida(cultura: String) -> int:
	return int(colheita.get(cultura, 0))


func esta_madura(casa: Vector2i, agora: float) -> bool:
	if estado_da_casa(casa) != Estado.PLANTADO:
		return false
	return CropGrowth.esta_madura(plantado_em(casa), agora, _duracao(cultura_da_casa(casa)))


# --- Depósito ---

## Quantas unidades cabem no depósito, no nível em que ele está. Zero quer
## dizer sem limite.
func capacidade_do_deposito() -> int:
	var niveis := _niveis_do_deposito()
	if niveis.is_empty():
		return maxi(0, int(_config_do_deposito().get("capacidade", 0)))
	var dados: Dictionary = niveis[clampi(nivel_do_deposito, 1, niveis.size()) - 1]
	var base := maxi(0, int(dados.get("capacidade", 0)))
	@warning_ignore("integer_division")
	return base + base * bonus_pct("deposito_pct") / 100


## Um bônus da assinatura, em porcentagem (0 se o jogador não tem).
func bonus_pct(chave: String) -> int:
	return maxi(0, int(bonus.get(chave, 0)))


## `valor` mais `pct` por cento, arredondado. A mesma conta do servidor.
static func com_pct(valor: int, pct: int) -> int:
	@warning_ignore("integer_division")
	return valor + (valor * pct + 50) / 100


## Segundos entre uma unidade e outra de uma construção, já com o bônus.
## Como o animal cresce (o potrinho): {"em_s", "xp", "vira": [tipos]}.
## Vazio quando o item não cresce.
func crescimento_do_objeto(tipo: String) -> Dictionary:
	var crescimento: Variant = dados_do_objeto(tipo).get("cresce", {})
	if typeof(crescimento) != TYPE_DICTIONARY:
		return {}
	var vira: Variant = (crescimento as Dictionary).get("vira", [])
	if typeof(vira) != TYPE_ARRAY or (vira as Array).is_empty():
		return {}
	return crescimento


func intervalo_da_producao(producao: Dictionary) -> float:
	return maxf(1.0, float(producao.get("intervalo_s", 1.0)) * (100 - mini(90, bonus_pct("producao_velocidade_pct"))) / 100.0)


## Unidades guardadas, somando todas as culturas.
func ocupacao_do_deposito() -> int:
	var total := 0
	for cultura: String in colheita:
		total += int(colheita[cultura])
	return total


## Unidades que ainda cabem. Sem limite, devolve um número bem grande.
func espaco_no_deposito() -> int:
	var capacidade := capacidade_do_deposito()
	if capacidade <= 0:
		return 1 << 30
	return maxi(0, capacidade - ocupacao_do_deposito())


## Quanto rende vender tudo o que está guardado, já com o bônus da banca.
func valor_do_deposito() -> int:
	var total := 0
	for cultura: String in colheita:
		total += int(colheita[cultura]) * preco_de_venda(cultura)
	return _com_bonus_de_venda(total)


## Valor de uma venda com o bônus das construções (a banca de venda).
func _com_bonus_de_venda(valor: int) -> int:
	@warning_ignore("integer_division")
	return valor + valor * efeito_dos_objetos("bonus_de_venda_pct") / 100


# --- Construção do depósito ---

## O depósito é uma construção que ocupa casas da área. Sem "tamanho" em
## data/jogo.json ele não ocupa lugar nenhum.
func deposito_ocupa_casas() -> bool:
	var tamanho := _tamanho_do_deposito()
	return tamanho.x > 0 and tamanho.y > 0


## Casas ocupadas pela construção. Vazio se ela não ocupa lugar.
func retangulo_do_deposito() -> Rect2i:
	if not deposito_ocupa_casas():
		return Rect2i()
	return Rect2i(_canto_do_deposito, _tamanho_do_deposito())


func casa_e_do_deposito(casa: Vector2i) -> bool:
	return deposito_ocupa_casas() and retangulo_do_deposito().has_point(casa)


func nivel_maximo_do_deposito() -> int:
	return maxi(1, _niveis_do_deposito().size())


## O que a próxima melhoria custa e entrega: {"nivel", "moedas", "capacidade"}.
## Vazio se o depósito já está no nível máximo.
func proxima_melhoria_do_deposito() -> Dictionary:
	var niveis := _niveis_do_deposito()
	if nivel_do_deposito >= niveis.size():
		return {}
	var dados: Dictionary = niveis[nivel_do_deposito]
	return {
		"nivel": nivel_do_deposito + 1,
		"moedas": maxi(0, int(dados.get("moedas", 0))),
		"capacidade": maxi(0, int(dados.get("capacidade", 0))),
	}


func pode_melhorar_deposito() -> Dictionary:
	var proxima := proxima_melhoria_do_deposito()
	if proxima.is_empty():
		return _recusa(RECUSA_DEPOSITO_NO_MAXIMO)
	if moedas < int(proxima["moedas"]):
		return _recusa(RECUSA_SEM_MOEDAS, {"falta": int(proxima["moedas"]) - moedas})
	return _aceita(proxima)


## Sobe um nível do depósito: gasta moedas e aumenta a capacidade.
func melhorar_deposito(agora: float = 0.0, id_op: String = "") -> Dictionary:
	if _ja_aplicada(id_op):
		return _repetida()
	var resultado := pode_melhorar_deposito()
	if not resultado["ok"]:
		return resultado
	moedas -= int(resultado["moedas"])
	nivel_do_deposito = int(resultado["nivel"])
	_registrar(id_op, TIPO_MELHORIA, agora, {"nivel": nivel_do_deposito, "moedas": -int(resultado["moedas"])})
	return resultado


## A construção inteira precisa caber na área, sem canteiro nem construção.
func pode_mover_deposito(canto: Vector2i) -> Dictionary:
	if not deposito_ocupa_casas():
		return _recusa(RECUSA_FORA_DA_AREA)
	if not Grade.no_passo(canto, passo_de("deposito")):
		return _recusa(RECUSA_FORA_DO_PASSO)
	var motivo := motivo_do_lugar(Rect2i(canto, _tamanho_do_deposito()), SEM_CASA, SEM_CASA, true)
	if motivo != "":
		return _recusa(motivo)
	return _aceita()


## Muda a construção de lugar. Não custa nada, como mover um tile.
func mover_deposito(canto: Vector2i) -> Dictionary:
	var resultado := pode_mover_deposito(canto)
	if not resultado["ok"]:
		return resultado
	_canto_do_deposito = canto
	return resultado


# --- XP e níveis ---

func nivel_maximo() -> int:
	var niveis: Dictionary = _economia.get("niveis", {})
	return maxi(1, int(niveis.get("nivel_maximo", 99)))


## XP que falta juntar, dentro do nível `de_nivel`, para passar ao seguinte.
func xp_para_subir(de_nivel: int = -1) -> int:
	var niveis: Dictionary = _economia.get("niveis", {})
	var n := nivel if de_nivel < 1 else de_nivel
	var base := float(niveis.get("xp_base", 20))
	var expoente := float(niveis.get("expoente", 1.5))
	return maxi(1, roundi(base * pow(float(n), expoente)))


# --- Colocar tile de terra ---

## Colocar terra é livre: não custa moedas nem espera. `casa` é o canto do
## canteiro novo, em unidades.
func pode_colocar_terra(casa: Vector2i, _agora: float = 0.0) -> Dictionary:
	if not Grade.no_passo(casa, passo_de("canteiro")):
		return _recusa(RECUSA_FORA_DO_PASSO)
	var motivo := motivo_do_lugar(retangulo_do_canteiro(casa))
	if motivo != "":
		return _recusa(motivo)
	return _aceita()


func colocar_terra(casa: Vector2i, agora: float = 0.0, id_op: String = "") -> Dictionary:
	if _ja_aplicada(id_op):
		return _repetida()
	var resultado := pode_colocar_terra(casa, agora)
	if not resultado["ok"]:
		return resultado
	tiles_colocados += 1
	_casas[casa] = {"estado": Estado.TERRA, "cultura": "", "plantado_em": 0.0}
	_marcar_canteiro(casa)
	_registrar(id_op, TIPO_TILE, agora, {})
	return resultado


# --- Arar de novo ---

## Depois da colheita o canteiro fica sem arar. Arar não custa nada: é a
## enxada passando de novo. Plantar num canteiro sem arar também ara (a cena
## mostra o fazendeiro arando antes de plantar), então quem vem de um jogo
## antigo nunca é barrado.
func pode_arar(casa: Vector2i) -> Dictionary:
	match estado_da_casa(casa):
		Estado.LIVRE:
			return _recusa(RECUSA_SEM_TERRA)
		Estado.PLANTADO:
			return _recusa(RECUSA_JA_PLANTADO)
	if not precisa_arar(casa):
		return _recusa(RECUSA_JA_ARADO)
	return _aceita()


func arar(casa: Vector2i, agora: float = 0.0, id_op: String = "") -> Dictionary:
	if _ja_aplicada(id_op):
		return _repetida()
	var resultado := pode_arar(casa)
	if not resultado["ok"]:
		return resultado
	_casas[casa].erase("sem_arar")
	if id_op != "":
		_operacoes.append(id_op)
		_operacoes_vistas[id_op] = true
		while _operacoes.size() > LIMITE_DE_OPERACOES:
			_operacoes_vistas.erase(_operacoes.pop_front())
	return resultado


# --- Mover e excluir tile ---

## O canteiro inteiro muda de lugar, com o que estiver plantado nele. Não
## custa nada. Pode cair em cima de parte do próprio lugar antigo.
func pode_mover_tile(de: Vector2i, para: Vector2i) -> Dictionary:
	if estado_da_casa(de) == Estado.LIVRE:
		return _recusa(RECUSA_SEM_TERRA)
	if not Grade.no_passo(para, passo_de("canteiro")):
		return _recusa(RECUSA_FORA_DO_PASSO)
	# Ficar no mesmo lugar não é movimento.
	if para == de:
		return _recusa(RECUSA_CASA_OCUPADA)
	var motivo := motivo_do_lugar(retangulo_do_canteiro(para), de)
	if motivo != "":
		return _recusa(motivo)
	return _aceita({"cultura": cultura_da_casa(de)})


func mover_tile(de: Vector2i, para: Vector2i) -> Dictionary:
	var resultado := pode_mover_tile(de, para)
	if not resultado["ok"]:
		return resultado
	var dados: Dictionary = _casas[de]
	_casas.erase(de)
	_desmarcar_canteiro(de)
	_casas[para] = dados
	_marcar_canteiro(para)
	return resultado


func pode_remover_tile(casa: Vector2i) -> Dictionary:
	if estado_da_casa(casa) == Estado.LIVRE:
		return _recusa(RECUSA_SEM_TERRA)
	return _aceita({"cultura": cultura_da_casa(casa)})


## Exclui o tile e o que estiver plantado nele. A perda é total: não devolve
## moedas, semente nem colheita. A casa volta a ficar livre.
func remover_tile(casa: Vector2i) -> Dictionary:
	var resultado := pode_remover_tile(casa)
	if not resultado["ok"]:
		return resultado
	_casas.erase(casa)
	_desmarcar_canteiro(casa)
	return resultado


# --- Comprar semente ---

## Mecânica antiga: só fica para operações que já estavam na fila offline de
## clientes antigos. O jogo não oferece mais a compra (ver `plantar`).

func pode_comprar_semente(cultura: String, quantidade: int) -> Dictionary:
	if not _culturas.has(cultura):
		return _recusa(RECUSA_CULTURA_DESCONHECIDA)
	if quantidade <= 0:
		return _recusa(RECUSA_QUANTIDADE_INVALIDA)
	if nivel < nivel_minimo(cultura):
		return _recusa(RECUSA_NIVEL_BAIXO, {"nivel": nivel_minimo(cultura)})
	var total := preco_da_semente(cultura) * quantidade
	if moedas < total:
		return _recusa(RECUSA_SEM_MOEDAS, {"falta": total - moedas})
	return _aceita({"preco": total})


func comprar_semente(cultura: String, quantidade: int, agora: float = 0.0, id_op: String = "") -> Dictionary:
	if _ja_aplicada(id_op):
		return _repetida()
	var resultado := pode_comprar_semente(cultura, quantidade)
	if not resultado["ok"]:
		return resultado
	moedas -= int(resultado["preco"])
	sementes[cultura] = quantidade_de_sementes(cultura) + quantidade
	_somar_estatistica("sementes_compradas", quantidade)
	_registrar(id_op, TIPO_COMPRA, agora, {"cultura": cultura, "quantidade": quantidade, "moedas": -int(resultado["preco"])})
	return resultado


# --- Plantar ---

## Não existe mais compra de semente (Vitor, 2026-12-10): o jogador escolhe a
## cultura e cada plantio desconta o preço da semente das moedas na hora.
## Sementes guardadas (presentes, roleta, passe, loja de Gemas e as que ficaram
## da mecânica antiga) são gastas primeiro e não custam moedas.
func pode_plantar(casa: Vector2i, cultura: String) -> Dictionary:
	if not _culturas.has(cultura):
		return _recusa(RECUSA_CULTURA_DESCONHECIDA)
	match estado_da_casa(casa):
		Estado.LIVRE:
			return _recusa(RECUSA_SEM_TERRA)
		Estado.PLANTADO:
			return _recusa(RECUSA_JA_PLANTADO)
	# Canteiro colhido precisa ser arado antes de plantar de novo (Vitor, 2026-12-11).
	if precisa_arar(casa):
		return _recusa(RECUSA_PRECISA_ARAR)
	if quantidade_de_sementes(cultura) > 0:
		return _aceita({"preco": 0, "semente_guardada": true})
	return pode_pagar_plantio(cultura, moedas)


## Se `disponivel` moedas pagam um plantio da cultura sem semente guardada.
## A cena usa com as moedas que ainda não estão prometidas à fila.
func pode_pagar_plantio(cultura: String, disponivel: int) -> Dictionary:
	if not _culturas.has(cultura):
		return _recusa(RECUSA_CULTURA_DESCONHECIDA)
	if nivel < nivel_minimo(cultura):
		return _recusa(RECUSA_NIVEL_BAIXO, {"nivel": nivel_minimo(cultura)})
	var preco := preco_da_semente(cultura)
	if disponivel < preco:
		return _recusa(RECUSA_SEM_MOEDAS, {"falta": preco - disponivel})
	return _aceita({"preco": preco})


## Planta no instante `agora` (segundos). Gasta uma semente guardada, se tiver;
## senão paga o preço da semente em moedas.
func plantar(casa: Vector2i, cultura: String, agora: float, id_op: String = "") -> Dictionary:
	if _ja_aplicada(id_op):
		return _repetida()
	var resultado := pode_plantar(casa, cultura)
	if not resultado["ok"]:
		return resultado
	var preco := int(resultado["preco"])
	if resultado.get("semente_guardada", false):
		sementes[cultura] = quantidade_de_sementes(cultura) - 1
	else:
		moedas -= preco
		# Cada plantio pago é uma semente comprada: missões e conquistas que
		# contam compras continuam valendo.
		_somar_estatistica("sementes_compradas", 1)
	# Com o poço no terreno, a planta já nasce adiantada.
	var quando := agora - _duracao(cultura) * float(efeito_dos_objetos("adianto_do_plantio_pct")) / 100.0
	_casas[casa] = {"estado": Estado.PLANTADO, "cultura": cultura, "plantado_em": quando}
	_somar_estatistica("plantios", 1)
	var transacao := {"cultura": cultura, "quantidade": 1}
	if preco > 0:
		transacao["moedas"] = -preco
	_registrar(id_op, TIPO_PLANTIO, agora, transacao)
	resultado["plantado_em"] = quando
	return resultado


# --- Colher ---

func pode_colher(casa: Vector2i, agora: float) -> Dictionary:
	if estado_da_casa(casa) != Estado.PLANTADO:
		return _recusa(RECUSA_NADA_PLANTADO)
	var cultura := cultura_da_casa(casa)
	var falta := CropGrowth.tempo_restante(plantado_em(casa), agora, _duracao(cultura))
	if falta > 0.0:
		return _recusa(RECUSA_AINDA_CRESCENDO, {"falta": falta, "cultura": cultura})
	var dados: Dictionary = _culturas.get(cultura, {})
	var quantidade := com_pct(int(dados.get("colheita_por_tile", 1)), bonus_pct("colheita_pct"))
	# A colheita entra inteira ou não entra: nada se perde.
	if quantidade > espaco_no_deposito():
		return _recusa(RECUSA_DEPOSITO_CHEIO, {"cultura": cultura, "quantidade": quantidade, "espaco": espaco_no_deposito()})
	return _aceita({"cultura": cultura, "quantidade": quantidade, "xp": com_pct(xp_da_colheita(cultura), bonus_pct("xp_pct"))})


## Colhe a casa madura: a colheita vai para o depósito, o XP entra e a casa
## volta a ser terra vazia. "niveis_ganhos" diz quantos níveis subiu.
func colher(casa: Vector2i, agora: float, id_op: String = "") -> Dictionary:
	if _ja_aplicada(id_op):
		return _repetida()
	var resultado := pode_colher(casa, agora)
	if not resultado["ok"]:
		return resultado
	var cultura := String(resultado["cultura"])
	var quantidade := int(resultado["quantidade"])
	colheita[cultura] = quantidade_colhida(cultura) + quantidade
	_casas[casa] = {"estado": Estado.TERRA, "cultura": "", "plantado_em": 0.0, "sem_arar": true}
	resultado["niveis_ganhos"] = _ganhar_xp(int(resultado["xp"]))
	_somar_estatistica("colheitas", 1)
	var achado := _achado_da_colheita()
	if achado != "":
		resultado["achado"] = achado
	_somar_estatistica("unidades_colhidas", quantidade)
	_somar_estatistica("colhidas_" + cultura, quantidade)
	_registrar(id_op, TIPO_COLHEITA, agora, {"cultura": cultura, "quantidade": quantidade, "xp": int(resultado["xp"])})
	return resultado


# --- Vender a colheita ---

func pode_vender(cultura: String, quantidade: int) -> Dictionary:
	if not _culturas.has(cultura):
		return _recusa(RECUSA_CULTURA_DESCONHECIDA)
	if quantidade <= 0:
		return _recusa(RECUSA_QUANTIDADE_INVALIDA)
	var guardado := quantidade_colhida(cultura)
	if guardado < quantidade:
		return _recusa(RECUSA_SEM_COLHEITA, {"falta": quantidade - guardado})
	return _aceita({"cultura": cultura, "quantidade": quantidade, "valor": _com_bonus_de_venda(preco_de_venda(cultura) * quantidade)})


## Tira `quantidade` da colheita guardada e soma o valor nas moedas.
func vender(cultura: String, quantidade: int, agora: float = 0.0, id_op: String = "") -> Dictionary:
	if _ja_aplicada(id_op):
		return _repetida()
	var resultado := pode_vender(cultura, quantidade)
	if not resultado["ok"]:
		return resultado
	colheita[cultura] = quantidade_colhida(cultura) - quantidade
	moedas += int(resultado["valor"])
	_somar_estatistica("unidades_vendidas", quantidade)
	_somar_estatistica("moedas_ganhas", int(resultado["valor"]))
	_registrar(id_op, TIPO_VENDA, agora, {"cultura": cultura, "quantidade": quantidade, "moedas": int(resultado["valor"])})
	return resultado


## Vende de uma vez tudo o que está guardado, numa operação só. Devolve
## "quantidade", "valor" e "itens" (cultura -> quantidade vendida).
func vender_tudo(agora: float = 0.0, id_op: String = "") -> Dictionary:
	if _ja_aplicada(id_op):
		return _repetida()
	var itens := {}
	var quantidade := 0
	var valor := 0
	for cultura: String in colheita:
		var guardado := int(colheita[cultura])
		if guardado <= 0 or not _culturas.has(cultura):
			continue
		itens[cultura] = guardado
		quantidade += guardado
		valor += guardado * preco_de_venda(cultura)
	if quantidade == 0:
		return _recusa(RECUSA_SEM_COLHEITA)
	valor = _com_bonus_de_venda(valor)
	for cultura: String in itens:
		colheita[cultura] = 0
	moedas += valor
	_somar_estatistica("unidades_vendidas", quantidade)
	_somar_estatistica("moedas_ganhas", valor)
	_registrar(id_op, TIPO_VENDA, agora, {"cultura": "", "quantidade": quantidade, "moedas": valor, "itens": itens})
	return _aceita({"quantidade": quantidade, "valor": valor, "itens": itens})


# --- Construções e decorações ---

## Dados de um item de data/construcoes.json ("objetos"), ou vazio.
func dados_do_objeto(tipo: String) -> Dictionary:
	var itens: Dictionary = _construcoes.get("objetos", {})
	var dados: Variant = itens.get(tipo, {})
	return dados if typeof(dados) == TYPE_DICTIONARY else {}


## Ids dos itens que existem, na ordem de data/construcoes.json.
func tipos_de_objeto() -> Array:
	var itens: Dictionary = _construcoes.get("objetos", {})
	return itens.keys()


## Casas que o item ocupa. `rot` conta quartos de volta: nos ímpares, largura
## e fundo trocam de lugar.
func tamanho_do_objeto(tipo: String, rot: int = 0) -> Vector2i:
	var tamanho: Variant = dados_do_objeto(tipo).get("tamanho", [1, 1])
	var lados := Vector2i.ONE
	if typeof(tamanho) == TYPE_ARRAY and (tamanho as Array).size() >= 2:
		lados = Vector2i(maxi(1, int(tamanho[0])), maxi(1, int(tamanho[1])))
	return Vector2i(lados.y, lados.x) if posmod(rot, 2) == 1 else lados


## O que está no terreno: [{"tipo", "x", "y", "rot", "desde"}], em ordem.
## Prédio ainda em obra traz também "obra": {"etapa", "entregue"}.
func objetos() -> Array:
	var lista: Array = []
	for canto: Vector2i in _objetos:
		var dados: Dictionary = _objetos[canto]
		var item := {"tipo": String(dados["tipo"]), "x": canto.x, "y": canto.y, "rot": int(dados["rot"]), "desde": float(dados["desde"])}
		if dados.has("obra"):
			item["obra"] = (dados["obra"] as Dictionary).duplicate(true)
		_copiar_abrigo(dados, item)
		lista.append(item)
	lista.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["y"] < b["y"] or (a["y"] == b["y"] and a["x"] < b["x"]))
	return lista


func casa_tem_objeto(casa: Vector2i) -> bool:
	return _casas_dos_objetos.has(casa)


## Canto do objeto que ocupa a casa, ou SEM_CASA.
func canto_do_objeto_em(casa: Vector2i) -> Vector2i:
	return _casas_dos_objetos.get(casa, SEM_CASA)


## Tipo, giro e casas do objeto com o canto dado. Vazio se não há.
func objeto_em(canto: Vector2i) -> Dictionary:
	if not _objetos.has(canto):
		return {}
	var dados: Dictionary = _objetos[canto]
	var objeto := {
		"tipo": String(dados["tipo"]), "rot": int(dados["rot"]), "desde": float(dados["desde"]),
		"casas": Rect2i(canto, tamanho_do_objeto(String(dados["tipo"]), int(dados["rot"]))),
	}
	if dados.has("obra"):
		objeto["obra"] = (dados["obra"] as Dictionary).duplicate(true)
	_copiar_abrigo(dados, objeto)
	return objeto


func quantos_guardados(tipo: String) -> int:
	return int(guardados.get(tipo, 0))


## Quantos o jogador tem do item, no terreno e guardados.
func quantos_tem(tipo: String) -> int:
	var total := quantos_guardados(tipo)
	for canto: Vector2i in _objetos:
		if String(_objetos[canto]["tipo"]) == tipo:
			total += 1
		# Os animais dentro do abrigo também contam.
		for animal: Variant in _objetos[canto].get("animais", []):
			if String((animal as Dictionary).get("tipo", "")) == tipo:
				total += 1
	for chave: Vector3i in _cercas:
		if String(_cercas[chave]["tipo"]) == tipo:
			total += 1
	return total


## Soma do efeito `nome` dos itens que estão no terreno. Cada tipo conta uma
## vez só, mesmo com mais de um colocado. Prédio em obra ainda não conta.
func efeito_dos_objetos(nome: String) -> int:
	var vistos := {}
	var total := 0
	for canto: Vector2i in _objetos:
		var tipo := String(_objetos[canto]["tipo"])
		if vistos.has(tipo) or em_obra(canto):
			continue
		vistos[tipo] = true
		var efeito: Variant = dados_do_objeto(tipo).get("efeito", {})
		if typeof(efeito) == TYPE_DICTIONARY:
			total += int((efeito as Dictionary).get(nome, 0))
	return total


func pode_comprar_objeto(tipo: String) -> Dictionary:
	var dados := dados_do_objeto(tipo)
	if dados.is_empty():
		return _recusa(RECUSA_OBJETO_DESCONHECIDO)
	# Prédio com obra não é comprado pronto: começa por `iniciar_obra`.
	if tem_obra(tipo):
		return _recusa(RECUSA_PRECISA_DE_OBRA)
	if bool(dados.get("so_nasce", false)):
		return _recusa(RECUSA_SO_NASCE)
	return _pode_pagar_objeto(tipo)


## Nível, limite e moedas para comprar o item ou começar a obra dele.
func _pode_pagar_objeto(tipo: String) -> Dictionary:
	var dados := dados_do_objeto(tipo)
	var minimo := maxi(1, int(dados.get("nivel_minimo", 1)))
	if nivel < minimo:
		return _recusa(RECUSA_NIVEL_BAIXO, {"nivel": minimo})
	var limite := int(dados.get("limite", 0))
	if limite > 0 and quantos_tem(tipo) >= limite:
		return _recusa(RECUSA_LIMITE_ATINGIDO, {"limite": limite})
	var preco := maxi(0, int(dados.get("moedas", 0)))
	if moedas < preco:
		return _recusa(RECUSA_SEM_MOEDAS, {"falta": preco - moedas})
	# Item pago em Gemas (os cavalos, menos o alazão).
	var preco_em_gemas := maxi(0, int(dados.get("gemas", 0)))
	if gemas < preco_em_gemas:
		return _recusa(RECUSA_SEM_GEMAS, {"falta": preco_em_gemas - gemas})
	return _aceita({"objeto": tipo, "moedas": preco, "gemas": preco_em_gemas})


## Compra o item. Ele vai para os guardados, e o jogador escolhe onde pôr.
func comprar_objeto(tipo: String, agora: float = 0.0, id_op: String = "") -> Dictionary:
	if _ja_aplicada(id_op):
		return _repetida()
	var resultado := pode_comprar_objeto(tipo)
	if not resultado["ok"]:
		return resultado
	moedas -= int(resultado["moedas"])
	gemas -= int(resultado.get("gemas", 0))
	guardados[tipo] = quantos_guardados(tipo) + 1
	_somar_estatistica("objetos_comprados", 1)
	# Item com "xp" (as cercas) dá experiência na compra. Guardar e pôr de
	# novo não dá: só a compra conta.
	var xp_da_compra := maxi(0, int(dados_do_objeto(tipo).get("xp", 0)))
	resultado["xp"] = xp_da_compra
	resultado["niveis_ganhos"] = _ganhar_xp(xp_da_compra) if xp_da_compra > 0 else 0
	_registrar(id_op, TIPO_OBJETO, agora, {"objeto": tipo, "moedas": -int(resultado["moedas"])})
	return resultado


## '' se o item cabe com o canto em `canto`, ou o motivo. `ignorar` é o canto
## de um objeto que não conta como ocupação (o próprio, ao mover).
func _objeto_cabe_em(tipo: String, canto: Vector2i, rot: int, ignorar: Vector2i = SEM_CASA) -> String:
	return motivo_do_lugar(Rect2i(canto, tamanho_do_objeto(tipo, rot)), SEM_CASA, ignorar)


## Como `_objeto_cabe_em`, mas antes confere o passo do item.
func _objeto_cabe_no_passo(tipo: String, canto: Vector2i, rot: int, ignorar: Vector2i = SEM_CASA) -> String:
	if not Grade.no_passo(canto, passo_de(tipo)):
		return RECUSA_FORA_DO_PASSO
	return _objeto_cabe_em(tipo, canto, rot, ignorar)


func pode_colocar_objeto(tipo: String, canto: Vector2i, rot: int = 0) -> Dictionary:
	if dados_do_objeto(tipo).is_empty():
		return _recusa(RECUSA_OBJETO_DESCONHECIDO)
	# Cerca não ocupa casas: vai para as arestas, por `colocar_cerca`.
	if e_cerca(tipo):
		return _recusa(RECUSA_NAO_E_CERCA)
	if quantos_guardados(tipo) <= 0:
		return _recusa(RECUSA_SEM_OBJETO)
	var motivo := _objeto_cabe_no_passo(tipo, canto, rot)
	if motivo != "":
		return _recusa(motivo)
	return _aceita()


## Tira o item dos guardados e põe no terreno, com o canto em `canto`.
func colocar_objeto(tipo: String, canto: Vector2i, rot: int = 0, agora: float = 0.0) -> Dictionary:
	var resultado := pode_colocar_objeto(tipo, canto, rot)
	if not resultado["ok"]:
		return resultado
	guardados[tipo] = quantos_guardados(tipo) - 1
	_objetos[canto] = {"tipo": tipo, "rot": posmod(rot, 4), "desde": agora}
	_refazer_casas_dos_objetos()
	return resultado


func pode_mover_objeto(de: Vector2i, para: Vector2i, rot: int = 0) -> Dictionary:
	if not _objetos.has(de):
		return _recusa(RECUSA_SEM_OBJETO)
	var motivo := _objeto_cabe_no_passo(String(_objetos[de]["tipo"]), para, rot, de)
	if motivo != "":
		return _recusa(motivo)
	return _aceita()


## Muda o item de lugar ou de giro. Não custa nada e a produção continua.
func mover_objeto(de: Vector2i, para: Vector2i, rot: int = 0) -> Dictionary:
	var resultado := pode_mover_objeto(de, para, rot)
	if not resultado["ok"]:
		return resultado
	var dados: Dictionary = _objetos[de]
	_objetos.erase(de)
	dados["rot"] = posmod(rot, 4)
	_objetos[para] = dados
	_refazer_casas_dos_objetos()
	return resultado


## Tira o item do terreno e guarda. O que ele estava produzindo se perde.
## Obra em andamento não vai para os guardados.
func guardar_objeto(canto: Vector2i) -> Dictionary:
	if not _objetos.has(canto):
		return _recusa(RECUSA_SEM_OBJETO)
	if em_obra(canto):
		return _recusa(RECUSA_EM_OBRA)
	var tipo := String(_objetos[canto]["tipo"])
	# O abrigo (estábulo) não vai para os guardados: perderia o nível e os
	# animais lá dentro.
	if e_abrigo(tipo):
		return _recusa(RECUSA_ABRIGO_NAO_GUARDA)
	_objetos.erase(canto)
	guardados[tipo] = quantos_guardados(tipo) + 1
	_refazer_casas_dos_objetos()
	return _aceita({"objeto": tipo})


# --- Cercas: peças nas arestas da grade fina (ver core/cercas.gd) ---

## Verdadeiro se o item é uma cerca ("tipo": "cerca" em data/construcoes.json).
func e_cerca(tipo: String) -> bool:
	return String(dados_do_objeto(tipo).get("tipo", "")) == "cerca"


## Regras de desenho e encaixe da cerca: {"modelo", "conexao", "comprimento",
## "colisao", "postes_a_cada"}. Ver Cercas.regras.
func regras_da_cerca(tipo: String) -> Dictionary:
	return Cercas.regras(dados_do_objeto(tipo))


## As cercas do terreno: [{"tipo", "x", "y", "eixo", "desde"}], em ordem.
func cercas() -> Array:
	var lista: Array = []
	for chave: Vector3i in _cercas:
		lista.append({"tipo": String(_cercas[chave]["tipo"]), "x": chave.x, "y": chave.y, "eixo": chave.z, "desde": float(_cercas[chave]["desde"])})
	lista.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return Cercas.antes(Vector3i(a["x"], a["y"], a["eixo"]), Vector3i(b["x"], b["y"], b["eixo"])))
	return lista


## Tipo da cerca com a chave dada, ou vazio.
func cerca_em(chave: Vector3i) -> String:
	return String(_cercas[chave]["tipo"]) if _cercas.has(chave) else ""


## Chave da cerca que passa na aresta, ou Cercas.SEM_CERCA.
func cerca_na_aresta(aresta: Vector3i) -> Vector3i:
	return _arestas_das_cercas.get(aresta, Cercas.SEM_CERCA)


## As arestas ocupadas por cercas que barram o passo: aresta -> true.
func arestas_que_barram() -> Dictionary:
	var lista := {}
	for aresta: Vector3i in _arestas_das_cercas:
		var chave: Vector3i = _arestas_das_cercas[aresta]
		if bool(regras_da_cerca(String(_cercas[chave]["tipo"]))["colisao"]):
			lista[aresta] = true
	return lista


## Verdadeiro se andar de uma unidade para a vizinha (lado a lado) atravessa
## uma cerca com colisão.
func cerca_entre(de: Vector2i, para: Vector2i) -> bool:
	var aresta := Cercas.aresta_entre(de, para)
	if aresta == Cercas.SEM_CERCA or not _arestas_das_cercas.has(aresta):
		return false
	var chave: Vector3i = _arestas_das_cercas[aresta]
	return bool(regras_da_cerca(String(_cercas[chave]["tipo"]))["colisao"])


## '' se a cerca cabe com o início no nó `no` e o eixo dado, ou o motivo.
## `ignorar` é a chave da própria cerca, ao mover.
func motivo_da_cerca(tipo: String, no: Vector2i, eixo: int, ignorar: Vector3i = Cercas.SEM_CERCA) -> String:
	if not e_cerca(tipo):
		return RECUSA_NAO_E_CERCA
	if eixo != 0 and eixo != 1:
		return RECUSA_CASA_OCUPADA
	if not Grade.no_passo(no, passo_de(tipo)):
		return RECUSA_FORA_DO_PASSO
	var regras := regras_da_cerca(tipo)
	var arestas := Cercas.arestas(Vector3i(no.x, no.y, eixo), int(regras["comprimento"]))
	for aresta in arestas:
		# Dentro da área: a aresta encosta em pelo menos uma unidade do jogador.
		var lados := Cercas.unidades_da_aresta(aresta)
		if not unidade_na_area(lados[0]) and not unidade_na_area(lados[1]):
			return RECUSA_FORA_DA_AREA
		var outra: Vector3i = _arestas_das_cercas.get(aresta, Cercas.SEM_CERCA)
		if outra != Cercas.SEM_CERCA and outra != ignorar:
			return RECUSA_CASA_OCUPADA
		# Não corta canteiro, construção nem o depósito por dentro.
		if _mesma_coisa(lados[0], lados[1]):
			return RECUSA_CASA_OCUPADA
	# Modelos diferentes não dividem nó: nenhum nó da peça nova pode encostar
	# numa cerca de outra conexão (o poste de uma atravessaria a outra).
	var conexao := String(regras["conexao"])
	var nos := Cercas.nos(Vector3i(no.x, no.y, eixo), int(regras["comprimento"]))
	for n in nos:
		for aresta in Cercas.arestas_do_no(n):
			var outra: Vector3i = _arestas_das_cercas.get(aresta, Cercas.SEM_CERCA)
			if outra == Cercas.SEM_CERCA or outra == ignorar:
				continue
			if String(regras_da_cerca(String(_cercas[outra]["tipo"]))["conexao"]) != conexao:
				return RECUSA_CERCA_DE_OUTRO_MODELO
	return ""


## Verdadeiro se as duas unidades são da mesma coisa: o mesmo canteiro, a
## mesma construção ou o depósito.
func _mesma_coisa(a: Vector2i, b: Vector2i) -> bool:
	var canteiro: Vector2i = _unidades_dos_canteiros.get(a, SEM_CASA)
	if canteiro != SEM_CASA and canteiro == _unidades_dos_canteiros.get(b, SEM_CASA):
		return true
	var objeto: Vector2i = _casas_dos_objetos.get(a, SEM_CASA)
	if objeto != SEM_CASA and objeto == _casas_dos_objetos.get(b, SEM_CASA):
		return true
	return casa_e_do_deposito(a) and casa_e_do_deposito(b)


func pode_colocar_cerca(tipo: String, no: Vector2i, eixo: int) -> Dictionary:
	if dados_do_objeto(tipo).is_empty():
		return _recusa(RECUSA_OBJETO_DESCONHECIDO)
	if not e_cerca(tipo):
		return _recusa(RECUSA_NAO_E_CERCA)
	if quantos_guardados(tipo) <= 0:
		return _recusa(RECUSA_SEM_OBJETO)
	var motivo := motivo_da_cerca(tipo, no, eixo)
	if motivo != "":
		return _recusa(motivo)
	return _aceita()


## Tira a cerca dos guardados e põe na aresta. Os encaixes saem das posições:
## nada de conexão fica guardado.
func colocar_cerca(tipo: String, no: Vector2i, eixo: int, agora: float = 0.0) -> Dictionary:
	var resultado := pode_colocar_cerca(tipo, no, eixo)
	if not resultado["ok"]:
		return resultado
	guardados[tipo] = quantos_guardados(tipo) - 1
	_por_cerca(Vector3i(no.x, no.y, eixo), tipo, agora)
	return resultado


func pode_mover_cerca(de: Vector3i, no: Vector2i, eixo: int) -> Dictionary:
	if not _cercas.has(de):
		return _recusa(RECUSA_SEM_OBJETO)
	var motivo := motivo_da_cerca(String(_cercas[de]["tipo"]), no, eixo, de)
	if motivo != "":
		return _recusa(motivo)
	return _aceita()


## Muda a cerca de lugar ou de eixo. Não custa nem dá nada.
func mover_cerca(de: Vector3i, no: Vector2i, eixo: int) -> Dictionary:
	var resultado := pode_mover_cerca(de, no, eixo)
	if not resultado["ok"]:
		return resultado
	var dados: Dictionary = _cercas[de]
	_tirar_cerca(de)
	_por_cerca(Vector3i(no.x, no.y, eixo), String(dados["tipo"]), float(dados["desde"]))
	return resultado


## Tira a cerca do terreno e guarda (como guardar_objeto).
func guardar_cerca(chave: Vector3i) -> Dictionary:
	if not _cercas.has(chave):
		return _recusa(RECUSA_SEM_OBJETO)
	var tipo := String(_cercas[chave]["tipo"])
	_tirar_cerca(chave)
	guardados[tipo] = quantos_guardados(tipo) + 1
	return _aceita({"objeto": tipo})


func _por_cerca(chave: Vector3i, tipo: String, desde: float) -> void:
	_cercas[chave] = {"tipo": tipo, "desde": desde}
	for aresta in Cercas.arestas(chave, int(regras_da_cerca(tipo)["comprimento"])):
		_arestas_das_cercas[aresta] = chave


func _tirar_cerca(chave: Vector3i) -> void:
	var tipo := String(_cercas[chave]["tipo"])
	for aresta in Cercas.arestas(chave, int(regras_da_cerca(tipo)["comprimento"])):
		if _arestas_das_cercas.get(aresta) == chave:
			_arestas_das_cercas.erase(aresta)
	_cercas.erase(chave)


## Lê as cercas do save. A que não cabe mais onde estava volta para os guardados.
func _carregar_cercas(dados: Dictionary) -> void:
	_cercas.clear()
	_arestas_das_cercas.clear()
	var lista: Variant = dados.get("cercas", [])
	if typeof(lista) != TYPE_ARRAY:
		return
	for item: Variant in lista:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var tipo := String(item.get("tipo", ""))
		if dados_do_objeto(tipo).is_empty() or not e_cerca(tipo):
			continue
		var no := Vector2i(int(item.get("x", 0)), int(item.get("y", 0)))
		var eixo := int(item.get("eixo", 0))
		if motivo_da_cerca(tipo, no, eixo) == "":
			_por_cerca(Vector3i(no.x, no.y, eixo), tipo, float(item.get("desde", 0.0)))
		else:
			guardados[tipo] = quantos_guardados(tipo) + 1


## Quantas unidades a construção já produziu e ainda não foram recolhidas.
func producao_pronta(canto: Vector2i, agora: float) -> int:
	if not _objetos.has(canto) or em_obra(canto):
		return 0
	var crescimento := crescimento_do_objeto(String(_objetos[canto]["tipo"]))
	if not crescimento.is_empty():
		return 1 if agora - float(_objetos[canto]["desde"]) >= float(crescimento.get("em_s", 0)) else 0
	var producao: Variant = dados_do_objeto(String(_objetos[canto]["tipo"])).get("producao", {})
	if typeof(producao) != TYPE_DICTIONARY or (producao as Dictionary).is_empty():
		return 0
	var intervalo := intervalo_da_producao(producao)
	var prontas := floori((agora - float(_objetos[canto]["desde"])) / intervalo)
	return clampi(prontas, 0, maxi(1, int(producao.get("maximo", 1))))


func pode_coletar_producao(canto: Vector2i, agora: float) -> Dictionary:
	if not _objetos.has(canto):
		return _recusa(RECUSA_SEM_OBJETO)
	if em_obra(canto):
		return _recusa(RECUSA_EM_OBRA)
	var tipo := String(_objetos[canto]["tipo"])
	var crescimento := crescimento_do_objeto(tipo)
	if not crescimento.is_empty():
		# Animal que cresce (potrinho): pronto, vira um dos tipos de "vira",
		# um de cada vez, na ordem (a mesma conta do servidor).
		var falta := float(_objetos[canto]["desde"]) + float(crescimento.get("em_s", 0)) - agora
		if falta > 0.0:
			return _recusa(RECUSA_NADA_A_COLETAR, {"falta": falta})
		var vira: Array = crescimento.get("vira", [])
		var novo := String(vira[int(estatisticas.get("potros_crescidos", 0)) % vira.size()])
		return _aceita({"objeto": tipo, "quantidade": 0, "moedas": 0, "xp": maxi(0, int(crescimento.get("xp", 0))), "cresceu": novo})
	var producao: Variant = dados_do_objeto(tipo).get("producao", {})
	if typeof(producao) != TYPE_DICTIONARY or (producao as Dictionary).is_empty():
		return _recusa(RECUSA_NADA_A_COLETAR)
	var quantidade := producao_pronta(canto, agora)
	if quantidade <= 0:
		var intervalo := intervalo_da_producao(producao)
		return _recusa(RECUSA_NADA_A_COLETAR, {"falta": maxf(0.0, float(_objetos[canto]["desde"]) + intervalo - agora)})
	return _aceita({
		"objeto": tipo, "quantidade": quantidade,
		"moedas": quantidade * maxi(0, int(producao.get("moedas", 0))),
		"xp": quantidade * maxi(0, int(producao.get("xp", 0))),
	})


## Recolhe o que a construção produziu: as moedas e o XP entram na hora.
func coletar_producao(canto: Vector2i, agora: float, id_op: String = "") -> Dictionary:
	if _ja_aplicada(id_op):
		return _repetida()
	var resultado := pode_coletar_producao(canto, agora)
	if not resultado["ok"]:
		return resultado
	if resultado.has("cresceu"):
		_objetos[canto]["tipo"] = String(resultado["cresceu"])
		_objetos[canto]["desde"] = agora
		resultado["niveis_ganhos"] = _ganhar_xp(int(resultado["xp"]))
		_somar_estatistica("potros_crescidos", 1)
		_registrar(id_op, TIPO_PRODUCAO, agora, {
			"objeto": String(resultado["objeto"]), "quantidade": 0, "moedas": 0,
			"xp": int(resultado["xp"]), "cresceu": String(resultado["cresceu"]),
		})
		return resultado
	var producao: Dictionary = dados_do_objeto(String(resultado["objeto"])).get("producao", {})
	var quantidade := int(resultado["quantidade"])
	# Filhote (garanhão): a cada `a_cada` recolhidas nasce um, que vai para
	# os guardados. Conta pelas estatísticas, igual no servidor.
	var filhote: Variant = producao.get("filhote", {})
	if typeof(filhote) == TYPE_DICTIONARY and not (filhote as Dictionary).is_empty():
		var chave := "filhotes_de_" + String(resultado["objeto"])
		var antes := int(estatisticas.get(chave, 0))
		_somar_estatistica(chave, quantidade)
		var a_cada := maxi(1, int((filhote as Dictionary).get("a_cada", 10)))
		var nascidos := floori((antes + quantidade) / float(a_cada)) - floori(antes / float(a_cada))
		if nascidos > 0:
			var tipo_do_filhote := String((filhote as Dictionary).get("tipo", ""))
			guardados[tipo_do_filhote] = quantos_guardados(tipo_do_filhote) + nascidos
			resultado["filhote"] = tipo_do_filhote
			resultado["filhotes"] = nascidos
	_material_da_producao(String(resultado["objeto"]), producao, quantidade, resultado)
	# Cheia, a contagem recomeça agora. Senão, o tempo que sobrou continua valendo.
	if quantidade >= maxi(1, int(producao.get("maximo", 1))):
		_objetos[canto]["desde"] = agora
	else:
		_objetos[canto]["desde"] = float(_objetos[canto]["desde"]) + quantidade * intervalo_da_producao(producao)
	moedas += int(resultado["moedas"])
	resultado["niveis_ganhos"] = _ganhar_xp(int(resultado["xp"]))
	_somar_estatistica("producao_coletada", quantidade)
	_somar_estatistica("moedas_ganhas", int(resultado["moedas"]))
	_registrar(id_op, TIPO_PRODUCAO, agora, {
		"objeto": String(resultado["objeto"]), "quantidade": quantidade,
		"moedas": int(resultado["moedas"]), "xp": int(resultado["xp"]),
	})
	return resultado


## O animal larga material de obra de vez em quando ("material": {"id",
## "a_cada"} na produção): a cada `a_cada` recolhidas, um. Conta pela
## estatística "material_de_<tipo>", igual no servidor. Põe "material" e
## "materiais_achados" no resultado.
func _material_da_producao(tipo: String, producao: Dictionary, quantidade: int, resultado: Dictionary) -> void:
	var regra: Variant = producao.get("material", {})
	if typeof(regra) != TYPE_DICTIONARY or dados_do_material(String((regra as Dictionary).get("id", ""))).is_empty():
		return
	var chave := "material_de_" + tipo
	var antes := int(estatisticas.get(chave, 0))
	_somar_estatistica(chave, quantidade)
	var a_cada := maxi(1, int((regra as Dictionary).get("a_cada", 10)))
	var achados := floori((antes + quantidade) / float(a_cada)) - floori(antes / float(a_cada))
	if achados <= 0:
		return
	var id := String((regra as Dictionary)["id"])
	materiais[id] = quantos_materiais(id) + achados
	resultado["material"] = id
	resultado["materiais_achados"] = int(resultado.get("materiais_achados", 0)) + achados


# --- Abrigo de animais (o estábulo) ---
#
# Item com "abrigo" em data/construcoes.json: {"aceita": "animal", "niveis":
# [{"vagas", "moedas", "materiais", "modelo"}]}. Pronto (sem obra), guarda
# animais do terreno, que saem do chão e continuam produzindo lá dentro.
# No objeto ficam "nivel" (1 é o primeiro) e "animais": [{"tipo", "desde"}].
# Um toque escova todos; o filhote nasce lá dentro se houver vaga.

func e_abrigo(tipo: String) -> bool:
	return not niveis_do_abrigo(tipo).is_empty()


## Os níveis do abrigo: [{"vagas", "moedas", "materiais", "modelo"}].
func niveis_do_abrigo(tipo: String) -> Array:
	var abrigo: Variant = dados_do_objeto(tipo).get("abrigo", {})
	if typeof(abrigo) != TYPE_DICTIONARY:
		return []
	var niveis: Variant = (abrigo as Dictionary).get("niveis", [])
	return niveis if typeof(niveis) == TYPE_ARRAY else []


## Nível do abrigo com o canto dado (1 é o primeiro), ou 0 se não é abrigo.
func abrigo_por_etapa(tipo: String) -> bool:
	return bool(dados_do_objeto(tipo).get("abrigo", {}).get("por_etapa", false))


func nivel_do_abrigo(canto: Vector2i) -> int:
	if not _objetos.has(canto) or not e_abrigo(String(_objetos[canto]["tipo"])):
		return 0
	var tipo := String(_objetos[canto]["tipo"])
	if abrigo_por_etapa(tipo):
		return etapa_da_obra(canto) + 1 if em_obra(canto) else niveis_do_abrigo(tipo).size()
	return clampi(int(_objetos[canto].get("nivel", 1)), 1, niveis_do_abrigo(String(_objetos[canto]["tipo"])).size())


func vagas_do_abrigo(canto: Vector2i) -> int:
	var nivel_atual := nivel_do_abrigo(canto)
	if nivel_atual <= 0:
		return 0
	return maxi(0, int((niveis_do_abrigo(String(_objetos[canto]["tipo"]))[nivel_atual - 1] as Dictionary).get("vagas", 0)))


## Os animais lá dentro: [{"tipo", "desde"}], na ordem em que entraram.
func animais_no_abrigo(canto: Vector2i) -> Array:
	if not _objetos.has(canto):
		return []
	return (_objetos[canto].get("animais", []) as Array).duplicate(true)


## Canto do primeiro abrigo pronto do terreno, ou SEM_CASA.
func abrigo_pronto() -> Vector2i:
	var cantos := _objetos.keys()
	cantos.sort()
	for canto: Vector2i in cantos:
		if e_abrigo(String(_objetos[canto]["tipo"])) and (not em_obra(canto) or (abrigo_por_etapa(String(_objetos[canto]["tipo"])) and vagas_do_abrigo(canto) > 0)):
			return canto
	return SEM_CASA


## Verdadeiro se o item é um animal que o abrigo aceita.
func animal_do_abrigo(tipo_do_abrigo: String, tipo: String) -> bool:
	var abrigo: Variant = dados_do_objeto(tipo_do_abrigo).get("abrigo", {})
	var aceita := String((abrigo as Dictionary).get("aceita", "animal")) if typeof(abrigo) == TYPE_DICTIONARY else "animal"
	return String(dados_do_objeto(tipo).get("tipo", "")) == aceita


func pode_guardar_no_abrigo(animal: Vector2i, abrigo: Vector2i) -> Dictionary:
	if not _objetos.has(animal) or not _objetos.has(abrigo):
		return _recusa(RECUSA_SEM_OBJETO)
	var tipo_do_abrigo := String(_objetos[abrigo]["tipo"])
	if not e_abrigo(tipo_do_abrigo):
		return _recusa(RECUSA_NAO_E_ABRIGO)
	if em_obra(abrigo) and (not abrigo_por_etapa(tipo_do_abrigo) or vagas_do_abrigo(abrigo) == 0):
		return _recusa(RECUSA_EM_OBRA)
	if not animal_do_abrigo(tipo_do_abrigo, String(_objetos[animal]["tipo"])):
		return _recusa(RECUSA_NAO_E_ANIMAL)
	if animais_no_abrigo(abrigo).size() >= vagas_do_abrigo(abrigo):
		return _recusa(RECUSA_ABRIGO_CHEIO, {"vagas": vagas_do_abrigo(abrigo)})
	return _aceita({"objeto": String(_objetos[animal]["tipo"])})


## Põe o animal do terreno no abrigo. Ele sai do chão e a produção continua
## contando de onde estava.
func guardar_no_abrigo(animal: Vector2i, abrigo: Vector2i) -> Dictionary:
	var resultado := pode_guardar_no_abrigo(animal, abrigo)
	if not resultado["ok"]:
		return resultado
	var dentro: Array = _objetos[abrigo].get("animais", [])
	dentro.append({"tipo": String(_objetos[animal]["tipo"]), "desde": float(_objetos[animal]["desde"])})
	_objetos[abrigo]["animais"] = dentro
	_objetos.erase(animal)
	_refazer_casas_dos_objetos()
	return resultado


## Tira do abrigo o animal da posição `indice`. Ele vai para os guardados,
## e o jogador escolhe onde soltar. A produção dele recomeça.
func soltar_do_abrigo(abrigo: Vector2i, indice: int) -> Dictionary:
	if not _objetos.has(abrigo) or not e_abrigo(String(_objetos[abrigo]["tipo"])):
		return _recusa(RECUSA_NAO_E_ABRIGO)
	var dentro: Array = _objetos[abrigo].get("animais", [])
	if indice < 0 or indice >= dentro.size():
		return _recusa(RECUSA_SEM_OBJETO)
	var tipo := String((dentro[indice] as Dictionary)["tipo"])
	dentro.remove_at(indice)
	_objetos[abrigo]["animais"] = dentro
	guardados[tipo] = quantos_guardados(tipo) + 1
	return _aceita({"objeto": tipo})


## Quanto o abrigo tem para escovar agora, sem mudar nada: {"ok", "moedas",
## "xp", "animais"} ou a recusa nada_a_coletar com "falta" (segundos até o
## próximo).
func pode_escovar_abrigo(canto: Vector2i, agora: float) -> Dictionary:
	if not _objetos.has(canto) or not e_abrigo(String(_objetos[canto]["tipo"])):
		return _recusa(RECUSA_NAO_E_ABRIGO)
	if em_obra(canto):
		return _recusa(RECUSA_EM_OBRA)
	var prontos := 0
	var moedas_ := 0
	var xp_ := 0
	var falta := INF
	for animal: Dictionary in animais_no_abrigo(canto):
		var conta := _conta_do_animal(String(animal["tipo"]), float(animal["desde"]), agora)
		if bool(conta["pronto"]):
			prontos += 1
			moedas_ += int(conta["moedas"])
			xp_ += int(conta["xp"])
		elif float(conta["falta"]) < falta:
			falta = float(conta["falta"])
	if prontos == 0:
		return _recusa(RECUSA_NADA_A_COLETAR, {"falta": 0.0 if falta == INF else falta})
	return _aceita({"objeto": String(_objetos[canto]["tipo"]), "animais": prontos, "moedas": moedas_, "xp": xp_})


## Quantos animais do abrigo estão prontos para escovar (o selo em cima dele).
func animais_prontos(canto: Vector2i, agora: float) -> int:
	if em_obra(canto):
		return 0
	var prontos := 0
	for animal: Dictionary in animais_no_abrigo(canto):
		if bool(_conta_do_animal(String(animal["tipo"]), float(animal["desde"]), agora)["pronto"]):
			prontos += 1
	return prontos


## Cada animal do abrigo, na ordem: {"tipo", "pronto", "falta", "moedas",
## "cresce"}. Para a janela do estábulo.
func estado_dos_animais(canto: Vector2i, agora: float) -> Array:
	var lista: Array = []
	for animal: Dictionary in animais_no_abrigo(canto):
		var conta := _conta_do_animal(String(animal["tipo"]), float(animal["desde"]), agora)
		lista.append({"tipo": String(animal["tipo"]), "pronto": bool(conta["pronto"]), "falta": float(conta["falta"]),
			"moedas": int(conta["moedas"]), "cresce": bool(conta["cresce"])})
	return lista


## Um animal: {"pronto", "falta", "quantidade", "moedas", "xp", "cresce"}.
func _conta_do_animal(tipo: String, desde: float, agora: float) -> Dictionary:
	var crescimento := crescimento_do_objeto(tipo)
	if not crescimento.is_empty():
		var falta_ := desde + float(crescimento.get("em_s", 0)) - agora
		return {"pronto": falta_ <= 0.0, "falta": maxf(0.0, falta_), "quantidade": 0, "moedas": 0,
			"xp": maxi(0, int(crescimento.get("xp", 0))), "cresce": true}
	var producao: Variant = dados_do_objeto(tipo).get("producao", {})
	if typeof(producao) != TYPE_DICTIONARY or (producao as Dictionary).is_empty():
		return {"pronto": false, "falta": INF, "quantidade": 0, "moedas": 0, "xp": 0, "cresce": false}
	var intervalo := intervalo_da_producao(producao)
	var quantidade := clampi(floori((agora - desde) / intervalo), 0, maxi(1, int(producao.get("maximo", 1))))
	return {"pronto": quantidade > 0, "falta": maxf(0.0, desde + intervalo - agora), "quantidade": quantidade,
		"moedas": quantidade * maxi(0, int(producao.get("moedas", 0))), "xp": quantidade * maxi(0, int(producao.get("xp", 0))),
		"cresce": false}


## Escova todos os animais prontos do abrigo de uma vez: as moedas e o XP
## entram na hora. O potrinho pronto cresce ali dentro; o filhote que nasce
## entra no abrigo se houver vaga, senão vai para os guardados.
func escovar_abrigo(canto: Vector2i, agora: float, id_op: String = "") -> Dictionary:
	if _ja_aplicada(id_op):
		return _repetida()
	var resultado := pode_escovar_abrigo(canto, agora)
	if not resultado["ok"]:
		return resultado
	var dentro: Array = _objetos[canto].get("animais", [])
	var nascidos: Array = []
	var cresceram: Array = []
	var quantidade_total := 0
	for animal: Dictionary in dentro:
		var tipo := String(animal["tipo"])
		var conta := _conta_do_animal(tipo, float(animal["desde"]), agora)
		if not bool(conta["pronto"]):
			continue
		if bool(conta["cresce"]):
			var vira: Array = crescimento_do_objeto(tipo).get("vira", [])
			var novo := String(vira[int(estatisticas.get("potros_crescidos", 0)) % vira.size()])
			_somar_estatistica("potros_crescidos", 1)
			animal["tipo"] = novo
			animal["desde"] = agora
			cresceram.append(novo)
			continue
		var producao: Dictionary = dados_do_objeto(tipo).get("producao", {})
		var quantidade := int(conta["quantidade"])
		quantidade_total += quantidade
		var filhote: Variant = producao.get("filhote", {})
		if typeof(filhote) == TYPE_DICTIONARY and not (filhote as Dictionary).is_empty():
			var chave := "filhotes_de_" + tipo
			var antes := int(estatisticas.get(chave, 0))
			_somar_estatistica(chave, quantidade)
			var a_cada := maxi(1, int((filhote as Dictionary).get("a_cada", 10)))
			for i in floori((antes + quantidade) / float(a_cada)) - floori(antes / float(a_cada)):
				nascidos.append(String((filhote as Dictionary).get("tipo", "")))
		_material_da_producao(tipo, producao, quantidade, resultado)
		if quantidade >= maxi(1, int(producao.get("maximo", 1))):
			animal["desde"] = agora
		else:
			animal["desde"] = float(animal["desde"]) + quantidade * intervalo_da_producao(producao)
	var para_os_guardados := 0
	for tipo_do_filhote: String in nascidos:
		if dentro.size() < vagas_do_abrigo(canto):
			dentro.append({"tipo": tipo_do_filhote, "desde": agora})
		else:
			guardados[tipo_do_filhote] = quantos_guardados(tipo_do_filhote) + 1
			para_os_guardados += 1
	_objetos[canto]["animais"] = dentro
	if not nascidos.is_empty():
		resultado["filhote"] = String(nascidos[0])
		resultado["filhotes"] = nascidos.size()
		resultado["filhotes_nos_guardados"] = para_os_guardados
	if not cresceram.is_empty():
		resultado["cresceram"] = cresceram
	moedas += int(resultado["moedas"])
	resultado["niveis_ganhos"] = _ganhar_xp(int(resultado["xp"]))
	_somar_estatistica("producao_coletada", quantidade_total)
	_somar_estatistica("moedas_ganhas", int(resultado["moedas"]))
	_registrar(id_op, TIPO_PRODUCAO, agora, {
		"objeto": String(resultado["objeto"]), "quantidade": quantidade_total,
		"moedas": int(resultado["moedas"]), "xp": int(resultado["xp"]),
	})
	return resultado


## O que a próxima melhoria do abrigo custa: {"ok", "nivel", "vagas",
## "moedas", "materiais"} ou a recusa.
func pode_melhorar_abrigo(canto: Vector2i) -> Dictionary:
	if not _objetos.has(canto) or not e_abrigo(String(_objetos[canto]["tipo"])):
		return _recusa(RECUSA_NAO_E_ABRIGO)
	if em_obra(canto):
		return _recusa(RECUSA_EM_OBRA)
	var niveis := niveis_do_abrigo(String(_objetos[canto]["tipo"]))
	var atual := nivel_do_abrigo(canto)
	if atual >= niveis.size():
		return _recusa(RECUSA_NIVEL_MAXIMO)
	var proximo: Dictionary = niveis[atual]
	var preco := maxi(0, int(proximo.get("moedas", 0)))
	var receita: Dictionary = proximo.get("materiais", {})
	var custo := {"nivel": atual + 1, "vagas": int(proximo.get("vagas", 0)), "moedas": preco, "materiais": receita.duplicate()}
	if moedas < preco:
		return _recusa(RECUSA_SEM_MOEDAS, custo.merged({"falta": preco - moedas}))
	for id: String in receita:
		if quantos_materiais(id) < int(receita[id]):
			return _recusa(RECUSA_SEM_MATERIAL, custo.merged({"material": id, "falta": int(receita[id]) - quantos_materiais(id)}))
	return _aceita(custo)


## Sobe o abrigo um nível: paga as moedas e o material, e ganha vagas.
func melhorar_abrigo(canto: Vector2i, agora: float, id_op: String = "") -> Dictionary:
	if _ja_aplicada(id_op):
		return _repetida()
	var resultado := pode_melhorar_abrigo(canto)
	if not resultado["ok"]:
		return resultado
	moedas -= int(resultado["moedas"])
	var receita: Dictionary = resultado["materiais"]
	for id: String in receita:
		materiais[id] = quantos_materiais(id) - int(receita[id])
		if int(materiais[id]) <= 0:
			materiais.erase(id)
	_objetos[canto]["nivel"] = int(resultado["nivel"])
	_registrar(id_op, TIPO_MELHORIA_DO_ABRIGO, agora, {
		"objeto": String(_objetos[canto]["tipo"]), "nivel": int(resultado["nivel"]), "moedas": -int(resultado["moedas"]),
	})
	return resultado


## Põe em `destino` o nível e os animais do abrigo (para o save e o servidor).
func _copiar_abrigo(origem: Dictionary, destino: Dictionary) -> void:
	if not e_abrigo(String(origem["tipo"])) or (origem.has("obra") and not abrigo_por_etapa(String(origem["tipo"]))):
		return
	destino["nivel"] = maxi(1, int(origem.get("nivel", 1)))
	destino["animais"] = (origem.get("animais", []) as Array).duplicate(true)


## Lê do save o nível e os animais de um abrigo, só com o que as regras conhecem.
func _ler_abrigo(tipo: String, item: Dictionary, destino: Dictionary) -> void:
	destino["nivel"] = clampi(int(item.get("nivel", 1)), 1, maxi(1, niveis_do_abrigo(tipo).size()))
	var dentro: Array = []
	var lista: Variant = item.get("animais", [])
	if typeof(lista) == TYPE_ARRAY:
		for animal: Variant in lista:
			if typeof(animal) == TYPE_DICTIONARY and animal_do_abrigo(tipo, String(animal.get("tipo", ""))):
				dentro.append({"tipo": String(animal["tipo"]), "desde": float(animal.get("desde", 0.0))})
	destino["animais"] = dentro


# --- Obras por etapas ---
#
# Prédio com "obra" em data/construcoes.json não é comprado pronto. O jogador
# começa a obra num lugar do terreno (paga o custo inicial) e entrega os
# materiais de cada etapa, de uma vez ou aos poucos. No terreno, a obra é o
# objeto com o campo "obra": {"etapa": índice da etapa que recebe material,
# "entregue": {material: quantidade}}. Objeto sem "obra" está pronto.

## Etapas da obra do item: [{"nome", "feito", "materiais": {id: quantidade}}].
## Vazio quando o item é comprado pronto.
func etapas_da_obra(tipo: String) -> Array:
	var obra: Variant = dados_do_objeto(tipo).get("obra", {})
	if typeof(obra) != TYPE_DICTIONARY:
		return []
	var etapas: Variant = (obra as Dictionary).get("etapas", [])
	return etapas if typeof(etapas) == TYPE_ARRAY else []


func tem_obra(tipo: String) -> bool:
	return not etapas_da_obra(tipo).is_empty()


## Verdadeiro se o objeto com o canto em `canto` ainda está em obra.
func em_obra(canto: Vector2i) -> bool:
	return _objetos.has(canto) and (_objetos[canto] as Dictionary).has("obra")


## Etapa em que a obra está (0 é a primeira), ou -1 se não há obra ali.
func etapa_da_obra(canto: Vector2i) -> int:
	if not em_obra(canto):
		return -1
	return maxi(0, int(_objetos[canto]["obra"].get("etapa", 0)))


func dados_do_material(id: String) -> Dictionary:
	var itens: Variant = _construcoes.get("materiais", {})
	if typeof(itens) != TYPE_DICTIONARY:
		return {}
	var dados: Variant = (itens as Dictionary).get(id, {})
	return dados if typeof(dados) == TYPE_DICTIONARY else {}


## Ids dos materiais, na ordem de data/construcoes.json.
func ids_dos_materiais() -> Array:
	var itens: Variant = _construcoes.get("materiais", {})
	return (itens as Dictionary).keys() if typeof(itens) == TYPE_DICTIONARY else []


func quantos_materiais(id: String) -> int:
	return maxi(0, int(materiais.get(id, 0)))


## Quanto custa o prédio inteiro comprando todo o material: o custo inicial
## mais o preço de cada material da receita.
func custo_total_da_obra(tipo: String) -> int:
	var total := maxi(0, int(dados_do_objeto(tipo).get("moedas", 0)))
	for etapa: Variant in etapas_da_obra(tipo):
		var receita: Dictionary = (etapa as Dictionary).get("materiais", {})
		for id: String in receita:
			total += int(receita[id]) * maxi(0, int(dados_do_material(id).get("moedas", 0)))
	return total


## Como está a obra: {"tipo", "etapa", "etapas", "nome", "itens": [{"id",
## "precisa", "entregue", "falta", "tem"}], "pode_entregar"}. Vazio se não há
## obra no canto.
func situacao_da_obra(canto: Vector2i) -> Dictionary:
	if not em_obra(canto):
		return {}
	var tipo := String(_objetos[canto]["tipo"])
	var etapas := etapas_da_obra(tipo)
	var etapa := etapa_da_obra(canto)
	var dados: Dictionary = etapas[etapa] if etapa < etapas.size() else {}
	var receita: Dictionary = dados.get("materiais", {})
	var entregue: Dictionary = _objetos[canto]["obra"].get("entregue", {})
	var itens: Array = []
	var pode := receita.is_empty()
	for id: String in receita:
		var precisa := maxi(0, int(receita[id]))
		var ja := mini(precisa, maxi(0, int(entregue.get(id, 0))))
		var tem := quantos_materiais(id)
		if precisa - ja > 0 and tem > 0:
			pode = true
		itens.append({"id": id, "precisa": precisa, "entregue": ja, "falta": precisa - ja, "tem": tem})
	return {
		"tipo": tipo, "etapa": etapa, "etapas": etapas.size(),
		"nome": String(dados.get("nome", "")), "itens": itens, "pode_entregar": pode,
	}


func pode_iniciar_obra(tipo: String, canto: Vector2i, rot: int = 0) -> Dictionary:
	if dados_do_objeto(tipo).is_empty():
		return _recusa(RECUSA_OBJETO_DESCONHECIDO)
	if not tem_obra(tipo):
		return _recusa(RECUSA_SEM_OBRA)
	var resultado := _pode_pagar_objeto(tipo)
	if not resultado["ok"]:
		return resultado
	var motivo := _objeto_cabe_no_passo(tipo, canto, rot)
	if motivo != "":
		return _recusa(motivo)
	return resultado


## Só o que não depende do lugar: nível, limite e moedas. É o que a loja
## confere antes de o jogador escolher onde vai a obra.
func pode_pagar_obra(tipo: String) -> Dictionary:
	if dados_do_objeto(tipo).is_empty():
		return _recusa(RECUSA_OBJETO_DESCONHECIDO)
	if not tem_obra(tipo):
		return _recusa(RECUSA_SEM_OBRA)
	return _pode_pagar_objeto(tipo)


## Começa a obra com o canto em `canto`: cobra o custo inicial, reserva as
## casas e põe o canteiro de obras. A obra já conta para o limite do prédio.
func iniciar_obra(tipo: String, canto: Vector2i, rot: int = 0, agora: float = 0.0, id_op: String = "") -> Dictionary:
	if _ja_aplicada(id_op):
		return _repetida()
	var resultado := pode_iniciar_obra(tipo, canto, rot)
	if not resultado["ok"]:
		return resultado
	moedas -= int(resultado["moedas"])
	_objetos[canto] = {"tipo": tipo, "rot": posmod(rot, 4), "desde": agora, "obra": {"etapa": 0, "entregue": {}}}
	_refazer_casas_dos_objetos()
	_somar_estatistica("objetos_comprados", 1)
	_registrar(id_op, TIPO_OBRA, agora, {"objeto": tipo, "moedas": -int(resultado["moedas"])})
	return resultado


## `etapa` é a etapa que o jogador estava vendo (-1 = a que estiver). Se a
## obra já está em outra, a entrega é recusada.
func pode_entregar_material(canto: Vector2i, etapa: int = -1) -> Dictionary:
	if not _objetos.has(canto):
		return _recusa(RECUSA_SEM_OBJETO)
	if not em_obra(canto):
		return _recusa(RECUSA_OBRA_CONCLUIDA)
	var atual := etapa_da_obra(canto)
	if etapa >= 0 and etapa != atual:
		return _recusa(RECUSA_ETAPA_ERRADA, {"etapa": atual})
	var situacao := situacao_da_obra(canto)
	if not bool(situacao["pode_entregar"]):
		return _recusa(RECUSA_SEM_MATERIAL)
	return _aceita({"objeto": String(situacao["tipo"]), "etapa": atual})


## Entrega à obra o que o jogador tem dos materiais que a etapa ainda pede.
## Pode ser parte. Quando a etapa fecha, a obra avança UMA etapa; na última, o
## prédio fica pronto e a produção passa a contar de `agora`. Devolve
## "entregues" ({material: quantidade}), "avancou" e "concluida".
func entregar_material(canto: Vector2i, agora: float = 0.0, id_op: String = "", etapa: int = -1) -> Dictionary:
	if _ja_aplicada(id_op):
		return _repetida()
	var resultado := pode_entregar_material(canto, etapa)
	if not resultado["ok"]:
		return resultado
	var situacao := situacao_da_obra(canto)
	var obra: Dictionary = _objetos[canto]["obra"]
	var entregue: Dictionary = (obra.get("entregue", {}) as Dictionary).duplicate()
	var entregues := {}
	var total := 0
	var completa := true
	for item: Dictionary in situacao["itens"]:
		var id := String(item["id"])
		var dar := mini(int(item["falta"]), int(item["tem"]))
		if dar > 0:
			entregue[id] = int(item["entregue"]) + dar
			materiais[id] = quantos_materiais(id) - dar
			entregues[id] = dar
			total += dar
		if int(item["falta"]) - dar > 0:
			completa = false
	var concluida := false
	if completa:
		if int(situacao["etapa"]) + 1 >= int(situacao["etapas"]):
			concluida = true
			(_objetos[canto] as Dictionary).erase("obra")
			_objetos[canto]["desde"] = agora
			_somar_estatistica("obras_concluidas", 1)
		else:
			_objetos[canto]["obra"] = {"etapa": int(situacao["etapa"]) + 1, "entregue": {}}
	else:
		_objetos[canto]["obra"] = {"etapa": int(situacao["etapa"]), "entregue": entregue}
	resultado.merge({"entregues": entregues, "quantidade": total, "avancou": completa, "concluida": concluida})
	_registrar(id_op, TIPO_ENTREGA, agora, {
		"objeto": String(situacao["tipo"]), "etapa": int(situacao["etapa"]),
		"quantidade": total, "avancou": completa, "concluida": concluida,
	})
	return resultado


func pode_comprar_material(id: String, quantidade: int) -> Dictionary:
	var dados := dados_do_material(id)
	if dados.is_empty():
		return _recusa(RECUSA_MATERIAL_DESCONHECIDO)
	if quantidade <= 0 or quantidade > 999:
		return _recusa(RECUSA_QUANTIDADE_INVALIDA)
	var minimo := maxi(1, int(dados.get("nivel_minimo", 1)))
	if nivel < minimo:
		return _recusa(RECUSA_NIVEL_BAIXO, {"nivel": minimo})
	var total := maxi(0, int(dados.get("moedas", 0))) * quantidade
	if moedas < total:
		return _recusa(RECUSA_SEM_MOEDAS, {"falta": total - moedas})
	# Material não sai por moedas (Vitor, 2026-12-13): vem da colheita e dos
	# amigos, e quem tem pressa completa com Gemas.
	var total_em_gemas := maxi(0, int(dados.get("gemas", 0))) * quantidade
	if gemas < total_em_gemas:
		return _recusa(RECUSA_SEM_GEMAS, {"falta": total_em_gemas - gemas})
	return _aceita({"material": id, "quantidade": quantidade, "moedas": total, "gemas": total_em_gemas})


## Compra material de obra na Feirinha.
func comprar_material(id: String, quantidade: int, agora: float = 0.0, id_op: String = "") -> Dictionary:
	if _ja_aplicada(id_op):
		return _repetida()
	var resultado := pode_comprar_material(id, quantidade)
	if not resultado["ok"]:
		return resultado
	moedas -= int(resultado["moedas"])
	gemas -= int(resultado["gemas"])
	materiais[id] = quantos_materiais(id) + quantidade
	_registrar(id_op, TIPO_MATERIAL, agora, {"material": id, "quantidade": quantidade, "moedas": -int(resultado["moedas"])})
	return resultado


## Depois de contar uma colheita: de tantas em tantas, o jogador acha um
## material da lista de "achados", em rodízio. Devolve o material ou ''. A
## mesma conta do servidor.
func _achado_da_colheita() -> String:
	var achados: Variant = _construcoes.get("achados", {})
	if typeof(achados) != TYPE_DICTIONARY:
		return ""
	var cada := maxi(0, int((achados as Dictionary).get("a_cada_colheitas", 0)))
	var lista: Variant = (achados as Dictionary).get("materiais", [])
	if cada == 0 or typeof(lista) != TYPE_ARRAY or (lista as Array).is_empty():
		return ""
	var colheitas := int(estatisticas.get("colheitas", 0))
	if colheitas <= 0 or colheitas % cada != 0:
		return ""
	@warning_ignore("integer_division")
	var id := String(lista[(colheitas / cada - 1) % (lista as Array).size()])
	if dados_do_material(id).is_empty():
		return ""
	materiais[id] = quantos_materiais(id) + 1
	return id


# --- Ferramentas ---

func dados_da_ferramenta(id: String) -> Dictionary:
	var itens: Dictionary = _construcoes.get("ferramentas", {})
	var dados: Variant = itens.get(id, {})
	return dados if typeof(dados) == TYPE_DICTIONARY else {}


func ids_das_ferramentas() -> Array:
	var itens: Dictionary = _construcoes.get("ferramentas", {})
	return itens.keys()


func tem_ferramenta(id: String) -> bool:
	return ferramentas.has(id)


func pode_comprar_ferramenta(id: String) -> Dictionary:
	var dados := dados_da_ferramenta(id)
	if dados.is_empty():
		return _recusa(RECUSA_FERRAMENTA_DESCONHECIDA)
	if tem_ferramenta(id):
		return _recusa(RECUSA_JA_TEM)
	var minimo := maxi(1, int(dados.get("nivel_minimo", 1)))
	if nivel < minimo:
		return _recusa(RECUSA_NIVEL_BAIXO, {"nivel": minimo})
	var preco := maxi(0, int(dados.get("moedas", 0)))
	if moedas < preco:
		return _recusa(RECUSA_SEM_MOEDAS, {"falta": preco - moedas})
	return _aceita({"ferramenta": id, "moedas": preco})


## Compra a ferramenta. Ela vale para sempre, a partir da hora da compra.
func comprar_ferramenta(id: String, agora: float = 0.0, id_op: String = "") -> Dictionary:
	if _ja_aplicada(id_op):
		return _repetida()
	var resultado := pode_comprar_ferramenta(id)
	if not resultado["ok"]:
		return resultado
	moedas -= int(resultado["moedas"])
	ferramentas.append(id)
	_registrar(id_op, TIPO_FERRAMENTA, agora, {"ferramenta": id, "moedas": -int(resultado["moedas"])})
	return resultado


## Por quanto multiplicar a duração de uma ação (data/jogo.json, "acoes"),
## somando as ferramentas compradas. 1.0 sem ferramenta.
func fator_da_acao(acao: String) -> float:
	var fator := 1.0
	for id in ferramentas:
		var efeito: Dictionary = dados_da_ferramenta(id).get("efeito", {})
		if String(efeito.get("acao", "")) == acao:
			fator *= clampf(float(efeito.get("duracao_pct", 100)) / 100.0, 0.05, 1.0)
	return fator


## Por quanto multiplicar a velocidade do personagem.
func fator_de_velocidade() -> float:
	var fator := 1.0
	for id in ferramentas:
		var efeito: Dictionary = dados_da_ferramenta(id).get("efeito", {})
		if efeito.has("velocidade_pct"):
			fator *= maxf(1.0, float(efeito.get("velocidade_pct", 100)) / 100.0)
	return fator


# --- Missões e conquistas ---

## Nome da estatística que conta as missões resgatadas de cada período.
const ESTATISTICA_DO_PERIODO := {
	"diaria": "missoes_diarias_resgatadas",
	"semanal": "missoes_semanais_resgatadas",
	"mensal": "missoes_mensais_resgatadas",
}


## Valor atual de uma estatística. As que começam com "@" não são totais
## guardados: "@nivel" é o nível e "@casas" o tamanho da área.
func valor_da_estatistica(nome: String) -> int:
	match nome:
		"@nivel":
			return nivel
		"@casas":
			return casas_da_area()
	return int(estatisticas.get(nome, 0))


## Troca as missões dos períodos que viraram. Devolve se alguma mudou.
## Quem chama informa o instante atual; no jogo online é a hora do servidor.
func renovar_missoes(agora: float) -> bool:
	var periodos: Variant = _regras_das_missoes.get("periodos", {})
	if typeof(periodos) != TYPE_DICTIONARY:
		return false
	var deslocamento := int(_regras_das_missoes.get("deslocamento_do_dia_h", 0))
	var mudou := false
	for tipo in Missoes.TIPOS:
		if not (periodos as Dictionary).has(tipo):
			continue
		var periodo := Missoes.periodo(tipo, agora, deslocamento)
		var atual: Dictionary = missoes.get(tipo, {})
		if not atual.is_empty() and int(atual.get("periodo", -1)) == int(periodo["numero"]):
			continue
		missoes[tipo] = {
			"periodo": int(periodo["numero"]),
			"fim": float(periodo["fim"]),
			"lista": Missoes.gerar(periodos[tipo], int(periodo["numero"]), nivel, valor_da_estatistica),
		}
		mudou = true
	return mudou


## As missões de um período, com o progresso de agora:
## [{"id", "estatistica", "alvo", "progresso", "moedas", "xp", "resgatada", "completa"}].
func missoes_do_periodo(tipo: String) -> Array:
	var lista: Array = []
	var atual: Dictionary = missoes.get(tipo, {})
	for missao: Variant in atual.get("lista", []):
		if typeof(missao) != TYPE_DICTIONARY:
			continue
		var item: Dictionary = (missao as Dictionary).duplicate()
		var alvo := maxi(1, int(item.get("alvo", 1)))
		var progresso := clampi(valor_da_estatistica(String(item.get("estatistica", ""))) - int(item.get("inicio", 0)), 0, alvo)
		item["progresso"] = progresso
		item["completa"] = progresso >= alvo
		lista.append(item)
	return lista


## Instante em que o período atual acaba (0 se ainda não há missões).
func fim_do_periodo(tipo: String) -> float:
	var atual: Dictionary = missoes.get(tipo, {})
	return float(atual.get("fim", 0.0))


func pode_resgatar_missao(tipo: String, id: String, agora: float) -> Dictionary:
	var atual: Dictionary = missoes.get(tipo, {})
	# Período que já virou: a missão não vale mais.
	if atual.is_empty() or agora >= float(atual.get("fim", 0.0)):
		return _recusa(RECUSA_MISSAO_DESCONHECIDA)
	for missao: Dictionary in missoes_do_periodo(tipo):
		if String(missao.get("id", "")) != id:
			continue
		if bool(missao.get("resgatada", false)):
			return _recusa(RECUSA_JA_RESGATADA)
		if not bool(missao["completa"]):
			return _recusa(RECUSA_MISSAO_INCOMPLETA, {"falta": int(missao["alvo"]) - int(missao["progresso"])})
		return _aceita({"periodo": tipo, "missao": id, "moedas": int(missao.get("moedas", 0)), "xp": int(missao.get("xp", 0))})
	return _recusa(RECUSA_MISSAO_DESCONHECIDA)


## Entrega a recompensa de uma missão completa. Cada missão vale uma vez.
func resgatar_missao(tipo: String, id: String, agora: float, id_op: String = "") -> Dictionary:
	if _ja_aplicada(id_op):
		return _repetida()
	var resultado := pode_resgatar_missao(tipo, id, agora)
	if not resultado["ok"]:
		return resultado
	for missao: Dictionary in missoes[tipo]["lista"]:
		if String(missao.get("id", "")) == id:
			missao["resgatada"] = true
	moedas += int(resultado["moedas"])
	resultado["niveis_ganhos"] = _ganhar_xp(int(resultado["xp"]))
	_somar_estatistica("missoes_resgatadas", 1)
	_somar_estatistica(String(ESTATISTICA_DO_PERIODO.get(tipo, "missoes_resgatadas_outras")), 1)
	_registrar(id_op, TIPO_MISSAO, agora, {"periodo": tipo, "missao": id, "moedas": int(resultado["moedas"]), "xp": int(resultado["xp"])})
	return resultado


## As conquistas de data/missoes.json com a situação de agora:
## [{"id", "nome", "texto", "valor", "marco", "marcos", "alvo", "moedas", "xp", "completa", "pode_resgatar"}].
## "marco" é quantos marcos já foram resgatados; "alvo", "moedas" e "xp" são
## os do próximo marco.
func situacao_das_conquistas() -> Array:
	var lista: Array = []
	var definicoes: Variant = _regras_das_missoes.get("conquistas", [])
	if typeof(definicoes) != TYPE_ARRAY:
		return lista
	for definicao: Variant in definicoes:
		if typeof(definicao) != TYPE_DICTIONARY:
			continue
		var id := String(definicao.get("id", ""))
		var marcos: Array = definicao.get("marcos", [])
		var feito := clampi(int(conquistas.get(id, 0)), 0, marcos.size())
		var valor := valor_da_estatistica(String(definicao.get("estatistica", "")))
		var item := {
			"id": id, "nome": String(definicao.get("nome", id)), "texto": String(definicao.get("texto", "")),
			"valor": valor, "marco": feito, "marcos": marcos.size(), "completa": feito >= marcos.size(),
			"alvo": 0, "moedas": 0, "xp": 0, "pode_resgatar": false,
		}
		if feito < marcos.size():
			var proximo: Dictionary = marcos[feito]
			item["alvo"] = int(proximo.get("alvo", 0))
			item["moedas"] = int(proximo.get("moedas", 0))
			item["xp"] = int(proximo.get("xp", 0))
			item["pode_resgatar"] = valor >= int(item["alvo"])
		lista.append(item)
	return lista


func pode_resgatar_conquista(id: String) -> Dictionary:
	for item: Dictionary in situacao_das_conquistas():
		if String(item["id"]) != id:
			continue
		if bool(item["completa"]):
			return _recusa(RECUSA_CONQUISTA_COMPLETA)
		if not bool(item["pode_resgatar"]):
			return _recusa(RECUSA_MISSAO_INCOMPLETA, {"falta": int(item["alvo"]) - int(item["valor"])})
		return _aceita({"conquista": id, "marco": int(item["marco"]) + 1, "moedas": int(item["moedas"]), "xp": int(item["xp"])})
	return _recusa(RECUSA_CONQUISTA_DESCONHECIDA)


## Entrega a recompensa do próximo marco da conquista.
func resgatar_conquista(id: String, agora: float = 0.0, id_op: String = "") -> Dictionary:
	if _ja_aplicada(id_op):
		return _repetida()
	var resultado := pode_resgatar_conquista(id)
	if not resultado["ok"]:
		return resultado
	conquistas[id] = int(resultado["marco"])
	moedas += int(resultado["moedas"])
	resultado["niveis_ganhos"] = _ganhar_xp(int(resultado["xp"]))
	_registrar(id_op, TIPO_CONQUISTA, agora, {"conquista": id, "marco": int(resultado["marco"]), "moedas": int(resultado["moedas"]), "xp": int(resultado["xp"])})
	return resultado


## Quantas recompensas estão prontas para resgatar, de missões e conquistas.
func recompensas_prontas(agora: float) -> int:
	var total := 0
	for tipo in Missoes.TIPOS:
		if agora >= fim_do_periodo(tipo):
			continue
		for missao: Dictionary in missoes_do_periodo(tipo):
			if bool(missao["completa"]) and not bool(missao.get("resgatada", false)):
				total += 1
	for item: Dictionary in situacao_das_conquistas():
		if bool(item["pode_resgatar"]):
			total += 1
	return total


# --- Salvar e carregar ---

## Estado completo da fazenda, só com tipos que cabem num JSON.
func para_dicionario() -> Dictionary:
	var casas: Array = []
	for casa: Vector2i in _casas:
		var dados: Dictionary = _casas[casa]
		casas.append({
			"x": casa.x,
			"y": casa.y,
			"cultura": String(dados["cultura"]) if dados["estado"] == Estado.PLANTADO else "",
			"plantado_em": float(dados["plantado_em"]),
		})
		if dados.get("sem_arar", false):
			casas[-1]["sem_arar"] = true
	return {
		"moedas": moedas,
		"gemas": gemas,
		"bonus": bonus.duplicate(),
		"nivel": nivel,
		"xp": xp,
		"sementes": sementes.duplicate(),
		"colheita": colheita.duplicate(),
		"tiles_colocados": tiles_colocados,
		"terrenos": _terrenos.duplicate(),
		"deposito": {"nivel": nivel_do_deposito, "x": _canto_do_deposito.x, "y": _canto_do_deposito.y},
		"casas": casas,
		"historico": historico.duplicate(true),
		"estatisticas": estatisticas.duplicate(),
		"operacoes": _operacoes.duplicate(),
		"objetos": objetos(),
		"cercas": cercas(),
		"guardados": guardados.duplicate(),
		"materiais": materiais.duplicate(),
		"ferramentas": ferramentas.duplicate(),
		"missoes": missoes.duplicate(true),
		"conquistas": conquistas.duplicate(),
	}


## Troca o estado pelo de `dados` (formato de `para_dicionario`). Campo que
## falta fica com o valor de uma fazenda nova. O que não existe mais nas regras
## (cultura ou terreno removido, casa fora da área) é deixado de fora.
func carregar(dados: Dictionary) -> void:
	moedas = maxi(0, int(dados.get("moedas", moedas)))
	gemas = maxi(0, int(dados.get("gemas", gemas)))
	var bonus_guardado: Variant = dados.get("bonus", {})
	bonus = (bonus_guardado as Dictionary).duplicate() if typeof(bonus_guardado) == TYPE_DICTIONARY else {}
	nivel = clampi(int(dados.get("nivel", 1)), 1, nivel_maximo())
	xp = maxi(0, int(dados.get("xp", 0)))
	tiles_colocados = maxi(0, int(dados.get("tiles_colocados", 0)))

	sementes = _so_culturas_conhecidas(dados.get("sementes", sementes))
	colheita = _so_culturas_conhecidas(dados.get("colheita", {}))

	_terrenos = [ID_DO_TERRENO_INICIAL]
	var terrenos: Array = dados.get("terrenos", [])
	for id: Variant in terrenos:
		var texto := String(id)
		if _terrenos.has(texto):
			continue
		var sozinha := casa_do_id(texto)
		if not _definicao_do_terreno(texto).is_empty() or (sozinha != SEM_CASA and estagio_da_casa(sozinha) >= 0):
			_terrenos.append(texto)
	_refazer_area()

	var guardado: Variant = dados.get("deposito", {})
	var deposito: Dictionary = guardado if typeof(guardado) == TYPE_DICTIONARY else {}
	nivel_do_deposito = clampi(int(deposito.get("nivel", 1)), 1, nivel_maximo_do_deposito())
	var canto_inicial := _canto_inicial_do_deposito()
	_canto_do_deposito = Vector2i(int(deposito.get("x", canto_inicial.x)), int(deposito.get("y", canto_inicial.y)))

	_casas.clear()
	_unidades_dos_canteiros.clear()
	_objetos.clear()
	_casas_dos_objetos.clear()
	var casas: Array = dados.get("casas", [])
	for item: Variant in casas:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var casa := Vector2i(int(item.get("x", 0)), int(item.get("y", 0)))
		# Canteiro fora da área ou em cima de outro fica de fora (o servidor
		# não deixa isso acontecer; aqui é só defesa).
		if motivo_do_lugar(retangulo_do_canteiro(casa), SEM_CASA, SEM_CASA, true) != "":
			continue
		var cultura := String(item.get("cultura", ""))
		if cultura != "" and _culturas.has(cultura):
			_casas[casa] = {"estado": Estado.PLANTADO, "cultura": cultura, "plantado_em": float(item.get("plantado_em", 0.0))}
		else:
			_casas[casa] = {"estado": Estado.TERRA, "cultura": "", "plantado_em": 0.0}
			if bool(item.get("sem_arar", false)):
				_casas[casa]["sem_arar"] = true
		_marcar_canteiro(casa)
	tiles_colocados = maxi(tiles_colocados, _casas.size())
	_acomodar_deposito()
	_carregar_objetos(dados)
	_carregar_cercas(dados)
	_carregar_missoes(dados)

	historico.clear()
	var transacoes: Array = dados.get("historico", [])
	for transacao: Variant in transacoes:
		if typeof(transacao) == TYPE_DICTIONARY:
			historico.append(transacao)
	var totais: Variant = dados.get("estatisticas", {})
	estatisticas = (totais as Dictionary).duplicate() if typeof(totais) == TYPE_DICTIONARY else {}

	_operacoes.clear()
	_operacoes_vistas.clear()
	var operacoes: Array = dados.get("operacoes", [])
	for id: Variant in operacoes:
		_operacoes.append(String(id))
		_operacoes_vistas[String(id)] = true


# --- Apoio ---

## Refaz o conjunto de casas da área e o estágio atual a partir dos terrenos.
func _refazer_area() -> void:
	_area.clear()
	_estagio_atual = 0
	for id in _terrenos:
		var casas := retangulo_do_terreno(id)
		for x in range(casas.position.x, casas.end.x):
			for y in range(casas.position.y, casas.end.y):
				_area[Vector2i(x, y)] = true
		_estagio_atual = maxi(_estagio_atual, estagio_do_terreno(id))


## Quantas casas do terreno ainda não são do jogador.
func _casas_livres_do_terreno(id: String) -> int:
	var casas := retangulo_do_terreno(id)
	var livres := 0
	for x in range(casas.position.x, casas.end.x):
		for y in range(casas.position.y, casas.end.y):
			if not _area.has(Vector2i(x, y)):
				livres += 1
	return livres


## Verdadeiro se a casa divide um lado com alguma casa da área.
func _casa_encosta_na_area(casa: Vector2i) -> bool:
	for lado: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
		if _area.has(casa + lado):
			return true
	return false


func _refazer_casas_dos_objetos() -> void:
	_casas_dos_objetos.clear()
	for canto: Vector2i in _objetos:
		var casas := Rect2i(canto, tamanho_do_objeto(String(_objetos[canto]["tipo"]), int(_objetos[canto]["rot"])))
		for x in range(casas.position.x, casas.end.x):
			for y in range(casas.position.y, casas.end.y):
				_casas_dos_objetos[Vector2i(x, y)] = canto


## Lê do save as construções, os guardados e as ferramentas. Item que não
## existe mais sai. Objeto que não cabe onde estava volta para os guardados.
func _carregar_objetos(dados: Dictionary) -> void:
	guardados = {}
	var guardado: Variant = dados.get("guardados", {})
	if typeof(guardado) == TYPE_DICTIONARY:
		for tipo: Variant in (guardado as Dictionary):
			if not dados_do_objeto(String(tipo)).is_empty() and int(guardado[tipo]) > 0:
				guardados[String(tipo)] = int(guardado[tipo])
	var devolucao := {}
	var lista: Variant = dados.get("objetos", [])
	if typeof(lista) == TYPE_ARRAY:
		for item: Variant in lista:
			if typeof(item) != TYPE_DICTIONARY:
				continue
			var tipo := String(item.get("tipo", ""))
			if dados_do_objeto(tipo).is_empty():
				continue
			var canto := Vector2i(int(item.get("x", 0)), int(item.get("y", 0)))
			var rot := posmod(int(item.get("rot", 0)), 4)
			var obra: Variant = item.get("obra")
			var em_andamento := typeof(obra) == TYPE_DICTIONARY and tem_obra(tipo)
			if _objeto_cabe_em(tipo, canto, rot) == "":
				_objetos[canto] = {"tipo": tipo, "rot": rot, "desde": float(item.get("desde", 0.0))}
				if em_andamento:
					var lida := _obra_lida(tipo, obra)
					_objetos[canto]["obra"] = lida
					if abrigo_por_etapa(tipo) and typeof(obra.get("entregue")) == TYPE_DICTIONARY:
						# Crédito do excedente da receita anterior, apenas no save local.
						for id: String in obra["entregue"]:
							var sobra := int(obra["entregue"][id]) - int(lida["entregue"].get(id, 0))
							if sobra > 0 and not dados_do_material(id).is_empty():
								devolucao[id] = int(devolucao.get(id, 0)) + sobra
				if e_abrigo(tipo) and (not em_andamento or abrigo_por_etapa(tipo)):
					_ler_abrigo(tipo, item, _objetos[canto])
				_refazer_casas_dos_objetos()
			elif em_andamento:
				# Obra que não cabe mais onde estava não vira prédio pronto: o
				# custo inicial volta.
				moedas += maxi(0, int(dados_do_objeto(tipo).get("moedas", 0)))
			else:
				guardados[tipo] = quantos_guardados(tipo) + 1
	materiais = {}
	var com_o_jogador: Variant = dados.get("materiais", {})
	if typeof(com_o_jogador) == TYPE_DICTIONARY:
		for id: Variant in (com_o_jogador as Dictionary):
			if not dados_do_material(String(id)).is_empty() and int(com_o_jogador[id]) > 0:
				materiais[String(id)] = int(com_o_jogador[id])
	for id: String in devolucao:
		materiais[id] = quantos_materiais(id) + int(devolucao[id])
	ferramentas = []
	var compradas: Variant = dados.get("ferramentas", [])
	if typeof(compradas) == TYPE_ARRAY:
		for id: Variant in compradas:
			if not dados_da_ferramenta(String(id)).is_empty() and not ferramentas.has(String(id)):
				ferramentas.append(String(id))


## A obra de um objeto do save, só com o que as regras conhecem.
func _obra_lida(tipo: String, origem: Dictionary) -> Dictionary:
	var etapas := etapas_da_obra(tipo)
	var etapa := clampi(int(origem.get("etapa", 0)), 0, etapas.size() - 1)
	var receita: Dictionary = (etapas[etapa] as Dictionary).get("materiais", {})
	var entregue := {}
	var lido: Variant = origem.get("entregue", {})
	if typeof(lido) == TYPE_DICTIONARY:
		for id: String in receita:
			var quanto := clampi(int((lido as Dictionary).get(id, 0)), 0, int(receita[id]))
			if quanto > 0:
				entregue[id] = quanto
	return {"etapa": etapa, "entregue": entregue}


func _carregar_missoes(dados: Dictionary) -> void:
	missoes = {}
	var guardadas: Variant = dados.get("missoes", {})
	if typeof(guardadas) == TYPE_DICTIONARY:
		for tipo in Missoes.TIPOS:
			var periodo: Variant = (guardadas as Dictionary).get(tipo)
			if typeof(periodo) == TYPE_DICTIONARY and typeof(periodo.get("lista")) == TYPE_ARRAY:
				missoes[tipo] = (periodo as Dictionary).duplicate(true)
	conquistas = {}
	var feitas: Variant = dados.get("conquistas", {})
	if typeof(feitas) == TYPE_DICTIONARY:
		for id: Variant in (feitas as Dictionary):
			if int(feitas[id]) > 0:
				conquistas[String(id)] = int(feitas[id])

func _duracao(cultura: String) -> float:
	var dados: Dictionary = _culturas.get(cultura, {})
	return float(dados.get("tempo_crescimento_s", 0.0))


func _config_do_deposito() -> Dictionary:
	return _economia.get("deposito", {})


func _niveis_do_deposito() -> Array:
	var niveis: Variant = _config_do_deposito().get("niveis", [])
	return niveis if typeof(niveis) == TYPE_ARRAY else []


func _tamanho_do_deposito() -> Vector2i:
	var tamanho: Variant = _config_do_deposito().get("tamanho", [])
	if typeof(tamanho) != TYPE_ARRAY or (tamanho as Array).size() < 2:
		return Vector2i.ZERO
	return Vector2i(maxi(0, int(tamanho[0])), maxi(0, int(tamanho[1])))


func _canto_inicial_do_deposito() -> Vector2i:
	var canto: Variant = _config_do_deposito().get("canto_inicial", [])
	if typeof(canto) != TYPE_ARRAY or (canto as Array).size() < 2:
		return Vector2i.ZERO
	return Vector2i(int(canto[0]), int(canto[1]))


## Todas as unidades da construção, com o canto em `canto`, ficam na área e
## sem canteiro nem construção.
func _deposito_cabe_em(canto: Vector2i) -> bool:
	return motivo_do_lugar(Rect2i(canto, _tamanho_do_deposito()), SEM_CASA, SEM_CASA, true) == ""


## Depois de carregar: se a construção caiu fora da área ou em cima de um
## canteiro (save antigo, regra que mudou), ela vai para o primeiro lugar
## livre: o canto inicial, depois o canto de cada casa da área, linha a linha.
## Sem lugar livre, fica no canto inicial e os canteiros debaixo dela saem. O
## servidor (migrar_save_local) procura na mesma ordem.
func _acomodar_deposito() -> void:
	if not deposito_ocupa_casas() or _deposito_cabe_em(_canto_do_deposito):
		return
	var area := limites_da_area()
	var candidatos: Array[Vector2i] = [_canto_inicial_do_deposito()]
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			candidatos.append(Vector2i(x, y) * unidades_por_casa)
	for canto in candidatos:
		if _deposito_cabe_em(canto):
			_canto_do_deposito = canto
			return
	_canto_do_deposito = _canto_inicial_do_deposito()
	var retangulo := retangulo_do_deposito()
	for canto: Vector2i in _casas.keys():
		if retangulo_do_canteiro(canto).intersects(retangulo):
			_casas.erase(canto)
			_desmarcar_canteiro(canto)


## Soma XP e sobe de nível enquanto der. Devolve quantos níveis subiu.
func _ganhar_xp(quanto: int) -> int:
	if quanto <= 0:
		return 0
	xp += quanto
	var subiu := 0
	while nivel < nivel_maximo() and xp >= xp_para_subir():
		xp -= xp_para_subir()
		nivel += 1
		subiu += 1
	if nivel >= nivel_maximo():
		xp = mini(xp, xp_para_subir())
	return subiu


func _definicao_do_terreno(id: String) -> Dictionary:
	var definicoes: Array = _expansao.get("terrenos", [])
	for definicao: Dictionary in definicoes:
		if String(definicao.get("id", "")) == id:
			return definicao
	return {}


## Verdadeiro se o retângulo divide um lado com algum terreno do jogador.
func _encosta_na_area(retangulo: Rect2i) -> bool:
	for id in _terrenos:
		var dono := retangulo_do_terreno(id)
		var toca_em_x := retangulo.position.x == dono.end.x or retangulo.end.x == dono.position.x
		var toca_em_y := retangulo.position.y == dono.end.y or retangulo.end.y == dono.position.y
		var cruza_em_x := retangulo.position.x < dono.end.x and dono.position.x < retangulo.end.x
		var cruza_em_y := retangulo.position.y < dono.end.y and dono.position.y < retangulo.end.y
		if (toca_em_x and cruza_em_y) or (toca_em_y and cruza_em_x):
			return true
	return false


func _so_culturas_conhecidas(origem: Variant) -> Dictionary:
	var limpo := {}
	if typeof(origem) != TYPE_DICTIONARY:
		return limpo
	for cultura: Variant in (origem as Dictionary):
		if _culturas.has(String(cultura)):
			limpo[String(cultura)] = maxi(0, int(origem[cultura]))
	return limpo


func _somar_estatistica(chave: String, quanto: int) -> void:
	estatisticas[chave] = int(estatisticas.get(chave, 0)) + quanto


func _ja_aplicada(id_op: String) -> bool:
	return id_op != "" and _operacoes_vistas.has(id_op)


## Guarda o id da operação e a transação no histórico.
func _registrar(id_op: String, tipo: String, agora: float, dados: Dictionary) -> void:
	if id_op != "":
		_operacoes.append(id_op)
		_operacoes_vistas[id_op] = true
		while _operacoes.size() > LIMITE_DE_OPERACOES:
			_operacoes_vistas.erase(_operacoes.pop_front())
	var transacao := {"id": id_op, "tipo": tipo, "em": agora}
	transacao.merge(dados)
	historico.append(transacao)
	while historico.size() > LIMITE_DO_HISTORICO:
		historico.pop_front()


func _aceita(extra: Dictionary = {}) -> Dictionary:
	var resultado := {"ok": true, "motivo": ""}
	resultado.merge(extra)
	return resultado


func _recusa(motivo: String, extra: Dictionary = {}) -> Dictionary:
	var resultado := {"ok": false, "motivo": motivo}
	resultado.merge(extra)
	return resultado


## Resposta para um id de operação que já foi aplicado: deu certo antes, e
## desta vez nada mudou.
func _repetida() -> Dictionary:
	return {"ok": true, "motivo": "", "repetida": true}
