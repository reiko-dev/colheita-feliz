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
## A sessão de uma conta com e-mail ou Google deixou de valer no servidor. O
## jogo mostra a tela de saída para o jogador entrar de novo.
signal sessao_venceu
## Na Web, a volta do Google terminou (o resultado está em `resultado_do_retorno`).
signal retorno_concluido

const MODO_VINCULAR := "vincular"
const MODO_ENTRAR := "entrar"
## Por que a sessão foi encerrada: o jogador saiu, ou o servidor a recusou.
const MOTIVO_SAIU := "saiu"
const MOTIVO_VENCEU := "venceu"

## Na Web, o resultado da entrada com Google concluída na abertura da página.
var resultado_do_retorno: Dictionary = {}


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


## O que o aparelho já sabe da conta, sem falar com o servidor:
## {"anonima", "email", "google"}. Vazio quando não sabe.
func conta_guardada() -> Dictionary:
	return {}


## Sai da conta: invalida a sessão no servidor (se der) e esquece a do
## aparelho. Dali em diante nenhuma chamada abre sessão até o jogador entrar de
## novo ou `esquecer_sessao()` liberar a conta de convidado. Corrotina.
func sair() -> Dictionary:
	return {"ok": false, "erro": "sem_servidor"}


## Vazio se há sessão (ou se uma pode ser aberta). Senão, o motivo:
## MOTIVO_SAIU ou MOTIVO_VENCEU.
func encerrada() -> String:
	return ""
