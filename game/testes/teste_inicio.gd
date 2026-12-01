extends Node3D
## Cena de teste do início do jogo: o primeiro plantio.
##
## A área jogável é uma grade de casas vazias. Não existe lote pronto: o jogador
## entra no modo de colocação, escolhe a casa e o personagem vai até lá colocar
## o tile de terra. Depois compra semente na loja, toca na terra para plantar,
## espera crescer e toca no milho para colher.
##
## Cada toque vira uma ordem na fila. O personagem anda até a casa, trabalha
## pelo tempo da ação com o indicador de carregamento acima da cabeça, e só
## quando o anel fecha é que o efeito e o custo são aplicados. As regras ficam
## em core/farm.gd; aqui fica só a apresentação.
##
## Para gravar a demonstração sem mexer em nada, rode com `-- --demo`.

const CAMINHO_JOGO := "res://data/jogo.json"
const CAMINHO_CULTURAS := "res://data/culturas.json"
const SHADER_CHAO: Shader = preload("res://shaders/solo_e_grama.gdshader")
const SHADER_GRADE: Shader = preload("res://shaders/grade_de_casas.gdshader")
const SHADER_MARCADOR: Shader = preload("res://shaders/marcador_de_casa.gdshader")
const SHADER_COR: Shader = preload("res://shaders/toon_cor.gdshader")

const CULTURA := "milho"
const PLANTAS_POR_LADO := 3
const TEXELS_POR_CASA := 2
const MARGEM_DA_MASCARA := 2
## Distância da cerca até a borda da área jogável, em metros.
const FOLGA_DA_CERCA := 0.45
## O personagem para a esta distância da borda do tile, do lado de fora.
const FOLGA_DE_TRABALHO := 0.35

const COR_VALIDO := Color(0.45, 0.92, 0.35)
const COR_INVALIDO := Color(0.96, 0.30, 0.24)
const COR_FILA := Color(1.0, 0.82, 0.30)
const COR_FOCO := Color(1.0, 1.0, 1.0)

const ACAO_TERRA := "colocar_terra"
const ACAO_PLANTAR := "plantar"
const ACAO_COLHER := "colher"

enum Fase { PARADO, ANDANDO, TRABALHANDO }

var _config: Dictionary = {}
var _cultura: Dictionary = {}
var _fazenda: Farm
var _tamanho := 2.0
## Relógio do jogo, em segundos. É ele que as regras e as plantas recebem.
var _relogio := 0.0
var _demonstracao := false

var _camera: Camera3D
var _fazendeiro: Farmer
var _hud: FarmHud
var _indicador: ActionIndicator
var _imagem_do_solo: Image
var _textura_do_solo: ImageTexture
var _canto_da_mascara := Vector2i.ZERO
var _material_da_grade: ShaderMaterial
var _opacidade_da_grade := 0.0
var _tween_da_grade: Tween
var _fantasma: MeshInstance3D
var _material_do_fantasma: ShaderMaterial
var _raiz_dos_marcadores: Node3D
var _raiz_das_plantas: Node3D
# Vector2i -> Array de CropPlant. As plantas de uma casa são criadas no
# primeiro plantio e reaproveitadas nos seguintes.
var _plantas: Dictionary = {}

var _modo_colocacao := false
var _casa_em_foco := Vector2i.ZERO
var _tem_foco := false

# Cada ordem: {"tipo": String, "casa": Vector2i, "marcador": Node3D}.
var _fila: Array[Dictionary] = []
var _ordem: Dictionary = {}
var _fase := Fase.PARADO
var _tempo_da_acao := 0.0
var _duracao_da_acao := 1.0

# Passos do painel "Primeiros passos" que não saem direto do estado da fazenda.
var _comprou := false
var _plantou := false
var _cresceu := false
var _colheu := false


