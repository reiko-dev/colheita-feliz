class_name MundoFalso
extends RefCounted
## Vários jogadores de mentira no mesmo "servidor", para testar amigos, visita,
## ajuda e presentes. Cada jogador é um ServidorFalso. As regras seguem as do
## banco (supabase/migrations/..._social.sql) com os números de data/social.json.

var jogadores: Dictionary = {}
## {"id", "solicitante", "destinatario", "aceita"}
var amizades: Array = []
## {"id", "remetente", "destinatario", "cultura", "quantidade", "recebido"}
var presentes: Array = []
## {"id", "ajudante", "dono", "x", "y", "cultura", "segundos_reduzidos", "vista"}
var ajudas: Array = []
## {"id", "jogador", "material"} (os de hoje: o mundo falso não vira o dia)
var pedidos_de_material: Array = []
## Ajudas por casa: "dono|x,y" -> quantas.
var ajudas_na_casa: Dictionary = {}

var _social: Dictionary = {}
var _culturas: Dictionary = {}
var _contador := 0


func _init(social: Dictionary, culturas: Dictionary) -> void:
	_social = social
	_culturas = culturas


## Põe um jogador no mundo.
func entrar(servidor: ServidorFalso, id: String, apelido: String, codigo: String) -> void:
	servidor.id = id
	servidor.apelido = apelido
	servidor.codigo_de_amigo = codigo
	servidor.mundo = self
	jogadores[id] = servidor


func apelido_em_uso(apelido: String, menos: String) -> bool:
	for id: String in jogadores:
		if id != menos and String(jogadores[id].apelido).to_lower() == apelido.to_lower():
			return true
	return false


func sao_amigos(a: String, b: String) -> bool:
	var amizade := _amizade_entre(a, b)
	return not amizade.is_empty() and bool(amizade["aceita"])


func cartao(id: String) -> Dictionary:
	var jogador: ServidorFalso = jogadores[id]
	return {"id": id, "apelido": jogador.apelido, "nivel": jogador.fazenda.nivel, "ultima_atividade": jogador.agora()}


func ajudas_restantes(ajudante: String, dono: String) -> Dictionary:
	var hoje := 0
	var nesta := 0
	for ajuda: Dictionary in ajudas:
		if ajuda["ajudante"] == ajudante:
			hoje += 1
			if ajuda["dono"] == dono:
				nesta += 1
	return {
		"hoje": maxi(0, int(_numero("ajuda", "por_dia", 20)) - hoje),
		"nesta_fazenda": maxi(0, int(_numero("ajuda", "por_fazenda_por_dia", 5)) - nesta),
	}


# --- Amigos ---

func pedir_amizade(eu: String, quem: String) -> Dictionary:
	var outro := ""
	for id: String in jogadores:
		var jogador: ServidorFalso = jogadores[id]
		if jogador.codigo_de_amigo == quem.strip_edges().to_upper() or (jogador.apelido != "" and jogador.apelido.to_lower() == quem.strip_edges().to_lower()):
			outro = id
	if outro == "":
		return _recusa("jogador_nao_encontrado")
	if outro == eu:
		return _recusa("voce_mesmo")
	var amizade := _amizade_entre(eu, outro)
	if not amizade.is_empty():
		if amizade["aceita"]:
			return _recusa("ja_sao_amigos")
		if amizade["solicitante"] == eu:
			return _recusa("pedido_ja_enviado")
		amizade["aceita"] = true
		return {"ok": true, "amizade": amizade["id"], "aceita": true, "jogador": cartao(outro)}
	amizade = {"id": _novo_id("amizade"), "solicitante": eu, "destinatario": outro, "aceita": false}
	amizades.append(amizade)
	return {"ok": true, "amizade": amizade["id"], "aceita": false, "jogador": cartao(outro)}


func responder_amizade(eu: String, id: String, aceitar: bool) -> Dictionary:
	for amizade: Dictionary in amizades:
		if amizade["id"] == id and amizade["destinatario"] == eu:
			if amizade["aceita"]:
				return _recusa("ja_sao_amigos")
			if aceitar:
				amizade["aceita"] = true
				return {"ok": true, "amizade": id, "aceita": true, "jogador": cartao(amizade["solicitante"])}
			amizades.erase(amizade)
			return {"ok": true, "amizade": id, "aceita": false}
	return _recusa("pedido_desconhecido")


func remover_amigo(eu: String, outro: String) -> Dictionary:
	var amizade := _amizade_entre(eu, outro)
	if amizade.is_empty():
		return _recusa("vinculo_inexistente")
	amizades.erase(amizade)
	return {"ok": true}


