extends SceneTree
## Teste do polimento: tutorial da primeira sessão, som (efeitos, música,
## opções de volume e mudo) e as ferramentas do fazendeiro (enxada agachada,
## rega).
##
## Uso, depois de importar o projeto uma vez:
##   godot --headless --path . -s tests/cena_polimento.gd
## Com `-- --fotos=<pasta>` (e sem --headless) salva capturas das etapas.
## Sai com código 1 se alguma verificação falhar.

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://teste_cena_polimento.json"
const OPCOES := "user://opcoes_de_teste.cfg"

var _total := 0
var _falhas := 0
var _fotos := ""
var _cena: Node


func _init() -> void:
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--fotos="):
			_fotos = argumento.trim_prefix("--fotos=")
	LocalSaveRepository.new(SAVE).apagar()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OPCOES))
	_rodar()


func _conferir(condicao: bool, descricao: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		printerr("FALHOU: %s" % descricao)


func _esperar(segundos: float) -> void:
	await create_timer(segundos).timeout


func _ate(condicao: Callable, limite_s: float = 20.0) -> bool:
	var limite := Time.get_ticks_msec() + int(limite_s * 1000.0)
	while not condicao.call() and Time.get_ticks_msec() < limite:
		await process_frame
	return condicao.call()


func _foto(nome: String) -> void:
	if _fotos == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_fotos, nome])


func _abrir() -> void:
	_cena = (load(CENA) as PackedScene).instantiate()
	_cena.set_meta("argumentos_de_teste", PackedStringArray(["--save=" + SAVE]))
	root.add_child(_cena)
	await _esperar(0.3)


func _fechar() -> void:
	_cena.call("_salvar")
	_cena.queue_free()
	await _esperar(0.2)


func _livre() -> void:
	var limite := Time.get_ticks_msec() + 40000
	while _cena.call("_ocupado") and Time.get_ticks_msec() < limite:
		await process_frame
	_conferir(not _cena.call("_ocupado"), "a fila esvazia em tempo razoável")


func _tocou(nome: String) -> int:
	return int((Som.atual().tocados as Dictionary).get(nome, 0))


## Alguns quadros, para a cena rodar o _process depois de uma mudança.
func _quadros(quantos: int = 3) -> void:
	for i in quantos:
		await process_frame


