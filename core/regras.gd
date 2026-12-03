class_name Regras
extends RefCounted
## Junta os arquivos de data/ no formato que Farm espera: data/jogo.json com
## as chaves "construcoes" (data/construcoes.json) e "missoes"
## (data/missoes.json).

const CAMINHO_JOGO := "res://data/jogo.json"
const CAMINHO_CULTURAS := "res://data/culturas.json"
const CAMINHO_CONSTRUCOES := "res://data/construcoes.json"
const CAMINHO_MISSOES := "res://data/missoes.json"


## A configuração completa do jogo.
static func jogo() -> Dictionary:
	var config := ler(CAMINHO_JOGO)
	config["construcoes"] = ler(CAMINHO_CONSTRUCOES)
	config["missoes"] = ler(CAMINHO_MISSOES)
	return config


static func culturas() -> Dictionary:
	return ler(CAMINHO_CULTURAS)


## Uma fazenda nova com as regras de data/.
static func fazenda_nova() -> Farm:
	return Farm.new(jogo(), culturas())


static func ler(caminho: String) -> Dictionary:
	var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	if typeof(dados) != TYPE_DICTIONARY:
		push_error("Não consegui ler %s" % caminho)
		return {}
	return dados
