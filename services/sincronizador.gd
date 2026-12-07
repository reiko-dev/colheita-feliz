class_name Sincronizador
extends Node
## Mantém o jogo e o servidor iguais, mesmo com a rede caindo.
##
## O jogo aplica cada ação na hora, na Farm do aparelho (é a previsão), e
## registra a mesma ação aqui. As ações ficam numa fila gravada em disco e
## sobem em lotes para `aplicar_operacoes`. Cada uma leva um id: se a resposta
## se perder e o lote subir de novo, o servidor não aplica duas vezes.
##
## Quem manda é o servidor. Quando a fila esvazia, o estado que ele devolveu
## sai pelo sinal `estado_recebido`, e a cena confere se bate com o que mostrou.
##
## Na primeira entrada de uma conta nova, o save que já existia no aparelho
## sobe para a conta por `migrar_save_local`, uma única vez.

## O servidor respondeu com o estado da fazenda (formato de SaveData, mais
## "agora", "revisao" e "jogador") e não há nada na fila. `houve_recusa` diz
## se o servidor recusou alguma ação desde o último aviso.
signal estado_recebido(estado: Dictionary, houve_recusa: bool)
## Mudou a conexão ou o tamanho da fila.
signal situacao_mudou

const CAMINHO_DA_FILA := "user://fila_de_operacoes.json"

## Quantas ações sobem por chamada (o servidor aceita até 100).
var tamanho_do_lote := 50
## Espera depois de uma ação para juntar as próximas no mesmo lote.
var espera_para_juntar := 0.3
## Depois de uma falha de rede, espera isto e dobra a cada nova falha.
var espera_inicial := 2.0
var espera_maxima := 60.0
## Com a fila vazia, de quanto em quanto tempo confere se o servidor mudou
## (um amigo ajudou, o jogador jogou em outro aparelho).
var intervalo_de_conferencia := 60.0

var servidor: Servidor
var caminho_da_fila := CAMINHO_DA_FILA
## Chamada na hora de migrar: devolve o save atual (formato de SaveData), ou
## um dicionário vazio se não há save do aparelho para levar.
var fornecer_save := Callable()

## Segundos a somar na hora do aparelho para chegar na hora do servidor.
var diferenca_do_relogio := 0.0
## A última chamada ao servidor deu certo.
var conectado := false
## Quando `conectado` é falso: a internet respondeu, mas o servidor recusou ou
## mandou algo que o jogo não leu. Falso quando é falta de rede mesmo.
var falha_do_servidor := false
## `entrar()` já respondeu nesta sessão.
var entrou := false
## Alguma chamada já terminou, bem ou mal. Antes disso não dá para dizer que
## o jogo está sem conexão.
var tentou := false
## {"id", "apelido", "codigo_de_amigo", "save_local_migrado"} do servidor.
var jogador: Dictionary = {}
## Última revisão da fazenda que o servidor informou.
var revisao := -1

var _fila: Array = []
var _ocupado := false
var _houve_recusa := false
var _espera := 0.0
var _falhas_seguidas := 0
var _desde_a_conferencia := 0.0
var _sessao_pendente: Variant = null
var _sessao_enviada := ""
## Sobe a cada troca de conta: resposta pedida antes da troca é descartada.
var _geracao := 0


func _ready() -> void:
	_fila = _ler_fila()


func _process(delta: float) -> void:
	_desde_a_conferencia += delta
	if _ocupado or servidor == null:
		return
	if servidor.encerrada() != "":
		# O jogador saiu da conta: nada sobe até ele entrar de novo.
		return
	if _espera > 0.0:
		_espera -= delta
		return
	if not entrou:
		_entrar()
	elif not _fila.is_empty():
		_enviar()
	elif _sessao_pendente != null:
		_enviar_sessao()
	elif _desde_a_conferencia >= intervalo_de_conferencia:
		_conferir()


# --- O que a cena usa ---

## Registra uma ação que o jogo já aplicou na Farm do aparelho.
func registrar(tipo: String, dados: Dictionary, id: String) -> void:
	_fila.append({"id": id, "tipo": tipo, "dados": dados})
	_gravar_fila()
	if _falhas_seguidas == 0:
		_espera = maxf(_espera, espera_para_juntar)
	situacao_mudou.emit()


