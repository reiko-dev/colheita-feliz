extends SceneTree
## Teste da conta na cena do quintal, com um servidor de mentira: vincular
## e-mail e Google, e entrar numa conta que já existe (a fazenda do aparelho dá
## lugar à da conta).
##
## Uso, depois de importar o projeto uma vez:
##   godot --headless --path . -s tests/cena_conta.gd
## Sai com código 1 se alguma verificação falhar.

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://teste_cena_conta.json"
const FILA := "user://teste_cena_conta_fila.json"
const MOEDAS_DA_OUTRA := 4321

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


func _ate(condicao: Callable, limite_s: float = 30.0) -> bool:
	var limite := Time.get_ticks_msec() + int(limite_s * 1000.0)
	while not condicao.call() and Time.get_ticks_msec() < limite:
		await process_frame
	return condicao.call()


func _fazenda() -> Farm:
	return _cena.get("_fazenda")


func _sinc() -> Sincronizador:
	return _cena.get("_sinc")


func _janela() -> JanelaAmigos:
	return (_cena.get("_hud") as FarmHud).amigos


func _conta() -> Dictionary:
	return _cena.get("_conta")


func _outra_conta(id: String) -> Dictionary:
	var fazenda := Farm.new(_config, _culturas)
	fazenda.moedas = MOEDAS_DA_OUTRA
	return {"id": id, "apelido": "Dona Zefa", "codigo_de_amigo": "ZEFA01", "fazenda": fazenda.para_dicionario(), "revisao": 7}


