class_name PremiumFalso
extends RefCounted
## A Fase 3 do servidor de mentira: roleta, rankings, Season e loja de Gemas,
## com os dados de data/monetizacao.json e data/season.json. É uma versão
## curta das funções do banco, só para a cena ter com quem falar nos testes.
## As regras de verdade são as de supabase/migrations, testadas em
## supabase/tests/07_fase_3.sql.

var servidor: ServidorFalso
var monetizacao: Dictionary
var season_cfg: Dictionary

## Roleta
var aceita_confirmacao_do_cliente := true
var intervalo_s := 60.0
var duracao_do_simulado_s := 0.2
## Índice do prêmio que o próximo giro dá.
var proximo_premio := 1
## [{id, confirmado, entregue, premio, em}]
var anuncios: Array = []

## Rankings: linhas por "metrica|visao|periodo".
var placares: Dictionary = {}

## Season
var pontos := 0
var passe_premium := false
var gratis_resgatados: Array = []
var premium_resgatados: Array = []
var missoes_resgatadas: Array = []
var progresso_das_missoes: Dictionary = {}
var resultado_anterior: Variant = null

## Loja
var simulado := true
var assinatura: Variant = null
var diaria_pega := false
var pacotes_comprados: Array = []
var titulos: Array = []
var titulo := ""
var _contador := 0


func _init(do_servidor: ServidorFalso) -> void:
	servidor = do_servidor
	monetizacao = Regras.ler("res://data/monetizacao.json")
	season_cfg = Regras.ler("res://data/season.json")


func _recusa(motivo: String, mais: Dictionary = {}) -> Dictionary:
	var resposta := {"ok": false, "motivo": motivo}
	resposta.merge(mais)
	return resposta


## Atende uma função. Nulo se a função não é da Fase 3.
func atender(funcao: String, parametros: Dictionary) -> Variant:
	match funcao:
		"roleta":
			return _roleta()
		"pedir_anuncio":
			return _pedir_anuncio()
		"concluir_anuncio":
			return _concluir_anuncio(String(parametros.get("p_anuncio", "")))
		"receber_premio":
			return _receber_premio(String(parametros.get("p_anuncio", "")))
		"ranking":
			return _ranking(String(parametros.get("p_metrica", "")), String(parametros.get("p_visao", "global")), String(parametros.get("p_periodo", "geral")))
		"season":
			return _season()
		"marcar_resultado_da_season_visto":
			resultado_anterior = null
			return {"ok": true, "marcados": 1}
		"loja_premium":
			return _loja()
		"compra_simulada":
			return _compra_simulada(String(parametros.get("p_produto", "")), String(parametros.get("p_acao", "comprar")))
		"definir_titulo":
			var novo := String(parametros.get("p_titulo", ""))
			if novo != "" and not _meus_titulos().has(novo):
				return _recusa("titulo_desconhecido")
			titulo = novo
			return {"ok": true, "titulo": novo}
	return null


## Aplica uma operação. Nulo se o tipo não é da Fase 3.
func operar(tipo: String, dados: Dictionary) -> Variant:
	match tipo:
		"resgatar_passe":
			return _resgatar_passe(int(dados.get("nivel", 0)), String(dados.get("trilha", "gratis")))
		"comprar_passe":
			return _comprar_passe()
		"resgatar_missao_da_season":
			return _resgatar_missao(String(dados.get("missao", "")))
		"resgatar_diaria":
			return _resgatar_diaria()
	return null


## Entrega itens na fazenda do servidor, como privado.entregar no banco.
func entregar(itens: Dictionary) -> Dictionary:
	var estado := servidor.fazenda.para_dicionario()
	var entregue := {}
	for chave: String in ["moedas", "gemas"]:
		if int(itens.get(chave, 0)) != 0:
			estado[chave] = maxi(0, int(estado[chave]) + int(itens[chave]))
			entregue[chave] = int(itens[chave])
	if int(itens.get("xp", 0)) > 0:
		estado["xp"] = int(estado["xp"]) + int(itens["xp"])
		entregue["xp"] = int(itens["xp"])
	var sementes: Dictionary = estado["sementes"]
	if int(itens.get("sementes_da_melhor", 0)) > 0:
		sementes["milho"] = int(sementes.get("milho", 0)) + int(itens["sementes_da_melhor"])
		entregue["sementes"] = {"milho": int(itens["sementes_da_melhor"])}
	var guardados: Dictionary = estado["guardados"]
	if typeof(itens.get("objetos")) == TYPE_DICTIONARY:
		for objeto: String in itens["objetos"]:
			guardados[objeto] = int(guardados.get(objeto, 0)) + int(itens["objetos"][objeto])
		entregue["objetos"] = itens["objetos"]
	if String(itens.get("titulo", "")) != "":
		var novo := String(itens["titulo"]).replace("%s", "Festa do Milho")
		if not titulos.has(novo):
			titulos.append(novo)
		entregue["titulo"] = novo
	servidor.fazenda.carregar(estado)
	servidor.revisao += 1
	return entregue


