class_name CropPlant
extends Node3D
## Uma planta no canteiro: mostra o modelo da fase atual e anima o crescimento.
##
## As regras de tempo ficam em CropGrowth. Aqui fica só a apresentação:
## um modelo por fase, escala contínua dentro da fase, amassa e estica na troca
## de malha, brilho quando madura, e a saída na colheita.
## O vento não mexe em nós: é feito no shader.

signal amadureceu(planta: CropPlant)
signal colhida(planta: CropPlant)

enum Estado { VAZIA, CRESCENDO, MADURA, COLHENDO }

const SHADER_PLANTA: Shader = preload("res://shaders/planta_toon.gdshader")
## Parte de baixo do modelo usada para achar onde o caule toca o chão.
const FRACAO_DA_BASE := 0.04
const COR_TERRA := Color(0.52, 0.35, 0.22)
const COR_FOLHA := Color(0.55, 0.80, 0.32)
const COR_OURO := Color(1.0, 0.82, 0.30)

static var _cache_modelos: Dictionary = {}
static var _malha_particula: QuadMesh
static var _curva_particula: Curve

var estado: Estado = Estado.VAZIA
## Desligado, toda planta se desenha sozinha. Só para medir a diferença
## (tests/medir_desempenho.gd).
static var desenhar_em_lote := true

## Quem desenha em lote as plantas paradas. Sem ele, cada planta se desenha.
var campo: CampoDePlantas

var _no_lote := false

var _fases: Array = []
var _inicios: Array = []
var _duracao := 15.0
var _plantado_em := 0.0
var _progresso := 0.0
var _fase_logica := -1
var _fase_visual := -1
var _tempo := 0.0
var _semente := 0.0

# Valores animados por tweens.
var _deformacao := Vector3.ONE
var _erguer := 0.0
var _brilho := 0.0

var _pivo: Node3D
var _malha: MeshInstance3D
var _material: ShaderMaterial
var _particulas: CPUParticles3D
var _tween: Tween
var _tween_brilho: Tween


func _init() -> void:
	_pivo = Node3D.new()
	_pivo.name = "Pivo"
	_pivo.visible = false
	add_child(_pivo)

	_material = ShaderMaterial.new()
	_material.shader = SHADER_PLANTA

	_malha = MeshInstance3D.new()
	_malha.name = "Malha"
	_malha.material_override = _material
	_malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_pivo.add_child(_malha)



func _ready() -> void:
	_semente = global_position.x * 1.7 + global_position.z * 2.3
	_material.set_shader_parameter("base_mundo", global_position)


## Recebe a definição da cultura, no formato de data/culturas.json.
func configurar(cultura: Dictionary) -> void:
	_fases = cultura.get("fases", [])
	_duracao = float(cultura.get("tempo_crescimento_s", 15.0))
	_inicios.clear()
	for fase: Dictionary in _fases:
		_inicios.append(float(fase.get("inicio", 0.0)))
		_carregar_modelo(String(fase.get("modelo", "")))


## Começa um ciclo novo. `plantado_em` é o instante do plantio, em segundos.
## Pode estar no passado: a planta já aparece na fase correspondente.
func plantar(plantado_em: float) -> void:
	if _fases.is_empty():
		return
	_parar_tween()
	_sair_do_lote()
	_plantado_em = plantado_em
	_progresso = 0.0
	_fase_logica = -1
	_fase_visual = -1
	_deformacao = Vector3.ONE
	_erguer = 0.0
	_definir_brilho(0.0, 0.0)
	estado = Estado.CRESCENDO


## Mostra de uma vez a planta de um plantio antigo (a fazenda que veio do
## save), já na fase em que está em `agora`, sem o salto de nascer nem as
## partículas. Uma fazenda grande abria com um tween e um emissor por pé.
func plantar_ja_crescida(plantado_em: float, agora: float) -> void:
	plantar(plantado_em)
	if estado != Estado.CRESCENDO:
		return
	_progresso = CropGrowth.progresso(_plantado_em, agora, _duracao)
	_fase_logica = CropGrowth.indice_da_fase(_progresso, _inicios)
	_mostrar_fase(_fase_logica)
	if _progresso >= 1.0:
		estado = Estado.MADURA
		_definir_brilho(1.0, 0.0)
		amadureceu.emit(self)
	_aplicar_forma()


## Corrige o instante do plantio sem recomeçar a planta (o servidor informou
## o instante certo). Não faz nada num canteiro vazio.
func acertar_plantio(plantado_em: float) -> void:
	if estado != Estado.VAZIA:
		_plantado_em = plantado_em


