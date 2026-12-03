class_name Farm
extends RefCounted
## Estado e regras da fazenda. Sem nós, sem cena, sem relógio.
##
## A área jogável é uma grade de casas, formada pela união dos terrenos que o
## jogador tem. Não existe lote pronto: cada tile de terra é colocado pelo
## jogador na casa livre que ele quiser. Cada ação tem uma função que só
## consulta (`pode_...`) e outra que aplica. As duas devolvem um dicionário com
## "ok" e, na recusa, "motivo" (uma das constantes RECUSA_*).
## Todos os números de balanceamento vêm de data/.
##
## Este é o único lugar em que moedas, sementes, colheita, Vigor e XP mudam.
## Toda operação que mexe neles aceita um id de operação (`id_op`): repetir o
## mesmo id não aplica nada de novo e devolve "repetida". Cada operação
## aplicada entra no histórico de transações.
##
## Quem chama informa o instante atual (`agora`, em segundos). O crescimento e
## o Vigor são sempre calculados a partir de instantes guardados, nunca de
## contadores em memória.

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
const RECUSA_SEM_VIGOR := "sem_vigor"
const RECUSA_DEPOSITO_CHEIO := "deposito_cheio"
const RECUSA_NIVEL_BAIXO := "nivel_baixo"
const RECUSA_TERRENO_DESCONHECIDO := "terreno_desconhecido"
const RECUSA_TERRENO_JA_COMPRADO := "terreno_ja_comprado"
const RECUSA_TERRENO_DISTANTE := "terreno_distante"
const RECUSA_DEPOSITO_NO_MAXIMO := "deposito_no_maximo"

const TIPO_TILE := "tile"
const TIPO_COMPRA := "compra_semente"
const TIPO_PLANTIO := "plantio"
const TIPO_COLHEITA := "colheita"
const TIPO_VENDA := "venda"
const TIPO_EXPANSAO := "expansao"
const TIPO_MELHORIA := "melhoria_do_deposito"

## Quantas transações e ids de operação ficam guardados.
const LIMITE_DO_HISTORICO := 120
const LIMITE_DE_OPERACOES := 400
const ID_DO_TERRENO_INICIAL := "inicial"

## Tamanho do terreno inicial, que começa na casa (0, 0).
var colunas := 6
var linhas := 6
var moedas := 0
var gemas := 0
var nivel := 1
## XP acumulado dentro do nível atual.
var xp := 0
## Sementes e colheita guardadas, por id de cultura.
var sementes: Dictionary = {}
var colheita: Dictionary = {}
## Quantos tiles já foram colocados na vida da fazenda. Só sobe.
var tiles_colocados := 0
## Nível da construção do depósito. Começa em 1.
var nivel_do_deposito := 1
## Transações aplicadas, da mais antiga para a mais nova.
var historico: Array[Dictionary] = []
## Totais da vida da fazenda: moedas_ganhas, colheitas, unidades_colhidas,
## unidades_vendidas, sementes_compradas.
var estatisticas: Dictionary = {}

var _culturas: Dictionary = {}
var _economia: Dictionary = {}
var _expansao: Dictionary = {}
# Vector2i -> {"estado": Estado, "cultura": String, "plantado_em": float}
var _casas: Dictionary = {}
# Ids dos terrenos que o jogador tem, na ordem da compra. O primeiro é o inicial.
var _terrenos: Array[String] = [ID_DO_TERRENO_INICIAL]
# Vigor guardado no instante `_vigor_em`. O valor de agora sai de `vigor(agora)`.
## Canto (menor x e menor y) da construção do depósito, em casas.
var _canto_do_deposito := Vector2i.ZERO
var _vigor := 0
var _vigor_em := 0.0
# Ids de operação já aplicados, na ordem, para repetir sem efeito.
var _operacoes: Array[String] = []
var _operacoes_vistas: Dictionary = {}


## `config` tem o formato de data/jogo.json e `culturas` o de data/culturas.json.
func _init(config: Dictionary = {}, culturas: Dictionary = {}) -> void:
	var area: Dictionary = config.get("area_jogavel", {})
	colunas = int(area.get("colunas", 6))
	linhas = int(area.get("linhas", 6))
	_economia = config.get("economia", {})
	_expansao = config.get("expansao", {})
	moedas = int(_economia.get("moedas_iniciais", 0))
	gemas = int(_economia.get("gemas_iniciais", 0))
	_culturas = culturas
	var sementes_iniciais: Dictionary = _economia.get("sementes_iniciais", {})
	for cultura: String in sementes_iniciais:
		if _culturas.has(cultura):
			sementes[cultura] = maxi(0, int(sementes_iniciais[cultura]))
	_vigor = vigor_maximo()
	_canto_do_deposito = _canto_inicial_do_deposito()


