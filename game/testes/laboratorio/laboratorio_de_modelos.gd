extends Node3D
## Laboratório de modelos 3D.
##
## Abre qualquer GLB de assets/models sozinho, com câmera livre (girar por
## cima, por baixo e em volta, arrastar e aproximar até encostar), e mostra o
## que dá para melhorar na malha: arame com os buracos em vermelho, faces de
## trás em rosa, normais, máscara de vento, UV em xadrez, caixa e pivô, e a
## escala do jogo ao lado de uma casa de 2 m e do fazendeiro.
##
## Abrir: no editor, abrir game/testes/laboratorio/laboratorio_de_modelos.tscn
## e apertar F6; ou `godot --path . res://game/testes/laboratorio/laboratorio_de_modelos.tscn`.
## Não faz parte do jogo: o jogador nunca chega aqui.

const PASTA := "res://assets/models/"
const PASTA_SAIDA := "user://laboratorio"

## Rótulo de cada modo de cor. 0 e 1 usam material próprio; os outros usam
## `lab_diagnostico.gdshader` com o número em `MODO_DO_SHADER`.
const MODOS := [
	"Original (material do GLB)",
	"Como no jogo (toon)",
	"Argila (só a forma)",
	"Normais em cor",
	"Máscara de vento (COLOR_0)",
	"UV em xadrez",
	"Só a textura (sem luz)",
]
const MODO_DO_SHADER := {2: 0, 3: 1, 4: 2, 5: 3, 6: 4}

const ESCALAS := [
	"Tamanho do jogo (base no chão)",
	"Altura 1 m (base no chão)",
	"Cru do arquivo (origem do GLB)",
]

## Vistas prontas: rótulo, giro (graus, 0 = de frente) e inclinação (graus).
const VISTAS := [
	["1 Frente", 0.0, 8.0],
	["2 Direita", 90.0, 8.0],
	["3 Costas", 180.0, 8.0],
	["4 Esquerda", -90.0, 8.0],
	["5 Cima", 0.0, 89.0],
	["6 Baixo", 0.0, -89.0],
	["7 Jogo", 45.0, 50.0],
]

const COR_ARESTA := Color(0.08, 0.1, 0.12)
const COR_ARESTA_ESCURO := Color(0.8, 0.85, 0.9)
const COR_BORDA := Color(1.0, 0.1, 0.1)
const COR_ESTRANHA := Color(1.0, 0.85, 0.0)
const COR_BEIRADA := Color(0.2, 0.9, 0.7)
const COR_ENCOSTO := Color(0.78, 0.62, 1.0)
const COR_NORMAL := Color(0.2, 0.55, 1.0)
const COR_CAIXA := Color(1.0, 0.55, 0.1)
const LARGURA_DO_PAINEL := 310.0
const LARGURA_DA_FICHA := 330.0

const SHADER_DIAGNOSTICO: Shader = preload("res://game/testes/laboratorio/lab_diagnostico.gdshader")
const SHADER_LINHAS: Shader = preload("res://game/testes/laboratorio/lab_linhas.gdshader")
const SHADER_LINHAS_ATRAVES: Shader = preload("res://game/testes/laboratorio/lab_linhas_atraves.gdshader")
const SHADER_PLANTA: Shader = preload("res://shaders/planta_toon.gdshader")

# Dados
var _caminhos: Array[String] = []
var _analises := {}  # caminho -> Dictionary de AnaliseDeMalha.modelo
var _culturas := {}  # caminho -> [altura, descrição]
var _construcoes := {}  # caminho -> [altura, descrição]
var _caminho := ""

# Cena
var _suporte: Node3D
var _instancia: Node3D
var _malhas: Array[MeshInstance3D] = []
var _escala_relativa: Array[float] = []
var _caixa_crua := AABB()
var _arames: Array[MeshInstance3D] = []
var _normais: Array[MeshInstance3D] = []
var _linhas_mundo: MeshInstance3D
var _rotulo_caixa: Label3D
var _referencia: Node3D
var _grade: MeshInstance3D
var _chao: MeshInstance3D
var _sol: DirectionalLight3D
var _ambiente: Environment
var _camera: Camera3D
var _material_linhas: ShaderMaterial
var _material_linhas_atraves: ShaderMaterial
var _tocador: AnimationPlayer

# Câmera
var _giro := deg_to_rad(30.0)
var _inclinacao := deg_to_rad(20.0)
var _distancia := 3.0
var _alvo := Vector3(0.0, 0.5, 0.0)
var _raio := 1.0
var _arrastando := 0  # 0 nada, 1 girar, 2 arrastar a vista

# Opções
var _modo := 1
var _escala := 0
var _ver_arame := false
var _arame_atraves := false
var _ver_normais := false
var _ver_costas := false
var _ver_caixa := true
var _ver_grade := true
var _ver_referencia := false
var _fundo_escuro := false

# Interface
var _filtro: LineEdit
var _arvore: Tree
var _botao_modo: OptionButton
var _botao_escala: OptionButton
var _botao_animacao: OptionButton
var _checks := {}
var _info: RichTextLabel
var _rodape: Label
var _aviso: Label
var _painel: Control
var _ficha: Control


func _ready() -> void:
	_ler_dados_do_jogo()
	_caminhos = _listar_glbs(PASTA)
	_montar_mundo()
	_montar_interface()
	_preencher_arvore()
	var inicial := _argumento("--modelo=")
	if inicial == "" and not _caminhos.is_empty():
		inicial = "res://assets/models/milho/milho_maduro.glb" if _caminhos.has("res://assets/models/milho/milho_maduro.glb") else _caminhos[0]
	if inicial != "":
		abrir(inicial)


func _argumento(prefixo: String) -> String:
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with(prefixo):
			return argumento.trim_prefix(prefixo)
	return ""


# --- Dados do jogo (para a escala do jogo) ---

