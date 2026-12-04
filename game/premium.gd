class_name Premium
extends Node
## A parte da Fase 3 na cena: roleta de anúncio, rankings, Season e loja de
## Gemas. Liga as janelas ao servidor.
##
## Nada aqui é previsto no aparelho: Gemas, prêmios, pontos e posições só
## existem no servidor. Cada toque vira uma chamada, e a tela mostra a
## resposta. Sem rede, as janelas dizem que precisam de conexão.

## Vezes que o jogo pergunta pelo prêmio enquanto o provedor de anúncio ainda
## não avisou o servidor, e o intervalo entre elas.
const TENTATIVAS_DO_PREMIO := 6
const ESPERA_DO_PREMIO_S := 1.5

var anuncios: Anuncios

var _hud: FarmHud
## Chama uma função do banco: func(nome, parametros) -> Dictionary (corrotina).
var _chamar: Callable
## Aplica uma operação: func(tipo, dados) -> Dictionary (corrotina).
var _operar: Callable
## Chama uma função de borda: func(nome, corpo) -> Dictionary (corrotina).
var _funcao: Callable
## Avisa a cena que a fazenda mudou no servidor (moedas, Gemas, XP).
var _mudou: Callable
## Verdadeiro se o jogador pode abrir estas janelas agora.
var _pode: Callable
## O id do jogador, para o provedor de anúncio.
var _jogador: Callable

var _roleta: Dictionary = {}
var _girando := false
var _season: Dictionary = {}
var _loja: Dictionary = {}
var _ocupado := false
var _relogio_da_roleta := 0.0


func configurar(hud: FarmHud, chamar: Callable, operar: Callable, funcao: Callable, mudou: Callable, pode: Callable, jogador: Callable) -> void:
	_hud = hud
	_chamar = chamar
	_operar = operar
	_funcao = funcao
	_mudou = mudou
	_pode = pode
	_jogador = jogador
	anuncios = Anuncios.new()
	anuncios.name = "Anuncios"
	add_child(anuncios)
	hud.pediu_roleta.connect(abrir_roleta)
	hud.pediu_rankings.connect(abrir_rankings)
	hud.pediu_season.connect(abrir_season)
	hud.pediu_gemas.connect(abrir_loja)
	hud.roleta.pediu_giro.connect(_ao_pedir_giro)
	hud.roleta.pediu_giro_de_gemas.connect(_ao_pedir_giro_de_gemas)
	hud.rankings.pediu.connect(_ao_pedir_ranking)
	hud.season.pediu_nivel.connect(_ao_pedir_nivel)
	hud.season.pediu_passe.connect(_ao_pedir_passe)
	hud.season.pediu_missao.connect(_ao_pedir_missao)
	hud.season.viu_resultado.connect(_ao_ver_resultado)
	hud.premium.pediu_compra.connect(_ao_pedir_compra)
	hud.premium.pediu_diaria.connect(_ao_pedir_diaria)
	hud.premium.pediu_gerenciar.connect(_ao_pedir_gerenciar)
	hud.premium.pediu_teste.connect(_ao_pedir_teste)
	hud.premium.pediu_titulo.connect(_ao_pedir_titulo)
	hud.premium.pediu_roleta.connect(func() -> void:
		hud.premium.fechar()
		abrir_roleta())


func _ready() -> void:
	_conferir_volta_do_pagamento()


func _process(delta: float) -> void:
	# A contagem para o próximo giro anda sozinha enquanto a roleta está aberta.
	if _hud == null or not _hud.roleta.aberta() or _girando or float(_roleta.get("falta_s", 0.0)) <= 0.0:
		return
	_relogio_da_roleta += delta
	if _relogio_da_roleta >= 1.0:
		_roleta["falta_s"] = maxf(0.0, float(_roleta["falta_s"]) - _relogio_da_roleta)
		_relogio_da_roleta = 0.0
		_hud.roleta.definir(_roleta)


