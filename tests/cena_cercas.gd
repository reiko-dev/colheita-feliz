extends SceneTree
## Teste das cercas na cena, contra o servidor de mentira: comprar na aba
## Decoração, pôr com a compra contínua, encaixe com poste dividido, girar,
## mover, guardar, o caminho do fazendeiro respeitando a cerca e a
## fazenda do aparelho igual à do servidor.
##
## Uso, depois de importar o projeto uma vez:
##   godot --headless --path . -s tests/cena_cercas.gd
## Com `-- --fotos=<pasta>` (e sem --headless) salva uma captura de cada etapa.
## Sai com código 1 se alguma verificação falhar.

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://teste_cena_cercas.json"
const FILA := "user://teste_cena_cercas_fila.json"
## Moedas da conta do teste: bastam para todas as compras do roteiro, seja qual
## for o preço em data/. Os valores conferidos saem de data/, não daqui.
const MOEDAS_DA_CONTA := 5000000

var _total := 0
var _falhas := 0
var _fotos := ""
var _cena: Node
var _servidor: ServidorFalso
var _config: Dictionary
var _culturas: Dictionary


func _init() -> void:
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--fotos="):
			_fotos = argumento.trim_prefix("--fotos=")
	_config = Regras.jogo()
	_culturas = Regras.culturas()
	_apagar_arquivos()
	_rodar()


func _conferir(condicao: bool, descricao: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		printerr("FALHOU: %s" % descricao)


func _apagar_arquivos() -> void:
	LocalSaveRepository.new(SAVE).apagar()
	if FileAccess.file_exists(FILA):
		DirAccess.remove_absolute(FILA)


func _esperar(segundos: float) -> void:
	await create_timer(segundos).timeout


func _ate(condicao: Callable, limite_s: float = 40.0) -> bool:
	var limite := Time.get_ticks_msec() + int(limite_s * 1000.0)
	while not condicao.call() and Time.get_ticks_msec() < limite:
		await process_frame
	return condicao.call()


func _foto(nome: String) -> void:
	if _fotos == "":
		return
	await _esperar(0.6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_fotos, nome])


func _abrir() -> void:
	_cena = (load(CENA) as PackedScene).instantiate()
	_cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE, "--fila=" + FILA]))
	_cena.set_meta("servidor_de_teste", _servidor)
	root.add_child(_cena)
	await process_frame
	await process_frame
	var sinc: Sincronizador = _cena.get("_sinc")
	if sinc != null:
		sinc.espera_para_juntar = 0.05
		sinc.espera_inicial = 0.1
		sinc.espera_maxima = 0.2
	await _esperar(0.3)


func _fechar() -> void:
	_cena.call("_salvar")
	_cena.queue_free()
	await _esperar(0.2)


func _fazenda() -> Farm:
	return _cena.get("_fazenda")


func _hud() -> FarmHud:
	return _cena.get("_hud")


func _sinc() -> Sincronizador:
	return _cena.get("_sinc")


func _iguais() -> bool:
	return Operacoes.resumo(_fazenda().para_dicionario()) == Operacoes.resumo(_servidor.fazenda.para_dicionario())


func _tudo_enviado() -> bool:
	return await _ate(func() -> bool: return _sinc() != null and not _cena.call("_ocupado") and _sinc().entrou and _sinc().pendentes() == 0)


## Toque com a cerca na mão no meio da peça que começa no nó e segue o eixo.
func _tocar_com_cerca(chave: Vector3i) -> void:
	var meio := Vector2(chave.x, chave.y) + (Vector2(2, 0) if chave.z == 0 else Vector2(0, 2))
	var alvo := Vector3(meio.x * 0.5, 0.0, meio.y * 0.5)
	var camera: Camera3D = _cena.get("_camera")
	var ponto := camera.unproject_position(alvo)
	_cena.call("_atualizar_foco", ponto)
	_cena.call("_ao_tocar", ponto)


func _no_mundo() -> CercasDoTerreno:
	return _cena.get("_cercas_no_mundo")


