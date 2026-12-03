extends Node3D
## Cena de teste do início do jogo: o primeiro plantio.
##
## A área jogável é uma grade de casas vazias. Não existe lote pronto: o jogador
## escolhe a ferramenta Terra, toca na casa e o personagem vai até lá colocar o
## tile. Depois compra semente na loja, planta, espera crescer e colhe. Um tile
## pode ser levado para outra casa (Mover) ou apagado de vez (Excluir).
##
## Cada toque vira uma ordem na fila. O personagem anda até a casa, trabalha
## pelo tempo da ação com o indicador de carregamento acima da cabeça, e só
## quando o anel fecha é que o efeito e o custo são aplicados. As regras ficam
## em core/farm.gd; aqui fica só a apresentação.
##
## Sem ordem na fila, o personagem anda livre: toque na grama ou use WASD e as
## setas. A câmera gira, inclina e aproxima (ver game/world/camera_rig.gd).
##
## Para gravar a demonstração sem mexer em nada, rode com `-- --demo`.

const CAMINHO_JOGO := "res://data/jogo.json"
const CAMINHO_CULTURAS := "res://data/culturas.json"
const CAMINHO_LOJA := "res://data/loja.json"
const SHADER_CHAO: Shader = preload("res://shaders/solo_e_grama.gdshader")
const SHADER_GRADE: Shader = preload("res://shaders/grade_de_casas.gdshader")
const SHADER_MARCADOR: Shader = preload("res://shaders/marcador_de_casa.gdshader")
const SHADER_COR: Shader = preload("res://shaders/toon_cor.gdshader")

## Semente que a ferramenta Plantar usa no começo, se o jogador tiver.
const CULTURA_INICIAL := "milho"
## Pés por lado do tile, quando a cultura não diz (data/culturas.json).
const PLANTAS_POR_LADO := 3
const TEXELS_POR_CASA := 2
const MARGEM_DA_MASCARA := 2
## Distância da cerca até a borda da área jogável, em metros.
const FOLGA_DA_CERCA := 0.45
## O personagem para a esta distância da borda do tile, do lado de fora.
const FOLGA_DE_TRABALHO := 0.35
## Distância mínima entre o personagem e a cerca no passeio livre.
const FOLGA_DO_PASSEIO := 0.45

const COR_VALIDO := Color(0.45, 0.92, 0.35)
const COR_INVALIDO := Color(0.96, 0.30, 0.24)
const COR_FILA := Color(1.0, 0.82, 0.30)
const COR_FOCO := Color(1.0, 1.0, 1.0)
const COR_ORIGEM := Color(0.24, 0.77, 0.73)

const ACAO_TERRA := "colocar_terra"
const ACAO_PLANTAR := "plantar"
const ACAO_COLHER := "colher"
const ACAO_MOVER := "mover"
const ACAO_EXCLUIR := "excluir"

## Lado do cursor do mouse, em pixels.
const LADO_DO_CURSOR := 48
## Arrasto menor que isto, em pixels, ainda conta como toque.
const LIMIAR_DE_ARRASTO := 8.0
const SEM_CASA := Vector2i(-99, -99)

enum Fase { PARADO, ANDANDO, TRABALHANDO }
enum Ferramenta { NENHUMA, TERRA, PLANTAR, MOVER, EXCLUIR }

## Nome de cada ferramenta na interface (o mesmo dos sinais do HUD).
const NOMES_DAS_FERRAMENTAS := {
	Ferramenta.NENHUMA: "nenhuma",
	Ferramenta.TERRA: "terra",
	Ferramenta.PLANTAR: "plantar",
	Ferramenta.MOVER: "mover",
	Ferramenta.EXCLUIR: "excluir",
}

var _config: Dictionary = {}
## Todas as culturas de data/culturas.json, por id.
var _culturas: Dictionary = {}
## Semente que a ferramenta Plantar usa agora.
var _cultura_escolhida := CULTURA_INICIAL
## Fotos das fases de cada cultura (id -> Array de Texture2D), para a loja,
## o seletor de sementes e o cursor de plantio.
var _fotos: Dictionary = {}
var _fazenda: Farm
var _tamanho := 2.0
## Relógio do jogo, em segundos. É ele que as regras e as plantas recebem.
var _relogio := 0.0
var _demonstracao := false

var _camera: Camera3D
var _suporte_da_camera: CameraRig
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
var _marcador_da_origem: MeshInstance3D
var _marcador_do_destino: MeshInstance3D
var _raiz_dos_marcadores: Node3D
var _raiz_das_plantas: Node3D
# Vector2i -> SeloDeColheita. Um selo por tile maduro, flutuando acima dele.
var _selos: Dictionary = {}
# Vector2i -> Array de CropPlant. As plantas de uma casa são criadas no
# primeiro plantio e reaproveitadas nos seguintes da mesma cultura.
var _plantas: Dictionary = {}
# Vector2i -> id da cultura das plantas criadas na casa.
var _cultura_das_plantas: Dictionary = {}

var _ferramenta := Ferramenta.NENHUMA
## Tile escolhido na ferramenta Mover, à espera do destino.
var _origem_do_movimento := SEM_CASA
## Tile à espera da resposta da confirmação de exclusão.
var _casa_a_excluir := SEM_CASA
var _casa_em_foco := Vector2i.ZERO
var _tem_foco := false
# nome da ferramenta -> {"textura": Texture2D, "ponta": Vector2}
var _cursores: Dictionary = {}

# Toque e arrasto.
var _apertou := false
var _ponto_do_aperto := Vector2.ZERO
var _arrastando := false
var _toques: Dictionary = {}
var _distancia_dos_toques := 0.0
## Direção que a demonstração manda o personagem andar, no lugar do teclado.
var _entrada_da_demonstracao := Vector2.ZERO

# Cada ordem: {"tipo": String, "casa": Vector2i, "marcador": Node3D}. A ordem
# de mover tem também "destino" e "marcador_do_destino".
var _fila: Array[Dictionary] = []
var _ordem: Dictionary = {}
var _fase := Fase.PARADO
var _tempo_da_acao := 0.0
var _duracao_da_acao := 1.0

# Passos do painel "Primeiros passos" que não saem direto do estado da fazenda.
var _plantou := false
var _cresceu := false
var _colheu := false
var _vendeu := false
var _comprou := false


func _ready() -> void:
	if "--demo" in OS.get_cmdline_user_args():
		# Demonstração para gravar: roda sozinha e ignora mouse e teclado.
		_demonstracao = true
		get_viewport().gui_disable_input = true
		# A gravação fica sempre em 16:9, mesmo que a janela mude de tamanho.
		get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP

	_config = _carregar_json(CAMINHO_JOGO)
	var culturas := _carregar_json(CAMINHO_CULTURAS)
	_culturas = culturas
	if not _culturas.has(_cultura_escolhida) and not _culturas.is_empty():
		_cultura_escolhida = String(_culturas.keys()[0])
	_fazenda = Farm.new(_config, culturas)
	var area: Dictionary = _config.get("area_jogavel", {})
	_tamanho = float(area.get("tamanho_da_casa", 2.0))

	RenderingServer.global_shader_parameter_set("vento_intensidade", 1.0)
	RenderingServer.global_shader_parameter_set("vento_so_folhas", 1.0)

	_montar_ambiente()
	_montar_chao()
	_montar_cerca()
	_montar_grade_e_marcadores()
	_montar_fazendeiro()
	_montar_camera()
	_montar_interface(culturas)
	_preparar_cursores()
	_atualizar_interface()
	_fotografar_culturas(culturas)

	if _demonstracao:
		_rodar_demonstracao()


