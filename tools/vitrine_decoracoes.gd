extends SceneTree
## Monta uma fazenda de vitrine com todas as construções e decorações nos
## tamanhos novos (Etapa 3 da grade fina), para abrir o jogo, mover, girar e
## conferir. O save fica em user://vitrine_decoracoes.json; o jogo abre só no
## aparelho (--offline), sem tocar no servidor.
##
##   godot --path . --script res://tools/vitrine_decoracoes.gd
##   godot --path . -- --offline --save=user://vitrine_decoracoes.json

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://vitrine_decoracoes.json"

## Tipo e canto (em tiles de 0,5 m). Linha de cima: construções e árvores.
## Linha do meio: decorações pequenas. Embaixo: canteiros com vãos de 2 tiles,
## com decorações nos vãos.
const VITRINE := [
	["banca", Vector2i(0, 10)], ["poco", Vector2i(4, 10)], ["galinheiro", Vector2i(9, 10)],
	["arvore", Vector2i(15, 10)], ["pinheiro", Vector2i(21, 10)],
	["canteiro", Vector2i(0, 17)], ["pedra", Vector2i(3, 17)], ["arbusto", Vector2i(6, 17)],
	["banco", Vector2i(9, 17)], ["toco", Vector2i(14, 17)], ["lamparina", Vector2i(17, 17)],
	["espantalho", Vector2i(21, 17)],
	["pedra", Vector2i(4, 22)], ["arbusto", Vector2i(4, 24)],
	["toco", Vector2i(10, 22)], ["canteiro", Vector2i(10, 24)],
	["lamparina", Vector2i(16, 22)],
]
const CANTEIROS := [Vector2i(0, 22), Vector2i(6, 22), Vector2i(12, 22), Vector2i(18, 22)]


func _init() -> void:
	LocalSaveRepository.new(SAVE).apagar()
	_rodar()


func _esperar(segundos: float) -> void:
	await create_timer(segundos).timeout


func _rodar() -> void:
	var cena: Node = (load(CENA) as PackedScene).instantiate()
	cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE]))
	root.add_child(cena)
	await _esperar(0.5)
	cena.call("_pular_tutorial")
	var fazenda: Farm = cena.get("_fazenda")
	var agora: float = cena.get("_relogio")
	fazenda.nivel = 20
	fazenda.moedas = 10000000
	for volta in 3:
		for id: String in fazenda.terrenos_a_venda():
			fazenda.comprar_terreno(id, agora)
	fazenda.sementes["milho"] = 40
	for canto: Vector2i in CANTEIROS:
		fazenda.colocar_terra(canto, agora)
		fazenda.plantar(canto, "milho", agora - 30.0)
	var objetos: Dictionary = Regras.ler("res://data/construcoes.json")["objetos"]
	for item: Array in VITRINE:
		var tipo: String = item[0]
		fazenda.guardados[tipo] = fazenda.quantos_guardados(tipo) + 1
		var resultado := fazenda.colocar_objeto(tipo, item[1], 0, agora)
		if not resultado["ok"]:
			push_error("vitrine: %s em %s: %s" % [tipo, item[1], resultado])
	# Mais um de cada guardado, para pôr à mão.
	for tipo: String in objetos:
		fazenda.guardados[tipo] = fazenda.quantos_guardados(tipo) + 1
	cena.call("_salvar")
	print("vitrine: %d objetos no terreno, save em %s" % [fazenda.objetos().size(), ProjectSettings.globalize_path(SAVE)])
	quit()