func amigos(eu: String) -> Dictionary:
	var aceitos: Array = []
	var recebidos: Array = []
	var enviados: Array = []
	for amizade: Dictionary in amizades:
		if eu != amizade["solicitante"] and eu != amizade["destinatario"]:
			continue
		var outro: String = amizade["destinatario"] if amizade["solicitante"] == eu else amizade["solicitante"]
		var linha := cartao(outro)
		linha["amizade"] = amizade["id"]
		if amizade["aceita"]:
			linha["presente_enviado_hoje"] = _presente_enviado_hoje(eu, outro)
			linha["ajudas_restantes"] = ajudas_restantes(eu, outro)
			aceitos.append(linha)
		elif amizade["solicitante"] == eu:
			enviados.append(linha)
		else:
			recebidos.append(linha)
	return {"agora": jogadores[eu].agora(), "amigos": aceitos, "pedidos_recebidos": recebidos, "pedidos_enviados": enviados}


func visitar(eu: String, dono: String) -> Dictionary:
	if not jogadores.has(dono) or not sao_amigos(eu, dono):
		return _recusa("nao_sao_amigos")
	var fazenda: Dictionary = (jogadores[dono] as ServidorFalso).fazenda.para_dicionario()
	var casas: Array = []
	for casa: Dictionary in fazenda["casas"]:
		var copia := casa.duplicate()
		copia["ajudas"] = int(ajudas_na_casa.get(_chave(dono, int(casa["x"]), int(casa["y"])), 0))
		casas.append(copia)
	return {
		"ok": true,
		"agora": jogadores[eu].agora(),
		"dono": cartao(dono),
		"revisao": jogadores[dono].revisao,
		"fazenda": {"nivel": fazenda["nivel"], "terrenos": fazenda["terrenos"], "deposito": fazenda["deposito"], "casas": casas},
		"ajudas_restantes": ajudas_restantes(eu, dono),
		"ajudas_por_planta": int(_numero("ajuda", "por_planta", 3)),
	}


func novidades(eu: String) -> Dictionary:
	var minhas_ajudas: Array = []
	for ajuda: Dictionary in ajudas:
		if ajuda["dono"] == eu and not ajuda["vista"]:
			minhas_ajudas.append({"id": ajuda["id"], "de": cartao(ajuda["ajudante"]), "cultura": ajuda["cultura"],
				"x": ajuda["x"], "y": ajuda["y"], "segundos_reduzidos": ajuda["segundos_reduzidos"], "em": 0.0})
	var caixa: Array = []
	for presente: Dictionary in presentes:
		if presente["destinatario"] == eu and not presente["recebido"]:
			caixa.append({"id": presente["id"], "de": cartao(presente["remetente"]), "cultura": presente["cultura"],
				"quantidade": presente["quantidade"], "material": presente.get("material", ""),
				"material_quantidade": presente.get("material_quantidade", 0), "enviado_em": 0.0})
	var pedidos := 0
	for amizade: Dictionary in amizades:
		if amizade["destinatario"] == eu and not amizade["aceita"]:
			pedidos += 1
	var dos_amigos: Array = []
	var meus: Array = []
	for pedido: Dictionary in pedidos_de_material:
		if pedido["jogador"] == eu:
			meus.append(pedido["material"])
		elif sao_amigos(eu, pedido["jogador"]) and not _ja_mandou(eu, pedido["id"]) \
				and _respostas(pedido["id"]) < int(_numero("pedidos", "respostas_por_pedido", 0)):
			dos_amigos.append({"id": pedido["id"], "de": cartao(pedido["jogador"]), "material": pedido["material"], "criado_em": 0.0})
	meus.sort()
	return {"agora": jogadores[eu].agora(), "ajudas": minhas_ajudas, "presentes": caixa, "pedidos_de_amizade": pedidos,
		"pedidos_de_material": dos_amigos, "meus_pedidos_de_hoje": meus}


## Como public.pedir_material: um pedido por material por dia.
func pedir_material(eu: String, material: String) -> Dictionary:
	var fazenda := (jogadores[eu] as ServidorFalso).fazenda
	var dados := fazenda.dados_do_material(material)
	if dados.is_empty():
		return _recusa("material_desconhecido")
	var minimo := maxi(1, int(dados.get("nivel_minimo", 1)))
	if fazenda.nivel < minimo:
		return {"ok": false, "motivo": "nivel_baixo", "nivel": minimo}
	for pedido: Dictionary in pedidos_de_material:
		if pedido["jogador"] == eu and pedido["material"] == material:
			return _recusa("pedido_ja_feito")
	var novo := {"id": _novo_id("pedido"), "jogador": eu, "material": material}
	pedidos_de_material.append(novo)
	return {"ok": true, "pedido": novo["id"], "material": material}