func _ready() -> void:
	if "--demo" in OS.get_cmdline_user_args():
		# Demonstração para gravar: roda sozinha e ignora mouse e teclado.
		_demonstracao = true
		get_viewport().gui_disable_input = true

	_config = _carregar_json(CAMINHO_JOGO)
	var culturas := _carregar_json(CAMINHO_CULTURAS)
	_cultura = culturas.get(CULTURA, {})
	_fazenda = Farm.new(_config, culturas)
	var area: Dictionary = _config.get("area_jogavel", {})
	_tamanho = float(area.get("tamanho_da_casa", 2.0))

	RenderingServer.global_shader_parameter_set("vento_intensidade", 1.0)
	RenderingServer.global_shader_parameter_set("vento_so_folhas", 1.0)

	_montar_ambiente()
	_montar_chao()
	_montar_cerca()
	_montar_grade_e_marcadores()
	_montar_camera()
	_montar_fazendeiro()
	_montar_interface()
	_atualizar_interface()

	if _demonstracao:
		_rodar_demonstracao()


func _process(delta: float) -> void:
	_relogio += delta
	_conduzir_ordem(delta)

	for casa: Vector2i in _plantas:
		for planta: CropPlant in _plantas[casa]:
			planta.atualizar(_relogio, delta)

	if not _cresceu and _alguma_casa_madura():
		_cresceu = true
		_atualizar_interface()
		_hud.mostrar_aviso("O milho amadureceu. Toque nele para colher.")

	_atualizar_fantasma()
	_posicionar_indicador()


func _unhandled_input(evento: InputEvent) -> void:
	if _demonstracao:
		return
	var movimento := evento as InputEventMouseMotion
	if movimento != null:
		_atualizar_foco(movimento.position)
		return
	var botao := evento as InputEventMouseButton
	if botao != null and botao.pressed and botao.button_index == MOUSE_BUTTON_LEFT:
		# O toque na tela chega aqui como clique: o Godot emula o mouse.
		_atualizar_foco(botao.position)
		_ao_tocar()
		get_viewport().set_input_as_handled()


# --- Toques e ordens ---

func _ao_tocar() -> void:
	if _hud.loja_aberta():
		_hud.fechar_loja()
		return
	if not _tem_foco:
		if _modo_colocacao:
			_hud.mostrar_aviso(_texto_da_recusa({"motivo": Farm.RECUSA_FORA_DA_AREA}))
		return

	if _modo_colocacao:
		_pedir(ACAO_TERRA, _casa_em_foco)
		return
	match _fazenda.estado_da_casa(_casa_em_foco):
		Farm.Estado.TERRA:
			_pedir(ACAO_PLANTAR, _casa_em_foco)
		Farm.Estado.PLANTADO:
			_pedir(ACAO_COLHER, _casa_em_foco)
		_:
			# Grama: não faz nada. Só dá a dica enquanto não existe nenhum tile.
			if _fazenda.tiles_colocados == 0 and not _ocupado():
				_hud.mostrar_aviso("Toque em Colocar terra para escolher onde fica o tile.")


## Coloca uma ordem na fila, se ela for possível. Devolve se entrou.
func _pedir(tipo: String, casa: Vector2i) -> bool:
	var recusa := _recusa_ao_pedir(tipo, casa)
	if recusa != "":
		_hud.mostrar_aviso(recusa)
		return false
	_fila.append({"tipo": tipo, "casa": casa, "marcador": _criar_marcador(casa)})
	_atualizar_interface()
	return true