func _rodar() -> void:
	await process_frame
	_apagar_arquivos()
	_servidor = ServidorFalso.new(_config, _culturas)
	root.add_child(_servidor)
	_servidor.contas_por_email["zefa@exemplo.com"] = _outra_conta("zefa")

	_cena = (load(CENA) as PackedScene).instantiate()
	_cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE, "--fila=" + FILA]))
	_cena.set_meta("servidor_de_teste", _servidor)
	root.add_child(_cena)
	_sinc().espera_para_juntar = 0.05
	_conferir(await _ate(func() -> bool: return _sinc().entrou), "entra no servidor com a conta do aparelho")
	await _esperar(0.2)

	await _testar_vinculo_do_email()
	await _testar_vinculo_do_google()
	await _testar_entrada_em_outra_conta()
	await _testar_exclusao_da_conta()

	_cena.queue_free()
	await _esperar(0.2)
	_apagar_arquivos()
	print("%d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)


func _testar_vinculo_do_email() -> void:
	var janela := _janela()
	_cena.call("_abrir_amigos")
	_conferir(await _ate(func() -> bool: return not _conta().is_empty()), "a janela busca a situação da conta")
	_conferir(bool(_conta().get("anonima", false)), "a conta começa só do aparelho")

	janela.abrir_passo(Servidor.MODO_VINCULAR)
	_conferir(janela.passo_aberto() == Servidor.MODO_VINCULAR, "abre o passo de vincular e-mail")

	await _cena.call("_ao_pedir_codigo", "zefa@exemplo.com", Servidor.MODO_VINCULAR)
	_conferir(janela.mensagem() == Textos.t("conta.erros.email_exists"), "e-mail de outra conta é recusado com explicação")

	await _cena.call("_ao_pedir_codigo", "ana@exemplo.com", Servidor.MODO_VINCULAR)
	_conferir(_servidor.chamadas.has("pedir_codigo"), "o código é pedido ao servidor")

	await _cena.call("_ao_confirmar_codigo", "ana@exemplo.com", "000000", Servidor.MODO_VINCULAR)
	_conferir(janela.mensagem() == Textos.t("conta.erros.otp_expired"), "código errado dá o recado certo")
	_conferir(_servidor.email == "", "e não vincula")

	await _cena.call("_ao_pedir_codigo", "ana@exemplo.com", Servidor.MODO_VINCULAR)
	await _cena.call("_ao_confirmar_codigo", "ana@exemplo.com", ServidorFalso.CODIGO_DO_EMAIL, Servidor.MODO_VINCULAR)
	_conferir(_servidor.email == "ana@exemplo.com", "o código certo vincula o e-mail")
	_conferir(janela.passo_aberto() == "", "o passo fecha")
	_conferir(String(_conta().get("email", "")) == "ana@exemplo.com", "a janela passa a mostrar o e-mail")
	_conferir(_sinc().entrou and _sinc().jogador.get("id", "") == "jogador-de-teste", "vincular não troca de conta")


func _testar_vinculo_do_google() -> void:
	await _cena.call("_ao_pedir_google", Servidor.MODO_VINCULAR)
	_conferir(_servidor.google, "vincula o Google")
	_conferir(bool(_conta().get("google", false)), "a janela passa a mostrar o Google")

	_servidor.fora_do_ar = true
	await _cena.call("_ao_pedir_codigo", "ana@exemplo.com", Servidor.MODO_VINCULAR)
	_conferir(_janela().mensagem() == Textos.t("conta.erros.sem_conexao"), "sem rede a conta dá o recado de conexão")
	_servidor.fora_do_ar = false


func _testar_entrada_em_outra_conta() -> void:
	var janela := _janela()
	# O aparelho tem uma ação ainda na fila quando o jogador entra na conta dele.
	janela.fechar()
	_servidor.fora_do_ar = true
	_conferir(_cena.call("_pedir", "colocar_terra", Vector2i(4, 4)), "o jogador age sem rede")
	await _ate(func() -> bool: return not _cena.call("_ocupado"))
	_conferir(_sinc().pendentes() > 0, "a ação fica na fila")
	_servidor.fora_do_ar = false
	_servidor.chamadas.clear()

	janela.abrir_passo(Servidor.MODO_ENTRAR)
	await _cena.call("_ao_pedir_codigo", "ninguem@exemplo.com", Servidor.MODO_ENTRAR)
	_conferir(janela.mensagem() == Textos.t("conta.erros.otp_disabled"), "e-mail sem conta é recusado")

	await _cena.call("_ao_pedir_codigo", "zefa@exemplo.com", Servidor.MODO_ENTRAR)
	await _cena.call("_ao_confirmar_codigo", "zefa@exemplo.com", ServidorFalso.CODIGO_DO_EMAIL, Servidor.MODO_ENTRAR)
	_conferir(await _ate(func() -> bool: return _sinc().entrou and _sinc().jogador.get("id", "") == "zefa"), "o jogo entra na conta da Zefa")
	_conferir(await _ate(func() -> bool: return _fazenda().moedas == MOEDAS_DA_OUTRA), "a fazenda do aparelho dá lugar à da conta")
	_conferir(_sinc().pendentes() == 0, "a fila da conta antiga é esquecida")
	_conferir(not _servidor.chamadas.has("migrar_save_local"), "o save do aparelho não sobe para a conta")
	_conferir(_servidor.aplicadas.is_empty(), "nenhuma ação antiga é aplicada na conta nova")
	_conferir(_servidor.fazenda.moedas == MOEDAS_DA_OUTRA, "a conta no servidor fica como estava")
	await _ate(func() -> bool: return String(_conta().get("email", "")) == "zefa@exemplo.com")
	_conferir(String(_conta().get("email", "")) == "zefa@exemplo.com", "a janela mostra o e-mail da conta")

	# Depois da troca o jogo continua normal, já na conta nova.
	janela.fechar()
	_conferir(_cena.call("_pedir", "colocar_terra", Vector2i(4, 4)), "o jogador age na conta nova")
	await _ate(func() -> bool: return not _cena.call("_ocupado"))
	_conferir(await _ate(func() -> bool: return _sinc().pendentes() == 0 and _servidor.aplicadas.size() == 1), "e a ação chega ao servidor")

	# Entrar com Google numa conta que existe.
	_servidor.conta_do_google = _outra_conta("zefa-google")
	_servidor.email = ""
	_servidor.google = false
	await _cena.call("_ao_pedir_google", Servidor.MODO_ENTRAR)
	_conferir(await _ate(func() -> bool: return _sinc().entrou and _sinc().jogador.get("id", "") == "zefa-google"), "entra com Google na conta que já existe")


func _hud() -> FarmHud:
	return _cena.get("_hud")


func _testar_exclusao_da_conta() -> void:
	var janela := _janela()
	_cena.call("_abrir_amigos")
	await _esperar(0.1)
	var botao := janela.find_child("ExcluirConta", true, false) as Button
	_conferir(botao != null and botao.is_visible_in_tree(), "a janela mostra o botão Excluir conta")
	_conferir(janela.find_child("Privacidade", true, false) != null, "a janela tem o link da política de privacidade")
	_conferir(janela.find_child("Termos", true, false) != null, "a janela tem o link dos termos de uso")

	# Os três documentos têm endereço https publicado em data/legal.json.
	var legal: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/legal.json"))
	for qual in ["privacidade", "termos", "excluir_conta"]:
		var url := String(legal.get(qual, "")) if legal is Dictionary else ""
		_conferir(url.begins_with("https://"), "data/legal.json tem o endereço https de %s" % qual)

	# Documento sem endereço publicado: avisa em vez de abrir.
	_cena.call("_ao_pedir_documento", "documento_sem_endereco")
	_conferir(janela.mensagem() == Textos.t("conta.documento_indisponivel"), "sem endereço, o link avisa que ainda não está publicado")

	# Desistir na confirmação não apaga nada.
	_servidor.chamadas.clear()
	botao.pressed.emit()
	_conferir(_hud().confirmacao_aberta(), "excluir pede confirmação")
	_hud().responder_confirmacao(false)
	await _esperar(0.1)
	_conferir(not _servidor.chamadas.has("excluir_conta"), "desistir não chama o servidor")

	# Assinatura que renova: recusa com explicação.
	_servidor.assinatura_ativa = true
	botao.pressed.emit()
	_hud().responder_confirmacao(true)
	_conferir(await _ate(func() -> bool: return janela.mensagem() == Textos.t("conta.erros_da_exclusao.assinatura_ativa")), "com assinatura ativa a exclusão é recusada com explicação")
	_servidor.assinatura_ativa = false

	# A exclusão de verdade.
	var excluida := [false]
	_cena.connect("conta_excluida", func() -> void: excluida[0] = true)
	_cena.call("_salvar")
	_conferir(FileAccess.file_exists(SAVE), "há um save no aparelho antes da exclusão")
	botao.pressed.emit()
	_hud().responder_confirmacao(true)
	_conferir(await _ate(func() -> bool: return excluida[0]), "a conta é excluída")
	_conferir(_servidor.chamadas.has("excluir_conta"), "o servidor recebe o pedido")
	_conferir(_servidor.sessoes_esquecidas == 1, "a sessão guardada no aparelho é esquecida")
	_conferir(not FileAccess.file_exists(SAVE), "o save do aparelho é apagado")
	_conferir(not janela.aberta(), "a janela fecha")
	_conferir(await _ate(func() -> bool: return _sinc().entrou and _sinc().jogador.get("id", "") == "conta-nova"), "o jogo recomeça numa conta nova")