## Quantas ações ainda não chegaram ao servidor.
func pendentes() -> int:
	return _fila.size()


## As ações da fila, na ordem, para refazer em cima de um estado do servidor.
func fila() -> Array:
	return _fila.duplicate(true)


## A hora do servidor para uma hora do aparelho.
func hora_do_servidor(hora_do_aparelho: float) -> float:
	return hora_do_aparelho + diferenca_do_relogio


## Guarda no servidor as escolhas do jogador fora das regras. Sobe quando a
## fila está vazia; só a última versão interessa.
func definir_sessao(dados: Dictionary) -> void:
	var texto := JSON.stringify(dados)
	if texto == _sessao_enviada:
		_sessao_pendente = null
		return
	_sessao_pendente = dados.duplicate(true)


## Pede o estado ao servidor agora, sem esperar o intervalo (o jogo voltou do
## fundo, por exemplo).
func conferir_agora() -> void:
	_desde_a_conferencia = intervalo_de_conferencia


## A sessão passou a ser de outra conta: esquece a fila e o que sabia da conta
## anterior e entra de novo. O que estava na fila era da outra conta.
func recomecar() -> void:
	_geracao += 1
	_ocupado = false
	_fila.clear()
	_gravar_fila()
	entrou = false
	revisao = -1
	jogador = {}
	_houve_recusa = false
	_sessao_pendente = null
	_sessao_enviada = ""
	_espera = 0.0
	_falhas_seguidas = 0
	situacao_mudou.emit()


## Chamada direta ao servidor, para o que só existe com rede: amigos, visita,
## ajuda e presentes. Corrotina. Devolve o mesmo que `Servidor.chamar`.
func pedir(funcao: String, parametros: Dictionary = {}) -> Dictionary:
	if servidor == null or not entrou:
		return {"ok": false, "erro": "sem_conexao"}
	return await servidor.chamar(funcao, parametros)


## Chamada a uma função de borda (pagamentos). Corrotina.
func pedir_funcao(nome: String, corpo: Dictionary = {}) -> Dictionary:
	if servidor == null or not entrou:
		return {"ok": false, "erro": "sem_conexao"}
	return await servidor.chamar_funcao(nome, corpo)


# --- Passos ---

func _entrar() -> void:
	_ocupado = true
	var geracao := _geracao
	var resposta: Dictionary = await servidor.chamar("entrar", {})
	if geracao != _geracao:
		return
	if not _chegou(resposta) or typeof(resposta.get("dados")) != TYPE_DICTIONARY:
		_falhou(resposta)
		return
	var estado: Dictionary = resposta["dados"]
	_ler_estado(estado)

	# Conta nova com save no aparelho: o save sobe uma única vez.
	var save: Dictionary = fornecer_save.call() if fornecer_save.is_valid() else {}
	if not save.is_empty() and revisao == 0 and not bool(jogador.get("save_local_migrado", false)):
		# O que está na fila até aqui já está dentro do save.
		var ja_no_save := _fila.size()
		var migracao: Dictionary = await servidor.chamar("migrar_save_local", {"p_save": save})
		if geracao != _geracao:
			return
		if not _chegou(migracao) or typeof(migracao.get("dados")) != TYPE_DICTIONARY:
			_falhou(migracao)
			return
		var resultado: Dictionary = migracao["dados"]
		if bool(resultado.get("ok", false)):
			_fila = _fila.slice(ja_no_save)
			_gravar_fila()
			if typeof(resultado.get("estado")) == TYPE_DICTIONARY:
				estado = resultado["estado"]
				_ler_estado(estado)

	entrou = true
	_deu_certo()
	if _fila.is_empty():
		estado_recebido.emit(estado, false)