## Texto do motivo para não aceitar a ordem agora, ou vazio se pode. Leva em
## conta as moedas e as sementes já comprometidas com ordens que estão na fila.
func _recusa_ao_pedir(tipo: String, casa: Vector2i) -> String:
	if _tem_ordem_na_casa(casa):
		return "Essa casa já está na fila."
	match tipo:
		ACAO_TERRA:
			if not _fazenda.dentro_da_area(casa):
				return _texto_da_recusa({"motivo": Farm.RECUSA_FORA_DA_AREA})
			if _fazenda.estado_da_casa(casa) != Farm.Estado.LIVRE:
				return _texto_da_recusa({"motivo": Farm.RECUSA_CASA_OCUPADA})
			var falta := _preco_do_proximo_tile() - _moedas_livres()
			if falta > 0:
				return _texto_da_recusa({"motivo": Farm.RECUSA_SEM_MOEDAS, "falta": falta})
		ACAO_PLANTAR:
			var plantio := _fazenda.pode_plantar(casa, CULTURA)
			if not plantio["ok"] and plantio["motivo"] != Farm.RECUSA_SEM_SEMENTE:
				return _texto_da_recusa(plantio)
			if _fazenda.quantidade_de_sementes(CULTURA) - _pendentes(ACAO_PLANTAR) <= 0:
				return _texto_da_recusa({"motivo": Farm.RECUSA_SEM_SEMENTE})
		ACAO_COLHER:
			var colheita := _fazenda.pode_colher(casa, _relogio)
			if not colheita["ok"]:
				return _texto_da_recusa(colheita)
	return ""


func _conduzir_ordem(delta: float) -> void:
	match _fase:
		Fase.PARADO:
			if not _fila.is_empty():
				_ordem = _fila.pop_front()
				_fase = Fase.ANDANDO
				_fazendeiro.ir_para(_ponto_de_trabalho(_ordem["casa"]))
		Fase.TRABALHANDO:
			_tempo_da_acao += delta
			_indicador.definir_progresso(_tempo_da_acao / _duracao_da_acao)
			if _tempo_da_acao >= _duracao_da_acao:
				_concluir_ordem()


func _ao_chegar() -> void:
	if _fase != Fase.ANDANDO:
		return
	var tipo := String(_ordem["tipo"])
	var casa: Vector2i = _ordem["casa"]
	# Confere de novo: moedas e estado podem ter mudado durante a caminhada.
	var conferencia := _consultar(tipo, casa)
	if not conferencia.get("ok", false):
		_hud.mostrar_aviso(_texto_da_recusa(conferencia))
		_encerrar_ordem()
		return

	var acoes: Dictionary = _config.get("acoes", {})
	var acao: Dictionary = acoes.get(tipo, {})
	_duracao_da_acao = maxf(0.05, float(acao.get("duracao_s", 1.0)))
	_tempo_da_acao = 0.0
	_fase = Fase.TRABALHANDO
	_fazendeiro.olhar_para(_centro_da_casa(casa))
	_fazendeiro.trabalhando = true
	_indicador.mostrar(tipo, String(acao.get("nome", tipo)))
	_posicionar_indicador()


## O anel fechou: só agora o efeito e o custo são aplicados.
func _concluir_ordem() -> void:
	var tipo := String(_ordem["tipo"])
	var casa: Vector2i = _ordem["casa"]
	var resultado := {"ok": false, "motivo": ""}
	match tipo:
		ACAO_TERRA:
			resultado = _fazenda.colocar_terra(casa)
			if resultado["ok"]:
				_animar_terra(casa)
				_soltar_poeira(_centro_da_casa(casa))
		ACAO_PLANTAR:
			resultado = _fazenda.plantar(casa, CULTURA, _relogio)
			if resultado["ok"]:
				_plantou = true
				_mostrar_plantio(casa)
		ACAO_COLHER:
			resultado = _fazenda.colher(casa, _relogio)
			if resultado["ok"]:
				_colheu = true
				_mostrar_colheita(casa)
				_hud.mostrar_aviso("Colheu %d de milho." % int(resultado["quantidade"]))

	if resultado["ok"]:
		_indicador.concluir()
	else:
		_indicador.cancelar()
		_hud.mostrar_aviso(_texto_da_recusa(resultado))
	_encerrar_ordem()


func _encerrar_ordem() -> void:
	_soltar_marcador(_ordem)
	_ordem = {}
	_fazendeiro.trabalhando = false
	_fase = Fase.PARADO
	_atualizar_interface()


## Cancela a ação em andamento e esvazia a fila. Nada é aplicado nem cobrado.
func _cancelar_tudo() -> void:
	for ordem in _fila:
		_soltar_marcador(ordem)
	_fila.clear()
	_soltar_marcador(_ordem)
	_ordem = {}
	_fazendeiro.parar()
	_indicador.cancelar()
	_fase = Fase.PARADO
	_atualizar_interface()


