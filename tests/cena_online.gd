extends SceneTree
## Teste da cena do quintal ligada a um servidor de mentira: as ações sobem,
## o jogo segue sem rede e se acerta quando ela volta, a fazenda do servidor
## vence quando há diferença, e o save de antes da conta sobe uma vez.
##
## Uso, depois de importar o projeto uma vez:
##   godot --headless --path . -s tests/cena_online.gd
## Sai com código 1 se alguma verificação falhar.

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://teste_cena_online.json"
const FILA := "user://teste_cena_online_fila.json"

var _total := 0
var _falhas := 0
var _config: Dictionary = {}
var _culturas: Dictionary = {}
var _cena: Node
var _servidor: ServidorFalso


func _init() -> void:
	_config = Regras.jogo()
	_culturas = JSON.parse_string(FileAccess.get_file_as_string("res://data/culturas.json"))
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


func _novo_servidor() -> ServidorFalso:
	var servidor := ServidorFalso.new(_config, _culturas)
	root.add_child(servidor)
	return servidor


## Abre a cena. Com `servidor`, ela joga online contra ele; sem, só no aparelho.
func _abrir(servidor: ServidorFalso = null) -> void:
	_cena = (load(CENA) as PackedScene).instantiate()
	_cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE, "--fila=" + FILA]))
	if servidor != null:
		_cena.set_meta("servidor_de_teste", servidor)
	root.add_child(_cena)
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


func _sinc() -> Sincronizador:
	return _cena.get("_sinc")


func _iguais() -> bool:
	return Operacoes.resumo(_fazenda().para_dicionario()) == Operacoes.resumo(_servidor.fazenda.para_dicionario())


## O personagem cumpriu tudo e o servidor já recebeu.
func _tudo_enviado() -> bool:
	return await _ate(func() -> bool: return not _cena.call("_ocupado") and _sinc().entrou and _sinc().pendentes() == 0)


