extends SceneTree
## Teste da verba de teste nas Opções, contra o servidor de mentira: a seção
## só aparece para testador, e o botão traz 1 milhão de moedas (e Gemas, e um
## nível) pelo servidor.
##
## Uso, depois de importar o projeto uma vez:
##   godot --headless --path . -s tests/cena_verba_de_teste.gd
## Com `-- --fotos=<pasta>` (e sem --headless) salva capturas.
## Sai com código 1 se alguma verificação falhar.

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://teste_cena_verba.json"
const FILA := "user://teste_cena_verba_fila.json"

var _total := 0
var _falhas := 0
var _fotos := ""
var _cena: Node
var _servidor: ServidorFalso


func _init() -> void:
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--fotos="):
			_fotos = argumento.trim_prefix("--fotos=")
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


func _ate(condicao: Callable, limite_s: float = 20.0) -> bool:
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


func _abrir(com_servidor: bool) -> void:
	_cena = (load(CENA) as PackedScene).instantiate()
	_cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE, "--fila=" + FILA]))
	if com_servidor:
		_cena.set_meta("servidor_de_teste", _servidor)
	root.add_child(_cena)
	await process_frame
	await process_frame
	var sinc: Sincronizador = _cena.get("_sinc")
	if sinc != null:
		sinc.espera_para_juntar = 0.05
		sinc.espera_inicial = 0.1
		sinc.espera_maxima = 0.2
		sinc.intervalo_de_conferencia = 0.2
	await _esperar(0.3)


func _fechar() -> void:
	_cena.call("_salvar")
	_cena.queue_free()
	await _esperar(0.2)


func _fazenda() -> Farm:
	return _cena.get("_fazenda")


func _hud() -> FarmHud:
	return _cena.get("_hud")


func _abrir_opcoes() -> void:
	_hud().opcoes.fechar()
	_cena.call("_abrir_opcoes")
	# A pergunta ao servidor leva alguns quadros.
	await _esperar(0.3)


func _rodar() -> void:
	# O saldo grande cabe na pílula do HUD.
	for caso: Array in [[40, "40"], [12345, "12.345"], [999999, "999.999"], [1000040, "1,00 mi"], [1259000, "1,25 mi"], [3400000000, "3.400 mi"]]:
		_conferir(Textos.numero_curto(int(caso[0])) == String(caso[1]), "%d aparece como %s (veio %s)" % [caso[0], caso[1], Textos.numero_curto(int(caso[0]))])

	# Sem servidor: a seção não existe para ninguém.
	await _abrir(false)
	await _abrir_opcoes()
	_conferir(not _hud().opcoes.testes_visiveis(), "sem servidor, a seção de testes fica escondida")
	await _fechar()
	_apagar_arquivos()

	_servidor = ServidorFalso.new(Regras.jogo(), Regras.culturas())
	root.add_child(_servidor)

	# Jogador comum: nada aparece.
	await _abrir(true)
	await _ate(func() -> bool: return (_cena.get("_sinc") as Sincronizador).entrou)
	await _abrir_opcoes()
	_conferir(_servidor.chamadas.has("sou_testador"), "as Opções perguntam ao servidor se a conta é testadora")
	_conferir(not _hud().opcoes.testes_visiveis(), "para jogador comum a seção de testes fica escondida")

	# Testador: aparece, e o botão traz o dinheiro pelo servidor.
	_servidor.testador = true
	await _abrir_opcoes()
	_conferir(_hud().opcoes.testes_visiveis(), "para testador a seção de testes aparece")
	await _foto("01-opcoes-com-testes")
	var antes := _fazenda().moedas
	_hud().opcoes.botao_de_teste("moedas").pressed.emit()
	var chegou := await _ate(func() -> bool: return _fazenda().moedas == antes + 1000000)
	_conferir(chegou, "o botão traz 1 milhão de moedas (veio %d)" % (_fazenda().moedas - antes))
	_conferir(_servidor.chamadas.has("verba_de_teste"), "o dinheiro passa pelo servidor")
	_conferir(_servidor.fazenda.moedas == _fazenda().moedas, "jogo e servidor ficam com o mesmo saldo")
	await _foto("02-milhao-recebido")

	var gemas := _fazenda().gemas
	_hud().opcoes.botao_de_teste("gemas").pressed.emit()
	_conferir(await _ate(func() -> bool: return _fazenda().gemas == gemas + 10000), "o botão de Gemas traz 10 mil Gemas")

	# Se o servidor tirar a liberação, o botão some na próxima recusa.
	_servidor.testador = false
	antes = _fazenda().moedas
	_hud().opcoes.botao_de_teste("moedas").pressed.emit()
	await _esperar(0.5)
	_conferir(_fazenda().moedas == antes, "conta que saiu da lista não ganha nada")
	_conferir(not _hud().opcoes.testes_visiveis(), "e a seção de testes some")
	await _fechar()
	_apagar_arquivos()

	print("%d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)
