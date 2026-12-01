class_name CropGrowth
extends RefCounted
## Regras puras de crescimento de uma cultura.
##
## Não conhece nós, cenas nem relógio: quem chama informa o instante do plantio
## e o instante atual, em segundos. Assim a mesma conta serve para o relógio
## local do teste e para o timestamp persistido que virá do servidor.


## Fração do crescimento concluída, de 0.0 (recém-plantada) a 1.0 (madura).
static func progresso(plantado_em: float, agora: float, duracao: float) -> float:
	if duracao <= 0.0:
		return 1.0
	return clampf((agora - plantado_em) / duracao, 0.0, 1.0)


## Verdadeiro quando a cultura já pode ser colhida.
static func esta_madura(plantado_em: float, agora: float, duracao: float) -> bool:
	return progresso(plantado_em, agora, duracao) >= 1.0


## Segundos que faltam para amadurecer. Nunca negativo.
static func tempo_restante(plantado_em: float, agora: float, duracao: float) -> float:
	return maxf(plantado_em + duracao - agora, 0.0)


## Índice da fase visual para um progresso.
## `inicios` traz a fração em que cada fase começa, em ordem crescente.
static func indice_da_fase(valor_progresso: float, inicios: Array) -> int:
	var indice := 0
	for i in inicios.size():
		if valor_progresso >= float(inicios[i]):
			indice = i
	return indice


## Quanto da fase `indice` já passou, de 0.0 a 1.0.
static func progresso_na_fase(valor_progresso: float, inicios: Array, indice: int) -> float:
	if inicios.is_empty():
		return 0.0
	var i := clampi(indice, 0, inicios.size() - 1)
	var inicio := float(inicios[i])
	var fim := 1.0
	if i + 1 < inicios.size():
		fim = float(inicios[i + 1])
	if fim <= inicio:
		return 1.0
	return clampf((valor_progresso - inicio) / (fim - inicio), 0.0, 1.0)