func _rodar() -> void:
	await process_frame
	await _testar_jogo_online()
	await _testar_migracao_do_save()
	await _testar_conta_que_nunca_respondeu()
	_apagar_arquivos()
	print("%d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)


func _testar_jogo_online() -> void:
	_apagar_arquivos()
	_servidor = _novo_servidor()
	await _abrir(_servidor)
	var hud: FarmHud = _cena.get("_hud")
	_conferir(_sinc() != null, "com servidor a cena joga online")
	_conferir(await _ate(func() -> bool: return _sinc().entrou), "a cena entra no servidor")
	_conferir(hud.texto_da_conexao() == "", "conectado não mostra aviso de conexão")

	# 1. Preparar e plantar: o servidor recebe as mesmas ações.
	var casas: Array[Vector2i] = [Vector2i(8, 8), Vector2i(12, 8)]
	for casa in casas:
		_conferir(_cena.call("_pedir", "colocar_terra", casa), "aceita preparar %s" % casa)
	_conferir(await _tudo_enviado(), "as terras chegam ao servidor")
	for casa in casas:
		_conferir(_cena.call("_pedir", "plantar", casa), "aceita plantar em %s" % casa)
	_conferir(await _tudo_enviado(), "os plantios chegam ao servidor")
	_conferir(_servidor.aplicadas.size() == 4, "o servidor aplicou as quatro ações")
	_conferir(_iguais(), "aparelho e servidor iguais depois de plantar")
	var no_servidor := _servidor.fazenda.plantado_em(casas[0])
	_conferir(await _ate(func() -> bool: return absf(_fazenda().plantado_em(casas[0]) - no_servidor) < 0.001, 3.0), "o instante do plantio passa a ser o do servidor")
	_conferir((_cena.get("_fazendeiro") as Node3D) != null and _fazenda().estado_da_casa(casas[0]) == Farm.Estado.PLANTADO, "a planta continua lá depois do acerto")

	# 2. Feirinha: escolher a semente não é operação (não há compra); cada
	# plantio acima já pagou a semente nos dois lados.
	var aplicadas_antes := _servidor.aplicadas.size()
	_cena.call("_ao_pedir_compra", "milho", 2)
	_conferir(await _tudo_enviado(), "nada fica esperando depois de escolher a semente")
	_conferir(_servidor.aplicadas.size() == aplicadas_antes, "escolher a semente não manda nada ao servidor")
	_conferir(_iguais() and _servidor.fazenda.quantidade_de_sementes("milho") == 0, "os plantios pagos deixam os dois lados iguais")

	# 3. Mover o celeiro e um tile, e excluir um tile.
	var canto := Vector2i(0, 16)
	_cena.set("_movendo_deposito", true)
	_cena.set("_tem_foco", true)
	# O celeiro (8 x 8 unidades) fica centrado no ponto apontado.
	_cena.set("_ponto_em_foco", (Vector2(canto) + Vector2(4.0, 4.0)) * 0.5)
	_cena.call("_ao_tocar_para_mover_o_deposito")
	_conferir(_fazenda().retangulo_do_deposito().position == canto, "o celeiro muda de lugar no aparelho")
	_conferir(_cena.call("_pedir", "colocar_terra", Vector2i(4, 4)), "prepara mais um tile")
	_conferir(await _tudo_enviado(), "celeiro e tile chegam ao servidor")
	_conferir(_cena.call("_pedir", "mover", Vector2i(4, 4), Vector2i(4, 8)), "aceita mover o tile")
	_conferir(await _tudo_enviado(), "o movimento chega ao servidor")
	_conferir(_cena.call("_pedir", "excluir", Vector2i(4, 8)), "aceita excluir o tile")
	_conferir(await _tudo_enviado(), "a exclusão chega ao servidor")
	_conferir(_servidor.fazenda.retangulo_do_deposito().position == canto, "o celeiro mudou no servidor")
	_conferir(_servidor.fazenda.estado_da_casa(Vector2i(4, 8)) == Farm.Estado.LIVRE, "o tile movido e excluído sumiu no servidor")
	_conferir(_iguais(), "aparelho e servidor iguais depois de mover e excluir")

	# 4. Sem rede: o jogo segue, o HUD avisa e nada se perde.
	_servidor.fora_do_ar = true
	_conferir(_cena.call("_pedir", "colocar_terra", Vector2i(16, 8)), "sem rede ainda aceita preparar terra")
	_conferir(_cena.call("_pedir", "colocar_terra", Vector2i(20, 8)), "e outra terra")
	_conferir(await _ate(func() -> bool: return not _cena.call("_ocupado") and not _sinc().conectado), "percebe a falta de rede")
	_conferir(_sinc().pendentes() == 2, "duas ações esperando")
	_conferir(hud.texto_da_conexao() != "", "o HUD avisa que está sem conexão")
	_conferir(_fazenda().estado_da_casa(Vector2i(16, 8)) == Farm.Estado.TERRA, "a terra aparece no aparelho mesmo sem rede")

	# 5. Fecha o jogo sem rede e abre com rede: a fila sobe.
	await _fechar()
	_servidor.fora_do_ar = false
	await _abrir(_servidor)
	hud = _cena.get("_hud")
	_conferir(_fazenda().estado_da_casa(Vector2i(16, 8)) == Farm.Estado.TERRA, "o save do aparelho traz o que foi feito sem rede")
	_conferir(await _tudo_enviado(), "na abertura seguinte a fila sobe")
	_conferir(not _servidor.chamadas.has("migrar_save_local"), "save que já passou pelo servidor não migra")
	_conferir(_iguais(), "aparelho e servidor iguais depois de voltar a rede")
	_conferir(hud.texto_da_conexao() == "", "o aviso de conexão some")

	# 6. O servidor mudou por fora (amigo, outro aparelho): a cena adota.
	_servidor.fazenda.moedas += 25
	_servidor.fazenda.colocar_terra(Vector2i(20, 20))
	_servidor.fazenda.remover_tile(Vector2i(16, 8))
	_servidor.revisao += 1
	_sinc().conferir_agora()
	_conferir(await _ate(func() -> bool: return _iguais()), "a cena adota a fazenda do servidor")
	_conferir(_fazenda().estado_da_casa(Vector2i(20, 20)) == Farm.Estado.TERRA, "tile novo do servidor aparece")
	_conferir(_fazenda().estado_da_casa(Vector2i(16, 8)) == Farm.Estado.LIVRE, "tile que o servidor não tem some")
	_conferir(_fazenda().estado_da_casa(casas[0]) == Farm.Estado.PLANTADO, "o que estava plantado continua")

	# 7. O aparelho inventa moedas: o servidor recusa o plantio pago e a cena volta atrás.
	_servidor.fazenda.moedas = 0
	_fazenda().moedas = 100000
	_cena.call("_escolher_ferramenta", 2)
	_conferir(_cena.call("_pedir", "plantar", Vector2i(20, 20)), "o aparelho aceita o plantio com moedas inventadas")
	_conferir(await _ate(func() -> bool: return _fazenda().estado_da_casa(Vector2i(20, 20)) == Farm.Estado.PLANTADO, 5.0), "o aparelho planta")
	_conferir(await _ate(func() -> bool: return _sinc().pendentes() == 0 and _iguais()), "depois da recusa a cena fica igual ao servidor")
	_conferir(_fazenda().estado_da_casa(Vector2i(20, 20)) == Farm.Estado.TERRA and _fazenda().moedas == 0, "o plantio sem moedas some e as moedas inventadas também")
	_cena.call("_escolher_ferramenta", 0)

	# 8. O tempo passa nos dois relógios e a colheita vale nos dois lados.
	var duracao := float((_culturas["milho"] as Dictionary).get("tempo_crescimento_s", 15.0))
	_cena.set("_adianto", duracao + 5.0)
	_servidor.adianto = duracao + 5.0
	await _esperar(0.4)
	for casa in casas:
		_conferir(_cena.call("_pedir", "colher", casa), "aceita colher %s" % casa)
	_conferir(await _tudo_enviado(), "as colheitas chegam ao servidor")
	_conferir(_servidor.fazenda.quantidade_colhida("milho") > 0, "o servidor guardou a colheita")
	_conferir(_iguais(), "aparelho e servidor iguais depois de colher")
	_cena.call("_ao_pedir_venda_total")
	_conferir(await _tudo_enviado(), "a venda chega ao servidor")
	_conferir(_iguais() and _servidor.fazenda.quantidade_colhida("milho") == 0, "a venda vale nos dois lados")

	await _fechar()
	_servidor.queue_free()


## A conta nunca recebeu nada (o servidor falhou em toda resposta, como no
## defeito do gzip na Web) e o jogador jogou bastante. Quando o servidor volta,
## o save do aparelho sobe inteiro em vez de refazer a fila numa fazenda nova.
func _testar_conta_que_nunca_respondeu() -> void:
	_apagar_arquivos()
	_servidor = _novo_servidor()
	_servidor.com_defeito = true
	await _abrir(_servidor)
	_conferir(_cena.call("_pedir", "colocar_terra", Vector2i(4, 8)), "joga com o servidor falhando")
	_conferir(_cena.call("_pedir", "colocar_terra", Vector2i(8, 8)), "e joga mais")
	_conferir(_cena.call("_pedir", "colocar_terra", Vector2i(12, 8)), "e mais")
	await _ate(func() -> bool: return not _cena.call("_ocupado") and _sinc().tentou and not _sinc().conectado)
	_conferir(_sinc().pendentes() >= 3, "as ações ficam na fila")
	var antes := Operacoes.resumo(_fazenda().para_dicionario())
	await _fechar()

	_servidor.com_defeito = false
	await _abrir(_servidor)
	_conferir(await _tudo_enviado(), "com o servidor de volta, entra")
	_conferir(_servidor.chamadas.count("migrar_save_local") == 1, "o save do aparelho sobe para a conta vazia")
	_conferir(Operacoes.resumo(_servidor.fazenda.para_dicionario()) == antes, "o servidor fica com o que o jogador fez")
	_conferir(_iguais(), "aparelho e servidor iguais")
	await _fechar()
	_servidor.queue_free()


func _testar_migracao_do_save() -> void:
	_apagar_arquivos()
	# Uma partida da versão sem conta: joga só no aparelho e fecha.
	await _abrir()
	_conferir(_sinc() == null, "sem servidor a cena joga só no aparelho")
	_cena.call("_ao_pedir_compra", "milho", 3)
	_conferir(_cena.call("_pedir", "colocar_terra", Vector2i(8, 8)), "prepara terra na versão sem conta")
	await _ate(func() -> bool: return not _cena.call("_ocupado"))
	var antes := Operacoes.resumo(_fazenda().para_dicionario())
	await _fechar()

	# O jogo atualiza e passa a ter conta: o save sobe para ela.
	_servidor = _novo_servidor()
	await _abrir(_servidor)
	_conferir(await _tudo_enviado(), "entra na conta nova")
	_conferir(_servidor.chamadas.count("migrar_save_local") == 1, "o save do aparelho sobe para a conta")
	_conferir(Operacoes.resumo(_servidor.fazenda.para_dicionario()) == antes, "o servidor fica com o progresso do aparelho")
	_conferir(_iguais(), "aparelho e servidor iguais depois da migração")
	_conferir(_cena.call("_pedir", "colocar_terra", Vector2i(12, 8)), "segue jogando depois da migração")
	_conferir(await _tudo_enviado() and _iguais(), "e as ações novas sobem")
	await _fechar()

	# Abrindo de novo, nada migra outra vez.
	await _abrir(_servidor)
	_conferir(await _tudo_enviado(), "entra de novo")
	_conferir(_servidor.chamadas.count("migrar_save_local") == 1, "a migração acontece uma vez só")
	_conferir(_iguais(), "continua igual ao servidor")
	await _fechar()
	_servidor.queue_free()
