extends SceneTree
## Mockups do snackbar "Essa terra precisa ser arada antes." com Arar e X,
## desenhados sobre a cena do jogo (canteiro colhido, semente na mão).
##
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 \
##     -s res://tools/mockups/snackbar_arar.gd -- --fotos=/pasta

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://mockup_snackbar_arar.json"
const TEXTO := "Essa terra precisa ser arada antes."

var _fotos := "/tmp"
var _cena: Node


func _init() -> void:
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--fotos="):
			_fotos = argumento.trim_prefix("--fotos=")
	LocalSaveRepository.new(SAVE).apagar()
	_rodar()


func _esperar(segundos: float) -> void:
	await create_timer(segundos).timeout


func _foto(nome: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_fotos, nome])


func _abrir() -> void:
	_cena = (load(CENA) as PackedScene).instantiate()
	_cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE]))
	root.add_child(_cena)
	await _esperar(0.5)


func _rodar() -> void:
	await _abrir()
	_cena.call("_pular_tutorial")
	var fazenda: Farm = _cena.get("_fazenda")
	var agora: float = _cena.get("_relogio")
	fazenda.moedas = 500
	for x in [0, 4, 8]:
		fazenda.colocar_terra(Vector2i(x, 8), agora)
	fazenda.plantar(Vector2i(0, 8), "milho", agora - 99999.0)
	fazenda.plantar(Vector2i(8, 8), "milho", agora - 40.0)
	fazenda.plantar(Vector2i(4, 8), "milho", agora - 99999.0)
	fazenda.colher(Vector2i(4, 8), agora)
	_cena.call("_salvar")
	_cena.queue_free()
	await _esperar(0.3)
	await _abrir()
	_cena.call("_pular_tutorial")
	(_cena.get("_fazendeiro") as Node3D).position = Vector3(6.0, 0.0, 7.0)
	_cena.call("_escolher_semente", "milho")
	_cena.call("_escolher_ferramenta", 2)
	var rig: Object = _cena.get("_suporte_da_camera")
	rig.call("centralizar", true)
	rig.call("aproximar", 0.5)
	await _esperar(1.5)
	var hud: FarmHud = _cena.get("_hud")
	hud.call("recolher_seletor_de_sementes")
	await _esperar(0.4)
	var raiz: Control = hud.get("_raiz")
	# O snackbar novo toma o lugar da dica da ferramenta.
	var dica: Control = hud.get("_dica")
	if dica != null:
		dica.visible = false
		dica.modulate.a = 0.0
	var indicador: Control = hud.get("_semente_na_mao")
	var base_y := indicador.get_global_rect().position.y if indicador.visible else raiz.size.y - 120.0

	for modelo in ["a", "b"]:
		var barra := _modelo_a() if modelo == "a" else _modelo_b()
		raiz.add_child(barra)
		await _esperar(0.1)
		barra.size = barra.get_combined_minimum_size()
		barra.position = Vector2((raiz.size.x - barra.size.x) * 0.5, base_y - barra.size.y - 14.0)
		await _esperar(0.3)
		await _foto("snackbar-arar-" + modelo)
		barra.queue_free()
		await _esperar(0.2)
	quit()


## A, cartão creme: o mesmo material do indicador "Plantando". Disco com a pá,
## texto escuro, botão verde "Arar" e X redondo.
func _modelo_a() -> Control:
	var material := MaterialDeUI.card_escolhido(Tokens.CAPSULA)
	material.halo_tamanho = 0.0
	material._com_sombra(3.0, 7.0, 0.24)
	var painel := Estilo.painel(material.com_margens(8.0, 6.0, 8.0, 6.0))
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 12)
	painel.add_child(linha)
	var disco := Estilo.painel(MaterialDeUI.rebaixo(24.0, Color("e8c9a0")))
	disco.custom_minimum_size = Vector2(48.0, 48.0)
	linha.add_child(disco)
	disco.add_child(Estilo.imagem(Estilo.icone("pa"), 36.0))
	var texto := Pecas.rotulo(TEXTO, 18)
	texto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(texto)
	var arar := Pecas.botao_de_acao("Arar")
	arar.custom_minimum_size.y = 44.0
	arar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(arar)
	var fechar := BotaoDeIcone.new("fechar", "", 44.0, 24.0)
	fechar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(fechar)
	return painel


## B, faixa escura: pílula escura como os contadores de moedas, texto claro,
## "ARAR" em dourado com a pá (botão de texto) e X claro, separados por um fio.
func _modelo_b() -> Control:
	var fundo := StyleBoxFlat.new()
	fundo.bg_color = Color(0.17, 0.22, 0.15, 0.92)
	fundo.set_corner_radius_all(28)
	fundo.shadow_color = Color(0, 0, 0, 0.28)
	fundo.shadow_size = 8
	fundo.shadow_offset = Vector2(0, 3)
	fundo.content_margin_left = 20.0
	fundo.content_margin_right = 8.0
	fundo.content_margin_top = 8.0
	fundo.content_margin_bottom = 8.0
	var painel := PanelContainer.new()
	painel.add_theme_stylebox_override("panel", fundo)
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 14)
	painel.add_child(linha)
	var texto := Pecas.rotulo_no_escuro(TEXTO, 18)
	texto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(texto)
	var arar := Button.new()
	var claro := StyleBoxFlat.new()
	claro.bg_color = Color(1, 0.85, 0.35, 0.16)
	claro.set_corner_radius_all(20)
	claro.content_margin_left = 10.0
	claro.content_margin_right = 16.0
	arar.add_theme_stylebox_override("normal", claro)
	arar.custom_minimum_size = Vector2(118.0, 42.0)
	arar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var dentro := HBoxContainer.new()
	dentro.set_anchors_preset(Control.PRESET_FULL_RECT)
	dentro.alignment = BoxContainer.ALIGNMENT_CENTER
	dentro.add_theme_constant_override("separation", 6)
	arar.add_child(dentro)
	dentro.add_child(Estilo.imagem(Estilo.icone("pa"), 26.0))
	var rotulo := Pecas.rotulo("ARAR", 18, Color("ffd25a"))
	rotulo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dentro.add_child(rotulo)
	linha.add_child(arar)
	var fio := ColorRect.new()
	fio.color = Color(1, 1, 1, 0.22)
	fio.custom_minimum_size = Vector2(1.0, 28.0)
	fio.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(fio)
	var x := Pecas.rotulo("✕", 22, Color(1, 1, 1, 0.85))
	x.custom_minimum_size = Vector2(40.0, 40.0)
	x.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	x.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	linha.add_child(x)
	return painel