func _bonus() -> Dictionary:
	if typeof(assinatura) != TYPE_DICTIONARY or String(assinatura["estado"]) == "expirado":
		return {}
	return (monetizacao["assinaturas"]["planos"][assinatura["plano"]]["bonus"] as Dictionary).duplicate()


## Põe os bônus da assinatura na fazenda do servidor, como o estado do banco.
func acertar_bonus() -> void:
	servidor.fazenda.bonus = _bonus()


# --- Roleta ---

func _cfg_da_roleta() -> Dictionary:
	return monetizacao["anuncios"]["roleta"]


func _giros() -> int:
	var total := 0
	for anuncio: Dictionary in anuncios:
		if bool(anuncio["confirmado"]):
			total += 1
	return total


func _proximo_em() -> float:
	var ultimo := 0.0
	for anuncio: Dictionary in anuncios:
		if bool(anuncio["confirmado"]):
			ultimo = maxf(ultimo, float(anuncio["em"]))
	return ultimo + intervalo_s if ultimo > 0.0 and ultimo + intervalo_s > servidor.agora() else 0.0


func _roleta() -> Dictionary:
	var premios: Array = []
	var total := 0.0
	for premio: Dictionary in _cfg_da_roleta()["premios"]:
		total += float(premio["peso"])
	for premio: Dictionary in _cfg_da_roleta()["premios"]:
		premios.append({"id": premio["id"], "nome": premio["nome"], "itens": premio["itens"], "chance_pct": snappedf(100.0 * float(premio["peso"]) / total, 0.1)})
	var pendente: Variant = null
	for anuncio: Dictionary in anuncios:
		if bool(anuncio["confirmado"]) and not bool(anuncio["entregue"]):
			pendente = anuncio["id"]
	return {
		"ok": true, "agora": servidor.agora(), "por_dia": int(_cfg_da_roleta()["por_dia"]),
		"restantes": maxi(0, int(_cfg_da_roleta()["por_dia"]) - _giros()), "proximo_em": _proximo_em(),
		"premios": premios, "pendente": pendente,
		"provedores": {"web": "simulado", "android": "simulado", "ios": "simulado"},
		"duracao_do_simulado_s": duracao_do_simulado_s, "aceita_confirmacao_do_cliente": aceita_confirmacao_do_cliente,
	}


func _pedir_anuncio() -> Dictionary:
	if _giros() >= int(_cfg_da_roleta()["por_dia"]):
		return _recusa("limite_diario")
	if _proximo_em() > 0.0:
		return _recusa("cedo_demais", {"falta": _proximo_em() - servidor.agora()})
	_contador += 1
	var id := "anuncio-%d" % _contador
	anuncios.append({"id": id, "confirmado": false, "entregue": false, "premio": {}, "em": 0.0})
	return {"ok": true, "anuncio": id}


func _achar(id: String) -> Dictionary:
	for anuncio: Dictionary in anuncios:
		if String(anuncio["id"]) == id:
			return anuncio
	return {}


func _concluir_anuncio(id: String) -> Dictionary:
	var anuncio := _achar(id)
	if anuncio.is_empty():
		return _recusa("anuncio_desconhecido")
	if not aceita_confirmacao_do_cliente:
		return _recusa("confirmacao_do_cliente_desligada")
	anuncio["confirmado"] = true
	anuncio["em"] = servidor.agora()
	return {"ok": true}


func _receber_premio(id: String) -> Dictionary:
	var anuncio := _achar(id)
	if anuncio.is_empty():
		return _recusa("anuncio_desconhecido")
	var mais := {"restantes": maxi(0, int(_cfg_da_roleta()["por_dia"]) - _giros()), "proximo_em": _proximo_em(), "agora": servidor.agora()}
	if bool(anuncio["entregue"]):
		mais.merge({"ok": true, "premio": anuncio["premio"], "repetida": true})
		return mais
	if not bool(anuncio["confirmado"]):
		return _recusa("anuncio_nao_confirmado")
	var premios: Array = _cfg_da_roleta()["premios"]
	var premio: Dictionary = premios[proximo_premio % premios.size()]
	anuncio["entregue"] = true
	anuncio["premio"] = {"id": premio["id"], "nome": premio["nome"], "indice": proximo_premio % premios.size(), "itens": entregar(premio["itens"])}
	mais.merge({"ok": true, "premio": anuncio["premio"]})
	return mais