func _ler_dados_do_jogo() -> void:
	var culturas = JSON.parse_string(FileAccess.get_file_as_string("res://data/culturas.json"))
	if culturas is Dictionary:
		for id in culturas:
			for fase in (culturas[id] as Dictionary).get("fases", []):
				var modelo := String(fase.get("modelo", ""))
				if modelo != "":
					var altura := maxf(float(fase.get("altura_inicial", 1.0)), float(fase.get("altura_final", 1.0)))
					_culturas[modelo] = [altura, "culturas.json: %s, fase %s" % [id, fase.get("id", "?")]]
	var construcoes = JSON.parse_string(FileAccess.get_file_as_string("res://data/construcoes.json"))
	if construcoes is Dictionary:
		for grupo in construcoes:
			if not construcoes[grupo] is Dictionary:
				continue
			for id in construcoes[grupo]:
				var item = construcoes[grupo][id]
				if item is Dictionary and item.has("modelo"):
					_construcoes[String(item["modelo"])] = [float(item.get("altura", 1.0)), "construcoes.json: %s" % id]


## Altura que o jogo dá ao modelo e de onde ela vem. Altura < 0: o jogo não
## tem uma altura fixa para ele.
func _altura_no_jogo(caminho: String, tamanho_cru: Vector3) -> Array:
	if _culturas.has(caminho):
		return _culturas[caminho]
	if _construcoes.has(caminho):
		return _construcoes[caminho]
	var nome := caminho.get_file().get_basename()
	if caminho.contains("/personagem/"):
		return [Farmer.ALTURA * tamanho_cru.y, "farmer.gd: escala %.1f no arquivo" % Farmer.ALTURA]
	if caminho.contains("/celeiro/"):
		var lado := 4.0 * Celeiro.OCUPACAO
		var pegada := maxf(tamanho_cru.x, tamanho_cru.z) / maxf(tamanho_cru.y, 0.0001)
		return [lado / maxf(pegada, 0.0001), "celeiro.gd: cabe em 2 x 2 casas"]
	if caminho.contains("/cenario/") and Cenario.PECAS.has(nome):
		var faixa: Array = Cenario.PECAS[nome]["altura"]
		return [(float(faixa[0]) + float(faixa[1])) * 0.5, "cenario.gd: sorteia de %.2f a %.2f m" % [faixa[0], faixa[1]]]
	return [-1.0, "sem altura fixa no jogo"]


func _meta_de_triangulos(caminho: String) -> int:
	if _culturas.has(caminho):
		return AnaliseDeMalha.META_CULTURA
	if caminho.contains("/personagem/"):
		return 0
	return AnaliseDeMalha.META_OBJETO


func _listar_glbs(pasta: String) -> Array[String]:
	var lista: Array[String] = []
	var dir := DirAccess.open(pasta)
	if dir == null:
		return lista
	for sub in dir.get_directories():
		lista.append_array(_listar_glbs(pasta.path_join(sub)))
	for arquivo in dir.get_files():
		# No jogo exportado o GLB vira .glb.import/.remap: o nome é o mesmo.
		var nome := arquivo.trim_suffix(".remap").trim_suffix(".import")
		if nome.ends_with(".glb") and not lista.has(pasta.path_join(nome)):
			lista.append(pasta.path_join(nome))
	lista.sort()
	return lista


# --- Mundo ---

func _montar_mundo() -> void:
	var mundo := WorldEnvironment.new()
	_ambiente = Environment.new()
	_ambiente.background_mode = Environment.BG_COLOR
	_ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_ambiente.ambient_light_color = Color(0.85, 0.85, 0.88)
	_ambiente.ambient_light_energy = 0.75
	mundo.environment = _ambiente
	add_child(mundo)

	_sol = DirectionalLight3D.new()
	_sol.rotation_degrees = Vector3(-50.0, 35.0, 0.0)
	_sol.light_color = Color(1.0, 0.96, 0.88)
	_sol.shadow_enabled = true
	add_child(_sol)
	# Luz fraca de trás, para o lado na sombra não virar um borrão.
	var contra := DirectionalLight3D.new()
	contra.rotation_degrees = Vector3(-25.0, 215.0, 0.0)
	contra.light_energy = 0.35
	add_child(contra)

	_chao = MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(24.0, 24.0)
	_chao.mesh = plano
	_chao.material_override = StandardMaterial3D.new()
	add_child(_chao)

	_material_linhas = ShaderMaterial.new()
	_material_linhas.shader = SHADER_LINHAS
	_material_linhas_atraves = ShaderMaterial.new()
	_material_linhas_atraves.shader = SHADER_LINHAS_ATRAVES

	_grade = MeshInstance3D.new()
	_grade.material_override = _material_linhas
	add_child(_grade)

	_suporte = Node3D.new()
	add_child(_suporte)

	_linhas_mundo = MeshInstance3D.new()
	_linhas_mundo.material_override = _material_linhas_atraves
	add_child(_linhas_mundo)

	_rotulo_caixa = Label3D.new()
	_rotulo_caixa.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_rotulo_caixa.no_depth_test = true
	_rotulo_caixa.fixed_size = true
	_rotulo_caixa.pixel_size = 0.0008
	_rotulo_caixa.font_size = 24
	_rotulo_caixa.outline_size = 8
	_rotulo_caixa.modulate = COR_CAIXA
	add_child(_rotulo_caixa)

	_referencia = (Farmer.MODELO as PackedScene).instantiate() as Node3D
	_referencia.scale = Vector3.ONE * Farmer.ALTURA
	_referencia.visible = false
	add_child(_referencia)

	_camera = Camera3D.new()
	_camera.fov = 35.0
	_camera.far = 500.0
	add_child(_camera)
	_aplicar_fundo()


## Linhas a cada 0,5 m (a grade fina do jogo), mais fortes a cada 2 m (uma
## casa), e a casa do centro em laranja. Vermelho é x, azul é z.
func _desenhar_grade() -> void:
	var pontos := PackedVector3Array()
	var cores := PackedColorArray()
	var fraca := Color(0.55, 0.62, 0.5) if not _fundo_escuro else Color(0.3, 0.33, 0.36)
	var forte := Color(0.3, 0.38, 0.25) if not _fundo_escuro else Color(0.5, 0.55, 0.6)
	var meio := 12.0
	var y := 0.002
	for i in range(-24, 25):
		var p := i * 0.5
		var cor := forte if i % 4 == 0 else fraca
		var cor_x := Color(0.2, 0.35, 0.95) if i == 0 else cor
		var cor_z := Color(0.95, 0.25, 0.2) if i == 0 else cor
		_linha(pontos, cores, Vector3(p, y, -meio), Vector3(p, y, meio), cor_x)
		_linha(pontos, cores, Vector3(-meio, y, p), Vector3(meio, y, p), cor_z)
	var casa := [Vector3(-1, 0.004, -1), Vector3(1, 0.004, -1), Vector3(1, 0.004, 1), Vector3(-1, 0.004, 1)]
	for i in 4:
		_linha(pontos, cores, casa[i], casa[(i + 1) % 4], COR_CAIXA)
	_grade.mesh = _malha_de_linhas(pontos, cores)