## Esvazia o canteiro na hora, sem animação e sem avisar ninguém.
## Serve para quando o relógio volta para antes do plantio.
func limpar() -> void:
	_parar_tween()
	_sair_do_lote()
	_definir_brilho(0.0, 0.0)
	estado = Estado.VAZIA
	_pivo.visible = false
	_fase_logica = -1
	_fase_visual = -1
	_progresso = 0.0
	_erguer = 0.0
	_deformacao = Vector3.ONE


## Mostra a planta no instante `agora` do relógio do jogo. O relógio pode andar
## para a frente ou para trás; `delta` só alimenta o pulso do brilho.
func atualizar(agora: float, delta: float) -> void:
	_tempo += delta
	if estado == Estado.CRESCENDO or estado == Estado.MADURA:
		_progresso = CropGrowth.progresso(_plantado_em, agora, _duracao)
		if estado == Estado.MADURA and _progresso < 1.0:
			# O relógio voltou: a planta deixa de estar madura.
			estado = Estado.CRESCENDO
			_definir_brilho(0.0, 0.2)
		var indice := CropGrowth.indice_da_fase(_progresso, _inicios)
		if indice != _fase_logica:
			_fase_logica = indice
			_animar_troca(indice)
		if estado == Estado.CRESCENDO and _progresso >= 1.0:
			estado = Estado.MADURA
			_definir_brilho(1.0, 0.5)
			amadureceu.emit(self)
	_aplicar_forma()


## Colhe a planta madura. Devolve falso se ainda não dá para colher.
func colher() -> bool:
	if estado != Estado.MADURA:
		return false
	estado = Estado.COLHENDO
	_parar_tween()
	_sair_do_lote()
	_definir_brilho(0.0, 0.2)
	_tween = create_tween()
	_tween.tween_property(self, "_deformacao", Vector3(1.14, 0.84, 1.14), 0.10) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(_soltar_particulas.bind(COR_OURO))
	_tween.tween_property(self, "_deformacao", Vector3(0.82, 1.22, 0.82), 0.12) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "_erguer", 0.9, 0.26) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(self, "_deformacao", Vector3(0.02, 0.02, 0.02), 0.26) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_finalizar_colheita)
	return true


func progresso() -> float:
	return _progresso


## Nome da fase visível, ou texto vazio se o canteiro está vazio.
func nome_da_fase() -> String:
	if _fase_logica < 0 or _fase_logica >= _fases.size():
		return ""
	var fase: Dictionary = _fases[_fase_logica]
	return String(fase.get("nome", fase.get("id", "")))


func _finalizar_colheita() -> void:
	limpar()
	colhida.emit(self)


func _animar_troca(indice: int) -> void:
	_parar_tween()
	_tween = create_tween()
	if _fase_visual < 0:
		# Plantio: o broto salta da terra.
		_mostrar_fase(indice)
		_deformacao = Vector3(0.05, 0.05, 0.05)
		_soltar_particulas(COR_TERRA)
		_tween.tween_property(self, "_deformacao", Vector3(0.88, 1.22, 0.88), 0.16) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tween.tween_property(self, "_deformacao", Vector3.ONE, 0.30) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return

	# Troca de fase: amassa, troca a malha no ponto mais baixo, estica e assenta.
	var ultima := indice == _fases.size() - 1
	_tween.tween_property(self, "_deformacao", Vector3(1.18, 0.72, 1.18), 0.13) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(_mostrar_fase.bind(indice))
	_tween.tween_callback(_soltar_particulas.bind(COR_OURO if ultima else COR_FOLHA))
	_tween.tween_property(self, "_deformacao", Vector3(0.86, 1.20, 0.86), 0.12) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "_deformacao", Vector3.ONE, 0.34) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _mostrar_fase(indice: int) -> void:
	var fase: Dictionary = _fases[indice]
	var dados: Dictionary = _carregar_modelo(String(fase.get("modelo", "")))
	_malha.mesh = dados["malha"]
	_malha.transform = dados["transformacao"]
	_material.set_shader_parameter("textura_albedo", dados["textura"])
	_material.set_shader_parameter("fruto_verde", clampf(float(fase.get("fruto_verde", 0.0)), 0.0, 1.0))
	_fase_visual = indice
	_pivo.visible = true


func _altura_atual() -> float:
	if _fase_visual < 0:
		return 0.0
	var fase: Dictionary = _fases[_fase_visual]
	var inicial := float(fase.get("altura_inicial", 1.0))
	var altura_fim := float(fase.get("altura_final", inicial))
	if _fase_visual != _fase_logica:
		# A troca ainda está na metade: segura a altura final da fase que sai.
		return altura_fim
	var local := CropGrowth.progresso_na_fase(_progresso, _inicios, _fase_visual)
	return lerpf(inicial, altura_fim, 1.0 - pow(1.0 - local, 2.0))


