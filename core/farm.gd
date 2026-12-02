class_name Farm
extends RefCounted
## Estado e regras da fazenda no começo do jogo. Sem nós, sem cena, sem relógio.
##
## A área jogável é uma grade de casas. Não existe lote pronto: cada tile de
## terra é colocado pelo jogador na casa livre que ele quiser. Cada ação tem uma
## função que só consulta (`pode_...`) e outra que aplica. As duas devolvem um
## dicionário com "ok" e, na recusa, "motivo" (uma das constantes RECUSA_*).
## Todos os números de balanceamento vêm de data/.
##
## Moedas: saem na compra de semente e entram na venda da colheita. Colocar,
## mover e excluir tile não mexem em moedas (o preparo do solo vai gastar Vigor,
## que ainda não existe aqui).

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

var colunas := 6
var linhas := 6
var moedas := 0
## Sementes e colheita guardadas, por id de cultura.
var sementes: Dictionary = {}
var colheita: Dictionary = {}
## Quantos tiles já foram colocados na vida da fazenda. Só sobe.
var tiles_colocados := 0

var _culturas: Dictionary = {}
# Vector2i -> {"estado": Estado, "cultura": String, "plantado_em": float}
var _casas: Dictionary = {}


## `config` tem o formato de data/jogo.json e `culturas` o de data/culturas.json.
func _init(config: Dictionary = {}, culturas: Dictionary = {}) -> void:
	var area: Dictionary = config.get("area_jogavel", {})
	colunas = int(area.get("colunas", 6))
	linhas = int(area.get("linhas", 6))
	var economia: Dictionary = config.get("economia", {})
	moedas = int(economia.get("moedas_iniciais", 0))
	_culturas = culturas
	var sementes_iniciais: Dictionary = economia.get("sementes_iniciais", {})
	for cultura: String in sementes_iniciais:
		if _culturas.has(cultura):
			sementes[cultura] = maxi(0, int(sementes_iniciais[cultura]))


# --- Consultas ---

func dentro_da_area(casa: Vector2i) -> bool:
	return casa.x >= 0 and casa.y >= 0 and casa.x < colunas and casa.y < linhas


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


func preco_da_semente(cultura: String) -> int:
	var dados: Dictionary = _culturas.get(cultura, {})
	return int(dados.get("preco_semente", 0))


## Moedas que cada unidade colhida rende na venda.
func preco_de_venda(cultura: String) -> int:
	var dados: Dictionary = _culturas.get(cultura, {})
	return int(dados.get("preco_venda", 0))


func quantidade_de_sementes(cultura: String) -> int:
	return int(sementes.get(cultura, 0))


func quantidade_colhida(cultura: String) -> int:
	return int(colheita.get(cultura, 0))


func esta_madura(casa: Vector2i, agora: float) -> bool:
	if estado_da_casa(casa) != Estado.PLANTADO:
		return false
	return CropGrowth.esta_madura(plantado_em(casa), agora, _duracao(cultura_da_casa(casa)))


# --- Colocar tile de terra ---

## Colocar terra não custa moedas.
func pode_colocar_terra(casa: Vector2i) -> Dictionary:
	if not dentro_da_area(casa):
		return _recusa(RECUSA_FORA_DA_AREA)
	if estado_da_casa(casa) != Estado.LIVRE:
		return _recusa(RECUSA_CASA_OCUPADA)
	return _aceita()


func colocar_terra(casa: Vector2i) -> Dictionary:
	var resultado := pode_colocar_terra(casa)
	if not resultado["ok"]:
		return resultado
	tiles_colocados += 1
	_casas[casa] = {"estado": Estado.TERRA, "cultura": "", "plantado_em": 0.0}
	return resultado


# --- Mover e excluir tile ---

## O tile inteiro muda de casa, com o que estiver plantado nele. Não custa nada.
func pode_mover_tile(de: Vector2i, para: Vector2i) -> Dictionary:
	if estado_da_casa(de) == Estado.LIVRE:
		return _recusa(RECUSA_SEM_TERRA)
	if not dentro_da_area(para):
		return _recusa(RECUSA_FORA_DA_AREA)
	if estado_da_casa(para) != Estado.LIVRE:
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
## moedas, semente nem colheita. A casa volta a ficar livre.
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
	var total := preco_da_semente(cultura) * quantidade
	if moedas < total:
		return _recusa(RECUSA_SEM_MOEDAS, {"falta": total - moedas})
	return _aceita({"preco": total})


func comprar_semente(cultura: String, quantidade: int) -> Dictionary:
	var resultado := pode_comprar_semente(cultura, quantidade)
	if not resultado["ok"]:
		return resultado
	moedas -= int(resultado["preco"])
	sementes[cultura] = quantidade_de_sementes(cultura) + quantidade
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


## Planta no instante `agora` (segundos). Gasta uma semente.
func plantar(casa: Vector2i, cultura: String, agora: float) -> Dictionary:
	var resultado := pode_plantar(casa, cultura)
	if not resultado["ok"]:
		return resultado
	sementes[cultura] = quantidade_de_sementes(cultura) - 1
	_casas[casa] = {"estado": Estado.PLANTADO, "cultura": cultura, "plantado_em": agora}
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
	return _aceita({"cultura": cultura, "quantidade": int(dados.get("colheita_por_tile", 1))})


## Colhe a casa madura: a colheita vai para o inventário e a casa volta a ser terra vazia.
func colher(casa: Vector2i, agora: float) -> Dictionary:
	var resultado := pode_colher(casa, agora)
	if not resultado["ok"]:
		return resultado
	var cultura := String(resultado["cultura"])
	colheita[cultura] = quantidade_colhida(cultura) + int(resultado["quantidade"])
	_casas[casa] = {"estado": Estado.TERRA, "cultura": "", "plantado_em": 0.0}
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
func vender(cultura: String, quantidade: int) -> Dictionary:
	var resultado := pode_vender(cultura, quantidade)
	if not resultado["ok"]:
		return resultado
	colheita[cultura] = quantidade_colhida(cultura) - quantidade
	moedas += int(resultado["valor"])
	return resultado


# --- Apoio ---

func _duracao(cultura: String) -> float:
	var dados: Dictionary = _culturas.get(cultura, {})
	return float(dados.get("tempo_crescimento_s", 0.0))


func _aceita(extra: Dictionary = {}) -> Dictionary:
	var resultado := {"ok": true, "motivo": ""}
	resultado.merge(extra)
	return resultado


func _recusa(motivo: String, extra: Dictionary = {}) -> Dictionary:
	var resultado := {"ok": false, "motivo": motivo}
	resultado.merge(extra)
	return resultado