# --- Rankings ---

func _ranking(metrica: String, visao: String, periodo: String) -> Dictionary:
	if not (monetizacao["rankings"]["metricas"] as Dictionary).has(metrica):
		return _recusa("metrica_desconhecida")
	var linhas: Array = placares.get("%s|%s|%s" % [metrica, visao, periodo], [])
	var eu: Variant = null
	for linha: Dictionary in linhas:
		if bool(linha.get("eu", false)):
			eu = {"posicao": linha["posicao"], "valor": linha["valor"]}
	return {"ok": true, "metrica": metrica, "visao": visao, "periodo": periodo, "linhas": linhas, "eu": eu, "total": linhas.size(), "agora": servidor.agora()}


# --- Season ---

func _nivel() -> int:
	var niveis: Array = season_cfg["passe"]["niveis"]
	@warning_ignore("integer_division")
	return mini(niveis.size(), pontos / int(season_cfg["passe"]["pontos_por_nivel"]))


func _season() -> Dictionary:
	var niveis: Array = []
	var lista: Array = season_cfg["passe"]["niveis"]
	for i in lista.size():
		niveis.append({
			"nivel": i + 1, "gratis": lista[i]["gratis"], "premium": lista[i]["premium"], "liberado": i + 1 <= _nivel(),
			"gratis_resgatado": gratis_resgatados.has(i + 1), "premium_resgatado": premium_resgatados.has(i + 1),
		})
	var missoes: Array = []
	for missao: Dictionary in season_cfg["missoes"]:
		missoes.append({
			"id": missao["id"], "texto": missao["texto"], "alvo": int(missao["alvo"]), "pontos": int(missao["pontos"]),
			"progresso": mini(int(missao["alvo"]), int(progresso_das_missoes.get(missao["id"], 0))),
			"resgatada": missoes_resgatadas.has(missao["id"]),
		})
	return {
		"ok": true, "ativa": true, "agora": servidor.agora(), "numero": 1, "tema": "milho", "nome": "Festa do Milho", "cultura": "milho",
		"bonus_da_cultura_pct": int(season_cfg["pontos"]["bonus_da_cultura_pct"]),
		"comeca_em": servidor.agora() - 86400.0, "termina_em": servidor.agora() + 29.0 * 86400.0,
		"pontos": pontos, "pontos_por_nivel": int(season_cfg["passe"]["pontos_por_nivel"]), "nivel": _nivel(),
		"premium": passe_premium, "preco_premium": int(season_cfg["passe"]["preco_premium_gemas"]),
		"gemas": servidor.fazenda.gemas, "posicao": 3 if pontos > 0 else 1,
		"niveis": niveis, "missoes": missoes, "resultado_anterior": resultado_anterior,
	}


func _resgatar_passe(nivel: int, trilha: String) -> Dictionary:
	var lista: Array = season_cfg["passe"]["niveis"]
	if nivel < 1 or nivel > lista.size() or not trilha in ["gratis", "premium"]:
		return _recusa("nivel_desconhecido")
	if nivel > _nivel():
		return _recusa("nivel_bloqueado")
	if trilha == "premium" and not passe_premium:
		return _recusa("sem_passe_premium")
	var feitos := gratis_resgatados if trilha == "gratis" else premium_resgatados
	if feitos.has(nivel):
		return _recusa("ja_resgatada")
	feitos.append(nivel)
	return {"ok": true, "nivel": nivel, "trilha": trilha, "itens": entregar(lista[nivel - 1][trilha])}


func _comprar_passe() -> Dictionary:
	if passe_premium:
		return _recusa("ja_tem")
	var preco := int(season_cfg["passe"]["preco_premium_gemas"])
	if servidor.fazenda.gemas < preco:
		return _recusa("sem_gemas", {"falta": preco - servidor.fazenda.gemas})
	entregar({"gemas": -preco})
	passe_premium = true
	return {"ok": true, "gemas": -preco}


