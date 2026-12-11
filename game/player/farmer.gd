class_name Farmer
extends Node3D
## O fazendeiro: o modelo do Tripo (assets/models/personagem/fazendeiro.glb),
## com esqueleto mixamo e seis animações (parado, andar, enxada, plantar,
## colher e carregar). As ferramentas (enxada, foice, saquinho de sementes e
## regador, de FerramentasDoFazendeiro) ficam presas à mão direita e só
## aparecem na ação que as usa.
##
## Preparar a terra usa o clipe agachado "enxada" do modelo. Regar usa uma
## pose feita no Godot (PoseDeRegar) por cima do "parado". A pegada das
## ferramentas (mão fechada, cada item seguro pelo lugar certo, a lâmina da
## enxada rente à terra) é da Empunhadura, aplicada depois de tudo.
##
## Segue um caminho de pontos e avisa quando chega, ou anda na direção que o
## teclado manda.

signal chegou
## A lâmina da enxada bateu no chão (para o som e a terra espirrando).
signal golpe_de_enxada

const MODELO: PackedScene = preload("res://assets/models/personagem/fazendeiro.glb")
const SHADER_COR: Shader = preload("res://shaders/toon_cor.gdshader")
const ALTURA_DA_CABECA := 1.72
## Altura do modelo, do chão ao alto do chapéu, em metros.
const ALTURA := 1.5
## O modelo olha para +x; este giro o deixa olhando para +z, como o jogo espera.
const GIRO_DO_MODELO := -PI / 2.0
## Tempo da mistura entre uma animação e a seguinte.
const MISTURA := 0.2
const OSSO_DA_MAO := "mixamorig_RightHand"
## A semente e o regador são pequenos perto do resto: crescem um pouco na mão
## para a câmera do jogo, que fica longe, conseguir mostrar.
const ESCALA_NA_MAO := {"semente": 1.4, "regador": 1.6}
## As ferramentas no tamanho do personagem chibi.
const TAMANHO_DA_FERRAMENTA := 0.85

## Ação de cada tipo de ordem da cena -> animação.
const ANIMACOES := {
	"colocar_terra": "enxada",
	"arar": "enxada",
	"plantar": "plantar",
	"colher": "foice",
	"mover": "carregar",
	"excluir": "carregar",
	"ajudar": "regar",
}
## Nome da animação do jogo -> clipe do modelo.
const CLIPES := {
	"parado": "parado",
	"andando": "andar",
	"enxada": "enxada",
	"regar": "parado",
	"plantar": "plantar",
	"foice": "colher",
	"carregar": "carregar",
}
## Segundo do clipe em que cada animação do jogo começa. As ações duram até
## 1,5 s e os clipes do modelo têm de 6 a 20 s, então cada ação mostra só o
## trecho que combina com ela. O regador toca o "parado" por baixo da pose
## feita no Godot.
const INICIO := {"carregar": 5.0, "enxada": 7.6}
## Clipes tocados em vai e volta entre dois quadros (24 por segundo), em vez
## de seguidos: [quadro inicial, quadro final, segundos da ida, segundos da
## volta]. No "colher", a ida é a foice subindo para trás até o quadro 34 e a
## volta é o corte, rápido; o resto do clipe (a foice passando por cima da
## cabeça) fica de fora.
const VAI_E_VOLTA := {"colher": [20.0, 34.0, 0.5, 0.22]}
## Velocidade de cada clipe. O andar acompanha os 3 m/s do movimento.
const RITMO := {"andar": 1.6, "enxada": 1.3, "plantar": 1.2, "colher": 1.2, "carregar": 1.2}

## Metros por segundo.
var velocidade := 3.0
## Direção no chão pedida pelo teclado. Vale só enquanto ele não está indo a
## um ponto nem trabalhando. Zero deixa ele parado.
var direcao_manual := Vector3.ZERO
## Recebe um ponto e devolve o ponto permitido mais próximo (a área onde ele
## pode andar). Sem isso, anda para qualquer lugar.
var prender := Callable()
## Recebe um ponto e diz se dá para pisar ali no passeio pelo teclado.
## Plantação deixa; celeiro e construções não.
var pode_pisar := Callable()
## Recebe dois pontos e diz se dá para ir de um ao outro no passeio pelo
## teclado (as cercas barram o caminho entre duas casas livres).
var pode_ir := Callable()
## Ligado enquanto ele executa uma ação parado.
var trabalhando: bool:
	get:
		return _animacao != ""
	set(valor):
		if not valor:
			_animacao = ""
			_mostrar_ferramenta("")
			_ligar_poses()
		elif _animacao == "":
			trabalhar("")