func _consultar(tipo: String, casa: Vector2i) -> Dictionary:
	match tipo:
		ACAO_TERRA:
			return _fazenda.pode_colocar_terra(casa)
		ACAO_PLANTAR:
			return _fazenda.pode_plantar(casa, CULTURA)
		ACAO_COLHER:
			return _fazenda.pode_colher(casa, _relogio)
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


func _tem_ordem_na_casa(casa: Vector2i) -> bool:
	if not _ordem.is_empty() and _ordem["casa"] == casa:
		return true
	for ordem in _fila:
		if ordem["casa"] == casa:
			return true
	return false


## Preço do tile que seria pedido agora, depois dos que já estão na fila.
func _preco_do_proximo_tile() -> int:
	return _fazenda.preco_do_tile(_fazenda.tiles_colocados + _pendentes(ACAO_TERRA))


## Moedas que sobram depois de pagar os tiles que já estão na fila.
func _moedas_livres() -> int:
	var total := _fazenda.moedas
	for i in _pendentes(ACAO_TERRA):
		total -= _fazenda.preco_do_tile(_fazenda.tiles_colocados + i)
	return total


func _alguma_casa_madura() -> bool:
	for casa in _fazenda.casas_com_terra():
		if _fazenda.esta_madura(casa, _relogio):
			return true
	return false


func _texto_da_recusa(resultado: Dictionary) -> String:
	match String(resultado.get("motivo", "")):
		Farm.RECUSA_FORA_DA_AREA:
			return "Fora da área jogável."
		Farm.RECUSA_CASA_OCUPADA:
			return "Essa casa já tem terra."
		Farm.RECUSA_SEM_MOEDAS:
			return "Faltam %s." % _moedas_por_extenso(int(resultado.get("falta", 0)))
		Farm.RECUSA_SEM_SEMENTE:
			return "Você não tem semente de milho. Compre na loja."
		Farm.RECUSA_SEM_TERRA:
			return "Coloque um tile de terra aqui antes de plantar."
		Farm.RECUSA_JA_PLANTADO:
			return "Essa terra já está plantada."
		Farm.RECUSA_NADA_PLANTADO:
			return "Não tem nada plantado aqui."
		Farm.RECUSA_AINDA_CRESCENDO:
			return "O milho ainda está crescendo. Faltam %d s." % ceili(float(resultado.get("falta", 0.0)))
	return "Não deu para fazer isso agora."


func _moedas_por_extenso(valor: int) -> String:
	return "1 moeda" if valor == 1 else "%d moedas" % valor


# --- Interface ---

func _entrar_no_modo_colocacao() -> void:
	_hud.fechar_loja()
	_modo_colocacao = true
	_animar_grade(1.0)
	_atualizar_interface()


func _sair_do_modo_colocacao() -> void:
	_modo_colocacao = false
	_animar_grade(0.0)
	_atualizar_interface()


func _ao_pedir_compra(cultura: String, quantidade: int) -> void:
	var resultado := _fazenda.comprar_semente(cultura, quantidade)
	if not resultado["ok"]:
		_hud.mostrar_aviso(_texto_da_recusa(resultado))
		return
	_comprou = true
	_hud.fechar_loja()
	var nome := "1 semente" if quantidade == 1 else "%d sementes" % quantidade
	_hud.mostrar_aviso("Comprou %s de milho." % nome)
	_atualizar_interface()


func _atualizar_interface() -> void:
	_hud.atualizar_recursos(
		_fazenda.moedas,
		_fazenda.quantidade_de_sementes(CULTURA),
		_fazenda.quantidade_colhida(CULTURA)
	)
	_hud.atualizar_passos([_fazenda.tiles_colocados > 0, _comprou, _plantou, _cresceu, _colheu])
	_hud.definir_modo_colocacao(_modo_colocacao, _preco_do_proximo_tile())
	_hud.definir_cancelar_visivel(_ocupado())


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
	_casa_em_foco = _casa_sob(ponto_da_tela)
	_tem_foco = _fazenda.dentro_da_area(_casa_em_foco)