# --- Área jogável e terrenos ---

func dentro_da_area(casa: Vector2i) -> bool:
	for id in _terrenos:
		if retangulo_do_terreno(id).has_point(casa):
			return true
	return false


## Casas do terreno: posição do canto e tamanho. Vazio se o id não existe.
func retangulo_do_terreno(id: String) -> Rect2i:
	if id == ID_DO_TERRENO_INICIAL:
		return Rect2i(0, 0, colunas, linhas)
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
		if id != "" and not _terrenos.has(id):
			lista.append(id)
	return lista


func nome_do_terreno(id: String) -> String:
	return String(_definicao_do_terreno(id).get("nome", id))


## Retângulo que cobre todos os terrenos, comprados ou não.
func limites_do_mapa() -> Rect2i:
	var limites := retangulo_do_terreno(ID_DO_TERRENO_INICIAL)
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


## Custo da próxima expansão: {"moedas", "vigor", "nivel"}. A curva vem de
## data/jogo.json e sobe a cada terreno comprado.
func custo_da_expansao() -> Dictionary:
	var compradas := _terrenos.size() - 1
	var base_moedas := float(_expansao.get("moedas_base", 0))
	var fator := float(_expansao.get("fator_moedas", 1.0))
	var custo_vigor := int(_expansao.get("vigor_base", 0)) + compradas * int(_expansao.get("vigor_por_compra", 0))
	if not vigor_ativo():
		custo_vigor = 0
	return {
		"moedas": roundi(base_moedas * pow(fator, compradas)),
		"vigor": mini(custo_vigor, vigor_maximo()),
		"nivel": int(_expansao.get("nivel_base", 1)) + compradas * int(_expansao.get("niveis_por_compra", 0)),
	}


func pode_comprar_terreno(id: String, agora: float = 0.0) -> Dictionary:
	if _terrenos.has(id):
		return _recusa(RECUSA_TERRENO_JA_COMPRADO)
	if _definicao_do_terreno(id).is_empty():
		return _recusa(RECUSA_TERRENO_DESCONHECIDO)
	if not _encosta_na_area(retangulo_do_terreno(id)):
		return _recusa(RECUSA_TERRENO_DISTANTE)
	var custo := custo_da_expansao()
	if nivel < int(custo["nivel"]):
		return _recusa(RECUSA_NIVEL_BAIXO, {"nivel": int(custo["nivel"])})
	if moedas < int(custo["moedas"]):
		return _recusa(RECUSA_SEM_MOEDAS, {"falta": int(custo["moedas"]) - moedas})
	var tem := vigor(agora)
	if tem < int(custo["vigor"]):
		return _recusa(RECUSA_SEM_VIGOR, {"falta": int(custo["vigor"]) - tem, "espera_s": espera_por_vigor(int(custo["vigor"]), agora)})
	return _aceita({"terreno": id, "moedas": int(custo["moedas"]), "vigor": int(custo["vigor"])})


## Compra o terreno: ele passa a fazer parte da área jogável.
func comprar_terreno(id: String, agora: float = 0.0, id_op: String = "") -> Dictionary:
	if _ja_aplicada(id_op):
		return _repetida()
	var resultado := pode_comprar_terreno(id, agora)
	if not resultado["ok"]:
		return resultado
	moedas -= int(resultado["moedas"])
	_gastar_vigor(int(resultado["vigor"]), agora)
	_terrenos.append(id)
	_registrar(id_op, TIPO_EXPANSAO, agora, {"terreno": id, "moedas": -int(resultado["moedas"]), "vigor": -int(resultado["vigor"])})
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
	return maxi(0, int(dados.get("capacidade", 0)))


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


## Quanto rende vender tudo o que está guardado.
func valor_do_deposito() -> int:
	var total := 0
	for cultura: String in colheita:
		total += int(colheita[cultura]) * preco_de_venda(cultura)
	return total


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