var _caminho: Array[Vector3] = []
var _andando := false
var _animacao := ""
var _modelo: Node3D
var _tocador: AnimationPlayer
var _clipe_atual := ""
## Relógio do vai e volta do clipe atual (segundos).
var _vai_e_volta := 0.0
var _ferramentas: Dictionary = {}
var _rega: PoseDeRegar
var _empunhadura: Empunhadura


func _init() -> void:
	_modelo = MODELO.instantiate() as Node3D
	_modelo.name = "Modelo"
	_modelo.scale = Vector3.ONE * ALTURA
	_modelo.rotation.y = GIRO_DO_MODELO
	add_child(_modelo)

	for no in _modelo.find_children("*", "MeshInstance3D", true, false):
		var malha := no as MeshInstance3D
		var material := malha.get_active_material(0)
		if material is BaseMaterial3D:
			malha.material_override = ModeloGlb.material((material as BaseMaterial3D).albedo_texture)

	_tocador = _modelo.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_preparar_clipes()
	_montar_ferramentas()
	_montar_poses()


func _ready() -> void:
	_tocar("parado", true)


func _process(delta: float) -> void:
	var em_movimento := _andando
	if _andando:
		_seguir_caminho(delta)
	elif _animacao == "" and direcao_manual.length_squared() > 0.0001:
		var rumo := Vector3(direcao_manual.x, 0.0, direcao_manual.z).normalized()
		_andar_pelo_teclado(rumo * velocidade * delta)
		rotation.y = lerp_angle(rotation.y, atan2(rumo.x, rumo.z), minf(1.0, delta * 12.0))
		em_movimento = true
	if _empunhadura != null and _rega != null:
		_empunhadura.regando = _rega.peso()
	if _animacao != "":
		_tocar(_animacao)
	else:
		_tocar("andando" if em_movimento else "parado")
	_andar_no_vai_e_volta(delta)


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
	match _animacao:
		"enxada":
			_mostrar_ferramenta("enxada")
		"foice":
			_mostrar_ferramenta("foice")
		"plantar":
			_mostrar_ferramenta("semente")
		"regar":
			_mostrar_ferramenta("regador")
		_:
			_mostrar_ferramenta("")
	_ligar_poses()
	_tocar(_animacao, true)


## Nome da animação em curso: "parado", "andando", "enxada", "plantar",
## "foice", "regar" ou "carregar".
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
## por um eixo só. Se ele já está num lugar onde não se pisa (uma construção
## caiu em cima dele), anda livre até sair: nunca fica preso.
func _andar_pelo_teclado(passo: Vector3) -> void:
	var preso_onde_esta: bool = pode_pisar.is_valid() and not pode_pisar.call(position)
	for tentativa: Vector3 in [passo, Vector3(passo.x, 0.0, 0.0), Vector3(0.0, 0.0, passo.z)]:
		if tentativa.length_squared() < 0.0000001:
			continue
		var destino := _prender(position + tentativa)
		if not preso_onde_esta and pode_ir.is_valid() and not pode_ir.call(position, destino):
			continue
		if preso_onde_esta or not pode_pisar.is_valid() or pode_pisar.call(destino):
			position = Vector3(destino.x, 0.0, destino.z)
			return


func _prender(ponto: Vector3) -> Vector3:
	if prender.is_valid():
		return prender.call(ponto)
	return ponto


# --- Animações ---

## Todos os clipes em laço, e sem o deslocamento do quadril no chão: quem anda
## é o nó, não o esqueleto.
func _preparar_clipes() -> void:
	if _tocador == null:
		return
	for nome in _tocador.get_animation_list():
		var clipe := _tocador.get_animation(nome)
		if clipe.has_meta("preparado"):
			continue
		clipe.set_meta("preparado", true)
		clipe.loop_mode = Animation.LOOP_LINEAR
		for trilha in clipe.get_track_count():
			if clipe.track_get_type(trilha) != Animation.TYPE_POSITION_3D:
				continue
			if not String(clipe.track_get_path(trilha)).ends_with(":mixamorig_Hips"):
				continue
			var inicio: Vector3 = clipe.track_get_key_value(trilha, 0)
			for chave in clipe.track_get_key_count(trilha):
				var valor: Vector3 = clipe.track_get_key_value(trilha, chave)
				clipe.track_set_key_value(trilha, chave, Vector3(inicio.x, valor.y, inicio.z))