func _linha(pontos: PackedVector3Array, cores: PackedColorArray, a: Vector3, b: Vector3, cor: Color) -> void:
	pontos.append(a)
	pontos.append(b)
	cores.append(cor)
	cores.append(cor)


func _malha_de_linhas(pontos: PackedVector3Array, cores: PackedColorArray) -> ArrayMesh:
	var malha := ArrayMesh.new()
	if pontos.is_empty():
		return malha
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pontos
	arrays[Mesh.ARRAY_COLOR] = cores
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	return malha


# --- Abrir um modelo ---

func abrir(caminho: String, recarregar: bool = false) -> void:
	if _instancia != null:
		_instancia.free()
	_instancia = null
	_malhas.clear()
	_escala_relativa.clear()
	_arames.clear()
	_normais.clear()
	_tocador = null
	_caminho = caminho
	_suporte.transform = Transform3D.IDENTITY

	var modo_cache := ResourceLoader.CACHE_MODE_REPLACE_DEEP if recarregar else ResourceLoader.CACHE_MODE_REUSE
	var cena := ResourceLoader.load(caminho, "PackedScene", modo_cache) as PackedScene
	if cena == null:
		_aviso.text = "Não consegui abrir %s" % caminho
		return
	_aviso.text = ""
	_instancia = cena.instantiate() as Node3D
	_suporte.add_child(_instancia)
	_malhas = AnaliseDeMalha.nos_de_malha(_instancia)
	for no in _malhas:
		_escala_relativa.append((_suporte.global_transform.affine_inverse() * no.global_transform).basis.get_scale().x)
	_caixa_crua = _caixa_de(_instancia)

	if recarregar or not _analises.has(caminho):
		_analises[caminho] = AnaliseDeMalha.modelo(_instancia)
	_preparar_animacoes()
	_aplicar_escala()
	_aplicar_modo()
	_aplicar_sobreposicoes()
	_enquadrar()
	_atualizar_info()
	_marcar_na_arvore(caminho)


## Caixa de todas as malhas, no espaço do suporte.
func _caixa_de(raiz: Node3D) -> AABB:
	var inverso := _suporte.global_transform.affine_inverse()
	var caixa := AABB()
	var primeira := true
	for no in AnaliseDeMalha.nos_de_malha(raiz):
		var b: AABB = (inverso * no.global_transform) * no.get_aabb()
		caixa = b if primeira else caixa.merge(b)
		primeira = false
	return caixa


func _aplicar_escala() -> void:
	var tamanho := _caixa_crua.size
	var centro := _caixa_crua.get_center()
	var base := _caixa_crua.position.y
	var fator := 1.0
	var recentrar := true
	match _escala:
		0:
			var altura: float = _altura_no_jogo(_caminho, tamanho)[0]
			if _caminho.contains("/personagem/"):
				fator = Farmer.ALTURA
				recentrar = false
			elif altura > 0.0:
				fator = altura / maxf(tamanho.y, 0.0001)
			else:
				fator = 1.0 / maxf(tamanho.y, 0.0001)
		1:
			fator = 1.0 / maxf(tamanho.y, 0.0001)
		2:
			recentrar = false
	var deslocamento := Vector3.ZERO
	if recentrar:
		deslocamento = Vector3(-centro.x, -base, -centro.z) * fator
	_suporte.transform = Transform3D(Basis.from_scale(Vector3.ONE * fator), deslocamento)
	_posicionar_referencia()
	_desenhar_caixa_e_pivo()


func _caixa_no_mundo() -> AABB:
	return _suporte.transform * _caixa_crua


func _posicionar_referencia() -> void:
	var caixa := _caixa_no_mundo()
	# A base do fazendeiro no arquivo não fica em y = 0: mede e levanta.
	var pes := 0.0
	var primeira := true
	for no in AnaliseDeMalha.nos_de_malha(_referencia):
		var b: AABB = (_referencia.global_transform.affine_inverse() * no.global_transform) * no.get_aabb()
		pes = b.position.y if primeira else minf(pes, b.position.y)
		primeira = false
	_referencia.position = Vector3(caixa.end.x + 0.6, -pes * Farmer.ALTURA, caixa.get_center().z)
	_referencia.visible = _ver_referencia


# --- Modos de cor ---

func _aplicar_modo() -> void:
	for i in _malhas.size():
		var no := _malhas[i]
		var textura := _textura_de(no)
		var usar_diagnostico := MODO_DO_SHADER.has(_modo) or _ver_costas
		if not usar_diagnostico and _modo == 0:
			no.material_override = null
		elif not usar_diagnostico and _modo == 1:
			no.material_override = _material_do_jogo(no, textura)
		else:
			var material := ShaderMaterial.new()
			material.shader = SHADER_DIAGNOSTICO
			# Original/jogo com faces de trás: textura com luz.
			material.set_shader_parameter("modo", MODO_DO_SHADER.get(_modo, 5))
			material.set_shader_parameter("textura", textura)
			material.set_shader_parameter("marcar_costas", _ver_costas)
			no.material_override = material


func _textura_de(no: MeshInstance3D) -> Texture2D:
	for s in no.mesh.get_surface_count():
		var material := no.mesh.surface_get_material(s)
		if material is BaseMaterial3D and (material as BaseMaterial3D).albedo_texture != null:
			return (material as BaseMaterial3D).albedo_texture
	return null


func _material_do_jogo(no: MeshInstance3D, textura: Texture2D) -> Material:
	if _culturas.has(_caminho):
		var material := ShaderMaterial.new()
		material.shader = SHADER_PLANTA
		material.set_shader_parameter("textura_albedo", textura)
		material.set_shader_parameter("base_mundo", no.global_position)
		return material
	return ModeloGlb.material(textura)


# --- Arame, normais, caixa e pivô ---

func _aplicar_sobreposicoes() -> void:
	if _ver_arame and _arames.is_empty():
		_criar_arames()
	for arame in _arames:
		arame.visible = _ver_arame
		arame.material_override = _material_linhas_atraves if _arame_atraves else _material_linhas
	if _ver_normais and _normais.is_empty():
		_criar_normais()
	for linhas in _normais:
		linhas.visible = _ver_normais
	_linhas_mundo.visible = _ver_caixa
	_rotulo_caixa.visible = _ver_caixa
	_grade.visible = _ver_grade
	_referencia.visible = _ver_referencia