## Atualiza o selo do botão da Season sem abrir a janela.
func conferir_season() -> void:
	var resposta: Dictionary = await _chamar.call("season", {})
	if bool(resposta.get("ok", false)):
		_guardar_season(resposta)


func _texto_da_recusa(resultado: Dictionary) -> String:
	var motivo := String(resultado.get("motivo", ""))
	if motivo == "sem_gemas":
		return Textos.t("premium.motivos.sem_gemas", int(resultado.get("falta", 0)))
	if Textos.tem("premium.motivos." + motivo):
		return Textos.t("premium.motivos." + motivo)
	return Textos.t("premium.motivos.outro")


func _fechar_as_outras(menos: JanelaBase) -> void:
	for janela: JanelaBase in [_hud.roleta, _hud.rankings, _hud.season, _hud.premium]:
		if janela != menos:
			janela.fechar()


# --- Roleta ---

func abrir_roleta() -> void:
	if not _pode.call():
		return
	_fechar_as_outras(_hud.roleta)
	_hud.roleta.abrir()
	if _girando:
		return
	_hud.roleta.mostrar_resultado("")
	_hud.roleta.definir({"estado": "carregando"})
	_mostrar_roleta(await _chamar.call("roleta", {}))


func _mostrar_roleta(resposta: Dictionary) -> void:
	if not bool(resposta.get("ok", false)):
		_roleta = {"estado": "sem_conexao"}
		_hud.roleta.definir(_roleta)
		return
	var provedores: Variant = resposta.get("provedores", {})
	anuncios.provedores = provedores if typeof(provedores) == TYPE_DICTIONARY else {}
	anuncios.duracao_do_simulado_s = float(resposta.get("duracao_do_simulado_s", 5.0))
	_roleta = resposta.duplicate()
	_roleta["estado"] = "ok"
	_roleta["simulado"] = anuncios.provedor() == Anuncios.SIMULADO
	_roleta["pendente"] = resposta.get("pendente") != null
	_acertar_espera(resposta)
	_hud.roleta.definir(_roleta)


func _acertar_espera(resposta: Dictionary) -> void:
	var proximo := float(resposta.get("proximo_em", 0.0))
	_roleta["falta_s"] = maxf(0.0, proximo - float(resposta.get("agora", 0.0))) if proximo > 0.0 else 0.0
	_roleta["restantes"] = int(resposta.get("restantes", _roleta.get("restantes", 0)))
	_roleta["gratis_restantes"] = int(resposta.get("gratis_restantes", _roleta.get("gratis_restantes", 0)))
	_relogio_da_roleta = 0.0