## Como public.mandar_material: o amigo manda 1, de graça, uma vez por pedido.
func mandar_material(eu: String, id: String) -> Dictionary:
	for pedido: Dictionary in pedidos_de_material:
		if pedido["id"] != id:
			continue
		if pedido["jogador"] == eu:
			return _recusa("voce_mesmo")
		if not sao_amigos(eu, pedido["jogador"]):
			return _recusa("nao_sao_amigos")
		if _ja_mandou(eu, id):
			return _recusa("pedido_ja_atendido")
		if _respostas(id) >= int(_numero("pedidos", "respostas_por_pedido", 0)):
			return _recusa("pedido_completo")
		var quantidade := maxi(1, int(_numero("pedidos", "material_por_resposta", 1)))
		var presente := {"id": _novo_id("presente"), "remetente": eu, "destinatario": pedido["jogador"], "cultura": "",
			"quantidade": 0, "material": pedido["material"], "material_quantidade": quantidade, "recebido": false, "pedido": id}
		presentes.append(presente)
		return {"ok": true, "presente": presente["id"], "material": pedido["material"], "material_quantidade": quantidade,
			"para": cartao(pedido["jogador"])}
	return _recusa("pedido_desconhecido")


func _ja_mandou(eu: String, pedido: String) -> bool:
	for presente: Dictionary in presentes:
		if String(presente.get("pedido", "")) == pedido and presente["remetente"] == eu:
			return true
	return false


func _respostas(pedido: String) -> int:
	var quantas := 0
	for presente: Dictionary in presentes:
		if String(presente.get("pedido", "")) == pedido:
			quantas += 1
	return quantas


func marcar_ajudas_vistas(eu: String) -> Dictionary:
	var quantas := 0
	for ajuda: Dictionary in ajudas:
		if ajuda["dono"] == eu and not ajuda["vista"]:
			ajuda["vista"] = true
			quantas += 1
	return {"ok": true, "quantas": quantas}


# --- Operações sociais ---

func operacao(eu: String, tipo: String, dados: Dictionary) -> Dictionary:
	match tipo:
		"ajudar":
			return _ajudar(eu, dados)
		"enviar_presente":
			return _enviar_presente(eu, dados)
		"receber_presente":
			return _receber_presente(eu, dados)
	return _recusa("operacao_desconhecida")


func _ajudar(eu: String, dados: Dictionary) -> Dictionary:
	var dono := String(dados.get("dono", ""))
	var casa := Vector2i(int(dados.get("x", 0)), int(dados.get("y", 0)))
	if dono == eu:
		return _recusa("voce_mesmo")
	if not jogadores.has(dono) or not sao_amigos(eu, dono):
		return _recusa("nao_sao_amigos")
	var servidor: ServidorFalso = jogadores[dono]
	var fazenda := servidor.fazenda
	if fazenda.estado_da_casa(casa) != Farm.Estado.PLANTADO:
		return _recusa("nada_plantado")
	var cultura := fazenda.cultura_da_casa(casa)
	var duracao := float((_culturas[cultura] as Dictionary).get("tempo_crescimento_s", 0.0))
	var restante := fazenda.plantado_em(casa) + duracao - servidor.agora()
	if restante <= 0.0:
		return _recusa("ja_madura")
	var chave := _chave(dono, casa.x, casa.y)
	if int(ajudas_na_casa.get(chave, 0)) >= int(_numero("ajuda", "por_planta", 3)):
		return _recusa("planta_ja_ajudada")
	var restantes := ajudas_restantes(eu, dono)
	if int(restantes["hoje"]) <= 0:
		return _recusa("limite_diario")
	if int(restantes["nesta_fazenda"]) <= 0:
		return _recusa("limite_da_fazenda")
	var reducao := restante * clampf(float(_numero("ajuda", "fracao_do_tempo_restante", 0.1)), 0.0, 1.0)
	var xp := int(_numero("ajuda", "xp", 1))
	fazenda.definir_plantado_em(casa, fazenda.plantado_em(casa) - reducao)
	ajudas_na_casa[chave] = int(ajudas_na_casa.get(chave, 0)) + 1
	ajudas.append({"id": _novo_id("ajuda"), "ajudante": eu, "dono": dono, "x": casa.x, "y": casa.y,
		"cultura": cultura, "segundos_reduzidos": reducao, "vista": false})
	servidor.revisao += 1
	var subiu: int = (jogadores[eu] as ServidorFalso).fazenda.call("_ganhar_xp", xp)
	return {"ok": true, "segundos_reduzidos": reducao, "xp": xp, "niveis_ganhos": subiu,
		"plantado_em": fazenda.plantado_em(casa), "restantes": ajudas_restantes(eu, dono)}