func _criar_arames() -> void:
	var comum := COR_ARESTA_ESCURO if _fundo_escuro else COR_ARESTA
	for no in _malhas:
		var pontos := PackedVector3Array()
		var cores := PackedColorArray()
		for s in no.mesh.get_surface_count():
			var dados := AnaliseDeMalha.superficie(no.mesh, s, true)
			var posicoes: PackedVector3Array = dados["posicoes"]
			for grupo in [["linhas_normais", comum], ["linhas_beirada", COR_BEIRADA], ["linhas_encosto", COR_ENCOSTO],
					["linhas_estranhas", COR_ESTRANHA], ["linhas_borda", COR_BORDA]]:
				var indices: PackedInt32Array = dados[grupo[0]]
				for k in range(0, indices.size(), 2):
					_linha(pontos, cores, posicoes[indices[k]], posicoes[indices[k + 1]], grupo[1])
		var arame := MeshInstance3D.new()
		arame.name = "LabArame"
		arame.mesh = _malha_de_linhas(pontos, cores)
		arame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		no.add_child(arame)
		_arames.append(arame)


func _criar_normais() -> void:
	# 4% do tamanho do modelo, na unidade de cada malha.
	var comprimento := _caixa_crua.size.length() * 0.04
	for i in _malhas.size():
		var no := _malhas[i]
		var local := comprimento / maxf(_escala_relativa[i], 0.000001)
		var pontos := PackedVector3Array()
		var cores := PackedColorArray()
		for s in no.mesh.get_surface_count():
			var arrays := no.mesh.surface_get_arrays(s)
			var posicoes: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normais = arrays[Mesh.ARRAY_NORMAL]
			if normais == null:
				continue
			for v in posicoes.size():
				_linha(pontos, cores, posicoes[v], posicoes[v] + (normais as PackedVector3Array)[v] * local, COR_NORMAL)
		var linhas := MeshInstance3D.new()
		linhas.name = "LabNormais"
		linhas.mesh = _malha_de_linhas(pontos, cores)
		linhas.material_override = _material_linhas
		linhas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		no.add_child(linhas)
		_normais.append(linhas)


## Caixa em laranja com as medidas, e o pivô (a origem do arquivo) com os
## três eixos: vermelho x, verde y, azul z.
func _desenhar_caixa_e_pivo() -> void:
	var caixa := _caixa_no_mundo()
	var pontos := PackedVector3Array()
	var cores := PackedColorArray()
	var a := caixa.position
	var b := caixa.end
	var cantos := [
		Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z),
		Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z),
	]
	for par in [[0, 1], [1, 2], [2, 3], [3, 0], [4, 5], [5, 6], [6, 7], [7, 4], [0, 4], [1, 5], [2, 6], [3, 7]]:
		_linha(pontos, cores, cantos[par[0]], cantos[par[1]], COR_CAIXA)
	var origem := _suporte.transform.origin
	var eixo := maxf(caixa.size.length() * 0.18, 0.05)
	_linha(pontos, cores, origem, origem + Vector3.RIGHT * eixo, Color(1.0, 0.2, 0.2))
	_linha(pontos, cores, origem, origem + Vector3.UP * eixo, Color(0.2, 0.9, 0.2))
	_linha(pontos, cores, origem, origem + Vector3.BACK * eixo, Color(0.25, 0.45, 1.0))
	_linhas_mundo.mesh = _malha_de_linhas(pontos, cores)
	_rotulo_caixa.position = Vector3(caixa.get_center().x, caixa.end.y, caixa.get_center().z) + Vector3.UP * 0.02
	_rotulo_caixa.text = "%s x %s x %s m" % [_metros(caixa.size.x), _metros(caixa.size.y), _metros(caixa.size.z)]


func _metros(valor: float) -> String:
	return ("%.3f" % valor if valor < 0.1 else "%.2f" % valor).replace(".", ",")


# --- Animações (fazendeiro) ---

func _preparar_animacoes() -> void:
	_botao_animacao.clear()
	_botao_animacao.add_item("(pose de repouso)")
	var tocadores := _instancia.find_children("*", "AnimationPlayer", true, false)
	if not tocadores.is_empty():
		_tocador = tocadores[0] as AnimationPlayer
		for nome in _tocador.get_animation_list():
			if nome != "RESET":
				_botao_animacao.add_item(nome)
	_botao_animacao.get_parent().visible = _botao_animacao.item_count > 1


func _tocar_animacao(indice: int) -> void:
	if _tocador == null:
		return
	if indice <= 0:
		_tocador.stop()
		if _tocador.has_animation("RESET"):
			_tocador.play("RESET")
			_tocador.seek(0.0, true)
			_tocador.stop()
		return
	var nome := _botao_animacao.get_item_text(indice)
	_tocador.get_animation(nome).loop_mode = Animation.LOOP_LINEAR
	_tocador.play(nome)


# --- Interface ---

