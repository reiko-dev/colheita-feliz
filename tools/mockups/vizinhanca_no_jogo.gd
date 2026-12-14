extends SceneTree
## Captura a Vizinhança no jogo, com dados de mentira: as três abas, a caixa
## "Chegaram presentes!", a obra com Pedir e o botão do canto.
## Uso: godot --path . --rendering-driver opengl3 --windowed --resolution 1920x1080 \
##        -s tools/mockups/vizinhanca_no_jogo.gd -- --fotos=<pasta>

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://mockup_vizinhanca.json"
var _fotos := "/tmp/vizinhanca"


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fotos="):
			_fotos = a.trim_prefix("--fotos=")
	DirAccess.make_dir_recursive_absolute(_fotos)
	LocalSaveRepository.new(SAVE).apagar()
	_rodar()


func _foto(nome: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_fotos, nome])


func _amigo(id: String, apelido: String, nivel: int, ja_foi: bool = false) -> Dictionary:
	return {"id": id, "apelido": apelido, "nivel": nivel, "presente_enviado_hoje": ja_foi}


func _rodar() -> void:
	await process_frame
	var cena := (load(CENA) as PackedScene).instantiate()
	cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE]))
	root.add_child(cena)
	await create_timer(0.8).timeout
	var hud: FarmHud = cena.get("_hud")
	hud.definir_amigos_visivel(true)
	hud.definir_novidades(6)
	var agora := Time.get_unix_time_from_system()
	var tailan := _amigo("tailan", "Tailan", 8)
	var ana := _amigo("ana", "Ana", 5, true)
	var beto := _amigo("beto", "Beto", 3)
	var duda := _amigo("duda", "Duda", 12)
	var amigos := [tailan, ana, beto, duda, _amigo("gabi", "Gabi", 7), _amigo("leo", "Leo", 2)]
	var presentes := [
		{"id": "p1", "de": tailan, "cultura": "milho", "nome_da_cultura": "milho", "quantidade": 2, "material": "tabua", "material_quantidade": 2, "enviado_em": agora - 7200},
		{"id": "p2", "de": ana, "cultura": "cenoura", "nome_da_cultura": "cenoura", "quantidade": 2, "material": "", "material_quantidade": 0, "enviado_em": agora - 18000},
		{"id": "p3", "de": beto, "cultura": "milho", "nome_da_cultura": "milho", "quantidade": 0, "material": "prego", "material_quantidade": 1, "enviado_em": agora - 90000},
		{"id": "p4", "de": duda, "cultura": "tomate", "nome_da_cultura": "tomate", "quantidade": 2, "material": "corda", "material_quantidade": 2, "enviado_em": agora - 100000},
	]
	var materiais := []
	var dados_dos_materiais: Dictionary = Regras.ler("res://data/construcoes.json").get("materiais", {})
	for id: String in dados_dos_materiais:
		materiais.append({"id": id, "nome": String((dados_dos_materiais[id] as Dictionary).get("nome_plural", id))})
	var dados := {
		"conectado": true, "carregando": false, "agora": agora,
		"jogador": {"apelido": "Reiko", "codigo_de_amigo": "K7Q2M9"},
		"amigos": amigos, "pedidos_recebidos": [_amigo("caio", "Caio", 4)], "pedidos_enviados": [],
		"presentes": presentes.slice(0, 3),
		"presentes_recebidos": [presentes[1].duplicate()],
		"ajudas": [{"de": tailan, "nome_da_cultura": "o milho"}],
		"pedidos_de_material": [
			{"id": "m1", "de": tailan, "material": "prego", "nome_do_material": "prego"},
			{"id": "m2", "de": duda, "material": "telha", "nome_do_material": "telha"},
			{"id": "m3", "de": beto, "material": "corda", "nome_do_material": "corda"},
		],
		"meus_pedidos_de_hoje": [{"material": "tabua", "nome": "Tábuas"}],
		"presente": {"cultura": "milho", "nome_da_cultura": "milho", "quantidade": 2, "material": "tabua", "quantidade_de_material": 2, "materiais": materiais},
	}
	hud.amigos.atualizar(dados)
	hud.amigos.abrir()
	hud.amigos.marcar("leo", false)
	await create_timer(0.3).timeout
	await _foto("1-aba-presentes")
	hud.amigos.ir_para_aba("pedidos")
	await _foto("2-aba-pedidos")
	hud.amigos.ir_para_aba("amigos")
	await _foto("3-aba-amigos")
	hud.amigos.fechar()
	hud.caixa_de_presentes.mostrar({"presentes": presentes, "amigos": amigos, "agora": agora})
	await _foto("4-caixa-ao-entrar")
	hud.caixa_de_presentes.fechar()
	await create_timer(0.3).timeout
	await _foto("5-botao-vizinhanca")
	hud.obra.definir({
		"nome": "Galinheiro", "etapa": 1, "etapas": 4, "nome_da_etapa": "Paredes", "proximas": ["Telhado", "Ninhos"], "beneficio": "",
		"itens": [
			{"id": "tabua", "nome": "Tábua", "cor": "c98f4e", "precisa": 10, "entregue": 10, "falta": 0, "tem": 10, "preco": 3, "comprar": 0},
			{"id": "prego", "nome": "Prego", "cor": "9aa0a6", "precisa": 10, "entregue": 4, "falta": 6, "tem": 4, "preco": 1, "comprar": 6, "pode_comprar": true, "gemas": true, "como_obter": "Vem na colheita, de amigos ou com Gemas.", "pode_pedir": true},
			{"id": "corda", "nome": "Corda", "cor": "c9a46b", "precisa": 10, "entregue": 7, "falta": 3, "tem": 7, "preco": 1, "comprar": 3, "pode_comprar": true, "gemas": true, "como_obter": "Vem na colheita, de amigos ou com Gemas.", "pode_pedir": true, "ja_pediu": true},
		],
		"pode_entregar": false, "texto_do_botao": "Entregar",
	})
	hud.obra.abrir()
	await _foto("6-obra-pedir")
	quit()