## O jogador tocou em "Assistir e girar". É o único caminho para um anúncio.
func _ao_pedir_giro() -> void:
	if _girando:
		return
	_girando = true
	_hud.roleta.definir_ocupada(true)
	var anuncio := ""
	if bool(_roleta.get("pendente", false)):
		# Um giro já assistido que ficou sem prêmio (o jogo fechou no meio).
		var situacao: Dictionary = await _chamar.call("roleta", {})
		anuncio = String(situacao.get("pendente", "")) if situacao.get("pendente") != null else ""
	if anuncio == "":
		var pedido: Dictionary = await _chamar.call("pedir_anuncio", {"p_ponto": "roleta"})
		if not bool(pedido.get("ok", false)):
			_terminar_giro(_texto_da_recusa(pedido))
			return
		anuncio = String(pedido.get("anuncio", ""))
		# O giro grátis do dia já vem confirmado pelo servidor: não tem anúncio.
		var visto: Dictionary = {"ok": true}
		if not bool(pedido.get("gratis", false)):
			visto = await anuncios.mostrar(anuncio, String(_jogador.call()), _hud.roleta)
		if not bool(visto.get("ok", false)):
			_terminar_giro(_texto_da_recusa(visto))
			return
		if bool(visto.get("simulado", false)):
			# O anúncio simulado não tem provedor para avisar o servidor: quem
			# avisa é o jogo. O servidor só aceita com o modo de teste ligado.
			var concluido: Dictionary = await _chamar.call("concluir_anuncio", {"p_anuncio": anuncio})
			if not bool(concluido.get("ok", false)):
				_terminar_giro(_texto_da_recusa(concluido))
				return
	var premio: Dictionary = {}
	for tentativa in TENTATIVAS_DO_PREMIO:
		premio = await _chamar.call("receber_premio", {"p_anuncio": anuncio})
		if bool(premio.get("ok", false)) or String(premio.get("motivo", "")) != "anuncio_nao_confirmado":
			break
		await get_tree().create_timer(ESPERA_DO_PREMIO_S).timeout
	if not bool(premio.get("ok", false)):
		_terminar_giro(_texto_da_recusa(premio))
		return
	var dados: Dictionary = premio.get("premio", {}) if typeof(premio.get("premio")) == TYPE_DICTIONARY else {}
	await _hud.roleta.girar_ate(int(dados.get("indice", 0)))
	# Os limites do dia e da hora mudaram: a situação inteira vem do servidor.
	var situacao: Dictionary = await _chamar.call("roleta", {})
	_girando = false
	if bool(situacao.get("ok", false)):
		_mostrar_roleta(situacao)
	else:
		_roleta["pendente"] = false
		_acertar_espera(premio)
		_hud.roleta.definir(_roleta)
	_hud.roleta.definir_ocupada(false)
	var ganhou := JanelaBase.itens_por_extenso(dados.get("itens", {}))
	_hud.roleta.mostrar_resultado(Textos.t("roleta.ganhou", ganhou))
	_hud.mostrar_aviso(Textos.t("roleta.ganhou", ganhou))
	_mudou.call()


## O jogador tocou no botão da roleta de Gemas, que mostrava `custo`. O
## servidor cobra, sorteia e recusa se o preço não for mais esse.
func _ao_pedir_giro_de_gemas(custo: int) -> void:
	if _girando:
		return
	_girando = true
	_hud.roleta.definir_ocupada(true)
	var resultado: Dictionary = await _operar.call("girar_roleta", {"custo": custo})
	if not bool(resultado.get("ok", false)):
		_terminar_giro(_texto_da_recusa(resultado))
		return
	var dados: Dictionary = resultado.get("premio", {}) if typeof(resultado.get("premio")) == TYPE_DICTIONARY else {}
	await _hud.roleta.girar_ate(int(dados.get("indice", 0)))
	if typeof(resultado.get("roleta")) == TYPE_DICTIONARY:
		_roleta["gemas"] = resultado["roleta"]
	_roleta["saldo_de_gemas"] = int(resultado.get("saldo_de_gemas", _roleta.get("saldo_de_gemas", 0)))
	_girando = false
	_hud.roleta.definir(_roleta)
	_hud.roleta.definir_ocupada(false)
	var ganhou := JanelaBase.itens_por_extenso(dados.get("itens", {}))
	_hud.roleta.mostrar_resultado(Textos.t("roleta.ganhou", ganhou))
	_hud.mostrar_aviso(Textos.t("roleta.ganhou", ganhou))
	_mudou.call()


func _terminar_giro(aviso: String) -> void:
	_girando = false
	_hud.roleta.definir_ocupada(false)
	if aviso != "":
		_hud.mostrar_aviso(aviso)
	_mostrar_roleta(await _chamar.call("roleta", {}))


# --- Rankings ---

func abrir_rankings() -> void:
	if not _pode.call():
		return
	_fechar_as_outras(_hud.rankings)
	_hud.rankings.abrir()


func _ao_pedir_ranking(metrica: String, visao: String, periodo: String) -> void:
	_hud.rankings.definir({"estado": "carregando"})
	var resposta: Dictionary = await _chamar.call("ranking", {"p_metrica": metrica, "p_visao": visao, "p_periodo": periodo})
	if _hud.rankings.metrica() != metrica:
		# O jogador já trocou de aba: esta resposta chegou atrasada.
		return
	if not bool(resposta.get("ok", false)):
		_hud.rankings.definir({"estado": "sem_conexao"})
		return
	var dados := resposta.duplicate()
	dados["estado"] = "ok"
	_hud.rankings.definir(dados)