func _casa_sob(ponto_da_tela: Vector2) -> Vector2i:
	var origem := _camera.project_ray_origin(ponto_da_tela)
	var direcao := _camera.project_ray_normal(ponto_da_tela)
	# O milho alto esconde parte da casa de trás. Se o raio passa por um pé já
	# crescido, o toque é nele, e não no chão que aparece atrás.
	var no_alto := _casa_no_plano(origem, direcao, 0.6)
	if _fazenda.estado_da_casa(no_alto) == Farm.Estado.PLANTADO:
		var duracao := float(_cultura.get("tempo_crescimento_s", 15.0))
		if CropGrowth.progresso(_fazenda.plantado_em(no_alto), _relogio, duracao) >= 0.6:
			return no_alto
	return _casa_no_plano(origem, direcao, 0.0)


func _casa_no_plano(origem: Vector3, direcao: Vector3, altura: float) -> Vector2i:
	if absf(direcao.y) < 0.0001:
		return Vector2i(-1, -1)
	var ponto := origem + direcao * ((altura - origem.y) / direcao.y)
	return Vector2i(floori(ponto.x / _tamanho), floori(ponto.z / _tamanho))


func _atualizar_fantasma() -> void:
	var mostrar := _tem_foco and not _hud.loja_aberta()
	var cor := COR_FOCO
	var preenchimento := 0.10
	if mostrar and _modo_colocacao:
		# Tile fantasma: verde onde cabe, vermelho onde não cabe.
		var cabe := _recusa_ao_pedir(ACAO_TERRA, _casa_em_foco) == ""
		cor = COR_VALIDO if cabe else COR_INVALIDO
		preenchimento = 0.38
	elif mostrar:
		# Fora do modo de colocação, só destaca casas em que dá para agir.
		mostrar = _fazenda.estado_da_casa(_casa_em_foco) != Farm.Estado.LIVRE

	_fantasma.visible = mostrar
	if mostrar:
		var centro := _centro_da_casa(_casa_em_foco)
		_fantasma.position = Vector3(centro.x, 0.04, centro.z)
		_material_do_fantasma.set_shader_parameter("cor", cor)
		_material_do_fantasma.set_shader_parameter("preenchimento", preenchimento)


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


func _soltar_marcador(ordem: Dictionary) -> void:
	var marcador: Node3D = ordem.get("marcador")
	if marcador != null and is_instance_valid(marcador):
		marcador.queue_free()


func _criar_quadrado(material: Material) -> MeshInstance3D:
	var plano := PlaneMesh.new()
	plano.size = Vector2(_tamanho, _tamanho) * 0.94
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

func _centro_da_casa(casa: Vector2i) -> Vector3:
	return Vector3((casa.x + 0.5) * _tamanho, 0.0, (casa.y + 0.5) * _tamanho)


func _lado_da_area() -> Vector2:
	return Vector2(_fazenda.colunas, _fazenda.linhas) * _tamanho


## Ponto na borda do tile onde o personagem para para trabalhar. Prefere um lado
## que não pise em plantação, dentro da área, de frente para a câmera e perto.
func _ponto_de_trabalho(casa: Vector2i) -> Vector3:
	var centro := _centro_da_casa(casa)
	var melhor := centro
	var menor_custo := INF
	for lado: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
		var vizinha := casa + lado
		var ponto := centro + Vector3(lado.x, 0.0, lado.y) * (_tamanho * 0.5 + FOLGA_DE_TRABALHO)
		var custo := ponto.distance_to(_fazendeiro.position)
		if not _fazenda.dentro_da_area(vizinha):
			custo += 60.0
		elif _fazenda.estado_da_casa(vizinha) == Farm.Estado.PLANTADO:
			custo += 100.0
		if lado.x < 0 or lado.y < 0:
			# Do lado de trás ele ficaria escondido pelo milho.
			custo += 1.5
		if custo < menor_custo:
			menor_custo = custo
			melhor = ponto
	return melhor


