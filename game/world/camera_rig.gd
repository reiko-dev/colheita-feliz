class_name CameraRig
extends Node3D
## Câmera em órbita sobre a fazenda: gira na horizontal, inclina na vertical e
## aproxima. Tem dois modos, que o jogador escolhe no HUD:
## - livre (padrão): olha para um ponto do chão que o jogador arrasta à vontade,
##   sem voltar para o personagem;
## - seguindo: fica sempre centralizada no personagem.
## Quem usa só pede os movimentos: a suavização é daqui.

const SUAVIDADE := 9.0
const PIXELS_POR_VOLTA := 900.0
## Onde a escolha do modo fica guardada no aparelho (o mesmo arquivo do som).
const SECAO_DAS_OPCOES := "camera"
const CHAVE_DO_MODO := "seguir_fazendeiro"
## Quanto o ponto livre pode passar da borda da área, em metros.
const FOLGA_DA_BORDA := 3.0
## Quantas vezes a câmera pode chegar mais perto do que o limite antigo (9 m).
const ZOOM_EXTRA := 16.0
## Quantas vezes a câmera pode ficar mais longe do que o limite antigo.
const AFASTAMENTO_EXTRA := 16.0
## O plano de corte próximo acompanha a distância, para nada sumir de perto.
const CORTE_PROXIMO_MAXIMO := 0.5
const CORTE_PROXIMO_MINIMO := 0.02
## Rolagem pela borda da tela (câmera livre, mouse): velocidade máxima em
## alturas de tela por segundo. Assim anda igual perto e longe.
const VELOCIDADE_DA_BORDA := 0.9
## Camada de desenho das coisas do jogo que flutuam no mundo (placas "À venda",
## selos de colheita, placa da obra, selo de produção). O modo foto tira essa
## camada da câmera, sem mexer na visibilidade que cada uma controla.
const CAMADA_DA_INTERFACE := 1 << 19

var camera: Camera3D
## Quem a câmera acompanha quando está perto.
var seguir: Node3D
var centro := Vector3.ZERO
var distancia_minima := 9.0
var distancia_maxima := 40.0
var inclinacao_minima := deg_to_rad(25.0)
var inclinacao_maxima := deg_to_rad(80.0)
## Com a câmera longe, o alvo recua um pouco na direção dela, para a barra de
## baixo não cobrir a borda da área.
var recuo_do_alvo := 1.2
## Ligado: a câmera fica centralizada em `seguir`. Desligado: câmera livre.
var seguindo := false:
	set(valor):
		if valor == seguindo:
			return
		seguindo = valor
		if not seguindo:
			# Solta onde está agora, sem pulo.
			_ponto_livre = _limitar(_foco - lado_da_camera() * recuo_do_alvo)

var _giro_padrao := deg_to_rad(45.0)
var _inclinacao_padrao := deg_to_rad(50.0)
var _distancia_padrao := 32.0
var _giro := 0.0
var _giro_alvo := 0.0
var _inclinacao := 0.0
var _inclinacao_alvo := 0.0
var _distancia := 0.0
var _distancia_alvo := 0.0
var _foco := Vector3.ZERO
## Ponto do chão que a câmera livre olha.
var _ponto_livre := Vector3.ZERO
## Metade do lado da área jogável, em metros.
var _meio_lado := 10.0


func _init() -> void:
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 30.0
	camera.near = 0.5
	camera.far = 220.0
	add_child(camera)


## `lado` é o maior lado da área jogável, em metros.
func configurar(centro_da_area: Vector3, lado: float) -> void:
	centro = centro_da_area
	_meio_lado = lado * 0.5
	_distancia_padrao = 2.7 * lado
	distancia_maxima = 3.6 * lado * AFASTAMENTO_EXTRA
	distancia_minima = minf(9.0, _distancia_padrao * 0.5) / ZOOM_EXTRA
	centralizar(true)


## Volta para a vista inicial: giro, inclinação e distância de começo e, na
## câmera livre, o meio da área. `na_hora` pula a suavização.
func centralizar(na_hora: bool = false) -> void:
	_ponto_livre = centro
	# Escolhe a volta mais próxima, para não rodopiar depois de vários giros.
	_giro_alvo = _giro + angle_difference(_giro, _giro_padrao)
	_inclinacao_alvo = _inclinacao_padrao
	_distancia_alvo = _distancia_padrao
	if na_hora:
		_giro = _giro_padrao
		_giro_alvo = _giro_padrao
		_inclinacao = _inclinacao_alvo
		_distancia = _distancia_alvo
		_foco = _alvo()
		_posicionar()


## Gira em volta da fazenda. Positivo leva a câmera para a direita.
func girar(radianos: float) -> void:
	_giro_alvo += radianos


## Positivo olha mais de cima.
func inclinar(radianos: float) -> void:
	_inclinacao_alvo = clampf(_inclinacao_alvo + radianos, inclinacao_minima, inclinacao_maxima)


## `fator` menor que 1 aproxima, maior que 1 afasta.
func aproximar(fator: float) -> void:
	_distancia_alvo = clampf(_distancia_alvo * fator, distancia_minima, distancia_maxima)


## Arrasto na tela, em pixels: na horizontal gira, na vertical inclina.
func arrastar(pixels: Vector2) -> void:
	girar(-pixels.x * TAU / PIXELS_POR_VOLTA)
	inclinar(pixels.y * TAU / PIXELS_POR_VOLTA * 0.6)


