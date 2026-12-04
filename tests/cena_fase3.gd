extends SceneTree
## Teste da fase 3 na cena, contra o servidor de mentira: a roleta de anúncio
## (só por pedido do jogador, com limite e sem prêmio sem confirmação), os
## rankings, a Season com o passe e a loja de Gemas e assinaturas em modo de
## teste.
##
## Uso, depois de importar o projeto uma vez:
##   godot --headless --path . -s tests/cena_fase3.gd
## Com `-- --fotos=<pasta>` (e sem --headless) salva uma captura de cada etapa.
## Sai com código 1 se alguma verificação falhar.

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://teste_cena_fase3.json"
const FILA := "user://teste_cena_fase3_fila.json"

var _total := 0
var _falhas := 0
var _fotos := ""
var _cena: Node
var _servidor: ServidorFalso
var _premium: PremiumFalso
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


func _abrir(com_servidor: bool = true) -> void:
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


func _em_dia() -> bool:
	return await _ate(func() -> bool:
		return _sinc() != null and _sinc().entrou and _sinc().pendentes() == 0 \
			and Operacoes.resumo(_fazenda().para_dicionario()) == Operacoes.resumo(_servidor.fazenda.para_dicionario()))


func _botao(pai: Node, nome: String) -> Button:
	return pai.find_child(nome, true, false) as Button


## Um giro inteiro: toca no botão, espera o anúncio simulado e o prêmio.
func _girar() -> bool:
	var roleta := _hud().roleta
	var entregues := _entregues()
	roleta.girar()
	return await _ate(func() -> bool: return _entregues() == entregues + 1 and roleta.texto_do_resultado() != "")


func _entregues() -> int:
	var total := 0
	for anuncio: Dictionary in _premium.anuncios:
		if bool(anuncio["entregue"]):
			total += 1
	return total


