class_name ServidorFalso
extends Servidor
## Servidor de mentira para os testes: guarda uma fazenda na memória, aplica as
## mesmas regras de core/ e responde no formato das funções do banco. Sabe
## fingir os defeitos da rede.

var fazenda: Farm
var revisao := 0
var save_local_migrado := false
var sessao: Dictionary = {}
## Segundos que o relógio do servidor está à frente do relógio do aparelho.
var adianto := 0.0

## Nada chega ao servidor: toda chamada falha.
var fora_do_ar := false
## As próximas N chamadas são aplicadas, mas a resposta se perde no caminho.
var respostas_a_perder := 0

## Nome de cada função chamada, na ordem.
var chamadas: Array[String] = []
## Ids de operação aplicados de verdade (sem contar as repetições).
var aplicadas: Array[String] = []
var _resultados: Dictionary = {}


func _init(config: Dictionary, culturas: Dictionary) -> void:
	fazenda = Farm.new(config, culturas)


func agora() -> float:
	return Time.get_unix_time_from_system() + adianto


func chamar(funcao: String, parametros: Dictionary = {}) -> Dictionary:
	# A resposta nunca chega no mesmo quadro, como numa rede de verdade.
	await get_tree().process_frame
	if fora_do_ar:
		return {"ok": false, "erro": "sem_rede"}
	chamadas.append(funcao)
	# Vai e volta do JSON, como numa chamada de verdade.
	var recebido: Dictionary = JSON.parse_string(JSON.stringify(parametros))
	var dados: Variant = _atender(funcao, recebido)
	if respostas_a_perder > 0:
		respostas_a_perder -= 1
		return {"ok": false, "erro": "resposta_perdida"}
	return {"ok": true, "dados": JSON.parse_string(JSON.stringify(dados))}


func estado() -> Dictionary:
	return {
		"versao": 1,
		"salvo_em": agora(),
		"agora": agora(),
		"revisao": revisao,
		"jogador": {"id": "jogador-de-teste", "apelido": "", "codigo_de_amigo": "ABC123", "save_local_migrado": save_local_migrado},
		"sessao": sessao.duplicate(true),
		"fazenda": fazenda.para_dicionario(),
	}


func _atender(funcao: String, parametros: Dictionary) -> Variant:
	match funcao:
		"entrar", "estado_da_fazenda":
			return estado()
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
		"salvar_sessao":
			sessao = parametros.get("p_dados", {})
			return {"ok": true}
	return {"ok": false, "motivo": "funcao_desconhecida"}


func _aplicar(id: String, tipo: String, dados: Dictionary) -> Dictionary:
	if _resultados.has(id):
		var repetido: Dictionary = (_resultados[id] as Dictionary).duplicate(true)
		repetido["repetida"] = true
		return repetido
	# O id vai vazio para as regras: quem cuida de repetição aqui é o livro.
	var resultado := Operacoes.aplicar(fazenda, tipo, dados, agora())
	if bool(resultado.get("ok", false)):
		_resultados[id] = resultado
		aplicadas.append(id)
		revisao += 1
	return resultado
