class_name ServidorFalso
extends Servidor
## Servidor de mentira para os testes: guarda uma fazenda na memória, aplica as
## mesmas regras de core/ e responde no formato das funções do banco. Sabe
## fingir os defeitos da rede.

## Id, apelido e código de amigo deste jogador.
var id := "jogador-de-teste"
var apelido := ""
var codigo_de_amigo := "ABC123"
## Os outros jogadores (MundoFalso). Sem mundo, a parte social recusa tudo.
var mundo: MundoFalso
## A Fase 3 (roleta, rankings, Season, loja de Gemas). Sem ela, o servidor
## não conhece essas funções.
var premium: PremiumFalso
## Funções de borda chamadas, na ordem, e o que cada uma responde.
var funcoes_chamadas: Array[String] = []
var respostas_das_funcoes: Dictionary = {}

var fazenda: Farm
var revisao := 0
var save_local_migrado := false
var sessao: Dictionary = {}
## Segundos que o relógio do servidor está à frente do relógio do aparelho.
var adianto := 0.0

## Nada chega ao servidor: toda chamada falha.
var fora_do_ar := false
## A internet responde, mas o servidor não: toda chamada volta com erro dele
## (como HTTP 500, ou uma resposta que o jogo não consegue ler).
var com_defeito := false
## As próximas N chamadas são aplicadas, mas a resposta se perde no caminho.
var respostas_a_perder := 0

## A conta: e-mail e Google vinculados. O código que "chega no e-mail" é
## sempre CODIGO_DO_EMAIL.
const CODIGO_DO_EMAIL := "123456"
var email := ""
var google := false
## Contas que já existem em outro lugar, por e-mail: {"id", "apelido",
## "codigo_de_amigo", "fazenda": Farm.para_dicionario(), "revisao"}.
var contas_por_email: Dictionary = {}
## A conta que o Google devolve em "entrar" (mesmo formato), ou vazio.
var conta_do_google: Dictionary = {}
var _codigo_pedido: Dictionary = {}
## Finge uma assinatura que ainda renova: a exclusão da conta é recusada.
var assinatura_ativa := false
## A conta está na lista de testadores (verba de teste nas Opções).
var testador := false
## Quantas vezes a sessão do aparelho foi esquecida.
var sessoes_esquecidas := 0
## Por que a sessão foi encerrada (Servidor.MOTIVO_*), ou vazio se há sessão.
var motivo_do_encerramento := ""
## O aparelho já sabe (sem rede) se a conta é de convidado.
var conta_conhecida := true

## A meta da semana, no formato de `meta_coletiva` no banco. Os testes mudam
## "total" para fingir o que os amigos colheram.
var meta := {
	"semana": 1, "fim": 0, "agora": 0, "alvo": 600, "total": 0, "minha": 0, "minimo": 100,
	"participantes": 1, "amigos": [], "moedas": 300, "xp": 80, "resgatada": false,
}

## Nome de cada função chamada, na ordem.
var chamadas: Array[String] = []
## Ids de operação aplicados de verdade (sem contar as repetições).
var aplicadas: Array[String] = []
var _resultados: Dictionary = {}


var _config: Dictionary
var _culturas: Dictionary


func _init(config: Dictionary, culturas: Dictionary) -> void:
	_config = config
	_culturas = culturas
	fazenda = Farm.new(config, culturas)


func agora() -> float:
	return Time.get_unix_time_from_system() + adianto


func chamar(funcao: String, parametros: Dictionary = {}) -> Dictionary:
	# A resposta nunca chega no mesmo quadro, como numa rede de verdade.
	await get_tree().process_frame
	if fora_do_ar:
		return {"ok": false, "erro": "sem_conexao"}
	if com_defeito:
		return {"ok": false, "erro": "resposta_ilegivel"}
	if motivo_do_encerramento != "":
		return {"ok": false, "erro": "sem_sessao"}
	chamadas.append(funcao)
	# Vai e volta do JSON, como numa chamada de verdade.
	var recebido: Dictionary = JSON.parse_string(JSON.stringify(parametros))
	var dados: Variant = _atender(funcao, recebido)
	if respostas_a_perder > 0:
		respostas_a_perder -= 1
		return {"ok": false, "erro": "resposta_perdida"}
	return {"ok": true, "dados": JSON.parse_string(JSON.stringify(dados))}