func _montar_interface() -> void:
	var camada := CanvasLayer.new()
	add_child(camada)

	var painel := PanelContainer.new()
	painel.anchor_bottom = 1.0
	painel.offset_left = 10
	painel.offset_top = 10
	painel.offset_bottom = -10
	painel.offset_right = 10 + LARGURA_DO_PAINEL
	painel.add_theme_stylebox_override("panel", _fundo_de_painel())
	camada.add_child(painel)
	_painel = painel
	var rolagem := ScrollContainer.new()
	rolagem.custom_minimum_size = Vector2(LARGURA_DO_PAINEL - 16, 0)
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	painel.add_child(rolagem)
	var coluna := VBoxContainer.new()
	coluna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coluna.add_theme_constant_override("separation", 5)
	rolagem.add_child(coluna)

	var titulo := Label.new()
	titulo.text = "Laboratório de modelos 3D"
	titulo.add_theme_font_size_override("font_size", 20)
	coluna.add_child(titulo)

	_filtro = LineEdit.new()
	_filtro.placeholder_text = "Filtrar (ex.: milho, celeiro)"
	_filtro.clear_button_enabled = true
	_filtro.text_changed.connect(func(_t: String) -> void: _preencher_arvore())
	coluna.add_child(_filtro)

	_arvore = Tree.new()
	_arvore.custom_minimum_size = Vector2(0, 300)
	_arvore.hide_root = true
	_arvore.item_selected.connect(func() -> void:
		var item := _arvore.get_selected()
		if item != null and item.get_metadata(0) != null and String(item.get_metadata(0)) != _caminho:
			abrir(String(item.get_metadata(0))))
	coluna.add_child(_arvore)

	var analisar := Button.new()
	analisar.text = "Analisar todos e salvar relatório"
	analisar.focus_mode = Control.FOCUS_NONE
	analisar.pressed.connect(func() -> void: analisar_todos())
	coluna.add_child(analisar)

	coluna.add_child(HSeparator.new())
	_botao_modo = _criar_opcao(coluna, "Cor:", MODOS, _modo, func(i: int) -> void:
		_modo = i
		_aplicar_modo())
	_botao_escala = _criar_opcao(coluna, "Escala:", ESCALAS, _escala, func(i: int) -> void:
		_escala = i
		_aplicar_escala()
		_enquadrar()
		_atualizar_info())
	_botao_animacao = _criar_opcao(coluna, "Animação:", ["(pose de repouso)"], 0, func(i: int) -> void: _tocar_animacao(i))

	coluna.add_child(HSeparator.new())
	_criar_check(coluna, "arame", "Arame (X) · buraco vermelho, embolada amarela, beirada verde, encosto lilás", _ver_arame)
	_criar_check(coluna, "atraves", "Arame por cima de tudo (V)", _arame_atraves)
	_criar_check(coluna, "costas", "Faces de trás em rosa (B)", _ver_costas)
	_criar_check(coluna, "normais", "Normais (N)", _ver_normais)
	_criar_check(coluna, "caixa", "Caixa, medidas e pivô (C)", _ver_caixa)
	_criar_check(coluna, "grade", "Grade 0,5 m e casa de 2 m (G)", _ver_grade)
	_criar_check(coluna, "referencia", "Fazendeiro ao lado (H)", _ver_referencia)
	_criar_check(coluna, "orto", "Câmera sem perspectiva (P)", false)
	_criar_check(coluna, "escuro", "Fundo escuro (K)", _fundo_escuro)
	_criar_check(coluna, "sombra", "Sombras", true)

	var linha_luz := HBoxContainer.new()
	coluna.add_child(linha_luz)
	var rotulo_luz := Label.new()
	rotulo_luz.text = "Luz:"
	linha_luz.add_child(rotulo_luz)
	var luz := HSlider.new()
	luz.min_value = -180.0
	luz.max_value = 180.0
	luz.value = 35.0
	luz.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	luz.focus_mode = Control.FOCUS_NONE
	luz.value_changed.connect(func(v: float) -> void: _sol.rotation_degrees.y = v)
	linha_luz.add_child(luz)

	coluna.add_child(HSeparator.new())
	var vistas := GridContainer.new()
	vistas.columns = 4
	coluna.add_child(vistas)
	for i in VISTAS.size():
		var indice := i + 1
		_criar_botao(vistas, String(VISTAS[i][0]), func() -> void: _aplicar_vista(indice))
	_criar_botao(vistas, "F Enquadrar", func() -> void: _enquadrar())

	var acoes := HBoxContainer.new()
	coluna.add_child(acoes)
	_criar_botao(acoes, "Recarregar (R)", func() -> void: abrir(_caminho, true))
	_criar_botao(acoes, "Foto (F12)", func() -> void: salvar_foto())
	_criar_botao(acoes, "Abrir pasta", func() -> void:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PASTA_SAIDA))
		OS.shell_open(ProjectSettings.globalize_path(PASTA_SAIDA)))

	_aviso = Label.new()
	_aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_aviso.add_theme_color_override("font_color", Color(0.75, 0.2, 0.1))
	coluna.add_child(_aviso)

	# Ficha do modelo, no canto de cima à direita.
	var ficha := PanelContainer.new()
	ficha.anchor_left = 1.0
	ficha.anchor_right = 1.0
	ficha.offset_left = -10 - LARGURA_DA_FICHA
	ficha.offset_right = -10
	ficha.offset_top = 10
	ficha.add_theme_stylebox_override("panel", _fundo_de_painel())
	ficha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camada.add_child(ficha)
	_ficha = ficha
	_info = RichTextLabel.new()
	_info.bbcode_enabled = true
	_info.fit_content = true
	_info.scroll_active = false
	_info.custom_minimum_size = Vector2(LARGURA_DA_FICHA - 16, 0)
	_info.add_theme_font_size_override("normal_font_size", 14)
	_info.add_theme_font_size_override("bold_font_size", 15)
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ficha.add_child(_info)

	var fundo_rodape := PanelContainer.new()
	fundo_rodape.anchor_top = 1.0
	fundo_rodape.anchor_bottom = 1.0
	fundo_rodape.anchor_right = 1.0
	fundo_rodape.offset_left = LARGURA_DO_PAINEL + 20
	fundo_rodape.offset_right = -10
	fundo_rodape.grow_vertical = Control.GROW_DIRECTION_BEGIN
	fundo_rodape.offset_bottom = -10
	fundo_rodape.add_theme_stylebox_override("panel", _fundo_de_painel())
	fundo_rodape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camada.add_child(fundo_rodape)
	_rodape = Label.new()
	_rodape.text = "Botão esquerdo gira · direito, do meio ou Shift arrasta · roda aproxima · WASD anda, Q/E desce e sobe · 1 a 7 vistas · F enquadra · M troca a cor · ↑ ↓ na lista troca o modelo"
	_rodape.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rodape.add_theme_font_size_override("font_size", 13)
	fundo_rodape.add_child(_rodape)


func _fundo_de_painel() -> StyleBoxFlat:
	var caixa := StyleBoxFlat.new()
	caixa.bg_color = Color(0.1, 0.12, 0.13, 0.82)
	caixa.set_corner_radius_all(8)
	caixa.set_content_margin_all(8)
	return caixa