## A construção inteira precisa caber na área, em casas sem tile.
func pode_mover_deposito(canto: Vector2i) -> Dictionary:
	if not deposito_ocupa_casas():
		return _recusa(RECUSA_FORA_DA_AREA)
	if not _deposito_cabe_em(canto):
		var retangulo := Rect2i(canto, _tamanho_do_deposito())
		for x in range(retangulo.position.x, retangulo.end.x):
			for y in range(retangulo.position.y, retangulo.end.y):
				if not dentro_da_area(Vector2i(x, y)):
					return _recusa(RECUSA_FORA_DA_AREA)
		return _recusa(RECUSA_CASA_OCUPADA)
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


# --- Vigor ---

## Com "ativo": false em data/jogo.json nada gasta Vigor e o HUD não o mostra.
func vigor_ativo() -> bool:
	var config := _config_do_vigor()
	return bool(config.get("ativo", true)) and int(config.get("maximo", 0)) > 0


func vigor_maximo() -> int:
	return maxi(0, int(_config_do_vigor().get("maximo", 0)))


## Vigor no instante `agora`: o guardado mais o que regenerou desde então.
func vigor(agora: float) -> int:
	var maximo := vigor_maximo()
	if _vigor >= maximo:
		return maximo
	var intervalo := _segundos_por_ponto()
	if intervalo <= 0.0:
		return _vigor
	var ganhos := floori(maxf(0.0, agora - _vigor_em) / intervalo)
	return mini(maximo, _vigor + ganhos)


## Segundos até o próximo ponto de Vigor. Zero se já está cheio.
func segundos_para_o_proximo_vigor(agora: float) -> float:
	if vigor(agora) >= vigor_maximo():
		return 0.0
	var intervalo := _segundos_por_ponto()
	if intervalo <= 0.0:
		return 0.0
	var passado := maxf(0.0, agora - _vigor_em)
	return intervalo - fmod(passado, intervalo)


## Segundos até ter `quanto` de Vigor. Zero se já tem.
func espera_por_vigor(quanto: int, agora: float) -> float:
	var falta := mini(quanto, vigor_maximo()) - vigor(agora)
	if falta <= 0:
		return 0.0
	return segundos_para_o_proximo_vigor(agora) + float(falta - 1) * _segundos_por_ponto()


## Vigor que o próximo tile vai custar. Os primeiros são grátis.
func custo_do_proximo_tile() -> int:
	var config := _config_do_vigor()
	if not vigor_ativo() or tiles_colocados < int(config.get("tiles_gratis", 0)):
		return 0
	return maxi(0, int(config.get("custo_do_tile", 0)))


## Tiles grátis que ainda restam.
func tiles_gratis_restantes() -> int:
	return maxi(0, int(_config_do_vigor().get("tiles_gratis", 0)) - tiles_colocados)


# --- Colocar tile de terra ---

## Colocar terra não custa moedas. Gasta Vigor, menos nos primeiros tiles.
func pode_colocar_terra(casa: Vector2i, agora: float = 0.0) -> Dictionary:
	if not dentro_da_area(casa):
		return _recusa(RECUSA_FORA_DA_AREA)
	if estado_da_casa(casa) != Estado.LIVRE or casa_e_do_deposito(casa):
		return _recusa(RECUSA_CASA_OCUPADA)
	var custo := custo_do_proximo_tile()
	var tem := vigor(agora)
	if tem < custo:
		return _recusa(RECUSA_SEM_VIGOR, {"falta": custo - tem, "espera_s": espera_por_vigor(custo, agora)})
	return _aceita({"vigor": custo})


func colocar_terra(casa: Vector2i, agora: float = 0.0, id_op: String = "") -> Dictionary:
	if _ja_aplicada(id_op):
		return _repetida()
	var resultado := pode_colocar_terra(casa, agora)
	if not resultado["ok"]:
		return resultado
	var custo := int(resultado["vigor"])
	_gastar_vigor(custo, agora)
	tiles_colocados += 1
	_casas[casa] = {"estado": Estado.TERRA, "cultura": "", "plantado_em": 0.0}
	_registrar(id_op, TIPO_TILE, agora, {"vigor": -custo})
	return resultado


# --- Mover e excluir tile ---

## O tile inteiro muda de casa, com o que estiver plantado nele. Não custa nada.
func pode_mover_tile(de: Vector2i, para: Vector2i) -> Dictionary:
	if estado_da_casa(de) == Estado.LIVRE:
		return _recusa(RECUSA_SEM_TERRA)
	if not dentro_da_area(para):
		return _recusa(RECUSA_FORA_DA_AREA)
	if estado_da_casa(para) != Estado.LIVRE or casa_e_do_deposito(para):
		return _recusa(RECUSA_CASA_OCUPADA)
	return _aceita({"cultura": cultura_da_casa(de)})


