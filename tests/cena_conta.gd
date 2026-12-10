extends SceneTree
## Teste da conta na cena do quintal, com um servidor de mentira: o aviso de
## convidado, o botão da conta e o selo de salvamento, vincular e-mail e
## Google, entrar numa conta que já existe (a fazenda do aparelho dá lugar à
## da conta), sair, a tela de saída, a sessão vencida e a exclusão.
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
## Pasta para as capturas de tela (`-- --fotos=<pasta>`, com janela). Vazio não fotografa.
var _fotos := ""


func _init() -> void:
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--fotos="):
			_fotos = argumento.trim_prefix("--fotos=")
	_config = Regras.jogo()
	_culturas = JSON.parse_string(FileAccess.get_file_as_string("res://data/culturas.json"))
	_rodar()


func _conferir(condicao: bool, descricao: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		printerr("FALHOU: %s" % descricao)


func _foto(nome: String) -> void:
	if _fotos == "":
		return
	await _esperar(0.6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_fotos, nome])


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


func _janela() -> JanelaConta:
	return (_cena.get("_hud") as FarmHud).conta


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
	_cena.set_meta("com_aviso_de_convidado", true)
	root.add_child(_cena)
	_sinc().espera_para_juntar = 0.05
	_conferir(await _ate(func() -> bool: return _sinc().entrou), "entra no servidor com a conta do aparelho")
	await _esperar(0.2)

	await _testar_aviso_de_convidado()
	await _testar_vinculo_do_email()
	await _testar_vinculo_do_google()
	await _testar_entrada_em_outra_conta()
	await _testar_saida_da_conta()
	await _testar_sessao_vencida()
	await _testar_exclusao_da_conta()

	_cena.queue_free()
	await _esperar(0.2)
	_apagar_arquivos()
	print("%d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)


func _botao(janela: Control, nome: String) -> Button:
	var botao := janela.find_child(nome, true, false) as Button
	return botao if botao != null and botao.is_visible_in_tree() else null


func _testar_aviso_de_convidado() -> void:
	var hud := _hud()
	var aviso := hud.aviso_de_convidado
	_conferir(aviso.aberta(), "o jogo abre com o aviso de sessão de convidado")
	_conferir(hud.tem_janela_aberta(), "o aviso segura o jogo de trás")
	_conferir(hud.texto_da_conta() == Textos.t("conta.convidado"), "o botão da conta diz Convidado")
	_conferir(await _ate(func() -> bool: return hud.estado_do_salvamento() == "salvo"), "o selo de salvamento mostra Salvo")
	await _foto("01-aviso-de-convidado")

	_botao(aviso, "VerDetalhes").pressed.emit()
	_conferir(aviso.nos_detalhes(), "Ver detalhes abre a explicação completa")
	await _foto("02-ver-detalhes")
	_botao(aviso, "Voltar").pressed.emit()
	_conferir(aviso.aberta() and not aviso.nos_detalhes(), "e dá para voltar ao resumo")

	_botao(aviso, "Continuar").pressed.emit()
	_conferir(not aviso.aberta() and not hud.tem_janela_aberta(), "Continuar como convidado fecha o aviso")
	await _foto("03-botao-da-conta-e-selo")

	aviso.abrir()
	_botao(aviso, "Entrar").pressed.emit()
	_conferir(not aviso.aberta() and _janela().aberta(), "Entrar ou criar conta abre a janela da conta")
	_conferir(_botao(_janela(), "SalvarComEmail") != null and _botao(_janela(), "SalvarComGoogle") != null, "o convidado vê como salvar o progresso")
	_conferir(_botao(_janela(), "JaTenhoConta") != null, "e como entrar numa conta que já tem")
	_conferir(_botao(_janela(), "Sair") == null, "convidado não tem Sair (perderia a fazenda)")
	await _foto("04-conta-de-convidado")
	_janela().fechar()


func _testar_vinculo_do_email() -> void:
	var janela := _janela()
	_cena.call("_abrir_conta")
	_conferir(await _ate(func() -> bool: return not _conta().is_empty()), "a janela busca a situação da conta")
	_conferir(bool(_conta().get("anonima", false)), "a conta começa só do aparelho")

	janela.abrir_passo(Servidor.MODO_VINCULAR)
	_conferir(janela.passo_aberto() == Servidor.MODO_VINCULAR, "abre o passo de vincular e-mail")

	await _cena.call("_ao_pedir_codigo", "zefa@exemplo.com", Servidor.MODO_VINCULAR)
	_conferir(janela.mensagem() == Textos.t("conta.erros.email_exists"), "e-mail de outra conta é recusado com explicação")

	(janela.find_child("CampoDoEmail", true, false) as LineEdit).text = "ana@exemplo.com"
	await _cena.call("_ao_pedir_codigo", "ana@exemplo.com", Servidor.MODO_VINCULAR)
	_conferir(_servidor.chamadas.has("pedir_codigo"), "o código é pedido ao servidor")
	_conferir(janela.espera_do_reenvio() > 0, "pedir outro código tem uma espera")
	var enviar := _botao(janela, "EnviarCodigo")
	janela.call("_atualizar_reenvio")
	_conferir(enviar != null and enviar.disabled, "o botão de reenviar fica travado durante a espera")
	await _foto("05-codigo-por-email")

	await _cena.call("_ao_confirmar_codigo", "ana@exemplo.com", "000000", Servidor.MODO_VINCULAR)
	_conferir(janela.mensagem() == Textos.t("conta.erros.otp_expired"), "código errado dá o recado certo")
	_conferir(_servidor.email == "", "e não vincula")

	await _cena.call("_ao_pedir_codigo", "ana@exemplo.com", Servidor.MODO_VINCULAR)
	await _cena.call("_ao_confirmar_codigo", "ana@exemplo.com", ServidorFalso.CODIGO_DO_EMAIL, Servidor.MODO_VINCULAR)
	_conferir(_servidor.email == "ana@exemplo.com", "o código certo vincula o e-mail")
	_conferir(janela.passo_aberto() == "", "o passo fecha")
	_conferir(String(_conta().get("email", "")) == "ana@exemplo.com", "a janela passa a mostrar o e-mail")
	_conferir(_hud().texto_da_conta() != Textos.t("conta.convidado"), "o botão da conta deixa de dizer Convidado")
	_conferir(_botao(janela, "Sair") != null and _botao(janela, "TrocarDeConta") != null, "conta vinculada ganha Sair e Trocar de conta")
	_conferir(_botao(janela, "JaTenhoConta") == null, "e não oferece mais salvar como convidado")
	await _foto("06-conta-vinculada")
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
	_conferir(_cena.call("_pedir", "colocar_terra", Vector2i(16, 16)), "o jogador age sem rede")
	await _ate(func() -> bool: return not _cena.call("_ocupado"))
	_conferir(_sinc().pendentes() > 0, "a ação fica na fila")
	_servidor.fora_do_ar = false
	_servidor.chamadas.clear()

	# Volta a ser convidado, para testar o caminho "Já tenho conta".
	_servidor.email = ""
	_servidor.google = false
	_cena.call("_abrir_conta")
	await _ate(func() -> bool: return bool(_conta().get("anonima", false)))
	_botao(janela, "JaTenhoConta").pressed.emit()
	_conferir(_hud().confirmacao_aberta(), "entrar em outra conta pede confirmação")
	await _foto("07-confirmar-entrada")
	_hud().responder_confirmacao(false)
	_conferir(janela.passo_aberto() == "", "desistir não abre o passo de entrar")
	_botao(janela, "JaTenhoConta").pressed.emit()
	_hud().responder_confirmacao(true)
	_conferir(janela.passo_aberto() == Servidor.MODO_ENTRAR, "confirmar abre o passo de entrar")
	_conferir(_botao(janela, "ContinuarComGoogle") != null, "o passo de entrar oferece o Google")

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
	_conferir(_cena.call("_pedir", "colocar_terra", Vector2i(16, 16)), "o jogador age na conta nova")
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


func _testar_saida_da_conta() -> void:
	var janela := _janela()
	var hud := _hud()
	# A conta do momento é vinculada (entrou com Google).
	_cena.call("_abrir_conta")
	_conferir(await _ate(func() -> bool: return _botao(janela, "Sair") != null), "a conta vinculada mostra Sair")

	# Sem rede não dá para sair: o jogo avisa.
	_servidor.fora_do_ar = true
	_sinc().conferir_agora()
	await _ate(func() -> bool: return not _sinc().conectado)
	_botao(janela, "Sair").pressed.emit()
	_conferir(not hud.confirmacao_aberta() and janela.mensagem() == Textos.t("conta.so_com_internet"), "sem rede, sair é recusado com explicação")
	_conferir(hud.estado_do_salvamento() == "sem_conexao", "e o selo mostra Sem conexão")
	await _foto("08-sem-conexao")
	_servidor.fora_do_ar = false

	# Internet ok, servidor com defeito: o selo não culpa a rede.
	_servidor.com_defeito = true
	_sinc().conferir_agora()
	await _ate(func() -> bool: return _sinc().falha_do_servidor)
	_cena.call("_atualizar_conexao")
	_conferir(hud.estado_do_salvamento() == "servidor_com_problema", "servidor com defeito mostra Servidor com problema")
	_conferir(hud.texto_da_conexao().begins_with("Servidor com problema"), "e o texto do selo diz isso")
	await _foto("08b-servidor-com-problema")
	_servidor.com_defeito = false
	_sinc().conferir_agora()
	await _ate(func() -> bool: return _sinc().conectado)

	# Desistir na confirmação não sai.
	_botao(janela, "Sair").pressed.emit()
	_conferir(hud.confirmacao_aberta(), "sair pede confirmação")
	hud.responder_confirmacao(false)
	await _esperar(0.1)
	_conferir(not _servidor.chamadas.has("sair"), "desistir não sai")

	# Sair de verdade, com uma ação na fila: ela sobe antes.
	janela.fechar()
	_servidor.aplicadas.clear()
	_conferir(_cena.call("_pedir", "colocar_terra", Vector2i(20, 20)), "o jogador age antes de sair")
	await _ate(func() -> bool: return not _cena.call("_ocupado"))
	_cena.call("_salvar")
	var saiu := [false]
	_cena.connect("saiu_da_conta", func() -> void: saiu[0] = true)
	_cena.call("_abrir_conta")
	_botao(janela, "Sair").pressed.emit()
	hud.responder_confirmacao(true)
	_conferir(await _ate(func() -> bool: return saiu[0]), "o jogador sai da conta")
	_conferir(_servidor.aplicadas.size() == 1, "a ação da fila chegou ao servidor antes da saída")
	_conferir(_servidor.encerrada() == Servidor.MOTIVO_SAIU, "a sessão é encerrada")
	_conferir(not FileAccess.file_exists(SAVE), "a cópia da fazenda sai do aparelho")
	_conferir(hud.saida.aberta() and not janela.aberta(), "aparece a tela de saída")
	_conferir(hud.estado_do_salvamento() == "", "o selo de salvamento some")
	await _foto("09-tela-de-saida")

	# Com a tela de saída aberta, nada vai para o servidor.
	_servidor.chamadas.clear()
	_sinc().conferir_agora()
	await _esperar(0.3)
	_conferir(_servidor.chamadas.is_empty(), "sem sessão, o jogo não fala com o servidor")

	# Entrar de novo pela tela de saída, com um e-mail que ainda não tem conta.
	_botao(hud.saida, "Entrar").pressed.emit()
	_conferir(janela.aberta() and janela.passo_aberto() == Servidor.MODO_ENTRAR, "Entrar abre o passo de entrar")
	await _foto("10-entrar-ou-criar")
	_botao(janela, "Voltar").pressed.emit()
	_conferir(not janela.aberta() and hud.saida.aberta(), "Voltar devolve à tela de saída")
	_botao(hud.saida, "Entrar").pressed.emit()
	await _cena.call("_ao_pedir_codigo", "novo@exemplo.com", Servidor.MODO_ENTRAR)
	await _cena.call("_ao_confirmar_codigo", "novo@exemplo.com", ServidorFalso.CODIGO_DO_EMAIL, Servidor.MODO_ENTRAR)
	_conferir(await _ate(func() -> bool: return _sinc().entrou and _sinc().jogador.get("id", "") == "conta-de-novo@exemplo.com"), "depois de sair, um e-mail novo cria a conta e entra")
	_conferir(not hud.saida.aberta(), "a tela de saída fecha")
	_conferir(not _servidor.chamadas.has("migrar_save_local"), "nenhum save antigo sobe para a conta nova")

	# Trocar de conta e escolher jogar como convidado.
	_cena.call("_abrir_conta")
	await _ate(func() -> bool: return _botao(janela, "TrocarDeConta") != null)
	saiu[0] = false
	_botao(janela, "TrocarDeConta").pressed.emit()
	hud.responder_confirmacao(true)
	_conferir(await _ate(func() -> bool: return saiu[0]), "trocar de conta também sai")
	_conferir(hud.saida.aberta() and janela.passo_aberto() == Servidor.MODO_ENTRAR, "e já abre o passo de entrar")
	_botao(janela, "Voltar").pressed.emit()
	var recomecou := [false]
	_cena.connect("recomecou_como_convidado", func() -> void: recomecou[0] = true)
	_botao(hud.saida, "Convidado").pressed.emit()
	_conferir(hud.confirmacao_aberta(), "jogar como convidado pede confirmação")
	hud.responder_confirmacao(true)
	_conferir(await _ate(func() -> bool: return recomecou[0]), "o jogador recomeça como convidado")
	_conferir(await _ate(func() -> bool: return _sinc().entrou and _sinc().jogador.get("id", "") == "convidado-novo"), "numa conta de convidado nova")
	_conferir(not hud.saida.aberta(), "a tela de saída fecha")
	_conferir(not _servidor.chamadas.has("migrar_save_local"), "a fazenda da conta antiga não sobe para o convidado")
	await _ate(func() -> bool: return bool(_conta().get("anonima", false)))
	_conferir(hud.texto_da_conta() == Textos.t("conta.convidado"), "o botão da conta volta a dizer Convidado")


func _testar_sessao_vencida() -> void:
	var hud := _hud()
	# Vincula o convidado e o servidor passa a recusar a sessão.
	await _cena.call("_ao_pedir_google", Servidor.MODO_VINCULAR)
	_servidor.contas_por_email["dono@exemplo.com"] = _outra_conta("dono")
	var esquecidas := _servidor.sessoes_esquecidas
	_servidor.vencer_sessao()
	_conferir(hud.saida.aberta(), "sessão vencida mostra a tela de saída")
	await _foto("11-sessao-vencida")
	_conferir(_servidor.sessoes_esquecidas == esquecidas, "sem criar conta de convidado nova por conta própria")
	_cena.call("_ao_pedir_entrar_da_saida")
	await _cena.call("_ao_pedir_codigo", "dono@exemplo.com", Servidor.MODO_ENTRAR)
	await _cena.call("_ao_confirmar_codigo", "dono@exemplo.com", ServidorFalso.CODIGO_DO_EMAIL, Servidor.MODO_ENTRAR)
	_conferir(await _ate(func() -> bool: return _sinc().entrou and _sinc().jogador.get("id", "") == "dono"), "entrar de novo traz a conta de volta")
	_conferir(await _ate(func() -> bool: return _fazenda().moedas == MOEDAS_DA_OUTRA), "com a fazenda dela")
	_conferir(not hud.saida.aberta(), "e a tela de saída fecha")
	_janela().fechar()


func _testar_exclusao_da_conta() -> void:
	var janela := _janela()
	_cena.call("_abrir_conta")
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
	_conferir(_servidor.sessoes_esquecidas == 2, "a sessão guardada no aparelho é esquecida")
	_conferir(not FileAccess.file_exists(SAVE), "o save do aparelho é apagado")
	_conferir(not janela.aberta(), "a janela fecha")
	_conferir(await _ate(func() -> bool: return _sinc().entrou and _sinc().jogador.get("id", "") == "conta-nova"), "o jogo recomeça numa conta nova")
