extends SceneTree
## Mede o caminho do fazendeiro: Caminho.achar (busca própria) contra
## AStarGrid2D, na grade de casas (2 m) e na grade fina (0,5 m), numa fazenda
## cheia de canteiros com corredores de grama.
##
##   godot --headless --path . --script res://tests/medir_caminho.gd

const REPETICOES := 20


func _init() -> void:
	for upc: int in [1, 4]:
		var lado := 24 * upc
		var regiao := Rect2i(-2, -2, lado + 4, lado + 4)
		# Blocos de canteiros 4 x 4 casas com uma casa de grama entre eles.
		var bloqueadas := {}
		for x in lado:
			for y in lado:
				var casa := Vector2i(x / upc, y / upc)
				if posmod(casa.x, 5) != 4 and posmod(casa.y, 5) != 4:
					bloqueadas[Vector2i(x, y)] = true
		var livre := func(c: Vector2i) -> bool: return regiao.has_point(c) and not bloqueadas.has(c)
		var de := Vector2i(4 * upc + upc / 2, 0)
		var ate := Vector2i(lado - 1, lado - 1)
		var t0 := Time.get_ticks_usec()
		var proprio: Array[Vector2i] = []
		for i in REPETICOES:
			proprio = Caminho.achar(de, ate, livre)
		var t_proprio := float(Time.get_ticks_usec() - t0) / REPETICOES / 1000.0
		t0 = Time.get_ticks_usec()
		var astar: Array[Vector2i] = []
		for i in REPETICOES:
			astar = Caminho.achar_na_regiao(de, ate, regiao, livre)
		var t_astar := float(Time.get_ticks_usec() - t0) / REPETICOES / 1000.0
		print("grade %s (%dx%d): Caminho.achar %.2f ms (%d passos) | AStarGrid2D %.2f ms (%d passos)" % [
			"de casas" if upc == 1 else "fina", lado, lado, t_proprio, proprio.size(), t_astar, astar.size()])
	quit()
