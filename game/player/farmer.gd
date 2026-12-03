class_name Farmer
extends Node3D
## Personagem provisório (placeholder): feito de formas simples, sem esqueleto
## e sem modelo externo. Tem tronco, cabeça, chapéu, braços, pernas e três
## ferramentas (enxada, foice e a semente na mão).
##
## Segue um caminho de pontos e avisa quando chega, ou anda na direção que o
## teclado manda. As animações são feitas por código, uma para cada situação:
## parado, andando, preparando o solo, plantando, colhendo e carregando (mover
## e excluir tile).

signal chegou

const SHADER: Shader = preload("res://shaders/toon_cor.gdshader")
const ALTURA_DA_CABECA := 1.72

const COR_ROUPA := Color(0.26, 0.47, 0.78)
const COR_PELE := Color(0.97, 0.79, 0.63)
const COR_CALCA := Color(0.36, 0.27, 0.22)
const COR_CHAPEU := Color(0.94, 0.78, 0.42)
const COR_CABO := Color(0.62, 0.42, 0.25)
const COR_METAL := Color(0.80, 0.84, 0.87)
const COR_SEMENTE := Color(0.93, 0.80, 0.45)

## Ação de cada tipo de ordem da cena -> animação.
const ANIMACOES := {
	"colocar_terra": "enxada",
	"plantar": "plantar",
	"colher": "foice",
	"mover": "carregar",
	"excluir": "carregar",
}

## Metros por segundo.
var velocidade := 3.0
## Direção no chão pedida pelo teclado. Vale só enquanto ele não está indo a
## um ponto nem trabalhando. Zero deixa ele parado.
var direcao_manual := Vector3.ZERO
## Recebe um ponto e devolve o ponto permitido mais próximo (a área onde ele
## pode andar). Sem isso, anda para qualquer lugar.
var prender := Callable()
## Recebe um ponto e diz se dá para pisar ali no passeio pelo teclado.
var pode_pisar := Callable()
## Ligado enquanto ele executa uma ação parado.
var trabalhando: bool:
	get:
		return _animacao != ""
	set(valor):
		if not valor:
			_animacao = ""
			_mostrar_ferramenta("")
		elif _animacao == "":
			trabalhar("")

var _caminho: Array[Vector3] = []
var _andando := false
var _tempo := 0.0
## Tempo desde o começo da ação, para o golpe começar sempre do mesmo ponto.
var _tempo_da_acao := 0.0
var _animacao := ""
var _corpo: Node3D
var _tronco: Node3D
var _braco_esq: Node3D
var _braco_dir: Node3D
var _perna_esq: Node3D
var _perna_dir: Node3D
var _ferramentas: Dictionary = {}


func _init() -> void:
	_corpo = Node3D.new()
	_corpo.name = "Corpo"
	add_child(_corpo)

	_perna_esq = _criar_membro("PernaEsq", Vector3(-0.13, 0.38, 0.0), 0.10, 0.40, COR_CALCA, _corpo)
	_perna_dir = _criar_membro("PernaDir", Vector3(0.13, 0.38, 0.0), 0.10, 0.40, COR_CALCA, _corpo)

	# Tronco, cabeça e braços giram juntos quando ele se abaixa ou se vira.
	_tronco = Node3D.new()
	_tronco.name = "Tronco"
	_tronco.position = Vector3(0.0, 0.36, 0.0)
	_corpo.add_child(_tronco)

	var barriga := CapsuleMesh.new()
	barriga.radius = 0.27
	barriga.height = 0.66
	_adicionar(barriga, Vector3(0.0, 0.32, 0.0), COR_ROUPA, _tronco)

	var cabeca := SphereMesh.new()
	cabeca.radius = 0.25
	cabeca.height = 0.50
	_adicionar(cabeca, Vector3(0.0, 0.84, 0.0), COR_PELE, _tronco)

	var olho := SphereMesh.new()
	olho.radius = 0.035
	olho.height = 0.07
	_adicionar(olho, Vector3(-0.09, 0.88, 0.225), Color(0.16, 0.11, 0.09), _tronco)
	_adicionar(olho, Vector3(0.09, 0.88, 0.225), Color(0.16, 0.11, 0.09), _tronco)

	var aba := CylinderMesh.new()
	aba.top_radius = 0.43
	aba.bottom_radius = 0.43
	aba.height = 0.04
	_adicionar(aba, Vector3(0.0, 1.04, 0.0), COR_CHAPEU, _tronco)

	var copa := CylinderMesh.new()
	copa.top_radius = 0.19
	copa.bottom_radius = 0.24
	copa.height = 0.17
	_adicionar(copa, Vector3(0.0, 1.13, 0.0), COR_CHAPEU, _tronco)

	_braco_esq = _criar_membro("BracoEsq", Vector3(-0.33, 0.52, 0.0), 0.085, 0.44, COR_ROUPA, _tronco)
	_braco_dir = _criar_membro("BracoDir", Vector3(0.33, 0.52, 0.0), 0.085, 0.44, COR_ROUPA, _tronco)
	_montar_ferramentas()