func _criar_opcao(pai: Control, texto: String, itens: Array, inicial: int, ao_mudar: Callable) -> OptionButton:
	var linha := HBoxContainer.new()
	pai.add_child(linha)
	var rotulo := Label.new()
	rotulo.text = texto
	rotulo.custom_minimum_size = Vector2(78, 0)
	linha.add_child(rotulo)
	var botao := OptionButton.new()
	botao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	botao.focus_mode = Control.FOCUS_NONE
	botao.fit_to_longest_item = false
	botao.clip_text = true
	botao.custom_minimum_size = Vector2(80, 0)
	for item in itens:
		botao.add_item(String(item))
	botao.select(inicial)
	botao.item_selected.connect(ao_mudar)
	linha.add_child(botao)
	return botao


func _criar_check(pai: Control, chave: String, texto: String, ligado: bool) -> void:
	var check := CheckBox.new()
	check.text = texto
	check.button_pressed = ligado
	check.focus_mode = Control.FOCUS_NONE
	check.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	check.custom_minimum_size = Vector2(60, 0)
	check.toggled.connect(func(valor: bool) -> void: _mudar_opcao(chave, valor))
	pai.add_child(check)
	_checks[chave] = check


func _criar_botao(pai: Control, texto: String, ao_apertar: Callable) -> void:
	var botao := Button.new()
	botao.text = texto
	botao.focus_mode = Control.FOCUS_NONE
	botao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	botao.clip_text = true
	botao.custom_minimum_size = Vector2(40, 0)
	botao.pressed.connect(ao_apertar)
	pai.add_child(botao)


## Liga ou desliga uma opção pelo atalho (inverte a caixa de marcar).
func alternar(chave: String) -> void:
	var check: CheckBox = _checks[chave]
	check.button_pressed = not check.button_pressed


func _mudar_opcao(chave: String, valor: bool) -> void:
	match chave:
		"arame":
			_ver_arame = valor
		"atraves":
			_arame_atraves = valor
			if valor and not _ver_arame:
				_checks["arame"].button_pressed = true
		"costas":
			_ver_costas = valor
			_aplicar_modo()
		"normais":
			_ver_normais = valor
		"caixa":
			_ver_caixa = valor
		"grade":
			_ver_grade = valor
		"referencia":
			_ver_referencia = valor
			if valor:
				_enquadrar()
		"orto":
			_camera.projection = Camera3D.PROJECTION_ORTHOGONAL if valor else Camera3D.PROJECTION_PERSPECTIVE
		"escuro":
			_fundo_escuro = valor
			_aplicar_fundo()
			# O arame muda de cor com o fundo.
			for arame in _arames:
				arame.queue_free()
			_arames.clear()
		"sombra":
			_sol.shadow_enabled = valor
	_aplicar_sobreposicoes()


func mudar_modo(indice: int) -> void:
	_botao_modo.select(indice)
	_modo = indice
	_aplicar_modo()


func mudar_escala(indice: int) -> void:
	_botao_escala.select(indice)
	_escala = indice
	_aplicar_escala()
	_enquadrar()
	_atualizar_info()


func _aplicar_fundo() -> void:
	_ambiente.background_color = Color(0.13, 0.14, 0.16) if _fundo_escuro else Color(0.84, 0.88, 0.82)
	(_chao.material_override as StandardMaterial3D).albedo_color = Color(0.2, 0.21, 0.23) if _fundo_escuro else Color(0.76, 0.84, 0.6)
	_desenhar_grade()


func _preencher_arvore() -> void:
	_arvore.clear()
	var raiz := _arvore.create_item()
	var pastas := {}
	var filtro := _filtro.text.strip_edges().to_lower()
	for caminho in _caminhos:
		var relativo := caminho.trim_prefix(PASTA)
		if filtro != "" and not relativo.to_lower().contains(filtro):
			continue
		var pasta := relativo.get_base_dir()
		if not pastas.has(pasta):
			var grupo := _arvore.create_item(raiz)
			grupo.set_text(0, pasta)
			grupo.set_selectable(0, false)
			grupo.set_custom_color(0, Color(0.65, 0.7, 0.6))
			pastas[pasta] = grupo
		var item := _arvore.create_item(pastas[pasta])
		item.set_metadata(0, caminho)
		_rotular_item(item, caminho)
		if caminho == _caminho:
			item.select(0)


func _rotular_item(item: TreeItem, caminho: String) -> void:
	var texto := caminho.get_file().get_basename()
	if _analises.has(caminho):
		var dados: Dictionary = _analises[caminho]
		texto += "  ·  %s tri" % _milhar(int(dados["triangulos"]))
		var avisos := AnaliseDeMalha.avisos(dados, _meta_de_triangulos(caminho))
		if not avisos.is_empty():
			texto += "  ⚠ %d" % avisos.size()
			item.set_custom_color(0, Color(1.0, 0.55, 0.45))
		else:
			item.clear_custom_color(0)
	item.set_text(0, texto)


func _marcar_na_arvore(caminho: String) -> void:
	var grupo := _arvore.get_root().get_first_child() if _arvore.get_root() != null else null
	while grupo != null:
		for item in grupo.get_children():
			if item.get_metadata(0) == caminho:
				_rotular_item(item, caminho)
				if not item.is_selected(0):
					item.select(0)
				_arvore.scroll_to_item(item)
		grupo = grupo.get_next()


func _milhar(valor: int) -> String:
	var texto := str(valor)
	var resultado := ""
	while texto.length() > 3:
		resultado = "." + texto.right(3) + resultado
		texto = texto.left(texto.length() - 3)
	return texto + resultado