# --- Season ---

func abrir_season() -> void:
	if not _pode.call():
		return
	_fechar_as_outras(_hud.season)
	if _season.is_empty():
		_hud.season.definir({"estado": "carregando"})
	_hud.season.abrir()
	await _buscar_season()


func _buscar_season() -> void:
	var resposta: Dictionary = await _chamar.call("season", {})
	if not bool(resposta.get("ok", false)):
		_season = {}
		_hud.season.definir({"estado": "sem_conexao"})
		return
	_guardar_season(resposta)


func _guardar_season(resposta: Dictionary) -> void:
	_season = resposta.duplicate()
	_season["estado"] = "ok"
	_hud.season.definir(_season)
	_hud.definir_selo_da_season(JanelaSeason.prontas(_season) + (1 if typeof(_season.get("resultado_anterior")) == TYPE_DICTIONARY else 0))


func _ao_pedir_nivel(nivel: int, trilha: String) -> void:
	if _ocupado:
		return
	_ocupado = true
	var resultado: Dictionary = await _operar.call("resgatar_passe", {"nivel": nivel, "trilha": trilha})
	_ocupado = false
	if not bool(resultado.get("ok", false)):
		_hud.mostrar_aviso(_texto_da_recusa(resultado))
	else:
		_hud.mostrar_aviso(Textos.t("season.ganhou", JanelaBase.itens_por_extenso(resultado.get("itens", {}))))
		_mudou.call()
	await _buscar_season()


func _ao_pedir_passe() -> void:
	if _ocupado:
		return
	_ocupado = true
	var resultado: Dictionary = await _operar.call("comprar_passe", {})
	_ocupado = false
	if not bool(resultado.get("ok", false)):
		_hud.mostrar_aviso(_texto_da_recusa(resultado))
	else:
		_hud.mostrar_aviso(Textos.t("season.passe_liberado"))
		_mudou.call()
	await _buscar_season()


func _ao_pedir_missao(id: String) -> void:
	if _ocupado:
		return
	_ocupado = true
	var resultado: Dictionary = await _operar.call("resgatar_missao_da_season", {"missao": id})
	_ocupado = false
	if not bool(resultado.get("ok", false)):
		_hud.mostrar_aviso(_texto_da_recusa(resultado))
	else:
		_hud.mostrar_aviso(Textos.t("season.ganhou_pontos", JanelaBase.numero(int(resultado.get("pontos", 0)))))
	await _buscar_season()


func _ao_ver_resultado() -> void:
	await _chamar.call("marcar_resultado_da_season_visto", {})
	await _buscar_season()


# --- Loja de Gemas e assinaturas ---

func abrir_loja() -> void:
	if not _pode.call():
		return
	_fechar_as_outras(_hud.premium)
	if _loja.is_empty():
		_hud.premium.definir({"estado": "carregando"})
	_hud.premium.abrir()
	await _buscar_loja()


func _buscar_loja() -> void:
	var resposta: Dictionary = await _chamar.call("loja_premium", {})
	if not bool(resposta.get("ok", false)):
		_loja = {}
		_hud.premium.definir({"estado": "sem_conexao"})
		return
	_loja = resposta.duplicate()
	_loja["estado"] = "ok"
	_loja["canal"] = _canal()
	_hud.premium.definir(_loja)


## O canal de pagamento desta plataforma que o jogo sabe usar, ou "".
func _canal() -> String:
	var canais: Variant = _loja.get("canais", {})
	var canal := String(canais.get(anuncios.plataforma(), "")) if typeof(canais) == TYPE_DICTIONARY else ""
	# O Google Play precisa do plugin de cobrança no export do Android, que
	# ainda não está no projeto (ver docs/SIMULADO.md).
	return canal if canal == "stripe" else ""