func _process(delta: float) -> void:
	_tempo += delta
	_tempo_da_acao += delta
	var em_movimento := _andando
	if _andando:
		_seguir_caminho(delta)
	elif _animacao == "" and direcao_manual.length_squared() > 0.0001:
		var rumo := Vector3(direcao_manual.x, 0.0, direcao_manual.z).normalized()
		_andar_pelo_teclado(rumo * velocidade * delta)
		rotation.y = lerp_angle(rotation.y, atan2(rumo.x, rumo.z), minf(1.0, delta * 12.0))
		em_movimento = true
	_animar(em_movimento, delta)


## Anda em linha reta até `ponto`. Emite `chegou` no fim.
func ir_para(ponto: Vector3) -> void:
	seguir([ponto])


## Anda de ponto em ponto. Emite `chegou` quando chega ao último.
func seguir(pontos: Array[Vector3]) -> void:
	_caminho.clear()
	for ponto in pontos:
		var permitido := _prender(ponto)
		_caminho.append(Vector3(permitido.x, 0.0, permitido.z))
	_andando = not _caminho.is_empty()


func parar() -> void:
	_andando = false
	_caminho.clear()
	trabalhando = false


func esta_andando() -> bool:
	return _andando


## Começa a animação da ação da cena (`tipo` é o da ordem: "colocar_terra",
## "plantar", "colher", "mover" ou "excluir"). Tipo desconhecido usa a de
## carregar.
func trabalhar(tipo: String) -> void:
	_animacao = String(ANIMACOES.get(tipo, "carregar"))
	_tempo_da_acao = 0.0
	match _animacao:
		"enxada":
			_mostrar_ferramenta("enxada")
		"foice":
			_mostrar_ferramenta("foice")
		"plantar":
			_mostrar_ferramenta("semente")
		_:
			_mostrar_ferramenta("")


## Nome da animação em curso: "parado", "andando", "enxada", "plantar",
## "foice" ou "carregar".
func animacao_atual() -> String:
	if _animacao != "":
		return _animacao
	return "andando" if _andando or direcao_manual.length_squared() > 0.0001 else "parado"


## Vira o rosto para `ponto`, sem andar.
func olhar_para(ponto: Vector3) -> void:
	var direcao := ponto - position
	direcao.y = 0.0
	if direcao.length_squared() > 0.0001:
		rotation.y = atan2(direcao.x, direcao.z)


# --- Movimento ---

func _seguir_caminho(delta: float) -> void:
	var passo := velocidade * delta
	while passo > 0.0 and not _caminho.is_empty():
		var falta := _caminho[0] - position
		falta.y = 0.0
		var distancia := falta.length()
		if distancia <= passo:
			position = _caminho[0]
			_caminho.remove_at(0)
			passo -= distancia
		else:
			var direcao := falta / distancia
			position += direcao * passo
			rotation.y = lerp_angle(rotation.y, atan2(direcao.x, direcao.z), minf(1.0, delta * 14.0))
			passo = 0.0
	if _caminho.is_empty():
		_andando = false
		chegou.emit()