func _enviar_presente(eu: String, dados: Dictionary) -> Dictionary:
	var amigo := String(dados.get("amigo", ""))
	var cultura := String(dados.get("cultura", ""))
	if not _culturas.has(cultura):
		return _recusa("cultura_desconhecida")
	if amigo == eu:
		return _recusa("voce_mesmo")
	if not jogadores.has(amigo) or not sao_amigos(eu, amigo):
		return _recusa("nao_sao_amigos")
	var minimo := int((_culturas[cultura] as Dictionary).get("nivel_minimo", 1))
	if (jogadores[eu] as ServidorFalso).fazenda.nivel < minimo:
		return {"ok": false, "motivo": "nivel_baixo", "nivel": minimo}
	if _presente_enviado_hoje(eu, amigo):
		return _recusa("presente_ja_enviado")
	var quantidade := maxi(1, int(_numero("presentes", "sementes_por_presente", 2)))
	# O material de obra que vai junto, como no servidor.
	var material := String(dados.get("material", ""))
	var quanto_material := 0
	if material != "":
		if (jogadores[eu] as ServidorFalso).fazenda.dados_do_material(material).is_empty():
			return _recusa("material_desconhecido")
		quanto_material = maxi(0, int(_numero("presentes", "materiais_por_presente", 0)))
	if quanto_material == 0:
		material = ""
	var presente := {"id": _novo_id("presente"), "remetente": eu, "destinatario": amigo, "cultura": cultura,
		"quantidade": quantidade, "material": material, "material_quantidade": quanto_material, "recebido": false}
	presentes.append(presente)
	return {"ok": true, "presente": presente["id"], "cultura": cultura, "quantidade": quantidade,
		"material": material, "material_quantidade": quanto_material}


func _receber_presente(eu: String, dados: Dictionary) -> Dictionary:
	for presente: Dictionary in presentes:
		if presente["id"] == String(dados.get("presente", "")) and presente["destinatario"] == eu:
			if presente["recebido"]:
				return _recusa("presente_ja_recebido")
			presente["recebido"] = true
			var fazenda := (jogadores[eu] as ServidorFalso).fazenda
			if _culturas.has(presente["cultura"]):
				fazenda.sementes[presente["cultura"]] = int(fazenda.sementes.get(presente["cultura"], 0)) + int(presente["quantidade"])
			var material := String(presente.get("material", ""))
			if material != "":
				fazenda.materiais[material] = fazenda.quantos_materiais(material) + int(presente["material_quantidade"])
			return {"ok": true, "cultura": presente["cultura"], "quantidade": presente["quantidade"], "de": presente["remetente"],
				"material": material, "material_quantidade": int(presente.get("material_quantidade", 0))}
	return _recusa("presente_desconhecido")


# --- Apoio ---

func _presente_enviado_hoje(de: String, para: String) -> bool:
	for presente: Dictionary in presentes:
		if presente["remetente"] == de and presente["destinatario"] == para and String(presente.get("pedido", "")) == "":
			return true
	return false


func _amizade_entre(a: String, b: String) -> Dictionary:
	for amizade: Dictionary in amizades:
		if (amizade["solicitante"] == a and amizade["destinatario"] == b) or (amizade["solicitante"] == b and amizade["destinatario"] == a):
			return amizade
	return {}


func _numero(grupo: String, chave: String, padrao: float) -> float:
	var dados: Variant = _social.get(grupo, {})
	if typeof(dados) != TYPE_DICTIONARY:
		return padrao
	return float(dados.get(chave, padrao))


func _chave(dono: String, x: int, y: int) -> String:
	return "%s|%d,%d" % [dono, x, y]


func _novo_id(prefixo: String) -> String:
	_contador += 1
	return "%s-%d" % [prefixo, _contador]


func _recusa(motivo: String) -> Dictionary:
	return {"ok": false, "motivo": motivo}