func _resgatar_missao(id: String) -> Dictionary:
	for missao: Dictionary in season_cfg["missoes"]:
		if String(missao["id"]) != id:
			continue
		if missoes_resgatadas.has(id):
			return _recusa("ja_resgatada")
		if int(progresso_das_missoes.get(id, 0)) < int(missao["alvo"]):
			return _recusa("missao_incompleta")
		missoes_resgatadas.append(id)
		pontos += int(missao["pontos"])
		return {"ok": true, "missao": id, "pontos": int(missao["pontos"])}
	return _recusa("missao_desconhecida")


# --- Loja de Gemas e assinaturas ---

func _meus_titulos() -> Array:
	var lista := titulos.duplicate()
	if not _bonus().is_empty():
		var do_plano := String(monetizacao["assinaturas"]["planos"][assinatura["plano"]].get("titulo", ""))
		if do_plano != "":
			lista.append(do_plano)
	return lista


func _loja() -> Dictionary:
	var pacotes: Array = []
	var todos: Dictionary = monetizacao["pagamentos"]["pacotes"]
	for id: String in todos:
		if bool(todos[id].get("uma_vez", false)) and pacotes_comprados.has(id):
			continue
		var pacote: Dictionary = (todos[id] as Dictionary).duplicate()
		pacote["id"] = id
		pacotes.append(pacote)
	pacotes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("ordem", 0)) < int(b.get("ordem", 0)))
	var resumo: Variant = null
	var diaria: Variant = null
	if not _bonus().is_empty():
		var plano: Dictionary = monetizacao["assinaturas"]["planos"][assinatura["plano"]]
		resumo = {"plano": assinatura["plano"], "periodo": assinatura["periodo"], "estado": assinatura["estado"], "canal": "simulado",
			"vale_ate": assinatura["vale_ate"], "nome": plano.get("nome", assinatura["plano"])}
		diaria = {"itens": plano["diaria"], "disponivel": not diaria_pega}
	return {
		"ok": true, "agora": servidor.agora(), "gemas": servidor.fazenda.gemas, "simulado": simulado,
		"canais": monetizacao["pagamentos"]["canais"], "pacotes": pacotes,
		"planos": monetizacao["assinaturas"]["planos"], "periodos": monetizacao["assinaturas"]["periodos"],
		"assinatura": resumo, "diaria": diaria, "titulo": titulo if _meus_titulos().has(titulo) else "", "titulos": _meus_titulos(),
	}


func _compra_simulada(produto: String, acao: String) -> Dictionary:
	if not simulado:
		return _recusa("simulado_desligado")
	if acao == "comprar":
		var partes := produto.split(":")
		if partes[0] == "assinatura" and partes.size() == 3:
			if not _bonus().is_empty():
				return _recusa("ja_assina")
			if not (monetizacao["assinaturas"]["planos"] as Dictionary).has(partes[1]):
				return _recusa("produto_desconhecido")
			assinatura = {"plano": partes[1], "periodo": partes[2], "estado": "ativo", "vale_ate": servidor.agora() + 30.0 * 86400.0}
			acertar_bonus()
			servidor.revisao += 1
			return {"ok": true, "estado": "ativo", "simulado": true}
		var todos: Dictionary = monetizacao["pagamentos"]["pacotes"]
		if not todos.has(produto):
			return _recusa("produto_desconhecido")
		if bool(todos[produto].get("uma_vez", false)) and pacotes_comprados.has(produto):
			return _recusa("oferta_encerrada")
		pacotes_comprados.append(produto)
		entregar({"gemas": int(todos[produto]["gemas"])})
		return {"ok": true, "gemas": int(todos[produto]["gemas"]), "simulado": true}
	if typeof(assinatura) != TYPE_DICTIONARY:
		return _recusa("direito_desconhecido")
	match acao:
		"renovar":
			assinatura["estado"] = "ativo"
			assinatura["vale_ate"] = float(assinatura["vale_ate"]) + 30.0 * 86400.0
		"cancelar":
			assinatura["estado"] = "cancelado"
		"expirar":
			assinatura["estado"] = "expirado"
	acertar_bonus()
	servidor.revisao += 1
	return {"ok": true, "estado": assinatura["estado"], "simulado": true}


func _resgatar_diaria() -> Dictionary:
	if _bonus().is_empty():
		return _recusa("sem_assinatura")
	if diaria_pega:
		return _recusa("ja_resgatada")
	diaria_pega = true
	return {"ok": true, "itens": entregar(monetizacao["assinaturas"]["planos"][assinatura["plano"]]["diaria"])}
