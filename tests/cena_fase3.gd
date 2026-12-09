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
	# Os primeiros passos conferem o limite do dia sozinho: 5 giros, sem giro
	# grátis e sem limite por hora. Os dois voltam no passo 5b.
	var cfg_da_roleta: Dictionary = _premium.monetizacao["anuncios"]["roleta"]
	cfg_da_roleta["por_dia"] = 5
	cfg_da_roleta["por_hora"] = 0
	cfg_da_roleta["gratis_por_dia"] = 0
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
	_conferir(hud.recursos_na_frente_da_roleta(), "moedas e Gemas ficam na frente da roleta")
	var recursos := hud.find_child("Recursos", true, false) as Control
	var toldo_da_roleta := roleta.find_child("Moldura", true, false) as Control
	_conferir(recursos.get_global_rect().end.y <= toldo_da_roleta.get_global_rect().position.y, "a roleta começa abaixo de moedas e Gemas")
	_conferir((roleta.find_child("Legenda", true, false) as Control).get_child_count() == 8, "a roleta mostra os 8 prêmios com a chance de cada um")
	_conferir(roleta.find_child("FaixaDeTeste", true, false) == null, "a roleta não tem mais faixa de modo de teste (o aviso de beta cuida disso)")
	_conferir(roleta.find_child("Resultado", true, false) == null, "o painel não tem mais quadro de texto em cima")
	var placa_do_painel := (roleta.find_child("PainelDeRecompensas", true, false) as Control).find_children("*", "Label", true, false)
	_conferir(placa_do_painel.any(func(r: Label) -> bool: return r.text == "Recompensas"), "a placa do painel diz só Recompensas")
	var painel := roleta.find_child("PainelDeRecompensas", true, false) as Control
	_conferir((roleta.find_child("Legenda", true, false) as Control).get_global_rect().position.y < (roleta.find_child("Historico", true, false) as Control).get_global_rect().position.y, "as chances vêm antes do histórico")
	_conferir(painel != null, "o painel de recompensas existe")
	_conferir(roleta.texto_do_botao() == Textos.t("roleta.assistir"), "o botão convida a assistir e girar")
	_conferir(roleta.find_child("Abas", true, false) == null, "sem abas em cima da roda")
	var botoes_de_giro := roleta.find_child("BotoesDeGiro", true, false) as Control
	_conferir(botoes_de_giro != null and _botao(roleta, "GirarComAnuncio") != null and _botao(roleta, "GirarComGemas") != null, "anúncio e Gemas lado a lado embaixo da roda")
	_conferir(botoes_de_giro.get_global_rect().position.y > (roleta.find_child("Roda", true, false) as Control).get_global_rect().position.y, "os botões ficam embaixo da roda")
	_conferir(roleta.rotulo_do_anuncio() == Textos.t("roleta.curto_girar"), "o botão de anúncio diz só Girar")
	_conferir(not roleta.rotulo_de_gemas().contains("Gemas") and roleta.botao_de_gemas_visivel(), "o botão de Gemas tem só a Gema e o preço")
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
	_conferir(roleta.texto_do_resultado() == Textos.t("roleta.ganhou", Textos.t("premios.gema_um")), "a roleta guarda o que o jogador ganhou")
	var aviso := _hud().find_child("Aviso", true, false) as Control
	_conferir(aviso.visible and aviso.get_index() == aviso.get_parent().get_child_count() - 1, "o prêmio aparece num aviso rápido por cima da roleta")
	_conferir(await _ate(func() -> bool: return _fazenda().gemas == gemas + 1), "a Gema aparece no aparelho")
	_conferir(not roleta.pode_girar() and roleta.texto_do_botao().begins_with("Próximo anúncio em") and roleta.texto_do_botao().contains("segundo"), "o giro seguinte espera o intervalo")
	_conferir(roleta.rotulo_do_anuncio().begins_with("Em ") and roleta.rotulo_do_anuncio().ends_with(" s"), "o botão de anúncio mostra só quanto falta")
	roleta.tocar_no_anuncio()
	_conferir(await _ate(func() -> bool: return roleta.texto_do_balao().begins_with("Próximo anúncio em")), "tocar no anúncio apagado explica o tempo num balão")
	_conferir(not roleta.anuncio_na_tela(), "e não mostra anúncio")
	_conferir(_servidor.chamadas.count("pedir_anuncio") == 1 and _servidor.chamadas.count("receber_premio") == 1, "um pedido de anúncio e um prêmio")
	roleta.definir_historico([
		{"itens": {"moedas": 80}, "em": 1000.0 - 120.0},
		{"itens": {"gemas": 1}, "em": 1000.0 - 540.0},
		{"itens": {"xp": 10}, "em": 1000.0 - 1260.0},
	], 1000.0)
	_conferir(roleta.linhas_do_historico() == 3, "o histórico recente mostra os últimos prêmios")
	var primeira := (roleta.find_child("Historico", true, false) as Control).get_child(0)
	_conferir(primeira.find_children("*", "Label", true, false).any(func(r: Label) -> bool: return r.text == Textos.t("roleta.ha_min", 2)), "o mais novo vem primeiro, com \"Há 2 min\"")
	_conferir(not roleta.ver_mais_visivel(), "com até 5 prêmios, não há Ver mais")
	_conferir(JanelaBase.itens_por_extenso({"sementes": {"morango": 1}}) == "1 semente de morango", "uma semente vai no singular")
	_conferir(JanelaBase.itens_por_extenso({"sementes": {"morango": 3}}) == "3 sementes de morango", "três sementes vão no plural")
	var muitos: Array = []
	for i in 130:
		muitos.append({"itens": {"moedas": 30 + i}, "em": 1000.0 - 60.0 * i})
	roleta.definir_historico(muitos, 1000.0)
	_conferir(roleta.linhas_do_historico() == JanelaRoleta.HISTORICO_MAXIMO, "o painel mostra só os últimos 5")
	_conferir(roleta.total_do_historico() == JanelaRoleta.HISTORICO_COMPLETO, "o histórico guarda no máximo os últimos 100")
	_conferir(roleta.ver_mais_visivel(), "com mais de 5 prêmios, aparece Ver mais")
	(roleta.find_child("VerMais", true, false) as BaseButton).pressed.emit()
	_conferir(roleta.historico_completo_aberto() and roleta.linhas_da_pagina() == 10 and roleta.paginas() == 10, "Ver mais abre a janela com 10 por página, 10 páginas")
	await _foto("03b-historico-completo")
	(roleta.find_child("ProximaPagina", true, false) as BaseButton).pressed.emit()
	_conferir(roleta.pagina_atual() == 1, "a seta leva para a próxima página")
	(roleta.find_child("PorPagina_25", true, false) as BaseButton).pressed.emit()
	_conferir(roleta.linhas_da_pagina() == 25 and roleta.paginas() == 4 and roleta.pagina_atual() == 0, "25 por página: 4 páginas, volta para a primeira")
	roleta.ir_para_a_pagina(3)
	_conferir(roleta.linhas_da_pagina() == 25, "a última página tem o resto")
	roleta.fechar()
	_conferir(not roleta.historico_completo_aberto() and roleta.aberta(), "o X (ou Esc) fecha primeiro só a janela do histórico")
	roleta.definir_historico([
		{"itens": {"moedas": 80}, "em": 1000.0 - 120.0},
		{"itens": {"gemas": 1}, "em": 1000.0 - 540.0},
		{"itens": {"xp": 10}, "em": 1000.0 - 1260.0},
	], 1000.0)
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

	# 5b. Giro grátis do dia e limite por hora.
	_premium.anuncios.clear()
	cfg_da_roleta["por_dia"] = 50
	cfg_da_roleta["por_hora"] = 2
	cfg_da_roleta["gratis_por_dia"] = 1
	_botao(hud, "BotaoDaRoleta").pressed.emit()
	_conferir(await _ate(func() -> bool: return roleta.pode_girar()), "num dia novo a roleta volta")
	_conferir(roleta.texto_do_botao() == Textos.t("roleta.girar_gratis"), "o primeiro giro do dia é grátis")
	var confirmacoes := _servidor.chamadas.count("concluir_anuncio")
	_premium.proximo_premio = 0
	_conferir(await _girar(), "o giro grátis entrega o prêmio")
	_conferir(not roleta.anuncio_na_tela() and _servidor.chamadas.count("concluir_anuncio") == confirmacoes, "sem mostrar anúncio")
	_conferir(await _ate(func() -> bool: return roleta.texto_do_botao() == Textos.t("roleta.assistir")), "depois do grátis, o giro é com anúncio")
	_conferir(roleta.texto_dos_giros().contains(Textos.t("roleta.giros_na_hora", [2, 2])), "a roleta mostra quantos giros cabem na hora")
	for i in 2:
		await _ate(func() -> bool: return roleta.pode_girar())
		_conferir(await _girar(), "giro %d da hora" % (i + 1))
	_conferir(await _ate(func() -> bool: return roleta.texto_do_botao().begins_with("Limite da hora")), "cheio o limite da hora, o botão diz quando volta")
	_conferir(not roleta.pode_girar() and roleta.texto_dos_giros().contains(Textos.t("roleta.giros_na_hora", [0, 2])), "e não dá para girar até lá")
	await _esperar(3.0)
	await _foto("04b-limite-da-hora")
	pedidos = _servidor.chamadas.count("pedir_anuncio")
	var entregues := _entregues()
	(_cena.get("_premium") as Premium).call("_ao_pedir_giro")
	await _esperar(0.5)
	_conferir(_servidor.chamadas.count("pedir_anuncio") == pedidos + 1 and _entregues() == entregues, "mesmo forçando o pedido, o servidor não passa do limite da hora")

	# 5c. Roleta de Gemas: um giro grátis por dia, depois custo crescente.
	var pedidos_de_gemas := _servidor.chamadas.size()
	roleta.tocar_em_gemas()
	_conferir(roleta.aba_atual() == JanelaRoleta.GEMAS, "o primeiro toque em Gemas troca a roda para a roleta de Gemas")
	_conferir(_servidor.chamadas.size() == pedidos_de_gemas and roleta.texto_do_resultado() == "", "sem girar nem gastar ainda")
	_conferir((roleta.find_child("Legenda", true, false) as Control).get_child_count() == 8, "a roleta de Gemas mostra os 8 prêmios com a chance de cada um")
	_conferir(roleta.texto_do_botao() == Textos.t("roleta.girar_gratis"), "o primeiro giro do dia na roleta de Gemas é grátis")
	_conferir(not (roleta.find_child("Escada", true, false) as Control).visible, "sem a linha de preços dos próximos giros (o espaço vai para a roda)")
	gemas = _servidor.fazenda.gemas
	var moedas_antes := _servidor.fazenda.moedas
	_premium.proximo_premio_de_gemas = 0
	roleta.girar()
	_conferir(await _ate(func() -> bool: return roleta.texto_do_resultado() != ""), "o giro grátis da roleta de Gemas entrega o prêmio")
	_conferir(_servidor.fazenda.gemas == gemas and _servidor.fazenda.moedas == moedas_antes + int(_premium.monetizacao["roleta_gemas"]["premios"][0]["itens"]["moedas"]), "sem gastar Gemas")
	_conferir(not _servidor.chamadas.has("pedir_anuncio") or _servidor.chamadas.count("pedir_anuncio") == pedidos + 1, "e sem pedir anúncio")
	_conferir(await _ate(func() -> bool: return roleta.texto_do_botao().begins_with("Custa 5 Gemas") or roleta.texto_do_botao() == Textos.t("roleta.girar_por", "5")), "o giro seguinte custa 5 Gemas")
	# Com 20 Gemas dá para três giros de 5; o quarto custa 7 e não cabe.
	_premium.entregar({"gemas": 20 - _servidor.fazenda.gemas})
	roleta.fechar()
	_botao(hud, "BotaoDaRoleta").pressed.emit()
	await _ate(func() -> bool: return roleta.pode_girar())
	_conferir(roleta.aba_atual() == JanelaRoleta.GEMAS and roleta.texto_do_botao() == Textos.t("roleta.girar_por", "5"), "com Gemas, o botão mostra o preço do giro")
	for i in 3:
		_premium.proximo_premio_de_gemas = 3
		gemas = _servidor.fazenda.gemas
		await _ate(func() -> bool: return roleta.pode_girar())
		roleta.girar()
		_conferir(await _ate(func() -> bool: return _servidor.fazenda.gemas == gemas - 5 and roleta.texto_do_resultado() != ""), "giro pago %d custa 5 Gemas" % (i + 1))
	_conferir(await _ate(func() -> bool: return roleta.texto_do_botao() == Textos.t("roleta.faltam_gemas", ["7", "2"])), "o quarto giro pago custa 7 e o botão diz quanto falta")
	_conferir(not roleta.pode_girar(), "sem Gemas o botão fica apagado")
	await _esperar(3.0)
	_conferir(roleta.rotulo_de_gemas() == "5/7", "sem Gemas bastantes o botão mostra quantas tem do preço (5/7)")
	_conferir(not (roleta.find_child("Contadores", true, false) as Control).visible, "na roleta de Gemas não há faixa repetindo o saldo")
	roleta.tocar_em_gemas()
	await _esperar(0.2)
	_conferir(roleta.texto_do_balao() == "", "e tocar nele não abre balão")
	await _foto("04c-roleta-de-gemas")
	gemas = _servidor.fazenda.gemas
	(_cena.get("_premium") as Premium).call("_ao_pedir_giro_de_gemas", 5)
	await _esperar(0.5)
	_conferir(_servidor.fazenda.gemas == gemas, "pedir pelo preço antigo não cobra nada")
	_conferir(await _ate(func() -> bool: return _fazenda().gemas == _servidor.fazenda.gemas), "o saldo de Gemas do aparelho acompanha o servidor")
	_conferir(await _em_dia(), "aparelho e servidor iguais depois da roleta de Gemas")
	roleta.tocar_no_anuncio()
	_conferir(roleta.aba_atual() == JanelaRoleta.ANUNCIO, "tocar no anúncio volta a roda para a roleta de anúncio")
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
	# Os números do passe saem de data/season.json: 2 níveis e um quarto, e a
	# missão "colher" completa.
	var passe: Dictionary = _premium.season_cfg["passe"]
	var missao_colher: Dictionary = (_premium.season_cfg["missoes"] as Array)[0]
	var pontos_da_season := int(passe["pontos_por_nivel"]) * 9 / 4
	var pontos_com_a_missao := pontos_da_season + int(missao_colher["pontos"])
	_premium.pontos = pontos_da_season
	_premium.progresso_das_missoes = {"colher": int(missao_colher["alvo"])}
	_botao(hud, "BotaoDaSeason").pressed.emit()
	_conferir(await _ate(func() -> bool: return season.texto_do_resumo().contains("%s pontos" % JanelaBase.numero(pontos_da_season))), "a Season mostra os pontos do jogador")
	_conferir(season.texto_do_resumo().contains(Textos.t("season.justa")), "e avisa que os pontos são iguais para todos")
	_conferir(hud.selo_da_season() == 3, "o selo conta 2 níveis do passe e 1 missão prontos")
	await _foto("06-season-passe")
	var moedas := _servidor.fazenda.moedas
	season.resgatar_nivel(1, "gratis")
	var do_nivel_1 := int(passe["niveis"][0]["gratis"]["moedas"])
	_conferir(await _ate(func() -> bool: return _fazenda().moedas == moedas + do_nivel_1), "resgatar o nível 1 gratuito dá as moedas do nível")
	season.resgatar_nivel(1, "gratis")
	await _esperar(0.4)
	_conferir(_servidor.fazenda.moedas == moedas + do_nivel_1, "o mesmo nível não paga duas vezes")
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
	_conferir(_premium.pontos == pontos_da_season, "comprar o passe não dá ponto")
	_conferir(await _ate(func() -> bool: return _botao(season, "Resgatar_premium_1") != null), "a trilha premium fica liberada")
	gemas = _servidor.fazenda.gemas
	season.resgatar_nivel(1, "premium")
	_conferir(await _ate(func() -> bool: return _fazenda().gemas == gemas + int(passe["niveis"][0]["premium"]["gemas"])), "o nível 1 premium dá as Gemas do nível")
	season.mostrar_aba("missoes")
	_conferir(season.linhas() == 5, "a Season tem 5 missões próprias")
	await _foto("07-season-missoes")
	season.resgatar_missao("colher")
	_conferir(await _ate(func() -> bool: return _premium.pontos == pontos_com_a_missao), "a missão da Season dá os pontos dela")
	season.resgatar_missao("vender")
	await _esperar(0.4)
	_conferir(_premium.pontos == pontos_com_a_missao, "missão incompleta não dá ponto")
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
	_conferir(loja.find_child("FaixaDeTeste", true, false) == null, "a loja não tem mais faixa de modo de teste")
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
	_conferir(await _ate(func() -> bool: return _fazenda().moedas == moedas + int(_premium.monetizacao["assinaturas"]["planos"]["platina"]["diaria"]["moedas"])), "a diária da Platina dá as moedas do plano")
	_conferir(await _ate(func() -> bool: return _botao(loja, "Diaria") != null and _botao(loja, "Diaria").disabled), "e só uma vez por dia")
	_conferir(_premium.pontos == pontos_com_a_missao, "assinar não mexe na pontuação da Season")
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
	_conferir(await _ate(func() -> bool: return loja.aberta() and not bool((loja.get("_dados") as Dictionary).get("simulado", true)) and loja.linhas() >= 4), "sem modo de teste, a loja recarrega do servidor")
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