func _rodar() -> void:
	await process_frame
	_regras_do_tutorial()
	await _abrir()
	await _primeira_sessao()
	await _opcoes_de_som()
	await _ferramentas()
	await _aviso_beta()
	await _fechar()
	print("%d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)


# --- Regras do tutorial (sem cena) ---

func _regras_do_tutorial() -> void:
	var dicas := {}
	_conferir(Tutorial.passo_atual(dicas, false) == "terra", "o tutorial começa pela terra")
	_conferir(Tutorial.progresso(dicas, false) == Vector2i(0, 8), "fora do ar são 8 passos (sem a roleta)")
	_conferir(Tutorial.progresso(dicas, true) == Vector2i(0, 9), "online são 9 passos")
	for passo in ["terra", "plantou", "colheu", "vendeu", "comprou", "missoes", "construcoes"]:
		dicas[passo] = true
	_conferir(Tutorial.passo_atual(dicas, true) == "roleta", "online, a roleta vem antes da expansão")
	_conferir(Tutorial.passo_atual(dicas, false) == "expandiu", "fora do ar, a roleta é pulada")
	_conferir(Tutorial.progresso(dicas, false) == Vector2i(7, 8), "o progresso conta os passos cumpridos")
	_conferir(Tutorial.passo_atual({"tutorial_pulado": true}, true) == "", "pulado, não há passo")
	_conferir(Tutorial.passo_atual({"expandiu": true}, true) == "", "quem já expandiu passou do tutorial")
	var de_novo := Tutorial.recomecar({"terra": true, "expandiu": true, "tutorial_fim": true, "cresceu": true})
	_conferir(Tutorial.passo_atual(de_novo, false) == "terra", "recomeçar volta ao primeiro passo")
	_conferir(de_novo.get("cresceu", false), "recomeçar não apaga as outras dicas")


# --- A primeira sessão, do primeiro tile à primeira expansão ---

func _primeira_sessao() -> void:
	var fazenda: Farm = _cena.get("_fazenda")
	var hud: FarmHud = _cena.get("_hud")
	var fazendeiro: Farmer = _cena.get("_fazendeiro")
	_conferir(Som.atual() != null, "a cena cria o som")
	_conferir(Som.atual().musica_tocando(), "a música começa com o jogo")
	await _esperar(0.3)
	_conferir(hud.tutorial.visible, "o painel do tutorial aparece na partida nova")
	_conferir(hud.tutorial.progresso_mostrado() == Textos.t("tutorial.progresso", [0, 8]), "o painel mostra 0 de 8")
	_conferir(hud.texto_da_dica() == Textos.t("dicas.escolha_a_terra"), "o primeiro passo pede a Terra")
	_conferir(hud.tutorial.frase() == Textos.t("dicas.escolha_a_terra"), "a dica aparece no painel do tutorial")
	await _foto("01-tutorial-terra")

	# Terra: o clipe agachado da enxada, com som e terra espirrando a cada toque
	# da lâmina no chão.
	_cena.call("_escolher_ferramenta", 1)
	await _quadros()
	_conferir(hud.texto_da_dica() == Textos.t("dicas.toque_no_chao"), "com a Terra na mão, a dica pede o toque no chão")
	var casas: Array[Vector2i] = [Vector2i(8, 8), Vector2i(12, 8)]
	for casa in casas:
		_cena.call("_pedir", "colocar_terra", casa)
	_conferir(await _ate(func() -> bool: return fazendeiro.animacao_atual() == "enxada"), "preparar a terra usa a animação da enxada")
	var pegada := fazendeiro.find_child("Empunhadura", true, false) as Empunhadura
	_conferir(pegada != null, "o fazendeiro tem a empunhadura")
	var enxada := fazendeiro.find_child("Enxada", true, false) as Node3D
	_conferir(enxada != null and enxada.visible, "a enxada aparece na mão")
	_conferir(pegada.na_mao() == "enxada", "a empunhadura segura a enxada")
	var abaixo_do_chao := 0
	for _i in 40:
		await process_frame
		if pegada.ponta_da_enxada().y < fazendeiro.global_position.y - 0.005:
			abaixo_do_chao += 1
	_conferir(abaixo_do_chao == 0, "a lâmina da enxada não entra na terra")
	_conferir(await _ate(func() -> bool: return _tocou("enxada") > 0), "cada toque da enxada no chão toca o som")
	await _foto("02-enxada")
	await _livre()
	_conferir(not enxada.visible, "a enxada some depois")
	_conferir(pegada.na_mao() == "", "a mão fica livre depois")

	# Plantar.
	_conferir(_cena.call("_passo_atual_do_tutorial") == "plantou", "depois da terra, o passo é plantar")
	_conferir(hud.texto_da_dica() == Textos.t("dicas.escolha_plantar"), "sem Plantar na mão, a dica aponta o botão Plantar")
	_cena.call("_escolher_ferramenta", 2)
	await _quadros()
	_conferir(hud.texto_da_dica() == Textos.t("dicas.toque_para_plantar"), "com Plantar na mão, a dica aponta a terra pronta")
	for casa in casas:
		_cena.call("_pedir", "plantar", casa)
	_conferir(await _ate(func() -> bool: return fazendeiro.animacao_atual() == "plantar"), "plantar usa a animação de plantar")
	_conferir(pegada.na_mao() == "semente", "plantar segura o saquinho de sementes")
	await _livre()
	_conferir(_tocou("plantar") >= 2, "plantar toca o som")

	# Colher.
	_cena.set("_adianto", 16.0)
	await _esperar(1.0)
	_cena.call("_escolher_ferramenta", 0)
	await _quadros()
	_conferir(_cena.call("_passo_atual_do_tutorial") == "colheu", "depois de plantar, o passo é colher")
	_conferir(hud.texto_da_dica() == Textos.t("dicas.pronto_para_colher"), "sem ferramenta, a dica aponta a planta pronta (colheita automática)")
	_cena.call("_escolher_ferramenta", 5)
	await _quadros()
	_conferir(hud.texto_da_dica() == Textos.t("dicas.escolha_colher"), "com Excluir, a dica aponta o botão Colher")
	_cena.call("_escolher_ferramenta", 3)
	await _quadros()
	_conferir(hud.texto_da_dica() == Textos.t("dicas.pronto_para_colher"), "com Colher na mão, a dica aponta a planta pronta")
	_cena.call("_ao_pedir_colher_tudo")
	await _livre()
	_conferir(_tocou("colher") >= 2, "colher toca o som")

	# Vender e comprar.
	_conferir(hud.texto_da_dica() == Textos.t("dicas.venda_no_deposito"), "depois de colher, a dica aponta o depósito")
	_cena.call("_ao_pedir_venda_total")
	_conferir(_tocou("moedas") >= 1, "vender toca as moedas")
	await _quadros()
	_conferir(hud.texto_da_dica() == Textos.t("dicas.compre_sementes"), "depois de vender, a dica aponta a loja")
	_cena.call("_ao_pedir_compra", "milho", 1)
	_conferir(_tocou("comprar") >= 1, "comprar toca o som da compra")
	await _quadros()

	# Missões e construções.
	_conferir(hud.texto_da_dica() == Textos.t("dicas.veja_as_missoes"), "depois de comprar, a dica aponta as missões")
	var dicas_antes := _tocou("dica")
	await _esperar(0.1)
	_cena.call("_abrir_missoes")
	await _quadros()
	_conferir(_cena.call("_passo_atual_do_tutorial") == "construcoes", "abrir as missões cumpre o passo")
	_conferir(hud.texto_da_dica() == "", "com uma janela aberta, o balão some")
	hud.missoes.fechar()
	await _quadros()
	_conferir(_tocou("dica") > dicas_antes, "passo novo toca o aviso do tutorial")
	_conferir(hud.texto_da_dica() == Textos.t("dicas.conheca_as_construcoes"), "a dica das construções aponta a loja")
	_cena.call("_abrir_loja")
	await _quadros()
	_conferir(hud.loja.aba() == "Construções", "no passo das construções a loja abre nessa aba")
	await _foto("03-loja-construcoes")
	hud.loja.fechar()
	await _quadros()

	# Expansão: sem nível, a frase vai no painel; com nível e moedas, o balão aponta a placa.
	_conferir(_cena.call("_passo_atual_do_tutorial") == "expandiu", "fora do ar, o último passo é a expansão")
	_conferir(hud.tutorial.frase().begins_with(Textos.t("dicas.suba_de_nivel", 2).substr(0, 20)), "sem nível, o painel diz o nível que falta")
	_conferir(hud.texto_da_dica() == "", "sem nível, não há placa para apontar")
	fazenda.nivel = 2
	fazenda.moedas = 5000
	_cena.call("_atualizar_placas")
	await _quadros()
	_conferir(hud.texto_da_dica() == Textos.t("dicas.compre_o_terreno"), "com nível e moedas, o balão aponta a placa")
	await _foto("04-tutorial-placa")
	var placa := String(_cena.call("_placa_do_tutorial"))
	_conferir(placa != "", "há uma placa para o tutorial")
	var recompensas := _tocou("recompensa")
	_cena.call("_comprar_terreno", placa)
	await _quadros()
	await _quadros()
	_conferir(_tocou("expansao") >= 1, "comprar terreno toca o som da expansão")
	_conferir(_cena.call("_passo_atual_do_tutorial") == "", "a primeira expansão encerra o tutorial")
	_conferir((_cena.get("_dicas") as Dictionary).get(Tutorial.FIM, false), "o fim do tutorial fica no save")
	_conferir(_tocou("recompensa") > recompensas, "o fim do tutorial é comemorado")
	_conferir(not hud.tutorial.visible, "o painel some no fim")

	# Rever e pular, pelas opções.
	_cena.call("_rever_tutorial")
	await _quadros()
	# A fazenda já tem terra: o primeiro passo se cumpre sozinho, sem ficar
	# pedindo Terra (era o balão preso que o Vitor viu).
	_conferir(_cena.call("_passo_atual_do_tutorial") == "plantou", "ver de novo recomeça, pulando a terra que já existe")
	_conferir(hud.texto_da_dica() != Textos.t("dicas.escolha_a_terra"), "rever o tutorial não pede Terra a quem já tem terra")
	_conferir(hud.find_child("DicaDaPrimeiraSessao", true, false) == null, "não existe mais balão flutuante")
	_conferir(hud.tutorial.frase() == hud.texto_da_dica(), "a dica do passo vai no painel Primeiros passos")
	_conferir(hud.tutorial.visible, "o painel volta")
	_cena.call("_pular_tutorial")
	await _quadros()
	_conferir(_cena.call("_passo_atual_do_tutorial") == "", "pular encerra o tutorial")
	_conferir(not hud.tutorial.visible and hud.texto_da_dica() == "", "pulado, painel e balão somem")


# --- Opções de som ---

## Aviso de versão beta: uma vez por aparelho, no lugar das faixas de teste.
func _aviso_beta() -> void:
	var hud: FarmHud = _cena.get("_hud")
	for i in 4:
		if hud.tem_janela_aberta():
			hud.fechar_janela_de_cima()
	_cena.set("_aviso_beta_pendente", true)
	await _esperar(0.4)
	_conferir(hud.aviso_beta.aberta(), "o aviso de beta tester aparece quando nada cobre o jogo")
	await _foto("09-aviso-beta")
	(hud.aviso_beta.find_child("Entendi", true, false) as BaseButton).pressed.emit()
	await _quadros()
	_conferir(not hud.aviso_beta.aberta(), "Entendi fecha o aviso")
	var arquivo := ConfigFile.new()
	arquivo.load(OPCOES)
	_conferir(bool(arquivo.get_value("interface", "aviso_beta_visto", false)), "o aparelho lembra que o aviso foi visto")
	await _esperar(0.4)
	_conferir(not hud.aviso_beta.aberta(), "e ele não volta sozinho")
	hud.opcoes.abrir()
	(hud.opcoes.find_child("AvisoBeta", true, false) as BaseButton).pressed.emit()
	await _quadros()
	_conferir(hud.aviso_beta.aberta() and not hud.opcoes.aberta(), "as Opções reabrem o aviso de beta")
	_conferir(hud.fechar_janela_de_cima() and not hud.aviso_beta.aberta(), "Esc fecha o aviso")


func _opcoes_de_som() -> void:
	var hud: FarmHud = _cena.get("_hud")
	var som := Som.atual()
	var cliques := _tocou("clique")
	var botao := hud.find_child("BotaoDasOpcoes", true, false) as BaseButton
	_conferir(botao != null, "o botão de opções existe")
	botao.pressed.emit()
	await _quadros()
	_conferir(hud.opcoes.aberta(), "o botão abre as opções")
	_conferir(_tocou("clique") > cliques, "todo botão faz o clique sozinho")
	_conferir(_tocou("abrir") >= 1, "abrir janela toca o som de abrir")
	await _foto("05-opcoes")
	hud.opcoes.deslizante("musica").value = 20.0
	_conferir(is_equal_approx(float(som.opcoes["musica"]), 0.2), "mexer na música muda o volume dela")
	_conferir(absf(Som.volume_do_barramento(Som.BARRAMENTO_MUSICA) - linear_to_db(0.2)) < 0.01, "o barramento da música fica no volume escolhido")
	hud.opcoes.deslizante("efeitos").value = 0.0
	_conferir(AudioServer.is_bus_mute(AudioServer.get_bus_index(Som.BARRAMENTO_EFEITOS)), "efeitos no zero ficam mudos")
	hud.opcoes.deslizante("efeitos").value = 60.0
	hud.opcoes.botao_mudo().button_pressed = true
	_conferir(AudioServer.is_bus_mute(0), "tudo mudo cala o jogo inteiro")
	hud.opcoes.fechar()
	# As opções ficam no aparelho: reabrir a cena traz tudo de volta.
	await _fechar()
	await _abrir()
	som = Som.atual()
	_conferir(is_equal_approx(float(som.opcoes["musica"]), 0.2), "o volume da música volta depois de reabrir")
	_conferir(is_equal_approx(float(som.opcoes["efeitos"]), 0.6), "o volume dos efeitos volta depois de reabrir")
	_conferir(bool(som.opcoes["mudo"]) and AudioServer.is_bus_mute(0), "o mudo volta depois de reabrir")
	som.definir("mudo", false)
	_conferir(not AudioServer.is_bus_mute(0), "desligar o mudo devolve o som")
	_conferir(not (_cena.get("_hud") as FarmHud).tutorial.visible, "o tutorial pulado continua pulado depois de reabrir")


# --- Ferramentas ---

func _ferramentas() -> void:
	var fazendeiro: Farmer = _cena.get("_fazendeiro")
	for nome: String in ["Enxada", "Foice", "Semente", "Regador"]:
		_conferir(fazendeiro.find_child(nome, true, false) != null, "o fazendeiro tem %s" % nome.to_lower())
	fazendeiro.trabalhar("colher")
	await _quadros()
	_conferir((fazendeiro.find_child("Foice", true, false) as Node3D).visible, "colher mostra a foice")
	fazendeiro.trabalhar("ajudar")
	await _quadros()
	_conferir(fazendeiro.animacao_atual() == "regar", "ajudar um amigo usa a animação de regar")
	var regador := fazendeiro.find_child("Regador", true, false) as Node3D
	_conferir(regador.visible, "regar mostra o regador")
	var agua := regador.find_child("Agua", true, false) as CPUParticles3D
	_conferir(agua != null and agua.emitting, "o regador solta água")
	var rega := fazendeiro.find_child("PoseDeRegar", true, false) as PoseDeRegar
	_conferir(await _ate(func() -> bool: return rega.peso() > 0.9, 2.0), "a pose de regar entra")
	fazendeiro.trabalhando = false
	await _quadros()
	_conferir(not regador.visible and not agua.emitting, "parar esconde o regador e fecha a água")
