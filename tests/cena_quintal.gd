extends SceneTree
## Teste da cena do quintal de ponta a ponta, sem mouse: prepara tiles, planta,
## deixa o tempo passar, colhe tudo, vende, compra semente, compra o terreno
## vizinho, fecha e abre de novo.
##
## Uso, depois de importar o projeto uma vez:
##   godot --headless --path . -s tests/cena_quintal.gd
## Com `-- --fotos=<pasta>` (e sem --headless) salva uma captura de cada etapa.
## Sai com código 1 se alguma verificação falhar.

const CENA := "res://game/testes/teste_inicio.tscn"
const SAVE := "user://teste_cena_quintal.json"

var _total := 0
var _falhas := 0
var _fotos := ""
var _cena: Node


func _init() -> void:
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--fotos="):
			_fotos = argumento.trim_prefix("--fotos=")
	LocalSaveRepository.new(SAVE).apagar()
	_rodar()


func _conferir(condicao: bool, descricao: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		printerr("FALHOU: %s" % descricao)


func _esperar(segundos: float) -> void:
	await create_timer(segundos).timeout


## Evento de mouse no ponto: `botao` diz se é aperto ou soltura (senão é movimento).
func _mouse(ponto: Vector2, apertado: bool, botao: bool) -> void:
	var evento: InputEventMouse
	if botao:
		var clique := InputEventMouseButton.new()
		clique.button_index = MOUSE_BUTTON_LEFT
		clique.pressed = apertado
		evento = clique
	else:
		evento = InputEventMouseMotion.new()
	evento.button_mask = MOUSE_BUTTON_MASK_LEFT if apertado else 0
	evento.position = ponto
	evento.global_position = ponto
	root.push_input(evento, true)


func _ate(condicao: Callable, limite_s: float = 40.0) -> bool:
	var limite := Time.get_ticks_msec() + int(limite_s * 1000.0)
	while not condicao.call() and Time.get_ticks_msec() < limite:
		await process_frame
	return condicao.call()


func _foto(nome: String) -> void:
	if _fotos == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_fotos, nome])


## Abre a cena lendo e gravando o save de teste.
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


## O estado como texto, depois de ir e voltar do JSON (como no arquivo de save,
## em que todo número volta como decimal).
func _como_no_arquivo(estado: Dictionary) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(estado, "", true, true)), "", true, true)


