extends SceneTree
## Teste das molduras do perfil na cena do quintal: o jogador começa com a
## Iniciante, a janela abre pela conta, moldura bloqueada não equipa, a
## escolhida vai para o alto da tela e fica guardada no aparelho.
##
## Uso, depois de importar o projeto uma vez:
##   godot --headless --path . -s tests/cena_molduras.gd
## Sai com código 1 se alguma verificação falhar.

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://teste_cena_molduras.json"
const OPCOES := "user://teste_cena_molduras.cfg"

var _total := 0
var _falhas := 0


func _init() -> void:
	_rodar()


func _conferir(condicao: bool, descricao: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		printerr("FALHOU: %s" % descricao)


func _abrir_cena(molduras: Array) -> Node:
	var cena := (load(CENA) as PackedScene).instantiate()
	cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE, "--opcoes=" + OPCOES]))
	cena.set_meta("molduras_de_teste", molduras)
	root.add_child(cena)
	await create_timer(0.5).timeout
	return cena


func _fechar_cena(cena: Node) -> void:
	root.remove_child(cena)
	cena.queue_free()
	await process_frame


func _rodar() -> void:
	await process_frame
	LocalSaveRepository.new(SAVE).apagar()
	if FileAccess.file_exists(OPCOES):
		DirAccess.remove_absolute(OPCOES)

	var cena := await _abrir_cena(["colheita"])
	var hud: FarmHud = cena.get("_hud")
	_conferir(hud.moldura() == "iniciante", "o jogador começa com a Iniciante")

	var janela := hud.molduras
	hud.conta.pediu_molduras.emit()
	await process_frame
	_conferir(janela.aberta(), "o botão Molduras da conta abre a janela")
	_conferir(not hud.conta.aberta(), "a conta fecha quando as molduras abrem")
	_conferir(hud.tem_janela_aberta(), "a janela de molduras conta como janela aberta")
	_conferir(janela.equipada() == "iniciante" and janela.tocada() == "iniciante", "abre mostrando a moldura em uso")
	_conferir(janela.tem("colheita") and not janela.tem("lenda") and not janela.tem("natal"), "sabe quais molduras o jogador tem")
	for id: String in JanelaMolduras.CATALOGO:
		_conferir(janela.find_child("Card_" + id, true, false) != null, "tem o card da moldura " + id)
		_conferir(PerfilDoJogador.MOLDURAS.has(id), "a moldura %s tem medidas" % id)
		for peca: String in ["aro", "brasao", "cartao"]:
			_conferir(ResourceLoader.exists(PerfilDoJogador.PASTA % [id, peca]), "a moldura %s tem a peça %s" % [id, peca])

	var escolhidas: Array[String] = []
	janela.escolheu.connect(func(id: String) -> void: escolhidas.append(id))
	janela.tocar("lenda")
	_conferir(janela.tocada() == "lenda", "tocar mostra a moldura na prévia")
	var usar := janela.find_child("Usar", true, false) as Button
	_conferir(usar != null and usar.disabled, "moldura bloqueada não pode ser usada")
	janela.usar("lenda")
	_conferir(escolhidas.is_empty() and hud.moldura() == "iniciante", "usar uma bloqueada não troca nada")

	janela.tocar("colheita")
	_conferir(usar != null and not usar.disabled, "moldura que o jogador tem pode ser usada")
	usar.pressed.emit()
	await process_frame
	_conferir(escolhidas == ["colheita"], "usar avisa a moldura escolhida")
	_conferir(hud.moldura() == "colheita", "a escolhida vai para o perfil do alto da tela")
	_conferir(janela.find_child("EmUso", true, false).visible, "a prévia diz que está em uso")

	_conferir(hud.fechar_janela_de_cima(), "Esc fecha a janela de molduras")
	_conferir(not janela.aberta(), "a janela fechou")
	await _fechar_cena(cena)

	# Ao voltar, a moldura escolhida continua; sem ela, volta à Iniciante.
	cena = await _abrir_cena(["colheita"])
	hud = cena.get("_hud")
	_conferir(hud.moldura() == "colheita", "a moldura escolhida fica guardada no aparelho")
	await _fechar_cena(cena)
	cena = await _abrir_cena([])
	hud = cena.get("_hud")
	_conferir(hud.moldura() == "iniciante", "moldura guardada que o jogador não tem volta à Iniciante")
	await _fechar_cena(cena)

	LocalSaveRepository.new(SAVE).apagar()
	if FileAccess.file_exists(OPCOES):
		DirAccess.remove_absolute(OPCOES)
	print("%d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)