func _rodar() -> void:
	# 0. Sem servidor, nada da fase 3 aparece.
	await _abrir(false)
	_conferir(not _hud().premium_visivel(), "sem servidor, os atalhos da roleta, do ranking e da Season não aparecem")
	_conferir(not _botao(_hud(), "BotaoDasGemas").visible, "nem o botão da loja de Gemas")
	await _fechar()
	_apagar_arquivos()

	_servidor = ServidorFalso.new(_config, _culturas)
	root.add_child(_servidor)
	_premium = PremiumFalso.new(_servidor)
	_servidor.premium = _premium
	var inicial := _servidor.fazenda.para_dicionario()
	inicial["nivel"] = 4
	inicial["moedas"] = 500
	_servidor.fazenda.carregar(inicial)
	_servidor.revisao = 1
	_servidor.save_local_migrado = true
	await _abrir()
	_conferir(await _em_dia(), "entra no servidor")
	var hud := _hud()
	var roleta := hud.roleta
	_conferir(hud.premium_visivel(), "com servidor, os atalhos da fase 3 aparecem")

	# 1. Nenhum anúncio aparece sem o jogador pedir.
	await _esperar(1.0)
	_conferir(not roleta.aberta() and not roleta.anuncio_na_tela(), "ao entrar, nenhuma roleta e nenhum anúncio se abrem sozinhos")
	_conferir(not _servidor.chamadas.has("pedir_anuncio"), "e o jogo não pede anúncio ao servidor por conta própria")
	await _foto("01-atalhos-no-alto")

	# 2. Abrir a roleta ainda não é pedir anúncio.
	_botao(hud, "BotaoDaRoleta").pressed.emit()
	_conferir(await _ate(func() -> bool: return roleta.pode_girar()), "a roleta abre e libera o giro")
	_conferir(roleta.aberta() and hud.tem_janela_aberta(), "a janela da roleta cobre o jogo")
	_conferir((roleta.find_child("Legenda", true, false) as Control).get_child_count() == 8, "a roleta mostra os 8 prêmios com a chance de cada um")
	_conferir(roleta.modo_de_teste_visivel(), "com anúncio simulado, a roleta avisa que é modo de teste")
	_conferir(roleta.texto_do_botao() == Textos.t("roleta.assistir"), "o botão convida a assistir e girar")
	await _esperar(0.5)
	_conferir(not roleta.anuncio_na_tela() and not _servidor.chamadas.has("pedir_anuncio"), "abrir a roleta não mostra anúncio")
	await _foto("02-roleta")

	# 3. Um giro: anúncio (simulado), confirmação e prêmio do servidor.
	var gemas := _fazenda().gemas
	_premium.proximo_premio = 1
	roleta.girar()
	_conferir(await _ate(func() -> bool: return roleta.anuncio_na_tela()), "tocar no botão mostra o anúncio de teste")
	roleta.fechar()
	_conferir(roleta.aberta(), "a janela não fecha no meio do anúncio")
	_conferir(await _ate(func() -> bool: return _entregues() == 1 and roleta.texto_do_resultado() != ""), "depois do anúncio, o prêmio sai")
	_conferir(_servidor.fazenda.gemas == gemas + 1, "o servidor entregou 1 Gema")
	_conferir(roleta.texto_do_resultado() == Textos.t("roleta.ganhou", Textos.t("premios.gema_um")), "a roleta diz o que o jogador ganhou")
	_conferir(await _ate(func() -> bool: return _fazenda().gemas == gemas + 1), "a Gema aparece no aparelho")
	_conferir(not roleta.pode_girar() and roleta.texto_do_botao().begins_with("Próximo giro"), "o giro seguinte espera o intervalo")
	_conferir(_servidor.chamadas.count("pedir_anuncio") == 1 and _servidor.chamadas.count("receber_premio") == 1, "um pedido de anúncio e um prêmio")
	await _foto("03-premio-da-roleta")

	# 4. Sem confirmação, não há prêmio.
	_premium.intervalo_s = 0.0
	_premium.aceita_confirmacao_do_cliente = false
	roleta.fechar()
	_botao(hud, "BotaoDaRoleta").pressed.emit()
	await _ate(func() -> bool: return roleta.pode_girar())
	var antes := _servidor.fazenda.para_dicionario()
	roleta.girar()
	_conferir(await _ate(func() -> bool: return _servidor.chamadas.count("concluir_anuncio") == 2 and roleta.pode_girar()), "o giro sem confirmação termina")
	_conferir(_entregues() == 1 and Operacoes.resumo(_servidor.fazenda.para_dicionario()) == Operacoes.resumo(antes), "e não entrega prêmio nenhum")
	_conferir(not _servidor.chamadas.has("receber_premio") or _servidor.chamadas.count("receber_premio") == 1, "o jogo nem pede o prêmio")
	_premium.aceita_confirmacao_do_cliente = true

	# 5. Limite do dia.
	for i in 4:
		_premium.proximo_premio = i
		await _ate(func() -> bool: return roleta.pode_girar())
		_conferir(await _girar(), "giro %d do dia" % (i + 2))
	_conferir(await _ate(func() -> bool: return roleta.texto_do_botao() == Textos.t("roleta.volte_amanha")), "no fim dos giros, o botão manda voltar amanhã")
	_conferir(not roleta.pode_girar(), "e não dá para girar")
	var pedidos := _servidor.chamadas.count("pedir_anuncio")
	roleta.girar()
	await _esperar(0.3)
	_conferir(_servidor.chamadas.count("pedir_anuncio") == pedidos, "tocar no botão apagado não pede anúncio")
	(_cena.get("_premium") as Premium).call("_ao_pedir_giro")
	await _esperar(0.5)
	_conferir(_entregues() == 5, "mesmo forçando o pedido, o servidor não passa do limite do dia")
	_conferir(await _em_dia(), "aparelho e servidor iguais depois dos giros")
	await _foto("04-limite-do-dia")
	roleta.fechar()

	# 6. Rankings.
	_premium.placares["nivel|global|geral"] = [
		{"posicao": 1, "id": "a", "apelido": "Bia", "titulo": "Campeão de Festa do Milho", "plano": "", "valor": 12, "eu": false},
		{"posicao": 2, "id": "b", "apelido": "Caio", "titulo": "", "plano": "ouro", "valor": 9, "eu": false},
		{"posicao": 3, "id": "eu", "apelido": "", "titulo": "", "plano": "", "valor": 4, "eu": true},
	]
	_premium.placares["fortuna|amigos|semana"] = [
		{"posicao": 1, "id": "eu", "apelido": "", "titulo": "", "plano": "", "valor": 1234567, "eu": true},
	]
	var rankings := hud.rankings
	_botao(hud, "BotaoDosRankings").pressed.emit()
	_conferir(await _ate(func() -> bool: return rankings.linhas() == 3), "o ranking de Nível mostra as 3 linhas do servidor")
	_conferir(rankings.texto_da_minha_posicao() == Textos.t("rankings.minha_posicao", [3, 3, "Nível 4"]), "e a posição do jogador")
	await _foto("05-ranking-de-nivel")
	rankings.escolher("fortuna", "amigos", "semana")
	_conferir(await _ate(func() -> bool: return rankings.linhas() == 1), "o ranking de Fortuna da semana entre amigos chega")
	_conferir(rankings.texto_da_minha_posicao().contains("1.234.567 moedas"), "com o valor por extenso")
	rankings.escolher("tiles")
	_conferir(await _ate(func() -> bool: return rankings.texto_da_minha_posicao() == Textos.t("rankings.sem_posicao_tiles")), "ranking vazio diz que o jogador ainda não está nele")
	rankings.escolher("season")
	await _esperar(0.3)
	_conferir(_servidor.chamadas.count("ranking") == 4, "cada troca de aba pede o ranking ao servidor")
	rankings.fechar()

	# 7. Season: passe gratuito, passe premium com Gemas e missão.
	var season := hud.season
	_premium.pontos = 45000
	_premium.progresso_das_missoes = {"colher": 300}
	_botao(hud, "BotaoDaSeason").pressed.emit()
	_conferir(await _ate(func() -> bool: return season.texto_do_resumo().contains("45.000 pontos")), "a Season mostra os pontos do jogador")
	_conferir(season.texto_do_resumo().contains(Textos.t("season.justa")), "e avisa que os pontos são iguais para todos")
	_conferir(hud.selo_da_season() == 3, "o selo conta 2 níveis do passe e 1 missão prontos")
	await _foto("06-season-passe")
	var moedas := _servidor.fazenda.moedas
	season.resgatar_nivel(1, "gratis")
	_conferir(await _ate(func() -> bool: return _fazenda().moedas == moedas + 50), "resgatar o nível 1 gratuito dá 50 moedas")
	season.resgatar_nivel(1, "gratis")
	await _esperar(0.4)
	_conferir(_servidor.fazenda.moedas == moedas + 50, "o mesmo nível não paga duas vezes")
	season.resgatar_nivel(3, "gratis")
	await _esperar(0.4)
	_conferir(not _premium.gratis_resgatados.has(3), "nível ainda bloqueado não é resgatado")
	_conferir(_botao(season, "ComprarPasse") != null, "sem o passe premium, a janela oferece a compra por Gemas")
	season.comprar_passe()
	await _esperar(0.4)
	_conferir(not _premium.passe_premium, "sem Gemas, o passe premium não é liberado")
	_premium.entregar({"gemas": 200})
	gemas = _servidor.fazenda.gemas
	season.comprar_passe()
	_conferir(await _ate(func() -> bool: return _premium.passe_premium and _fazenda().gemas == gemas - 150), "com Gemas, o passe premium custa 150")
	_conferir(_premium.pontos == 45000, "comprar o passe não dá ponto")
	_conferir(await _ate(func() -> bool: return _botao(season, "Resgatar_premium_1") != null), "a trilha premium fica liberada")
	gemas = _servidor.fazenda.gemas
	season.resgatar_nivel(1, "premium")
	_conferir(await _ate(func() -> bool: return _fazenda().gemas == gemas + 10), "o nível 1 premium dá 10 Gemas")
	season.mostrar_aba("missoes")
	_conferir(season.linhas() == 5, "a Season tem 5 missões próprias")
	await _foto("07-season-missoes")
	season.resgatar_missao("colher")
	_conferir(await _ate(func() -> bool: return _premium.pontos == 60000), "a missão da Season dá 15.000 pontos")
	season.resgatar_missao("vender")
	await _esperar(0.4)
	_conferir(_premium.pontos == 60000, "missão incompleta não dá ponto")
	_premium.resultado_anterior = {"numero": 0, "nome": "Colheita das Raízes", "posicao": 7, "premio": {"entregas": [{"motivo": "posicao", "itens": {"gemas": 80}}]}}
	season.fechar()
	_botao(hud, "BotaoDaSeason").pressed.emit()
	_conferir(await _ate(func() -> bool: return season.resultado_visivel()), "o resultado da Season anterior aparece")
	_botao(season, "ResultadoOk").pressed.emit()
	_conferir(await _ate(func() -> bool: return not season.resultado_visivel()), "e some depois de visto")
	season.fechar()

	# 8. Loja de Gemas e assinaturas em modo de teste.
	var loja := hud.premium
	_botao(hud, "BotaoDasGemas").pressed.emit()
	_conferir(await _ate(func() -> bool: return loja.linhas() == 5), "a loja mostra o atalho da roleta e os 4 pacotes")
	_conferir(loja.modo_de_teste_visivel(), "a loja avisa que as compras são de teste")
	_conferir(_botao(loja, "Comprar_gemas_p").text.begins_with("Teste"), "e cada botão diz que é teste")
	await _foto("08-loja-de-gemas")
	gemas = _servidor.fazenda.gemas
	loja.comprar("gemas_p")
	_conferir(await _ate(func() -> bool: return _fazenda().gemas == gemas + 80), "a compra de teste do pacote credita 80 Gemas")
	loja.comprar("boas_vindas")
	_conferir(await _ate(func() -> bool: return _fazenda().gemas == gemas + 230 and loja.linhas() == 4), "a oferta de uma vez credita e sai da vitrine")
	_conferir(_servidor.funcoes_chamadas.is_empty(), "em modo de teste, o jogo não chama o pagamento de verdade")

	loja.mostrar_aba("assinaturas")
	await _foto("09-assinaturas")
	_conferir(_fazenda().capacidade_do_deposito() == 60, "sem assinatura, o celeiro guarda 60")
	loja.comprar("assinatura:platina:mensal")
	_conferir(await _ate(func() -> bool: return _fazenda().bonus_pct("colheita_pct") == 10), "a assinatura de teste ativa e os bônus chegam ao aparelho")
	_conferir(_fazenda().capacidade_do_deposito() == 81, "com a Platina, o celeiro guarda 81")
	_conferir(await _ate(func() -> bool: return _botao(loja, "Diaria") != null and not _botao(loja, "Diaria").disabled), "a recompensa diária fica disponível")
	await _foto("10-assinatura-ativa")
	moedas = _servidor.fazenda.moedas
	_botao(loja, "Diaria").pressed.emit()
	_conferir(await _ate(func() -> bool: return _fazenda().moedas == moedas + 100), "a diária da Platina dá 100 moedas")
	_conferir(await _ate(func() -> bool: return _botao(loja, "Diaria") != null and _botao(loja, "Diaria").disabled), "e só uma vez por dia")
	_conferir(_premium.pontos == 60000, "assinar não mexe na pontuação da Season")
	loja.mostrar_aba("titulos")
	_conferir(loja.linhas() >= 3, "os títulos do jogador aparecem para escolher")
	loja.pediu_titulo.emit("Agricultor de Platina")
	_conferir(await _ate(func() -> bool: return _premium.titulo == "Agricultor de Platina"), "o jogador escolhe o título do plano")
	loja.mostrar_aba("assinaturas")
	_botao(loja, "Teste_cancelar").pressed.emit()
	_conferir(await _ate(func() -> bool: return typeof(_premium.assinatura) == TYPE_DICTIONARY and _premium.assinatura["estado"] == "cancelado"), "cancelar (teste) marca a assinatura como cancelada")
	_conferir(_fazenda().bonus_pct("colheita_pct") == 10, "cancelada, ela vale até o fim do período")
	await _ate(func() -> bool: return _botao(loja, "Teste_expirar") != null)
	_botao(loja, "Teste_expirar").pressed.emit()
	_conferir(await _ate(func() -> bool: return _fazenda().bonus.is_empty()), "expirada, os bônus saem do aparelho")
	_conferir(_fazenda().capacidade_do_deposito() == 60, "e o celeiro volta a 60")
	_conferir(await _ate(func() -> bool: return _botao(loja, "Assinar_prata_mensal") != null), "a vitrine volta a oferecer os planos")

	# 9. Com o modo de teste desligado, a compra vai para o pagamento de verdade.
	_premium.simulado = false
	loja.mostrar_aba("gemas")
	loja.fechar()
	_botao(hud, "BotaoDasGemas").pressed.emit()
	_conferir(await _ate(func() -> bool: return loja.aberta() and not loja.modo_de_teste_visivel() and loja.linhas() >= 4), "sem modo de teste, a faixa de teste some")
	gemas = _servidor.fazenda.gemas
	if _botao(loja, "Comprar_gemas_p") != null and not _botao(loja, "Comprar_gemas_p").disabled:
		loja.comprar("gemas_p")
		_conferir(await _ate(func() -> bool: return _servidor.funcoes_chamadas.has("stripe-checkout")), "a compra chama o checkout do Stripe")
	else:
		_conferir(_botao(loja, "Comprar_gemas_p").disabled, "sem canal de pagamento nesta plataforma, o botão fica apagado")
	await _esperar(0.3)
	_conferir(_servidor.fazenda.gemas == gemas and not _servidor.chamadas.slice(-3).has("compra_simulada"), "e nada é creditado pelo aparelho")
	loja.fechar()

	_conferir(await _em_dia(), "aparelho e servidor iguais no fim")
	await _fechar()
	_servidor.queue_free()
	_apagar_arquivos()
	print("%d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)