func _plantas_da_casa(casa: Vector2i) -> Array:
	if _plantas.has(casa):
		return _plantas[casa]
	var lista: Array = []
	var gerador := RandomNumberGenerator.new()
	gerador.seed = hash(casa)
	for linha in PLANTAS_POR_LADO:
		for coluna in PLANTAS_POR_LADO:
			var planta := CropPlant.new()
			planta.name = "Milho_%d_%d_%d_%d" % [casa.x, casa.y, linha, coluna]
			planta.position = Vector3(
				(casa.x + (coluna + 0.5) / float(PLANTAS_POR_LADO)) * _tamanho
						+ gerador.randf_range(-0.05, 0.05),
				0.0,
				(casa.y + (linha + 0.5) / float(PLANTAS_POR_LADO)) * _tamanho
			)
			planta.rotation.y = gerador.randf_range(0.0, TAU)
			planta.configurar(_cultura)
			_raiz_das_plantas.add_child(planta)
			lista.append(planta)
	_plantas[casa] = lista
	return lista


## As nove mudas aparecem em onda, todas com o mesmo instante de plantio da regra.
func _mostrar_plantio(casa: Vector2i) -> void:
	var lista := _plantas_da_casa(casa)
	for i in lista.size():
		var planta: CropPlant = lista[i]
		planta.limpar()
		get_tree().create_timer(float(i) * 0.05).timeout.connect(planta.plantar.bind(_relogio))


func _mostrar_colheita(casa: Vector2i) -> void:
	var lista := _plantas_da_casa(casa)
	for i in lista.size():
		get_tree().create_timer(float(i) * 0.04).timeout.connect(_colher_planta.bind(lista[i]))


func _colher_planta(planta: CropPlant) -> void:
	if not planta.colher():
		planta.limpar()


## A terra nasce do meio da casa para fora, em vez de aparecer de uma vez.
func _animar_terra(casa: Vector2i) -> void:
	var tween := create_tween()
	tween.tween_method(func(valor: float) -> void: _pintar_casa(casa, valor), 0.0, 1.0, 0.35) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _pintar_casa(casa: Vector2i, valor: float) -> void:
	var base := (casa - _canto_da_mascara) * TEXELS_POR_CASA
	for dx in TEXELS_POR_CASA:
		for dy in TEXELS_POR_CASA:
			_imagem_do_solo.set_pixel(base.x + dx, base.y + dy, Color(valor, 0.0, 0.0))
	_textura_do_solo.update(_imagem_do_solo)


func _soltar_poeira(posicao: Vector3) -> void:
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
	poeira.amount = 22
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


## Chão único. A máscara cobre a área jogável inteira, com uma margem, e começa
## vazia: cada tile colocado pinta a sua casa.
func _montar_chao() -> void:
	_canto_da_mascara = -Vector2i(MARGEM_DA_MASCARA, MARGEM_DA_MASCARA)
	var casas_na_mascara := Vector2i(_fazenda.colunas, _fazenda.linhas) \
			+ Vector2i(MARGEM_DA_MASCARA, MARGEM_DA_MASCARA) * 2

	_imagem_do_solo = Image.create_empty(
		casas_na_mascara.x * TEXELS_POR_CASA,
		casas_na_mascara.y * TEXELS_POR_CASA,
		false,
		Image.FORMAT_R8
	)
	_imagem_do_solo.fill(Color(0.0, 0.0, 0.0))
	_textura_do_solo = ImageTexture.create_from_image(_imagem_do_solo)

	var material := ShaderMaterial.new()
	material.shader = SHADER_CHAO
	material.set_shader_parameter("mascara_solo", _textura_do_solo)
	material.set_shader_parameter("origem_grade", Vector2(_canto_da_mascara) * _tamanho)
	material.set_shader_parameter("tamanho_grade", Vector2(casas_na_mascara) * _tamanho)
	var passo := _tamanho / float(PLANTAS_POR_LADO)
	material.set_shader_parameter("passo_sulco", passo)
	material.set_shader_parameter("deslocamento_sulco", passo * 0.5)

	var plano := PlaneMesh.new()
	plano.size = Vector2(120.0, 120.0)

	var chao := MeshInstance3D.new()
	chao.name = "Chao"
	chao.mesh = plano
	chao.material_override = material
	chao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lado := _lado_da_area()
	chao.position = Vector3(lado.x * 0.5, 0.0, lado.y * 0.5)
	add_child(chao)


