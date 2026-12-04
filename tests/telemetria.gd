extends SceneTree
## Testes da telemetria (services/telemetria.gd): eventos em lote, erros
## agrupados, nada sai sem servidor e o que falha volta para a fila.
##
## Uso, depois de importar o projeto uma vez:
##   godot --headless --path . -s tests/telemetria.gd
## Sai com código 1 se alguma verificação falhar.

var _total := 0
var _falhas := 0


class ServidorQueAnota:
	extends Servidor
	var chamadas: Array = []
	var fora_do_ar := false

	func chamar(funcao: String, parametros: Dictionary = {}) -> Dictionary:
		await Engine.get_main_loop().process_frame
		if fora_do_ar:
			return {"ok": false, "erro": "sem_rede"}
		chamadas.append({"funcao": funcao, "lote": parametros.get("p_lote", {})})
		return {"ok": true, "dados": {"ok": true}}

	func lotes(funcao: String) -> Array:
		return chamadas.filter(func(c): return c["funcao"] == funcao).map(func(c): return c["lote"])


func _init() -> void:
	_rodar.call_deferred()


func _conferir(condicao: bool, descricao: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		printerr("FALHOU: %s" % descricao)


func _nova() -> Node:
	var telemetria: Node = load("res://services/telemetria.gd").new()
	telemetria.envio_a_cada_s = 1000.0
	root.add_child(telemetria)
	return telemetria


func _esperar(telemetria: Node) -> void:
	for i in 30:
		await process_frame
		if not telemetria._enviando:
			return


func _rodar() -> void:
	_conferir(root.get_node_or_null("Telemetria") != null, "a telemetria é autoload")

	# Sem servidor nada sai, e a fila tem limite.
	var t := _nova()
	for i in 250:
		t.evento("clique", {"i": i})
	_conferir(t.eventos_na_fila() == 200, "sem servidor a fila guarda no máximo 200 eventos")
	t.queue_free()

	# Com servidor: sessao_inicio primeiro, lotes de 50, plataforma e versão no lote.
	t = _nova()
	var servidor := ServidorQueAnota.new()
	root.add_child(servidor)
	for i in 60:
		t.evento("clique", {"i": i})
	t.conectar(servidor)
	await _esperar(t)
	var lotes: Array = servidor.lotes("registrar_eventos")
	_conferir(lotes.size() == 1, "um envio por vez")
	_conferir(lotes[0]["eventos"].size() == 50, "lote de no máximo 50 eventos")
	_conferir(lotes[0]["sessao"] != "" and lotes[0]["plataforma"] != "" and lotes[0]["versao"] != "", "lote leva sessão, plataforma e versão")
	t.enviar_agora()
	await _esperar(t)
	lotes = servidor.lotes("registrar_eventos")
	_conferir(lotes.size() == 2 and lotes[1]["eventos"].size() == 11, "o resto sobe no envio seguinte, com o sessao_inicio")
	var nomes: Array = lotes[1]["eventos"].map(func(e): return e["nome"])
	_conferir("sessao_inicio" in nomes, "conectar registra o início da sessão")
	_conferir(t.eventos_na_fila() == 0, "fila vazia depois do envio")

	# Erros: os repetidos viram um só, com a contagem; vão no mesmo envio.
	t.erro("falhou a loja", "res://ui/loja.gd:10")
	t.erro("falhou a loja", "res://ui/loja.gd:10")
	t.erro("outro", "res://ui/hud.gd:5", "rede")
	_conferir(t.erros_na_fila() == 2, "erros repetidos ficam agrupados")
	t.enviar_agora()
	await _esperar(t)
	var de_erro: Array = servidor.lotes("registrar_erros")
	_conferir(de_erro.size() == 1 and de_erro[0]["erros"].size() == 2, "os erros sobem num lote")
	var loja: Array = de_erro[0]["erros"].filter(func(e): return e["mensagem"] == "falhou a loja")
	_conferir(loja.size() == 1 and int(loja[0]["vezes"]) == 2, "o erro repetido sobe com vezes = 2")

	# O log do motor chega ao coletor (push_error vira erro de script).
	push_error("erro de teste da telemetria")
	_conferir(t.erros_na_fila() >= 1, "push_error é coletado")

	# Servidor fora do ar: nada se perde.
	servidor.fora_do_ar = true
	t.evento("depois", {})
	var antes: int = t.erros_na_fila()
	t.enviar_agora()
	await _esperar(t)
	_conferir(t.eventos_na_fila() == 1, "evento fica na fila se o envio falha")
	_conferir(t.erros_na_fila() == antes, "erros voltam para a fila se o envio falha")
	servidor.fora_do_ar = false
	t.enviar_agora()
	await _esperar(t)
	_conferir(t.eventos_na_fila() == 0 and t.erros_na_fila() == 0, "tudo sobe quando a rede volta")

	# Desligado pela configuração: não guarda nada.
	t.analytics_ligado = false
	t.evento("ignorado", {})
	_conferir(t.eventos_na_fila() == 0, "analytics desligado não guarda evento")

	t.queue_free()
	servidor.queue_free()
	print("%d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)