func _enviar() -> void:
	_ocupado = true
	var geracao := _geracao
	var lote := _fila.slice(0, tamanho_do_lote)
	var resposta: Dictionary = await servidor.chamar("aplicar_operacoes", {"p_operacoes": lote})
	if geracao != _geracao:
		return
	if not _chegou(resposta) or typeof(resposta.get("dados")) != TYPE_DICTIONARY:
		_falhou(resposta)
		return
	var dados: Dictionary = resposta["dados"]
	# O lote chegou: sai da fila, tenha sido aceito ou recusado. O que entrou
	# na fila durante a chamada continua lá.
	_fila = _fila.slice(lote.size())
	_gravar_fila()
	if not bool(dados.get("ok", false)):
		_houve_recusa = true
	var resultados: Variant = dados.get("resultados", [])
	if typeof(resultados) == TYPE_ARRAY:
		for resultado: Variant in resultados:
			if typeof(resultado) != TYPE_DICTIONARY or not bool(resultado.get("ok", false)):
				_houve_recusa = true
	var estado: Variant = dados.get("estado")
	if typeof(estado) == TYPE_DICTIONARY:
		_ler_estado(estado)
	_deu_certo()
	if _fila.is_empty() and typeof(estado) == TYPE_DICTIONARY:
		var recusa := _houve_recusa
		_houve_recusa = false
		estado_recebido.emit(estado, recusa)
	elif _fila.is_empty() and _houve_recusa:
		# Recusa sem estado na resposta: busca o estado para corrigir a tela.
		conferir_agora()


func _conferir() -> void:
	_ocupado = true
	var geracao := _geracao
	_desde_a_conferencia = 0.0
	var antes := revisao
	var resposta: Dictionary = await servidor.chamar("estado_da_fazenda", {})
	if geracao != _geracao:
		return
	if not _chegou(resposta) or typeof(resposta.get("dados")) != TYPE_DICTIONARY:
		_falhou(resposta)
		return
	var estado: Dictionary = resposta["dados"]
	_ler_estado(estado)
	_deu_certo()
	if _fila.is_empty() and (revisao != antes or _houve_recusa):
		var recusa := _houve_recusa
		_houve_recusa = false
		estado_recebido.emit(estado, recusa)


func _enviar_sessao() -> void:
	_ocupado = true
	var geracao := _geracao
	var dados: Dictionary = _sessao_pendente
	var texto := JSON.stringify(dados)
	_sessao_pendente = null
	var resposta: Dictionary = await servidor.chamar("salvar_sessao", {"p_dados": dados})
	if geracao != _geracao:
		return
	if not _chegou(resposta):
		if _sessao_pendente == null:
			_sessao_pendente = dados
		_falhou(resposta)
		return
	_sessao_enviada = texto
	_deu_certo()


# --- Apoio ---

func _chegou(resposta: Dictionary) -> bool:
	return bool(resposta.get("ok", false))


func _ler_estado(estado: Dictionary) -> void:
	if estado.has("agora"):
		diferenca_do_relogio = float(estado["agora"]) - Time.get_unix_time_from_system()
	if estado.has("revisao"):
		revisao = int(estado["revisao"])
	if typeof(estado.get("jogador")) == TYPE_DICTIONARY:
		jogador = estado["jogador"]


func _deu_certo() -> void:
	_ocupado = false
	tentou = true
	_falhas_seguidas = 0
	_espera = 0.0
	conectado = true
	falha_do_servidor = false
	situacao_mudou.emit()


func _falhou(resposta: Dictionary) -> void:
	_ocupado = false
	tentou = true
	_falhas_seguidas += 1
	_espera = minf(espera_inicial * pow(2.0, float(_falhas_seguidas - 1)), espera_maxima)
	# Chegou com ok e sem os dados esperados também é problema do servidor.
	var do_servidor := String(resposta.get("erro", "")) != "sem_conexao"
	if conectado or _falhas_seguidas == 1 or do_servidor != falha_do_servidor:
		conectado = false
		falha_do_servidor = do_servidor
		situacao_mudou.emit()


func _ler_fila() -> Array:
	if not FileAccess.file_exists(caminho_da_fila):
		return []
	var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho_da_fila))
	if typeof(dados) != TYPE_DICTIONARY or typeof(dados.get("fila")) != TYPE_ARRAY:
		return []
	var lista: Array = []
	for item: Variant in dados["fila"]:
		if typeof(item) == TYPE_DICTIONARY and String(item.get("id", "")) != "" and String(item.get("tipo", "")) != "":
			lista.append(item)
	return lista


func _gravar_fila() -> void:
	var temporario := caminho_da_fila + ".tmp"
	var arquivo := FileAccess.open(temporario, FileAccess.WRITE)
	if arquivo == null:
		return
	arquivo.store_string(JSON.stringify({"fila": _fila}))
	arquivo.close()
	DirAccess.rename_absolute(temporario, caminho_da_fila)
