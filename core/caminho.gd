class_name Caminho
extends RefCounted
## Caminho do personagem na grade de casas. Regras puras, sem nós.
##
## O personagem anda de centro em centro de casa, em oito direções, sem cortar
## a quina de uma casa bloqueada. Casa bloqueada é a que tem plantação (ou, no
## futuro, construção). Depois de achado, o caminho é encurtado: os pontos do
## meio que não fazem falta saem, e ele anda em linha reta onde dá.

const VIZINHAS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
]


## Casas do caminho de `de` até `ate`, contando as duas pontas. `livre` diz se
## dá para pisar numa casa; as duas pontas valem sempre. Devolve vazio se não
## existe caminho.
static func achar(de: Vector2i, ate: Vector2i, livre: Callable) -> Array[Vector2i]:
	if de == ate:
		return [de]
	# Busca em largura com custo: a diagonal pesa mais que o passo reto.
	var custo := {de: 0.0}
	var veio_de := {}
	var abertas: Array[Vector2i] = [de]
	while not abertas.is_empty():
		var melhor := 0
		for i in abertas.size():
			if _prioridade(abertas[i], ate, custo) < _prioridade(abertas[melhor], ate, custo):
				melhor = i
		var atual: Vector2i = abertas[melhor]
		abertas.remove_at(melhor)
		if atual == ate:
			break
		for passo in VIZINHAS:
			var vizinha := atual + passo
			if vizinha != ate and not livre.call(vizinha):
				continue
			if passo.x != 0 and passo.y != 0:
				# Diagonal só passa se as duas casas do lado deixam.
				if not _passavel(atual + Vector2i(passo.x, 0), de, ate, livre) \
						or not _passavel(atual + Vector2i(0, passo.y), de, ate, livre):
					continue
			var novo: float = custo[atual] + (1.4142 if passo.x != 0 and passo.y != 0 else 1.0)
			if not custo.has(vizinha) or novo < custo[vizinha] - 0.0001:
				custo[vizinha] = novo
				veio_de[vizinha] = atual
				if not abertas.has(vizinha):
					abertas.append(vizinha)
	if not veio_de.has(ate):
		return []
	var caminho: Array[Vector2i] = [ate]
	var casa := ate
	while casa != de:
		casa = veio_de[casa]
		caminho.push_front(casa)
	return caminho


## O mesmo que `achar`, com AStarGrid2D, dentro de `regiao`: na grade fina
## (0,5 m) a fazenda tem 16 vezes mais casas, e a busca da Godot dá conta.
## Fora da região nada é livre; as duas pontas valem sempre.
static func achar_na_regiao(de: Vector2i, ate: Vector2i, regiao: Rect2i, livre: Callable) -> Array[Vector2i]:
	if de == ate:
		return [de]
	if not regiao.has_point(de) or not regiao.has_point(ate):
		return achar(de, ate, func(casa: Vector2i) -> bool: return regiao.has_point(casa) and livre.call(casa))
	var grade := AStarGrid2D.new()
	grade.region = regiao
	grade.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grade.default_compute_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	grade.default_estimate_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	grade.update()
	for x in range(regiao.position.x, regiao.end.x):
		for y in range(regiao.position.y, regiao.end.y):
			var casa := Vector2i(x, y)
			if casa != de and casa != ate and not livre.call(casa):
				grade.set_point_solid(casa)
	var caminho: Array[Vector2i] = []
	caminho.assign(grade.get_id_path(de, ate))
	return caminho


## Tira do caminho os pontos do meio que não fazem falta: de cada ponto, pula
## para o mais distante que dá para alcançar em linha reta sem pisar em casa
## bloqueada. `pontos` está em metros; `bloqueada` recebe a casa.
static func encurtar(pontos: Array[Vector3], tamanho: float, bloqueada: Callable, folga: float = 0.3) -> Array[Vector3]:
	if pontos.size() <= 2:
		return pontos
	var curto: Array[Vector3] = [pontos[0]]
	var i := 0
	while i < pontos.size() - 1:
		var proximo := i + 1
		for j in range(pontos.size() - 1, i + 1, -1):
			if reta_livre(pontos[i], pontos[j], tamanho, bloqueada, folga):
				proximo = j
				break
		curto.append(pontos[proximo])
		i = proximo
	return curto


## Verdadeiro se a linha reta de `a` até `b` não passa por casa bloqueada,
## com `folga` metros de largura para cada lado.
static func reta_livre(a: Vector3, b: Vector3, tamanho: float, bloqueada: Callable, folga: float = 0.3) -> bool:
	var distancia := Vector2(b.x - a.x, b.z - a.z).length()
	var passos := maxi(1, ceili(distancia / (tamanho * 0.2)))
	var lado := Vector3(-(b.z - a.z), 0.0, b.x - a.x)
	if lado.length_squared() > 0.000001:
		lado = lado.normalized() * folga
	for passo in passos + 1:
		var ponto := a.lerp(b, float(passo) / float(passos))
		for desvio: Vector3 in [Vector3.ZERO, lado, -lado]:
			var p := ponto + desvio
			if bloqueada.call(Vector2i(floori(p.x / tamanho), floori(p.z / tamanho))):
				return false
	return true


## Ordem de visita das casas que deixa o trajeto curto: sempre a mais perto da
## última. `inicio` é a casa onde o personagem está.
static func rota_curta(inicio: Vector2i, casas: Array[Vector2i]) -> Array[Vector2i]:
	var restantes := casas.duplicate()
	var rota: Array[Vector2i] = []
	var atual := inicio
	while not restantes.is_empty():
		var melhor := 0
		for i in restantes.size():
			var distancia := Vector2(restantes[i] - atual).length_squared()
			var menor := Vector2(restantes[melhor] - atual).length_squared()
			# No empate, a ordem de leitura (linha, depois coluna) desempata.
			if distancia < menor or (is_equal_approx(distancia, menor) and _antes(restantes[i], restantes[melhor])):
				melhor = i
		atual = restantes[melhor]
		rota.append(atual)
		restantes.remove_at(melhor)
	return rota


static func _antes(a: Vector2i, b: Vector2i) -> bool:
	return a.y < b.y or (a.y == b.y and a.x < b.x)


static func _passavel(casa: Vector2i, de: Vector2i, ate: Vector2i, livre: Callable) -> bool:
	return casa == de or casa == ate or livre.call(casa)


static func _prioridade(casa: Vector2i, ate: Vector2i, custo: Dictionary) -> float:
	return float(custo[casa]) + Vector2(ate - casa).length()