## Cerca baixa em volta da área jogável, para ela ficar visível.
func _montar_cerca() -> void:
	var raiz := Node3D.new()
	raiz.name = "Cerca"
	add_child(raiz)

	var madeira := ShaderMaterial.new()
	madeira.shader = SHADER_COR
	madeira.set_shader_parameter("cor", Color(0.74, 0.55, 0.36))

	var malha_do_poste := BoxMesh.new()
	malha_do_poste.size = Vector3(0.14, 0.62, 0.14)
	var malha_da_tabua := BoxMesh.new()
	malha_da_tabua.size = Vector3(1.0, 0.09, 0.05)

	var lado := _lado_da_area()
	var minimo := Vector3(-FOLGA_DA_CERCA, 0.0, -FOLGA_DA_CERCA)
	var maximo := Vector3(lado.x + FOLGA_DA_CERCA, 0.0, lado.y + FOLGA_DA_CERCA)
	var cantos: Array[Vector3] = [
		minimo,
		Vector3(maximo.x, 0.0, minimo.z),
		maximo,
		Vector3(minimo.x, 0.0, maximo.z),
	]
	for i in cantos.size():
		var de := cantos[i]
		var ate := cantos[(i + 1) % cantos.size()]
		var trechos := maxi(1, roundi(de.distance_to(ate) / _tamanho))
		for t in trechos:
			var inicio := de.lerp(ate, float(t) / float(trechos))
			var fim := de.lerp(ate, float(t + 1) / float(trechos))

			var poste := MeshInstance3D.new()
			poste.mesh = malha_do_poste
			poste.material_override = madeira
			poste.position = inicio + Vector3.UP * 0.31
			raiz.add_child(poste)

			for altura: float in [0.26, 0.48]:
				var tabua := MeshInstance3D.new()
				tabua.mesh = malha_da_tabua
				tabua.material_override = madeira
				tabua.position = (inicio + fim) * 0.5 + Vector3.UP * altura
				tabua.scale.x = inicio.distance_to(fim)
				tabua.rotation.y = atan2(-(fim.z - inicio.z), fim.x - inicio.x)
				raiz.add_child(tabua)


func _montar_grade_e_marcadores() -> void:
	# Linhas da grade, visíveis só no modo de colocação.
	_material_da_grade = ShaderMaterial.new()
	_material_da_grade.shader = SHADER_GRADE
	_material_da_grade.set_shader_parameter("tamanho_da_casa", _tamanho)
	_material_da_grade.set_shader_parameter("opacidade", 0.0)
	var lado := _lado_da_area()
	var plano := PlaneMesh.new()
	plano.size = lado + Vector2(0.06, 0.06)
	var grade := MeshInstance3D.new()
	grade.name = "Grade"
	grade.mesh = plano
	grade.material_override = _material_da_grade
	grade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grade.position = Vector3(lado.x * 0.5, 0.02, lado.y * 0.5)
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

	_raiz_das_plantas = Node3D.new()
	_raiz_das_plantas.name = "Plantas"
	add_child(_raiz_das_plantas)


## Câmera fixa, com a área jogável inteira no quadro.
func _montar_camera() -> void:
	var lado := _lado_da_area()
	# O alvo fica um pouco à frente do centro, para a barra de baixo não cobrir casa nenhuma.
	var alvo := Vector3(lado.x * 0.5 + 0.85, 0.0, lado.y * 0.5 + 0.85)

	var inclinacao := deg_to_rad(50.0)
	var giro := deg_to_rad(45.0)
	var distancia := 2.7 * maxf(lado.x, lado.y)
	var direcao := Vector3(
		cos(inclinacao) * sin(giro),
		sin(inclinacao),
		cos(inclinacao) * cos(giro)
	)

	_camera = Camera3D.new()
	_camera.name = "Camera"
	_camera.fov = 30.0
	_camera.near = 0.5
	_camera.far = 160.0
	add_child(_camera)
	_camera.look_at_from_position(alvo + direcao * distancia, alvo, Vector3.UP)
	_camera.make_current()


