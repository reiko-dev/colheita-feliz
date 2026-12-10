extends SceneTree
## Foto da proposta de footprints (Etapa 3 da grade fina): cada objeto na
## escala de hoje, com o espaço que ocupa hoje (vermelho) e o proposto
## (verde), sobre a grade de 0,5 m. Mais uma foto de uso: um corredor de
## 1,5 m entre canteiros, onde hoje nada cabe.
##
##   godot --path . --script res://tests/foto_pegadas.gd --resolution 1800x1150 -- --fotos=C:/pasta

const UNIDADE := 0.5
const CELULA := 6.0
const LINHA := 7.4
const COLUNAS := 4

## Proposta medida por tests/medir_pegadas.gd (docs/PLANO-GRADE-FINA.md).
const PROPOSTA := {
	"banca": Vector2i(2, 4), "poco": Vector2i(3, 3), "galinheiro": Vector2i(5, 6),
	"canteiro": Vector2i(3, 3), "pedra": Vector2i(3, 3), "arbusto": Vector2i(3, 3),
	"banco": Vector2i(2, 3), "toco": Vector2i(2, 2), "lamparina": Vector2i(2, 4),
	"espantalho": Vector2i(3, 4), "arvore": Vector2i(4, 4), "pinheiro": Vector2i(4, 4),
}

const VERMELHO := Color(0.9, 0.18, 0.15)
const VERDE := Color(0.15, 0.75, 0.25)

var _fotos := ""
var _palco: Node3D
var _camera: Camera3D
var _rotulos: Array = []
var _tela: CanvasLayer


func _init() -> void:
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--fotos="):
			_fotos = argumento.trim_prefix("--fotos=")
	_rodar()


func _rodar() -> void:
	await process_frame
	var objetos: Dictionary = Regras.ler("res://data/construcoes.json")["objetos"]
	_montar_palco()
	var i := 0
	for tipo: String in PROPOSTA:
		var centro := Vector3((i % COLUNAS) * CELULA, 0.0, (i / COLUNAS) * LINHA)
		_cartao(tipo, objetos[tipo], centro)
		i += 1
	_apontar(Vector3((COLUNAS - 1) * CELULA * 0.5, 0.0, LINHA + 1.4), 20.0)
	await _foto("pegadas-1-hoje-e-proposta")

	_palco.queue_free()
	for r in _rotulos:
		(r[0] as Node).queue_free()
	_rotulos.clear()
	await process_frame
	_montar_palco()
	_corredor(objetos)
	_apontar(Vector3(0.0, 0.0, 0.3), 9.0)
	await _foto("pegadas-2-corredor-de-1-5-m")
	quit()


func _montar_palco() -> void:
	_palco = Node3D.new()
	root.add_child(_palco)
	var ambiente := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.93, 0.95, 0.9)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.35
	ambiente.environment = env
	_palco.add_child(ambiente)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-55, -35, 0)
	sol.light_energy = 0.8
	sol.shadow_enabled = true
	_palco.add_child(sol)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_palco.add_child(_camera)
	if _tela == null:
		_tela = CanvasLayer.new()
		root.add_child(_tela)


func _apontar(alvo: Vector3, tamanho: float) -> void:
	_camera.size = tamanho
	_camera.rotation_degrees = Vector3(-58, 0, 0)
	_camera.position = alvo + _camera.transform.basis.z * 40.0