## Fração do modelo que fica abaixo do chão na fase visível. Serve para as
## culturas que só têm o modelo maduro: na fase de broto, a planta aparece
## menor e meio enterrada, e só as folhas de cima saem da terra.
func _enterrar_atual() -> float:
	if _fase_visual < 0:
		return 0.0
	var fase: Dictionary = _fases[_fase_visual]
	return clampf(float(fase.get("enterrar", 0.0)), 0.0, 0.95)


func _aplicar_forma() -> void:
	var altura := maxf(_altura_atual(), 0.001)
	# Madura, a planta não muda de tamanho: só o brilho de borda pulsa.
	var pulso := 1.0
	if estado == Estado.MADURA and _fase_visual == _fase_logica:
		pulso = 0.75 + 0.25 * sin(_tempo * 2.6 + _semente + 0.8)
	_pivo.scale = Vector3.ONE * altura * _deformacao
	_pivo.position.y = _erguer - altura * _deformacao.y * _enterrar_atual()
	_material.set_shader_parameter("brilho_maduro", _brilho * pulso)
	_acertar_lote()


## Verdadeiro enquanto a planta é desenhada pelo lote, e não por ela mesma.
func em_lote() -> bool:
	return _no_lote


## Quantos segundos faltam para a planta trocar de fase ou amadurecer. Madura
## (ou vazia), não muda mais: devolve um número grande.
func segundos_ate_mudar() -> float:
	if estado != Estado.CRESCENDO:
		return 1.0e9
	var limite := 1.0
	for inicio: float in _inicios:
		if inicio > _progresso:
			limite = minf(limite, inicio)
	return maxf((limite - _progresso) * _duracao, 0.0)


## Parada (sem animação em curso), a planta passa para o desenho em lote.
## Quando volta a animar, sai dele.
func _acertar_lote() -> void:
	var parada := desenhar_em_lote and campo != null and is_inside_tree() and _fase_visual >= 0 and _fase_visual == _fase_logica \
			and (estado == Estado.CRESCENDO or estado == Estado.MADURA) \
			and (_tween == null or not _tween.is_valid()) \
			and (_tween_brilho == null or not _tween_brilho.is_valid())
	if not parada:
		_sair_do_lote()
		return
	var forma := global_transform * _pivo.transform * _malha.transform
	if _no_lote:
		if estado == Estado.CRESCENDO:
			campo.mover(self, forma)
		return
	var fase: Dictionary = _fases[_fase_visual]
	var caminho := String(fase.get("modelo", ""))
	_no_lote = true
	_pivo.visible = false
	campo.por(self, caminho, _carregar_modelo(caminho), clampf(float(fase.get("fruto_verde", 0.0)), 0.0, 1.0), forma, global_position, _brilho)


func _sair_do_lote() -> void:
	if not _no_lote:
		return
	_no_lote = false
	if campo != null and is_instance_valid(campo):
		campo.tirar(self)
	_pivo.visible = _fase_visual >= 0


func _exit_tree() -> void:
	_sair_do_lote()


func _definir_brilho(valor: float, duracao: float) -> void:
	if _tween_brilho != null and _tween_brilho.is_valid():
		_tween_brilho.kill()
	if duracao <= 0.0 or not is_inside_tree():
		_brilho = valor
		return
	_tween_brilho = create_tween()
	_tween_brilho.tween_property(self, "_brilho", valor, duracao)


func _parar_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


func _soltar_particulas(cor: Color) -> void:
	# As partículas só existem em quem já soltou alguma: numa fazenda cheia
	# eram mais de mil emissores parados, que o motor conferia a cada quadro.
	if _particulas == null:
		_particulas = _criar_particulas()
		add_child(_particulas)
	_particulas.color = cor
	_particulas.position.y = maxf(_altura_atual() * 0.45, 0.08)
	_particulas.restart()
	_particulas.emitting = true