func _rodar() -> void:
	await process_frame
	await _abrir()
	var fazenda: Farm = _cena.get("_fazenda")
	var hud: FarmHud = _cena.get("_hud")

	# 1. Partida nova: nenhuma terra, nenhuma semente guardada e 60 moedas
	# (pagam os 4 primeiros plantios de milho).
	_conferir(fazenda.casas_com_terra().is_empty(), "a partida nova começa sem tile")
	_conferir(fazenda.quantidade_de_sementes("milho") == 0 and fazenda.moedas == 60, "a partida nova começa sem semente guardada e com 60 moedas")
	await _esperar(1.0)
	await _foto("01-partida-nova")

	# 2. Preparar 4 tiles.
	var casas: Array[Vector2i] = [Vector2i(8, 8), Vector2i(12, 8), Vector2i(8, 12), Vector2i(12, 12)]
	_cena.call("_escolher_ferramenta", 1)
	for casa in casas:
		_conferir(_cena.call("_pedir", "colocar_terra", casa), "aceita preparar a casa %s" % casa)
	_conferir(not _cena.call("_pedir", "colocar_terra", casas[0]), "recusa segunda ordem na mesma casa")
	await _esperar(0.4)
	await _foto("02-fila-de-tiles")
	_conferir((_cena.get("_fazendeiro") as Farmer).animacao_atual() != "parado", "o personagem sai do lugar para cumprir a fila")
	await _livre()
	_conferir(fazenda.casas_com_terra().size() == 4, "os 4 tiles foram preparados")

	# 2b. O quinto tile entra do mesmo jeito.
	_cena.call("_pedir", "colocar_terra", Vector2i(16, 8))
	await _livre()
	_conferir(fazenda.estado_da_casa(Vector2i(16, 8)) == Farm.Estado.TERRA, "o quinto tile entra")

	# 6. Cancelar: uma ordem sai da fila quando o jogador toca de novo nela.
	_cena.call("_pedir", "colocar_terra", Vector2i(0, 0))
	_cena.call("_pedir", "colocar_terra", Vector2i(20, 20))
	_conferir(_cena.call("_cancelar_ordem_da_casa", Vector2i(20, 20)), "cancela a ordem que está na fila")
	_conferir(_cena.call("_cancelar_ordem_da_casa", Vector2i(0, 0)), "cancela a ordem em andamento")
	_conferir(not _cena.call("_ocupado"), "sem ordens depois de cancelar as duas")
	_conferir(fazenda.estado_da_casa(Vector2i(0, 0)) == Farm.Estado.LIVRE, "ordem cancelada não coloca o tile")
	# O mesmo pelo toque na tela: o segundo toque na casa cancela a ordem dela.
	var camera: Camera3D = _cena.get("_camera")
	var na_tela := camera.unproject_position(Vector3(1.0, 0.0, 9.0))
	_cena.call("_atualizar_foco", na_tela)
	_cena.call("_ao_tocar", na_tela)
	_conferir(_cena.call("_tem_ordem_na_casa", Vector2i(0, 16)), "o toque com a Terra põe a casa na fila")
	_cena.call("_ao_tocar", na_tela)
	_conferir(not _cena.call("_tem_ordem_na_casa", Vector2i(0, 16)), "o segundo toque na mesma casa cancela a ordem")
	# Toque num terreno vizinho: sem nível, só avisa o que falta.
	var no_vizinho := camera.unproject_position(Vector3(15.0, 0.0, 5.0))
	_cena.call("_atualizar_foco", no_vizinho)
	_cena.call("_ao_tocar", no_vizinho)
	_conferir(not hud.confirmacao_aberta(), "terreno vizinho sem nível não abre a compra")
	fazenda.remover_tile(Vector2i(16, 8))
	_cena.call("_pintar_casa", Vector2i(16, 8), 0.0)

	# 3. Plantar em sequência, sem abrir menu.
	_cena.call("_escolher_ferramenta", 2)
	var moedas_antes_do_plantio := fazenda.moedas
	for casa in casas:
		_conferir(_cena.call("_pedir", "plantar", casa), "aceita plantar em %s" % casa)
	_conferir(not _cena.call("_pedir", "plantar", Vector2i(16, 8)), "recusa plantar sem terra")
	# O toque já desconta a semente: o saldo no alto cai antes de o fazendeiro chegar.
	_conferir(int(_cena.call("_moedas_livres")) == moedas_antes_do_plantio - 20, "cada toque de plantio já reserva o preço da semente")
	await _livre()
	_conferir(fazenda.moedas == moedas_antes_do_plantio - 20, "os 4 plantios pagaram 5 moedas cada")
	_cena.call("_escolher_ferramenta", 0)
	await _esperar(0.6)
	await _foto("03-plantado")

	# 3b. Setas: ele atravessa a plantação e não fica preso dentro dela.
	await _testar_setas_na_plantacao(fazenda, casas)

	# 4 e 5. Crescimento pelo relógio: nada maduro antes, tudo maduro depois.
	_conferir(fazenda.casas_maduras(_cena.get("_relogio")).is_empty(), "recém-plantado não está maduro")
	_conferir(not _cena.call("_pedir", "colher", casas[0]), "recusa colher planta que ainda cresce")
	# Menu de ações (Vitor, 2026-12-10): tocar na plantação que cresce abre
	# Mover e Excluir; Mover pega o canteiro com a ferramenta Mover.
	var na_que_cresce := camera.unproject_position(_cena.call("_centro_da_casa", casas[0]))
	_cena.call("_escolher_ferramenta", 0)
	_cena.call("_atualizar_foco", na_que_cresce)
	_cena.call("_ao_tocar", na_que_cresce)
	_conferir(hud.menu_de_acoes_aberto() and hud.acoes_do_menu() == ["info", "mover", "excluir"], "tocar na plantação que cresce abre o menu com Info, Mover e Excluir")
	await _foto("04a-menu-de-acoes-da-plantacao")
	# Info (Vitor, 2026-12-14): abre a gaveta com fase e tempo, sem fechar o
	# menu; tocar de novo recolhe.
	(hud.find_child("Acao_info", true, false) as BaseButton).pressed.emit()
	var textos: Array[String] = hud.textos_dos_detalhes()
	_conferir(hud.menu_de_acoes_aberto() and hud.detalhes_do_menu_abertos(), "Info abre os detalhes sem fechar o menu")
	_conferir(textos[0].begins_with("Fase: ") and textos[1].ends_with(" s") and textos[3].ends_with("%"), "os detalhes mostram fase, tempo em segundos e porcentagem (deu %s)" % [textos])
	await _foto("04a2-detalhes-da-plantacao")
	(hud.find_child("Acao_info", true, false) as BaseButton).pressed.emit()
	_conferir(hud.menu_de_acoes_aberto() and not hud.detalhes_do_menu_abertos(), "tocar em Info de novo recolhe os detalhes")
	(hud.find_child("Acao_mover", true, false) as BaseButton).pressed.emit()
	_conferir(_cena.get("_ferramenta") == 4 and _cena.get("_origem_do_movimento") == casas[0] and not hud.menu_de_acoes_aberto(), "Mover no menu pega a plantação para mudar de lugar")
	_cena.call("_escolher_ferramenta", 0)
	_cena.call("_ao_tocar", na_que_cresce)
	(hud.find_child("Acao_excluir", true, false) as BaseButton).pressed.emit()
	_conferir(hud.confirmacao_aberta(), "Excluir no menu pede a confirmação")
	hud.responder_confirmacao(false)
	_conferir(fazenda.estado_da_casa(casas[0]) == Farm.Estado.PLANTADO, "dizer não mantém a plantação")
	_cena.set("_adianto", 7.0)
	await _esperar(0.8)
	await _foto("04-crescendo")
	_cena.set("_adianto", 16.0)
	await _esperar(1.2)
	_conferir(fazenda.casas_maduras(_cena.get("_relogio")).size() == 4, "as 4 plantas amadurecem no tempo configurado")
	_conferir((_cena.get("_selos") as SelosDeColheita).quantos() == 4, "cada tile maduro tem o selo de pronto")
	await _foto("05-maduro")

	# 5b. Com Andar, o toque só leva o fazendeiro: não colhe, não planta, não prepara.
	await _testar_andar_so_anda(fazenda, casas)

	# 13. Fechar e abrir de novo: tudo no lugar, com as plantas maduras.
	await _fechar()
	await _abrir()
	fazenda = _cena.get("_fazenda")
	hud = _cena.get("_hud")
	_cena.set("_adianto", 16.0)
	await _esperar(0.8)
	_conferir(fazenda.casas_com_terra().size() == 4, "o save traz os 4 tiles de volta")
	_conferir(fazenda.casas_maduras(_cena.get("_relogio")).size() == 4, "as plantas voltam maduras depois de reabrir")
	_conferir((_cena.get("_plantas") as Dictionary).size() == 4, "as plantas reaparecem no mundo")
	var campo: CampoDePlantas = _cena.get("_campo")
	_conferir(await _ate(func() -> bool: return campo.quantas() == 36, 6.0), "paradas, as 36 plantas passam para o desenho em lote")
	_conferir(campo.lotes() <= 2, "as plantas iguais do mesmo bloco dividem um lote só (%d)" % campo.lotes())
	await _foto("06-reaberto")

	# 8. Colher tudo: planta mais uma (que não amadurece) e colhe só as maduras.
	fazenda.sementes["milho"] = 1
	fazenda.colocar_terra(Vector2i(16, 12), _cena.get("_relogio"))
	_cena.call("_pintar_casa", Vector2i(16, 12), 1.0)
	_cena.call("_pedir", "plantar", Vector2i(16, 12))
	await _livre()
	_cena.call("_ao_pedir_colher_tudo")
	_conferir(_cena.call("_pendentes", "colher") == 4, "Colher tudo põe na fila só os 4 maduros")
	await _esperar(0.5)
	await _foto("07-colhendo-tudo")
	await _livre()
	await _esperar(0.3)
	await _foto("08-colhido")
	_conferir(fazenda.quantidade_colhida("milho") == 36, "as 4 colheitas entraram no depósito")
	_conferir(await _ate(func() -> bool: return campo.quantas() == 9, 6.0), "colhidas, as plantas saem do lote; a que cresce continua nele")
	_conferir(fazenda.estado_da_casa(Vector2i(16, 12)) == Farm.Estado.PLANTADO, "a planta que ainda cresce não foi colhida")
	_conferir(fazenda.xp > 0 or fazenda.nivel > 1, "colher deu XP")

	# 8b. Terra colhida precisa ser arada de novo (Vitor, 2026-12-11): fica
	# barro claro (canal A da máscara) até o Arar passar nela.
	_conferir(casas.all(func(c: Vector2i) -> bool: return fazenda.precisa_arar(c)), "os 4 canteiros colhidos ficam sem arar")
	_conferir(_alfa_do_solo(casas[0]) > 0.99, "o canteiro colhido fica com a cor de terra sem arar")
	_cena.call("_escolher_ferramenta", 1)
	var no_colhido := (_cena.get("_camera") as Camera3D).unproject_position(Vector3(5.0, 0.0, 5.0))
	_cena.call("_atualizar_foco", no_colhido)
	_conferir(_cena.get("_casa_em_foco") == casas[0], "com o Arar, o alvo é o canteiro colhido sob o ponteiro")
	_cena.call("_ao_tocar", no_colhido)
	_conferir(_cena.call("_pendentes", "arar") == 1, "o toque com o Arar no canteiro colhido põe a aragem na fila")
	await _livre()
	_conferir(not fazenda.precisa_arar(casas[0]) and fazenda.precisa_arar(casas[1]), "o Arar ara só o canteiro tocado")
	_conferir(_alfa_do_solo(casas[0]) < 0.01, "o canteiro arado volta à cor de terra arada")
	_conferir(fazenda.casas_com_terra().size() == 5, "arar não abre canteiro novo")
	_conferir(not _cena.call("_pedir", "arar", casas[0]), "recusa arar o que já está arado")
	_cena.set("_cultura_escolhida", "milho")
	_conferir(not _cena.call("_pedir", "plantar", casas[1]), "recusa plantar na terra sem arar")
	var hud_arar: FarmHud = _cena.get("_hud")
	_conferir(hud_arar.aviso_de_arar_visivel(), "plantar na terra sem arar mostra o snackbar com Arar e X")
	(hud_arar.find_child("AvisoDeArar", true, false).find_child("Arar", true, false) as Button).pressed.emit()
	_conferir(not hud_arar.aviso_de_arar_visivel(), "o Arar fecha o snackbar")
	_conferir(_cena.call("_pendentes", "arar") == 1, "o Arar do snackbar põe a aragem daquele canteiro na fila")
	await _livre()
	_conferir(not fazenda.precisa_arar(casas[1]), "o Arar do snackbar ara o canteiro do plantio recusado")
	_cena.call("_pedir", "plantar", casas[2])
	(hud_arar.find_child("AvisoDeArar", true, false).find_child("Fechar", true, false) as Button).pressed.emit()
	_conferir(not hud_arar.aviso_de_arar_visivel() and _cena.call("_pendentes", "arar") == 0, "o X só fecha o snackbar")
	_conferir(fazenda.pode_plantar(casas[0], "milho")["ok"], "a terra que acabou de ser arada aceita plantio")
	# Sem ferramenta, passar o mouse no canteiro colhido mostra o ancinho e o
	# clique ara (Vitor, 2026-12-13).
	_cena.call("_escolher_ferramenta", 0)
	var camera_8b := _cena.get("_camera") as Camera3D
	var no_canteiro := camera_8b.unproject_position(_cena.call("_centro_da_casa", casas[2]))
	_cena.call("_atualizar_foco", no_canteiro)
	_conferir(String((_cena.get("_colheita_automatica") as Dictionary).get("tipo", "")) == "arar", "sem ferramenta, o canteiro colhido sob o mouse vira alvo de arar")
	_conferir(not (_cena.call("_cursor_atual") as Dictionary).is_empty(), "e o cursor vira o ancinho")
	_cena.call("_ao_tocar", no_canteiro)
	_conferir(_cena.call("_pendentes", "arar") == 1, "sem ferramenta, o clique no canteiro colhido ara")
	await _livre()
	_conferir(not fazenda.precisa_arar(casas[2]), "o canteiro foi arado pelo clique sem ferramenta")
	# Ferramenta Arar (ancinho), separada do Preparar (pá).
	_cena.call("_escolher_ferramenta", 6)
	var no_ultimo := camera_8b.unproject_position(_cena.call("_centro_da_casa", casas[3]))
	_cena.call("_atualizar_foco", no_ultimo)
	_cena.call("_ao_tocar", no_ultimo)
	_conferir(_cena.call("_pendentes", "arar") == 1, "a ferramenta Arar ara o canteiro colhido")
	await _livre()
	_conferir(not fazenda.precisa_arar(casas[3]), "o canteiro foi arado pela ferramenta Arar")
	_cena.call("_escolher_ferramenta", 0)
	for c in casas.slice(1):
		fazenda.arar(c, 0.0)
	_cena.call("_escolher_ferramenta", 0)

	# 9. Depósito cheio: avisa e a planta continua lá.
	fazenda.colheita["milho"] = fazenda.capacidade_do_deposito() - 3
	_cena.set("_adianto", 40.0)
	await _esperar(0.5)
	_conferir(not _cena.call("_pedir", "colher", Vector2i(16, 12)), "recusa colher com o depósito cheio")
	_conferir(fazenda.esta_madura(Vector2i(16, 12), _cena.get("_relogio")), "a planta continua madura no tile")
	_conferir(fazenda.quantidade_colhida("milho") == fazenda.capacidade_do_deposito() - 3, "nada se perdeu")
	fazenda.colheita["milho"] = 36

	# 10. Vender: uma parte pelo produto e o resto em lote.
	var moedas := fazenda.moedas
	_cena.call("_abrir_deposito")
	await _esperar(0.5)
	await _foto("09-deposito")
	_cena.call("_ao_pedir_venda", "milho", 10)
	_conferir(fazenda.moedas == moedas + 10 and fazenda.quantidade_colhida("milho") == 26, "vende 10 pelo produto")
	hud.deposito.vender_tudo()
	_conferir(fazenda.moedas == moedas + 36 and fazenda.ocupacao_do_deposito() == 0, "vende o resto em lote")
	var ultima: Dictionary = fazenda.historico[fazenda.historico.size() - 1]
	_conferir(String(ultima["tipo"]) == Farm.TIPO_VENDA and int(ultima["moedas"]) == 26, "a venda entra no histórico")
	hud.deposito.mostrar_aba("historico")
	await _esperar(0.7)
	await _foto("10-historico")
	hud.deposito.fechar()

	# 11. Escolher semente na Feirinha: não existe compra; Plantar fecha a
	# loja e põe a semente na mão, sem gastar nada até o plantio.
	moedas = fazenda.moedas
	_cena.call("_abrir_loja")
	await _esperar(0.5)
	await _foto("11-loja")
	var botao_plantar := hud.loja.find_child("Comprar", true, false) as Button
	_conferir(botao_plantar != null and botao_plantar.text == "Plantar", "a semente na Feirinha tem o botão Plantar (%s)" % (botao_plantar.text if botao_plantar != null else "nenhum"))
	_conferir(hud.loja.find_child("NumerosDaSemente", true, false) != null and hud.loja.find_child("Quantidade", true, false) == null, "a Feirinha mostra os números da semente e não pede quantidade")
	_cena.call("_ao_pedir_compra", "milho", 1)
	_conferir(fazenda.moedas == moedas and fazenda.quantidade_de_sementes("milho") == 0, "escolher a semente não gasta moedas nem guarda semente")
	_conferir(not hud.loja.aberta(), "escolher a semente fecha a Feirinha")
	# A semente escolhida fica na mão: ferramenta Plantar, indicador no HUD e
	# cursor com a planta.
	_conferir(int(_cena.get("_ferramenta")) == 2, "depois de escolher, a ferramenta Plantar fica em uso")
	_conferir(hud.texto_da_semente_na_mao() == "Milho · 5 moedas por plantio", "o HUD mostra a semente na mão (%s)" % hud.texto_da_semente_na_mao())
	_conferir(not hud.seletor_de_sementes_visivel(), "escolhida na Feirinha, a semente vai para a mão sem abrir o seletor")
	var cursor_de_plantio: Dictionary = (_cena.get("_cursores") as Dictionary).get("plantar", {})
	_conferir(not cursor_de_plantio.is_empty() and (cursor_de_plantio["textura"] as Texture2D).get_width() == 72, "o cursor de plantio é a seta com a planta")
	await _esperar(0.4)
	await _foto("11b-semente-na-mao")
	var largar := hud.find_child("LargarSemente", true, false) as Button
	_conferir(largar != null and largar.is_visible_in_tree(), "o indicador tem o X para largar a semente")
	largar.pressed.emit()
	_conferir(int(_cena.get("_ferramenta")) == 0 and hud.texto_da_semente_na_mao() == "", "o X larga a semente e esconde o indicador")

	# 12. Expansão: recusada sem nível; comprada, muda a área e a cerca.
	var terreno: String = fazenda.terrenos_a_venda()[0]
	var postes_antes: int = (_cena.get("_cerca") as Cerca).get_child(0).multimesh.instance_count
	_cena.call("_comprar_terreno", terreno)
	_conferir(not fazenda.terrenos_do_jogador().has(terreno), "sem nível e moedas, o terreno não é comprado")
	var custo := fazenda.custo_do_terreno(terreno)
	var estado := fazenda.para_dicionario()
	estado["nivel"] = int(custo["nivel"])
	estado["moedas"] = int(custo["moedas"]) + 5
	fazenda.carregar(estado)
	_cena.call("_atualizar_interface")
	await _esperar(0.4)
	await _foto("12-antes-da-expansao")
	# Com tudo o que precisa, o toque no terreno abre a pergunta; "não" não compra.
	hud.loja.fechar()
	var no_terreno := (_cena.get("_camera") as Camera3D).unproject_position(Vector3(15.0, 0.0, 5.0))
	_cena.call("_ao_tocar", no_terreno)
	_conferir(hud.confirmacao_aberta(), "o toque no terreno vizinho abre a compra")
	await _esperar(0.3)
	await _foto("12b-pergunta-da-expansao")
	hud.responder_confirmacao(false)
	_conferir(not fazenda.terrenos_do_jogador().has(terreno), "responder não mantém o terreno à venda")
	_cena.call("_comprar_terreno", terreno)
	_conferir(fazenda.terrenos_do_jogador().has(terreno), "com nível e moedas, compra o terreno")
	_conferir(fazenda.moedas == 5, "a expansão desconta as moedas")
	var novo := fazenda.retangulo_do_terreno(terreno)
	_conferir(fazenda.dentro_da_area(novo.position), "a área jogável cresce")
	var postes_depois: int = (_cena.get("_cerca") as Cerca).get_child(0).multimesh.instance_count
	_conferir(postes_depois > postes_antes, "a cerca se redesenha no perímetro novo")
	_conferir(not (_cena.get("_placas") as Dictionary).has(terreno), "a placa de venda do terreno comprado some")
	await _esperar(1.6)
	await _foto("13-depois-da-expansao")
	_conferir(_cena.call("_pedir", "colocar_terra", novo.position), "dá para preparar terra no terreno novo")
	await _livre()

	# Depósito como construção: ocupa casas, abre com o toque, muda de lugar e sobe de nível.
	var celeiro: Celeiro = _cena.get("_celeiro")
	var lugar := fazenda.retangulo_do_deposito()
	_conferir(celeiro.visible and lugar.size == Vector2i(8, 8), "o depósito aparece no quintal e ocupa 2 x 2 casas")
	_conferir(not _cena.call("_pedir", "colocar_terra", lugar.position), "não dá para preparar terra na casa do depósito")
	_conferir(_cena.call("_casa_bloqueada", lugar.position), "o personagem desvia do depósito")
	var olho: Camera3D = _cena.get("_camera")
	var no_celeiro := olho.unproject_position(celeiro.position + Vector3.UP * 0.8)
	_cena.call("_escolher_ferramenta", 0)
	_cena.call("_atualizar_foco", no_celeiro)
	_cena.call("_ao_tocar", no_celeiro)
	_conferir(hud.menu_de_acoes_aberto() and hud.acoes_do_menu() == ["abrir", "mover"], "tocar no celeiro abre o menu com Abrir e Mover")
	(hud.find_child("Acao_abrir", true, false) as BaseButton).pressed.emit()
	_conferir(hud.deposito.aberta(), "Abrir no menu do celeiro abre o depósito")
	estado = fazenda.para_dicionario()
	var melhoria := fazenda.proxima_melhoria_do_deposito()
	estado["moedas"] = int(melhoria["moedas"]) + 7
	fazenda.carregar(estado)
	_cena.call("_atualizar_interface")
	await _esperar(0.4)
	await _foto("15-deposito-com-melhoria")
	var cabia := fazenda.capacidade_do_deposito()
	hud.deposito.melhorar()
	_conferir(fazenda.nivel_do_deposito == 2 and fazenda.moedas == 7, "melhorar sobe o nível e desconta as moedas")
	_conferir(fazenda.capacidade_do_deposito() > cabia, "o depósito melhorado guarda mais")
	_conferir(celeiro.nivel() == 2, "o celeiro mostra o nível novo")
	hud.deposito.melhorar()
	_conferir(fazenda.nivel_do_deposito == 2 and fazenda.moedas == 7, "sem moedas, a melhoria não acontece")
	hud.deposito.fechar()
	# Mover: pega o celeiro e solta em casas livres do terreno novo.
	_cena.call("_escolher_ferramenta", 4)
	_cena.call("_atualizar_foco", no_celeiro)
	_cena.call("_ao_tocar", no_celeiro)
	_conferir(_cena.get("_movendo_deposito"), "com o Mover, o toque pega o celeiro")
	var em_cima_de_tile := olho.unproject_position(Vector3(5.0, 0.0, 5.0))
	_cena.call("_atualizar_foco", em_cima_de_tile)
	_cena.call("_ao_tocar", em_cima_de_tile)
	_conferir(fazenda.retangulo_do_deposito() == lugar, "o celeiro não vai para cima de um tile")
	var destino_do_celeiro := Vector2i(0, 16)
	# O celeiro fica centrado no toque: o centro do lugar (0, 16) a (8, 24).
	var no_destino := olho.unproject_position(Vector3(2.0, 0.0, 10.0))
	_cena.call("_atualizar_foco", no_destino)
	_cena.call("_ao_tocar", no_destino)
	_conferir(fazenda.retangulo_do_deposito().position == destino_do_celeiro, "o celeiro muda para as casas livres tocadas")
	_conferir(_cena.call("_pedir", "colocar_terra", lugar.position), "o lugar antigo do celeiro volta a aceitar terra")
	_cena.call("_cancelar_tudo")
	_cena.call("_escolher_ferramenta", 0)
	await _esperar(0.8)
	await _foto("16-celeiro-nivel-2-mudado")

	# Arrastar a semente: planta em cada tile vazio por onde passa, sem passar das moedas.
	_cena.call("_cancelar_tudo")
	var vazios: Array[Vector2i] = []
	for casa in fazenda.casas_com_terra():
		if fazenda.estado_da_casa(casa) == Farm.Estado.TERRA:
			vazios.append(casa)
	_conferir(vazios.size() >= 3, "sobram tiles vazios para o teste do arrasto")
	# Moedas para 2 plantios de milho, sem semente guardada.
	fazenda.sementes.erase("milho")
	fazenda.moedas = 2 * fazenda.preco_da_semente("milho")
	_cena.call("_atualizar_interface")
	# O primeiro tile recebe a semente pelo caminho de verdade: aperta no botão
	# da semente, arrasta e solta em cima do tile.
	_cena.call("_escolher_ferramenta", 2)
	await _esperar(0.3)
	var botao_da_semente := hud.find_child("Semente_milho", true, false) as Control
	_conferir(botao_da_semente != null and botao_da_semente.is_visible_in_tree(), "o seletor mostra a semente de milho")
	var de := botao_da_semente.get_global_rect().get_center()
	# O tile mais perto do botão na tela: o arrasto em linha reta chega nele
	# antes de passar por cima de outro.
	vazios.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return olho.unproject_position(_cena.call("_centro_da_casa", a)).distance_to(de) < olho.unproject_position(_cena.call("_centro_da_casa", b)).distance_to(de))
	var ate := olho.unproject_position(_cena.call("_centro_da_casa", vazios[0]))
	_mouse(de, true, true)
	for passo in 6:
		_mouse(de.lerp(ate, float(passo + 1) / 6.0), true, false)
		await process_frame
	_conferir(hud.arrastando_semente(), "arrastar a partir do botão pega a semente")
	_mouse(ate, false, true)
	await process_frame
	_conferir(not hud.arrastando_semente(), "soltar larga a semente")
	_conferir(_cena.call("_tem_ordem_na_casa", vazios[0]), "a semente solta no tile põe o plantio na fila")
	for casa in vazios:
		var no_tile := olho.unproject_position(_cena.call("_centro_da_casa", casa))
		_cena.call("_ao_arrastar_semente", "milho", no_tile)
	_conferir(_cena.call("_pendentes", "plantar") == 2, "o arrasto planta só até acabarem as moedas")
	hud.soltou_semente.emit("milho", olho.unproject_position(Vector3(-30.0, 0.0, -30.0)))
	_conferir(_cena.call("_pendentes", "plantar") == 2, "soltar fora da área não muda a fila")
	await _livre()
	_conferir(fazenda.moedas == 0, "os dois plantios arrastados foram pagos")

	# 14. Sem duplicação: concluir duas vezes a mesma ordem aplica uma só.
	_cena.set("_adianto", 80.0)
	await _esperar(0.4)
	var antes := fazenda.quantidade_colhida("milho")
	_cena.call("_pedir", "colher", Vector2i(16, 12))
	var ordem: Dictionary = (_cena.get("_fila") as Array)[0].duplicate()
	await _livre()
	_conferir(fazenda.quantidade_colhida("milho") == antes + 9, "a colheita entra uma vez")
	var repetida := fazenda.colher(Vector2i(16, 12), _cena.get("_relogio"), String(ordem["id_op"]))
	_conferir(repetida.get("repetida", false) and fazenda.quantidade_colhida("milho") == antes + 9, "repetir a mesma ordem não colhe de novo")

	# 13 de novo: tudo isso sobrevive a fechar e abrir.
	var esperado := _como_no_arquivo(fazenda.para_dicionario())
	await _fechar()
	await _abrir()
	fazenda = _cena.get("_fazenda")
	_conferir(_como_no_arquivo(fazenda.para_dicionario()) == esperado, "o estado inteiro volta igual depois de reabrir")
	await _esperar(0.8)
	await _foto("14-reaberto-no-fim")
	await _fechar()

	LocalSaveRepository.new(SAVE).apagar()
	print("%d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)


## Aperta (ou solta) a tecla física, como o teclado de verdade.
func _tecla(tecla: Key, apertada: bool) -> void:
	var evento := InputEventKey.new()
	evento.physical_keycode = tecla
	evento.keycode = tecla
	evento.pressed = apertada
	Input.parse_input_event(evento)


## Segura a tecla por `segundos`, chamando `a_cada_quadro` em cada quadro.
func _segurar(tecla: Key, segundos: float, a_cada_quadro: Callable = Callable()) -> void:
	_tecla(tecla, true)
	var limite := Time.get_ticks_msec() + int(segundos * 1000.0)
	while Time.get_ticks_msec() < limite:
		await process_frame
		if a_cada_quadro.is_valid():
			a_cada_quadro.call()
	_tecla(tecla, false)
	await process_frame
	await process_frame


## Pelas setas o fazendeiro passa por cima da plantação. Construção barra o
## passo, mas quem está dentro de uma sai andando.
func _testar_setas_na_plantacao(fazenda: Farm, plantadas: Array[Vector2i]) -> void:
	var fazendeiro: Farmer = _cena.get("_fazendeiro")
	var tamanho: float = _cena.get("_tamanho")
	# Canteiros e construções em unidades de 0,5 m: o centro de um canteiro, e a
	# unidade sob um ponto (o canteiro dela, para saber se é plantação).
	var centro := func(casa: Vector2i) -> Vector3:
		return _cena.call("_centro_da_casa", casa)
	var unidade_de := func(ponto: Vector3) -> Vector2i:
		return Vector2i(floori(ponto.x / 0.5), floori(ponto.z / 0.5))
	var casa_de := func(ponto: Vector3) -> Vector2i:
		return fazenda.canteiro_em(unidade_de.call(ponto))
	_conferir(not _cena.call("_ocupado"), "sem fila antes de andar pelas setas")

	# Dentro de uma casa plantada, cada seta tira ele do lugar.
	for tecla: Key in [KEY_RIGHT, KEY_LEFT, KEY_UP, KEY_DOWN]:
		fazendeiro.position = centro.call(plantadas[0])
		var antes := fazendeiro.position
		await _segurar(tecla, 0.35)
		_conferir(fazendeiro.position.distance_to(antes) > 0.4, "a seta %s anda dentro da plantação" % OS.get_keycode_string(tecla))

	# Atravessa o bloco 2 x 2 plantado de ponta a ponta.
	var rumo: Vector3 = (_cena.get("_suporte_da_camera") as Object).call("direcao_no_chao", Vector2(1.0, 0.0))
	var meio: Vector3 = (centro.call(plantadas[0]) + centro.call(plantadas[3])) * 0.5
	rumo = rumo.normalized()
	fazendeiro.position = meio - rumo * tamanho * 2.0
	_conferir(fazenda.estado_da_casa(casa_de.call(fazendeiro.position)) != Farm.Estado.PLANTADO, "a travessia começa fora da plantação")
	var pisou_na_roca := [false]
	await _segurar(KEY_RIGHT, 3.6 * tamanho / fazendeiro.velocidade, func() -> void:
		if fazenda.estado_da_casa(casa_de.call(fazendeiro.position)) == Farm.Estado.PLANTADO:
			pisou_na_roca[0] = true)
	_conferir(pisou_na_roca[0], "pela seta ele entra na plantação")
	_conferir((fazendeiro.position - meio).dot(rumo) > tamanho * 1.2, "e sai do outro lado")

	# Construção: não entra pela seta, e quem ficou dentro sai.
	var poco := Vector2i(4, 16)
	fazenda.guardados["poco"] = fazenda.quantos_guardados("poco") + 1
	_conferir(fazenda.colocar_objeto("poco", poco)["ok"], "põe um poço para o teste das setas")
	fazendeiro.position = centro.call(poco)
	for tecla: Key in [KEY_RIGHT, KEY_DOWN, KEY_LEFT, KEY_UP]:
		if not fazenda.casa_tem_objeto(unidade_de.call(fazendeiro.position)):
			break
		await _segurar(tecla, 0.8)
	_conferir(not fazenda.casa_tem_objeto(unidade_de.call(fazendeiro.position)), "quem está dentro de uma construção sai pelas setas")
	var para_o_poco: Vector3 = (_cena.get("_suporte_da_camera") as Object).call("direcao_no_chao", Vector2(-1.0, 0.0))
	fazendeiro.position = centro.call(poco) - para_o_poco.normalized() * tamanho * 1.2
	var entrou := [false]
	await _segurar(KEY_LEFT, 1.0, func() -> void:
		if fazenda.casa_tem_objeto(unidade_de.call(fazendeiro.position)):
			entrou[0] = true)
	_conferir(not entrou[0], "pela seta ele não entra na construção")
	_conferir(fazendeiro.position.distance_to(centro.call(poco)) < tamanho * 1.0, "mas chega encostado nela")
	fazenda.guardar_objeto(poco)
	fazenda.guardados["poco"] = fazenda.quantos_guardados("poco") - 1


## Andar (ferramenta 0) só movimenta: tocar na planta madura, na terra vazia ou
## na grama nunca vira ordem de colher, plantar ou preparar.
func _testar_andar_so_anda(fazenda: Farm, casas: Array[Vector2i]) -> void:
	var camera: Camera3D = _cena.get("_camera")
	var fazendeiro: Farmer = _cena.get("_fazendeiro")
	var vazia := Vector2i(16, 8)
	fazenda.colocar_terra(vazia, _cena.get("_relogio"))
	_cena.call("_pintar_casa", vazia, 1.0)
	fazenda.sementes["milho"] = 1
	_cena.call("_escolher_ferramenta", 0)
	var tocar := func(casa: Vector2i) -> void:
		var ponto := camera.unproject_position(_cena.call("_centro_da_casa", casa))
		_cena.call("_atualizar_foco", ponto)
		_cena.call("_ao_tocar", ponto)

	# Colheita automática (Vitor, 2026-12-10): sem ferramenta, o ponteiro na
	# plantação madura vira o cursor de colher e o toque colhe.
	var ponto_da_madura := camera.unproject_position(_cena.call("_centro_da_casa", casas[0]))
	_cena.call("_atualizar_foco", ponto_da_madura)
	_conferir(_cena.call("_cursor_atual") == (_cena.get("_cursores") as Dictionary).get("colher"), "sem ferramenta, o ponteiro na planta madura mostra o cursor de colher")
	tocar.call(casas[0])
	_conferir(_cena.call("_tem_ordem_na_casa", casas[0]), "sem ferramenta, tocar na planta madura colhe")
	# Desfaz a ordem: o resto do teste precisa da planta madura.
	_cena.call("_cancelar_ordem_da_casa", casas[0])
	await _livre()
	_cena.call("_escolher_ferramenta", 5)
	_cena.call("_atualizar_foco", camera.unproject_position(_cena.call("_centro_da_casa", casas[1])))
	_conferir((_cena.get("_colheita_automatica") as Dictionary).is_empty(), "com Excluir, a planta madura não vira colheita automática")
	_cena.call("_escolher_ferramenta", 1)
	_cena.call("_atualizar_foco", camera.unproject_position(_cena.call("_centro_da_casa", casas[1])))
	_conferir(not (_cena.get("_colheita_automatica") as Dictionary).is_empty() and _cena.get("_casa_em_foco") == casas[1], "com Arar, a planta madura vira alvo da colheita")
	_cena.call("_escolher_ferramenta", 0)
	var ponto_da_foto := camera.unproject_position(_cena.call("_centro_da_casa", casas[1]))
	_cena.call("_atualizar_foco", ponto_da_foto)
	if _fotos != "":
		# O cursor do sistema não sai na foto: um desenhado no lugar dele.
		var cursor: Dictionary = _cena.call("_cursor_atual")
		var hud_da_foto: FarmHud = _cena.get("_hud")
		hud_da_foto.definir_cursor_falso(cursor["textura"], ponto_da_foto, cursor["ponta"])
		await _foto("17-cursor-de-colher-sem-ferramenta")
		hud_da_foto.definir_cursor_falso(null)
	tocar.call(vazia)
	_conferir(not _cena.call("_tem_ordem_na_casa", vazia), "com Andar, tocar na terra vazia não planta")
	await _livre()
	await _esperar(0.3)
	_conferir(fazenda.estado_da_casa(vazia) == Farm.Estado.TERRA and fazenda.quantidade_de_sementes("milho") == 1, "a terra continua vazia e a semente continua guardada")
	# Sem o botão Plantar (Vitor, 2026-12-10), tocar na terra arada pega a semente.
	_conferir(_cena.get("_ferramenta") == 2, "sem ferramenta, tocar na terra arada pega a semente (Plantar)")
	_cena.call("_escolher_ferramenta", 0)
	var na_grama := Vector2i(0, 20)
	tocar.call(na_grama)
	_conferir(not _cena.call("_tem_ordem_na_casa", na_grama), "com Andar, tocar na grama não prepara terra")
	var chegou := func() -> bool:
		return Vector2(fazendeiro.position.x, fazendeiro.position.z).distance_to(Vector2(1.0, 11.0)) < 0.8
	_conferir(await _ate(chegou, 15.0), "o fazendeiro chega ao lugar tocado (%s)" % fazendeiro.position)
	_conferir(fazenda.estado_da_casa(na_grama) == Farm.Estado.LIVRE, "a grama continua grama depois do passeio")
	# Com a ferramenta certa, a mesma casa vira ordem.
	_cena.call("_escolher_ferramenta", 3)
	tocar.call(casas[0])
	_conferir(_cena.call("_tem_ordem_na_casa", casas[0]), "com Colher, o toque na planta madura colhe")
	_cena.call("_cancelar_ordem_da_casa", casas[0])
	_cena.call("_escolher_ferramenta", 0)
	await _livre()
	fazenda.remover_tile(vazia)
	_cena.call("_pintar_casa", vazia, 0.0)
	fazenda.sementes["milho"] = 0


## Canal A da máscara do solo (1 = precisa arar) no meio do canteiro.
func _alfa_do_solo(canto: Vector2i) -> float:
	var imagem: Image = _cena.get("_imagem_do_solo")
	var canto_da_mascara: Vector2i = _cena.get("_canto_da_mascara")
	var upc: int = _cena.get("_upc")
	var texel: Vector2i = (canto + Vector2i(2, 2) - canto_da_mascara * upc) * int(_cena.get("TEXELS_POR_UNIDADE"))
	return imagem.get_pixelv(texel).a
