extends SceneTree
## Etapa 3 da grade fina: para cada construção e decoração, o menor tamanho em
## unidades de 0,5 m que mantém o modelo na escala de hoje (só encolhe).
##
##   godot --headless --path . --script res://tests/medir_pegadas.gd

func _init() -> void:
	var objetos: Dictionary = Regras.ler("res://data/construcoes.json")["objetos"]
	print("| Objeto | Hoje (unidades) | Base do modelo (m) | Proposta (unidades) |")
	print("| --- | --- | --- | --- |")
	for tipo: String in objetos:
		var dados: Dictionary = objetos[tipo]
		var hoje := Vector2i(int(dados["tamanho"][0]), int(dados["tamanho"][1]))
		var caminho := String(dados.get("modelo", ""))
		if caminho == "" or not ResourceLoader.exists(caminho):
			print("| %s | %d×%d | sem modelo | %d×%d |" % [tipo, hoje.x, hoje.y, hoje.x, hoje.y])
			continue
		var tamanho: Vector3 = ModeloGlb.carregar(caminho)["tamanho"]
		var lado := Vector2(hoje) * 0.5
		var altura := maxf(0.1, float(dados.get("altura", 1.0)))
		var cabe := minf(lado.x * ObjetoDoTerreno.OCUPACAO / maxf(tamanho.x, 0.001), lado.y * ObjetoDoTerreno.OCUPACAO / maxf(tamanho.z, 0.001))
		var escala := minf(altura, cabe)
		var base := Vector2(tamanho.x, tamanho.z) * escala
		var minimo := Vector2i(ceili(base.x / ObjetoDoTerreno.OCUPACAO / 0.5 - 0.001), ceili(base.y / ObjetoDoTerreno.OCUPACAO / 0.5 - 0.001))
		var proposta := Vector2i(mini(hoje.x, maxi(1, minimo.x)), mini(hoje.y, maxi(1, minimo.y)))
		print("| %s | %d×%d | %.2f × %.2f | %d×%d |" % [tipo, hoje.x, hoje.y, base.x, base.y, proposta.x, proposta.y])
	quit()