func estado() -> Dictionary:
	# Como no banco: quem pede o estado já recebe as missões do período.
	fazenda.renovar_missoes(agora())
	return {
		"versao": 1,
		"salvo_em": agora(),
		"agora": agora(),
		"revisao": revisao,
		"jogador": {"id": id, "apelido": apelido, "codigo_de_amigo": codigo_de_amigo, "save_local_migrado": save_local_migrado},
		"sessao": sessao.duplicate(true),
		"fazenda": fazenda.para_dicionario(),
	}


func chamar_funcao(nome: String, _corpo: Dictionary = {}) -> Dictionary:
	await get_tree().process_frame
	if fora_do_ar:
		return {"ok": false, "erro": "sem_conexao"}
	funcoes_chamadas.append(nome)
	return {"ok": true, "dados": respostas_das_funcoes.get(nome, {"ok": false, "motivo": "stripe_nao_configurado"})}


## Como public.verba_de_teste no banco.
func _verba_de_teste(pacote: String) -> Dictionary:
	if not testador:
		return {"ok": false, "motivo": "nao_e_testador"}
	var dados := fazenda.para_dicionario()
	match pacote:
		"moedas":
			dados["moedas"] = int(dados["moedas"]) + 1000000
		"gemas":
			dados["gemas"] = int(dados["gemas"]) + 10000
		"nivel":
			dados["nivel"] = int(dados["nivel"]) + 1
			dados["xp"] = 0
		_:
			return {"ok": false, "motivo": "pacote_invalido"}
	fazenda.carregar(dados)
	revisao += 1
	return {"ok": true, "pacote": pacote, "revisao": revisao}


func _atender(funcao: String, parametros: Dictionary) -> Variant:
	if premium != null:
		var da_fase_3: Variant = premium.atender(funcao, parametros)
		if da_fase_3 != null:
			return da_fase_3
	match funcao:
		"entrar", "estado_da_fazenda":
			return estado()
		"sou_testador":
			return {"ok": true, "testador": testador}
		"verba_de_teste":
			return _verba_de_teste(String(parametros.get("p_pacote", "")))
		"aplicar_operacoes":
			var resultados: Array = []
			var todas := true
			for operacao: Dictionary in parametros.get("p_operacoes", []):
				var resultado := _aplicar(String(operacao.get("id", "")), String(operacao.get("tipo", "")), operacao.get("dados", {}))
				todas = todas and bool(resultado.get("ok", false))
				resultados.append(resultado)
			return {"ok": todas, "resultados": resultados, "estado": estado()}
		"migrar_save_local":
			if save_local_migrado or revisao > 0:
				return {"ok": false, "motivo": "ja_migrado"}
			var save: Dictionary = parametros.get("p_save", {})
			fazenda.carregar(save.get("fazenda", {}))
			save_local_migrado = true
			revisao += 1
			return {"ok": true, "estado": estado()}
		"meta_coletiva":
			return _situacao_da_meta()
		"salvar_sessao":
			sessao = parametros.get("p_dados", {})
			return {"ok": true}
		"aplicar_operacao":
			var um := _aplicar(String(parametros.get("p_id", "")), String(parametros.get("p_tipo", "")), parametros.get("p_dados", {}))
			return um
		"definir_apelido":
			var novo := String(parametros.get("p_apelido", "")).strip_edges()
			if novo.length() < 3 or novo.length() > 16:
				return {"ok": false, "motivo": "apelido_invalido", "minimo": 3, "maximo": 16}
			if mundo != null and mundo.apelido_em_uso(novo, id):
				return {"ok": false, "motivo": "apelido_em_uso"}
			apelido = novo
			return {"ok": true, "apelido": novo}
		"excluir_conta":
			if String(parametros.get("p_confirmacao", "")) != "EXCLUIR":
				return {"ok": false, "motivo": "confirmacao_invalida"}
			if assinatura_ativa:
				return {"ok": false, "motivo": "assinatura_ativa"}
			# A conta some; quem chamar depois ganha uma conta nova, vazia.
			_virar({"id": "conta-nova", "codigo_de_amigo": "NOVA01", "fazenda": Farm.new(_config, _culturas).para_dicionario(), "revisao": 0}, false)
			save_local_migrado = false
			return {"ok": true}
	if mundo == null:
		return {"ok": false, "motivo": "funcao_desconhecida"}
	match funcao:
		"pedir_amizade":
			return mundo.pedir_amizade(id, String(parametros.get("p_quem", "")))
		"responder_amizade":
			return mundo.responder_amizade(id, String(parametros.get("p_amizade", "")), bool(parametros.get("p_aceitar", false)))
		"remover_amigo":
			return mundo.remover_amigo(id, String(parametros.get("p_jogador", "")))
		"amigos":
			return mundo.amigos(id)
		"visitar":
			return mundo.visitar(id, String(parametros.get("p_dono", "")))
		"novidades":
			return mundo.novidades(id)
		"marcar_ajudas_vistas":
			return mundo.marcar_ajudas_vistas(id)
	return {"ok": false, "motivo": "funcao_desconhecida"}