func mover_tile(de: Vector2i, para: Vector2i) -> Dictionary:
	var resultado := pode_mover_tile(de, para)
	if not resultado["ok"]:
		return resultado
	_casas[para] = _casas[de]
	_casas.erase(de)
	return resultado


func pode_remover_tile(casa: Vector2i) -> Dictionary:
	if estado_da_casa(casa) == Estado.LIVRE:
		return _recusa(RECUSA_SEM_TERRA)
	return _aceita({"cultura": cultura_da_casa(casa)})


## Exclui o tile e o que estiver plantado nele. A perda é total: não devolve
## moedas, semente, Vigor nem colheita. A casa volta a ficar livre.
func remover_tile(casa: Vector2i) -> Dictionary:
	var resultado := pode_remover_tile(casa)
	if not resultado["ok"]:
		return resultado
	_casas.erase(casa)
	return resultado


# --- Comprar semente ---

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

func pode_plantar(casa: Vector2i, cultura: String) -> Dictionary:
	if not _culturas.has(cultura):
		return _recusa(RECUSA_CULTURA_DESCONHECIDA)
	match estado_da_casa(casa):
		Estado.LIVRE:
			return _recusa(RECUSA_SEM_TERRA)
		Estado.PLANTADO:
			return _recusa(RECUSA_JA_PLANTADO)
	if quantidade_de_sementes(cultura) <= 0:
		return _recusa(RECUSA_SEM_SEMENTE)
	return _aceita()


## Planta no instante `agora` (segundos). Gasta uma semente e nenhum Vigor.
func plantar(casa: Vector2i, cultura: String, agora: float, id_op: String = "") -> Dictionary:
	if _ja_aplicada(id_op):
		return _repetida()
	var resultado := pode_plantar(casa, cultura)
	if not resultado["ok"]:
		return resultado
	sementes[cultura] = quantidade_de_sementes(cultura) - 1
	_casas[casa] = {"estado": Estado.PLANTADO, "cultura": cultura, "plantado_em": agora}
	_registrar(id_op, TIPO_PLANTIO, agora, {"cultura": cultura, "quantidade": 1})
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
	var quantidade := int(dados.get("colheita_por_tile", 1))
	# A colheita entra inteira ou não entra: nada se perde.
	if quantidade > espaco_no_deposito():
		return _recusa(RECUSA_DEPOSITO_CHEIO, {"cultura": cultura, "quantidade": quantidade, "espaco": espaco_no_deposito()})
	return _aceita({"cultura": cultura, "quantidade": quantidade, "xp": xp_da_colheita(cultura)})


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
	_casas[casa] = {"estado": Estado.TERRA, "cultura": "", "plantado_em": 0.0}
	resultado["niveis_ganhos"] = _ganhar_xp(int(resultado["xp"]))
	_somar_estatistica("colheitas", 1)
	_somar_estatistica("unidades_colhidas", quantidade)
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
	return _aceita({"cultura": cultura, "quantidade": quantidade, "valor": preco_de_venda(cultura) * quantidade})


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
	for cultura: String in itens:
		colheita[cultura] = 0
	moedas += valor
	_somar_estatistica("unidades_vendidas", quantidade)
	_somar_estatistica("moedas_ganhas", valor)
	_registrar(id_op, TIPO_VENDA, agora, {"cultura": "", "quantidade": quantidade, "moedas": valor, "itens": itens})
	return _aceita({"quantidade": quantidade, "valor": valor, "itens": itens})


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
	return {
		"moedas": moedas,
		"gemas": gemas,
		"nivel": nivel,
		"xp": xp,
		"vigor": _vigor,
		"vigor_em": _vigor_em,
		"sementes": sementes.duplicate(),
		"colheita": colheita.duplicate(),
		"tiles_colocados": tiles_colocados,
		"terrenos": _terrenos.duplicate(),
		"deposito": {"nivel": nivel_do_deposito, "x": _canto_do_deposito.x, "y": _canto_do_deposito.y},
		"casas": casas,
		"historico": historico.duplicate(true),
		"estatisticas": estatisticas.duplicate(),
		"operacoes": _operacoes.duplicate(),
	}