## Câmera livre: arrasta o chão junto com o dedo ou o mouse. `pixels` é o
## movimento na tela e `altura_da_tela` a altura da tela, em pixels.
func deslocar(pixels: Vector2, altura_da_tela: float) -> void:
	if altura_da_tela <= 0.0:
		return
	# Metros por pixel no ponto que a câmera olha.
	var metros := 2.0 * _distancia * tan(deg_to_rad(camera.fov) * 0.5) / altura_da_tela
	var frente := Vector3(-sin(_giro), 0.0, -cos(_giro))
	var direita := Vector3(cos(_giro), 0.0, -sin(_giro))
	# Na tela, o chão "para o fundo" aparece encurtado pela inclinação.
	var encurtamento := maxf(sin(_inclinacao), 0.3)
	var passo := -direita * pixels.x * metros + frente * pixels.y * metros / encurtamento
	_ponto_livre = _limitar(_ponto_livre + passo)


## Câmera livre: o mouse encostado na borda leva a câmera para aquele lado.
## `direcao` está na tela (x para a direita, y para baixo), com tamanho até 1.
func rolar_pela_borda(direcao: Vector2, delta: float, altura_da_tela: float) -> void:
	if seguindo or direcao == Vector2.ZERO:
		return
	# Mesmo caminho do arrasto, ao contrário: arrastar puxa o chão, a borda
	# empurra a câmera.
	deslocar(-direcao.limit_length(1.0) * VELOCIDADE_DA_BORDA * altura_da_tela * delta, altura_da_tela)


## Ponto do chão que a câmera livre olha.
func ponto_livre() -> Vector3:
	return _ponto_livre


## Lê o modo guardado no aparelho. Sem nada guardado, fica a câmera livre.
## Liga ou desliga, nesta câmera, a camada das coisas do jogo no mundo.
func mostrar_interface_no_mundo(mostrar: bool) -> void:
	camera.set_cull_mask_value(20, mostrar)


func carregar_modo(caminho: String) -> void:
	var arquivo := ConfigFile.new()
	var valor: Variant = false
	if arquivo.load(caminho) == OK:
		valor = arquivo.get_value(SECAO_DAS_OPCOES, CHAVE_DO_MODO, false)
	seguindo = bool(valor)


## Guarda o modo atual, sem mexer no resto do arquivo (som e outras opções).
func salvar_modo(caminho: String) -> void:
	var arquivo := ConfigFile.new()
	arquivo.load(caminho)
	arquivo.set_value(SECAO_DAS_OPCOES, CHAVE_DO_MODO, seguindo)
	arquivo.save(caminho)


## Direção no chão para uma entrada de tela: x é a direita e y é para o fundo.
func direcao_no_chao(entrada: Vector2) -> Vector3:
	var frente := Vector3(-sin(_giro), 0.0, -cos(_giro))
	var direita := Vector3(cos(_giro), 0.0, -sin(_giro))
	return direita * entrada.x + frente * entrada.y


## Direção no chão que aponta do alvo para a câmera.
func lado_da_camera() -> Vector3:
	return Vector3(sin(_giro), 0.0, cos(_giro))


func giro_alvo() -> float:
	return _giro_alvo


func inclinacao_alvo() -> float:
	return _inclinacao_alvo


## Distância atual da câmera até o ponto que ela olha (já suavizada).
func distancia() -> float:
	return _distancia


## Distância da vista inicial: é o zoom de 100%.
func distancia_padrao() -> float:
	return _distancia_padrao


func distancia_alvo() -> float:
	return _distancia_alvo


func _process(delta: float) -> void:
	var passo := 1.0 - exp(-SUAVIDADE * delta)
	_giro = lerpf(_giro, _giro_alvo, passo)
	_inclinacao = lerpf(_inclinacao, _inclinacao_alvo, passo)
	# A distância anda em escala logarítmica: cada passo de zoom tem a mesma
	# cara bem longe e bem perto.
	if _distancia > 0.0 and _distancia_alvo > 0.0:
		_distancia = exp(lerpf(log(_distancia), log(_distancia_alvo), passo))
	else:
		_distancia = _distancia_alvo
	_foco = _foco.lerp(_alvo(), passo)
	_posicionar()


func _alvo() -> Vector3:
	if seguindo and seguir != null:
		return Vector3(seguir.position.x, 0.6, seguir.position.z)
	# O alvo recua um pouco na direção da câmera, para a barra de baixo não
	# cobrir a borda da área.
	return _ponto_livre + lado_da_camera() * recuo_do_alvo


## Mantém o ponto livre sobre a área, com uma folga, para não se perder no vazio.
func _limitar(ponto: Vector3) -> Vector3:
	var alcance := _meio_lado + FOLGA_DA_BORDA
	return Vector3(
		clampf(ponto.x, centro.x - alcance, centro.x + alcance),
		0.0,
		clampf(ponto.z, centro.z - alcance, centro.z + alcance)
	)


func _posicionar() -> void:
	var direcao := Vector3(
		cos(_inclinacao) * sin(_giro),
		sin(_inclinacao),
		cos(_inclinacao) * cos(_giro)
	)
	camera.position = _foco + direcao * _distancia
	camera.far = maxf(220.0, _distancia * 3.0)
	camera.near = clampf(_distancia * 0.04, CORTE_PROXIMO_MINIMO, CORTE_PROXIMO_MAXIMO)
	camera.look_at_from_position(camera.position, _foco, Vector3.UP)