func _exit_tree() -> void:
	Input.set_custom_mouse_cursor(null)


func _process(delta: float) -> void:
	_relogio += delta
	_ler_teclado(delta)
	_conduzir_ordem(delta)

	for casa: Vector2i in _plantas:
		for planta: CropPlant in _plantas[casa]:
			planta.atualizar(_relogio, delta)

	if not _cresceu and _alguma_casa_madura():
		_cresceu = true
		_atualizar_interface()
		_hud.mostrar_aviso("A plantação amadureceu. Toque nela para colher.")

	_atualizar_selos()
	_atualizar_fantasma()
	_posicionar_indicador()
	if _demonstracao:
		_mostrar_cursor_da_demonstracao()


func _unhandled_input(evento: InputEvent) -> void:
	if _demonstracao:
		return

	# Dois dedos na tela: aproximar e afastar. Com um dedo só, o Godot emula o
	# mouse, e o toque segue pelo caminho do clique, mais abaixo.
	var toque := evento as InputEventScreenTouch
	if toque != null:
		if toque.pressed:
			_toques[toque.index] = toque.position
		else:
			_toques.erase(toque.index)
		if _toques.size() >= 2:
			_arrastando = true
			_distancia_dos_toques = _distancia_entre_toques()
		return
	var dedo := evento as InputEventScreenDrag
	if dedo != null:
		_toques[dedo.index] = dedo.position
		if _toques.size() >= 2:
			var distancia := _distancia_entre_toques()
			if _distancia_dos_toques > 1.0 and distancia > 1.0:
				_suporte_da_camera.aproximar(_distancia_dos_toques / distancia)
			_distancia_dos_toques = distancia
		return

	var ampliacao := evento as InputEventMagnifyGesture
	if ampliacao != null:
		_suporte_da_camera.aproximar(1.0 / maxf(0.01, ampliacao.factor))
		return
	var rolagem := evento as InputEventPanGesture
	if rolagem != null:
		_suporte_da_camera.aproximar(1.0 + clampf(rolagem.delta.y, -4.0, 4.0) * 0.04)
		return

	var movimento := evento as InputEventMouseMotion
	if movimento != null:
		var dois_dedos := _toques.size() >= 2
		var botoes_de_giro := MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE
		if dois_dedos:
			pass
		elif (movimento.button_mask & botoes_de_giro) != 0:
			_suporte_da_camera.arrastar(movimento.relative)
		elif _apertou and (movimento.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			# Arrastar com o botão esquerdo, ou com o dedo, gira a câmera. Um
			# arrasto curto ainda vale como toque.
			if not _arrastando and movimento.position.distance_to(_ponto_do_aperto) > LIMIAR_DE_ARRASTO:
				_arrastando = true
			if _arrastando:
				_suporte_da_camera.arrastar(movimento.relative)
		else:
			_apertou = false
		_atualizar_foco(movimento.position)
		return

	var botao := evento as InputEventMouseButton
	if botao != null:
		match botao.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if botao.pressed:
					_suporte_da_camera.aproximar(0.9)
			MOUSE_BUTTON_WHEEL_DOWN:
				if botao.pressed:
					_suporte_da_camera.aproximar(1.0 / 0.9)
			MOUSE_BUTTON_LEFT:
				if botao.pressed:
					_apertou = true
					_ponto_do_aperto = botao.position
					_arrastando = _toques.size() >= 2
				elif _apertou:
					# O toque vale na soltura, e só se não virou arrasto.
					_apertou = false
					if not _arrastando:
						_atualizar_foco(botao.position)
						_ao_tocar(botao.position)
		get_viewport().set_input_as_handled()
		return

	var tecla := evento as InputEventKey
	if tecla != null and tecla.pressed and not tecla.echo:
		match tecla.physical_keycode:
			KEY_ESCAPE:
				if _hud.confirmacao_aberta():
					_hud.responder_confirmacao(false)
				elif _hud.loja.aberta():
					_hud.loja.fechar()
				else:
					_escolher_ferramenta(Ferramenta.NENHUMA)
			KEY_F11:
				_alternar_tela_cheia()
			KEY_HOME:
				_suporte_da_camera.centralizar()


func _distancia_entre_toques() -> float:
	var pontos := _toques.values()
	if pontos.size() < 2:
		return 0.0
	var primeiro: Vector2 = pontos[0]
	var segundo: Vector2 = pontos[1]
	return primeiro.distance_to(segundo)


## Teclado: WASD e setas andam, Q e E giram a câmera, R e F inclinam, Z e X
## aproximam e afastam.
func _ler_teclado(delta: float) -> void:
	var entrada := _entrada_da_demonstracao
	if not _demonstracao and not _hud.tem_janela_aberta():
		entrada = Vector2(
			_eixo(KEY_D, KEY_A) + _eixo(KEY_RIGHT, KEY_LEFT),
			_eixo(KEY_W, KEY_S) + _eixo(KEY_UP, KEY_DOWN)
		).limit_length(1.0)
		var giro := _eixo(KEY_E, KEY_Q)
		if giro != 0.0:
			_suporte_da_camera.girar(giro * 1.8 * delta)
		var inclinacao := _eixo(KEY_R, KEY_F)
		if inclinacao != 0.0:
			_suporte_da_camera.inclinar(inclinacao * 0.9 * delta)
		var aproximacao := _eixo(KEY_X, KEY_Z)
		if aproximacao != 0.0:
			_suporte_da_camera.aproximar(pow(2.2, aproximacao * delta))

	# O personagem só anda livre quando não tem ordem para cumprir.
	if entrada == Vector2.ZERO or _ocupado():
		_fazendeiro.direcao_manual = Vector3.ZERO
		return
	if _fazendeiro.esta_andando():
		_fazendeiro.parar()
		_marcador_do_destino.visible = false
	_fazendeiro.direcao_manual = _suporte_da_camera.direcao_no_chao(entrada)


func _eixo(positiva: Key, negativa: Key) -> float:
	var valor := 0.0
	if Input.is_physical_key_pressed(positiva):
		valor += 1.0
	if Input.is_physical_key_pressed(negativa):
		valor -= 1.0
	return valor


func _alternar_tela_cheia() -> void:
	var modo := DisplayServer.window_get_mode()
	if modo == DisplayServer.WINDOW_MODE_FULLSCREEN or modo == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _ao_pedir_camera(acao: String) -> void:
	match acao:
		"zoom_mais":
			_suporte_da_camera.aproximar(0.8)
		"zoom_menos":
			_suporte_da_camera.aproximar(1.25)
		"girar_esq":
			_suporte_da_camera.girar(deg_to_rad(-30.0))
		"girar_dir":
			_suporte_da_camera.girar(deg_to_rad(30.0))
		"inclinar_cima":
			_suporte_da_camera.inclinar(deg_to_rad(10.0))
		"inclinar_baixo":
			_suporte_da_camera.inclinar(deg_to_rad(-10.0))
		"centralizar":
			_suporte_da_camera.centralizar()
		"tela_cheia":
			_alternar_tela_cheia()


# --- Toques e ordens ---

func _ao_tocar(ponto_da_tela: Vector2) -> void:
	match _ferramenta:
		Ferramenta.TERRA:
			if _tem_foco:
				_pedir(ACAO_TERRA, _casa_em_foco)
			else:
				_hud.mostrar_aviso(_texto_da_recusa({"motivo": Farm.RECUSA_FORA_DA_AREA}))
		Ferramenta.PLANTAR:
			if _tem_foco:
				_pedir(ACAO_PLANTAR, _casa_em_foco)
		Ferramenta.MOVER:
			_ao_tocar_para_mover()
		Ferramenta.EXCLUIR:
			_ao_tocar_para_excluir()
		_:
			_ao_tocar_sem_ferramenta(ponto_da_tela)


## Sem ferramenta, o toque faz o que a casa pede: plantar na terra vazia,
## colher o que está plantado ou, na grama, andar até lá.
func _ao_tocar_sem_ferramenta(ponto_da_tela: Vector2) -> void:
	var estado := _fazenda.estado_da_casa(_casa_em_foco) if _tem_foco else Farm.Estado.LIVRE
	match estado:
		Farm.Estado.TERRA:
			_pedir(ACAO_PLANTAR, _casa_em_foco)
		Farm.Estado.PLANTADO:
			_pedir(ACAO_COLHER, _casa_em_foco)
		_:
			if not _ocupado():
				_andar_ate(_ponto_no_chao(ponto_da_tela))


func _ao_tocar_para_mover() -> void:
	if not _tem_foco:
		return
	if _origem_do_movimento == SEM_CASA:
		if _fazenda.estado_da_casa(_casa_em_foco) == Farm.Estado.LIVRE:
			_hud.mostrar_aviso("Toque num tile de terra para mover.")
		elif _tem_ordem_na_casa(_casa_em_foco):
			_hud.mostrar_aviso("Essa casa já está na fila.")
		else:
			_origem_do_movimento = _casa_em_foco
			_atualizar_interface()
		return
	if _casa_em_foco == _origem_do_movimento:
		# Tocar de novo no mesmo tile desiste dele.
		_origem_do_movimento = SEM_CASA
		_atualizar_interface()
		return
	if _pedir(ACAO_MOVER, _origem_do_movimento, _casa_em_foco):
		_origem_do_movimento = SEM_CASA
		_atualizar_interface()


func _ao_tocar_para_excluir() -> void:
	if not _tem_foco:
		return
	var recusa := _recusa_ao_pedir(ACAO_EXCLUIR, _casa_em_foco)
	if recusa != "":
		_hud.mostrar_aviso(recusa)
		return
	_casa_a_excluir = _casa_em_foco
	var texto := "O tile some de vez. Você não recebe nada de volta, e a casa fica livre."
	if _fazenda.estado_da_casa(_casa_em_foco) == Farm.Estado.PLANTADO:
		texto = "O tile e o milho plantado nele somem de vez. Você não recebe nada de volta, e a casa fica livre."
	_hud.pedir_confirmacao("Excluir este tile?", texto, "Excluir")


func _ao_responder_confirmacao(aceitou: bool) -> void:
	var casa := _casa_a_excluir
	_casa_a_excluir = SEM_CASA
	if aceitou and casa != SEM_CASA:
		_pedir(ACAO_EXCLUIR, casa)


## Coloca uma ordem na fila, se ela for possível. Devolve se entrou.
func _pedir(tipo: String, casa: Vector2i, destino: Vector2i = SEM_CASA) -> bool:
	var recusa := _recusa_ao_pedir(tipo, casa, destino)
	if recusa != "":
		_hud.mostrar_aviso(recusa)
		return false
	var ordem := {"tipo": tipo, "casa": casa, "marcador": _criar_marcador(casa)}
	if tipo == ACAO_PLANTAR:
		# A semente sai da escolha feita na hora do toque, mesmo que o jogador
		# troque de semente antes de o personagem chegar.
		ordem["cultura"] = _cultura_escolhida
	if tipo == ACAO_MOVER:
		ordem["destino"] = destino
		ordem["marcador_do_destino"] = _criar_marcador(destino)
	_fila.append(ordem)
	# Ordem nova interrompe o passeio livre.
	_marcador_do_destino.visible = false
	_atualizar_interface()
	return true


## Texto do motivo para não aceitar a ordem agora, ou vazio se pode. Leva em
## conta as sementes já comprometidas com ordens que estão na fila.
func _recusa_ao_pedir(tipo: String, casa: Vector2i, destino: Vector2i = SEM_CASA) -> String:
	if _tem_ordem_na_casa(casa):
		return "Essa casa já está na fila."
	match tipo:
		ACAO_TERRA:
			if not _fazenda.dentro_da_area(casa):
				return _texto_da_recusa({"motivo": Farm.RECUSA_FORA_DA_AREA})
			if _fazenda.estado_da_casa(casa) != Farm.Estado.LIVRE:
				return _texto_da_recusa({"motivo": Farm.RECUSA_CASA_OCUPADA})
		ACAO_PLANTAR:
			var plantio := _fazenda.pode_plantar(casa, _cultura_escolhida)
			if not plantio["ok"] and plantio["motivo"] != Farm.RECUSA_SEM_SEMENTE:
				return _texto_da_recusa(plantio)
			if _sementes_livres(_cultura_escolhida) <= 0:
				return _texto_da_recusa({"motivo": Farm.RECUSA_SEM_SEMENTE})
		ACAO_COLHER:
			var colheita := _fazenda.pode_colher(casa, _relogio)
			if not colheita["ok"]:
				return _texto_da_recusa(colheita)
		ACAO_MOVER:
			if _tem_ordem_na_casa(destino):
				return "O destino já está na fila."
			var movimento := _fazenda.pode_mover_tile(casa, destino)
			if not movimento["ok"]:
				return _texto_da_recusa(movimento, tipo)
		ACAO_EXCLUIR:
			var exclusao := _fazenda.pode_remover_tile(casa)
			if not exclusao["ok"]:
				return _texto_da_recusa(exclusao, tipo)
	return ""


func _conduzir_ordem(delta: float) -> void:
	match _fase:
		Fase.PARADO:
			if not _fila.is_empty():
				_ordem = _fila.pop_front()
				_fase = Fase.ANDANDO
				_fazendeiro.direcao_manual = Vector3.ZERO
				_fazendeiro.ir_para(_ponto_de_trabalho(_ordem["casa"]))
		Fase.TRABALHANDO:
			_tempo_da_acao += delta
			_indicador.definir_progresso(_tempo_da_acao / _duracao_da_acao)
			if _tempo_da_acao >= _duracao_da_acao:
				_concluir_ordem()


func _ao_chegar() -> void:
	if _fase != Fase.ANDANDO:
		# Era um passeio livre, e não uma ordem.
		_marcador_do_destino.visible = false
		return
	var tipo := String(_ordem["tipo"])
	var casa: Vector2i = _ordem["casa"]
	# Confere de novo: o estado pode ter mudado durante a caminhada.
	var conferencia := _consultar(_ordem)
	if not conferencia.get("ok", false):
		_hud.mostrar_aviso(_texto_da_recusa(conferencia, tipo))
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
				_animar_terra(casa, true)
				_soltar_poeira(_centro_da_casa(casa))
		ACAO_PLANTAR:
			resultado = _fazenda.plantar(casa, _cultura_da_ordem(_ordem), _relogio)
			if resultado["ok"]:
				_plantou = true
				_mostrar_plantio(casa, _relogio)
		ACAO_COLHER:
			resultado = _fazenda.colher(casa, _relogio)
			if resultado["ok"]:
				_colheu = true
				_mostrar_colheita(casa)
				_hud.mostrar_aviso("Colheu %d de %s." % [int(resultado["quantidade"]), _nome_minusculo(String(resultado["cultura"]))])
		ACAO_MOVER:
			var destino: Vector2i = _ordem["destino"]
			var plantado := _fazenda.estado_da_casa(casa) == Farm.Estado.PLANTADO
			var plantado_em := _fazenda.plantado_em(casa)
			resultado = _fazenda.mover_tile(casa, destino)
			if resultado["ok"]:
				# O tile sai de uma casa e nasce na outra. O que estava
				# plantado vai junto, com o mesmo tempo de crescimento.
				_animar_terra(casa, false)
				_animar_terra(destino, true)
				_soltar_poeira(_centro_da_casa(casa))
				_soltar_poeira(_centro_da_casa(destino))
				_limpar_plantas(casa)
				if plantado:
					_mostrar_plantio(destino, plantado_em)
		ACAO_EXCLUIR:
			resultado = _fazenda.remover_tile(casa)
			if resultado["ok"]:
				_animar_terra(casa, false)
				_soltar_poeira(_centro_da_casa(casa))
				_limpar_plantas(casa)
				_hud.mostrar_aviso("Tile excluído. A casa está livre de novo.")

	if resultado["ok"]:
		_indicador.concluir()
	else:
		_indicador.cancelar()
		_hud.mostrar_aviso(_texto_da_recusa(resultado, tipo))
	_encerrar_ordem()


func _encerrar_ordem() -> void:
	_soltar_marcadores(_ordem)
	_ordem = {}
	_fazendeiro.trabalhando = false
	_fase = Fase.PARADO
	_atualizar_interface()


## Cancela a ação em andamento e esvazia a fila. Nada é aplicado nem cobrado.
func _cancelar_tudo() -> void:
	for ordem in _fila:
		_soltar_marcadores(ordem)
	_fila.clear()
	_soltar_marcadores(_ordem)
	_ordem = {}
	_fazendeiro.parar()
	_indicador.cancelar()
	_fase = Fase.PARADO
	_atualizar_interface()


func _consultar(ordem: Dictionary) -> Dictionary:
	var casa: Vector2i = ordem["casa"]
	match String(ordem["tipo"]):
		ACAO_TERRA:
			return _fazenda.pode_colocar_terra(casa)
		ACAO_PLANTAR:
			return _fazenda.pode_plantar(casa, _cultura_da_ordem(ordem))
		ACAO_COLHER:
			return _fazenda.pode_colher(casa, _relogio)
		ACAO_MOVER:
			return _fazenda.pode_mover_tile(casa, ordem["destino"])
		ACAO_EXCLUIR:
			return _fazenda.pode_remover_tile(casa)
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


## Sementes de uma cultura que ainda não estão prometidas a ordens de plantio na fila.
func _sementes_livres(cultura: String) -> int:
	var total := _fazenda.quantidade_de_sementes(cultura)
	var ordens: Array = _fila.duplicate()
	if not _ordem.is_empty():
		ordens.append(_ordem)
	for ordem: Dictionary in ordens:
		if ordem["tipo"] == ACAO_PLANTAR and _cultura_da_ordem(ordem) == cultura:
			total -= 1
	return total


func _cultura_da_ordem(ordem: Dictionary) -> String:
	return String(ordem.get("cultura", _cultura_escolhida))


func _dados_da_cultura(id: String) -> Dictionary:
	return _culturas.get(id, {})


func _nome_da_cultura(id: String) -> String:
	return String(_dados_da_cultura(id).get("nome", id))


## Nome em minúscula, para o meio da frase: "semente de cenoura".
func _nome_minusculo(id: String) -> String:
	return _nome_da_cultura(id).to_lower()


## "O milho", "A cenoura": artigo de data/culturas.json, no começo da frase.
func _nome_com_artigo(id: String) -> String:
	var artigo := String(_dados_da_cultura(id).get("artigo", "o"))
	return "%s %s" % [artigo.capitalize(), _nome_minusculo(id)]


## Verdadeiro se a casa é a origem ou o destino de alguma ordem pendente.
func _tem_ordem_na_casa(casa: Vector2i) -> bool:
	if _ordem_usa_a_casa(_ordem, casa):
		return true
	for ordem in _fila:
		if _ordem_usa_a_casa(ordem, casa):
			return true
	return false


func _ordem_usa_a_casa(ordem: Dictionary, casa: Vector2i) -> bool:
	if ordem.is_empty():
		return false
	return ordem["casa"] == casa or ordem.get("destino", SEM_CASA) == casa


func _alguma_casa_madura() -> bool:
	for casa in _fazenda.casas_com_terra():
		if _fazenda.esta_madura(casa, _relogio):
			return true
	return false


## `tipo` muda o texto quando o mesmo motivo vale para ações diferentes.
func _texto_da_recusa(resultado: Dictionary, tipo: String = "") -> String:
	match String(resultado.get("motivo", "")):
		Farm.RECUSA_FORA_DA_AREA:
			return "Fora da área jogável."
		Farm.RECUSA_CASA_OCUPADA:
			return "Essa casa já tem terra."
		Farm.RECUSA_SEM_MOEDAS:
			return "Faltam %s." % _moedas_por_extenso(int(resultado.get("falta", 0)))
		Farm.RECUSA_SEM_SEMENTE:
			var nome := _nome_minusculo(_cultura_escolhida)
			if _fazenda.moedas < _fazenda.preco_da_semente(_cultura_escolhida) and _total_colhido() > 0:
				return "Você não tem semente de %s. Venda a colheita e compre na loja." % nome
			return "Você não tem semente de %s. Compre na loja." % nome
		Farm.RECUSA_SEM_COLHEITA:
			return "Você não tem colheita para vender."
		Farm.RECUSA_SEM_TERRA:
			if tipo == ACAO_MOVER:
				return "Aqui não tem tile para mover."
			if tipo == ACAO_EXCLUIR:
				return "Aqui não tem tile para excluir."
			return "Coloque um tile de terra aqui antes de plantar."
		Farm.RECUSA_JA_PLANTADO:
			return "Essa terra já está plantada."
		Farm.RECUSA_NADA_PLANTADO:
			return "Não tem nada plantado aqui."
		Farm.RECUSA_AINDA_CRESCENDO:
			var cultura := String(resultado.get("cultura", ""))
			var quem := _nome_com_artigo(cultura) if cultura != "" else "A planta"
			return "%s ainda está crescendo. Faltam %d s." % [quem, ceili(float(resultado.get("falta", 0.0)))]
	return "Não deu para fazer isso agora."


func _moedas_por_extenso(valor: int) -> String:
	return "1 moeda" if valor == 1 else "%d moedas" % valor


# --- Ferramentas, cursores e interface ---

func _ao_pedir_ferramenta(nome: String) -> void:
	var pedida: Variant = NOMES_DAS_FERRAMENTAS.find_key(nome)
	if pedida == null:
		return
	var ferramenta: Ferramenta = pedida
	# Tocar de novo na ferramenta em uso larga a ferramenta.
	_escolher_ferramenta(Ferramenta.NENHUMA if ferramenta == _ferramenta else ferramenta)


func _escolher_ferramenta(ferramenta: Ferramenta) -> void:
	_ferramenta = ferramenta
	if ferramenta == Ferramenta.PLANTAR and _sementes_livres(_cultura_escolhida) <= 0:
		# Sem semente da escolhida: pula para a primeira cultura que tem.
		for id: String in _culturas:
			if _sementes_livres(id) > 0:
				_escolher_semente(id)
				break
	_origem_do_movimento = SEM_CASA
	# A grade aparece quando a escolha é de casa: colocar e mover.
	_animar_grade(1.0 if ferramenta == Ferramenta.TERRA or ferramenta == Ferramenta.MOVER else 0.0)
	_aplicar_cursor()
	_atualizar_interface()


func _dica_da_ferramenta() -> String:
	match _ferramenta:
		Ferramenta.TERRA:
			return "Toque numa casa livre para colocar um tile de terra."
		Ferramenta.PLANTAR:
			var sementes := _sementes_livres(_cultura_escolhida)
			return "Toque na terra para plantar %s. Sementes: %d." % [_nome_minusculo(_cultura_escolhida), maxi(0, sementes)]
		Ferramenta.MOVER:
			if _origem_do_movimento == SEM_CASA:
				return "Toque no tile que você quer mover."
			return "Agora toque na casa livre para onde ele vai."
		Ferramenta.EXCLUIR:
			return "Toque no tile que você quer excluir. Não tem volta."
	return ""


## Cursores das ferramentas, a partir dos ícones. O de plantar começa com o
## broto e troca para a planta madura quando a foto do modelo 3D fica pronta.
func _preparar_cursores() -> void:
	_cursores["nenhuma"] = _cursor_da_textura(Estilo.icone("ponteiro"), Vector2(0.23, 0.11))
	_cursores["terra"] = _cursor_da_textura(Estilo.icone("pa"), Vector2(0.22, 0.83))
	_cursores["plantar"] = _cursor_da_textura(Estilo.icone("plantar"), Vector2(0.5, 0.84))
	_cursores["mover"] = _cursor_da_textura(Estilo.icone("mover"), Vector2(0.5, 0.5))
	_cursores["excluir"] = _cursor_da_textura(Estilo.icone("excluir"), Vector2(0.5, 0.5))


## `ponta` é o ponto do desenho que marca o clique, de 0 a 1 nos dois eixos.
func _cursor_da_textura(textura: Texture2D, ponta: Vector2) -> Dictionary:
	if textura == null:
		return {}
	var imagem := textura.get_image()
	if imagem == null:
		return {}
	if imagem.is_compressed():
		imagem.decompress()
	imagem.convert(Image.FORMAT_RGBA8)
	imagem.resize(LADO_DO_CURSOR, LADO_DO_CURSOR, Image.INTERPOLATE_LANCZOS)
	return {"textura": ImageTexture.create_from_image(imagem), "ponta": ponta * float(LADO_DO_CURSOR)}


func _cursor_atual() -> Dictionary:
	return _cursores.get(NOMES_DAS_FERRAMENTAS[_ferramenta], {})


func _aplicar_cursor() -> void:
	if _demonstracao:
		return
	var cursor := _cursor_atual()
	if _ferramenta == Ferramenta.NENHUMA or cursor.is_empty():
		# Sem ferramenta, vale a seta do sistema.
		Input.set_custom_mouse_cursor(null)
		return
	Input.set_custom_mouse_cursor(cursor["textura"], Input.CURSOR_ARROW, cursor["ponta"])


## Na gravação não existe mouse: um cursor desenhado acompanha a casa em foco.
func _mostrar_cursor_da_demonstracao() -> void:
	var cursor := _cursor_atual()
	if not _tem_foco or cursor.is_empty() or _hud.tem_janela_aberta():
		_hud.definir_cursor_falso(null)
		return
	var ponto := _camera.unproject_position(_centro_da_casa(_casa_em_foco))
	_hud.definir_cursor_falso(cursor["textura"], ponto, cursor["ponta"])


## Fotografa as fases de cada cultura a partir do modelo 3D: as fotos viram as
## miniaturas da loja, e a da planta madura vira o cursor de plantio.
func _fotografar_culturas(culturas: Dictionary) -> void:
	var fotografo := CropSnapshot.new()
	fotografo.name = "Fotografo"
	add_child(fotografo)
	for id: String in culturas:
		var cultura: Dictionary = culturas[id]
		var fases: Array = cultura.get("fases", [])
		var progressos: Array = []
		for i in fases.size():
			# Cada fase no seu ponto mais crescido.
			var proxima := 1.0
			if i + 1 < fases.size():
				var seguinte: Dictionary = fases[i + 1]
				proxima = float(seguinte.get("inicio", 1.0)) - 0.02
			progressos.append(proxima)
		var fotos := await fotografo.fotografar(cultura, progressos)
		_fotos[id] = fotos
		_hud.loja.definir_miniaturas(id, fotos)
		if id == _cultura_escolhida:
			_atualizar_cursor_de_plantio()
		_atualizar_interface()
	fotografo.queue_free()


## O cursor de plantio é a foto da planta madura da semente escolhida.
func _atualizar_cursor_de_plantio() -> void:
	var madura := _foto_madura(_cultura_escolhida)
	var cursor := _cursor_da_textura(madura, Vector2(0.5, 0.92)) if madura != null else {}
	if cursor.is_empty():
		cursor = _cursor_da_textura(Estilo.icone("plantar"), Vector2(0.5, 0.84))
	_cursores["plantar"] = cursor
	_aplicar_cursor()


func _foto_madura(id: String) -> Texture2D:
	var fotos: Array = _fotos.get(id, [])
	if fotos.is_empty():
		return null
	return fotos[fotos.size() - 1]


## Troca a semente da ferramenta Plantar.
func _escolher_semente(id: String) -> void:
	if not _culturas.has(id) or id == _cultura_escolhida:
		return
	_cultura_escolhida = id
	_atualizar_cursor_de_plantio()
	_atualizar_interface()


func _abrir_loja() -> void:
	_escolher_ferramenta(Ferramenta.NENHUMA)
	_hud.loja.abrir()


func _ao_pedir_compra(cultura: String, quantidade: int) -> void:
	var resultado := _fazenda.comprar_semente(cultura, quantidade)
	if not resultado["ok"]:
		_hud.mostrar_aviso(_texto_da_recusa(resultado))
		return
	_comprou = true
	_hud.loja.fechar()
	# A semente comprada já fica escolhida para plantar.
	_escolher_semente(cultura)
	var nome := "1 semente" if quantidade == 1 else "%d sementes" % quantidade
	_hud.mostrar_aviso("Comprou %s de %s." % [nome, _nome_minusculo(cultura)])
	_atualizar_interface()


## Vende de uma vez toda a colheita guardada, de todas as culturas.
func _ao_pedir_venda() -> void:
	var quantidade := 0
	var valor := 0
	for id: String in _culturas:
		var guardado := _fazenda.quantidade_colhida(id)
		if guardado <= 0:
			continue
		var resultado := _fazenda.vender(id, guardado)
		if resultado["ok"]:
			quantidade += guardado
			valor += int(resultado["valor"])
	if quantidade == 0:
		_hud.mostrar_aviso(_texto_da_recusa({"motivo": Farm.RECUSA_SEM_COLHEITA}))
		return
	_vendeu = true
	_hud.mostrar_aviso("Vendeu %d da colheita por %s." % [quantidade, _moedas_por_extenso(valor)])
	_atualizar_interface()


func _total_colhido() -> int:
	var total := 0
	for id: String in _culturas:
		total += _fazenda.quantidade_colhida(id)
	return total


func _valor_da_colheita() -> int:
	var total := 0
	for id: String in _culturas:
		total += _fazenda.quantidade_colhida(id) * _fazenda.preco_de_venda(id)
	return total


## Uma linha por cultura para o seletor de sementes e a colheita guardada.
func _resumo_das_culturas() -> Array:
	var lista: Array = []
	for id: String in _culturas:
		lista.append({
			"id": id,
			"nome": _nome_da_cultura(id),
			"sementes": maxi(0, _sementes_livres(id)),
			"colhido": _fazenda.quantidade_colhida(id),
			"foto": _foto_madura(id),
		})
	return lista


func _atualizar_interface() -> void:
	_hud.atualizar_recursos(
		_fazenda.moedas,
		_fazenda.quantidade_de_sementes(_cultura_escolhida),
		_total_colhido(),
		_valor_da_colheita()
	)
	_hud.atualizar_culturas(_resumo_das_culturas(), _cultura_escolhida)
	_hud.loja.atualizar_saldo(_fazenda.moedas)
	_hud.atualizar_passos([_fazenda.tiles_colocados > 0, _plantou, _cresceu, _colheu, _vendeu, _comprou])
	_hud.definir_ferramenta(NOMES_DAS_FERRAMENTAS[_ferramenta], _dica_da_ferramenta())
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
	# Tocar no selo de pronto vale como tocar no tile dele.
	for casa: Vector2i in _selos:
		var selo: SeloDeColheita = _selos[casa]
		if is_instance_valid(selo) and not selo.saindo() and not _camera.is_position_behind(selo.global_position):
			if _camera.unproject_position(selo.global_position).distance_to(ponto_da_tela) < 30.0:
				return casa
	var origem := _camera.project_ray_origin(ponto_da_tela)
	var direcao := _camera.project_ray_normal(ponto_da_tela)
	# O milho alto esconde parte da casa de trás. Se o raio passa por um pé já
	# crescido, o toque é nele, e não no chão que aparece atrás.
	var no_alto := _casa_no_plano(origem, direcao, 0.6)
	if _fazenda.estado_da_casa(no_alto) == Farm.Estado.PLANTADO:
		var cultura := _dados_da_cultura(_fazenda.cultura_da_casa(no_alto))
		var duracao := float(cultura.get("tempo_crescimento_s", 15.0))
		# Só vale para planta alta: cenoura e alface não escondem a casa de trás.
		if _altura_madura(cultura) >= 0.9 \
				and CropGrowth.progresso(_fazenda.plantado_em(no_alto), _relogio, duracao) >= 0.6:
			return no_alto
	return _casa_no_plano(origem, direcao, 0.0)


func _altura_madura(cultura: Dictionary) -> float:
	var fases: Array = cultura.get("fases", [])
	if fases.is_empty():
		return 0.0
	var ultima: Dictionary = fases[fases.size() - 1]
	return float(ultima.get("altura_final", 1.0)) * (1.0 - float(ultima.get("enterrar", 0.0)))


func _casa_no_plano(origem: Vector3, direcao: Vector3, altura: float) -> Vector2i:
	if absf(direcao.y) < 0.0001:
		return Vector2i(-1, -1)
	var ponto := origem + direcao * ((altura - origem.y) / direcao.y)
	return Vector2i(floori(ponto.x / _tamanho), floori(ponto.z / _tamanho))


## Ponto do chão embaixo de um ponto da tela.
func _ponto_no_chao(ponto_da_tela: Vector2) -> Vector3:
	var origem := _camera.project_ray_origin(ponto_da_tela)
	var direcao := _camera.project_ray_normal(ponto_da_tela)
	if direcao.y > -0.0001:
		return _fazendeiro.position
	return origem + direcao * (-origem.y / direcao.y)


## Passeio livre: o personagem vai até o ponto, sem ordem na fila.
func _andar_ate(ponto: Vector3) -> void:
	var destino := Vector3(
		clampf(ponto.x, _fazendeiro.limite_minimo.x, _fazendeiro.limite_maximo.x),
		0.0,
		clampf(ponto.z, _fazendeiro.limite_minimo.y, _fazendeiro.limite_maximo.y)
	)
	_marcador_do_destino.position = Vector3(destino.x, 0.035, destino.z)
	_marcador_do_destino.visible = true
	_fazendeiro.ir_para(destino)


## Põe um selo com a foto da cultura acima de cada tile maduro e tira dos que
## não estão mais maduros (colhidos, excluídos, movidos) ou já têm colheita na fila.
func _atualizar_selos() -> void:
	for casa: Vector2i in _selos.keys():
		var selo: SeloDeColheita = _selos[casa]
		if not is_instance_valid(selo):
			_selos.erase(casa)
			continue
		if not _fazenda.esta_madura(casa, _relogio) or _tem_ordem_na_casa(casa):
			selo.sair()
			_selos.erase(casa)
			continue
		# A foto da cultura pode chegar depois do selo: troca a estrela pela foto.
		var id := _fazenda.cultura_da_casa(casa)
		if selo.get_meta("tem_foto", false) == false and _foto_madura(id) != null:
			selo.texture = SeloDeColheita.textura_do_selo(id, _foto_madura(id))
			selo.set_meta("tem_foto", true)
	for casa in _fazenda.casas_com_terra():
		if _selos.has(casa) or not _fazenda.esta_madura(casa, _relogio) or _tem_ordem_na_casa(casa):
			continue
		var id := _fazenda.cultura_da_casa(casa)
		var selo := SeloDeColheita.new()
		selo.name = "Selo_%d_%d" % [casa.x, casa.y]
		_raiz_das_plantas.add_child(selo)
		var altura := _altura_madura(_dados_da_cultura(id)) + 0.55
		selo.configurar(id, _foto_madura(id), _centro_da_casa(casa) + Vector3(0.0, altura, 0.0))
		selo.set_meta("tem_foto", _foto_madura(id) != null)
		_selos[casa] = selo


func _atualizar_fantasma() -> void:
	var mostrar := _tem_foco and not _hud.tem_janela_aberta()
	var cor := COR_FOCO
	var preenchimento := 0.10
	if mostrar:
		var tem_tile := _fazenda.estado_da_casa(_casa_em_foco) != Farm.Estado.LIVRE
		match _ferramenta:
			Ferramenta.TERRA:
				# Tile fantasma: verde onde cabe, vermelho onde não cabe.
				cor = COR_VALIDO if _recusa_ao_pedir(ACAO_TERRA, _casa_em_foco) == "" else COR_INVALIDO
				preenchimento = 0.38
			Ferramenta.PLANTAR:
				cor = COR_VALIDO if _recusa_ao_pedir(ACAO_PLANTAR, _casa_em_foco) == "" else COR_INVALIDO
				preenchimento = 0.30
				mostrar = tem_tile
			Ferramenta.MOVER:
				if _origem_do_movimento == SEM_CASA:
					cor = COR_ORIGEM
					preenchimento = 0.30
					mostrar = tem_tile and not _tem_ordem_na_casa(_casa_em_foco)
				else:
					var cabe := _recusa_ao_pedir(ACAO_MOVER, _origem_do_movimento, _casa_em_foco) == ""
					cor = COR_VALIDO if cabe else COR_INVALIDO
					preenchimento = 0.38
					mostrar = _casa_em_foco != _origem_do_movimento
			Ferramenta.EXCLUIR:
				cor = COR_INVALIDO
				preenchimento = 0.34
				mostrar = tem_tile
			_:
				# Sem ferramenta, só destaca casas em que dá para agir.
				mostrar = tem_tile

	_fantasma.visible = mostrar
	if mostrar:
		var centro := _centro_da_casa(_casa_em_foco)
		_fantasma.position = Vector3(centro.x, 0.04, centro.z)
		_material_do_fantasma.set_shader_parameter("cor", cor)
		_material_do_fantasma.set_shader_parameter("preenchimento", preenchimento)

	_marcador_da_origem.visible = _origem_do_movimento != SEM_CASA
	if _marcador_da_origem.visible:
		var origem := _centro_da_casa(_origem_do_movimento)
		_marcador_da_origem.position = Vector3(origem.x, 0.045, origem.z)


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


func _soltar_marcadores(ordem: Dictionary) -> void:
	for chave: String in ["marcador", "marcador_do_destino"]:
		var marcador: Node3D = ordem.get(chave)
		if marcador != null and is_instance_valid(marcador):
			marcador.queue_free()


func _criar_quadrado(material: Material, lado: float = 0.0) -> MeshInstance3D:
	var plano := PlaneMesh.new()
	plano.size = Vector2.ONE * (lado if lado > 0.0 else _tamanho * 0.94)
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
## que não pise em plantação, dentro da área, do lado da câmera e perto.
func _ponto_de_trabalho(casa: Vector2i) -> Vector3:
	var centro := _centro_da_casa(casa)
	var melhor := centro
	var menor_custo := INF
	var lado_da_camera := _suporte_da_camera.lado_da_camera()
	for lado: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
		var vizinha := casa + lado
		var ponto := centro + Vector3(lado.x, 0.0, lado.y) * (_tamanho * 0.5 + FOLGA_DE_TRABALHO)
		var custo := ponto.distance_to(_fazendeiro.position)
		if not _fazenda.dentro_da_area(vizinha):
			custo += 60.0
		elif _fazenda.estado_da_casa(vizinha) == Farm.Estado.PLANTADO:
			custo += 100.0
		if Vector3(lado.x, 0.0, lado.y).dot(lado_da_camera) < -0.01:
			# Do lado de trás ele ficaria escondido pelo milho.
			custo += 1.5
		if custo < menor_custo:
			menor_custo = custo
			melhor = ponto
	return melhor


## Plantas da casa para a cultura pedida. Se a casa tinha outra cultura, as
## plantas antigas saem e entram as novas, no arranjo da cultura nova.
## Sem cultura, devolve as que existem.
func _plantas_da_casa(casa: Vector2i, id: String = "") -> Array:
	if _plantas.has(casa) and (id == "" or _cultura_das_plantas.get(casa, "") == id):
		return _plantas[casa]
	if _plantas.has(casa):
		for antiga: CropPlant in _plantas[casa]:
			antiga.queue_free()
		_plantas.erase(casa)
		_cultura_das_plantas.erase(casa)
	if id == "":
		return []
	var cultura := _dados_da_cultura(id)
	var por_lado := maxi(1, int(cultura.get("plantas_por_lado", PLANTAS_POR_LADO)))
	var tremor := 0.05 * 3.0 / float(por_lado)
	var lista: Array = []
	var gerador := RandomNumberGenerator.new()
	gerador.seed = hash(casa)
	for linha in por_lado:
		for coluna in por_lado:
			var planta := CropPlant.new()
			planta.name = "%s_%d_%d_%d_%d" % [id.capitalize(), casa.x, casa.y, linha, coluna]
			planta.position = Vector3(
				(casa.x + (coluna + 0.5) / float(por_lado)) * _tamanho
						+ gerador.randf_range(-tremor, tremor),
				0.0,
				(casa.y + (linha + 0.5) / float(por_lado)) * _tamanho
			)
			planta.rotation.y = gerador.randf_range(0.0, TAU)
			planta.configurar(cultura)
			_raiz_das_plantas.add_child(planta)
			lista.append(planta)
	_plantas[casa] = lista
	_cultura_das_plantas[casa] = id
	return lista


## As mudas aparecem em onda, todas com o mesmo instante de plantio da
## regra. O instante pode estar no passado: é o caso do tile que foi movido.
func _mostrar_plantio(casa: Vector2i, plantado_em: float) -> void:
	var lista := _plantas_da_casa(casa, _fazenda.cultura_da_casa(casa))
	for i in lista.size():
		var planta: CropPlant = lista[i]
		planta.limpar()
		get_tree().create_timer(float(i) * 0.05).timeout.connect(planta.plantar.bind(plantado_em))


## Tira as plantas da casa na hora, sem colheita.
func _limpar_plantas(casa: Vector2i) -> void:
	if not _plantas.has(casa):
		return
	for planta: CropPlant in _plantas[casa]:
		planta.limpar()


func _mostrar_colheita(casa: Vector2i) -> void:
	var lista := _plantas_da_casa(casa)
	for i in lista.size():
		get_tree().create_timer(float(i) * 0.04).timeout.connect(_colher_planta.bind(lista[i]))


func _colher_planta(planta: CropPlant) -> void:
	if not planta.colher():
		planta.limpar()


## A terra aparece ou some aos poucos, em vez de trocar de uma vez.
func _animar_terra(casa: Vector2i, entrando: bool) -> void:
	var de := 0.0 if entrando else 1.0
	var tween := create_tween()
	tween.tween_method(func(valor: float) -> void: _pintar_casa(casa, valor), de, 1.0 - de, 0.35) \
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
	# Linhas da grade, visíveis só quando a ferramenta pede a escolha de uma casa.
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

	# Tile escolhido na ferramenta Mover, enquanto espera o destino.
	var material_da_origem := ShaderMaterial.new()
	material_da_origem.shader = SHADER_MARCADOR
	material_da_origem.set_shader_parameter("cor", COR_ORIGEM)
	material_da_origem.set_shader_parameter("preenchimento", 0.34)
	_marcador_da_origem = _criar_quadrado(material_da_origem)
	_marcador_da_origem.name = "OrigemDoMovimento"
	_marcador_da_origem.visible = false
	add_child(_marcador_da_origem)

	# Ponto para onde o personagem vai no passeio livre.
	var material_do_destino := ShaderMaterial.new()
	material_do_destino.shader = SHADER_MARCADOR
	material_do_destino.set_shader_parameter("cor", COR_FOCO)
	material_do_destino.set_shader_parameter("preenchimento", 0.45)
	_marcador_do_destino = _criar_quadrado(material_do_destino, 0.5)
	_marcador_do_destino.name = "DestinoDoPasseio"
	_marcador_do_destino.visible = false
	add_child(_marcador_do_destino)

	_raiz_das_plantas = Node3D.new()
	_raiz_das_plantas.name = "Plantas"
	add_child(_raiz_das_plantas)


## Câmera em órbita. Começa com a área jogável inteira no quadro.
func _montar_camera() -> void:
	var lado := _lado_da_area()
	_suporte_da_camera = CameraRig.new()
	_suporte_da_camera.name = "SuporteDaCamera"
	_suporte_da_camera.seguir = _fazendeiro
	add_child(_suporte_da_camera)
	_suporte_da_camera.configurar(Vector3(lado.x * 0.5, 0.0, lado.y * 0.5), maxf(lado.x, lado.y))
	_camera = _suporte_da_camera.camera
	_camera.make_current()


func _montar_fazendeiro() -> void:
	var personagem: Dictionary = _config.get("personagem", {})
	_fazendeiro = Farmer.new()
	_fazendeiro.name = "Fazendeiro"
	_fazendeiro.velocidade = float(personagem.get("velocidade_m_s", 3.0))
	var lado := _lado_da_area()
	_fazendeiro.position = Vector3(lado.x * 0.5 + _tamanho * 0.5, 0.0, lado.y * 0.5 + _tamanho * 0.5)
	_fazendeiro.rotation.y = deg_to_rad(45.0)
	# Ele anda livre até perto da cerca, e não passa dela.
	var folga := maxf(0.0, FOLGA_DA_CERCA - FOLGA_DO_PASSEIO)
	_fazendeiro.limite_minimo = Vector2(-folga, -folga)
	_fazendeiro.limite_maximo = lado + Vector2(folga, folga)
	_fazendeiro.chegou.connect(_ao_chegar)
	add_child(_fazendeiro)


func _montar_interface(culturas: Dictionary) -> void:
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
	_hud.pediu_ferramenta.connect(_ao_pedir_ferramenta)
	_hud.pediu_semente.connect(_escolher_semente)
	_hud.pediu_loja.connect(_abrir_loja)
	_hud.pediu_venda.connect(_ao_pedir_venda)
	_hud.pediu_cancelar.connect(_cancelar_tudo)
	_hud.pediu_camera.connect(_ao_pedir_camera)
	_hud.respondeu_confirmacao.connect(_ao_responder_confirmacao)
	_hud.loja.pediu_compra.connect(_ao_pedir_compra)

	var dados_da_loja := _carregar_json(CAMINHO_LOJA)
	_hud.loja.configurar(dados_da_loja, _itens_da_loja(dados_da_loja, culturas))


## Junta a vitrine (data/loja.json) com as regras (data/culturas.json). Só a
## cultura que existe nas regras fica à venda; as outras aparecem como "Em breve".
func _itens_da_loja(dados_da_loja: Dictionary, culturas: Dictionary) -> Array:
	var itens: Array = []
	var sementes: Array = dados_da_loja.get("sementes", [])
	for semente: Dictionary in sementes:
		var item := semente.duplicate()
		var id := String(item.get("id", ""))
		item["disponivel"] = culturas.has(id)
		if culturas.has(id):
			var cultura: Dictionary = culturas[id]
			item["nome"] = String(cultura.get("nome", item.get("nome", id)))
			item["preco"] = _fazenda.preco_da_semente(id)
			item["tempo_s"] = float(cultura.get("tempo_crescimento_s", 0.0))
			item["colheita"] = int(cultura.get("colheita_por_tile", 0))
			var nomes: Array = []
			var fases: Array = cultura.get("fases", [])
			for fase: Dictionary in fases:
				nomes.append(String(fase.get("nome", "")))
			item["fases"] = nomes
		itens.append(item)
	return itens


# --- Demonstração ---

## Roteiro para gravar: três tiles onde o "jogador" escolhe, compra na loja,
## plantio, câmera e passeio enquanto o milho cresce, um tile movido com o que
## estava plantado, colheita e um tile excluído com confirmação.
func _rodar_demonstracao() -> void:
	var casas: Array[Vector2i] = [Vector2i(2, 2), Vector2i(3, 2), Vector2i(1, 4)]
	var destino := Vector2i(4, 4)

	await _esperar(1.5)
	_escolher_ferramenta(Ferramenta.TERRA)
	await _esperar(0.8)
	for casa in casas:
		await _focar(casa, 0.6)
		_pedir(ACAO_TERRA, casa)
	# Mostra o fantasma vermelho numa casa que já está na fila.
	await _focar(casas[1], 0.8)
	_tem_foco = false
	await _esperar_ficar_livre()
	_escolher_ferramenta(Ferramenta.NENHUMA)

	await _esperar(0.6)
	_abrir_loja()
	await _esperar(1.8)
	for i in 2:
		_hud.loja.definir_quantidade(_hud.loja.quantidade() + 1)
		await _esperar(0.5)
	await _esperar(0.9)
	_hud.loja.confirmar_compra()

	await _esperar(1.0)
	_escolher_ferramenta(Ferramenta.PLANTAR)
	await _esperar(0.6)
	for casa in casas:
		await _focar(casa, 0.5)
		_pedir(ACAO_PLANTAR, casa)
	_tem_foco = false
	await _esperar_ficar_livre()
	_escolher_ferramenta(Ferramenta.NENHUMA)

	# Enquanto cresce: gira, inclina, aproxima e passeia com o personagem.
	await _esperar(0.4)
	_suporte_da_camera.girar(deg_to_rad(60.0))
	await _esperar(1.2)
	_suporte_da_camera.inclinar(deg_to_rad(-18.0))
	await _esperar(1.0)
	_suporte_da_camera.aproximar(0.45)
	await _esperar(1.0)
	_entrada_da_demonstracao = Vector2(1.0, 0.0)
	await _esperar(1.3)
	_entrada_da_demonstracao = Vector2(0.0, 1.0)
	await _esperar(1.0)
	_entrada_da_demonstracao = Vector2.ZERO
	await _esperar(0.4)
	_suporte_da_camera.centralizar()
	await _esperar(1.4)

	# Mover: o tile vai para outra casa com o milho que já estava crescendo.
	_escolher_ferramenta(Ferramenta.MOVER)
	await _focar(casas[2], 0.9)
	_ao_tocar_para_mover()
	await _focar(destino, 1.0)
	_ao_tocar_para_mover()
	_tem_foco = false
	await _esperar_ficar_livre()
	_escolher_ferramenta(Ferramenta.NENHUMA)
	casas[2] = destino

	# Espera crescer: todas as casas maduras.
	while not casas.all(func(casa: Vector2i) -> bool: return _fazenda.esta_madura(casa, _relogio)):
		await get_tree().process_frame
	await _esperar(1.2)
	for casa: Vector2i in [casas[0], casas[1]]:
		await _focar(casa, 0.5)
		_pedir(ACAO_COLHER, casa)
	_tem_foco = false
	await _esperar_ficar_livre()

	# Vender: o milho colhido vira moedas.
	await _esperar(1.2)
	_ao_pedir_venda()
	await _esperar(1.6)

	# Excluir: o tile que sobrou, ainda com milho, some de vez.
	await _esperar(0.5)
	_escolher_ferramenta(Ferramenta.EXCLUIR)
	await _focar(casas[2], 0.9)
	_ao_tocar_para_excluir()
	await _esperar(2.4)
	_hud.responder_confirmacao(true)
	_tem_foco = false
	await _esperar_ficar_livre()
	_escolher_ferramenta(Ferramenta.NENHUMA)


## Leva o "mouse" da demonstração até a casa e espera.
func _focar(casa: Vector2i, segundos: float) -> void:
	_casa_em_foco = casa
	_tem_foco = true
	await _esperar(segundos)


func _esperar(segundos: float) -> void:
	await get_tree().create_timer(segundos).timeout


func _esperar_ficar_livre() -> void:
	while _ocupado():
		await get_tree().process_frame