func _ao_pedir_compra(produto: String) -> void:
	if _ocupado:
		return
	_ocupado = true
	if bool(_loja.get("simulado", false)):
		var resultado: Dictionary = await _chamar.call("compra_simulada", {"p_produto": produto, "p_acao": "comprar"})
		_ocupado = false
		if not bool(resultado.get("ok", false)):
			_hud.mostrar_aviso(_texto_da_recusa(resultado))
		elif int(resultado.get("gemas", 0)) > 0:
			_hud.mostrar_aviso(Textos.t("premium.compra_de_teste_gemas", int(resultado.get("gemas", 0))))
		else:
			_hud.mostrar_aviso(Textos.t("premium.compra_de_teste_assinatura"))
		_mudou.call()
		await _buscar_loja()
		return
	var resposta: Dictionary = {"ok": false, "motivo": "sem_canal"}
	if _canal() == "stripe":
		resposta = await _funcao.call("stripe-checkout", {"produto": produto})
	_ocupado = false
	if not bool(resposta.get("ok", false)) or String(resposta.get("url", "")) == "":
		_hud.mostrar_aviso(_texto_da_recusa(resposta))
		return
	_abrir_pagina(String(resposta["url"]))
	_hud.mostrar_aviso(Textos.t("premium.pagamento_aberto"))


func _ao_pedir_gerenciar() -> void:
	var atual: Variant = _loja.get("assinatura")
	if typeof(atual) != TYPE_DICTIONARY:
		return
	if String(atual.get("canal", "")) == "google_play":
		_abrir_pagina("https://play.google.com/store/account/subscriptions")
		return
	var resposta: Dictionary = await _funcao.call("stripe-portal", {})
	if not bool(resposta.get("ok", false)) or String(resposta.get("url", "")) == "":
		_hud.mostrar_aviso(_texto_da_recusa(resposta))
		return
	_abrir_pagina(String(resposta["url"]))


func _ao_pedir_teste(acao: String) -> void:
	var resultado: Dictionary = await _chamar.call("compra_simulada", {"p_produto": "assinatura", "p_acao": acao})
	if not bool(resultado.get("ok", false)):
		_hud.mostrar_aviso(_texto_da_recusa(resultado))
	_mudou.call()
	await _buscar_loja()


func _ao_pedir_diaria() -> void:
	if _ocupado:
		return
	_ocupado = true
	var resultado: Dictionary = await _operar.call("resgatar_diaria", {})
	_ocupado = false
	if not bool(resultado.get("ok", false)):
		_hud.mostrar_aviso(_texto_da_recusa(resultado))
	else:
		_hud.mostrar_aviso(Textos.t("premium.diaria_recebida", JanelaBase.itens_por_extenso(resultado.get("itens", resultado))))
		_mudou.call()
	await _buscar_loja()


func _ao_pedir_titulo(titulo: String) -> void:
	var resultado: Dictionary = await _chamar.call("definir_titulo", {"p_titulo": titulo})
	if not bool(resultado.get("ok", false)):
		_hud.mostrar_aviso(_texto_da_recusa(resultado))
	await _buscar_loja()


func _abrir_pagina(endereco: String) -> void:
	if OS.has_feature("web"):
		# A página de pagamento toma o lugar do jogo e devolve o jogador depois.
		JavaScriptBridge.eval("window.location.href = %s;" % JSON.stringify(endereco))
	else:
		OS.shell_open(endereco)


## Na Web, o Stripe devolve o jogador com "?compra=ok" no endereço.
func _conferir_volta_do_pagamento() -> void:
	if not OS.has_feature("web") or _hud == null:
		return
	var volta := String(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('compra') || ''"))
	if volta == "":
		return
	JavaScriptBridge.eval("window.history.replaceState({}, '', window.location.pathname);")
	_hud.mostrar_aviso(Textos.t("premium.pagamento_ok") if volta == "ok" else Textos.t("premium.pagamento_cancelado"))
	if volta == "ok":
		_mudou.call()