## Anda o que o teclado pediu. Se o ponto não deixa pisar, tenta escorregar
## por um eixo só.
func _andar_pelo_teclado(passo: Vector3) -> void:
	for tentativa: Vector3 in [passo, Vector3(passo.x, 0.0, 0.0), Vector3(0.0, 0.0, passo.z)]:
		if tentativa.length_squared() < 0.0000001:
			continue
		var destino := _prender(position + tentativa)
		if not pode_pisar.is_valid() or pode_pisar.call(destino):
			position = Vector3(destino.x, 0.0, destino.z)
			return


func _prender(ponto: Vector3) -> Vector3:
	if prender.is_valid():
		return prender.call(ponto)
	return ponto


# --- Animações ---

func _animar(em_movimento: bool, delta: float) -> void:
	# Pose de cada animação: altura e inclinação do corpo, giro do tronco,
	# ângulo dos braços (negativo levanta para a frente) e das pernas.
	var altura := 0.0
	var inclinar_tronco := 0.0
	var virar_tronco := 0.0
	var balanco := 0.0
	var braco_esq := Vector3.ZERO
	var braco_dir := Vector3.ZERO
	var perna_esq := 0.0
	var perna_dir := 0.0
	var escala := Vector3.ONE

	if _animacao == "enxada":
		# Levanta a enxada devagar e desce de uma vez.
		var ciclo := fmod(_tempo_da_acao, 0.62) / 0.62
		var golpe := 0.0
		if ciclo < 0.62:
			golpe = -2.5 * ease(ciclo / 0.62, 0.6)
		else:
			golpe = lerpf(-2.5, -0.55, ease((ciclo - 0.62) / 0.16, 3.0)) if ciclo < 0.78 else -0.55
		braco_dir = Vector3(golpe, 0.0, -0.12)
		braco_esq = Vector3(golpe * 0.92, 0.0, 0.12)
		inclinar_tronco = remap(golpe, -2.5, -0.55, -0.12, 0.38)
		altura = -0.03 if ciclo >= 0.72 else 0.0
	elif _animacao == "plantar":
		# Agachado, a mão vai ao chão e volta.
		var toque := sin(_tempo_da_acao * 8.0)
		altura = -0.20
		inclinar_tronco = 0.62 + toque * 0.05
		braco_dir = Vector3(-0.95 + toque * 0.28, 0.0, 0.0)
		braco_esq = Vector3(-0.25, 0.0, 0.25)
		perna_esq = -0.75
		perna_dir = -0.75
	elif _animacao == "foice":
		# Vira o tronco de um lado para o outro, com o braço esticado.
		var corte := sin(_tempo_da_acao * 9.5)
		virar_tronco = corte * 0.62
		inclinar_tronco = 0.30
		braco_dir = Vector3(-1.15, 0.0, -0.35 - corte * 0.25)
		braco_esq = Vector3(-0.35, 0.0, 0.30)
		altura = -0.06
	elif _animacao == "carregar":
		# Os dois braços para a frente, empurrando, e o corpo amassa e estica.
		var onda := sin(_tempo_da_acao * 9.0)
		braco_dir = Vector3(-1.25 + onda * 0.15, 0.0, 0.0)
		braco_esq = Vector3(-1.25 - onda * 0.15, 0.0, 0.0)
		inclinar_tronco = 0.18
		escala = Vector3(1.0 + onda * 0.03, 1.0 - onda * 0.05, 1.0 + onda * 0.03)
	elif em_movimento:
		# Passadas: pernas e braços cruzados, com um saltinho a cada passo.
		var passada := sin(_tempo * 13.0)
		perna_esq = passada * 0.75
		perna_dir = -passada * 0.75
		braco_esq = Vector3(-passada * 0.6, 0.0, 0.08)
		braco_dir = Vector3(passada * 0.6, 0.0, -0.08)
		altura = absf(passada) * 0.06
		balanco = passada * 0.05
		inclinar_tronco = 0.10
	else:
		# Parado: respira, e os braços balançam de leve.
		var respiro := sin(_tempo * 2.2)
		escala = Vector3(1.0 + respiro * 0.012, 1.0 + respiro * 0.018, 1.0 + respiro * 0.012)
		braco_esq = Vector3(respiro * 0.04, 0.0, 0.10 + respiro * 0.03)
		braco_dir = Vector3(-respiro * 0.04, 0.0, -0.10 - respiro * 0.03)

	# Tudo chega na pose aos poucos, para a troca de animação não dar tranco.
	var peso := minf(1.0, delta * 18.0)
	_corpo.position.y = lerpf(_corpo.position.y, altura, peso)
	_corpo.rotation.z = lerpf(_corpo.rotation.z, balanco, peso)
	_corpo.scale = _corpo.scale.lerp(escala, peso)
	_tronco.rotation.x = lerpf(_tronco.rotation.x, inclinar_tronco, peso)
	_tronco.rotation.y = lerpf(_tronco.rotation.y, virar_tronco, peso)
	_braco_esq.rotation = _braco_esq.rotation.lerp(braco_esq, peso)
	_braco_dir.rotation = _braco_dir.rotation.lerp(braco_dir, peso)
	_perna_esq.rotation.x = lerpf(_perna_esq.rotation.x, perna_esq, peso)
	_perna_dir.rotation.x = lerpf(_perna_dir.rotation.x, perna_dir, peso)