func _atualizar_info() -> void:
	if not _analises.has(_caminho):
		_info.text = ""
		return
	var d: Dictionary = _analises[_caminho]
	var meta := _meta_de_triangulos(_caminho)
	var tamanho_arquivo := 0
	var arquivo := FileAccess.open(_caminho, FileAccess.READ)
	if arquivo != null:
		tamanho_arquivo = arquivo.get_length()
	var cru := _caixa_crua.size
	var jogo: Array = _altura_no_jogo(_caminho, cru)
	var no_mundo := _caixa_no_mundo().size

	var t := "[b][font_size=19]%s[/font_size][/b]\n" % _caminho.get_file()
	t += "[color=#9aa5ad]%s[/color]\n" % _caminho.trim_prefix(PASTA).get_base_dir()
	if tamanho_arquivo > 0:
		t += "Arquivo: %s KB\n" % _milhar(tamanho_arquivo / 1024)
	var cor_tri := "#ff8a7a" if meta > 0 and int(d["triangulos"]) > meta else "#8fe39a"
	t += "Triângulos: [b][color=%s]%s[/color][/b]%s\n" % [cor_tri, _milhar(int(d["triangulos"])), (" (meta %s)" % _milhar(meta)) if meta > 0 else ""]
	t += "Vértices: %s (%s posições únicas)\n" % [_milhar(int(d["vertices"])), _milhar(int(d["vertices_unicos"]))]
	t += "Malhas: %d · superfícies: %d · pedaços: %d\n" % [d["malhas"], d["superficies"], d["pedacos"]]
	t += "Materiais: %s\n" % ", ".join(d["materiais"])
	t += "Textura: %s\n" % (", ".join(d["texturas"]) if not (d["texturas"] as Array).is_empty() else "nenhuma")
	t += "UV: %s · UV2: %s · COLOR_0 (vento): %s\n" % [_sim(d["tem_uv"]), _sim(d["tem_uv2"]), _sim(d["tem_cor"])]
	if int(d["ossos"]) > 0:
		t += "Ossos: %d · animações: %d\n" % [d["ossos"], (d["animacoes"] as Array).size()]
	t += "\n[b]Tamanho[/b]\n"
	t += "No arquivo: %s x %s x %s\n" % [_metros(cru.x), _metros(cru.y), _metros(cru.z)]
	t += "Origem do arquivo: %s da base\n" % _onde_fica_a_origem()
	if float(jogo[0]) > 0.0:
		t += "No jogo: altura %s m [color=#9aa5ad](%s)[/color]\n" % [_metros(float(jogo[0])), jogo[1]]
	else:
		t += "No jogo: [color=#9aa5ad]%s[/color]\n" % jogo[1]
	t += "Na tela: %s x %s x %s m (%s)\n" % [_metros(no_mundo.x), _metros(no_mundo.y), _metros(no_mundo.z), ESCALAS[_escala].get_slice(" (", 0)]

	var avisos := AnaliseDeMalha.avisos(d, meta)
	t += "\n[b]Problemas[/b]\n"
	if avisos.is_empty():
		t += "[color=#8fe39a]Nenhum achado.[/color]\n"
	for aviso in avisos:
		t += "[color=#ff8a7a]• %s[/color]\n" % aviso
	for observacao in AnaliseDeMalha.observacoes(d):
		t += "[color=#9aa5ad]• %s[/color]\n" % observacao
	if _modo == 4 and not d["tem_cor"]:
		t += "[color=#ffcf66]Este modelo não tem COLOR_0: a máscara de vento sai branca.[/color]\n"
	if int(d["ossos"]) > 0 and (_ver_arame or _ver_normais):
		t += "[color=#9aa5ad]Arame e normais mostram a pose de repouso.[/color]\n"
	_info.text = t


func _sim(valor: bool) -> String:
	return "sim" if valor else "não"


func _onde_fica_a_origem() -> String:
	var a := _caixa_crua
	if a.size.y <= 0.0:
		return "?"
	var fracao := -a.position.y / a.size.y
	if absf(fracao) < 0.02:
		return "na base"
	if absf(fracao - 0.5) < 0.02:
		return "no meio da altura, não"
	return "a %d%% da altura, não" % roundi(fracao * 100.0)


# --- Relatório e fotos ---

## Analisa todos os GLBs, marca a lista e grava um CSV em user://laboratorio.
func analisar_todos() -> String:
	var linhas := PackedStringArray(["modelo;triangulos;meta;vertices;posicoes_unicas;arestas_de_buraco;arestas_de_beirada;arestas_emboladas;arestas_de_encosto;degenerados;pedacos;farelos;uv;color_0;textura;avisos"])
	var reserva := Node3D.new()
	add_child(reserva)
	for i in _caminhos.size():
		var caminho := _caminhos[i]
		_aviso.text = "Analisando %d de %d: %s" % [i + 1, _caminhos.size(), caminho.get_file()]
		await get_tree().process_frame
		var cena := load(caminho) as PackedScene
		if cena == null:
			continue
		if not _analises.has(caminho):
			var inst := cena.instantiate()
			reserva.add_child(inst)
			_analises[caminho] = AnaliseDeMalha.modelo(inst)
			inst.free()
		var d: Dictionary = _analises[caminho]
		var meta := _meta_de_triangulos(caminho)
		linhas.append(";".join(PackedStringArray([
			caminho.trim_prefix(PASTA), str(d["triangulos"]), str(meta), str(d["vertices"]), str(d["vertices_unicos"]),
			str(d["arestas_de_buraco"]), str(d["arestas_de_beirada"]), str(d["arestas_emboladas"]),
			str(d["arestas_de_encosto"]), str(d["degenerados"]), str(d["pedacos"]),
			str(d["farelos"]), _sim(d["tem_uv"]), _sim(d["tem_cor"]), " ".join(d["texturas"]),
			" | ".join(AnaliseDeMalha.avisos(d, meta)),
		])))
	reserva.queue_free()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PASTA_SAIDA))
	var destino := PASTA_SAIDA.path_join("relatorio_malhas.csv")
	var arquivo := FileAccess.open(destino, FileAccess.WRITE)
	if arquivo != null:
		# BOM para o Excel abrir os acentos certos.
		arquivo.store_buffer(PackedByteArray([0xEF, 0xBB, 0xBF]))
		arquivo.store_string("\n".join(linhas) + "\n")
		arquivo.close()
	_preencher_arvore()
	_aviso.text = "Relatório salvo em %s" % ProjectSettings.globalize_path(destino)
	return ProjectSettings.globalize_path(destino)


func salvar_foto(destino: String = "") -> String:
	await RenderingServer.frame_post_draw
	if destino == "":
		var pasta := PASTA_SAIDA.path_join("fotos")
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(pasta))
		var hora := Time.get_datetime_string_from_system().replace(":", "-")
		destino = pasta.path_join("%s_%s.png" % [_caminho.get_file().get_basename(), hora])
	get_viewport().get_texture().get_image().save_png(destino)
	_aviso.text = "Foto salva em %s" % ProjectSettings.globalize_path(destino)
	return destino


# --- Câmera ---

func _aplicar_vista(numero: int) -> void:
	var vista: Array = VISTAS[clampi(numero - 1, 0, VISTAS.size() - 1)]
	_giro = deg_to_rad(float(vista[1]))
	_inclinacao = deg_to_rad(float(vista[2]))
	_enquadrar(false)