func _rodar() -> void:
	_servidor = ServidorFalso.new(_config, _culturas)
	root.add_child(_servidor)
	var inicial := _servidor.fazenda.para_dicionario()
	inicial["nivel"] = 3
	inicial["moedas"] = MOEDAS_DA_CONTA
	_servidor.fazenda.carregar(inicial)
	_servidor.revisao = 1
	_servidor.save_local_migrado = true
	await _abrir()
	_conferir(await _tudo_enviado(), "entra no servidor")
	var fazenda := _fazenda()
	var hud := _hud()
	var preco := int(fazenda.dados_do_objeto("cerca_branca")["moedas"])
	var xp := int(fazenda.dados_do_objeto("cerca_branca")["xp"])

	# 1. A aba Cercas vende a branca.
	_cena.call("_abrir_loja")
	var decoracao: Array = hud.loja.ids_da_aba("Decoração")
	for modelo in ["branca", "preta", "azul", "verde", "rosa", "madeira", "concreto", "pequena"]:
		_conferir(decoracao.has("cerca_" + modelo), "a aba Decoração vende a cerca %s" % modelo)
		var dados := fazenda.dados_do_objeto("cerca_" + modelo)
		_conferir(String(fazenda.regras_da_cerca("cerca_" + modelo)["conexao"]) == modelo, "a cerca %s só encaixa no próprio modelo" % modelo)
		_conferir(ResourceLoader.exists(String(dados.get("modelo", ""))), "a cerca %s tem o modelo 3D" % modelo)
		_conferir(is_equal_approx(float(dados.get("altura", 0.0)), ModeloDeCerca.altura_de(modelo)), "a altura da cerca %s bate com o modelo" % modelo)
	var moedas := fazenda.moedas
	var xp_antes := fazenda.xp
	hud.loja.mostrar_aba("Decoração")
	hud.loja.selecionar("cerca_branca")
	hud.loja.confirmar_compra()
	_conferir(fazenda.moedas == moedas - preco, "a compra cobra o preço da cerca")
	_conferir(fazenda.xp == xp_antes + xp or fazenda.nivel > 3, "a compra dá o XP da cerca")
	_conferir(fazenda.quantos_guardados("cerca_branca") == 1, "a cerca comprada fica guardada")
	hud.loja.fechar()
	await _esperar(0.2)

	# 2. Pôr: a primeira sai dos guardados; a segunda é comprada no toque.
	_cena.call("_por_na_mao", "cerca_branca", 0, Vector2i(-9999, -9999))
	await process_frame
	_tocar_com_cerca(Vector3i(0, 8, 0))
	await _esperar(0.2)
	_conferir(fazenda.cerca_em(Vector3i(0, 8, 0)) == "cerca_branca", "põe a cerca na aresta tocada")
	_conferir(not (_cena.get("_na_mao") as Dictionary).is_empty(), "a cerca continua na mão (posicionamento contínuo)")
	moedas = fazenda.moedas
	_tocar_com_cerca(Vector3i(4, 8, 0))
	await _esperar(0.2)
	_conferir(fazenda.cerca_em(Vector3i(4, 8, 0)) == "cerca_branca", "sem cerca guardada, o toque compra e põe")
	_conferir(fazenda.moedas == moedas - preco, "a compra contínua cobra uma peça por toque")
	_conferir(_no_mundo().postes_desenhados() == 9, "duas peças em linha dividem o poste da emenda (9 postes)")
	_tocar_com_cerca(Vector3i(2, 8, 0))
	await _esperar(0.2)
	_conferir(fazenda.cercas().size() == 2, "não põe por cima de outra cerca")
	await _foto("01-reta")

	# 3. Girar e fazer um T no nó do meio.
	_cena.call("_ao_pedir_girar")
	_tocar_com_cerca(Vector3i(4, 8, 1))
	await _esperar(0.2)
	_conferir(fazenda.cerca_em(Vector3i(4, 8, 1)) == "cerca_branca", "girada, a cerca fica na vertical")
	_conferir(_no_mundo().postes_desenhados() == 13, "o T divide o poste do nó (13 postes)")
	_cena.call("_sair_da_edicao")
	await process_frame
	_conferir((_cena.get("_na_mao") as Dictionary).is_empty(), "Pronto larga a cerca")
	_conferir(await _tudo_enviado(), "as cercas sobem para o servidor")
	_conferir(_servidor.fazenda.cercas().size() == 3, "o servidor tem as 3 cercas")
	_conferir(_iguais(), "aparelho e servidor iguais depois de pôr")

	# 4. Mover: pega a do T e leva para outro lugar.
	_cena.call("_por_na_mao", "cerca_branca", 1, Vector2i(-9999, -9999), false, Vector3i(4, 8, 1))
	await process_frame
	_tocar_com_cerca(Vector3i(12, 12, 1))
	await _esperar(0.2)
	_conferir(fazenda.cerca_em(Vector3i(4, 8, 1)) == "" and fazenda.cerca_em(Vector3i(12, 12, 1)) == "cerca_branca", "move a cerca")
	_conferir((_cena.get("_na_mao") as Dictionary).is_empty(), "depois de mover, a mão fica vazia")
	_conferir(_no_mundo().postes_desenhados() == 14, "sem o T, o nó do meio volta a ser emenda (9 + 5 postes)")

	# 5. Guardar.
	var guardadas := fazenda.quantos_guardados("cerca_branca")
	_cena.call("_guardar_cerca", Vector3i(12, 12, 1))
	await _esperar(0.2)
	_conferir(fazenda.cerca_em(Vector3i(12, 12, 1)) == "", "guarda a cerca")
	_conferir(fazenda.quantos_guardados("cerca_branca") == guardadas + 1, "a cerca guardada volta para o depósito")
	_conferir(await _tudo_enviado(), "mover e guardar sobem")
	_conferir(_iguais(), "aparelho e servidor iguais depois de mover e guardar")

	# 6. Caminho: cercado por 4 peças, o fazendeiro não atravessa a cerca.
	for chave in [Vector3i(8, 16, 0), Vector3i(8, 20, 0), Vector3i(12, 16, 1)]:
		fazenda.comprar_objeto("cerca_branca")
		fazenda.colocar_cerca("cerca_branca", Vector2i(chave.x, chave.y), chave.z)
	fazenda.comprar_objeto("cerca_branca")
	fazenda.colocar_cerca("cerca_branca", Vector2i(8, 16), 1)
	_cena.call("_sincronizar_objetos")
	var fazendeiro := _cena.get("_fazendeiro") as Node3D
	fazendeiro.position = Vector3(1.0, 0.0, 10.5)
	var destino := Vector3(5.0, 0.0, 9.0)
	var caminho: Array[Vector3] = _cena.call("_caminho_ate", destino, Vector2i(10, 18))
	var arestas := fazenda.arestas_que_barram()
	var cruzou := false
	var antes := fazendeiro.position
	for ponto in caminho:
		if Caminho.reta_cruza_cerca(antes, ponto, 0.5, arestas):
			cruzou = true
		antes = ponto
	_conferir(not caminho.is_empty(), "acha um caminho até a beira do cercado")
	_conferir(not cruzou, "o caminho não atravessa a cerca")
	_conferir(fazenda.pode_colocar_terra(Vector2i(8, 18))["ok"] == false, "canteiro não nasce cortado por cerca")
	_conferir(fazenda.pode_colocar_terra(Vector2i(8, 16))["ok"], "canteiro cabe dentro do cercado")

	await _fechar()
	print("%d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)