func _material(cor: Color, sem_luz := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	if sem_luz:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if cor.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _caixa(tamanho: Vector3, posicao: Vector3, material: Material) -> void:
	var no := MeshInstance3D.new()
	var malha := BoxMesh.new()
	malha.size = tamanho
	no.mesh = malha
	no.material_override = material
	no.position = posicao
	_palco.add_child(no)


## Chão de grama de `lado` metros com a grade de 0,5 m.
func _chao(centro: Vector3, lado: Vector2) -> void:
	_caixa(Vector3(lado.x, 0.02, lado.y), centro + Vector3(0, -0.01, 0), _material(Color(0.42, 0.6, 0.3), false))
	var linha := _material(Color(0.3, 0.42, 0.25, 0.35))
	var nx := int(round(lado.x / UNIDADE))
	var nz := int(round(lado.y / UNIDADE))
	for k in nx + 1:
		var x := -lado.x * 0.5 + k * UNIDADE
		var grossa := k % 4 == 0
		_caixa(Vector3(0.035 if grossa else 0.015, 0.002, lado.y), centro + Vector3(x, 0.002, 0), linha)
	for k in nz + 1:
		var z := -lado.y * 0.5 + k * UNIDADE
		var grossa := k % 4 == 0
		_caixa(Vector3(lado.x, 0.002, 0.035 if grossa else 0.015), centro + Vector3(0, 0.002, z), linha)


## Retângulo no chão, centrado: contorno e, se `preencher`, fundo translúcido.
func _retangulo(centro: Vector3, unidades: Vector2i, cor: Color, preencher: bool, altura := 0.006) -> void:
	var lado := Vector2(unidades) * UNIDADE
	if preencher:
		_caixa(Vector3(lado.x, 0.002, lado.y), centro + Vector3(0, altura, 0), _material(Color(cor, 0.35)))
	var g := 0.07
	var m := _material(cor)
	_caixa(Vector3(lado.x, 0.004, g), centro + Vector3(0, altura + 0.002, -lado.y * 0.5 + g * 0.5), m)
	_caixa(Vector3(lado.x, 0.004, g), centro + Vector3(0, altura + 0.002, lado.y * 0.5 - g * 0.5), m)
	_caixa(Vector3(g, 0.004, lado.y), centro + Vector3(-lado.x * 0.5 + g * 0.5, altura + 0.002, 0), m)
	_caixa(Vector3(g, 0.004, lado.y), centro + Vector3(lado.x * 0.5 - g * 0.5, altura + 0.002, 0), m)


## O modelo na escala de hoje (ajustado ao footprint de hoje, como no jogo).
func _modelo(tipo: String, dados: Dictionary, centro: Vector3) -> void:
	var hoje := Vector2i(int(dados["tamanho"][0]), int(dados["tamanho"][1]))
	var no := ObjetoDoTerreno.new(tipo, dados, Vector2(hoje) * UNIDADE, 0)
	no.position = centro
	_palco.add_child(no)


func _cartao(tipo: String, dados: Dictionary, centro: Vector3) -> void:
	var hoje := Vector2i(int(dados["tamanho"][0]), int(dados["tamanho"][1]))
	var nova: Vector2i = PROPOSTA[tipo]
	_chao(centro, Vector2(5, 5))
	_retangulo(centro, hoje, VERMELHO, false, 0.008)
	# O canto do footprint novo cai na grade de 0,5 m: com lado ímpar o
	# centro anda 0,25 m.
	var no_lugar := centro + Vector3((nova.x % 2) * 0.25, 0, (nova.y % 2) * 0.25)
	_retangulo(no_lugar, nova, VERDE, true, 0.012)
	_modelo(tipo, dados, no_lugar)
	var texto := "%s\nhoje: %s\n%s" % [String(dados.get("nome", tipo)), _metros(hoje),
		"proposta: igual" if nova == hoje else "proposta: " + _metros(nova)]
	_rotular(texto, centro + Vector3(0, 0, 2.6), 16)


func _metros(u: Vector2i) -> String:
	return ("%s × %s m" % [_num(u.x * UNIDADE), _num(u.y * UNIDADE)])


func _num(v: float) -> String:
	return ("%d" % int(v)) if is_equal_approx(v, roundf(v)) else ("%.1f" % v).replace(".", ",")


func _rotular(texto: String, ponto: Vector3, tamanho := 17) -> void:
	var rotulo := Label.new()
	rotulo.text = texto
	rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rotulo.add_theme_font_size_override("font_size", tamanho)
	rotulo.add_theme_color_override("font_color", Color(0.12, 0.14, 0.1))
	rotulo.add_theme_color_override("font_outline_color", Color(1, 1, 1))
	rotulo.add_theme_constant_override("outline_size", 6)
	_tela.add_child(rotulo)
	_rotulos.append([rotulo, ponto])


## Dois canteiros (2 × 2 m) com 1,5 m de grama entre eles. Hoje nenhuma
## decoração cabe ali (todas pedem 2 m). Com a proposta cabem várias.
func _corredor(objetos: Dictionary) -> void:
	var lado := Vector2(13, 7)
	_chao(Vector3.ZERO, lado)
	var terra := _material(Color(0.45, 0.3, 0.18), false)
	# Linha de cima: canteiro | 1,5 m | canteiro, com o corredor vazio (hoje).
	# Linha de baixo: o mesmo, com decorações no corredor (proposta).
	var linhas := [
		[-1.7, "Hoje: nada cabe no vão de 1,5 m (toda decoração pede 2 × 2 m)", []],
		[1.7, "Proposta: no mesmo vão cabem pedras, dois tocos, uma lamparina", ["pedra", "toco", "banco", "lamparina"]],
	]
	for linha in linhas:
		var z: float = linha[0]
		# Quatro canteiros de 2 m com três vãos de 1,5 m entre eles.
		var cantos := [-6.0, -2.5, 1.0, 4.5]
		for c: float in cantos:
			_caixa(Vector3(2.0, 0.08, 2.0), Vector3(c + 1.0, 0.04, z), terra)
		var vaos := [-4.0, -0.5, 3.0]
		var itens: Array = linha[2]
		if itens.is_empty():
			for v: float in vaos:
				_retangulo(Vector3(v + 0.75, 0, z), Vector2i(3, 4), VERMELHO, true)
			_rotular(linha[1], Vector3(0, 0, z + 1.35), 20)
			continue
		# Pedras no primeiro vão; dois tocos no segundo; lamparina no terceiro.
		var arranjo := [
			[["pedra", Vector3(-3.25, 0, z)]],
			[["toco", Vector3(0.25, 0, z - 0.5)], ["toco", Vector3(0.25, 0, z + 0.5)]],
			[["lamparina", Vector3(3.75, 0, z)]],
		]
		for vao in arranjo:
			for item in vao:
				var tipo: String = item[0]
				var p: Vector3 = item[1]
				var nova: Vector2i = PROPOSTA[tipo]
				_retangulo(p, nova, VERDE, true)
				_modelo(tipo, objetos[tipo], p)
		_rotular(linha[1], Vector3(0, 0, z + 1.35), 20)


func _foto(nome: String) -> void:
	for k in 4:
		await process_frame
	for r in _rotulos:
		var rotulo: Label = r[0]
		var tela := _camera.unproject_position(r[1])
		rotulo.reset_size()
		rotulo.position = tela - Vector2(rotulo.size.x * 0.5, 0)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_fotos, nome])