func _aplicar(id_op: String, tipo: String, dados: Dictionary) -> Dictionary:
	if _resultados.has(id_op):
		var repetido: Dictionary = (_resultados[id_op] as Dictionary).duplicate(true)
		repetido["repetida"] = true
		return repetido
	# O id vai vazio para as regras: quem cuida de repetição aqui é o livro.
	var resultado: Dictionary
	var da_fase_3: Variant = premium.operar(tipo, dados) if premium != null else null
	if da_fase_3 != null:
		resultado = da_fase_3
	elif tipo == "resgatar_meta":
		resultado = _resgatar_meta()
	elif tipo in ["ajudar", "enviar_presente", "receber_presente"]:
		resultado = mundo.operacao(self.id, tipo, dados) if mundo != null else {"ok": false, "motivo": "operacao_desconhecida"}
	else:
		resultado = Operacoes.aplicar(fazenda, tipo, dados, agora())
	if bool(resultado.get("ok", false)):
		_resultados[id_op] = resultado
		aplicadas.append(id_op)
		revisao += 1
	return resultado


func _situacao_da_meta() -> Dictionary:
	var situacao := meta.duplicate(true)
	situacao["ok"] = true
	situacao["agora"] = agora()
	situacao["fim"] = agora() + 86400.0
	situacao["pode_resgatar"] = not bool(meta["resgatada"]) and int(meta["total"]) >= int(meta["alvo"]) and int(meta["minha"]) >= int(meta["minimo"])
	return situacao


func _resgatar_meta() -> Dictionary:
	if bool(meta["resgatada"]):
		return {"ok": false, "motivo": "ja_resgatada"}
	if int(meta["total"]) < int(meta["alvo"]):
		return {"ok": false, "motivo": "missao_incompleta"}
	if int(meta["minha"]) < int(meta["minimo"]):
		return {"ok": false, "motivo": "contribuicao_baixa"}
	meta["resgatada"] = true
	var estado_atual := fazenda.para_dicionario()
	estado_atual["moedas"] = int(estado_atual["moedas"]) + int(meta["moedas"])
	fazenda.carregar(estado_atual)
	return {"ok": true, "moedas": int(meta["moedas"]), "xp": int(meta["xp"]), "niveis_ganhos": 0}


# --- Conta ---

