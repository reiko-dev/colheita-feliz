class_name Servidor
extends Node
## Por onde o jogo fala com o servidor. Esta classe é só o contrato: o jogo usa
## ServidorSupabase, e os testes usam um servidor de mentira.
##
## `chamar` é uma corrotina (use com await). Devolve:
## - {"ok": true, "dados": <resposta da função>} quando a chamada chegou e o
##   servidor respondeu. A resposta pode ser uma recusa das regras
##   ({"ok": false, "motivo": ...}); isso ainda é uma chamada que deu certo.
## - {"ok": false, "erro": <texto>} quando não deu para falar com o servidor
##   (sem rede, tempo esgotado, sessão que não abriu). Vale tentar de novo.


func chamar(_funcao: String, _parametros: Dictionary = {}) -> Dictionary:
	return {"ok": false, "erro": "sem_servidor"}