## Centraliza no modelo (e no fazendeiro, se estiver ao lado) e acha a
## distância em que ele cabe inteiro na tela.
func _enquadrar(manter_angulo: bool = true) -> void:
	var _ignorar := manter_angulo
	var caixa := _caixa_no_mundo()
	if _ver_referencia:
		var alto := Farmer.ALTURA * 1.05
		caixa = caixa.merge(AABB(_referencia.position + Vector3(-0.3, 0.0, -0.3), Vector3(0.6, alto, 0.6)))
	_alvo = caixa.get_center()
	_raio = maxf(caixa.size.length() * 0.5, 0.01)
	_distancia = _raio / tan(deg_to_rad(_camera.fov * 0.5)) * 1.15


func _atualizar_camera() -> void:
	var direcao := Vector3(cos(_inclinacao) * sin(_giro), sin(_inclinacao), cos(_inclinacao) * cos(_giro))
	_camera.position = _alvo + direcao * _distancia
	var cima := Vector3.UP if absf(_inclinacao) < deg_to_rad(88.0) else Vector3(-sin(_giro), 0.0, -cos(_giro)) * signf(_inclinacao)
	_camera.look_at(_alvo, cima)
	_camera.near = clampf(_distancia * 0.005, 0.0005, 0.05)
	_camera.size = _distancia * 0.62
	# Centraliza o modelo no espaço livre entre o painel e a ficha.
	var tela := get_viewport().get_visible_rect().size
	if _painel != null and tela.y > 0.0:
		var livre_meio := (_painel.get_global_rect().end.x + _ficha.get_global_rect().position.x) * 0.5
		var deslocamento_px := livre_meio - tela.x * 0.5
		var metros_por_px := _camera.size / tela.y
		if _camera.projection == Camera3D.PROJECTION_PERSPECTIVE:
			metros_por_px = 2.0 * tan(deg_to_rad(_camera.fov * 0.5)) * _distancia / tela.y
		_camera.h_offset = -deslocamento_px * metros_por_px


func _process(delta: float) -> void:
	var foco := get_viewport().gui_get_focus_owner()
	if not foco is LineEdit:
		var andar := Vector3.ZERO
		if Input.is_physical_key_pressed(KEY_W):
			andar.z -= 1.0
		if Input.is_physical_key_pressed(KEY_S):
			andar.z += 1.0
		if Input.is_physical_key_pressed(KEY_A):
			andar.x -= 1.0
		if Input.is_physical_key_pressed(KEY_D):
			andar.x += 1.0
		if Input.is_physical_key_pressed(KEY_E):
			andar.y += 1.0
		if Input.is_physical_key_pressed(KEY_Q):
			andar.y -= 1.0
		if andar != Vector3.ZERO:
			var frente := Vector3(-sin(_giro), 0.0, -cos(_giro))
			var direita := Vector3(cos(_giro), 0.0, -sin(_giro))
			_alvo += (direita * andar.x - frente * andar.z + Vector3.UP * andar.y) * _distancia * 0.8 * delta
	_atualizar_camera()


func _unhandled_input(evento: InputEvent) -> void:
	var limite_perto := maxf(_raio * 0.01, 0.002)
	var limite_longe := maxf(_raio * 40.0, 5.0)
	if evento is InputEventMouseButton:
		var botao := evento as InputEventMouseButton
		if botao.button_index == MOUSE_BUTTON_WHEEL_UP and botao.pressed:
			_distancia = maxf(limite_perto, _distancia * 0.88)
		elif botao.button_index == MOUSE_BUTTON_WHEEL_DOWN and botao.pressed:
			_distancia = minf(limite_longe, _distancia * 1.12)
		elif botao.button_index == MOUSE_BUTTON_LEFT:
			_arrastando = (2 if botao.shift_pressed else 1) if botao.pressed else 0
		elif botao.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_arrastando = 2 if botao.pressed else 0
	elif evento is InputEventMouseMotion and _arrastando != 0:
		var movimento := (evento as InputEventMouseMotion).relative
		if _arrastando == 1:
			_giro -= movimento.x * 0.008
			_inclinacao = clampf(_inclinacao + movimento.y * 0.006, deg_to_rad(-89.0), deg_to_rad(89.0))
		else:
			var direita := _camera.global_transform.basis.x
			var cima := _camera.global_transform.basis.y
			_alvo += (-direita * movimento.x + cima * movimento.y) * _distancia * 0.0015
	elif evento is InputEventMagnifyGesture:
		_distancia = clampf(_distancia / (evento as InputEventMagnifyGesture).factor, limite_perto, limite_longe)
	elif evento is InputEventPanGesture:
		var deslize := (evento as InputEventPanGesture).delta
		_giro -= deslize.x * 0.03
		_inclinacao = clampf(_inclinacao + deslize.y * 0.02, deg_to_rad(-89.0), deg_to_rad(89.0))
	elif evento is InputEventKey and evento.pressed and not evento.echo:
		_tecla((evento as InputEventKey).keycode)


func _tecla(codigo: Key) -> void:
	match codigo:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7:
			_aplicar_vista(codigo - KEY_0)
		KEY_F:
			_enquadrar()
		KEY_M:
			mudar_modo((_modo + 1) % MODOS.size())
			_atualizar_info()
		KEY_X:
			alternar("arame")
		KEY_V:
			alternar("atraves")
		KEY_B:
			alternar("costas")
		KEY_N:
			alternar("normais")
		KEY_C:
			alternar("caixa")
		KEY_G:
			alternar("grade")
		KEY_H:
			alternar("referencia")
		KEY_P:
			alternar("orto")
		KEY_K:
			alternar("escuro")
		KEY_R:
			abrir(_caminho, true)
		KEY_F12:
			salvar_foto()
		KEY_UP, KEY_DOWN:
			_vizinho(-1 if codigo == KEY_UP else 1)


## Troca para o modelo de cima ou de baixo na lista (já filtrada).
func _vizinho(passo: int) -> void:
	var visiveis: Array[String] = []
	var grupo := _arvore.get_root().get_first_child() if _arvore.get_root() != null else null
	while grupo != null:
		for item in grupo.get_children():
			visiveis.append(String(item.get_metadata(0)))
		grupo = grupo.get_next()
	if visiveis.is_empty():
		return
	var atual := visiveis.find(_caminho)
	abrir(visiveis[wrapi(atual + passo, 0, visiveis.size())])