func conta() -> Dictionary:
	await get_tree().process_frame
	if fora_do_ar or motivo_do_encerramento != "":
		return {"ok": false, "erro": "sem_conexao"}
	return {"ok": true, "anonima": email == "" and not google, "email": email, "email_a_confirmar": "", "google": google}


func pedir_codigo(endereco: String, modo: String) -> Dictionary:
	await get_tree().process_frame
	if fora_do_ar:
		return {"ok": false, "erro": "sem_conexao"}
	chamadas.append("pedir_codigo")
	if modo == MODO_VINCULAR and contas_por_email.has(endereco):
		return {"ok": false, "erro": "email_exists"}
	if modo == MODO_ENTRAR and not contas_por_email.has(endereco) and motivo_do_encerramento == "":
		return {"ok": false, "erro": "otp_disabled"}
	_codigo_pedido = {"email": endereco, "modo": modo}
	return {"ok": true}


func confirmar_codigo(endereco: String, codigo: String, modo: String) -> Dictionary:
	await get_tree().process_frame
	if fora_do_ar:
		return {"ok": false, "erro": "sem_conexao"}
	chamadas.append("confirmar_codigo")
	if codigo != CODIGO_DO_EMAIL or _codigo_pedido.get("email", "") != endereco or _codigo_pedido.get("modo", "") != modo:
		return {"ok": false, "erro": "otp_expired"}
	_codigo_pedido = {}
	if modo == MODO_VINCULAR:
		email = endereco
		return {"ok": true}
	# Depois de sair, um e-mail sem conta começa uma conta nova.
	_virar(contas_por_email.get(endereco, _conta_vazia("conta-de-" + endereco)))
	email = endereco
	return {"ok": true}


func usar_google(modo: String) -> Dictionary:
	await get_tree().process_frame
	if fora_do_ar:
		return {"ok": false, "erro": "sem_conexao"}
	chamadas.append("usar_google")
	if modo == MODO_VINCULAR:
		google = true
		return {"ok": true}
	if conta_do_google.is_empty():
		return {"ok": false, "erro": "google_sem_resposta"}
	_virar(conta_do_google)
	google = true
	return {"ok": true}


func esquecer_sessao() -> void:
	sessoes_esquecidas += 1
	if motivo_do_encerramento != "":
		# Jogar como convidado depois de sair: uma conta nova, vazia.
		motivo_do_encerramento = ""
		_virar(_conta_vazia("convidado-novo"), false)


func conta_guardada() -> Dictionary:
	if not conta_conhecida or motivo_do_encerramento != "":
		return {}
	return {"anonima": email == "" and not google, "email": email, "google": google}


func sair() -> Dictionary:
	await get_tree().process_frame
	chamadas.append("sair")
	motivo_do_encerramento = MOTIVO_SAIU
	return {"ok": true}


func encerrada() -> String:
	return motivo_do_encerramento


## Finge que o servidor recusou a sessão de uma conta vinculada.
func vencer_sessao() -> void:
	motivo_do_encerramento = MOTIVO_VENCEU
	sessao_venceu.emit()


func _conta_vazia(novo_id: String) -> Dictionary:
	return {"id": novo_id, "codigo_de_amigo": "NOVA01", "fazenda": Farm.new(_config, _culturas).para_dicionario(), "revisao": 0}


## Este servidor passa a atender outra conta, como depois de um login.
func _virar(outra: Dictionary, avisar: bool = true) -> void:
	id = String(outra.get("id", "outra-conta"))
	apelido = String(outra.get("apelido", ""))
	codigo_de_amigo = String(outra.get("codigo_de_amigo", "OUTRA1"))
	fazenda.carregar(outra.get("fazenda", {}))
	revisao = int(outra.get("revisao", 1))
	save_local_migrado = true
	email = ""
	google = false
	motivo_do_encerramento = ""
	_resultados.clear()
	aplicadas.clear()
	if avisar:
		conta_trocada.emit()