func _mostrar_ferramenta(nome: String) -> void:
	for chave: String in _ferramentas:
		(_ferramentas[chave] as Node3D).visible = chave == nome


# --- Montagem ---

## Braço ou perna: uma cápsula pendurada num pivô (o ombro ou o quadril).
func _criar_membro(nome: String, posicao: Vector3, raio: float, comprimento: float, cor: Color, pai: Node3D) -> Node3D:
	var pivo := Node3D.new()
	pivo.name = nome
	pivo.position = posicao
	pai.add_child(pivo)
	var capsula := CapsuleMesh.new()
	capsula.radius = raio
	capsula.height = comprimento
	_adicionar(capsula, Vector3(0.0, -comprimento * 0.5 + raio, 0.0), cor, pivo)
	return pivo


## As ferramentas ficam na mão direita, escondidas até a ação pedir.
func _montar_ferramentas() -> void:
	var mao := Vector3(0.0, -0.36, 0.0)

	var enxada := Node3D.new()
	enxada.name = "Enxada"
	enxada.position = mao
	_braco_dir.add_child(enxada)
	var cabo := CylinderMesh.new()
	cabo.top_radius = 0.028
	cabo.bottom_radius = 0.028
	cabo.height = 0.95
	_adicionar(cabo, Vector3(0.0, -0.30, 0.0), COR_CABO, enxada)
	var lamina := BoxMesh.new()
	lamina.size = Vector3(0.24, 0.05, 0.20)
	_adicionar(lamina, Vector3(0.0, -0.76, 0.09), COR_METAL, enxada)
	_ferramentas["enxada"] = enxada

	var foice := Node3D.new()
	foice.name = "Foice"
	foice.position = mao
	_braco_dir.add_child(foice)
	var punho := CylinderMesh.new()
	punho.top_radius = 0.03
	punho.bottom_radius = 0.03
	punho.height = 0.30
	_adicionar(punho, Vector3(0.0, -0.10, 0.0), COR_CABO, foice)
	# A lâmina curva é feita de três pedaços retos, em arco.
	var pedaco := BoxMesh.new()
	pedaco.size = Vector3(0.20, 0.07, 0.025)
	for i in 3:
		var angulo := deg_to_rad(20.0 + 42.0 * i)
		var peca := _adicionar(pedaco, Vector3(-0.09 - sin(angulo) * 0.16 + 0.05, -0.28 - (1.0 - cos(angulo)) * 0.16, 0.0), COR_METAL, foice)
		peca.rotation.z = angulo
	_ferramentas["foice"] = foice

	var semente := Node3D.new()
	semente.name = "Semente"
	semente.position = mao
	_braco_dir.add_child(semente)
	var grao := SphereMesh.new()
	grao.radius = 0.07
	grao.height = 0.14
	_adicionar(grao, Vector3(0.0, -0.08, 0.0), COR_SEMENTE, semente)
	_ferramentas["semente"] = semente

	_mostrar_ferramenta("")


func _adicionar(malha: Mesh, posicao: Vector3, cor: Color, pai: Node3D) -> MeshInstance3D:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("cor", cor)
	var peca := MeshInstance3D.new()
	peca.mesh = malha
	peca.position = posicao
	peca.material_override = material
	pai.add_child(peca)
	return peca
