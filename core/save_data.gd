class_name SaveData
extends RefCounted
## Formato do save e a migração entre versões. Regras puras, sem arquivo.
##
## Um save é {"versao", "salvo_em", "fazenda", "sessao"}:
## - "fazenda": o que Farm.para_dicionario() devolve.
## - "sessao": escolhas do jogador fora das regras (semente escolhida, dicas
##   já vistas, configurações).
##
## Quando o formato mudar, suba VERSAO e acrescente em `_passo` o trecho que
## leva da versão anterior para a nova. Um save antigo passa por todos os
## passos, um de cada vez, até chegar na versão atual.

const VERSAO := 1


## Monta o save a partir do estado da fazenda e da sessão.
static func montar(fazenda: Dictionary, sessao: Dictionary, agora: float) -> Dictionary:
	return {"versao": VERSAO, "salvo_em": agora, "fazenda": fazenda, "sessao": sessao}


## Leva um save lido para a versão atual. Devolve vazio se ele não serve:
## não é um save, ou foi feito por uma versão mais nova do jogo.
static func migrar(dados: Dictionary) -> Dictionary:
	if dados.is_empty() or typeof(dados.get("fazenda")) != TYPE_DICTIONARY:
		return {}
	var versao := int(dados.get("versao", 1))
	if versao < 1 or versao > VERSAO:
		return {}
	var atual := dados.duplicate(true)
	while versao < VERSAO:
		atual = _passo(versao, atual)
		versao += 1
		atual["versao"] = versao
	if typeof(atual.get("sessao")) != TYPE_DICTIONARY:
		atual["sessao"] = {}
	return atual


## Leva o save da versão `de` para a versão `de + 1`. Ainda não existe versão
## anterior à 1; o primeiro passo entra aqui quando o formato mudar, assim:
##   1: dados["fazenda"]["campo_novo"] = valor_para_save_antigo
static func _passo(_de: int, dados: Dictionary) -> Dictionary:
	return dados