## Troca o estado pelo de `dados` (formato de `para_dicionario`). Campo que
## falta fica com o valor de uma fazenda nova. O que não existe mais nas regras
## (cultura ou terreno removido, casa fora da área) é deixado de fora.
func carregar(dados: Dictionary) -> void:
	moedas = maxi(0, int(dados.get("moedas", moedas)))
	gemas = maxi(0, int(dados.get("gemas", gemas)))
	nivel = clampi(int(dados.get("nivel", 1)), 1, nivel_maximo())
	xp = maxi(0, int(dados.get("xp", 0)))
	_vigor = clampi(int(dados.get("vigor", vigor_maximo())), 0, vigor_maximo())
	_vigor_em = float(dados.get("vigor_em", 0.0))
	tiles_colocados = maxi(0, int(dados.get("tiles_colocados", 0)))

	sementes = _so_culturas_conhecidas(dados.get("sementes", sementes))
	colheita = _so_culturas_conhecidas(dados.get("colheita", {}))

	_terrenos = [ID_DO_TERRENO_INICIAL]
	var terrenos: Array = dados.get("terrenos", [])
	for id: Variant in terrenos:
		var texto := String(id)
		if not _terrenos.has(texto) and not _definicao_do_terreno(texto).is_empty():
			_terrenos.append(texto)

	var guardado: Variant = dados.get("deposito", {})
	var deposito: Dictionary = guardado if typeof(guardado) == TYPE_DICTIONARY else {}
	nivel_do_deposito = clampi(int(deposito.get("nivel", 1)), 1, nivel_maximo_do_deposito())
	var canto_inicial := _canto_inicial_do_deposito()
	_canto_do_deposito = Vector2i(int(deposito.get("x", canto_inicial.x)), int(deposito.get("y", canto_inicial.y)))

	_casas.clear()
	var casas: Array = dados.get("casas", [])
	for item: Variant in casas:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var casa := Vector2i(int(item.get("x", 0)), int(item.get("y", 0)))
		if not dentro_da_area(casa):
			continue
		var cultura := String(item.get("cultura", ""))
		if cultura != "" and _culturas.has(cultura):
			_casas[casa] = {"estado": Estado.PLANTADO, "cultura": cultura, "plantado_em": float(item.get("plantado_em", 0.0))}
		else:
			_casas[casa] = {"estado": Estado.TERRA, "cultura": "", "plantado_em": 0.0}
	tiles_colocados = maxi(tiles_colocados, _casas.size())
	_acomodar_deposito()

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


## Todas as casas da construção, com o canto em `canto`, ficam na área e sem tile.
func _deposito_cabe_em(canto: Vector2i) -> bool:
	var retangulo := Rect2i(canto, _tamanho_do_deposito())
	for x in range(retangulo.position.x, retangulo.end.x):
		for y in range(retangulo.position.y, retangulo.end.y):
			var casa := Vector2i(x, y)
			if not dentro_da_area(casa) or estado_da_casa(casa) != Estado.LIVRE:
				return false
	return true


## Depois de carregar: se a construção caiu fora da área ou em cima de um tile
## (save antigo, regra que mudou), ela vai para o primeiro lugar livre. Sem
## lugar livre, fica no canto inicial e os tiles debaixo dela saem.
func _acomodar_deposito() -> void:
	if not deposito_ocupa_casas() or _deposito_cabe_em(_canto_do_deposito):
		return
	var area := limites_da_area()
	var candidatos: Array[Vector2i] = [_canto_inicial_do_deposito()]
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			candidatos.append(Vector2i(x, y))
	for canto in candidatos:
		if _deposito_cabe_em(canto):
			_canto_do_deposito = canto
			return
	_canto_do_deposito = _canto_inicial_do_deposito()
	var retangulo := retangulo_do_deposito()
	for x in range(retangulo.position.x, retangulo.end.x):
		for y in range(retangulo.position.y, retangulo.end.y):
			_casas.erase(Vector2i(x, y))


func _config_do_vigor() -> Dictionary:
	return _economia.get("vigor", {})


func _segundos_por_ponto() -> float:
	return float(_config_do_vigor().get("segundos_por_ponto", 0.0))


## Fixa o Vigor no valor de agora e desconta. A regeneração do ponto que já
## estava a caminho continua valendo.
func _gastar_vigor(quanto: int, agora: float) -> void:
	if quanto <= 0:
		return
	var atual := vigor(agora)
	var estava_cheio := atual >= vigor_maximo()
	var resto := 0.0
	var intervalo := _segundos_por_ponto()
	if not estava_cheio and intervalo > 0.0:
		resto = fmod(maxf(0.0, agora - _vigor_em), intervalo)
	_vigor = maxi(0, atual - quanto)
	_vigor_em = agora - resto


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
