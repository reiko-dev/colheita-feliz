class_name SaveRepository
extends RefCounted
## Onde o jogo guarda e busca o save. Esta classe é só o contrato: a cena fala
## com ela e não sabe se o save está num arquivo local (LocalSaveRepository) ou,
## a partir da Fase 1B, no servidor.
##
## O save é um dicionário no formato de SaveData, só com tipos de JSON.


## Devolve o save guardado, ou um dicionário vazio se não existe ou não deu
## para ler.
func carregar() -> Dictionary:
	return {}


## Guarda o save. Devolve se deu certo.
func salvar(_dados: Dictionary) -> bool:
	return false


## Apaga o save guardado. Devolve se deu certo.
func apagar() -> bool:
	return false