func _montar_fazendeiro() -> void:
	var personagem: Dictionary = _config.get("personagem", {})
	_fazendeiro = Farmer.new()
	_fazendeiro.name = "Fazendeiro"
	_fazendeiro.velocidade = float(personagem.get("velocidade_m_s", 3.0))
	var lado := _lado_da_area()
	_fazendeiro.position = Vector3(lado.x * 0.5 + _tamanho * 0.5, 0.0, lado.y * 0.5 + _tamanho * 0.5)
	_fazendeiro.rotation.y = deg_to_rad(45.0)
	_fazendeiro.chegou.connect(_ao_chegar)
	add_child(_fazendeiro)


func _montar_interface() -> void:
	# O indicador fica numa camada abaixo do HUD, para não cobrir os painéis.
	var camada := CanvasLayer.new()
	camada.name = "IndicadorDeAcao"
	camada.layer = 1
	add_child(camada)
	_indicador = ActionIndicator.new()
	camada.add_child(_indicador)

	_hud = FarmHud.new()
	_hud.name = "Hud"
	add_child(_hud)
	_hud.configurar_loja(
		CULTURA,
		"Semente de %s" % String(_cultura.get("nome", CULTURA)).to_lower(),
		_fazenda.preco_da_semente(CULTURA)
	)
	_hud.pediu_modo_colocacao.connect(_entrar_no_modo_colocacao)
	_hud.pediu_concluir_colocacao.connect(_sair_do_modo_colocacao)
	_hud.pediu_cancelar.connect(_cancelar_tudo)
	_hud.pediu_compra.connect(_ao_pedir_compra)


# --- Demonstração ---

## Roteiro do primeiro plantio, para gravar: três tiles onde o "jogador"
## escolhe (dois vizinhos e um separado), compra, plantio, espera e colheita.
func _rodar_demonstracao() -> void:
	var casas: Array[Vector2i] = [Vector2i(2, 2), Vector2i(3, 2), Vector2i(1, 4)]

	await _esperar(1.2)
	_entrar_no_modo_colocacao()
	await _esperar(0.9)
	for casa in casas:
		_casa_em_foco = casa
		_tem_foco = true
		await _esperar(0.7)
		_pedir(ACAO_TERRA, casa)
	# Mostra o fantasma vermelho numa casa que já está na fila.
	_casa_em_foco = casas[1]
	await _esperar(0.9)
	_tem_foco = false
	await _esperar_ficar_livre()
	_sair_do_modo_colocacao()

	await _esperar(0.8)
	_hud.abrir_loja()
	for quantidade: int in [2, 3]:
		await _esperar(0.5)
		_hud.definir_quantidade_da_loja(quantidade)
	await _esperar(0.8)
	_hud.confirmar_compra()

	await _esperar(1.0)
	for casa in casas:
		_casa_em_foco = casa
		_tem_foco = true
		await _esperar(0.45)
		_pedir(ACAO_PLANTAR, casa)
	_tem_foco = false
	await _esperar_ficar_livre()

	# Espera crescer: todas as casas maduras.
	while not casas.all(func(casa: Vector2i) -> bool: return _fazenda.esta_madura(casa, _relogio)):
		await get_tree().process_frame
	await _esperar(1.5)
	for casa in casas:
		_casa_em_foco = casa
		_tem_foco = true
		await _esperar(0.45)
		_pedir(ACAO_COLHER, casa)
	_tem_foco = false
	await _esperar_ficar_livre()


func _esperar(segundos: float) -> void:
	await get_tree().create_timer(segundos).timeout


func _esperar_ficar_livre() -> void:
	while _ocupado():
		await get_tree().process_frame
