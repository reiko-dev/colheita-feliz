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

## A sessão passou a ser de outra conta (o jogador entrou com e-mail ou
## Google). Quem guarda estado da conta anterior precisa recomeçar.
signal conta_trocada

const MODO_VINCULAR := "vincular"
const MODO_ENTRAR := "entrar"


func chamar(_funcao: String, _parametros: Dictionary = {}) -> Dictionary:
	return {"ok": false, "erro": "sem_servidor"}


## Chama uma função de borda (supabase/functions), com a sessão do jogador.
## Usada pelos pagamentos. Devolve o mesmo formato de `chamar`.
func chamar_funcao(_nome: String, _corpo: Dictionary = {}) -> Dictionary:
	return {"ok": false, "erro": "sem_servidor"}


# --- Conta ---
# Todas são corrotinas e devolvem {"ok": true, ...} ou {"ok": false, "erro":
# <código curto>}. "Vincular" liga um e-mail ou o Google à conta atual, sem
# perder nada. "Entrar" troca a conta do aparelho por uma que já existe.

## O que se sabe da conta: {"ok", "anonima": bool, "email": String, "google": bool}.
func conta() -> Dictionary:
	return {"ok": false, "erro": "sem_servidor"}


## Manda um código de 6 dígitos para o e-mail.
func pedir_codigo(_email: String, _modo: String) -> Dictionary:
	return {"ok": false, "erro": "sem_servidor"}


## Confere o código que chegou no e-mail e conclui o vínculo ou a entrada.
func confirmar_codigo(_email: String, _codigo: String, _modo: String) -> Dictionary:
	return {"ok": false, "erro": "sem_servidor"}


## Abre o Google no navegador e espera o jogador concluir.
func usar_google(_modo: String) -> Dictionary:
	return {"ok": false, "erro": "sem_servidor"}


## Desiste de uma espera do Google em andamento.
func cancelar_google() -> void:
	pass


## Esquece a sessão guardada neste aparelho (depois que a conta foi excluída).
## A próxima chamada abre uma conta anônima nova.
func esquecer_sessao() -> void:
	pass