## Toca a animação do jogo `nome`, misturando com a anterior. `do_inicio`
## recomeça o clipe mesmo que ele já esteja tocando.
func _tocar(nome: String, do_inicio: bool = false) -> void:
	if _tocador == null:
		return
	var clipe: String = CLIPES.get(nome, "parado")
	if clipe == _clipe_atual and not do_inicio:
		return
	_clipe_atual = clipe
	if VAI_E_VOLTA.has(clipe):
		# Quem anda com o clipe é `_andar_no_vai_e_volta`, quadro a quadro.
		_vai_e_volta = 0.0
		_tocador.play(clipe, MISTURA, 0.0)
		_tocador.seek(float(VAI_E_VOLTA[clipe][0]) / 24.0, true)
		return
	_tocador.play(clipe, MISTURA, float(RITMO.get(clipe, 1.0)))
	if do_inicio:
		_tocador.seek(float(INICIO.get(nome, 0.0)), true)


## Leva o clipe de vai e volta ao quadro certo: a ida devagar, desacelerando
## no alto, e a volta rápida, acelerando.
func _andar_no_vai_e_volta(delta: float) -> void:
	if _tocador == null or not VAI_E_VOLTA.has(_clipe_atual):
		return
	var dados: Array = VAI_E_VOLTA[_clipe_atual]
	var ida := float(dados[2])
	var volta := float(dados[3])
	_vai_e_volta = fmod(_vai_e_volta + delta, ida + volta)
	var s: float
	if _vai_e_volta < ida:
		var t := _vai_e_volta / ida
		s = 1.0 - (1.0 - t) * (1.0 - t)
	else:
		var t := (_vai_e_volta - ida) / volta
		s = 1.0 - t * t
	_tocador.seek(lerpf(float(dados[0]), float(dados[1]), s) / 24.0, true)


func _mostrar_ferramenta(nome: String) -> void:
	for chave: String in _ferramentas:
		(_ferramentas[chave] as Node3D).visible = chave == nome
	if _ferramentas.has("regador"):
		var agua := (_ferramentas["regador"] as Node3D).find_child("Agua", true, false) as CPUParticles3D
		if agua != null:
			agua.emitting = nome == "regador" and _animacao == "regar"


# --- Montagem ---

## As ferramentas ficam na mão direita, escondidas até a ação pedir.
func _montar_ferramentas() -> void:
	var esqueleto := _modelo.find_child("Skeleton3D", true, false) as Skeleton3D
	if esqueleto == null or esqueleto.find_bone(OSSO_DA_MAO) < 0:
		return
	var mao := BoneAttachment3D.new()
	mao.name = "Mao"
	mao.bone_name = OSSO_DA_MAO
	esqueleto.add_child(mao)
	# A posição e o giro de cada ferramenta na mão são da Empunhadura, a cada
	# quadro. Aqui só ficam penduradas no osso da mão.
	var suporte := Node3D.new()
	suporte.name = "Ferramentas"
	mao.add_child(suporte)
	for nome: String in ["enxada", "foice", "semente", "regador"]:
		var ferramenta := FerramentasDoFazendeiro.criar(nome)
		suporte.add_child(ferramenta)
		_ferramentas[nome] = ferramenta
	_mostrar_ferramenta("")


## As poses feitas no Godot, aplicadas por cima do clipe que estiver tocando.
func _montar_poses() -> void:
	var esqueleto := _modelo.find_child("Skeleton3D", true, false) as Skeleton3D
	if esqueleto == null:
		return
	_rega = PoseDeRegar.new()
	_rega.name = "PoseDeRegar"
	esqueleto.add_child(_rega)
	# Por último: a pegada, depois de tudo o que mexe no braço.
	_empunhadura = Empunhadura.new()
	_empunhadura.name = "Empunhadura"
	_empunhadura.no_do_chao = self
	_empunhadura.enxada_no_chao.connect(func() -> void: golpe_de_enxada.emit())
	# O modelo é escalado por ALTURA; as ferramentas são medidas em metros.
	for nome: String in _ferramentas:
		var no_suporte := (_ferramentas[nome] as Node3D)
		_empunhadura.ferramentas[nome] = no_suporte
		_empunhadura.escalas[nome] = TAMANHO_DA_FERRAMENTA / ALTURA * float(ESCALA_NA_MAO.get(nome, 1.0))
	esqueleto.add_child(_empunhadura)


func _ligar_poses() -> void:
	if _rega != null:
		_rega.ativo = _animacao == "regar"