func _criar_particulas() -> CPUParticles3D:
	if _malha_particula == null:
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.vertex_color_use_as_albedo = true
		material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		material.billboard_keep_scale = true
		_malha_particula = QuadMesh.new()
		_malha_particula.size = Vector2(0.09, 0.09)
		_malha_particula.material = material
		_curva_particula = Curve.new()
		_curva_particula.add_point(Vector2(0.0, 1.0))
		_curva_particula.add_point(Vector2(1.0, 0.0))

	var particulas := CPUParticles3D.new()
	particulas.name = "Particulas"
	particulas.emitting = false
	particulas.one_shot = true
	particulas.amount = 12
	particulas.lifetime = 0.7
	particulas.explosiveness = 0.95
	particulas.mesh = _malha_particula
	particulas.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particulas.emission_sphere_radius = 0.14
	particulas.direction = Vector3.UP
	particulas.spread = 60.0
	particulas.initial_velocity_min = 1.1
	particulas.initial_velocity_max = 2.3
	particulas.gravity = Vector3(0.0, -5.5, 0.0)
	particulas.scale_amount_min = 0.6
	particulas.scale_amount_max = 1.3
	particulas.scale_amount_curve = _curva_particula
	particulas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return particulas


## Lê um GLB importado e devolve a malha, a textura e a transformação que
## normaliza o modelo: altura 1.0, caule na origem, base em y = 0.
## Os modelos do Tripo chegam com a origem no centro, por isso o ajuste.
static func _carregar_modelo(caminho: String) -> Dictionary:
	if _cache_modelos.has(caminho):
		return _cache_modelos[caminho]

	var dados := {"malha": null, "textura": null, "transformacao": Transform3D.IDENTITY, "largura": 1.0, "cor": Color(0.45, 0.6, 0.3)}
	_cache_modelos[caminho] = dados

	var cena := load(caminho) as PackedScene
	if cena == null:
		push_error("CropPlant: não consegui carregar o modelo %s" % caminho)
		return dados

	var raiz := cena.instantiate()
	var no_malha := _achar_malha(raiz)
	if no_malha == null or no_malha.mesh == null:
		push_error("CropPlant: o modelo %s não tem malha" % caminho)
		raiz.free()
		return dados

	var malha := no_malha.mesh
	# Gravada na importação (tools/modelos/malhas_de_longe.gd).
	dados["cor"] = no_malha.get_meta("cor_de_longe", dados["cor"])
	var para_raiz := _transformacao_ate(no_malha, raiz)

	var pontos := PackedVector3Array()
	for superficie in malha.get_surface_count():
		var arrays := malha.surface_get_arrays(superficie)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for vertice in vertices:
			pontos.append(para_raiz * vertice)

	if pontos.is_empty():
		push_error("CropPlant: o modelo %s não tem vértices" % caminho)
		raiz.free()
		return dados

	var minimo_y := pontos[0].y
	var maximo_y := pontos[0].y
	for ponto in pontos:
		minimo_y = minf(minimo_y, ponto.y)
		maximo_y = maxf(maximo_y, ponto.y)
	var altura := maxf(maximo_y - minimo_y, 0.0001)

	# O caule é o que existe na faixa mais baixa do modelo.
	var limite := minimo_y + altura * FRACAO_DA_BASE
	var soma := Vector2.ZERO
	var quantidade := 0
	for ponto in pontos:
		if ponto.y <= limite:
			soma += Vector2(ponto.x, ponto.z)
			quantidade += 1
	var centro := soma / float(maxi(quantidade, 1))

	var escala := 1.0 / altura
	# Maior distância do caule até a borda, dos dois lados: alface e abóbora
	# são bem mais largas que altas, e a foto da loja precisa caber.
	var raio := 0.0
	for ponto in pontos:
		raio = maxf(raio, Vector2(ponto.x - centro.x, ponto.z - centro.y).length())
	var ajuste := Transform3D(
		Basis.from_scale(Vector3(escala, escala, escala)),
		Vector3(-centro.x, -minimo_y, -centro.y) * escala
	)

	var textura: Texture2D = null
	var material := no_malha.get_active_material(0)
	if material is BaseMaterial3D:
		textura = (material as BaseMaterial3D).albedo_texture

	dados["malha"] = malha
	dados["textura"] = textura
	dados["transformacao"] = ajuste * para_raiz
	dados["largura"] = raio * 2.0 * escala
	raiz.free()
	return dados


## Largura do modelo (diâmetro em volta do caule) para cada 1 de altura.
static func largura_por_altura(caminho: String) -> float:
	return float(_carregar_modelo(caminho).get("largura", 1.0))


static func _achar_malha(no: Node) -> MeshInstance3D:
	if no is MeshInstance3D:
		return no as MeshInstance3D
	for filho in no.get_children():
		var achado := _achar_malha(filho)
		if achado != null:
			return achado
	return null


static func _transformacao_ate(no: Node3D, raiz: Node) -> Transform3D:
	var resultado := Transform3D.IDENTITY
	var atual: Node = no
	while atual != null:
		if atual is Node3D:
			resultado = (atual as Node3D).transform * resultado
		if atual == raiz:
			break
		atual = atual.get_parent()
	return resultado
