class_name Tutorial
extends RefCounted
## Os passos do tutorial da primeira sessão, do primeiro tile de terra até a
## primeira expansão. Só as regras: qual é o passo da vez, quanto falta e o
## que cumpre cada um. A cena mostra (balão, painel) e marca os passos.
##
## O progresso fica nas "dicas" da sessão do save (sincronizadas com o
## servidor junto com a fazenda): cada passo cumprido vira `dicas[passo] =
## true`. Pular marca PULADO; terminar marca FIM.

## Os passos, na ordem. "roleta" só vale com o jogo online.
const PASSOS: Array[String] = [
	"terra", "plantou", "colheu", "vendeu", "comprou", "missoes", "construcoes", "roleta", "expandiu",
]
const SO_ONLINE: Array[String] = ["roleta"]
const PULADO := "tutorial_pulado"
const FIM := "tutorial_fim"


## Os passos que valem agora (sem a roleta fora do ar).
static func passos(online: bool) -> Array[String]:
	var lista: Array[String] = []
	for passo in PASSOS:
		if online or not SO_ONLINE.has(passo):
			lista.append(passo)
	return lista


## O passo da vez, ou "" se o tutorial acabou ou foi pulado. Quem já comprou
## terreno passou do tutorial, mesmo que tenha pulado algum passo do meio.
static func passo_atual(dicas: Dictionary, online: bool) -> String:
	if encerrado(dicas):
		return ""
	for passo in passos(online):
		if not dicas.get(passo, false):
			return passo
	return ""


## Verdadeiro se o jogador pulou, terminou ou já expandiu a fazenda.
static func encerrado(dicas: Dictionary) -> bool:
	return dicas.get(PULADO, false) or dicas.get(FIM, false) or dicas.get("expandiu", false)


## Quantos passos já foram cumpridos e quantos são, para o painel.
static func progresso(dicas: Dictionary, online: bool) -> Vector2i:
	var lista := passos(online)
	var feitos := 0
	for passo in lista:
		if dicas.get(passo, false):
			feitos += 1
	return Vector2i(feitos, lista.size())


## Dicas limpas do tutorial, para começar de novo (as outras ficam).
static func recomecar(dicas: Dictionary) -> Dictionary:
	var novas := dicas.duplicate()
	for passo in PASSOS:
		novas.erase(passo)
	novas.erase(PULADO)
	novas.erase(FIM)
	return novas
