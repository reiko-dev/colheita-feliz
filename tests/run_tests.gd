extends SceneTree
## Testes das regras puras (core/) e dos dados (data/), sem abrir janela.
##
## Uso, depois de importar o projeto uma vez:
##   godot --headless --path . -s tests/run_tests.gd
## Sai com código 1 se alguma verificação falhar.

const CAMINHO_CULTURAS := "res://data/culturas.json"
const CAMINHO_JOGO := "res://data/jogo.json"
const CAMINHO_LOJA := "res://data/loja.json"

var _total := 0
var _falhas := 0


func _init() -> void:
	_testar_progresso()
	_testar_fases()
	_testar_dados()
	_testar_dados_da_interface()
	_testar_fazenda()
	_testar_mover_e_excluir()
	_testar_varias_culturas()
	_testar_terra_livre()
	_testar_arar_de_novo()
	_testar_xp_e_niveis()
	_testar_deposito()
	_testar_sem_duplicacao()
	_testar_historico()
	_testar_save()
	_testar_expansao()
	_testar_caminho()
	_testar_dados_reais()
	_testar_contorno_da_cerca()
	_testar_construcao_do_deposito()
	_testar_textos()
	_testar_casas_avulsas()
	_testar_objetos()
	_testar_cavalos()
	_testar_cercas()
	_testar_ferramentas()
	_testar_missoes()
	_testar_conquistas()
	_testar_operacoes_da_fase_2()
	_testar_planilha_da_economia()
	_testar_bonus_da_assinatura()
	_testar_dados_da_fase_3()
	_testar_obras()
	_testar_dados_das_obras()
	_testar_ajuste_do_teclado()
	_testar_numero_abreviado()
	_testar_tempo_restante()
	_testar_versao_do_jogo()
	_testar_casos_de_posicionamento()
	_testar_qualidade()
	_testar_malhas_de_longe()
	_testar_zoom_do_arroz()
	_testar_zoom_do_trigo()
	_testar_zoom_da_cenoura()
	_testar_zoom_do_morango()
	_testar_zoom_rabanete()
	_testar_zoom_da_batata()
	_testar_zoom_tomate()
	_testar_zoom_da_abobora()
	_testar_zoom_alface()
	print("%d verificações, %d falhas" % [_total, _falhas])
	quit(1 if _falhas > 0 else 0)


func _conferir(condicao: bool, descricao: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		printerr("FALHOU: %s" % descricao)


func _perto(a: float, b: float) -> bool:
	return absf(a - b) < 0.0001


func _testar_progresso() -> void:
	_conferir(_perto(CropGrowth.progresso(100.0, 100.0, 15.0), 0.0), "recém-plantada começa em 0")
	_conferir(_perto(CropGrowth.progresso(100.0, 107.5, 15.0), 0.5), "metade do tempo dá 0.5")
	_conferir(_perto(CropGrowth.progresso(100.0, 500.0, 15.0), 1.0), "progresso não passa de 1")
	_conferir(_perto(CropGrowth.progresso(100.0, 90.0, 15.0), 0.0), "relógio atrasado não dá progresso negativo")
	_conferir(_perto(CropGrowth.progresso(0.0, 1.0, 0.0), 1.0), "duração zero já nasce madura")
	_conferir(not CropGrowth.esta_madura(0.0, 14.9, 15.0), "ainda não madura antes do fim")
	_conferir(CropGrowth.esta_madura(0.0, 15.0, 15.0), "madura exatamente no fim")
	_conferir(_perto(CropGrowth.tempo_restante(10.0, 15.0, 15.0), 10.0), "tempo restante no meio do ciclo")
	_conferir(_perto(CropGrowth.tempo_restante(10.0, 99.0, 15.0), 0.0), "tempo restante nunca fica negativo")


func _testar_fases() -> void:
	var inicios := [0.0, 0.35, 1.0]
	_conferir(CropGrowth.indice_da_fase(0.0, inicios) == 0, "progresso 0 é a primeira fase")
	_conferir(CropGrowth.indice_da_fase(0.34, inicios) == 0, "antes do limite continua na primeira")
	_conferir(CropGrowth.indice_da_fase(0.35, inicios) == 1, "no limite já é a segunda")
	_conferir(CropGrowth.indice_da_fase(0.99, inicios) == 1, "quase madura ainda é a segunda")
	_conferir(CropGrowth.indice_da_fase(1.0, inicios) == 2, "madura é a última fase")
	_conferir(_perto(CropGrowth.progresso_na_fase(0.175, inicios, 0), 0.5), "meio da primeira fase")
	_conferir(_perto(CropGrowth.progresso_na_fase(0.675, inicios, 1), 0.5), "meio da segunda fase")
	_conferir(_perto(CropGrowth.progresso_na_fase(1.0, inicios, 2), 1.0), "última fase não tem duração")
	_conferir(_perto(CropGrowth.progresso_na_fase(0.5, [], 0), 0.0), "sem fases devolve 0")


func _testar_dados() -> void:
	var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(CAMINHO_CULTURAS))
	_conferir(typeof(dados) == TYPE_DICTIONARY, "culturas.json é um objeto")
	if typeof(dados) != TYPE_DICTIONARY:
		return
	for id: String in dados:
		var cultura: Dictionary = dados[id]
		_conferir(float(cultura.get("tempo_crescimento_s", 0.0)) > 0.0, "%s tem tempo de crescimento" % id)
		var fases: Array = cultura.get("fases", [])
		_conferir(fases.size() >= 1, "%s tem pelo menos uma fase" % id)
		var anterior := -1.0
		for fase: Dictionary in fases:
			var inicio := float(fase.get("inicio", -1.0))
			_conferir(inicio >= 0.0 and inicio <= 1.0, "%s/%s começa entre 0 e 1" % [id, fase.get("id", "?")])
			_conferir(inicio > anterior, "%s/%s vem depois da fase anterior" % [id, fase.get("id", "?")])
			anterior = inicio
			var modelo := String(fase.get("modelo", ""))
			_conferir(ResourceLoader.exists(modelo), "%s/%s aponta para um modelo que existe" % [id, fase.get("id", "?")])
			_conferir(float(fase.get("altura_final", 0.0)) > 0.0, "%s/%s tem altura final" % [id, fase.get("id", "?")])
			var enterrar := float(fase.get("enterrar", 0.0))
			_conferir(enterrar >= 0.0 and enterrar < 0.95, "%s/%s enterra menos que o modelo inteiro" % [id, fase.get("id", "?")])
		_conferir(String(cultura.get("nome", "")) != "", "%s tem nome" % id)
		_conferir(["o", "a"].has(String(cultura.get("artigo", ""))), "%s tem artigo (o ou a)" % id)
		_conferir(int(cultura.get("plantas_por_lado", 3)) >= 1, "%s tem pelo menos uma planta por lado" % id)
		# Plantar e vender tem que dar lucro, senão o jogador trava.
		var receita := int(cultura.get("colheita_por_tile", 0)) * int(cultura.get("preco_venda", 0))
		_conferir(receita > int(cultura.get("preco_semente", 0)), "%s dá lucro por tile" % id)
		if fases.size() >= 1:
			_conferir(_perto(float((fases[0] as Dictionary).get("inicio", -1.0)), 0.0), "%s começa na fase 0.0" % id)


func _testar_dados_da_interface() -> void:
	# Toda ação que a cena usa tem nome, duração e ícone no anel de carregamento.
	var jogo: Variant = JSON.parse_string(FileAccess.get_file_as_string(CAMINHO_JOGO))
	_conferir(typeof(jogo) == TYPE_DICTIONARY, "jogo.json é um objeto")
	if typeof(jogo) == TYPE_DICTIONARY:
		var acoes: Dictionary = (jogo as Dictionary).get("acoes", {})
		for tipo: String in ["colocar_terra", "plantar", "colher", "mover", "excluir"]:
			var acao: Dictionary = acoes.get(tipo, {})
			_conferir(String(acao.get("nome", "")) != "", "a ação %s tem nome" % tipo)
			_conferir(float(acao.get("duracao_s", 0.0)) > 0.0, "a ação %s tem duração" % tipo)
			_conferir(ActionIndicator.ICONES.has(tipo), "a ação %s tem ícone" % tipo)
	for tipo: String in ActionIndicator.ICONES:
		var caminho := Estilo.CAMINHO_DOS_ICONES % String(ActionIndicator.ICONES[tipo])
		_conferir(ResourceLoader.exists(caminho), "o ícone de %s existe" % tipo)

	# A vitrine da loja: abas, filtros e sementes com categoria que existe.
	var loja: Variant = JSON.parse_string(FileAccess.get_file_as_string(CAMINHO_LOJA))
	_conferir(typeof(loja) == TYPE_DICTIONARY, "loja.json é um objeto")
	if typeof(loja) != TYPE_DICTIONARY:
		return
	var dados: Dictionary = loja
	var abas: Array = dados.get("abas", [])
	var filtros: Array = dados.get("filtros", [])
	_conferir(abas.has(dados.get("aba_inicial", "")), "a aba inicial da loja é uma das abas")
	_conferir(filtros.size() >= 1, "a loja tem pelo menos um filtro")
	var sementes: Array = dados.get("sementes", [])
	var ids := {}
	for semente: Dictionary in sementes:
		var id := String(semente.get("id", ""))
		_conferir(id != "" and not ids.has(id), "a semente %s da loja tem id único" % id)
		ids[id] = true
		_conferir(String(semente.get("nome", "")) != "", "a semente %s da loja tem nome" % id)
		_conferir(filtros.has(semente.get("categoria", "")), "a categoria de %s é um dos filtros" % id)
	var culturas: Variant = JSON.parse_string(FileAccess.get_file_as_string(CAMINHO_CULTURAS))
	if typeof(culturas) == TYPE_DICTIONARY:
		for id: String in culturas:
			_conferir(ids.has(id), "a cultura %s aparece na loja" % id)


func _fazenda_de_teste(moedas: int = 40, sementes: int = 0) -> Farm:
	var config := {
		"area_jogavel": {"colunas": 4, "linhas": 3},
		"economia": {"moedas_iniciais": moedas, "sementes_iniciais": {"milho": sementes, "jaca": 3}},
	}
	var culturas := {
		"milho": {"tempo_crescimento_s": 15.0, "preco_semente": 5, "colheita_por_tile": 9, "preco_venda": 1},
	}
	return Farm.new(config, culturas)


func _testar_fazenda() -> void:
	# Colocar terra: o jogador escolhe a casa.
	var fazenda := _fazenda_de_teste()
	_conferir(fazenda.casas_com_terra().is_empty(), "a área jogável começa sem nenhum tile")
	_conferir(fazenda.colocar_terra(Vector2i(12, 8))["ok"], "dá para colocar tile no canto da área")
	_conferir(fazenda.estado_da_casa(Vector2i(12, 8)) == Farm.Estado.TERRA, "a casa escolhida vira terra")
	_conferir(fazenda.estado_da_casa(Vector2i(0, 0)) == Farm.Estado.LIVRE, "as outras casas continuam livres")
	_conferir(fazenda.colocar_terra(Vector2i(0, 4))["ok"], "o segundo tile pode ficar longe do primeiro")
	_conferir(fazenda.moedas == 40, "colocar tile não gasta moedas")
	_conferir(fazenda.tiles_colocados == 2, "conta os tiles colocados")
	_conferir(fazenda.colocar_terra(Vector2i(0, 4))["motivo"] == Farm.RECUSA_CASA_OCUPADA, "recusa casa ocupada")
	_conferir(fazenda.colocar_terra(Vector2i(16, 0))["motivo"] == Farm.RECUSA_FORA_DA_AREA, "recusa coluna fora da área")
	_conferir(fazenda.colocar_terra(Vector2i(0, -4))["motivo"] == Farm.RECUSA_FORA_DA_AREA, "recusa linha fora da área")

	var pobre := _fazenda_de_teste(4)
	for coluna in 4:
		pobre.colocar_terra(Vector2i(coluna * 4, 0))
	_conferir(pobre.casas_com_terra().size() == 4 and pobre.moedas == 4, "quem tem poucas moedas coloca quantos tiles quiser")

	# Comprar semente.
	var recusa := pobre.comprar_semente("milho", 1)
	_conferir(recusa["motivo"] == Farm.RECUSA_SEM_MOEDAS, "recusa compra sem moedas")
	_conferir(int(recusa.get("falta", 0)) == 1, "diz quantas moedas faltam")
	_conferir(pobre.quantidade_de_sementes("milho") == 0, "compra recusada não entrega semente")
	_conferir(fazenda.comprar_semente("milho", 0)["motivo"] == Farm.RECUSA_QUANTIDADE_INVALIDA, "recusa quantidade zero")
	_conferir(fazenda.comprar_semente("jaca", 1)["motivo"] == Farm.RECUSA_CULTURA_DESCONHECIDA, "recusa cultura que não existe")
	_conferir(fazenda.comprar_semente("milho", 2)["ok"], "compra duas sementes")
	_conferir(fazenda.moedas == 30, "a compra desconta as moedas")
	_conferir(fazenda.quantidade_de_sementes("milho") == 2, "a compra soma as sementes")

	# Plantar.
	_conferir(fazenda.plantar(Vector2i(4, 4), "milho", 100.0)["motivo"] == Farm.RECUSA_SEM_TERRA, "recusa plantar em casa livre")
	var sem_moedas := pobre.plantar(Vector2i(0, 0), "milho", 100.0)
	_conferir(sem_moedas["motivo"] == Farm.RECUSA_SEM_MOEDAS and int(sem_moedas.get("falta", 0)) == 1, "sem semente guardada nem moedas para ela, não planta")
	_conferir(fazenda.plantar(Vector2i(12, 8), "milho", 100.0)["ok"], "planta no tile de terra")
	_conferir(fazenda.quantidade_de_sementes("milho") == 1, "plantar gasta uma semente")
	_conferir(fazenda.estado_da_casa(Vector2i(12, 8)) == Farm.Estado.PLANTADO, "a casa fica plantada")
	_conferir(_perto(fazenda.plantado_em(Vector2i(12, 8)), 100.0), "guarda o instante do plantio")
	_conferir(fazenda.plantar(Vector2i(12, 8), "milho", 101.0)["motivo"] == Farm.RECUSA_JA_PLANTADO, "recusa plantar em tile já plantado")
	_conferir(fazenda.quantidade_de_sementes("milho") == 1, "plantio recusado não gasta semente")

	# Colher.
	_conferir(fazenda.colher(Vector2i(0, 4), 200.0)["motivo"] == Farm.RECUSA_NADA_PLANTADO, "recusa colher terra vazia")
	_conferir(fazenda.colher(Vector2i(12, 8), 110.0)["motivo"] == Farm.RECUSA_AINDA_CRESCENDO, "recusa colher antes de amadurecer")
	_conferir(not fazenda.esta_madura(Vector2i(12, 8), 114.9), "ainda não está madura um instante antes")
	_conferir(fazenda.esta_madura(Vector2i(12, 8), 115.0), "está madura no fim do tempo")
	var colhida := fazenda.colher(Vector2i(12, 8), 115.0)
	_conferir(colhida["ok"], "colhe quando está madura")
	_conferir(fazenda.quantidade_colhida("milho") == 9, "a colheita vai para o inventário")
	_conferir(fazenda.estado_da_casa(Vector2i(12, 8)) == Farm.Estado.TERRA, "o tile volta a ser terra vazia")
	fazenda.arar(Vector2i(12, 8), 116.0)
	_conferir(fazenda.plantar(Vector2i(12, 8), "milho", 120.0)["ok"], "dá para plantar de novo no mesmo tile, depois de arar")

	# Vender a colheita.
	var antes := fazenda.moedas
	_conferir(fazenda.vender("milho", 10)["motivo"] == Farm.RECUSA_SEM_COLHEITA, "recusa vender mais do que tem")
	_conferir(fazenda.vender("milho", 0)["motivo"] == Farm.RECUSA_QUANTIDADE_INVALIDA, "recusa vender quantidade zero")
	_conferir(fazenda.vender("jaca", 1)["motivo"] == Farm.RECUSA_CULTURA_DESCONHECIDA, "recusa vender cultura que não existe")
	_conferir(fazenda.moedas == antes and fazenda.quantidade_colhida("milho") == 9, "venda recusada não muda nada")
	var venda := fazenda.vender("milho", 4)
	_conferir(venda["ok"] and int(venda["valor"]) == 4, "vende parte da colheita")
	_conferir(fazenda.moedas == antes + 4, "a venda soma as moedas")
	_conferir(fazenda.quantidade_colhida("milho") == 5, "a venda tira da colheita guardada")
	_conferir(fazenda.vender("milho", 5)["ok"] and fazenda.quantidade_colhida("milho") == 0, "vende o resto")
	_conferir(pobre.vender("milho", 1)["motivo"] == Farm.RECUSA_SEM_COLHEITA, "recusa vender sem colheita")

	# Começo da partida: sementes de presente e o ciclo que se paga sozinho.
	var nova := _fazenda_de_teste(0, 4)
	_conferir(nova.quantidade_de_sementes("milho") == 4, "a partida começa com as sementes iniciais")
	_conferir(nova.quantidade_de_sementes("jaca") == 0, "ignora semente inicial de cultura que não existe")
	nova.colocar_terra(Vector2i(0, 0))
	nova.plantar(Vector2i(0, 0), "milho", 0.0)
	nova.colher(Vector2i(0, 0), 15.0)
	nova.vender("milho", nova.quantidade_colhida("milho"))
	_conferir(nova.comprar_semente("milho", 1)["ok"], "sem moeda nenhuma, uma colheita vendida paga a próxima semente")

	# Dados do jogo.
	var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(CAMINHO_JOGO))
	_conferir(typeof(dados) == TYPE_DICTIONARY, "jogo.json é um objeto")
	if typeof(dados) != TYPE_DICTIONARY:
		return
	var area: Dictionary = dados.get("area_jogavel", {})
	_conferir(int(area.get("colunas", 0)) > 0 and int(area.get("linhas", 0)) > 0, "a área jogável tem tamanho")
	var culturas: Variant = JSON.parse_string(FileAccess.get_file_as_string(CAMINHO_CULTURAS))
	var de_verdade := Farm.new(dados, culturas if typeof(culturas) == TYPE_DICTIONARY else {})
	_conferir(de_verdade.moedas >= 4 * de_verdade.preco_da_semente("milho"), "a partida de verdade paga 4 plantios de milho")
	for id: String in (culturas as Dictionary):
		var rende := int(culturas[id].get("colheita_por_tile", 0)) * de_verdade.preco_de_venda(id)
		_conferir(rende > de_verdade.preco_da_semente(id), "vender um tile de %s rende mais do que a semente custa" % id)
	for acao: String in ["colocar_terra", "plantar", "colher"]:
		var definicao: Dictionary = dados.get("acoes", {}).get(acao, {})
		_conferir(float(definicao.get("duracao_s", 0.0)) > 0.0, "a ação %s tem duração" % acao)
		_conferir(String(definicao.get("nome", "")) != "", "a ação %s tem nome" % acao)


func _testar_mover_e_excluir() -> void:
	var fazenda := _fazenda_de_teste()
	fazenda.colocar_terra(Vector2i(0, 0))
	fazenda.colocar_terra(Vector2i(4, 0))
	fazenda.comprar_semente("milho", 1)
	fazenda.plantar(Vector2i(0, 0), "milho", 50.0)
	var moedas := fazenda.moedas

	# Mover: o tile inteiro vai para outra casa, com o que tem plantado.
	_conferir(fazenda.mover_tile(Vector2i(8, 8), Vector2i(12, 8))["motivo"] == Farm.RECUSA_SEM_TERRA, "recusa mover casa sem tile")
	_conferir(fazenda.mover_tile(Vector2i(0, 0), Vector2i(4, 0))["motivo"] == Farm.RECUSA_CASA_OCUPADA, "recusa mover para casa ocupada")
	_conferir(fazenda.mover_tile(Vector2i(0, 0), Vector2i(0, 0))["motivo"] == Farm.RECUSA_CASA_OCUPADA, "recusa mover para a mesma casa")
	_conferir(fazenda.mover_tile(Vector2i(0, 0), Vector2i(36, 36))["motivo"] == Farm.RECUSA_FORA_DA_AREA, "recusa mover para fora da área")
	_conferir(fazenda.estado_da_casa(Vector2i(0, 0)) == Farm.Estado.PLANTADO, "movimento recusado deixa o tile onde estava")
	_conferir(fazenda.mover_tile(Vector2i(0, 0), Vector2i(12, 8))["ok"], "move o tile plantado para uma casa livre")
	_conferir(fazenda.estado_da_casa(Vector2i(0, 0)) == Farm.Estado.LIVRE, "a casa de origem fica livre")
	_conferir(fazenda.estado_da_casa(Vector2i(12, 8)) == Farm.Estado.PLANTADO, "o destino recebe o tile plantado")
	_conferir(_perto(fazenda.plantado_em(Vector2i(12, 8)), 50.0), "o plantio continua contando do mesmo instante")
	_conferir(fazenda.moedas == moedas, "mover não custa nada")
	_conferir(fazenda.colocar_terra(Vector2i(0, 0))["ok"], "a casa liberada aceita um tile novo")
	moedas = fazenda.moedas

	# Excluir: perda total, sem devolução.
	var colhido := fazenda.quantidade_colhida("milho")
	var sementes := fazenda.quantidade_de_sementes("milho")
	_conferir(fazenda.remover_tile(Vector2i(8, 8))["motivo"] == Farm.RECUSA_SEM_TERRA, "recusa excluir casa sem tile")
	var exclusao := fazenda.remover_tile(Vector2i(12, 8))
	_conferir(exclusao["ok"], "exclui o tile plantado")
	_conferir(String(exclusao.get("cultura", "")) == "milho", "diz o que estava plantado no tile excluído")
	_conferir(fazenda.estado_da_casa(Vector2i(12, 8)) == Farm.Estado.LIVRE, "a casa excluída fica livre")
	_conferir(fazenda.moedas == moedas, "excluir não devolve moedas")
	_conferir(fazenda.quantidade_de_sementes("milho") == sementes, "excluir não devolve semente")
	_conferir(fazenda.quantidade_colhida("milho") == colhido, "excluir não rende colheita")
	_conferir(not fazenda.esta_madura(Vector2i(12, 8), 9999.0), "o que estava plantado some junto")

	_conferir(fazenda.colocar_terra(Vector2i(12, 8))["ok"], "a casa excluída aceita um tile novo")


func _testar_varias_culturas() -> void:
	var fazenda := Farm.new(
		{"area_jogavel": {"colunas": 4, "linhas": 4}, "economia": {"moedas_iniciais": 50, "sementes_iniciais": {"milho": 1}}},
		{
			"milho": {"tempo_crescimento_s": 15.0, "preco_semente": 5, "colheita_por_tile": 9, "preco_venda": 1},
			"cenoura": {"tempo_crescimento_s": 25.0, "preco_semente": 8, "colheita_por_tile": 9, "preco_venda": 2},
		}
	)
	fazenda.colocar_terra(Vector2i(0, 0))
	fazenda.colocar_terra(Vector2i(4, 0))
	_conferir(fazenda.quantidade_de_sementes("cenoura") == 0, "começa sem semente de cenoura")
	_conferir(fazenda.plantar(Vector2i(0, 0), "milho", 0.0)["ok"] and fazenda.moedas == 50, "planta milho com a semente guardada, sem custo")
	_conferir(fazenda.plantar(Vector2i(4, 0), "cenoura", 0.0)["ok"], "planta cenoura no vizinho")
	_conferir(fazenda.moedas == 42, "sem semente de cenoura guardada, o plantio paga o preço dela")
	_conferir(fazenda.quantidade_de_sementes("milho") == 0 and fazenda.quantidade_de_sementes("cenoura") == 0, "cada plantio gasta a semente da sua cultura")
	_conferir(fazenda.cultura_da_casa(Vector2i(4, 0)) == "cenoura", "a casa lembra a cultura plantada")
	var cedo := fazenda.colher(Vector2i(4, 0), 20.0)
	_conferir(cedo["motivo"] == Farm.RECUSA_AINDA_CRESCENDO and String(cedo.get("cultura", "")) == "cenoura", "a recusa diz qual cultura ainda cresce")
	_conferir(fazenda.colher(Vector2i(0, 0), 20.0)["ok"], "o milho, mais rápido, já colhe")
	_conferir(fazenda.colher(Vector2i(4, 0), 25.0)["ok"], "a cenoura colhe no tempo dela")
	_conferir(fazenda.quantidade_colhida("milho") == 9 and fazenda.quantidade_colhida("cenoura") == 9, "cada colheita vai para a sua cultura")
	var antes := fazenda.moedas
	fazenda.vender("cenoura", 9)
	_conferir(fazenda.moedas == antes + 18, "a cenoura vende pelo preço dela")
	_conferir(fazenda.quantidade_colhida("milho") == 9, "vender cenoura não mexe no milho")
	fazenda.arar(Vector2i(0, 0), 29.0)
	_conferir(fazenda.plantar(Vector2i(0, 0), "cenoura", 30.0)["ok"], "o tile que tinha milho aceita cenoura")


# --- Apoio das regras novas (XP, depósito, expansão, save) ---

func _culturas_de_teste() -> Dictionary:
	return {
		"milho": {"tempo_crescimento_s": 10.0, "preco_semente": 5, "colheita_por_tile": 9, "preco_venda": 1, "xp": 3, "nivel_minimo": 1},
		"trigo": {"tempo_crescimento_s": 10.0, "preco_semente": 2, "colheita_por_tile": 4, "preco_venda": 3, "xp": 4, "nivel_minimo": 1},
		# XP alto: uma colheita sobe vários níveis.
		"ouro": {"tempo_crescimento_s": 10.0, "preco_semente": 1, "colheita_por_tile": 1, "preco_venda": 10, "xp": 45, "nivel_minimo": 1},
		"raro": {"tempo_crescimento_s": 10.0, "preco_semente": 5, "colheita_por_tile": 1, "preco_venda": 20, "xp": 1, "nivel_minimo": 3},
	}


## Terrenos de teste: "leste" encosta no inicial, "alem" só encosta no "leste",
## "oeste" fica em coordenadas negativas, "longe" não encosta em nada e "quina"
## só toca o inicial num canto.
func _expansao_de_teste() -> Dictionary:
	return {
		"terrenos": [
			{"id": "leste", "nome": "Terreno do leste", "origem": [6, 0], "colunas": 3, "linhas": 6},
			{"id": "alem", "nome": "Terreno de além", "origem": [9, 0], "colunas": 3, "linhas": 3},
			{"id": "oeste", "nome": "Terreno do oeste", "origem": [-3, 0], "colunas": 3, "linhas": 6},
			{"id": "longe", "nome": "Terreno distante", "origem": [30, 30], "colunas": 2, "linhas": 2},
			{"id": "quina", "nome": "Terreno da quina", "origem": [-2, -2], "colunas": 2, "linhas": 2},
		],
	}


## `economia` troca blocos inteiros da economia padrão do teste.
func _config_de_teste(economia: Dictionary = {}, com_expansao: bool = true) -> Dictionary:
	var base := {
		"moedas_iniciais": 100,
		"gemas_iniciais": 7,
		"sementes_iniciais": {"milho": 2},
		"deposito": {"capacidade": 0},
		"niveis": {"xp_base": 10, "expoente": 1.0, "nivel_maximo": 10},
	}
	base.merge(economia, true)
	return {
		"area_jogavel": {"colunas": 6, "linhas": 6},
		"economia": base,
		"expansao": _expansao_de_teste() if com_expansao else {},
		"territorio": _territorio_de_teste() if com_expansao else {},
	}


## Três estágios: o quintal, a vizinhança (nível 2) e o resto do mapa (nível
## 4). A casa custa 2 moedas e sobe 1 a cada 9 compradas; o bloco tem 10% de
## desconto.
func _territorio_de_teste() -> Dictionary:
	return {
		"estagios": [
			{"id": "quintal", "nome": "Quintal", "limite": [0, 0, 6, 6], "nivel_minimo": 1},
			{"id": "vizinhos", "nome": "Vizinhança", "limite": [-3, -3, 12, 12], "nivel_minimo": 2},
			{"id": "longe", "nome": "Longe", "limite": [-3, -3, 35, 35], "nivel_minimo": 4},
		],
		"casa": {"moedas_base": 2, "escala": 18, "expoente": 1.0},
		"desconto_do_bloco_pct": 10,
	}


## Preço de `quantas` casas para quem já comprou `compradas`, pela regra do
## território de teste, com o desconto do bloco.
func _preco_do_bloco(compradas: int, quantas: int) -> int:
	var soma := 0
	for i in quantas:
		soma += roundi(2.0 * (1.0 + float(compradas + i) / 18.0))
	@warning_ignore("integer_division")
	return (soma * 90 + 50) / 100


func _nova(economia: Dictionary = {}, com_expansao: bool = true) -> Farm:
	return Farm.new(_config_de_teste(economia, com_expansao), _culturas_de_teste())


## Estado que a fazenda teria depois de salvar e ler o arquivo de verdade.
func _via_json(dados: Dictionary) -> Dictionary:
	var lido: Variant = JSON.parse_string(JSON.stringify(dados))
	return lido as Dictionary


## Muda campos do estado da fazenda (nível, moedas...) como se viessem de um save.
func _com_estado(fazenda: Farm, mudancas: Dictionary) -> void:
	var dados := fazenda.para_dicionario()
	dados.merge(mudancas, true)
	fazenda.carregar(dados)


## Coloca `quantas` terras em linha e planta `cultura` em todas, no instante `agora`.
func _plantar_varias(fazenda: Farm, cultura: String, quantas: int, agora: float, linha: int = 0, primeira_coluna: int = 0) -> Array[Vector2i]:
	var casas: Array[Vector2i] = []
	fazenda.sementes[cultura] = fazenda.quantidade_de_sementes(cultura) + quantas
	for i in quantas:
		var casa := Vector2i((primeira_coluna + i) * 4, linha * 4)
		fazenda.colocar_terra(casa, agora)
		fazenda.plantar(casa, cultura, agora)
		casas.append(casa)
	return casas


func _testar_terra_livre() -> void:
	# Colocar terra não tem custo nem espera, nem com o relógio parado.
	var fazenda := _nova({}, false)
	var consulta := fazenda.pode_colocar_terra(Vector2i(0, 0), 0.0)
	_conferir(consulta["ok"], "a consulta de colocar terra aceita")
	var todos_ok := true
	for i in 20:
		var casa := Vector2i(i % 6 * 4, i / 6 * 4)
		if not fazenda.colocar_terra(casa, 0.0)["ok"]:
			todos_ok = false
	_conferir(todos_ok, "colocar 20 tiles seguidos funciona sem espera")
	_conferir(fazenda.tiles_colocados == 20 and fazenda.casas_com_terra().size() == 20, "os 20 tiles entram e são contados")
	_conferir(fazenda.moedas == 100, "colocar terra não gasta moedas")
	_conferir(fazenda.colocar_terra(Vector2i(0, 0), 0.0)["motivo"] == Farm.RECUSA_CASA_OCUPADA, "casa ocupada continua recusando")

	# Plantar e colher não mexem em tiles; mover e excluir não mudam a contagem.
	var roca := _nova()
	roca.colocar_terra(Vector2i(0, 0), 0.0)
	roca.colocar_terra(Vector2i(4, 0), 0.0)
	roca.plantar(Vector2i(0, 0), "milho", 0.0)
	_conferir(roca.colher(Vector2i(0, 0), 10.0)["ok"], "colhe a plantação")
	_conferir(roca.mover_tile(Vector2i(4, 0), Vector2i(12, 12))["ok"], "move um tile")
	_conferir(roca.remover_tile(Vector2i(12, 12))["ok"], "exclui um tile")
	_conferir(roca.tiles_colocados == 2, "mover e excluir não contam como tile novo")


func _testar_arar_de_novo() -> void:
	# Canteiro novo já vem arado; a colheita deixa sem arar (Vitor, 2026-12-11).
	var roca := _nova()
	var c := Vector2i(0, 0)
	roca.colocar_terra(c, 0.0)
	_conferir(not roca.precisa_arar(c), "canteiro novo já vem arado")
	_conferir(roca.pode_arar(c)["motivo"] == Farm.RECUSA_JA_ARADO, "arar terra arada recusa")
	roca.plantar(c, "milho", 0.0)
	_conferir(roca.pode_arar(c)["motivo"] == Farm.RECUSA_JA_PLANTADO, "arar plantação recusa")
	roca.colher(c, 10.0)
	_conferir(roca.precisa_arar(c), "depois da colheita precisa arar")
	_conferir(roca.pode_arar(Vector2i(40, 40))["motivo"] == Farm.RECUSA_SEM_TERRA, "arar sem terra recusa")
	var moedas := roca.moedas
	_conferir(roca.arar(c, 11.0, "arar-1")["ok"] and not roca.precisa_arar(c), "arar volta a terra arada")
	_conferir(roca.moedas == moedas, "arar não custa moedas")
	_conferir(roca.arar(c, 11.0, "arar-1").get("repetida", false), "a mesma aragem não se aplica duas vezes")
	# Terra sem arar não aceita plantio: tem que arar antes (Vitor, 2026-12-11).
	roca.plantar(c, "milho", 20.0)
	roca.colher(c, 40.0)
	_conferir(roca.pode_plantar(c, "milho")["motivo"] == Farm.RECUSA_PRECISA_ARAR, "plantar em terra sem arar recusa")
	var antes := roca.moedas
	_conferir(not roca.plantar(c, "milho", 41.0)["ok"] and roca.moedas == antes and roca.precisa_arar(c), "o plantio recusado não cobra nem planta")
	roca.arar(c, 42.0)
	_conferir(roca.plantar(c, "milho", 43.0)["ok"], "depois de arar, planta")
	roca.colher(c, 60.0)
	# O estado vai e volta pelo save, e acompanha o canteiro que muda de lugar.
	var copia := _nova()
	copia.carregar(roca.para_dicionario())
	_conferir(copia.precisa_arar(c), "o save guarda o canteiro sem arar")
	_conferir(copia.mover_tile(c, Vector2i(8, 8))["ok"] and copia.precisa_arar(Vector2i(8, 8)), "o canteiro movido continua sem arar")
	var aplicado := _nova()
	aplicado.carregar(roca.para_dicionario())
	_conferir(Operacoes.aplicar(aplicado, Operacoes.ARAR, Operacoes.casa(c), 61.0, "arar-2")["ok"] and not aplicado.precisa_arar(c), "a operação arar refaz a aragem")


func _testar_xp_e_niveis() -> void:
	# Nível 1 pede 10 de XP, nível 2 pede 20 (xp_base 10, expoente 1).
	var fazenda := _nova({}, false)
	_conferir(fazenda.xp_para_subir() == 10 and fazenda.xp_para_subir(2) == 20 and fazenda.xp_para_subir(5) == 50, "o XP para subir segue a curva da configuração")
	_conferir(fazenda.nivel == 1 and fazenda.xp == 0, "a fazenda começa no nível 1 sem XP")
	_conferir(fazenda.xp_da_colheita("milho") == 3, "o milho de teste rende 3 de XP")
	_conferir(fazenda.xp_da_colheita("fantasma") == 0, "cultura desconhecida não rende XP")
	var casas := _plantar_varias(fazenda, "milho", 5, 0.0)
	_conferir(fazenda.colher(casas[0], 5.0)["motivo"] == Farm.RECUSA_AINDA_CRESCENDO, "colheita recusada não dá XP")
	_conferir(fazenda.xp == 0, "XP continua zero depois da colheita recusada")
	for i in 3:
		var colheita_i := fazenda.colher(casas[i], 10.0)
		_conferir(colheita_i["ok"] and int(colheita_i["xp"]) == 3 and int(colheita_i["niveis_ganhos"]) == 0, "colher soma o XP da cultura sem subir ainda")
	_conferir(fazenda.xp == 9 and fazenda.nivel == 1, "3 colheitas de milho dão 9 de XP no nível 1")
	var sobe := fazenda.colher(casas[3], 10.0)
	_conferir(int(sobe["niveis_ganhos"]) == 1, "a quarta colheita passa de 10 e sobe um nível")
	_conferir(fazenda.nivel == 2, "agora é o nível 2")
	_conferir(fazenda.xp == 2, "a sobra de XP (12 - 10) continua no nível novo")
	_conferir(int(fazenda.colher(casas[4], 10.0)["niveis_ganhos"]) == 0 and fazenda.xp == 5, "no nível 2 o XP segue somando a partir da sobra")

	# Exatamente o XP que falta também sobe, e a sobra é zero.
	var justa := _nova({}, false)
	_com_estado(justa, {"xp": 7})
	var casa_justa := _plantar_varias(justa, "milho", 1, 0.0)
	justa.colher(casa_justa[0], 10.0)
	_conferir(justa.nivel == 2 and justa.xp == 0, "juntar exatamente o XP do nível sobe com sobra zero")

	# Uma colheita pode subir vários níveis.
	var rica := _nova({}, false)
	var casa_ouro := _plantar_varias(rica, "ouro", 1, 0.0)
	var salto := rica.colher(casa_ouro[0], 10.0)
	_conferir(int(salto["niveis_ganhos"]) == 2, "45 de XP sobem dois níveis (10 + 20)")
	_conferir(rica.nivel == 3 and rica.xp == 15, "nível 3 com 15 de XP de sobra")

	# O nível não passa do máximo.
	var topo := _nova({"niveis": {"xp_base": 10, "expoente": 1.0, "nivel_maximo": 3}}, false)
	_conferir(topo.nivel_maximo() == 3, "o nível máximo vem da configuração")
	var ouros := _plantar_varias(topo, "ouro", 3, 0.0)
	var primeira := topo.colher(ouros[0], 10.0)
	_conferir(topo.nivel == 3 and int(primeira["niveis_ganhos"]) == 2, "chega ao nível máximo")
	var alem := topo.colher(ouros[1], 10.0)
	_conferir(topo.nivel == 3 and int(alem["niveis_ganhos"]) == 0, "no máximo, colher não sobe mais")
	_conferir(topo.xp <= topo.xp_para_subir(), "no máximo, o XP guardado não passa do que o nível pediria")
	topo.colher(ouros[2], 10.0)
	_conferir(topo.nivel == 3 and topo.xp <= topo.xp_para_subir(), "colher de novo no máximo continua no máximo")
	_com_estado(topo, {"nivel": 50})
	_conferir(topo.nivel == 3, "carregar um save com nível acima do máximo limita ao máximo")
	_com_estado(topo, {"nivel": 0})
	_conferir(topo.nivel == 1, "carregar nível zero vira nível 1")

	# Nível mínimo bloqueia a compra de semente.
	var curta := _nova({}, false)
	_conferir(curta.nivel_minimo("raro") == 3 and curta.nivel_minimo("milho") == 1, "cada cultura tem o seu nível mínimo")
	_conferir(curta.nivel_minimo("fantasma") == 1, "cultura sem dados pede nível 1")
	var moedas := curta.moedas
	var recusa := curta.comprar_semente("raro", 1)
	_conferir(recusa["motivo"] == Farm.RECUSA_NIVEL_BAIXO, "recusa semente de cultura de nível mais alto")
	_conferir(int(recusa.get("nivel", 0)) == 3, "diz o nível que a cultura pede")
	_conferir(curta.moedas == moedas and curta.quantidade_de_sementes("raro") == 0, "a compra recusada por nível não gasta nada")
	_conferir(curta.pode_comprar_semente("raro", 1)["motivo"] == Farm.RECUSA_NIVEL_BAIXO, "a consulta também recusa por nível")
	_com_estado(curta, {"nivel": 2})
	_conferir(curta.comprar_semente("raro", 1)["motivo"] == Farm.RECUSA_NIVEL_BAIXO, "nível 2 ainda não basta para a cultura de nível 3")
	_com_estado(curta, {"nivel": 3})
	_conferir(curta.comprar_semente("raro", 1)["ok"], "no nível mínimo a compra passa")
	_conferir(curta.quantidade_de_sementes("raro") == 1 and curta.moedas == moedas - 5, "a compra liberada entrega a semente e desconta o preço")

	# Plantar pagando direto com moedas: sem semente guardada, o nível também barra.
	var direto := _nova({}, false)
	direto.sementes.clear()
	direto.colocar_terra(Vector2i(0, 0))
	direto.colocar_terra(Vector2i(4, 0))
	var barrado := direto.plantar(Vector2i(0, 0), "raro", 0.0)
	_conferir(barrado["motivo"] == Farm.RECUSA_NIVEL_BAIXO and int(barrado.get("nivel", 0)) == 3, "sem semente guardada, o plantio pede o nível da cultura")
	var antes := direto.moedas
	var pago := direto.plantar(Vector2i(0, 0), "milho", 0.0)
	_conferir(pago["ok"] and int(pago["preco"]) == direto.preco_da_semente("milho"), "o plantio pago devolve o preço")
	_conferir(direto.moedas == antes - direto.preco_da_semente("milho"), "o plantio desconta o preço da semente das moedas")
	_conferir(int(direto.estatisticas.get("sementes_compradas", 0)) == 1, "plantio pago conta como semente comprada")
	_conferir(int(direto.historico[-1].get("moedas", 0)) == -direto.preco_da_semente("milho"), "o histórico do plantio mostra as moedas")
	_conferir(direto.pode_pagar_plantio("milho", 0)["motivo"] == Farm.RECUSA_SEM_MOEDAS, "sem moedas disponíveis, não paga o plantio")
	direto.sementes["raro"] = 1
	_conferir(direto.plantar(Vector2i(4, 0), "raro", 0.0)["ok"] and direto.moedas == antes - direto.preco_da_semente("milho"), "semente guardada planta sem custo, mesmo acima do nível")


func _testar_deposito() -> void:
	# Cabem 13 unidades: um milho (9) mais um trigo (4) lotam o depósito.
	var fazenda := _nova({"deposito": {"capacidade": 13}}, false)
	_conferir(fazenda.capacidade_do_deposito() == 13, "a capacidade vem da configuração")
	_conferir(fazenda.ocupacao_do_deposito() == 0 and fazenda.espaco_no_deposito() == 13, "depósito vazio: ocupação 0 e todo o espaço livre")
	_conferir(fazenda.valor_do_deposito() == 0, "depósito vazio vale zero")
	var milhos := _plantar_varias(fazenda, "milho", 2, 0.0, 0)
	var trigos := _plantar_varias(fazenda, "trigo", 1, 0.0, 1)
	_conferir(fazenda.colher(milhos[0], 10.0)["ok"], "a primeira colheita cabe")
	_conferir(fazenda.ocupacao_do_deposito() == 9 and fazenda.espaco_no_deposito() == 4, "ocupação 9, espaço 4")

	var xp_antes := fazenda.xp
	var historico_antes := fazenda.historico.size()
	var colheitas_antes: Variant = fazenda.estatisticas.get("colheitas", 0)
	var cheia := fazenda.colher(milhos[1], 10.0)
	_conferir(cheia["motivo"] == Farm.RECUSA_DEPOSITO_CHEIO, "colheita que não cabe é recusada")
	_conferir(int(cheia.get("quantidade", 0)) == 9 and int(cheia.get("espaco", -1)) == 4, "diz quanto renderia e quanto cabe")
	_conferir(String(cheia.get("cultura", "")) == "milho", "diz qual cultura não coube")
	_conferir(fazenda.estado_da_casa(milhos[1]) == Farm.Estado.PLANTADO, "o tile continua plantado")
	_conferir(fazenda.esta_madura(milhos[1], 10.0), "o tile continua maduro")
	_conferir(fazenda.quantidade_colhida("milho") == 9 and fazenda.ocupacao_do_deposito() == 9, "nada entra pela metade")
	_conferir(fazenda.xp == xp_antes, "colheita recusada não dá XP")
	_conferir(fazenda.historico.size() == historico_antes, "colheita recusada não entra no histórico")
	_conferir(fazenda.estatisticas.get("colheitas", 0) == colheitas_antes, "colheita recusada não conta nas estatísticas")
	_conferir(fazenda.pode_colher(milhos[1], 10.0)["motivo"] == Farm.RECUSA_DEPOSITO_CHEIO, "a consulta também diz que o depósito está cheio")

	# Cabendo exatamente, passa.
	_conferir(fazenda.colher(trigos[0], 10.0)["ok"], "a colheita que cabe exatamente (4 em 4) passa")
	_conferir(fazenda.ocupacao_do_deposito() == 13 and fazenda.espaco_no_deposito() == 0, "depósito lotado")
	_conferir(fazenda.valor_do_deposito() == 9 * 1 + 4 * 3, "o depósito vale a soma de cada cultura pelo seu preço")
	_conferir(int(fazenda.colher(milhos[1], 10.0).get("espaco", -1)) == 0, "lotado, o espaço informado é zero")

	# Vendendo, volta a caber.
	_conferir(fazenda.vender("milho", 9)["ok"], "vende o milho guardado")
	_conferir(fazenda.ocupacao_do_deposito() == 4 and fazenda.espaco_no_deposito() == 9, "vender libera espaço")
	_conferir(fazenda.colher(milhos[1], 10.0)["ok"], "depois de vender, a colheita que estava presa entra")
	_conferir(fazenda.quantidade_colhida("milho") == 9 and fazenda.ocupacao_do_deposito() == 13, "o milho entrou inteiro")
	_conferir(fazenda.estado_da_casa(milhos[1]) == Farm.Estado.TERRA, "o tile voltou a ser terra")

	# Vender tudo, numa operação só.
	var moedas := fazenda.moedas
	var historico := fazenda.historico.size()
	var tudo := fazenda.vender_tudo(20.0)
	_conferir(tudo["ok"], "vender tudo funciona com depósito cheio")
	_conferir(int(tudo["quantidade"]) == 13 and int(tudo["valor"]) == 21, "vende 13 unidades por 21 moedas")
	var itens: Dictionary = tudo["itens"]
	_conferir(int(itens.get("milho", 0)) == 9 and int(itens.get("trigo", 0)) == 4, "devolve o que vendeu de cada cultura")
	_conferir(fazenda.moedas == moedas + 21, "soma as moedas")
	_conferir(fazenda.quantidade_colhida("milho") == 0 and fazenda.quantidade_colhida("trigo") == 0 and fazenda.ocupacao_do_deposito() == 0, "esvazia todas as culturas")
	_conferir(fazenda.historico.size() == historico + 1, "vender tudo gera uma transação só")
	_conferir(String(fazenda.historico.back()["tipo"]) == Farm.TIPO_VENDA and int(fazenda.historico.back()["quantidade"]) == 13, "a transação é uma venda de 13 unidades")
	_conferir(int(fazenda.estatisticas.get("unidades_vendidas", 0)) == 22 and int(fazenda.estatisticas.get("moedas_ganhas", 0)) == 30, "as estatísticas somam as duas vendas (9 + 13 unidades, 9 + 21 moedas)")
	var de_novo := fazenda.vender_tudo(21.0)
	_conferir(de_novo["motivo"] == Farm.RECUSA_SEM_COLHEITA, "vender tudo com depósito vazio é recusado")
	_conferir(fazenda.moedas == moedas + 21 and fazenda.historico.size() == historico + 1, "a recusa não muda moedas nem histórico")
	_conferir(_nova().vender_tudo()["motivo"] == Farm.RECUSA_SEM_COLHEITA, "fazenda nova também recusa vender tudo")

	# Capacidade zero quer dizer sem limite.
	var livre := _nova({"deposito": {"capacidade": 0}}, false)
	_conferir(livre.capacidade_do_deposito() == 0, "capacidade zero fica zero")
	_conferir(livre.espaco_no_deposito() >= 1000000, "sem limite, o espaço é enorme")
	var muitos := _plantar_varias(livre, "milho", 6, 0.0)
	for casa in muitos:
		livre.colher(casa, 10.0)
	_conferir(livre.quantidade_colhida("milho") == 54 and livre.ocupacao_do_deposito() == 54, "sem limite, colhe quanto quiser")
	_conferir(livre.espaco_no_deposito() >= 1000000, "sem limite, o espaço continua enorme com o depósito cheio de coisa")
	_conferir(_nova({"deposito": {}}, false).capacidade_do_deposito() == 0, "sem bloco de capacidade, não há limite")
	_conferir(_nova({"deposito": {"capacidade": -5}}, false).capacidade_do_deposito() == 0, "capacidade negativa vira sem limite")

	# Capacidade menor que uma colheita: nunca cabe.
	var pequena := _nova({"deposito": {"capacidade": 5}}, false)
	var tile_grande := _plantar_varias(pequena, "milho", 1, 0.0)
	var nao_cabe := pequena.colher(tile_grande[0], 10.0)
	_conferir(nao_cabe["motivo"] == Farm.RECUSA_DEPOSITO_CHEIO and int(nao_cabe["quantidade"]) == 9 and int(nao_cabe["espaco"]) == 5, "colheita maior que o depósito inteiro é recusada")
	_conferir(pequena.estado_da_casa(tile_grande[0]) == Farm.Estado.PLANTADO and pequena.quantidade_colhida("milho") == 0, "e não perde a plantação")


# --- Sem duplicação ---

func _pre_com_terra() -> Farm:
	var fazenda := _nova()
	fazenda.colocar_terra(Vector2i(0, 0), 0.0)
	return fazenda


func _pre_plantada() -> Farm:
	var fazenda := _pre_com_terra()
	fazenda.plantar(Vector2i(0, 0), "milho", 0.0)
	return fazenda


func _pre_com_colheita() -> Farm:
	var fazenda := _pre_plantada()
	fazenda.colher(Vector2i(0, 0), 10.0)
	return fazenda


func _pre_nivel_2() -> Farm:
	var fazenda := _nova()
	_com_estado(fazenda, {"nivel": 2})
	return fazenda


## Aplica a operação uma vez numa fazenda e duas (com o mesmo id "op1") em outra:
## as duas têm que terminar iguais, e a segunda chamada tem que voltar "repetida".
func _conferir_aplica_uma_vez(nome: String, preparar: Callable, operacao: Callable) -> void:
	var uma: Farm = preparar.call()
	var duas: Farm = preparar.call()
	var primeira: Dictionary = operacao.call(uma)
	var primeira_da_outra: Dictionary = operacao.call(duas)
	var segunda: Dictionary = operacao.call(duas)
	_conferir(primeira["ok"] and not primeira.has("repetida"), "%s: a primeira chamada aplica" % nome)
	_conferir(primeira_da_outra["ok"], "%s: a primeira chamada da outra fazenda aplica" % nome)
	_conferir(segunda["ok"] and segunda.get("repetida", false) == true, "%s: a segunda chamada com o mesmo id devolve ok e repetida" % nome)
	_conferir(String(segunda.get("motivo", "x")) == "", "%s: a repetida não traz motivo de recusa" % nome)
	_conferir(String(uma.historico.back()["id"]) == "op1", "%s: a transação guarda o id da operação" % nome)
	_conferir(duas.moedas == uma.moedas and duas.gemas == uma.gemas, "%s: as moedas são as de uma aplicação só" % nome)
	_conferir(duas.ocupacao_do_deposito() == uma.ocupacao_do_deposito() and JSON.stringify(duas.colheita) == JSON.stringify(uma.colheita), "%s: o depósito é o de uma aplicação só" % nome)
	_conferir(JSON.stringify(duas.sementes) == JSON.stringify(uma.sementes), "%s: as sementes são as de uma aplicação só" % nome)
	_conferir(duas.xp == uma.xp and duas.nivel == uma.nivel, "%s: o XP é o de uma aplicação só" % nome)
	_conferir(duas.historico.size() == uma.historico.size(), "%s: o histórico tem uma transação só" % nome)
	_conferir(JSON.stringify(duas.estatisticas) == JSON.stringify(uma.estatisticas), "%s: as estatísticas são as de uma aplicação só" % nome)
	_conferir(JSON.stringify(duas.para_dicionario()) == JSON.stringify(uma.para_dicionario()), "%s: o estado inteiro é igual" % nome)


func _testar_sem_duplicacao() -> void:
	_conferir_aplica_uma_vez("colocar_terra", _nova, func(f: Farm) -> Dictionary: return f.colocar_terra(Vector2i(4, 4), 20.0, "op1"))
	_conferir_aplica_uma_vez("comprar_semente", _nova, func(f: Farm) -> Dictionary: return f.comprar_semente("milho", 3, 20.0, "op1"))
	_conferir_aplica_uma_vez("plantar", _pre_com_terra, func(f: Farm) -> Dictionary: return f.plantar(Vector2i(0, 0), "milho", 20.0, "op1"))
	_conferir_aplica_uma_vez("colher", _pre_plantada, func(f: Farm) -> Dictionary: return f.colher(Vector2i(0, 0), 20.0, "op1"))
	_conferir_aplica_uma_vez("vender", _pre_com_colheita, func(f: Farm) -> Dictionary: return f.vender("milho", 4, 20.0, "op1"))
	_conferir_aplica_uma_vez("vender_tudo", _pre_com_colheita, func(f: Farm) -> Dictionary: return f.vender_tudo(20.0, "op1"))
	_conferir_aplica_uma_vez("comprar_terreno", _pre_nivel_2, func(f: Farm) -> Dictionary: return f.comprar_terreno("leste", 20.0, "op1"))

	# Colher o mesmo tile duas vezes, com ids diferentes: a segunda não tem o que colher.
	var fazenda := _pre_plantada()
	_conferir(fazenda.colher(Vector2i(0, 0), 10.0, "a")["ok"], "a primeira colheita aplica")
	var segunda := fazenda.colher(Vector2i(0, 0), 10.0, "b")
	_conferir(segunda["motivo"] == Farm.RECUSA_NADA_PLANTADO, "colher o mesmo tile de novo, com outro id, é recusado")
	_conferir(not segunda.has("repetida"), "a recusa não se disfarça de repetida")
	_conferir(fazenda.quantidade_colhida("milho") == 9 and fazenda.xp == 3, "a colheita e o XP não duplicam")
	# Recusa não grava o id: ele continua livre para uma operação de verdade.
	var ids_guardados: Array = fazenda.para_dicionario()["operacoes"]
	_conferir(not ids_guardados.has("b"), "a operação recusada não guarda o id")
	fazenda.arar(Vector2i(0, 0), 19.0)
	fazenda.plantar(Vector2i(0, 0), "milho", 20.0, "p2")
	_conferir(fazenda.colher(Vector2i(0, 0), 30.0, "b")["ok"], "o id da operação recusada ainda pode ser usado depois")
	_conferir(fazenda.quantidade_colhida("milho") == 18, "a segunda colheita de verdade entra")

	# Vender mais do que tem, com toque repetido, não deixa a colheita negativa.
	var vendedora := _pre_com_colheita()
	var moedas := vendedora.moedas
	_conferir(vendedora.vender("milho", 5, 20.0, "a")["ok"], "vende 5 de 9")
	_conferir(vendedora.vender("milho", 5, 20.0, "a").get("repetida", false) == true, "o mesmo toque repetido não vende de novo")
	_conferir(vendedora.quantidade_colhida("milho") == 4 and vendedora.moedas == moedas + 5, "o toque repetido não mexeu em nada")
	var excesso := vendedora.vender("milho", 5, 21.0, "b")
	_conferir(excesso["motivo"] == Farm.RECUSA_SEM_COLHEITA and int(excesso.get("falta", 0)) == 1, "outro toque de 5 não cabe em 4 e diz quanto falta")
	_conferir(vendedora.quantidade_colhida("milho") == 4, "a colheita não fica negativa")
	var sem_id := _pre_com_colheita()
	sem_id.vender("milho", 5)
	_conferir(sem_id.vender("milho", 5)["motivo"] == Farm.RECUSA_SEM_COLHEITA and sem_id.quantidade_colhida("milho") == 4, "sem id o segundo toque é recusado por falta de colheita")

	# Sem id nunca vira "repetida": cada chamada vale.
	var livre := _nova()
	livre.comprar_semente("milho", 1)
	_conferir(livre.comprar_semente("milho", 1)["ok"] and livre.quantidade_de_sementes("milho") == 4, "sem id, duas compras iguais valem as duas")
	var guardados: Array = livre.para_dicionario()["operacoes"]
	_conferir(guardados.is_empty(), "sem id nada é guardado na lista de operações")
	var recusada := livre.comprar_semente("milho", 9999, 0.0, "x")
	_conferir(not recusada["ok"] and (livre.para_dicionario()["operacoes"] as Array).is_empty(), "operação recusada não grava o id")
	_conferir(livre.comprar_semente("milho", 1, 0.0, "x")["ok"], "o id de uma operação recusada ainda vale")

	# Recarregar no meio: o arquivo guarda os ids, então repetir depois de carregar não aplica de novo.
	var antes := _nova()
	antes.comprar_semente("milho", 3, 5.0, "compra-1")
	antes.colocar_terra(Vector2i(8, 8), 6.0, "terra-1")
	antes.plantar(Vector2i(8, 8), "milho", 7.0, "plantio-1")
	antes.colher(Vector2i(8, 8), 17.0, "colheita-1")
	var arquivo := _via_json(antes.para_dicionario())
	var depois := Farm.new(_config_de_teste(), _culturas_de_teste())
	depois.carregar(arquivo)
	var estado_antes := JSON.stringify(_via_json(depois.para_dicionario()))
	for repeticao: Dictionary in [
		depois.comprar_semente("milho", 3, 5.0, "compra-1"),
		depois.colocar_terra(Vector2i(8, 8), 6.0, "terra-1"),
		depois.plantar(Vector2i(8, 8), "milho", 7.0, "plantio-1"),
		depois.colher(Vector2i(8, 8), 17.0, "colheita-1"),
	]:
		_conferir(repeticao["ok"] and repeticao.get("repetida", false) == true, "depois de recarregar, repetir um id guardado devolve repetida")
	_conferir(JSON.stringify(_via_json(depois.para_dicionario())) == estado_antes, "depois de recarregar, repetir os ids não muda nada")
	_conferir(depois.quantidade_colhida("milho") == 9 and depois.moedas == antes.moedas, "colheita e moedas continuam as de uma aplicação")
	_conferir(depois.colher(Vector2i(8, 8), 17.0, "colheita-2")["motivo"] == Farm.RECUSA_NADA_PLANTADO, "depois de recarregar, colher o tile já colhido é recusado")

	# O limite de ids guardados descarta os mais antigos, sem quebrar.
	var longa := _nova({"moedas_iniciais": 1000000})
	var total := Farm.LIMITE_DE_OPERACOES + 5
	for i in total:
		longa.comprar_semente("milho", 1, float(i), "op_%d" % i)
	var lista: Array = longa.para_dicionario()["operacoes"]
	_conferir(lista.size() == Farm.LIMITE_DE_OPERACOES, "só os últimos ids ficam guardados")
	_conferir(lista[0] == "op_5" and lista[lista.size() - 1] == "op_%d" % (total - 1), "os ids mais antigos saíram e os mais novos ficaram")
	_conferir(longa.comprar_semente("milho", 1, 0.0, "op_5").get("repetida", false) == true, "o mais antigo que ficou ainda é reconhecido")
	_conferir(longa.comprar_semente("milho", 1, 0.0, "op_%d" % (total - 1)).get("repetida", false) == true, "o mais novo é reconhecido")
	var sementes := longa.quantidade_de_sementes("milho")
	var esquecida := longa.comprar_semente("milho", 1, 0.0, "op_0")
	_conferir(esquecida["ok"] and not esquecida.has("repetida") and longa.quantidade_de_sementes("milho") == sementes + 1, "um id já descartado volta a valer, sem quebrar")
	_conferir((longa.para_dicionario()["operacoes"] as Array).size() == Farm.LIMITE_DE_OPERACOES, "a lista continua no limite")
	_conferir(longa.historico.size() == Farm.LIMITE_DO_HISTORICO, "o histórico também ficou no limite")


# --- Histórico e estatísticas ---

func _testar_historico() -> void:
	var fazenda := _nova()
	_conferir(fazenda.historico.is_empty() and fazenda.estatisticas.is_empty(), "fazenda nova não tem histórico nem estatísticas")
	fazenda.colocar_terra(Vector2i(0, 0), 10.0, "t1")
	fazenda.colocar_terra(Vector2i(4, 0), 20.0, "t2")
	fazenda.comprar_semente("milho", 3, 30.0, "c1")
	fazenda.comprar_semente("trigo", 1, 31.0, "c2")
	fazenda.plantar(Vector2i(0, 0), "milho", 40.0, "p1")
	fazenda.sementes["trigo"] = 1
	fazenda.plantar(Vector2i(4, 0), "trigo", 41.0, "p2")
	fazenda.colher(Vector2i(0, 0), 60.0, "h1")
	fazenda.colher(Vector2i(4, 0), 61.0, "h2")
	fazenda.vender("milho", 4, 70.0, "v1")
	fazenda.vender_tudo(71.0, "v2")
	_com_estado(fazenda, {"nivel": 2})
	fazenda.comprar_terreno("leste", 80.0, "e1")

	var tipos := ["tile", "tile", "compra_semente", "compra_semente", "plantio", "plantio", "colheita", "colheita", "venda", "venda", "expansao"]
	_conferir(fazenda.historico.size() == tipos.size(), "cada operação aplicada gera uma transação")
	if fazenda.historico.size() != tipos.size():
		return
	for i in tipos.size():
		var transacao := fazenda.historico[i]
		_conferir(String(transacao["tipo"]) == tipos[i], "a transação %d é do tipo %s" % [i, tipos[i]])
		_conferir(transacao.has("em") and transacao.has("id"), "a transação %d tem instante e id" % i)

	var t_primeiro := fazenda.historico[0]
	_conferir(_perto(float(t_primeiro["em"]), 10.0) and String(t_primeiro["id"]) == "t1", "o tile guarda o instante e o id")
	var compra := fazenda.historico[2]
	_conferir(String(compra["cultura"]) == "milho" and int(compra["quantidade"]) == 3 and int(compra["moedas"]) == -15, "a compra de semente tem cultura, quantidade e moedas negativas")
	_conferir(int(fazenda.historico[3]["moedas"]) == -2 and int(fazenda.historico[3]["quantidade"]) == 1, "a segunda compra também")
	var plantio := fazenda.historico[4]
	_conferir(String(plantio["cultura"]) == "milho" and int(plantio["quantidade"]) == 1 and _perto(float(plantio["em"]), 40.0), "o plantio guarda cultura, 1 semente e o instante")
	var colheita := fazenda.historico[6]
	_conferir(String(colheita["cultura"]) == "milho" and int(colheita["quantidade"]) == 9 and int(colheita["xp"]) == 3, "a colheita guarda cultura, quantidade e XP")
	_conferir(int(fazenda.historico[7]["quantidade"]) == 4 and int(fazenda.historico[7]["xp"]) == 4, "a colheita de trigo também")
	var venda := fazenda.historico[8]
	_conferir(String(venda["cultura"]) == "milho" and int(venda["quantidade"]) == 4 and int(venda["moedas"]) == 4, "a venda tem moedas positivas")
	var venda_geral := fazenda.historico[9]
	var itens_vendidos: Dictionary = venda_geral["itens"]
	_conferir(int(venda_geral["quantidade"]) == 9 and int(venda_geral["moedas"]) == 17, "vender tudo soma as moedas de tudo (5 x 1 + 4 x 3)")
	_conferir(int(itens_vendidos.get("milho", 0)) == 5 and int(itens_vendidos.get("trigo", 0)) == 4, "vender tudo lista o que vendeu")
	var expansao := fazenda.historico[10]
	_conferir(String(expansao["terreno"]) == "leste" and int(expansao["moedas"]) == -_preco_do_bloco(0, 18), "a expansão tem terreno e moedas negativas")

	# Estatísticas da vida da fazenda.
	var totais := fazenda.estatisticas
	_conferir(int(totais.get("sementes_compradas", 0)) == 4, "estatística: sementes compradas")
	_conferir(int(totais.get("colheitas", 0)) == 2, "estatística: colheitas")
	_conferir(int(totais.get("unidades_colhidas", 0)) == 13, "estatística: unidades colhidas")
	_conferir(int(totais.get("unidades_vendidas", 0)) == 13, "estatística: unidades vendidas (4 + 9)")
	_conferir(int(totais.get("moedas_ganhas", 0)) == 21, "estatística: moedas ganhas (4 + 17)")

	# O que é recusado não deixa rastro.
	var antes := JSON.stringify(fazenda.para_dicionario())
	fazenda.colocar_terra(Vector2i(200, 200), 90.0, "r1")
	fazenda.comprar_semente("raro", 1, 90.0, "r2")
	fazenda.comprar_semente("milho", 99999, 90.0, "r3")
	fazenda.plantar(Vector2i(16, 16), "milho", 90.0, "r4")
	fazenda.colher(Vector2i(16, 16), 90.0, "r5")
	fazenda.vender("milho", 999, 90.0, "r6")
	fazenda.comprar_terreno("leste", 90.0, "r7")
	fazenda.comprar_terreno("fantasma", 90.0, "r8")
	fazenda.vender_tudo(90.0, "r9")
	_conferir(JSON.stringify(fazenda.para_dicionario()) == antes, "operações recusadas não geram transação, estatística nem id")

	# O histórico tem tamanho limitado: ficam as transações mais novas.
	var longa := _nova({"moedas_iniciais": 100000}, false)
	var total := Farm.LIMITE_DO_HISTORICO + 10
	for i in total:
		longa.comprar_semente("milho", 1, float(i))
	_conferir(longa.historico.size() == Farm.LIMITE_DO_HISTORICO, "o histórico não passa do limite")
	_conferir(_perto(float(longa.historico[0]["em"]), 10.0), "as transações mais antigas saem primeiro")
	_conferir(_perto(float(longa.historico.back()["em"]), float(total - 1)), "a mais nova fica no fim")
	_conferir(int(longa.estatisticas.get("sementes_compradas", 0)) == total, "as estatísticas continuam somando o que saiu do histórico")
	_conferir((longa.para_dicionario()["historico"] as Array).size() == Farm.LIMITE_DO_HISTORICO, "o save leva só o histórico limitado")


# --- Salvar e carregar ---

## Fazenda com um pouco de tudo: tiles, plantação, colheita, XP,
## terreno comprado, histórico e estatísticas.
func _fazenda_rica() -> Farm:
	var fazenda := _nova()
	fazenda.colocar_terra(Vector2i(0, 0), 100.0, "a")
	fazenda.colocar_terra(Vector2i(4, 0), 115.0, "b")
	fazenda.comprar_semente("milho", 3, 116.0)
	fazenda.plantar(Vector2i(0, 0), "milho", 120.0)
	fazenda.plantar(Vector2i(4, 0), "milho", 121.0)
	fazenda.colher(Vector2i(0, 0), 130.0)
	_com_estado(fazenda, {"nivel": 2})
	fazenda.comprar_terreno("leste", 140.0, "terreno")
	fazenda.colocar_terra(Vector2i(28, 0), 150.0)
	fazenda.vender("milho", 4, 155.0)
	return fazenda


func _testar_save() -> void:
	# Estado completo, ida e volta pelo texto do arquivo.
	var original := _fazenda_rica()
	var texto := JSON.stringify(original.para_dicionario())
	var lido: Variant = JSON.parse_string(texto)
	_conferir(typeof(lido) == TYPE_DICTIONARY, "o estado da fazenda vira JSON e volta como objeto")
	var carregada := Farm.new(_config_de_teste(), _culturas_de_teste())
	carregada.carregar(lido as Dictionary)
	_conferir(carregada.moedas == original.moedas and carregada.gemas == original.gemas and carregada.gemas == 7, "carregar reproduz moedas e gemas")
	_conferir(carregada.nivel == 2 and carregada.xp == original.xp and carregada.xp == 3, "carregar reproduz nível e XP")
	_conferir(carregada.quantidade_de_sementes("milho") == original.quantidade_de_sementes("milho"), "carregar reproduz as sementes")
	_conferir(carregada.quantidade_colhida("milho") == 5 and carregada.ocupacao_do_deposito() == 5, "carregar reproduz a colheita")
	_conferir(carregada.tiles_colocados == 3 and carregada.casas_com_terra().size() == 3, "carregar reproduz os tiles colocados")
	_conferir(carregada.estado_da_casa(Vector2i(0, 0)) == Farm.Estado.TERRA, "o tile colhido volta como terra vazia")
	_conferir(carregada.estado_da_casa(Vector2i(4, 0)) == Farm.Estado.PLANTADO and carregada.cultura_da_casa(Vector2i(4, 0)) == "milho", "o tile plantado volta com a cultura")
	_conferir(_perto(carregada.plantado_em(Vector2i(4, 0)), 121.0), "o tile plantado volta com o instante do plantio")
	_conferir(carregada.estado_da_casa(Vector2i(28, 0)) == Farm.Estado.TERRA, "o tile do terreno comprado volta")
	_conferir(carregada.terrenos_do_jogador() == original.terrenos_do_jogador() and carregada.terrenos_do_jogador().has("leste"), "carregar reproduz os terrenos")
	_conferir(carregada.dentro_da_area(Vector2i(8, 5)), "o terreno carregado conta na área jogável")
	_conferir(carregada.historico.size() == original.historico.size() and carregada.historico.size() == 9, "carregar reproduz o histórico")
	_conferir(String(carregada.historico[0]["tipo"]) == Farm.TIPO_TILE and String(carregada.historico.back()["tipo"]) == Farm.TIPO_VENDA, "o histórico volta na mesma ordem")
	for chave: String in original.estatisticas:
		_conferir(int(carregada.estatisticas.get(chave, -1)) == int(original.estatisticas[chave]), "carregar reproduz a estatística %s" % chave)
	_conferir(JSON.stringify(_via_json(carregada.para_dicionario())) == JSON.stringify(_via_json(original.para_dicionario())), "salvar a fazenda carregada dá o mesmo save")

	# Planta que amadureceu com o jogo fechado.
	var plantada := _nova()
	plantada.colocar_terra(Vector2i(8, 8), 900.0)
	plantada.plantar(Vector2i(8, 8), "milho", 1000.0)
	var depois := Farm.new(_config_de_teste(), _culturas_de_teste())
	depois.carregar(_via_json(plantada.para_dicionario()))
	_conferir(depois.estado_da_casa(Vector2i(8, 8)) == Farm.Estado.PLANTADO, "a planta continua plantada depois de carregar")
	_conferir(not depois.esta_madura(Vector2i(8, 8), 1009.0), "ainda não está madura antes do fim do tempo")
	_conferir(depois.esta_madura(Vector2i(8, 8), 1000.0 + 10.0), "amadureceu com o jogo fechado: madura quando passa o tempo")
	_conferir(depois.casas_maduras(5000.0) == [Vector2i(8, 8)], "a casa aparece entre as maduras")
	_conferir(depois.colher(Vector2i(8, 8), 5000.0)["ok"] and depois.quantidade_colhida("milho") == 9, "e dá para colher")

	# O que não existe mais nas regras é deixado de fora.
	var base := _via_json(_nova().para_dicionario())
	var estranho := base.duplicate(true)
	estranho["sementes"] = {"milho": 5, "nabo": 9}
	estranho["colheita"] = {"trigo": 2, "nabo": 4}
	estranho["terrenos"] = ["inicial", "fantasma", "leste", "leste"]
	estranho["casas"] = [
		{"x": 0, "y": 0, "cultura": "nabo", "plantado_em": 5.0},
		{"x": 4, "y": 0, "cultura": "milho", "plantado_em": 8.0},
		{"x": 200, "y": 200, "cultura": "", "plantado_em": 0.0},
		{"x": 28, "y": 4, "cultura": "", "plantado_em": 0.0},
		{"x": -36, "y": 0, "cultura": "milho", "plantado_em": 1.0},
		"lixo",
	]
	var tolerante := _nova()
	tolerante.carregar(estranho)
	_conferir(not tolerante.sementes.has("nabo") and tolerante.quantidade_de_sementes("milho") == 5, "cultura desconhecida some das sementes")
	_conferir(not tolerante.colheita.has("nabo") and tolerante.quantidade_colhida("trigo") == 2, "cultura desconhecida some da colheita")
	_conferir(tolerante.estado_da_casa(Vector2i(0, 0)) == Farm.Estado.TERRA and tolerante.cultura_da_casa(Vector2i(0, 0)) == "", "casa com cultura desconhecida vira terra vazia")
	_conferir(tolerante.cultura_da_casa(Vector2i(4, 0)) == "milho", "casa com cultura conhecida continua plantada")
	_conferir(tolerante.estado_da_casa(Vector2i(200, 200)) == Farm.Estado.LIVRE, "casa fora da área é ignorada")
	_conferir(tolerante.estado_da_casa(Vector2i(-36, 0)) == Farm.Estado.LIVRE, "casa à esquerda da área também")
	_conferir(tolerante.estado_da_casa(Vector2i(28, 4)) == Farm.Estado.TERRA, "casa no terreno que o save lista é aceita")
	_conferir(tolerante.casas_com_terra().size() == 3, "só as 3 casas válidas entram")
	var esperados: Array[String] = ["inicial", "leste"]
	_conferir(tolerante.terrenos_do_jogador() == esperados, "terreno desconhecido e repetido é ignorado")
	var sem_terreno := base.duplicate(true)
	sem_terreno["casas"] = [{"x": 28, "y": 4, "cultura": "", "plantado_em": 0.0}]
	var sozinha := _nova()
	sozinha.carregar(sem_terreno)
	_conferir(sozinha.estado_da_casa(Vector2i(28, 4)) == Farm.Estado.LIVRE, "casa de terreno que o save não lista é ignorada")
	_conferir(sozinha.tiles_colocados == 0, "ignorar a casa não conta como tile colocado")

	# Save com campos faltando carrega com os padrões.
	var vazia := _nova()
	vazia.carregar({})
	_conferir(vazia.moedas == 100 and vazia.gemas == 7, "sem moedas e gemas no save, valem as iniciais")
	_conferir(vazia.nivel == 1 and vazia.xp == 0, "sem nível e XP, começa no nível 1 sem XP")
	_conferir(vazia.quantidade_de_sementes("milho") == 2, "sem sementes no save, valem as iniciais")
	_conferir(vazia.colheita.is_empty() and vazia.ocupacao_do_deposito() == 0, "sem colheita no save, o depósito começa vazio")
	_conferir(vazia.casas_com_terra().is_empty() and vazia.tiles_colocados == 0, "sem casas no save, não há tiles")
	var so_inicial: Array[String] = ["inicial"]
	_conferir(vazia.terrenos_do_jogador() == so_inicial, "sem terrenos no save, só o inicial")
	_conferir(vazia.historico.is_empty() and vazia.estatisticas.is_empty(), "sem histórico nem estatísticas no save, ficam vazios")
	var primeira := vazia.colocar_terra(Vector2i(0, 0), 0.0, "novo")
	_conferir(primeira["ok"], "a fazenda carregada de um save vazio funciona")
	_conferir(vazia.colocar_terra(Vector2i(0, 0), 0.0, "novo").get("repetida", false) == true, "e o id guardado depois conta")
	var negativa := _nova()
	_com_estado(negativa, {"moedas": -50, "xp": -3})
	_conferir(negativa.moedas == 0 and negativa.xp == 0, "moedas e XP negativos no save viram zero")

	# Save antigo, de quando o jogo tinha Vigor: os campos sobram e são ignorados.
	var antigo := _fazenda_rica().para_dicionario()
	antigo["vigor"] = 7
	antigo["vigor_em"] = 123.0
	var de_antes := _nova()
	de_antes.carregar(antigo)
	_conferir(de_antes.moedas == _fazenda_rica().moedas and de_antes.tiles_colocados == 3 and de_antes.casas_com_terra().size() == 3, "save antigo com vigor e vigor_em carrega o resto normalmente")
	_conferir(not de_antes.para_dicionario().has("vigor") and not de_antes.para_dicionario().has("vigor_em"), "o save novo não guarda mais vigor nem vigor_em")
	_conferir(de_antes.colocar_terra(Vector2i(20, 20), 0.0)["ok"], "a fazenda carregada de um save antigo coloca terra")

	_testar_save_data()
	_testar_repositorio_local()


func _testar_save_data() -> void:
	var fazenda := _nova().para_dicionario()
	var sessao := {"semente": "milho"}
	var save := SaveData.montar(fazenda, sessao, 123.5)
	_conferir(int(save["versao"]) == SaveData.VERSAO, "montar grava a versão atual")
	_conferir(_perto(float(save["salvo_em"]), 123.5), "montar grava o instante")
	_conferir(save["fazenda"] == fazenda and save["sessao"] == sessao, "montar leva a fazenda e a sessão")
	var migrado := SaveData.migrar(save)
	_conferir(not migrado.is_empty(), "migrar aceita um save da versão atual")
	_conferir(int(migrado.get("versao", 0)) == SaveData.VERSAO, "o save migrado tem a versão atual")
	_conferir(migrado["fazenda"] == fazenda and migrado["sessao"] == sessao, "migrar mantém fazenda e sessão")

	_conferir(SaveData.migrar({}).is_empty(), "migrar recusa save vazio")
	_conferir(SaveData.migrar({"versao": SaveData.VERSAO}).is_empty(), "migrar recusa save sem fazenda")
	_conferir(SaveData.migrar({"versao": SaveData.VERSAO, "fazenda": "texto"}).is_empty(), "migrar recusa fazenda que não é objeto")
	_conferir(SaveData.migrar({"versao": SaveData.VERSAO + 1, "fazenda": {}}).is_empty(), "migrar recusa save de versão mais nova que o jogo")
	_conferir(SaveData.migrar({"versao": SaveData.VERSAO + 100, "fazenda": {}}).is_empty(), "migrar recusa save de versão muito mais nova")
	_conferir(SaveData.migrar({"versao": 0, "fazenda": {}}).is_empty(), "migrar recusa versão zero")
	_conferir(SaveData.migrar({"versao": -3, "fazenda": {}}).is_empty(), "migrar recusa versão negativa")
	var sem_versao := SaveData.migrar({"fazenda": {"moedas": 5}})
	_conferir(not sem_versao.is_empty(), "save sem versão é aceito, como versão 1")
	_conferir(int(sem_versao.get("versao", 1)) == SaveData.VERSAO, "save sem versão acaba na versão atual")
	_conferir(int((sem_versao["fazenda"] as Dictionary)["moedas"]) == 5, "save sem versão mantém a fazenda")
	var sem_sessao := SaveData.migrar({"versao": SaveData.VERSAO, "fazenda": {}})
	_conferir(sem_sessao.has("sessao") and (sem_sessao["sessao"] as Dictionary).is_empty(), "sessão ausente vira objeto vazio")
	var sessao_torta := SaveData.migrar({"versao": SaveData.VERSAO, "fazenda": {}, "sessao": "lixo"})
	_conferir(typeof(sessao_torta.get("sessao")) == TYPE_DICTIONARY and (sessao_torta["sessao"] as Dictionary).is_empty(), "sessão que não é objeto vira objeto vazio")
	var original := {"versao": SaveData.VERSAO, "fazenda": {"moedas": 1}}
	SaveData.migrar(original)
	_conferir(not original.has("sessao"), "migrar não mexe no save que recebeu")
	# O save passa pelo texto e continua valendo.
	var pelo_texto := SaveData.migrar(_via_json(save))
	_conferir(not pelo_texto.is_empty() and int(pelo_texto["versao"]) == SaveData.VERSAO, "o save montado sobrevive ao JSON")


func _apagar_arquivos_de_teste(caminho: String) -> void:
	for sufixo: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(caminho + sufixo):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(caminho + sufixo))


func _escrever_texto(caminho: String, texto: String) -> void:
	var arquivo := FileAccess.open(caminho, FileAccess.WRITE)
	if arquivo != null:
		arquivo.store_string(texto)
		arquivo.close()


func _testar_repositorio_local() -> void:
	var caminho := "user://teste_save_%d.json" % Time.get_ticks_usec()
	var copia := caminho + ".bak"
	_apagar_arquivos_de_teste(caminho)
	var repositorio := LocalSaveRepository.new(caminho)
	_conferir(repositorio is SaveRepository, "o repositório local cumpre o contrato do repositório")
	_conferir(repositorio.carregar().is_empty(), "carregar sem arquivo devolve vazio")
	_conferir(not FileAccess.file_exists(caminho), "carregar não cria arquivo")

	var fazenda := _fazenda_rica()
	var primeiro := SaveData.montar(fazenda.para_dicionario(), {"semente": "milho"}, 10.0)
	_conferir(repositorio.salvar(primeiro), "salva o primeiro save")
	_conferir(FileAccess.file_exists(caminho), "o arquivo principal existe")
	_conferir(not FileAccess.file_exists(copia), "no primeiro save ainda não há cópia")
	_conferir(not FileAccess.file_exists(caminho + ".tmp"), "o arquivo temporário não fica para trás")
	_conferir(JSON.stringify(repositorio.carregar()) == JSON.stringify(_via_json(primeiro)), "salvar e carregar devolve o mesmo save")
	var recarregada := Farm.new(_config_de_teste(), _culturas_de_teste())
	var migrado := SaveData.migrar(repositorio.carregar())
	recarregada.carregar(migrado["fazenda"])
	_conferir(recarregada.moedas == fazenda.moedas and recarregada.nivel == fazenda.nivel, "o save do arquivo carrega numa fazenda igual")

	fazenda.moedas += 5
	var segundo := SaveData.montar(fazenda.para_dicionario(), {"semente": "trigo"}, 20.0)
	_conferir(repositorio.salvar(segundo), "salva o segundo save")
	_conferir(FileAccess.file_exists(copia), "o segundo save cria a cópia .bak")
	_conferir(JSON.stringify(repositorio.carregar()) == JSON.stringify(_via_json(segundo)), "carregar devolve o save mais novo")
	var da_copia: Variant = JSON.parse_string(FileAccess.get_file_as_string(copia))
	_conferir(typeof(da_copia) == TYPE_DICTIONARY and JSON.stringify(da_copia) == JSON.stringify(_via_json(primeiro)), "a cópia guarda o save anterior")

	fazenda.moedas += 5
	var terceiro := SaveData.montar(fazenda.para_dicionario(), {"semente": "ouro"}, 30.0)
	_conferir(repositorio.salvar(terceiro), "salva o terceiro save")
	da_copia = JSON.parse_string(FileAccess.get_file_as_string(copia))
	_conferir(JSON.stringify(da_copia) == JSON.stringify(_via_json(segundo)), "a cópia é sempre o save anterior ao último")

	# Arquivo principal corrompido: vale a cópia.
	_escrever_texto(caminho, "{ isto não é json de jeito nenhum")
	var recuperado := repositorio.carregar()
	_conferir(not recuperado.is_empty(), "com o arquivo corrompido ainda dá para carregar")
	_conferir(JSON.stringify(recuperado) == JSON.stringify(_via_json(segundo)), "com o arquivo corrompido, carregar devolve a cópia")
	_escrever_texto(caminho, "[1, 2, 3]")
	_conferir(JSON.stringify(repositorio.carregar()) == JSON.stringify(_via_json(segundo)), "arquivo que não é objeto também cai na cópia")
	_escrever_texto(copia, "lixo também")
	_conferir(repositorio.carregar().is_empty(), "principal e cópia corrompidos: devolve vazio, sem quebrar")

	_conferir(repositorio.apagar(), "apagar devolve verdadeiro")
	_conferir(not FileAccess.file_exists(caminho) and not FileAccess.file_exists(copia) and not FileAccess.file_exists(caminho + ".tmp"), "apagar remove o principal, a cópia e o temporário")
	_conferir(repositorio.carregar().is_empty(), "depois de apagar, carregar devolve vazio")
	_conferir(repositorio.apagar(), "apagar sem nada para apagar também dá certo")
	_conferir(not SaveRepository.new().salvar({}) and SaveRepository.new().carregar().is_empty() and not SaveRepository.new().apagar(), "o contrato base não guarda nada")
	_apagar_arquivos_de_teste(caminho)


# --- Terrenos e expansão ---

func _testar_expansao() -> void:
	var fazenda := _nova({"moedas_iniciais": 1000})
	var inicial := Rect2i(0, 0, 6, 6)
	_conferir(fazenda.retangulo_do_terreno("inicial") == inicial, "o terreno inicial começa na casa (0, 0)")
	_conferir(fazenda.retangulo_do_terreno("leste") == Rect2i(6, 0, 3, 6), "o terreno do leste vem da configuração")
	_conferir(fazenda.retangulo_do_terreno("fantasma") == Rect2i(), "terreno desconhecido tem retângulo vazio")
	_conferir(fazenda.nome_do_terreno("leste") == "Terreno do leste" and fazenda.nome_do_terreno("fantasma") == "fantasma", "o nome vem da configuração, ou é o próprio id")
	var so_inicial: Array[String] = ["inicial"]
	_conferir(fazenda.terrenos_do_jogador() == so_inicial, "o jogador começa só com o terreno inicial")
	var a_venda: Array[String] = ["leste", "alem", "oeste", "longe", "quina"]
	_conferir(fazenda.terrenos_a_venda() == a_venda, "os terrenos a venda seguem a ordem da configuração")
	_conferir(fazenda.limites_da_area() == inicial, "sem expansão, a área é o terreno inicial")
	_conferir(fazenda.limites_do_mapa() == Rect2i(-3, -3, 35, 35), "o mapa é o limite do último estágio")
	_conferir(not fazenda.dentro_da_area(Vector2i(7, 0)) and not fazenda.dentro_da_area(Vector2i(-1, 0)), "antes da compra, as casas do terreno novo estão fora da área")
	_conferir(fazenda.colocar_terra(Vector2i(28, 0), 0.0)["motivo"] == Farm.RECUSA_FORA_DA_AREA, "não dava para colocar tile no terreno ainda não comprado")

	# O custo: a soma das casas do bloco pela curva, com desconto, e o nível do estágio.
	var custo := fazenda.custo_do_terreno("leste")
	var preco_do_leste := _preco_do_bloco(0, 18)
	_conferir(int(custo["moedas"]) == preco_do_leste and int(custo["nivel"]) == 2 and int(custo["casas"]) == 18, "o bloco do leste: 18 casas pela curva, com desconto, nível 2")
	_conferir(fazenda.preco_da_casa() == 2 and fazenda.preco_da_casa(9) == 3 and fazenda.preco_da_casa(18) == 4, "a casa custa 2 e sobe com as compradas")
	_conferir(not custo.has("vigor"), "o custo da expansão não tem a chave de energia")

	# Recusas, na ordem em que as regras olham.
	_conferir(fazenda.pode_comprar_terreno("inicial")["motivo"] == Farm.RECUSA_TERRENO_JA_COMPRADO, "o terreno inicial já é do jogador")
	_conferir(fazenda.pode_comprar_terreno("fantasma")["motivo"] == Farm.RECUSA_TERRENO_DESCONHECIDO, "recusa terreno que não existe")
	_conferir(fazenda.pode_comprar_terreno("")["motivo"] == Farm.RECUSA_TERRENO_DESCONHECIDO, "recusa id vazio")
	_conferir(fazenda.pode_comprar_terreno("longe")["motivo"] == Farm.RECUSA_TERRENO_DISTANTE, "recusa terreno que não encosta na área")
	_conferir(fazenda.pode_comprar_terreno("alem")["motivo"] == Farm.RECUSA_TERRENO_DISTANTE, "recusa terreno que só encosta num terreno que o jogador ainda não tem")
	_conferir(fazenda.pode_comprar_terreno("quina")["motivo"] == Farm.RECUSA_TERRENO_DISTANTE, "encostar só no canto não basta")
	var baixo := fazenda.comprar_terreno("leste", 0.0)
	_conferir(baixo["motivo"] == Farm.RECUSA_NIVEL_BAIXO and int(baixo.get("nivel", 0)) == 2, "recusa por nível e diz qual nível pede")
	_com_estado(fazenda, {"nivel": 2, "moedas": 10})
	var pobre := fazenda.comprar_terreno("leste", 0.0)
	_conferir(pobre["motivo"] == Farm.RECUSA_SEM_MOEDAS and int(pobre.get("falta", 0)) == preco_do_leste - 10, "recusa por moedas e diz quanto falta")
	_com_estado(fazenda, {"moedas": 1000})
	_conferir(fazenda.moedas == 1000 and fazenda.terrenos_do_jogador() == so_inicial, "nenhuma recusa gasta moedas nem entrega terreno")
	_conferir(fazenda.historico.is_empty(), "nenhuma recusa entra no histórico")

	# Primeira compra: o terreno do leste.
	var compra := fazenda.comprar_terreno("leste", 0.0)
	_conferir(compra["ok"] and int(compra["moedas"]) == preco_do_leste, "compra o terreno do leste")
	_conferir(fazenda.moedas == 1000 - preco_do_leste, "a compra desconta as moedas")
	var dois: Array[String] = ["inicial", "leste"]
	_conferir(fazenda.terrenos_do_jogador() == dois, "o terreno comprado entra na lista do jogador")
	var restantes: Array[String] = ["alem", "oeste", "longe", "quina"]
	_conferir(fazenda.terrenos_a_venda() == restantes, "o terreno comprado sai da lista de venda")
	_conferir(fazenda.pode_comprar_terreno("leste")["motivo"] == Farm.RECUSA_TERRENO_JA_COMPRADO, "recusa comprar o mesmo terreno duas vezes")
	_conferir(fazenda.comprar_terreno("leste", 0.0)["motivo"] == Farm.RECUSA_TERRENO_JA_COMPRADO and fazenda.moedas == 1000 - preco_do_leste, "e a segunda tentativa não cobra")
	_conferir(fazenda.dentro_da_area(Vector2i(6, 0)) and fazenda.dentro_da_area(Vector2i(8, 5)), "a área cresce com o terreno do leste")
	_conferir(not fazenda.dentro_da_area(Vector2i(9, 0)) and not fazenda.dentro_da_area(Vector2i(7, 6)), "e só com ele")
	_conferir(fazenda.limites_da_area() == Rect2i(0, 0, 9, 6), "os limites da área incluem o terreno comprado")
	_conferir(fazenda.limites_do_mapa() == Rect2i(-3, -3, 35, 35), "os limites do mapa não mudam com a compra")
	_conferir(fazenda.colocar_terra(Vector2i(28, 0), 0.0)["ok"], "agora dá para colocar tile no terreno novo")
	_conferir(fazenda.mover_tile(Vector2i(28, 0), Vector2i(32, 20))["ok"], "e mover tile para dentro dele")
	_conferir(String(fazenda.historico[0]["tipo"]) == Farm.TIPO_EXPANSAO, "a compra entra no histórico")
	_conferir(fazenda.casas_compradas() == 18 and fazenda.casas_da_area() == 54, "18 casas compradas, 54 na área")

	# Segunda compra: o terreno de além só encosta no do leste e fica noutro estágio.
	custo = fazenda.custo_do_terreno("alem")
	var preco_de_alem := _preco_do_bloco(18, 9)
	_conferir(int(custo["moedas"]) == preco_de_alem and int(custo["nivel"]) == 4, "o segundo bloco continua a curva de onde parou e pede o nível do estágio dele")
	_conferir(fazenda.pode_comprar_terreno("alem")["motivo"] == Farm.RECUSA_NIVEL_BAIXO, "depois de comprar o do leste, o de além é vizinho, mas pede nível 4")
	_com_estado(fazenda, {"nivel": 4})
	var alem := fazenda.comprar_terreno("alem", 0.0)
	_conferir(alem["ok"], "com nível 4 compra o terreno de além, que encosta no do leste")
	_conferir(fazenda.moedas == 1000 - preco_do_leste - preco_de_alem, "a segunda compra custou o preço do bloco")
	_conferir(fazenda.dentro_da_area(Vector2i(10, 2)) and not fazenda.dentro_da_area(Vector2i(10, 3)), "a área de além tem 3 linhas")
	_conferir(fazenda.estagio_atual() == 2, "com uma casa no terceiro estágio, o estágio atual é ele")

	# Terceira compra, em coordenadas negativas.
	var antes_do_oeste := fazenda.moedas
	_conferir(not fazenda.dentro_da_area(Vector2i(-1, 0)), "antes da compra, coordenada negativa está fora")
	_conferir(fazenda.comprar_terreno("oeste", 240.0)["ok"], "compra o terreno do oeste")
	_conferir(fazenda.moedas == antes_do_oeste - _preco_do_bloco(27, 18), "a terceira gastou o preço do bloco, mais caro que o primeiro do mesmo tamanho")
	_conferir(_preco_do_bloco(27, 18) > preco_do_leste, "a curva sobe: o mesmo tamanho custa mais depois")
	_conferir(fazenda.dentro_da_area(Vector2i(-1, 0)) and fazenda.dentro_da_area(Vector2i(-3, 5)), "a área cresce para coordenadas negativas")
	_conferir(not fazenda.dentro_da_area(Vector2i(-4, 0)) and not fazenda.dentro_da_area(Vector2i(-1, 6)), "e só até onde o terreno vai")
	_conferir(fazenda.colocar_terra(Vector2i(-8, 12), 240.0)["ok"], "dá para colocar tile em coordenada negativa")
	_conferir(fazenda.estado_da_casa(Vector2i(-8, 12)) == Farm.Estado.TERRA, "e o tile fica lá")
	var quatro: Array[String] = ["inicial", "leste", "alem", "oeste"]
	_conferir(fazenda.terrenos_do_jogador() == quatro, "os terrenos ficam na ordem da compra")
	_conferir(fazenda.limites_da_area() == Rect2i(-3, 0, 15, 6), "os limites da área cobrem leste, além e oeste")
	_conferir(fazenda.pode_comprar_terreno("longe")["motivo"] == Farm.RECUSA_TERRENO_DISTANTE, "o terreno distante continua distante")
	var quina_agora: String = fazenda.pode_comprar_terreno("quina")["motivo"]
	_conferir(quina_agora != Farm.RECUSA_TERRENO_DISTANTE, "o terreno da quina passa a encostar no do oeste depois que ele é comprado")

	# Carregar um save com terrenos mantém a área.
	var recarregada := _nova({"moedas_iniciais": 1000})
	recarregada.carregar(_via_json(fazenda.para_dicionario()))
	_conferir(recarregada.terrenos_do_jogador() == quatro and recarregada.dentro_da_area(Vector2i(-2, 3)), "o save carrega os terrenos e as casas deles")
	_conferir(recarregada.estado_da_casa(Vector2i(-8, 12)) == Farm.Estado.TERRA, "e os tiles em coordenadas negativas")
	_conferir(recarregada.preco_da_casa() == fazenda.preco_da_casa(), "a curva de custo continua de onde parou")

	# Sem bloco de expansão, nada está à venda.
	var sem_expansao := _nova({}, false)
	_conferir(sem_expansao.terrenos_a_venda().is_empty(), "sem expansão na configuração, nada está à venda")
	_conferir(sem_expansao.pode_comprar_terreno("leste")["motivo"] == Farm.RECUSA_TERRENO_DESCONHECIDO, "e qualquer terreno é desconhecido")
	_conferir(sem_expansao.limites_do_mapa() == inicial, "o mapa é só o terreno inicial")


# --- Caminho ---

## Confere um caminho: pontas certas, passos de uma casa, sem pisar em casa
## bloqueada no meio e sem cortar quina.
func _caminho_e_valido(caminho: Array[Vector2i], de: Vector2i, ate: Vector2i, bloqueadas: Dictionary) -> bool:
	if caminho.is_empty() or caminho.front() != de or caminho.back() != ate:
		return false
	for i in caminho.size():
		var casa := caminho[i]
		if i > 0 and i < caminho.size() - 1 and bloqueadas.has(casa):
			return false
		if i == 0:
			continue
		var passo := casa - caminho[i - 1]
		if maxi(absi(passo.x), absi(passo.y)) != 1:
			return false
		if passo.x != 0 and passo.y != 0:
			for lado: Vector2i in [caminho[i - 1] + Vector2i(passo.x, 0), caminho[i - 1] + Vector2i(0, passo.y)]:
				if bloqueadas.has(lado) and lado != de and lado != ate:
					return false
	return true


func _centro(casa: Vector2i, tamanho: float) -> Vector3:
	return Vector3((casa.x + 0.5) * tamanho, 0.0, (casa.y + 0.5) * tamanho)


func _testar_busca_de_caminho(achar: Callable, nome: String) -> void:
	var area := Rect2i(0, 0, 6, 6)
	var bloqueadas := {}
	var livre := func(casa: Vector2i) -> bool: return area.has_point(casa) and not bloqueadas.has(casa)

	# Grade livre: vai direto.
	var reto: Array[Vector2i] = achar.call(Vector2i(0, 0), Vector2i(3, 0), livre)
	_conferir(reto == [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)], "em grade livre anda em linha reta" + nome)
	var diagonal: Array[Vector2i] = achar.call(Vector2i(0, 0), Vector2i(3, 3), livre)
	_conferir(diagonal == [Vector2i(0, 0), Vector2i(1, 1), Vector2i(2, 2), Vector2i(3, 3)], "em grade livre vai pela diagonal" + nome)
	var misto: Array[Vector2i] = achar.call(Vector2i(0, 0), Vector2i(4, 2), livre)
	_conferir(misto.size() == 5 and _caminho_e_valido(misto, Vector2i(0, 0), Vector2i(4, 2), bloqueadas), "diagonal e reta juntas: 4 passos, o menor caminho" + nome)
	var volta: Array[Vector2i] = achar.call(Vector2i(5, 5), Vector2i(0, 0), livre)
	_conferir(volta.size() == 6 and volta.front() == Vector2i(5, 5) and volta.back() == Vector2i(0, 0), "o caminho de volta tem o mesmo tamanho" + nome)
	_conferir(achar.call(Vector2i(2, 2), Vector2i(2, 2), livre) == [Vector2i(2, 2)], "de == ate devolve uma casa só" + nome)
	_conferir(achar.call(Vector2i(2, 2), Vector2i(2, 2), func(_c: Vector2i) -> bool: return false) == [Vector2i(2, 2)], "de == ate vale até com tudo bloqueado" + nome)

	# Desvia de casas bloqueadas: um muro com uma brecha embaixo.
	for linha in 5:
		bloqueadas[Vector2i(2, linha)] = true
	var desvio: Array[Vector2i] = achar.call(Vector2i(0, 2), Vector2i(4, 2), livre)
	_conferir(_caminho_e_valido(desvio, Vector2i(0, 2), Vector2i(4, 2), bloqueadas), "desvia do muro sem pisar em casa bloqueada" + nome)
	_conferir(desvio.has(Vector2i(2, 5)), "e passa pela brecha" + nome)
	_conferir(desvio.size() > 5, "o desvio é mais longo que o caminho reto" + nome)

	# Não corta quina.
	bloqueadas.clear()
	bloqueadas[Vector2i(1, 0)] = true
	bloqueadas[Vector2i(0, 1)] = true
	_conferir(achar.call(Vector2i(0, 0), Vector2i(1, 1), livre).is_empty(), "diagonal entre duas casas bloqueadas não passa" + nome)
	bloqueadas.clear()
	bloqueadas[Vector2i(1, 0)] = true
	var quina: Array[Vector2i] = achar.call(Vector2i(0, 0), Vector2i(1, 1), livre)
	_conferir(quina == [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)], "com uma casa do lado bloqueada, a diagonal também não corta a quina" + nome)

	# As pontas valem mesmo bloqueadas.
	bloqueadas.clear()
	bloqueadas[Vector2i(0, 0)] = true
	bloqueadas[Vector2i(3, 0)] = true
	var pontas: Array[Vector2i] = achar.call(Vector2i(0, 0), Vector2i(3, 0), livre)
	_conferir(pontas.size() == 4 and pontas.front() == Vector2i(0, 0) and pontas.back() == Vector2i(3, 0), "início e fim valem mesmo bloqueados" + nome)
	_conferir(_caminho_e_valido(pontas, Vector2i(0, 0), Vector2i(3, 0), bloqueadas), "e o meio não pisa em bloqueada" + nome)

	# Destino cercado: não há caminho (a área limita a busca).
	bloqueadas.clear()
	for passo in Caminho.VIZINHAS:
		bloqueadas[Vector2i(3, 3) + passo] = true
	_conferir(achar.call(Vector2i(0, 0), Vector2i(3, 3), livre).is_empty(), "destino cercado devolve vazio" + nome)
	bloqueadas.erase(Vector2i(3, 4))
	var fresta: Array[Vector2i] = achar.call(Vector2i(0, 0), Vector2i(3, 3), livre)
	_conferir(not fresta.is_empty() and _caminho_e_valido(fresta, Vector2i(0, 0), Vector2i(3, 3), bloqueadas), "com uma fresta, o caminho aparece" + nome)
	_conferir(fresta[fresta.size() - 2] == Vector2i(3, 4), "e entra pela fresta" + nome)
	bloqueadas.clear()
	_conferir(achar.call(Vector2i(0, 0), Vector2i(20, 20), livre).is_empty(), "destino fora da área livre devolve vazio" + nome)


func _testar_caminho() -> void:
	_testar_busca_de_caminho(Caminho.achar, "")
	var na_regiao := func(de: Vector2i, ate: Vector2i, livre: Callable) -> Array[Vector2i]:
		return Caminho.achar_na_regiao(de, ate, Rect2i(-2, -2, 12, 12), livre)
	_testar_busca_de_caminho(na_regiao, " (AStarGrid2D)")

	# Encurtar: tira os pontos que não fazem falta.
	var tamanho := 2.0
	var nada_bloqueado := func(_c: Vector2i) -> bool: return false
	var colineares: Array[Vector3] = []
	for coluna in 4:
		colineares.append(_centro(Vector2i(coluna, 0), tamanho))
	var curto := Caminho.encurtar(colineares, tamanho, nada_bloqueado)
	_conferir(curto.size() == 2 and curto[0] == colineares[0] and curto[1] == colineares[3], "pontos colineares viram um trecho só")
	var na_diagonal: Array[Vector3] = []
	for i in 4:
		na_diagonal.append(_centro(Vector2i(i, i), tamanho))
	_conferir(Caminho.encurtar(na_diagonal, tamanho, nada_bloqueado).size() == 2, "pontos na diagonal também")
	var em_l: Array[Vector3] = []
	for casa: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(2, 1), Vector2i(2, 2)]:
		em_l.append(_centro(casa, tamanho))
	_conferir(Caminho.encurtar(em_l, tamanho, nada_bloqueado).size() == 2, "sem bloqueio, o L vira uma reta")
	var com_pilar := func(casa: Vector2i) -> bool: return casa == Vector2i(1, 1)
	var dobrado := Caminho.encurtar(em_l, tamanho, com_pilar)
	_conferir(dobrado.size() >= 3 and dobrado.size() < em_l.size(), "com um pilar no meio, encurta mas mantém a dobra")
	_conferir(dobrado[0] == em_l[0] and dobrado[dobrado.size() - 1] == em_l[4], "as pontas continuam as mesmas")
	var todas_livres := true
	for i in dobrado.size() - 1:
		todas_livres = todas_livres and Caminho.reta_livre(dobrado[i], dobrado[i + 1], tamanho, com_pilar)
	_conferir(todas_livres, "cada trecho que sobra é livre")
	var dois_pontos: Array[Vector3] = [_centro(Vector2i(0, 0), tamanho), _centro(Vector2i(3, 0), tamanho)]
	_conferir(Caminho.encurtar(dois_pontos, tamanho, com_pilar) == dois_pontos, "caminho de dois pontos fica como está")
	var vazio: Array[Vector3] = []
	_conferir(Caminho.encurtar(vazio, tamanho, com_pilar).is_empty(), "caminho vazio fica vazio")

	# Reta livre.
	var bloco := func(casa: Vector2i) -> bool: return casa == Vector2i(1, 1)
	_conferir(Caminho.reta_livre(_centro(Vector2i(0, 4), tamanho), _centro(Vector2i(5, 4), tamanho), tamanho, bloco), "reta longe do bloqueio é livre")
	_conferir(not Caminho.reta_livre(_centro(Vector2i(0, 1), tamanho), _centro(Vector2i(3, 1), tamanho), tamanho, bloco), "reta que atravessa casa bloqueada não é livre")
	_conferir(not Caminho.reta_livre(_centro(Vector2i(0, 0), tamanho), _centro(Vector2i(2, 2), tamanho), tamanho, bloco), "diagonal por cima do bloqueio não é livre")
	_conferir(Caminho.reta_livre(Vector3(0.0, 0.0, 1.9), Vector3(6.0, 0.0, 1.9), tamanho, bloco, 0.0), "rente à casa bloqueada passa sem folga")
	_conferir(not Caminho.reta_livre(Vector3(0.0, 0.0, 1.9), Vector3(6.0, 0.0, 1.9), tamanho, bloco, 0.3), "rente à casa bloqueada não passa com folga")
	_conferir(Caminho.reta_livre(_centro(Vector2i(4, 4), tamanho), _centro(Vector2i(4, 4), tamanho), tamanho, bloco), "reta de um ponto só em casa livre é livre")

	# Rota curta: sempre a mais próxima da última.
	var casas: Array[Vector2i] = [Vector2i(5, 5), Vector2i(1, 0), Vector2i(0, 3), Vector2i(2, 0)]
	var rota := Caminho.rota_curta(Vector2i(0, 0), casas)
	_conferir(rota == [Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 3), Vector2i(5, 5)], "visita a mais próxima primeiro e segue pela mais próxima da última")
	_conferir(rota.size() == casas.size(), "a rota devolve todas as casas")
	_conferir(casas.size() == 4 and casas[0] == Vector2i(5, 5), "a lista de entrada não é alterada")
	var empate_a: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 0)]
	var empate_b: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1)]
	_conferir(Caminho.rota_curta(Vector2i(0, 0), empate_a) == [Vector2i(1, 0), Vector2i(0, 1)], "no empate, a ordem de leitura desempata (linha antes de coluna)")
	_conferir(Caminho.rota_curta(Vector2i(0, 0), empate_a) == Caminho.rota_curta(Vector2i(0, 0), empate_b), "o empate não depende da ordem da lista")
	var empate_c: Array[Vector2i] = [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, -2), Vector2i(0, 2)]
	_conferir(Caminho.rota_curta(Vector2i(0, 0), empate_c)[0] == Vector2i(0, -2), "no empate entre quatro, vence a de cima")
	var nenhuma: Array[Vector2i] = []
	_conferir(Caminho.rota_curta(Vector2i(0, 0), nenhuma).is_empty(), "sem casas, a rota é vazia")
	var uma: Array[Vector2i] = [Vector2i(4, 4)]
	_conferir(Caminho.rota_curta(Vector2i(0, 0), uma) == [Vector2i(4, 4)], "com uma casa, a rota é ela")


# --- Dados reais ---

## Verdadeiro se os retângulos dividem um pedaço de lado (não só um canto).
func _encostam(a: Rect2i, b: Rect2i) -> bool:
	var toca_em_x := a.end.x == b.position.x or b.end.x == a.position.x
	var toca_em_y := a.end.y == b.position.y or b.end.y == a.position.y
	var cruza_em_x := a.position.x < b.end.x and b.position.x < a.end.x
	var cruza_em_y := a.position.y < b.end.y and b.position.y < a.end.y
	return (toca_em_x and cruza_em_y) or (toca_em_y and cruza_em_x)


func _testar_dados_reais() -> void:
	var jogo: Variant = JSON.parse_string(FileAccess.get_file_as_string(CAMINHO_JOGO))
	var culturas: Variant = JSON.parse_string(FileAccess.get_file_as_string(CAMINHO_CULTURAS))
	_conferir(typeof(jogo) == TYPE_DICTIONARY and typeof(culturas) == TYPE_DICTIONARY, "jogo.json e culturas.json são objetos")
	if typeof(jogo) != TYPE_DICTIONARY or typeof(culturas) != TYPE_DICTIONARY:
		return
	var config: Dictionary = jogo
	var todas: Dictionary = culturas
	var economia: Dictionary = config.get("economia", {})

	# Culturas: XP e nível mínimo.
	for id: String in todas:
		var cultura: Dictionary = todas[id]
		_conferir(int(cultura.get("xp", 0)) > 0, "%s rende XP" % id)
		_conferir(int(cultura.get("nivel_minimo", 0)) >= 1, "%s tem nível mínimo de 1 para cima" % id)
	var alguma_liberada := false
	for id: String in todas:
		if int((todas[id] as Dictionary).get("nivel_minimo", 0)) == 1 \
				and int((todas[id] as Dictionary).get("preco_semente", 0)) <= int(economia.get("moedas_iniciais", 0)):
			alguma_liberada = true
	_conferir(alguma_liberada, "as moedas iniciais pagam o plantio de uma cultura do nível 1")

	# Depósito: cabe a colheita de 4 tiles da cultura inicial.
	var deposito: Dictionary = economia.get("deposito", {})
	var niveis_do_deposito: Array = deposito.get("niveis", [])
	_conferir(niveis_do_deposito.size() >= 2, "o depósito tem pelo menos dois níveis")
	var capacidade := int((niveis_do_deposito[0] as Dictionary).get("capacidade", 0)) if not niveis_do_deposito.is_empty() else 0
	_conferir(capacidade > 0, "o depósito tem capacidade no nível 1")
	_conferir(not niveis_do_deposito.is_empty() and int((niveis_do_deposito[0] as Dictionary).get("moedas", 0)) == 0, "o nível 1 do depósito não custa nada")
	for i in range(1, niveis_do_deposito.size()):
		var antes: Dictionary = niveis_do_deposito[i - 1]
		var depois: Dictionary = niveis_do_deposito[i]
		_conferir(int(depois.get("capacidade", 0)) > int(antes.get("capacidade", 0)), "o nível %d do depósito guarda mais que o anterior" % (i + 1))
		_conferir(int(depois.get("moedas", 0)) > int(antes.get("moedas", 0)), "o nível %d do depósito custa mais que o anterior" % (i + 1))
	var com_deposito := Farm.new(config, todas)
	_conferir(com_deposito.deposito_ocupa_casas(), "o depósito ocupa casas")
	var lugar := com_deposito.retangulo_do_deposito()
	var cabe := true
	for x in range(lugar.position.x, lugar.end.x):
		for y in range(lugar.position.y, lugar.end.y):
			cabe = cabe and com_deposito.unidade_na_area(Vector2i(x, y))
	_conferir(cabe, "o depósito começa dentro da área inicial")
	_conferir(com_deposito.limites_da_area().get_area() * 16 - lugar.get_area() >= 16 * 16, "sobra espaço para plantar com o depósito no lugar")
	for id: String in todas:
		if int((todas[id] as Dictionary).get("nivel_minimo", 0)) == 1:
			var por_tile := int((todas[id] as Dictionary).get("colheita_por_tile", 0))
			_conferir(capacidade >= 4 * por_tile, "o depósito comporta a colheita de 4 tiles de %s" % id)

	var expansao: Dictionary = config.get("expansao", {})

	# Níveis: a curva sobe e o máximo passa de 1.
	var real := Farm.new(config, todas)
	_conferir(real.nivel_maximo() >= 2, "há mais de um nível")
	_conferir(real.xp_para_subir(2) > real.xp_para_subir(1) and real.xp_para_subir(1) > 0, "cada nível pede mais XP que o anterior")

	# Terrenos: ids únicos, tamanho, e todos encostam em outro.
	var terrenos: Array = expansao.get("terrenos", [])
	_conferir(terrenos.size() >= 2, "há terrenos para expandir")
	var retangulos := {"inicial": Rect2i(0, 0, int(config["area_jogavel"]["colunas"]), int(config["area_jogavel"]["linhas"]))}
	for definicao: Dictionary in terrenos:
		var id := String(definicao.get("id", ""))
		_conferir(id != "" and id != Farm.ID_DO_TERRENO_INICIAL and not retangulos.has(id), "o terreno %s tem id único" % id)
		_conferir(int(definicao.get("colunas", 0)) > 0 and int(definicao.get("linhas", 0)) > 0, "o terreno %s tem tamanho" % id)
		_conferir(String(definicao.get("nome", "")) != "", "o terreno %s tem nome" % id)
		var origem: Array = definicao.get("origem", [0, 0])
		retangulos[id] = Rect2i(int(origem[0]), int(origem[1]), int(definicao.get("colunas", 0)), int(definicao.get("linhas", 0)))
	for id: String in retangulos:
		if id == Farm.ID_DO_TERRENO_INICIAL:
			continue
		var encosta := false
		for outro: String in retangulos:
			if outro == id:
				continue
			if id < outro:
				_conferir(not (retangulos[id] as Rect2i).intersects(retangulos[outro] as Rect2i), "os terrenos %s e %s não se sobrepõem" % [id, outro])
			if _encostam(retangulos[id], retangulos[outro]):
				encosta = true
		_conferir(encosta, "o terreno %s encosta no inicial ou em outro terreno" % id)

	# Dá para comprar todos, na ordem em que as regras deixam, e a curva cresce.
	var simulada := Farm.new(config, todas)
	_com_estado(simulada, {"nivel": simulada.nivel_maximo(), "moedas": 1000000000})
	var custos: Array[Dictionary] = []
	var agora := 0.0
	var andou := true
	while andou:
		andou = false
		for id in simulada.terrenos_a_venda():
			agora += 100000.0
			var custo_antes := simulada.custo_do_terreno(id)
			if simulada.comprar_terreno(id, agora)["ok"]:
				custos.append(custo_antes)
				andou = true
	_conferir(simulada.terrenos_a_venda().is_empty(), "todos os terrenos da configuração podem ser comprados")
	_conferir(custos.size() == terrenos.size(), "foram compradas todas as expansões")
	if custos.size() >= 2:
		var primeiro: Dictionary = custos[0]
		var ultimo: Dictionary = custos[custos.size() - 1]
		_conferir(float(ultimo["moedas"]) / float(ultimo["casas"]) > float(primeiro["moedas"]) / float(primeiro["casas"]), "a última expansão custa mais por casa que a primeira")
		_conferir(int(ultimo["nivel"]) > int(primeiro["nivel"]), "a última expansão pede mais nível")
	_conferir(simulada.limites_da_area() == simulada.limites_do_mapa(), "comprando tudo, a área é o mapa inteiro")


func _testar_contorno_da_cerca() -> void:
	# Um terreno de 2 x 3 casas: o contorno tem 2 + 2 + 3 + 3 lados de casa.
	var um: Array[Rect2i] = [Rect2i(0, 0, 2, 3)]
	_conferir(Cerca.contorno(um).size() == 10, "o contorno de um terreno 2 x 3 tem 10 lados de casa")
	# Dois terrenos encostados: a divisa entre eles não tem cerca.
	var dois: Array[Rect2i] = [Rect2i(0, 0, 2, 3), Rect2i(2, 0, 1, 3)]
	var lados := Cerca.contorno(dois)
	_conferir(lados.size() == 12, "dois terrenos encostados viram um contorno só (3 x 3)")
	_conferir(not lados.has([Vector2i(2, 0), Vector2i(2, 1)]), "não tem cerca na divisa entre os dois terrenos")
	_conferir(lados.has([Vector2i(3, 0), Vector2i(3, 1)]), "a cerca passa para a borda de fora do terreno novo")
	# Terrenos em L: o canto de dentro também é cercado.
	var em_l: Array[Rect2i] = [Rect2i(0, 0, 2, 2), Rect2i(2, 0, 2, 1)]
	_conferir(Cerca.contorno(em_l).size() == 12, "o contorno em L tem 12 lados de casa")
	_conferir(Cerca.contorno(em_l).has([Vector2i(2, 1), Vector2i(3, 1)]), "o L tem cerca embaixo do braço")
	# Terrenos sobrepostos não contam a mesma casa duas vezes.
	var repetidos: Array[Rect2i] = [Rect2i(0, 0, 2, 2), Rect2i(0, 0, 2, 2)]
	_conferir(Cerca.contorno(repetidos).size() == 8, "terreno repetido não duplica a cerca")
	# Coordenadas negativas (terrenos a oeste e ao norte).
	var negativos: Array[Rect2i] = [Rect2i(-3, 0, 3, 2)]
	_conferir(Cerca.contorno(negativos).size() == 10, "o contorno funciona com casas negativas")


func _economia_com_deposito() -> Dictionary:
	return {
		"moedas_iniciais": 200,
		"deposito": {
			"tamanho": [8, 8],
			"canto_inicial": [16, 0],
			"niveis": [
				{"capacidade": 9, "moedas": 0},
				{"capacidade": 20, "moedas": 50},
				{"capacidade": 40, "moedas": 120},
			],
		},
	}


func _testar_construcao_do_deposito() -> void:
	# Sem "tamanho", o depósito não ocupa lugar (configuração antiga).
	var antiga := _nova()
	_conferir(not antiga.deposito_ocupa_casas(), "sem tamanho, o depósito não ocupa casas")
	_conferir(not antiga.casa_e_do_deposito(Vector2i(0, 0)), "sem tamanho, nenhuma casa é do depósito")
	_conferir(antiga.pode_melhorar_deposito()["motivo"] == Farm.RECUSA_DEPOSITO_NO_MAXIMO, "sem níveis, não há o que melhorar")

	var fazenda := _nova(_economia_com_deposito())
	_conferir(fazenda.retangulo_do_deposito() == Rect2i(16, 0, 8, 8), "o depósito começa no canto inicial")
	_conferir(fazenda.casa_e_do_deposito(Vector2i(20, 4)), "a casa (5, 1) é do depósito")
	_conferir(not fazenda.casa_e_do_deposito(Vector2i(12, 4)), "a casa (3, 1) não é do depósito")

	# Tile não entra na casa do depósito.
	_conferir(fazenda.pode_colocar_terra(Vector2i(16, 0), 0.0)["motivo"] == Farm.RECUSA_CASA_OCUPADA, "não dá para colocar terra em cima do depósito")
	fazenda.colocar_terra(Vector2i(0, 0), 0.0)
	_conferir(fazenda.pode_mover_tile(Vector2i(0, 0), Vector2i(20, 0))["motivo"] == Farm.RECUSA_CASA_OCUPADA, "não dá para mover um tile para cima do depósito")

	# Mover a construção.
	_conferir(fazenda.pode_mover_deposito(Vector2i(20, 20))["motivo"] == Farm.RECUSA_FORA_DA_AREA, "o depósito não pode sair da área")
	_conferir(fazenda.pode_mover_deposito(Vector2i(0, 0))["motivo"] == Farm.RECUSA_CASA_OCUPADA, "o depósito não pode ficar em cima de um tile")
	_conferir(fazenda.pode_mover_deposito(Vector2i(16, 4))["ok"], "o depósito pode ir para um lugar que cruza o lugar atual")
	_conferir(fazenda.mover_deposito(Vector2i(8, 12))["ok"], "mover o depósito para casas livres funciona")
	_conferir(fazenda.retangulo_do_deposito() == Rect2i(8, 12, 8, 8), "o depósito mudou de lugar")
	_conferir(fazenda.pode_colocar_terra(Vector2i(16, 0), 0.0)["ok"], "o lugar antigo do depósito ficou livre")
	_conferir(fazenda.mover_deposito(Vector2i(0, 0))["ok"] == false and fazenda.retangulo_do_deposito().position == Vector2i(8, 12), "movimento recusado não muda o lugar")

	# Melhorar: gasta moedas, aumenta a capacidade, é idempotente.
	_conferir(fazenda.capacidade_do_deposito() == 9, "nível 1 guarda 9")
	var proxima := fazenda.proxima_melhoria_do_deposito()
	_conferir(int(proxima["nivel"]) == 2 and int(proxima["moedas"]) == 50 and int(proxima["capacidade"]) == 20, "a próxima melhoria é o nível 2")
	var antes := fazenda.moedas
	_conferir(fazenda.melhorar_deposito(10.0, "m1")["ok"], "melhorar com moedas funciona")
	_conferir(fazenda.nivel_do_deposito == 2 and fazenda.capacidade_do_deposito() == 20, "o depósito subiu para o nível 2")
	_conferir(fazenda.moedas == antes - 50, "a melhoria custou 50 moedas")
	var repetida := fazenda.melhorar_deposito(11.0, "m1")
	_conferir(repetida.get("repetida", false) and fazenda.nivel_do_deposito == 2 and fazenda.moedas == antes - 50, "melhoria repetida não aplica de novo")
	_conferir(String((fazenda.historico[-1] as Dictionary)["tipo"]) == Farm.TIPO_MELHORIA, "a melhoria entra no histórico")
	_conferir(fazenda.melhorar_deposito(12.0, "m2")["ok"], "segunda melhoria funciona")
	_conferir(fazenda.nivel_do_deposito == 3 and fazenda.capacidade_do_deposito() == 40, "o depósito chegou ao nível 3")
	_conferir(fazenda.pode_melhorar_deposito()["motivo"] == Farm.RECUSA_DEPOSITO_NO_MAXIMO, "no nível máximo não há mais melhoria")
	_conferir(fazenda.proxima_melhoria_do_deposito().is_empty(), "no nível máximo a próxima melhoria é vazia")

	var pobre := _nova(_economia_com_deposito().merged({"moedas_iniciais": 10}, true))
	var recusa := pobre.melhorar_deposito(0.0, "x")
	_conferir(recusa["motivo"] == Farm.RECUSA_SEM_MOEDAS and int(recusa["falta"]) == 40, "sem moedas, a melhoria é recusada e diz quanto falta")
	_conferir(pobre.nivel_do_deposito == 1 and pobre.moedas == 10, "melhoria recusada não muda nada")

	# Salvar e carregar mantém nível e lugar.
	var copia := _nova(_economia_com_deposito())
	copia.carregar(_via_json(fazenda.para_dicionario()))
	_conferir(copia.nivel_do_deposito == 3 and copia.retangulo_do_deposito() == Rect2i(8, 12, 8, 8), "o save guarda o nível e o lugar do depósito")
	_conferir(_via_json(copia.para_dicionario()) == _via_json(fazenda.para_dicionario()), "o estado com depósito vai e volta igual")

	# Save antigo, sem depósito e com tile no canto inicial: a construção procura lugar livre.
	var velha := _nova(_economia_com_deposito())
	var dados := velha.para_dicionario()
	dados.erase("deposito")
	dados["casas"] = [{"x": 16, "y": 0, "cultura": "", "plantado_em": 0.0}, {"x": 0, "y": 0, "cultura": "", "plantado_em": 0.0}]
	velha.carregar(_via_json(dados))
	_conferir(velha.casas_com_terra().size() == 2, "o save antigo mantém os tiles")
	var achado := velha.retangulo_do_deposito()
	var livre := true
	for x in range(achado.position.x, achado.end.x):
		for y in range(achado.position.y, achado.end.y):
			livre = livre and velha.unidade_na_area(Vector2i(x, y)) and velha.estado_da_casa(Vector2i(x, y)) == Farm.Estado.LIVRE
	_conferir(livre, "no save antigo o depósito vai para casas livres")
	_conferir(velha.nivel_do_deposito == 1, "no save antigo o depósito começa no nível 1")


func _testar_textos() -> void:
	var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/textos.json"))
	_conferir(typeof(dados) == TYPE_DICTIONARY and not (dados as Dictionary).is_empty(), "textos.json abre")
	_conferir(Textos.tem("recusas.fora_da_area"), "Textos.tem acha chave existente")
	_conferir(not Textos.tem("nao.existe"), "Textos.tem recusa chave inexistente")
	_conferir(Textos.t("recusas.fora_da_area") == "Fora da área jogável.", "Textos.t devolve o texto")
	_conferir(Textos.t("formas.moeda_varias", 3) == "3 moedas", "Textos.t aplica um valor")
	_conferir(Textos.t("avisos.vendeu", [2, "1 moeda"]) == "Vendeu 2 por 1 moeda.", "Textos.t aplica vários valores")
	_conferir(Textos.t("nao.existe") == "nao.existe", "chave inexistente devolve a própria chave")


# --- Fase 2: casas avulsas, construções, ferramentas, missões e conquistas ---

func _construcoes_de_teste() -> Dictionary:
	return {
		"objetos": {
			"banca": {"tipo": "construcao", "tamanho": [8, 4], "moedas": 50, "nivel_minimo": 2, "limite": 1, "efeito": {"bonus_de_venda_pct": 10}},
			"poco": {"tipo": "construcao", "tamanho": [4, 4], "moedas": 30, "nivel_minimo": 1, "limite": 1, "efeito": {"adianto_do_plantio_pct": 50}},
			"galinheiro": {"tipo": "construcao", "tamanho": [8, 8], "moedas": 40, "nivel_minimo": 1, "limite": 2, "producao": {"intervalo_s": 100, "maximo": 3, "moedas": 6, "xp": 2}},
			"pedra": {"tipo": "decoracao", "tamanho": [4, 4], "moedas": 5},
			"cavalo": {"tipo": "animal", "tamanho": [2, 3], "moedas": 10, "nivel_minimo": 1, "limite": 6, "producao": {"intervalo_s": 100, "maximo": 1, "moedas": 7, "xp": 1}},
			"garanhao": {"tipo": "animal", "tamanho": [2, 3], "moedas": 0, "gemas": 5, "nivel_minimo": 1, "limite": 1, "producao": {"intervalo_s": 100, "maximo": 1, "moedas": 9, "xp": 1, "filhote": {"tipo": "potro", "a_cada": 3}}},
			"potro": {"tipo": "animal", "tamanho": [2, 3], "moedas": 0, "nivel_minimo": 1, "limite": 6, "so_nasce": true, "cresce": {"em_s": 500, "xp": 4, "vira": ["cavalo", "garanhao"]}},
		},
		"ferramentas": {
			"enxada": {"moedas": 20, "nivel_minimo": 1, "efeito": {"acao": "preparar", "duracao_pct": 50}},
			"botas": {"moedas": 30, "nivel_minimo": 3, "efeito": {"velocidade_pct": 130}},
		},
	}


func _missoes_de_teste() -> Dictionary:
	return {
		"deslocamento_do_dia_h": -3,
		"periodos": {
			"diaria": {"quantidade": 2, "modelos": [
				{"id": "colher", "estatistica": "colheitas", "alvo": [2, 1], "moedas": [10, 5], "xp": [4, 1]},
				{"id": "plantar", "estatistica": "plantios", "alvo": [3, 0], "moedas": [8, 0], "xp": [2, 0]},
				{"id": "vender", "estatistica": "unidades_vendidas", "alvo": [9, 0], "moedas": [6, 0], "xp": [1, 0]},
				{"id": "raro", "estatistica": "colhidas_raro", "alvo": [1, 0], "moedas": [50, 0], "xp": [5, 0], "nivel_minimo": 3},
			]},
			"semanal": {"quantidade": 1, "modelos": [
				{"id": "diarias", "estatistica": "missoes_diarias_resgatadas", "alvo": [1, 0], "moedas": [100, 0], "xp": [0, 0]},
			]},
			"mensal": {"quantidade": 1, "modelos": [
				{"id": "colher", "estatistica": "colheitas", "alvo": [50, 0], "moedas": [500, 0], "xp": [0, 0]},
			]},
		},
		"conquistas": [
			{"id": "colhedor", "nome": "Colhedor", "estatistica": "colheitas", "marcos": [
				{"alvo": 1, "moedas": 5, "xp": 1}, {"alvo": 3, "moedas": 15, "xp": 2},
			]},
			{"id": "dono", "nome": "Dono de terras", "estatistica": "@casas", "marcos": [{"alvo": 37, "moedas": 9, "xp": 0}]},
		],
	}


func _nova_da_fase_2(economia: Dictionary = {}) -> Farm:
	var config := _config_de_teste(economia)
	config["construcoes"] = _construcoes_de_teste()
	config["missoes"] = _missoes_de_teste()
	return Farm.new(config, _culturas_de_teste())


func _testar_casas_avulsas() -> void:
	var fazenda := _nova_da_fase_2({"moedas_iniciais": 1000})
	_conferir(fazenda.casas_da_area() == 36 and fazenda.casas_compradas() == 0, "começa com 36 casas e nenhuma comprada")
	_conferir(fazenda.pode_comprar_casa(Vector2i(2, 2))["motivo"] == Farm.RECUSA_TERRENO_JA_COMPRADO, "casa que já é do jogador não está à venda")
	_conferir(fazenda.pode_comprar_casa(Vector2i(8, 0))["motivo"] == Farm.RECUSA_TERRENO_DISTANTE, "casa que não encosta na área é recusada")
	_conferir(fazenda.pode_comprar_casa(Vector2i(6, 6))["motivo"] == Farm.RECUSA_TERRENO_DISTANTE, "encostar só no canto não basta")
	_conferir(fazenda.pode_comprar_casa(Vector2i(40, 0))["motivo"] == Farm.RECUSA_FORA_DO_MAPA, "casa fora do último estágio é fora do mapa")
	var baixo := fazenda.pode_comprar_casa(Vector2i(6, 0))
	_conferir(baixo["motivo"] == Farm.RECUSA_NIVEL_BAIXO and int(baixo["nivel"]) == 2, "a casa pede o nível do estágio dela")
	_com_estado(fazenda, {"nivel": 2, "moedas": 1})
	var pobre := fazenda.pode_comprar_casa(Vector2i(6, 0))
	_conferir(pobre["motivo"] == Farm.RECUSA_SEM_MOEDAS and int(pobre["falta"]) == 1, "sem moedas, diz quanto falta")
	_com_estado(fazenda, {"moedas": 1000})
	var compra := fazenda.comprar_casa(Vector2i(6, 0), 5.0, "c1")
	_conferir(compra["ok"] and int(compra["moedas"]) == 2 and fazenda.moedas == 998, "compra a casa pelo preço da curva")
	_conferir(fazenda.dentro_da_area(Vector2i(6, 0)) and fazenda.casas_da_area() == 37, "a casa entra na área")
	_conferir(fazenda.terrenos_do_jogador().has("casa:6:0"), "a casa avulsa fica na lista de terrenos")
	_conferir(fazenda.comprar_casa(Vector2i(6, 0), 5.0, "c1")["ok"] and fazenda.moedas == 998, "repetir a mesma operação não cobra de novo")
	_conferir(fazenda.comprar_casa(Vector2i(6, 0), 6.0, "c2")["motivo"] == Farm.RECUSA_TERRENO_JA_COMPRADO, "nem dá para comprar a mesma casa outra vez")
	_conferir(fazenda.comprar_casa(Vector2i(7, 0), 6.0)["ok"], "a casa vizinha da comprada passa a estar à venda")
	_conferir(fazenda.colocar_terra(Vector2i(7, 0), 6.0)["ok"], "e aceita tile")
	_conferir(int(fazenda.estatisticas.get("casas_compradas", 0)) == 2, "a estatística conta as casas")
	# O bloco só cobra as casas que faltam e absorve as avulsas.
	var custo := fazenda.custo_do_terreno("leste")
	_conferir(int(custo["casas"]) == 16 and int(custo["moedas"]) == _preco_do_bloco(2, 16), "o bloco desconta as casas que o jogador já tem")
	var antes := fazenda.moedas
	_conferir(fazenda.comprar_terreno("leste", 7.0)["ok"] and fazenda.moedas == antes - _preco_do_bloco(2, 16), "compra o resto do bloco")
	var esperado: Array[String] = ["inicial", "leste"]
	_conferir(fazenda.terrenos_do_jogador() == esperado, "as casas avulsas do bloco saem da lista")
	_conferir(fazenda.casas_da_area() == 54 and fazenda.estado_da_casa(Vector2i(7, 0)) == Farm.Estado.TERRA, "a área é a do bloco e o tile continua lá")
	# Casa avulsa em coordenada negativa sobrevive ao save.
	_conferir(fazenda.comprar_casa(Vector2i(-1, 3), 8.0)["ok"], "compra casa em coordenada negativa")
	var outra := _nova_da_fase_2()
	outra.carregar(_via_json(fazenda.para_dicionario()))
	_conferir(outra.dentro_da_area(Vector2i(-1, 3)) and outra.casas_da_area() == 55, "o save guarda a casa avulsa")
	_conferir(Farm.casa_do_id("casa:-1:3") == Vector2i(-1, 3) and Farm.casa_do_id("leste") == Farm.SEM_CASA, "o id da casa vai e volta")
	# Comprar todas as casas de um bloco uma a uma deixa o bloco sem nada à venda.
	var cheia := _nova_da_fase_2({"moedas_iniciais": 100000})
	_com_estado(cheia, {"nivel": 4})
	for x in range(6, 9):
		for y in range(0, 6):
			cheia.comprar_casa(Vector2i(x, y))
	_conferir(cheia.pode_comprar_terreno("leste")["motivo"] == Farm.RECUSA_TERRENO_JA_COMPRADO, "bloco com todas as casas compradas não está mais à venda")
	_conferir(not cheia.terrenos_a_venda().has("leste"), "e sai da lista de venda")


func _cerca_de_teste(modelo: String = "branca") -> Dictionary:
	return {"nome": "Cerca " + modelo, "tipo": "cerca", "cerca": {"modelo": modelo, "conexao": modelo, "comprimento": 4, "postes_a_cada": 1, "colisao": true}, "moedas": 10, "xp": 5, "nivel_minimo": 1, "limite": 100}


func _testar_cercas() -> void:
	# Regras puras.
	var arestas := Cercas.arestas(Vector3i(2, 3, 0), 4)
	_conferir(arestas.size() == 4 and arestas[0] == Vector3i(2, 3, 0) and arestas[3] == Vector3i(5, 3, 0), "uma peça de 2 m ocupa 4 arestas")
	_conferir(Cercas.nos(Vector3i(2, 3, 1), 4) == [Vector2i(2, 3), Vector2i(2, 4), Vector2i(2, 5), Vector2i(2, 6), Vector2i(2, 7)], "a peça vertical tem 5 nós")
	_conferir(Cercas.unidades_da_aresta(Vector3i(2, 3, 0)) == [Vector2i(2, 2), Vector2i(2, 3)], "a aresta horizontal separa a unidade de cima e a de baixo")
	_conferir(Cercas.aresta_entre(Vector2i(4, 4), Vector2i(5, 4)) == Vector3i(5, 4, 1), "andar para leste cruza a aresta vertical")
	_conferir(Cercas.aresta_entre(Vector2i(4, 5), Vector2i(4, 4)) == Vector3i(4, 5, 0), "andar para o norte cruza a aresta horizontal")
	_conferir(Cercas.corta_retangulo(Rect2i(0, 0, 4, 4), {Vector3i(1, 2, 0): true}), "aresta dentro do canteiro corta")
	_conferir(not Cercas.corta_retangulo(Rect2i(0, 0, 4, 4), {Vector3i(0, 0, 0): true, Vector3i(0, 4, 0): true, Vector3i(0, 0, 1): true, Vector3i(4, 0, 1): true}), "aresta na borda do canteiro não corta")
	# Postes e vãos: duas peças em linha dividem o poste do meio; esquina, T e cruz também.
	var regras := Cercas.regras(_cerca_de_teste())
	var linha := [{"chave": Vector3i(0, 0, 0), "regras": regras}, {"chave": Vector3i(4, 0, 0), "regras": regras}]
	_conferir(Cercas.postes(linha).size() == 9, "duas peças em linha: 9 postes, o do meio é um só")
	_conferir(Cercas.vaos(linha, Cercas.postes(linha)).size() == 8, "travessas de poste a poste: 8 vãos de 0,5 m")
	var esquina := [{"chave": Vector3i(0, 0, 0), "regras": regras}, {"chave": Vector3i(0, 0, 1), "regras": regras}]
	_conferir(Cercas.postes(esquina).size() == 9, "esquina: o poste do canto é um só")
	var cruz := [{"chave": Vector3i(0, 2, 0), "regras": regras}, {"chave": Vector3i(2, 0, 1), "regras": regras}]
	_conferir(Cercas.postes(cruz).size() == 9 and Cercas.postes(cruz).has(Vector2i(2, 2)), "cruz: um poste só no cruzamento")
	var so_pontas := Cercas.regras({"cerca": {"postes_a_cada": 4}})
	var longa := [{"chave": Vector3i(0, 0, 0), "regras": so_pontas}, {"chave": Vector3i(4, 0, 0), "regras": so_pontas}]
	_conferir(Cercas.postes(longa).size() == 3 and Cercas.vaos(longa, Cercas.postes(longa)).size() == 2, "com poste só nas pontas, a travessa vai de ponta a ponta")
	var t := [{"chave": Vector3i(0, 0, 0), "regras": so_pontas}, {"chave": Vector3i(2, 0, 1), "regras": so_pontas}]
	_conferir(Cercas.postes(t).has(Vector2i(2, 0)) and Cercas.vaos(t, Cercas.postes(t)).size() == 3, "T: a ponta que encosta no meio ganha poste e corta a travessa")

	# Na fazenda.
	var config := _config_de_teste({"moedas_iniciais": 5000, "deposito": {"capacidade": 0, "tamanho": [8, 8], "canto_inicial": [16, 16]}})
	config["construcoes"] = _construcoes_de_teste()
	config["construcoes"]["objetos"]["cerca_branca"] = _cerca_de_teste("branca")
	config["construcoes"]["objetos"]["cerca_azul"] = _cerca_de_teste("azul")
	var fazenda := Farm.new(config, _culturas_de_teste())
	var xp_antes := fazenda.xp
	var compra := fazenda.comprar_objeto("cerca_branca", 1.0, "c1")
	_conferir(compra["ok"] and fazenda.xp == xp_antes + 5 and fazenda.moedas == 4990, "comprar a cerca cobra e dá o XP")
	_conferir(fazenda.comprar_objeto("cerca_branca", 1.0, "c1")["ok"] and fazenda.xp == xp_antes + 5, "a mesma compra repetida não dá XP de novo")
	for i in 7:
		fazenda.comprar_objeto("cerca_branca")
	fazenda.comprar_objeto("cerca_azul")
	_conferir(fazenda.pode_colocar_objeto("cerca_branca", Vector2i(0, 0))["motivo"] == Farm.RECUSA_NAO_E_CERCA, "cerca não vai para as casas")
	# Quatro peças fecham um canteiro de 4 x 4 unidades.
	fazenda.colocar_terra(Vector2i(4, 4))
	_conferir(fazenda.colocar_cerca("cerca_branca", Vector2i(4, 4), 0)["ok"], "cerca na borda de cima do canteiro")
	_conferir(fazenda.colocar_cerca("cerca_branca", Vector2i(4, 8), 0)["ok"], "cerca na borda de baixo")
	_conferir(fazenda.colocar_cerca("cerca_branca", Vector2i(4, 4), 1)["ok"], "cerca na borda da esquerda (mesmo nó, outro eixo)")
	_conferir(fazenda.colocar_cerca("cerca_branca", Vector2i(8, 4), 1)["ok"], "cerca na borda da direita")
	_conferir(fazenda.cercas().size() == 4 and fazenda.quantos_tem("cerca_branca") == 8, "quatro cercas fecham o canteiro")
	_conferir(not fazenda.unidade_ocupada(Vector2i(4, 3)) and not fazenda.unidade_ocupada(Vector2i(3, 4)), "as casas de fora continuam livres")
	_conferir(fazenda.pode_colocar_cerca("cerca_branca", Vector2i(5, 6), 0)["motivo"] == Farm.RECUSA_CASA_OCUPADA, "cerca não corta o canteiro por dentro")
	_conferir(fazenda.pode_colocar_cerca("cerca_branca", Vector2i(6, 4), 0)["motivo"] == Farm.RECUSA_CASA_OCUPADA, "nem passa por cima de outra cerca")
	_conferir(fazenda.pode_colocar_cerca("cerca_branca", Vector2i(8, 4), 0)["ok"], "continuar a linha a partir da ponta pode")
	_conferir(fazenda.pode_colocar_cerca("cerca_azul", Vector2i(8, 0), 1)["motivo"] == Farm.RECUSA_CERCA_DE_OUTRO_MODELO, "outro modelo não encosta no nó da branca")
	_conferir(fazenda.pode_colocar_cerca("cerca_azul", Vector2i(9, 4), 1)["ok"], "outro modelo meio metro ao lado pode")
	_conferir(fazenda.pode_colocar_cerca("cerca_branca", Vector2i(30, 0), 0)["motivo"] == Farm.RECUSA_FORA_DA_AREA, "fora da área não")
	# Canteiro novo não pode ficar com cerca no meio.
	_conferir(fazenda.colocar_terra(Vector2i(2, 2))["motivo"] == Farm.RECUSA_CASA_OCUPADA, "canteiro não nasce cortado por cerca")
	_conferir(fazenda.colocar_terra(Vector2i(12, 4))["ok"], "canteiro encostado na cerca pode")
	# Colisão: atravessar a aresta da cerca não dá; andar ao lado, sim.
	_conferir(fazenda.cerca_entre(Vector2i(5, 3), Vector2i(5, 4)) and not fazenda.cerca_entre(Vector2i(5, 3), Vector2i(6, 3)), "a cerca barra o passo só na aresta dela")
	_conferir(fazenda.arestas_que_barram().size() == 16, "quatro peças, dezesseis arestas que barram")
	# Mover e guardar.
	_conferir(fazenda.mover_cerca(Vector3i(4, 8, 0), Vector2i(4, 9), 0)["ok"] and fazenda.cerca_em(Vector3i(4, 9, 0)) == "cerca_branca", "move a cerca")
	_conferir(fazenda.pode_mover_cerca(Vector3i(4, 9, 0), Vector2i(4, 9), 0)["ok"], "a cerca não conta ela mesma ao mover")
	_conferir(fazenda.mover_cerca(Vector3i(4, 9, 0), Vector2i(4, 9), 1)["ok"], "gira a cerca no mesmo nó")
	var guardadas := fazenda.quantos_guardados("cerca_branca")
	_conferir(fazenda.guardar_cerca(Vector3i(4, 9, 1))["ok"] and fazenda.quantos_guardados("cerca_branca") == guardadas + 1, "guardar volta para os guardados")
	_conferir(fazenda.cerca_na_aresta(Vector3i(4, 9, 1)) == Cercas.SEM_CERCA, "guardar libera as arestas")
	# Save: volta igual.
	var dados := fazenda.para_dicionario()
	var de_novo := Farm.new(config, _culturas_de_teste())
	de_novo.carregar(dados)
	_conferir(de_novo.cercas().size() == fazenda.cercas().size() and Operacoes.resumo(de_novo.para_dicionario()) == Operacoes.resumo(dados), "as cercas voltam do save")
	# Operações.
	var por_op := Farm.new(config, _culturas_de_teste())
	por_op.carregar(dados)
	_conferir(Operacoes.aplicar(por_op, Operacoes.COLOCAR_CERCA, {"objeto": "cerca_branca", "x": 16, "y": 0, "eixo": 0}, 5.0)["ok"], "operação colocar_cerca")
	_conferir(Operacoes.aplicar(por_op, Operacoes.MOVER_CERCA, {"x": 16, "y": 0, "eixo": 0, "para_x": 16, "para_y": 1, "para_eixo": 0}, 5.0)["ok"], "operação mover_cerca")
	_conferir(Operacoes.aplicar(por_op, Operacoes.GUARDAR_CERCA, {"x": 16, "y": 1, "eixo": 0}, 5.0)["ok"], "operação guardar_cerca")
	# Caminho: a cerca fecha a passagem; sem cerca, passa reto.
	var regiao := Rect2i(0, 0, 10, 10)
	var tudo_livre := func(_c: Vector2i) -> bool: return true
	var parede := {}
	for y in range(0, 9):
		parede[Vector3i(5, y, 1)] = true
	var volta := Caminho.achar_na_regiao(Vector2i(3, 4), Vector2i(7, 4), regiao, tudo_livre, parede)
	_conferir(volta.size() > 6 and volta[volta.size() - 1] == Vector2i(7, 4), "o caminho dá a volta na cerca")
	for i in volta.size() - 1:
		_conferir(not Caminho.atravessa(volta[i], volta[i + 1], parede), "o passo %d não atravessa a cerca" % i)
	parede[Vector3i(5, 9, 1)] = true
	_conferir(Caminho.achar_na_regiao(Vector2i(3, 4), Vector2i(7, 4), regiao, tudo_livre, parede).is_empty(), "cerca de ponta a ponta: não há caminho")
	var parcial := Caminho.achar_na_regiao(Vector2i(3, 4), Vector2i(7, 4), regiao, tudo_livre, parede, true)
	_conferir(not parcial.is_empty() and parcial[parcial.size() - 1] == Vector2i(4, 4), "sem caminho, o parcial para na beira da cerca")
	_conferir(Caminho.reta_cruza_cerca(Vector3(1.6, 0, 2.2), Vector3(3.2, 0, 2.2), 0.5, parede) and not Caminho.reta_cruza_cerca(Vector3(1.6, 0, 2.2), Vector3(2.2, 0, 2.2), 0.5, parede), "a reta que cruza a cerca é barrada")
	# Os modelos: as partes existem e o poste de cada forma tem malha.
	for estilo: String in ModeloDeCerca.ESTILOS:
		var forma := ModeloDeCerca.forma_de(estilo)
		_conferir(ModeloDeCerca.malha(forma, "poste").get_surface_count() == 1 and not ModeloDeCerca.pecas_do_vao(forma, 0.5).is_empty(), "a cerca %s tem poste e vão" % estilo)


func _testar_cavalos() -> void:
	var fazenda := _nova_da_fase_2({"moedas_iniciais": 500, "deposito": {"capacidade": 0, "tamanho": [8, 8], "canto_inicial": [16, 16]}})
	_conferir(fazenda.pode_comprar_objeto("potro")["motivo"] == Farm.RECUSA_SO_NASCE, "o potrinho não é vendido")
	_conferir(fazenda.comprar_objeto("cavalo", 1.0)["ok"] and fazenda.colocar_objeto("cavalo", Vector2i(0, 0), 0, 0.0)["ok"], "compra e põe o cavalo")
	_conferir(fazenda.tamanho_do_objeto("cavalo") == Vector2i(2, 3), "o cavalo ocupa 2 x 3")
	_conferir(fazenda.producao_pronta(Vector2i(0, 0), 99.0) == 0 and fazenda.producao_pronta(Vector2i(0, 0), 9999.0) == 1, "escova uma vez por ciclo, sem acumular")
	var antes := fazenda.moedas
	_conferir(fazenda.coletar_producao(Vector2i(0, 0), 150.0)["ok"] and fazenda.moedas == antes + 7, "escovar rende as moedas")
	fazenda.gemas = 3
	var sem := fazenda.pode_comprar_objeto("garanhao")
	_conferir(sem["motivo"] == Farm.RECUSA_SEM_GEMAS and int(sem["falta"]) == 2, "garanhão pago em Gemas: sem Gemas não compra")
	fazenda.gemas = 7
	var moedas_antes := fazenda.moedas
	_conferir(fazenda.comprar_objeto("garanhao", 1.0)["ok"] and fazenda.gemas == 2 and fazenda.moedas == moedas_antes, "compra o garanhão com Gemas, sem tocar nas moedas")
	_conferir(fazenda.pode_comprar_objeto("garanhao")["motivo"] == Farm.RECUSA_LIMITE_ATINGIDO, "só um garanhão")
	fazenda.colocar_objeto("garanhao", Vector2i(4, 0), 0, 0.0)
	var nasceu := 0
	for i in 3:
		var r := fazenda.coletar_producao(Vector2i(4, 0), 100.0 * (i + 1))
		nasceu += int(r.get("filhotes", 0))
		_conferir(r["ok"], "escova o garanhão (%d)" % (i + 1))
	_conferir(nasceu == 1 and fazenda.quantos_guardados("potro") == 1, "na terceira escovada nasce um potrinho, nos guardados")
	_conferir(fazenda.colocar_objeto("potro", Vector2i(8, 0), 0, 1000.0)["ok"], "o potrinho vai para o terreno")
	var cedo := fazenda.coletar_producao(Vector2i(8, 0), 1200.0)
	_conferir(cedo["motivo"] == Farm.RECUSA_NADA_A_COLETAR and _perto(float(cedo["falta"]), 300.0), "antes de crescer diz quanto falta")
	_conferir(fazenda.producao_pronta(Vector2i(8, 0), 1500.0) == 1, "crescido, fica pronto para tocar")
	var xp := fazenda.xp
	var cresceu := fazenda.coletar_producao(Vector2i(8, 0), 1500.0, "c1")
	_conferir(cresceu["ok"] and String(cresceu["cresceu"]) == "cavalo" and String(fazenda.objeto_em(Vector2i(8, 0))["tipo"]) == "cavalo", "o primeiro potrinho vira o primeiro da lista")
	_conferir(fazenda.xp == xp + 4, "crescer dá o XP")
	_conferir(fazenda.producao_pronta(Vector2i(8, 0), 1599.0) == 0, "o cavalo novo começa o ciclo do zero")


func _testar_objetos() -> void:
	var fazenda := _nova_da_fase_2({"moedas_iniciais": 500, "deposito": {"capacidade": 0, "tamanho": [8, 8], "canto_inicial": [16, 16]}})
	_conferir(fazenda.pode_comprar_objeto("nada")["motivo"] == Farm.RECUSA_OBJETO_DESCONHECIDO, "recusa objeto que não existe")
	var baixo := fazenda.pode_comprar_objeto("banca")
	_conferir(baixo["motivo"] == Farm.RECUSA_NIVEL_BAIXO and int(baixo["nivel"]) == 2, "a banca pede nível 2")
	_conferir(fazenda.pode_colocar_objeto("poco", Vector2i(0, 0))["motivo"] == Farm.RECUSA_SEM_OBJETO, "não dá para colocar o que não foi comprado")
	_conferir(fazenda.comprar_objeto("poco", 1.0, "o1")["ok"] and fazenda.moedas == 470, "compra o poço")
	_conferir(fazenda.comprar_objeto("poco", 1.0, "o1")["ok"] and fazenda.moedas == 470, "a mesma operação não cobra duas vezes")
	_conferir(fazenda.quantos_guardados("poco") == 1 and fazenda.quantos_tem("poco") == 1, "o comprado vai para os guardados")
	_conferir(fazenda.pode_comprar_objeto("poco")["motivo"] == Farm.RECUSA_LIMITE_ATINGIDO, "o limite conta o guardado")
	fazenda.colocar_terra(Vector2i(4, 0), 1.0)
	_conferir(fazenda.pode_colocar_objeto("poco", Vector2i(4, 0))["motivo"] == Farm.RECUSA_CASA_OCUPADA, "não coloca em cima de tile")
	_conferir(fazenda.pode_colocar_objeto("poco", Vector2i(24, 0))["motivo"] == Farm.RECUSA_FORA_DA_AREA, "nem fora da área")
	if fazenda.deposito_ocupa_casas():
		_conferir(fazenda.pode_colocar_objeto("poco", fazenda.retangulo_do_deposito().position)["motivo"] == Farm.RECUSA_CASA_OCUPADA, "nem em cima do celeiro")
	_conferir(fazenda.colocar_objeto("poco", Vector2i(0, 0), 0, 2.0)["ok"], "coloca o poço onde o jogador escolheu")
	_conferir(fazenda.quantos_guardados("poco") == 0 and fazenda.quantos_tem("poco") == 1, "sai dos guardados e continua contando")
	_conferir(fazenda.casa_tem_objeto(Vector2i(0, 0)) and fazenda.canto_do_objeto_em(Vector2i(0, 0)) == Vector2i(0, 0), "a casa fica ocupada")
	_conferir(fazenda.colocar_terra(Vector2i(0, 0), 2.0)["motivo"] == Farm.RECUSA_CASA_OCUPADA, "tile não entra na casa do objeto")
	_conferir(fazenda.mover_tile(Vector2i(4, 0), Vector2i(0, 0))["motivo"] == Farm.RECUSA_CASA_OCUPADA, "nem movendo")

	# O poço adianta o plantio pela metade (50% no teste).
	fazenda.plantar(Vector2i(4, 0), "milho", 100.0)
	_conferir(not fazenda.esta_madura(Vector2i(4, 0), 104.0) and fazenda.esta_madura(Vector2i(4, 0), 105.0), "com o poço, o milho de 10 s amadurece em 5")
	fazenda.colher(Vector2i(4, 0), 105.0)

	# Galinheiro: 2x2, gira, produz.
	fazenda.comprar_objeto("galinheiro", 3.0)
	fazenda.comprar_objeto("galinheiro", 3.0)
	_conferir(fazenda.pode_comprar_objeto("galinheiro")["motivo"] == Farm.RECUSA_LIMITE_ATINGIDO, "o limite de dois galinheiros vale")
	_conferir(fazenda.pode_colocar_objeto("galinheiro", Vector2i(0, 0))["motivo"] == Farm.RECUSA_CASA_OCUPADA, "o galinheiro não cabe em cima do poço")
	_conferir(fazenda.pode_colocar_objeto("galinheiro", Vector2i(20, 0))["motivo"] == Farm.RECUSA_FORA_DA_AREA, "nem saindo da área")
	_conferir(fazenda.colocar_objeto("galinheiro", Vector2i(8, 8), 0, 1000.0)["ok"], "coloca o galinheiro")
	_conferir(fazenda.casa_tem_objeto(Vector2i(12, 12)) and fazenda.canto_do_objeto_em(Vector2i(12, 12)) == Vector2i(8, 8), "ele ocupa as quatro casas")
	_conferir(fazenda.producao_pronta(Vector2i(8, 8), 1099.0) == 0, "antes do intervalo não há ovo")
	var cedo := fazenda.coletar_producao(Vector2i(8, 8), 1040.0)
	_conferir(cedo["motivo"] == Farm.RECUSA_NADA_A_COLETAR and _perto(float(cedo["falta"]), 60.0), "recusa e diz quanto falta")
	_conferir(fazenda.producao_pronta(Vector2i(8, 8), 1250.0) == 2, "dois intervalos, dois ovos")
	var moedas_antes := fazenda.moedas
	var coleta := fazenda.coletar_producao(Vector2i(8, 8), 1250.0, "p1")
	_conferir(coleta["ok"] and int(coleta["quantidade"]) == 2 and fazenda.moedas == moedas_antes + 12, "recolher paga 6 por ovo")
	_conferir(fazenda.coletar_producao(Vector2i(8, 8), 1250.0, "p1")["ok"] and fazenda.moedas == moedas_antes + 12, "a mesma coleta não paga duas vezes")
	_conferir(fazenda.producao_pronta(Vector2i(8, 8), 1300.0) == 1, "o tempo que sobrou continua valendo")
	_conferir(fazenda.producao_pronta(Vector2i(8, 8), 99999.0) == 3, "a produção para no máximo")
	fazenda.coletar_producao(Vector2i(8, 8), 99999.0)
	_conferir(fazenda.producao_pronta(Vector2i(8, 8), 99999.0 + 99.0) == 0, "depois de recolher cheio, a contagem recomeça")
	_conferir(fazenda.coletar_producao(Vector2i(0, 0), 99999.0)["motivo"] == Farm.RECUSA_NADA_A_COLETAR, "o poço não produz")
	_conferir(fazenda.coletar_producao(Vector2i(20, 20), 99999.0)["motivo"] == Farm.RECUSA_SEM_OBJETO, "casa sem objeto não tem o que recolher")

	# Mover, girar e guardar.
	_conferir(fazenda.mover_objeto(Vector2i(8, 8), Vector2i(12, 8), 1)["ok"], "move e gira o galinheiro; as casas dele mesmo não atrapalham")
	_conferir(not fazenda.casa_tem_objeto(Vector2i(8, 8)) and fazenda.casa_tem_objeto(Vector2i(16, 12)), "as casas acompanham")
	_conferir(int(fazenda.objeto_em(Vector2i(12, 8))["rot"]) == 1, "o giro fica guardado")
	_conferir(fazenda.mover_objeto(Vector2i(12, 8), Vector2i(0, 0), 0)["motivo"] == Farm.RECUSA_CASA_OCUPADA, "não move para cima de outro objeto")
	_conferir(fazenda.mover_objeto(Vector2i(4, 4), Vector2i(8, 8), 0)["motivo"] == Farm.RECUSA_SEM_OBJETO, "não move o que não existe")
	_com_estado(fazenda, {"nivel": 2})
	fazenda.comprar_objeto("banca", 4.0)
	_conferir(fazenda.tamanho_do_objeto("banca", 1) == Vector2i(4, 8), "girada, a banca troca largura e fundo")
	_conferir(fazenda.colocar_objeto("banca", Vector2i(0, 8), 1, 4.0)["ok"], "coloca a banca girada")
	_conferir(fazenda.casa_tem_objeto(Vector2i(0, 12)) and not fazenda.casa_tem_objeto(Vector2i(4, 8)), "ela ocupa 1x2")

	# A banca dá 10% a mais na venda.
	fazenda.colheita["milho"] = 20
	var antes_da_venda := fazenda.moedas
	_conferir(fazenda.valor_do_deposito() == 22, "o valor do depósito já mostra o bônus")
	fazenda.vender("milho", 10, 5.0)
	_conferir(fazenda.moedas == antes_da_venda + 11, "10 milhos de 1 moeda rendem 11 com a banca")
	fazenda.vender_tudo(5.0)
	_conferir(fazenda.moedas == antes_da_venda + 22, "vender tudo também leva o bônus")
	_conferir(fazenda.guardar_objeto(Vector2i(0, 8))["ok"] and fazenda.quantos_guardados("banca") == 1, "guardar devolve aos guardados")
	fazenda.colheita["milho"] = 10
	_conferir(fazenda.valor_do_deposito() == 10, "guardada, a banca não dá bônus")
	_conferir(fazenda.guardar_objeto(Vector2i(0, 8))["motivo"] == Farm.RECUSA_SEM_OBJETO, "não guarda o que não está no terreno")

	# Save.
	var outra := _nova_da_fase_2({"deposito": {"capacidade": 0, "tamanho": [8, 8], "canto_inicial": [16, 16]}})
	outra.carregar(_via_json(fazenda.para_dicionario()))
	_conferir(outra.objetos().size() == 2 and outra.quantos_guardados("banca") == 1 and outra.quantos_guardados("galinheiro") == 1, "o save guarda objetos e guardados")
	_conferir(outra.casa_tem_objeto(Vector2i(16, 12)) and int(outra.objeto_em(Vector2i(12, 8))["rot"]) == 1, "com lugar e giro")
	_conferir(Operacoes.resumo(outra.para_dicionario()) == Operacoes.resumo(fazenda.para_dicionario()), "o resumo das duas é igual")
	# Save com objeto fora da área ou sobreposto: volta para os guardados.
	var torto := fazenda.para_dicionario()
	torto["objetos"] = [{"tipo": "poco", "x": 200, "y": 200, "rot": 0, "desde": 0.0}, {"tipo": "fantasma", "x": 4, "y": 4, "rot": 0, "desde": 0.0}]
	torto["guardados"] = {}
	outra.carregar(_via_json(torto))
	_conferir(outra.objetos().is_empty() and outra.quantos_guardados("poco") == 1 and outra.quantos_tem("fantasma") == 0, "objeto fora da área volta para os guardados e tipo desconhecido some")


func _testar_ferramentas() -> void:
	var fazenda := _nova_da_fase_2({"moedas_iniciais": 100})
	_conferir(_perto(fazenda.fator_da_acao("preparar"), 1.0) and _perto(fazenda.fator_de_velocidade(), 1.0), "sem ferramenta, nada muda")
	_conferir(fazenda.pode_comprar_ferramenta("laser")["motivo"] == Farm.RECUSA_FERRAMENTA_DESCONHECIDA, "recusa ferramenta que não existe")
	_conferir(fazenda.pode_comprar_ferramenta("botas")["motivo"] == Farm.RECUSA_NIVEL_BAIXO, "as botas pedem nível")
	_conferir(fazenda.comprar_ferramenta("enxada", 1.0, "f1")["ok"] and fazenda.moedas == 80, "compra a enxada")
	_conferir(fazenda.comprar_ferramenta("enxada", 1.0, "f1")["ok"] and fazenda.moedas == 80, "a mesma operação não cobra de novo")
	_conferir(fazenda.comprar_ferramenta("enxada", 2.0, "f2")["motivo"] == Farm.RECUSA_JA_TEM, "não compra a mesma ferramenta duas vezes")
	_conferir(_perto(fazenda.fator_da_acao("preparar"), 0.5) and _perto(fazenda.fator_da_acao("colher"), 1.0), "a enxada corta o preparo pela metade e só ele")
	_com_estado(fazenda, {"nivel": 3})
	_conferir(fazenda.tem_ferramenta("enxada"), "a ferramenta sobrevive ao save")
	_com_estado(fazenda, {"moedas": 10})
	_conferir(fazenda.pode_comprar_ferramenta("botas")["motivo"] == Farm.RECUSA_SEM_MOEDAS, "sem moedas não compra")
	_com_estado(fazenda, {"moedas": 30})
	_conferir(fazenda.comprar_ferramenta("botas")["ok"] and _perto(fazenda.fator_de_velocidade(), 1.3), "as botas deixam 30% mais rápido")
	var torto := fazenda.para_dicionario()
	torto["ferramentas"] = ["enxada", "enxada", "laser"]
	fazenda.carregar(_via_json(torto))
	_conferir(fazenda.ferramentas.size() == 1, "o save ignora ferramenta repetida ou desconhecida")


func _testar_missoes() -> void:
	# Períodos: o dia vira às 3h UTC (meia-noite de Brasília).
	var dia := Missoes.periodo("diaria", 0.0, -3)
	_conferir(int(dia["numero"]) == -1 and _perto(float(dia["fim"]), 3.0 * 3600.0), "0h UTC ainda é o dia anterior no fuso do jogo")
	_conferir(int(Missoes.periodo("diaria", 3.0 * 3600.0, -3)["numero"]) == 0, "às 3h UTC o dia vira")
	# 2026-12-03 é quinta. Segunda 2026-11-30 03:00 UTC = 1796007600.
	var segunda := 1796007600.0
	var antes := Missoes.periodo("semanal", segunda - 1.0, -3)
	var depois := Missoes.periodo("semanal", segunda, -3)
	_conferir(int(depois["numero"]) == int(antes["numero"]) + 1 and _perto(float(antes["fim"]), segunda), "a semana vira de domingo para segunda")
	_conferir(_perto(float(depois["fim"]), segunda + 7.0 * 86400.0), "e dura sete dias")
	# 2026-12-01 03:00 UTC = 1796094000.
	var virada := 1796094000.0
	var novembro := Missoes.periodo("mensal", virada - 1.0, -3)
	var dezembro := Missoes.periodo("mensal", virada, -3)
	_conferir(int(novembro["numero"]) == 2026 * 12 + 10 and int(dezembro["numero"]) == 2026 * 12 + 11, "o mês vira no dia 1 do fuso do jogo")
	_conferir(_perto(float(novembro["fim"]), virada) and _perto(float(dezembro["fim"]), virada + 31.0 * 86400.0), "o fim do mês é o começo do seguinte, inclusive em dezembro")
	_conferir(Missoes.valor([10, 2], 4) == 16 and Missoes.valor([5], 9) == 5 and Missoes.valor(null, 3) == 0, "o valor cresce com o nível")

	var fazenda := _nova_da_fase_2({"moedas_iniciais": 0})
	var t0 := 1796094000.0 + 3600.0
	_conferir(fazenda.missoes_do_periodo("diaria").is_empty(), "antes de renovar não há missões")
	_conferir(fazenda.renovar_missoes(t0), "a primeira renovação cria as missões")
	_conferir(not fazenda.renovar_missoes(t0 + 60.0), "no mesmo período nada muda")
	var diarias := fazenda.missoes_do_periodo("diaria")
	_conferir(diarias.size() == 2, "duas diárias, como a configuração pede")
	var ids := {}
	for m: Dictionary in diarias:
		ids[String(m["id"])] = true
	_conferir(ids.size() == 2 and not ids.has("raro"), "sem repetir e sem a que pede nível maior")
	var numero := int(Missoes.periodo("diaria", t0, -3)["numero"])
	var esperada: String = ["colher", "plantar", "vender"][posmod(numero * 2, 3)]
	_conferir(String(diarias[0]["id"]) == esperada, "a escolha depende só do número do período")
	_conferir(fazenda.missoes_do_periodo("semanal").size() == 1 and fazenda.missoes_do_periodo("mensal").size() == 1, "semanal e mensal também")

	# Progresso conta a partir do início do período.
	fazenda.estatisticas["colheitas"] = 7
	fazenda.estatisticas["plantios"] = 7
	fazenda.estatisticas["unidades_vendidas"] = 70
	var amanha := t0 + 86400.0
	_conferir(fazenda.renovar_missoes(amanha), "no dia seguinte as diárias trocam")
	diarias = fazenda.missoes_do_periodo("diaria")
	_conferir(int(diarias[0]["progresso"]) == 0 and not bool(diarias[0]["completa"]), "o que foi feito antes não conta")
	var alvo: Dictionary = diarias[0]
	var id := String(alvo["id"])
	var incompleta := fazenda.resgatar_missao("diaria", id, amanha + 1.0)
	_conferir(incompleta["motivo"] == Farm.RECUSA_MISSAO_INCOMPLETA and int(incompleta["falta"]) == int(alvo["alvo"]), "não resgata missão incompleta")
	var prontas_antes := fazenda.recompensas_prontas(amanha + 2.0)
	fazenda.estatisticas[String(alvo["estatistica"])] = int(fazenda.estatisticas[String(alvo["estatistica"])]) + int(alvo["alvo"]) + 5
	_conferir(fazenda.recompensas_prontas(amanha + 2.0) >= prontas_antes + 1, "a missão completa conta como recompensa pronta")
	var progresso: Dictionary = fazenda.missoes_do_periodo("diaria")[0]
	_conferir(int(progresso["progresso"]) == int(alvo["alvo"]) and bool(progresso["completa"]), "o progresso para no alvo")
	var resgate := fazenda.resgatar_missao("diaria", id, amanha + 2.0, "m1")
	_conferir(resgate["ok"] and fazenda.moedas == int(alvo["moedas"]) and int(resgate["xp"]) == int(alvo["xp"]), "resgatar entrega moedas e XP")
	_conferir(fazenda.resgatar_missao("diaria", id, amanha + 2.0, "m1")["ok"] and fazenda.moedas == int(alvo["moedas"]), "a mesma operação não paga duas vezes")
	_conferir(fazenda.resgatar_missao("diaria", id, amanha + 3.0, "m2")["motivo"] == Farm.RECUSA_JA_RESGATADA and fazenda.moedas == int(alvo["moedas"]), "nem uma operação nova: cada missão vale uma vez")
	_conferir(fazenda.resgatar_missao("diaria", "fantasma", amanha + 3.0)["motivo"] == Farm.RECUSA_MISSAO_DESCONHECIDA, "recusa missão que não está no período")
	_conferir(fazenda.resgatar_missao("anual", id, amanha + 3.0)["motivo"] == Farm.RECUSA_MISSAO_DESCONHECIDA, "e período que não existe")
	_conferir(int(fazenda.estatisticas.get("missoes_diarias_resgatadas", 0)) == 1 and int(fazenda.estatisticas.get("missoes_resgatadas", 0)) == 1, "as estatísticas contam o resgate")
	# A semanal de resgatar diárias ficou pronta.
	var semanal: Dictionary = fazenda.missoes_do_periodo("semanal")[0]
	_conferir(bool(semanal["completa"]) and fazenda.resgatar_missao("semanal", "diarias", amanha + 4.0)["ok"], "resgatar diária conta para a semanal")
	# O save guarda missões e resgates.
	var outra := _nova_da_fase_2()
	outra.carregar(_via_json(fazenda.para_dicionario()))
	_conferir(outra.resgatar_missao("diaria", id, amanha + 5.0)["motivo"] == Farm.RECUSA_JA_RESGATADA, "depois de carregar, a missão continua resgatada")
	_conferir(Operacoes.resumo(outra.para_dicionario()) == Operacoes.resumo(fazenda.para_dicionario()), "o resumo inclui as missões")
	# Período vencido: não resgata sem renovar, e renovar troca a lista.
	var segunda_missao: Dictionary = fazenda.missoes_do_periodo("diaria")[1]
	fazenda.estatisticas[String(segunda_missao["estatistica"])] = int(fazenda.estatisticas.get(String(segunda_missao["estatistica"]), 0)) + 1000
	var fim := fazenda.fim_do_periodo("diaria")
	_conferir(fazenda.pode_resgatar_missao("diaria", String(segunda_missao["id"]), fim - 1.0)["ok"], "até o último segundo vale")
	_conferir(fazenda.pode_resgatar_missao("diaria", String(segunda_missao["id"]), fim)["motivo"] == Farm.RECUSA_MISSAO_DESCONHECIDA, "depois da virada, a missão antiga não vale mais")
	_conferir(fazenda.recompensas_prontas(fim) == 0 or fazenda.recompensas_prontas(fim) < fazenda.recompensas_prontas(fim - 1.0), "e deixa de contar como pronta")
	# Sem configuração de missões nada quebra.
	var simples := _nova()
	_conferir(not simples.renovar_missoes(t0) and simples.missoes_do_periodo("diaria").is_empty() and simples.situacao_das_conquistas().is_empty(), "sem missões na configuração, nada acontece")


func _testar_conquistas() -> void:
	var fazenda := _nova_da_fase_2({"moedas_iniciais": 1000})
	var lista := fazenda.situacao_das_conquistas()
	_conferir(lista.size() == 2 and int(lista[0]["marcos"]) == 2 and int(lista[0]["alvo"]) == 1, "as conquistas vêm da configuração, no primeiro marco")
	_conferir(fazenda.resgatar_conquista("colhedor")["motivo"] == Farm.RECUSA_MISSAO_INCOMPLETA, "não resgata antes de chegar no alvo")
	_conferir(fazenda.resgatar_conquista("nada")["motivo"] == Farm.RECUSA_CONQUISTA_DESCONHECIDA, "recusa conquista que não existe")
	fazenda.estatisticas["colheitas"] = 3
	_conferir(fazenda.recompensas_prontas(0.0) == 1, "uma conquista pronta")
	var primeiro := fazenda.resgatar_conquista("colhedor", 1.0, "q1")
	_conferir(primeiro["ok"] and int(primeiro["marco"]) == 1 and fazenda.moedas == 1005, "resgata o primeiro marco")
	_conferir(fazenda.resgatar_conquista("colhedor", 1.0, "q1")["ok"] and fazenda.moedas == 1005, "a mesma operação não paga duas vezes")
	var segundo := fazenda.resgatar_conquista("colhedor", 2.0, "q2")
	_conferir(segundo["ok"] and int(segundo["marco"]) == 2 and fazenda.moedas == 1020, "o segundo marco já estava alcançado e sai em seguida")
	_conferir(fazenda.resgatar_conquista("colhedor", 3.0, "q3")["motivo"] == Farm.RECUSA_CONQUISTA_COMPLETA and fazenda.moedas == 1020, "conquista completa não paga mais")
	# "@casas" olha o tamanho da área.
	_conferir(fazenda.resgatar_conquista("dono")["motivo"] == Farm.RECUSA_MISSAO_INCOMPLETA, "com 36 casas ainda não")
	_com_estado(fazenda, {"nivel": 2})
	fazenda.comprar_casa(Vector2i(6, 0))
	_conferir(fazenda.resgatar_conquista("dono")["ok"], "com 37 casas resgata")
	var outra := _nova_da_fase_2()
	outra.carregar(_via_json(fazenda.para_dicionario()))
	_conferir(outra.resgatar_conquista("colhedor")["motivo"] == Farm.RECUSA_CONQUISTA_COMPLETA, "o save guarda os marcos resgatados")


func _testar_operacoes_da_fase_2() -> void:
	var fazenda := _nova_da_fase_2({"moedas_iniciais": 1000})
	_com_estado(fazenda, {"nivel": 2})
	var t := 1796100000.0
	_conferir(Operacoes.aplicar(fazenda, Operacoes.COMPRAR_CASA, {"x": 6, "y": 0}, t, "a")["ok"], "operação: comprar casa")
	_conferir(not fazenda.missoes_do_periodo("diaria").is_empty(), "aplicar uma operação renova as missões pelo relógio de quem aplica")
	_conferir(Operacoes.aplicar(fazenda, Operacoes.COMPRAR_OBJETO, {"objeto": "galinheiro"}, t, "b")["ok"], "operação: comprar objeto")
	_conferir(Operacoes.aplicar(fazenda, Operacoes.COLOCAR_OBJETO, {"objeto": "galinheiro", "x": 0, "y": 0, "rot": 0}, t, "c")["ok"], "operação: colocar objeto")
	_conferir(Operacoes.aplicar(fazenda, Operacoes.MOVER_OBJETO, {"x": 0, "y": 0, "para_x": 4, "para_y": 4, "rot": 2}, t, "d")["ok"], "operação: mover objeto")
	_conferir(Operacoes.aplicar(fazenda, Operacoes.COLETAR_PRODUCAO, {"x": 4, "y": 4}, t + 100.0, "e")["ok"], "operação: recolher produção")
	_conferir(Operacoes.aplicar(fazenda, Operacoes.GUARDAR_OBJETO, {"x": 4, "y": 4}, t, "f")["ok"], "operação: guardar objeto")
	_conferir(Operacoes.aplicar(fazenda, Operacoes.COMPRAR_FERRAMENTA, {"ferramenta": "enxada"}, t, "g")["ok"], "operação: comprar ferramenta")
	fazenda.estatisticas["colheitas"] = 500
	fazenda.estatisticas["plantios"] = 500
	fazenda.estatisticas["unidades_vendidas"] = 500
	var missao: Dictionary = fazenda.missoes_do_periodo("diaria")[0]
	_conferir(Operacoes.aplicar(fazenda, Operacoes.RESGATAR_MISSAO, {"periodo": "diaria", "missao": String(missao["id"])}, t + 200.0, "h")["ok"], "operação: resgatar missão")
	_conferir(Operacoes.aplicar(fazenda, Operacoes.RESGATAR_CONQUISTA, {"conquista": "colhedor"}, t + 200.0, "i")["ok"], "operação: resgatar conquista")
	# No dia seguinte, a operação já encontra as missões novas.
	var antiga := String(missao["id"])
	var tarde := Operacoes.aplicar(fazenda, Operacoes.RESGATAR_MISSAO, {"periodo": "diaria", "missao": antiga}, t + 86400.0 * 3.0, "j")
	_conferir(not tarde["ok"], "resgate que chega depois da virada é recusado")
	var resumo := Operacoes.resumo(fazenda.para_dicionario())
	_conferir(resumo.split("|").size() == 16 and Operacoes.resumo_do_terreno(fazenda.para_dicionario()).split("|").size() == 5, "o resumo tem os campos da fase 2")


# --- docs/ECONOMIA.md confere com data/ ---

## Linhas da primeira tabela depois do título `secao`, cada uma como lista de
## células sem espaços em volta. Pula o cabeçalho e a linha de traços.
func _tabela_do_documento(texto: String, secao: String, cabecalho_com: String = "") -> Array:
	var linhas: Array = []
	var dentro := false
	var na_tabela := false
	for linha in texto.split("\n"):
		if linha.begins_with("## "):
			dentro = linha.strip_edges() == secao
			na_tabela = false
			continue
		if not dentro:
			continue
		if not linha.begins_with("|"):
			if na_tabela and not linhas.is_empty():
				break
			na_tabela = false
			continue
		var celulas: Array = []
		for celula in linha.trim_prefix("|").trim_suffix("|").split("|"):
			celulas.append(celula.strip_edges())
		if not na_tabela:
			# Cabeçalho: só entra na tabela pedida.
			na_tabela = cabecalho_com == "" or celulas.has(cabecalho_com)
			continue
		if String(celulas[0]).begins_with("---"):
			continue
		linhas.append(celulas)
	return linhas


func _inteiro_da_planilha(celula: String) -> int:
	return int(celula.replace(".", ""))


func _testar_planilha_da_economia() -> void:
	var arquivo := FileAccess.open("res://docs/ECONOMIA.md", FileAccess.READ)
	_conferir(arquivo != null, "docs/ECONOMIA.md existe")
	if arquivo == null:
		return
	var texto := arquivo.get_as_text()
	var jogo := Regras.jogo()
	var culturas := Regras.culturas()
	var fazenda := Farm.new(jogo, culturas)

	var linhas := _tabela_do_documento(texto, "## Culturas")
	_conferir(linhas.size() == culturas.size(), "a planilha tem uma linha por cultura")
	for linha: Array in linhas:
		var id := String(linha[0])
		_conferir(culturas.has(id), "a cultura %s da planilha existe nos dados" % id)
		if not culturas.has(id):
			continue
		var dados: Dictionary = culturas[id]
		var rende := int(dados["colheita_por_tile"])
		var venda := rende * int(dados["preco_venda"])
		var lucro := venda - int(dados["preco_semente"])
		var horas := float(dados["tempo_crescimento_s"]) / 3600.0
		_conferir(_inteiro_da_planilha(linha[2]) == int(dados["nivel_minimo"]) and _inteiro_da_planilha(linha[4]) == int(dados["preco_semente"]), "planilha: nível e semente de %s" % id)
		_conferir(_inteiro_da_planilha(linha[5]) == rende and _inteiro_da_planilha(linha[6]) == int(dados["preco_venda"]), "planilha: colheita e venda de %s" % id)
		_conferir(_inteiro_da_planilha(linha[7]) == venda and _inteiro_da_planilha(linha[8]) == lucro, "planilha: receita e lucro de %s" % id)
		_conferir(absi(_inteiro_da_planilha(linha[9]) - roundi(float(lucro) / horas)) <= 1, "planilha: lucro por hora de %s" % id)
		_conferir(_inteiro_da_planilha(linha[10]) == int(dados["xp"]) and absi(_inteiro_da_planilha(linha[11]) - roundi(float(dados["xp"]) / horas)) <= 1, "planilha: XP de %s" % id)

	# Culturas longas: mais por plantio, menos por hora.
	var por_tempo := culturas.keys()
	por_tempo.sort_custom(func(a: String, b: String) -> bool:
		return float(culturas[a]["tempo_crescimento_s"]) < float(culturas[b]["tempo_crescimento_s"]))
	_conferir(por_tempo.size() == 10, "são 10 culturas")
	_conferir(float(culturas[por_tempo[0]]["tempo_crescimento_s"]) < 60.0 and float(culturas[por_tempo[-1]]["tempo_crescimento_s"]) >= 4.0 * 3600.0, "os tempos vão de segundos a várias horas")
	for i in range(1, por_tempo.size()):
		var curta: Dictionary = culturas[por_tempo[i - 1]]
		var longa: Dictionary = culturas[por_tempo[i]]
		var lucro_curta := int(curta["colheita_por_tile"]) * int(curta["preco_venda"]) - int(curta["preco_semente"])
		var lucro_longa := int(longa["colheita_por_tile"]) * int(longa["preco_venda"]) - int(longa["preco_semente"])
		_conferir(lucro_longa > lucro_curta, "%s rende mais por plantio que %s" % [por_tempo[i], por_tempo[i - 1]])
		_conferir(float(lucro_longa) / float(longa["tempo_crescimento_s"]) < float(lucro_curta) / float(curta["tempo_crescimento_s"]), "%s rende menos por hora que %s" % [por_tempo[i], por_tempo[i - 1]])
		_conferir(int(longa["xp"]) > int(curta["xp"]) and int(longa["nivel_minimo"]) >= int(curta["nivel_minimo"]), "%s dá mais XP e não libera antes de %s" % [por_tempo[i], por_tempo[i - 1]])

	# Níveis.
	linhas = _tabela_do_documento(texto, "## Níveis")
	_conferir(linhas.size() >= 10, "a planilha tem a tabela de níveis")
	for i in linhas.size():
		_conferir(_inteiro_da_planilha(linhas[i][1]) == fazenda.xp_para_subir(i + 1), "planilha: XP do nível %d" % (i + 1))

	# Celeiro.
	linhas = _tabela_do_documento(texto, "## Celeiro")
	var niveis_do_celeiro: Array = jogo["economia"]["deposito"]["niveis"]
	_conferir(linhas.size() == niveis_do_celeiro.size(), "a planilha tem todos os níveis do celeiro")
	for i in mini(linhas.size(), niveis_do_celeiro.size()):
		_conferir(_inteiro_da_planilha(linhas[i][1]) == int(niveis_do_celeiro[i]["capacidade"]) and _inteiro_da_planilha(linhas[i][2]) == int(niveis_do_celeiro[i]["moedas"]), "planilha: celeiro nível %d" % (i + 1))

	# Blocos, comprados na ordem dos dados: a conta é a do jogo.
	linhas = _tabela_do_documento(texto, "## Território", "Bloco")
	var blocos: Array = jogo["expansao"]["terrenos"]
	_conferir(linhas.size() == blocos.size(), "a planilha tem todos os blocos")
	var rica := Farm.new(jogo, culturas)
	var estado := rica.para_dicionario()
	estado["moedas"] = 1000000000
	estado["nivel"] = rica.nivel_maximo()
	rica.carregar(estado)
	for i in mini(linhas.size(), blocos.size()):
		var id := String(blocos[i]["id"])
		var custo := rica.custo_do_terreno(id)
		_conferir(String(linhas[i][0]) == id and _inteiro_da_planilha(linhas[i][5]) == int(custo["moedas"]) and _inteiro_da_planilha(linhas[i][4]) == int(custo["casas"]), "planilha: preço do bloco %s" % id)
		_conferir(_inteiro_da_planilha(linhas[i][3]) == int(custo["nivel"]), "planilha: nível do bloco %s" % id)
		_conferir(rica.comprar_terreno(id)["ok"], "os blocos podem ser comprados na ordem dos dados (%s)" % id)
	_conferir(rica.casas_da_area() == rica.limites_do_mapa().get_area(), "com todos os blocos, a área é o mapa inteiro")

	# O jogador novo chega ao nível 5 em cerca de 30 minutos (a simulação escreve o resultado).
	var achou := false
	for linha in texto.split("\n"):
		if linha.begins_with("Resultado: nível 5 em "):
			achou = true
			var minutos := int(linha.trim_prefix("Resultado: nível 5 em ").split(" ")[0])
			_conferir(minutos >= 20 and minutos <= 35, "a simulação chega ao nível 5 entre 20 e 35 minutos (%d)" % minutos)
	_conferir(achou, "a planilha traz o resultado da simulação")


## Fase 3: os bônus da assinatura entram nas contas do aparelho do mesmo jeito
## que no servidor (supabase/migrations/20261204010000_fase_3.sql).
func _testar_bonus_da_assinatura() -> void:
	var fazenda := _fazenda_de_teste(40, 2)
	_conferir(fazenda.bonus.is_empty() and fazenda.bonus_pct("xp_pct") == 0, "fazenda nova não tem bônus")
	_conferir(Farm.com_pct(9, 10) == 10 and Farm.com_pct(8, 10) == 9 and Farm.com_pct(8, 5) == 8, "com_pct arredonda como o servidor")
	_conferir(Farm.com_pct(100, 0) == 100 and Farm.com_pct(0, 35) == 0, "sem bônus ou sem valor, nada muda")
	fazenda.colocar_terra(Vector2i(0, 0), 0.0)
	fazenda.colocar_terra(Vector2i(4, 0), 0.0)
	fazenda.plantar(Vector2i(0, 0), "milho", 0.0)
	fazenda.plantar(Vector2i(4, 0), "milho", 0.0)
	var sem := fazenda.colher(Vector2i(0, 0), 100.0)
	_conferir(int(sem["quantidade"]) == 9, "sem bônus, o milho rende 9")
	fazenda.bonus = {"colheita_pct": 10, "xp_pct": 10, "deposito_pct": 35, "producao_velocidade_pct": 15}
	var com := fazenda.colher(Vector2i(4, 0), 100.0)
	_conferir(int(com["quantidade"]) == 10, "com 10% de colheita, o milho rende 10")
	_conferir(int(com["xp"]) == Farm.com_pct(int(sem["xp"]), 10), "o XP da colheita leva o bônus de XP")
	_conferir(fazenda.intervalo_da_producao({"intervalo_s": 100}) == 85.0, "construção 15% mais rápida produz a cada 85 s")
	fazenda.bonus = {"producao_velocidade_pct": 500}
	_conferir(fazenda.intervalo_da_producao({"intervalo_s": 100}) == 10.0, "o bônus de velocidade para em 90%")
	# Capacidade do celeiro com os dados de verdade: 60 vira 81 com 35%.
	var real := Farm.new(Regras.jogo(), Regras.culturas())
	var base := real.capacidade_do_deposito()
	real.bonus = {"deposito_pct": 35}
	@warning_ignore("integer_division")
	_conferir(real.capacidade_do_deposito() == base + base * 35 / 100 and base == 60, "o celeiro de 60 guarda 81 com 35%")
	# O bônus vai e volta no estado, e some quando o servidor para de mandar.
	var copia := Farm.new(Regras.jogo(), Regras.culturas())
	copia.carregar(real.para_dicionario())
	_conferir(copia.bonus_pct("deposito_pct") == 35, "o bônus vai e volta no estado")
	var estado := real.para_dicionario()
	estado.erase("bonus")
	copia.carregar(estado)
	_conferir(copia.bonus.is_empty() and copia.capacidade_do_deposito() == base, "estado sem bônus tira o bônus")
	# Dois aparelhos com bônus diferentes têm o mesmo resumo: bônus não é da fazenda.
	_conferir(Operacoes.resumo(real.para_dicionario()) == Operacoes.resumo(copia.para_dicionario()), "o bônus não entra no resumo da fazenda")


## Fase 3: os arquivos de data/ fazem sentido (o servidor confia neles).
func _testar_dados_da_fase_3() -> void:
	var mon := Regras.ler("res://data/monetizacao.json")
	var season := Regras.ler("res://data/season.json")
	var culturas := Regras.culturas()
	var objetos: Dictionary = Regras.jogo()["construcoes"]["objetos"]
	var roleta: Dictionary = mon["anuncios"]["roleta"]
	_conferir(int(roleta["por_dia"]) >= 1 and float(roleta["intervalo_s"]) >= 0.0, "a roleta tem limite por dia e intervalo")
	var pesos := 0.0
	for premio: Dictionary in roleta["premios"]:
		pesos += float(premio["peso"])
		_conferir(float(premio["peso"]) > 0.0 and not (premio["itens"] as Dictionary).is_empty(), "prêmio %s tem peso e itens" % premio["id"])
		_conferir(int((premio["itens"] as Dictionary).get("gemas", 0)) <= 5, "prêmio %s dá poucas Gemas" % premio["id"])
	_conferir(pesos > 0.0, "os pesos da roleta somam mais que zero")
	_conferir(int(roleta.get("por_hora", 0)) <= int(roleta["por_dia"]) and int(roleta.get("gratis_por_dia", 0)) >= 0, "o limite por hora da roleta cabe no do dia")
	_conferir((roleta["premios"] as Array).size() == 8, "a roleta de anúncio tem 8 prêmios")
	var de_gemas: Dictionary = mon["roleta_gemas"]
	var custos: Array = de_gemas["custos"]
	var crescente := not custos.is_empty()
	for i in custos.size():
		crescente = crescente and int(custos[i]) >= 1 and (i == 0 or int(custos[i]) >= int(custos[i - 1]))
	_conferir(crescente, "os custos da roleta de Gemas nunca diminuem ao longo do dia")
	_conferir(int(de_gemas["custo_maximo"]) >= int(custos[-1]) and int(de_gemas["crescimento_depois_pct"]) >= 0, "depois da lista o custo continua subindo até o teto")
	_conferir((de_gemas["premios"] as Array).size() == 8, "a roleta de Gemas tem 8 prêmios")
	var retorno := 0.0
	var pesos_de_gemas := 0.0
	for premio: Dictionary in de_gemas["premios"]:
		pesos_de_gemas += float(premio["peso"])
		retorno += float(premio["peso"]) * float((premio["itens"] as Dictionary).get("gemas", 0))
	_conferir(pesos_de_gemas > 0.0 and retorno / pesos_de_gemas < float(custos[0]), "a roleta de Gemas devolve em média menos Gemas do que o giro mais barato custa")
	for id: String in mon["pagamentos"]["pacotes"]:
		var pacote: Dictionary = mon["pagamentos"]["pacotes"][id]
		_conferir(int(pacote["gemas"]) > 0 and int(pacote["preco_centavos"]) > 0, "pacote %s tem Gemas e preço" % id)
	for id: String in mon["assinaturas"]["planos"]:
		var plano: Dictionary = mon["assinaturas"]["planos"][id]
		for periodo: String in mon["assinaturas"]["periodos"]:
			_conferir(int((plano["precos_centavos"] as Dictionary).get(periodo, 0)) > 0, "plano %s tem preço %s" % [id, periodo])
		for chave: String in plano["bonus"]:
			_conferir(chave in LojaPremium.BONUS, "o bônus %s do plano %s é um que o jogo conhece" % [chave, id])
	for metrica: String in mon["rankings"]["metricas"]:
		_conferir(JanelaRankings.PERIODOS.get(metrica, []) == mon["rankings"]["metricas"][metrica]["periodos"], "a janela mostra os períodos do ranking %s" % metrica)
	_conferir(int(season["dias"]) == 30, "a Season dura 30 dias")
	var niveis: Array = season["passe"]["niveis"]
	_conferir(niveis.size() >= 10 and int(season["passe"]["pontos_por_nivel"]) > 0, "o passe tem níveis e pontos por nível")
	for i in niveis.size():
		for trilha: String in ["gratis", "premium"]:
			var itens: Dictionary = niveis[i][trilha]
			_conferir(not itens.is_empty(), "nível %d do passe tem recompensa %s" % [i + 1, trilha])
			for objeto: String in itens.get("objetos", {}):
				_conferir(objetos.has(objeto), "o objeto %s do passe existe" % objeto)
	for tema: Dictionary in season["temas"]:
		_conferir(String(tema.get("cultura", "")) == "" or culturas.has(String(tema["cultura"])), "a cultura do tema %s existe" % tema["id"])
	_conferir(not (season["temas"] as Array).is_empty(), "há pelo menos um tema de Season")


# --- Obras por etapas ---

func _nova_com_obras(moedas: int = 1000) -> Farm:
	var config := _config_de_teste({"moedas_iniciais": moedas})
	var construcoes := _construcoes_de_teste()
	construcoes["objetos"]["banca"]["obra"] = {"etapas": [
		{"nome": "Armação", "materiais": {"tabua": 10, "prego": 2}},
		{"nome": "Toldo", "materiais": {"lona": 1}},
	]}
	construcoes["objetos"]["poco"]["obra"] = {"etapas": [{"nome": "Escavação", "materiais": {"tabua": 2}}]}
	construcoes["objetos"]["galinheiro"]["obra"] = {"etapas": [
		{"nome": "Estrutura", "materiais": {"tabua": 4}}, {"nome": "Tela", "materiais": {"tela": 2}},
	]}
	construcoes["materiais"] = {
		"tabua": {"nome": "Tábua", "moedas": 5, "nivel_minimo": 1},
		"prego": {"nome": "Prego", "moedas": 2, "nivel_minimo": 1},
		"lona": {"nome": "Lona", "moedas": 20, "nivel_minimo": 1},
		"tela": {"nome": "Tela", "moedas": 15, "nivel_minimo": 3},
	}
	construcoes["achados"] = {"a_cada_colheitas": 2, "materiais": ["tabua", "prego"]}
	config["construcoes"] = construcoes
	config["missoes"] = _missoes_de_teste()
	return Farm.new(config, _culturas_de_teste())


func _testar_obras() -> void:
	var fazenda := _nova_com_obras()
	_com_estado(fazenda, {"nivel": 2})
	_conferir(fazenda.tem_obra("banca") and not fazenda.tem_obra("pedra"), "a banca tem obra e a decoração não")
	_conferir(fazenda.custo_total_da_obra("banca") == 50 + 10 * 5 + 2 * 2 + 20, "o custo total soma o início e os materiais")
	_conferir(fazenda.comprar_objeto("banca", 1.0)["motivo"] == Farm.RECUSA_PRECISA_DE_OBRA, "prédio com obra não é comprado pronto")
	_conferir(fazenda.comprar_objeto("pedra", 1.0)["ok"], "decoração continua sendo comprada pronta")
	_conferir(fazenda.pode_iniciar_obra("pedra", Vector2i(0, 0))["motivo"] == Farm.RECUSA_SEM_OBRA, "decoração não tem obra")
	_conferir(fazenda.pode_iniciar_obra("nada", Vector2i(0, 0))["motivo"] == Farm.RECUSA_OBJETO_DESCONHECIDO, "recusa obra de prédio que não existe")

	# Lugar recusado não cobra nem reserva.
	var antes := fazenda.moedas
	_conferir(fazenda.iniciar_obra("banca", Vector2i(20, 20), 0, 2.0, "i0")["motivo"] == Farm.RECUSA_FORA_DA_AREA, "obra não cabe saindo da área")
	_conferir(fazenda.moedas == antes and fazenda.objetos().is_empty(), "lugar recusado não cobra nem reserva espaço")
	_conferir(fazenda.pode_pagar_obra("banca")["ok"], "antes de escolher o lugar, a loja só confere nível, limite e moedas")

	# Início: cobra uma vez, reserva as casas e conta para o limite.
	_conferir(fazenda.iniciar_obra("banca", Vector2i(0, 0), 0, 2.0, "i1")["ok"] and fazenda.moedas == antes - 50, "iniciar a obra cobra o custo inicial")
	_conferir(fazenda.iniciar_obra("banca", Vector2i(0, 0), 0, 2.0, "i1")["ok"] and fazenda.moedas == antes - 50 and fazenda.objetos().size() == 1,
		"a mesma operação não cobra nem põe a obra duas vezes")
	_conferir(fazenda.em_obra(Vector2i(0, 0)) and fazenda.etapa_da_obra(Vector2i(0, 0)) == 0, "a obra começa na primeira etapa")
	_conferir(fazenda.quantos_guardados("banca") == 0, "a obra não passa pelos guardados")
	_conferir(fazenda.pode_iniciar_obra("banca", Vector2i(8, 8))["motivo"] == Farm.RECUSA_LIMITE_ATINGIDO, "a obra em andamento conta para o limite")
	_conferir(fazenda.colocar_terra(Vector2i(4, 0), 2.0)["motivo"] == Farm.RECUSA_CASA_OCUPADA, "a obra reserva as casas dela")

	# Sem benefício enquanto está em obra.
	fazenda.colheita["milho"] = 30
	_conferir(fazenda.valor_do_deposito() == 30 and fazenda.efeito_dos_objetos("bonus_de_venda_pct") == 0, "banca em obra não dá bônus")
	_conferir(fazenda.guardar_objeto(Vector2i(0, 0))["motivo"] == Farm.RECUSA_EM_OBRA, "obra não vai para os guardados")
	_conferir(fazenda.coletar_producao(Vector2i(0, 0), 3.0)["motivo"] == Farm.RECUSA_EM_OBRA, "obra não produz")

	# Materiais: comprar e entregar em partes.
	_conferir(fazenda.entregar_material(Vector2i(0, 0), 3.0)["motivo"] == Farm.RECUSA_SEM_MATERIAL, "sem material não há o que entregar")
	_conferir(fazenda.entregar_material(Vector2i(12, 12), 3.0)["motivo"] == Farm.RECUSA_SEM_OBJETO, "nem onde não há obra")
	_conferir(fazenda.comprar_material("ouro", 1)["motivo"] == Farm.RECUSA_MATERIAL_DESCONHECIDO, "recusa material que não existe")
	_conferir(fazenda.comprar_material("tabua", 0)["motivo"] == Farm.RECUSA_QUANTIDADE_INVALIDA, "recusa quantidade zero")
	_conferir(fazenda.comprar_material("tela", 1)["motivo"] == Farm.RECUSA_NIVEL_BAIXO, "material pede nível")
	antes = fazenda.moedas
	fazenda.comprar_material("tabua", 4, 3.0, "m1")
	fazenda.comprar_material("tabua", 4, 3.0, "m1")
	_conferir(fazenda.quantos_materiais("tabua") == 4 and fazenda.moedas == antes - 20, "repetir a compra não duplica o material nem cobra de novo")
	var parte := fazenda.entregar_material(Vector2i(0, 0), 4.0, "e1", 0)
	fazenda.entregar_material(Vector2i(0, 0), 4.0, "e1", 0)
	_conferir(parte["ok"] and int(parte["entregues"]["tabua"]) == 4 and not parte["avancou"], "entrega as 4 tábuas que tem e a etapa não fecha")
	var situacao := fazenda.situacao_da_obra(Vector2i(0, 0))
	_conferir(int(situacao["itens"][0]["entregue"]) == 4 and int(situacao["itens"][0]["falta"]) == 6 and fazenda.quantos_materiais("tabua") == 0,
		"a obra guarda a entrega parcial, uma vez só")
	_conferir(String(situacao["nome"]) == "Armação" and int(situacao["etapas"]) == 2 and not situacao["pode_entregar"], "a situação diz a etapa e o que falta")

	# Salvar e carregar preserva a etapa e a entrega parcial.
	var copia := _nova_com_obras()
	copia.carregar(JSON.parse_string(JSON.stringify(fazenda.para_dicionario())))
	_conferir(copia.em_obra(Vector2i(0, 0)) and int(copia.situacao_da_obra(Vector2i(0, 0))["itens"][0]["entregue"]) == 4,
		"fechar e abrir preserva a etapa e a entrega parcial")
	_conferir(Operacoes.resumo(copia.para_dicionario()) == Operacoes.resumo(fazenda.para_dicionario()), "e o resumo é o mesmo")
	copia.materiais["tabua"] = 1
	copia.entregar_material(Vector2i(0, 0), 5.0)
	_conferir(Operacoes.resumo(copia.para_dicionario()) != Operacoes.resumo(fazenda.para_dicionario()), "o resumo muda quando a obra recebe material")

	# Mover leva a obra junto.
	_conferir(fazenda.mover_objeto(Vector2i(0, 0), Vector2i(0, 8), 0)["ok"] and int(fazenda.situacao_da_obra(Vector2i(0, 8))["itens"][0]["entregue"]) == 4,
		"a obra muda de lugar com o que já recebeu")

	# O resto fecha a etapa: avança UMA, e o que sobra fica com o jogador.
	fazenda.materiais = {"tabua": 9, "prego": 2, "lona": 1}
	var fecha := fazenda.entregar_material(Vector2i(0, 8), 6.0, "e2", 0)
	fazenda.entregar_material(Vector2i(0, 8), 6.0, "e2", 0)
	_conferir(fecha["avancou"] and not fecha["concluida"] and fazenda.etapa_da_obra(Vector2i(0, 8)) == 1, "a etapa fecha e a obra avança uma etapa, mesmo repetindo a operação")
	_conferir(fazenda.quantos_materiais("tabua") == 3 and fazenda.quantos_materiais("lona") == 1, "sobra fica com o jogador e a lona da próxima etapa não foi gasta")
	_conferir(fazenda.entregar_material(Vector2i(0, 8), 6.0, "e2b", 0)["motivo"] == Farm.RECUSA_ETAPA_ERRADA and fazenda.etapa_da_obra(Vector2i(0, 8)) == 1,
		"entrega pensada para a etapa anterior é recusada")
	_conferir(fazenda.efeito_dos_objetos("bonus_de_venda_pct") == 0, "na segunda etapa ainda não há bônus")

	# Última etapa: pronta, e o bônus começa.
	var fim := fazenda.entregar_material(Vector2i(0, 8), 7.0, "e3", 1)
	_conferir(fim["concluida"] and not fazenda.em_obra(Vector2i(0, 8)), "a última etapa conclui a obra")
	_conferir(fazenda.valor_do_deposito() == 33, "pronta, a banca dá os 10% na venda")
	_conferir(fazenda.entregar_material(Vector2i(0, 8), 8.0)["motivo"] == Farm.RECUSA_OBRA_CONCLUIDA, "prédio pronto não recebe material")
	_conferir(not fazenda.objetos()[0].has("obra") and fazenda.guardar_objeto(Vector2i(0, 8))["ok"], "e pode ser guardado como qualquer prédio")
	_conferir(int(fazenda.estatisticas.get("obras_concluidas", 0)) == 1, "a obra concluída é contada")

	# Poço: só adianta o que for plantado depois de pronto.
	fazenda.materiais = {"tabua": 20}
	_com_estado(fazenda, {"nivel": 3, "moedas": 1000})
	fazenda.materiais["tela"] = 2
	fazenda.sementes["milho"] = 5
	fazenda.colocar_terra(Vector2i(0, 20), 10.0)
	fazenda.colocar_terra(Vector2i(4, 20), 10.0)
	fazenda.iniciar_obra("poco", Vector2i(20, 20), 0, 10.0)
	_conferir(_perto(float(fazenda.plantar(Vector2i(0, 20), "milho", 100.0)["plantado_em"]), 100.0), "poço em obra não adianta o plantio")
	_conferir(fazenda.entregar_material(Vector2i(20, 20), 101.0)["concluida"], "o poço de uma etapa fica pronto na primeira entrega completa")
	_conferir(_perto(float(fazenda.plantar(Vector2i(4, 20), "milho", 102.0)["plantado_em"]), 97.0), "com o poço pronto, o plantio novo nasce adiantado")
	_conferir(_perto(fazenda.plantado_em(Vector2i(0, 20)), 100.0), "o que foi plantado antes não muda")

	# Galinheiro: o primeiro ovo conta da conclusão.
	fazenda.iniciar_obra("galinheiro", Vector2i(8, 0), 0, 200.0)
	fazenda.entregar_material(Vector2i(8, 0), 200.0)
	_conferir(fazenda.producao_pronta(Vector2i(8, 0), 99999.0) == 0, "galinheiro em obra não dá ovo, por mais que demore")
	_conferir(fazenda.entregar_material(Vector2i(8, 0), 100000.0)["concluida"], "o galinheiro fica pronto")
	_conferir(fazenda.producao_pronta(Vector2i(8, 0), 100099.0) == 0 and fazenda.producao_pronta(Vector2i(8, 0), 100100.0) == 1,
		"o primeiro ovo sai um intervalo depois da conclusão")

	# Partida antiga: prédio sem "obra" no save está pronto e valendo.
	var antiga := _nova_com_obras()
	antiga.carregar({"nivel": 3, "moedas": 10, "colheita": {"milho": 10},
		"objetos": [{"tipo": "banca", "x": 0, "y": 0, "rot": 0, "desde": 5.0}], "guardados": {"galinheiro": 1}})
	_conferir(not antiga.em_obra(Vector2i(0, 0)) and antiga.valor_do_deposito() == 11, "a banca de uma partida antiga continua pronta e dando bônus")
	_conferir(antiga.colocar_objeto("galinheiro", Vector2i(8, 8), 0, 6.0)["ok"] and not antiga.em_obra(Vector2i(8, 8)), "prédio que já estava guardado é posto pronto")
	_conferir(antiga.pode_iniciar_obra("banca", Vector2i(12, 12))["motivo"] == Farm.RECUSA_LIMITE_ATINGIDO, "e conta para o limite das obras novas")

	# Achado da colheita: de 2 em 2, em rodízio.
	var sortuda := _nova_com_obras()
	var casas := _plantar_varias(sortuda, "milho", 4, 0.0)
	var achados: Array = []
	for casa in casas:
		achados.append(String(sortuda.colher(casa, 100.0).get("achado", "")))
	_conferir(achados == ["", "tabua", "", "prego"], "a cada duas colheitas o jogador acha um material, em rodízio")
	_conferir(sortuda.quantos_materiais("tabua") == 1 and sortuda.quantos_materiais("prego") == 1, "o achado entra nos materiais")

	# As operações novas passam pelo mesmo caminho das outras.
	var op := _nova_com_obras()
	_com_estado(op, {"nivel": 2})
	_conferir(Operacoes.aplicar(op, Operacoes.INICIAR_OBRA, {"objeto": "banca", "x": 4, "y": 4, "rot": 1}, 1.0, "a")["ok"] and int(op.objeto_em(Vector2i(4, 4))["rot"]) == 1, "operação: iniciar obra")
	_conferir(Operacoes.aplicar(op, Operacoes.COMPRAR_MATERIAL, {"material": "tabua", "quantidade": 3}, 1.0, "b")["ok"], "operação: comprar material")
	_conferir(Operacoes.aplicar(op, Operacoes.ENTREGAR_MATERIAL, {"x": 4, "y": 4, "etapa": 0}, 1.0, "c")["ok"] and op.quantos_materiais("tabua") == 0, "operação: entregar material")
	_conferir(Operacoes.aplicar(op, Operacoes.ENTREGAR_MATERIAL, {"x": 4, "y": 4, "etapa": 1}, 1.0, "d")["motivo"] == Farm.RECUSA_ETAPA_ERRADA, "operação: entrega de outra etapa é recusada")


## As receitas de data/construcoes.json fecham: todo material existe, tem
## preço, e o prédio inteiro não sai mais caro que antes das obras.
func _testar_dados_das_obras() -> void:
	var fazenda := Farm.new(Regras.jogo(), Regras.culturas())
	var teto := {"banca": 3000, "poco": 6000, "galinheiro": 15000}
	var achaveis: Array = Regras.ler(Regras.CAMINHO_CONSTRUCOES).get("achados", {}).get("materiais", [])
	for tipo: String in teto:
		var etapas := fazenda.etapas_da_obra(tipo)
		_conferir(etapas.size() >= 2, "%s tem obra em etapas" % tipo)
		var nivel := int(fazenda.dados_do_objeto(tipo).get("nivel_minimo", 1))
		for etapa: Dictionary in etapas:
			_conferir(String(etapa.get("nome", "")) != "" and not (etapa.get("materiais", {}) as Dictionary).is_empty(), "%s: etapa com nome e materiais" % tipo)
			for id: String in etapa.get("materiais", {}):
				var material := fazenda.dados_do_material(id)
				# Material não sai por moedas (Vitor, 2026-12-13): aparece ao
				# colher e, com pressa, sai por Gemas. Dá para fazer sozinho.
				_conferir(int(material.get("moedas", 0)) == 0 and int(material.get("gemas", 0)) > 0 and int(material.get("nivel_minimo", 1)) <= nivel,
					"%s: %s sai por Gemas, não por moedas, até o nível da obra" % [tipo, id])
				_conferir(achaveis.has(id), "%s: %s aparece ao colher" % [tipo, id])
		_conferir(fazenda.custo_total_da_obra(tipo) <= int(teto[tipo]), "%s não fica mais caro que antes das obras" % tipo)
	# Comprar material com Gemas, com a config de verdade (lona = 3 Gemas).
	fazenda.gemas = 1
	var sem := fazenda.pode_comprar_material("lona", 1)
	_conferir(sem["motivo"] == Farm.RECUSA_SEM_GEMAS and int(sem["falta"]) == 2, "material sem Gemas não sai")
	fazenda.gemas = 5
	var moedas_antes := fazenda.moedas
	_conferir(fazenda.comprar_material("lona", 1)["ok"] and fazenda.gemas == 2 and fazenda.moedas == moedas_antes and fazenda.quantos_materiais("lona") == 1, "material comprado com Gemas, sem tocar nas moedas")
	var achados: Dictionary = Regras.jogo()["construcoes"]["achados"]
	for id: String in achados["materiais"]:
		_conferir(not fazenda.dados_do_material(id).is_empty(), "achado %s é um material que existe" % id)


func _testar_ajuste_do_teclado() -> void:
	# Sem teclado, nada sobe.
	_conferir(_perto(AjusteDoTeclado.deslocamento_para(400.0, 720.0, 0.0, 1.0), 0.0), "teclado fechado não sobe a interface")
	# Campo bem acima do teclado: nada sobe.
	_conferir(_perto(AjusteDoTeclado.deslocamento_para(200.0, 720.0, 300.0, 1.0), 0.0), "campo visível não sobe a interface")
	# Teclado de 600 px da janela com escala 0,5 = 300 px da interface: topo em 420.
	# Campo com base em 500 sobe 500 + folga - 420.
	_conferir(_perto(AjusteDoTeclado.deslocamento_para(500.0, 720.0, 600.0, 0.5), 80.0 + AjusteDoTeclado.FOLGA), "campo coberto sobe até ficar acima do teclado")


func _testar_numero_abreviado() -> void:
	var casos := {
		0: "0", 333: "333", 999: "999", 1000: "1K", 1500: "1,5K", 1999: "1,9K", 2000: "2K", 12345: "12,3K",
		150000: "150K", 999999: "999K", 1000000: "1M", 2340000: "2,3M", 1000000000: "1B", 1250000000: "1,2B",
	}
	for valor: int in casos:
		_conferir(Textos.numero_abreviado(valor) == casos[valor], "numero_abreviado(%d) dá %s (deu %s)" % [valor, casos[valor], Textos.numero_abreviado(valor)])
	var barra := NivelEXp.new()
	barra.mostrar(6, 1500, 2000)
	_conferir(barra.texto() == "1,5K/2K", "a barra de XP mostra 1,5K/2K")
	_conferir(barra.tooltip_text.contains("1.500 de 2.000 XP") and barra.tooltip_text.contains("Faltam 500 XP"), "a dica da barra de XP traz os números exatos e quanto falta")
	barra.free()



## Formato do tempo que falta (Vitor, 2026-12-14): corta para baixo, no
## máximo três unidades, parte zerada some.
func _testar_tempo_restante() -> void:
	var casos := {
		0.4: "1 s", 45.0: "45 s", 59.9: "59 s", 60.0: "1 min", 61.0: "1 min 1 s", 760.0: "12 min 40 s",
		3599.0: "59 min 59 s", 3600.0: "1 h", 9006.0: "2 h 30 min", 86399.0: "23 h 59 min",
		86400.0: "1 dia", 101520.0: "1 dia 4 h 12 min", 172800.0 + 300.0: "2 dias 5 min", 90061.0: "1 dia 1 h 1 min",
	}
	for segundos: float in casos:
		var deu := Textos.tempo_restante(segundos)
		_conferir(deu == casos[segundos], "tempo_restante(%s) dá %s (deu %s)" % [segundos, casos[segundos], deu])
	var fuso := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	# Meio-dia local de um dia qualquer: +2 h é hoje, +20 h amanhã, +3 dias outra data.
	var meio_dia := float(1765670400 + 43200 - fuso)
	_conferir(Textos.quando_fica_pronta(meio_dia + 7200.0, meio_dia).begins_with("Colher hoje às 14:00"), "pronta em 2 h ao meio-dia: hoje às 14:00 (deu %s)" % Textos.quando_fica_pronta(meio_dia + 7200.0, meio_dia))
	_conferir(Textos.quando_fica_pronta(meio_dia + 72000.0, meio_dia).begins_with("Colher amanhã às 08:00"), "pronta em 20 h ao meio-dia: amanhã às 08:00")
	_conferir(Textos.quando_fica_pronta(meio_dia + 3.0 * 86400.0, meio_dia).begins_with("Colher em "), "pronta em 3 dias mostra a data")

func _testar_versao_do_jogo() -> void:
	var caminho := "user://teste_build.json"
	var arquivo := FileAccess.open(caminho, FileAccess.WRITE)
	arquivo.store_string(JSON.stringify({"versao": "0.1.412", "build": 412, "commit": "abc", "ambiente": "producao"}))
	arquivo.close()
	var lido := VersaoDoJogo.ler(caminho)
	_conferir(lido["versao"] == "0.1.412" and int(lido["build"]) == 412, "versão e build saem do build.json")
	_conferir(VersaoDoJogo.texto(lido) == "Versão 0.1.412 · build 412", "texto da versão em produção")
	lido["ambiente"] = "dev"
	_conferir(VersaoDoJogo.texto(lido) == "Versão 0.1.412 · build 412 · prévia", "texto da versão na prévia")
	DirAccess.remove_absolute(caminho)
	var local := VersaoDoJogo.ler("user://nao_existe.json")
	_conferir(int(local["build"]) == 0 and local["ambiente"] == "local", "sem build.json o build é local")
	_conferir(VersaoDoJogo.texto(local) == "Versão %s · local" % ProjectSettings.get_setting("application/config/version"), "texto da versão local")
	var janela := JanelaOpcoes.new()
	_conferir(janela.rotulo_da_versao() != null and janela.rotulo_da_versao().text.begins_with("Versão "), "as Opções mostram a versão")
	janela.free()


## Os mesmos casos de supabase/tests/14_grade.sql: o jogo e o banco precisam
## concordar em cada posicionamento da grade fina.
func _testar_casos_de_posicionamento() -> void:
	var arquivo: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tests/casos/posicionamento.json"))
	_conferir(typeof(arquivo) == TYPE_DICTIONARY, "casos de posicionamento abrem")
	if typeof(arquivo) != TYPE_DICTIONARY:
		return
	var casos: Array = (arquivo as Dictionary).get("casos", [])
	_conferir(casos.size() >= 20, "os casos de posicionamento foram lidos")
	for caso: Dictionary in casos:
		var config: Dictionary = Regras.jogo().duplicate(true)
		config["posicionamento"]["passo_minimo"] = int(caso.get("passo_minimo", 1))
		# Como na configuração dos testes do banco: prédios sem obra, comprados prontos.
		for tipo: String in config["construcoes"]["objetos"]:
			(config["construcoes"]["objetos"][tipo] as Dictionary).erase("obra")
		var fazenda := Farm.new(config, Regras.culturas())
		_com_estado(fazenda, {"moedas": 1000000, "nivel": 30})
		fazenda.sementes["milho"] = 10
		var nome := String(caso["nome"])
		for preparo: Array in caso.get("preparo", []):
			var feito := Operacoes.aplicar(fazenda, String(preparo[0]), _via_json(preparo[1]), 1.0)
			_conferir(feito["ok"], "caso \"%s\": preparo %s" % [nome, preparo[0]])
		var operacao: Array = caso["operacao"]
		var r := Operacoes.aplicar(fazenda, String(operacao[0]), _via_json(operacao[1]), 1.0)
		var obtido := "ok" if r["ok"] else String(r.get("motivo", ""))
		_conferir(obtido == String(caso["esperado"]), "caso \"%s\" (esperado %s, veio %s)" % [nome, caso["esperado"], obtido])


func _testar_malhas_de_longe() -> void:
	# Toda malha de cultura precisa ter uma versão bem leve para a câmera
	# afastada (tools/modelos/malhas_de_longe.gd, na importação do GLB).
	for pasta: String in ["abobora", "alface", "arroz", "batata", "cenoura", "milho", "morango", "rabanete", "tomate", "trigo"]:
		for arquivo in DirAccess.get_files_at("res://assets/models/" + pasta):
			if not arquivo.ends_with(".glb"):
				continue
			var malha := CropPlant._carregar_modelo("res://assets/models/%s/%s" % [pasta, arquivo])["malha"] as ArrayMesh
			var menor := _menor_versao(malha) if malha != null else 0
			_conferir(menor > 0 and menor <= 150, "%s tem versão leve de longe (menor: %d triângulos)" % [arquivo, menor])
			var da_sombra := _menor_versao(malha.shadow_mesh) if malha != null and malha.shadow_mesh != null else 0
			_conferir(da_sombra > 0 and da_sombra <= 150, "%s tem sombra leve de longe" % arquivo)
	var vertices := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.01, 0, 0), Vector3(1, 0, 0), Vector3(0, 1, 0)])
	var reduzida: PackedInt32Array = (load("res://tools/modelos/malhas_de_longe.gd") as GDScript).call("agrupar", vertices, PackedInt32Array([0, 1, 3, 1, 2, 3]), 0.1)
	_conferir(reduzida.size() == 3, "a redução por grade junta os vértices vizinhos e tira o triângulo que sumiu")


func _testar_zoom_do_arroz() -> void:
	var campo := CampoDePlantas.new()
	var caminho := CampoDePlantas.ARROZ_MADURO
	var modelo := CropPlant._carregar_modelo(caminho)
	var arroz := RefCounted.new()
	campo.por(arroz, caminho, modelo, 0.0, Transform3D.IDENTITY, Vector3.ZERO, 1.0)
	var pe := campo.get_child(0) as MultiMeshInstance3D
	var mat := pe.material_override as ShaderMaterial
	var limites := [800, 400, 300]
	for i in range(3):
		campo.atualizar_zoom([118.0, 60.0, 19.0][i])
		var faixa := CropPlant._carregar_modelo(CampoDePlantas.FAIXAS[caminho][i])
		var malha := faixa["malha"] as Mesh
		_conferir(pe.multimesh.mesh == malha and malha.surface_get_array_index_len(0) <= limites[i] * 3, "arroz respeita orçamento da faixa %d" % i)
		_conferir(mat.shader == CampoDePlantas.SHADER_TRIGO and faixa["textura"] == modelo["textura"], "arroz preserva vento e atlas")
	campo.definir_sombra(false)
	campo.definir_vento(false)
	_conferir(pe.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and mat.shader == CampoDePlantas.SHADER_SEM_VENTO, "arroz distante desliga sombra e vento")
	campo.atualizar_zoom(360.0)
	_conferir(pe.multimesh.mesh == modelo["malha"] and pe.multimesh.visible_instance_count == 1, "arroz volta ao detalhe completo")
	campo.free()


func _testar_zoom_da_batata() -> void:
	var campo := CampoDePlantas.new()
	var planta := RefCounted.new()
	var caminho := CampoDePlantas.BATATA_MADURA
	var modelo := CropPlant._carregar_modelo(caminho)
	campo.por(planta, caminho, modelo, 0.0, Transform3D.IDENTITY, Vector3.ZERO, 1.0)
	var bloco := campo.get_child(0) as MultiMeshInstance3D
	var material := bloco.material_override as ShaderMaterial
	var faixas: Array = CampoDePlantas.FAIXAS[caminho]
	var limites := [650, 460, 390]
	for i in [0, 1, 2, 1, 0]:
		campo.atualizar_zoom([120.0, 60.0, 20.0][i])
		var malha := CropPlant._carregar_modelo(faixas[i])["malha"] as Mesh
		_conferir(bloco.multimesh.mesh == malha, "batata troca de faixa nos dois sentidos")
		_conferir(malha.surface_get_array_index_len(0) <= limites[i] * 3, "batata respeita orçamento da faixa %d" % i)
		_conferir(material.shader == CampoDePlantas.SHADER_TRIGO and material.get_shader_parameter("textura_albedo") == modelo["textura"], "batata mantém vento e atlas")
	campo.definir_vento(false)
	campo.definir_sombra(false)
	_conferir(material.shader == CampoDePlantas.SHADER_SEM_VENTO and bloco.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "batata desliga vento e sombra")
	campo.atualizar_zoom(360.0)
	_conferir(bloco.multimesh.mesh == modelo["malha"] and bloco.multimesh.visible_instance_count == 1, "batata retorna ao detalhe completo")
	campo.free()


func _testar_zoom_do_trigo() -> void:
	var campo := CampoDePlantas.new()
	var planta := RefCounted.new()
	var caminho := CampoDePlantas.TRIGO_MADURO
	var modelo := CropPlant._carregar_modelo(caminho)
	campo.por(planta, caminho, modelo, 0.0, Transform3D.IDENTITY, Vector3.ZERO, 1.0)
	var no := campo.get_child(0) as MultiMeshInstance3D
	var lote := no.multimesh
	var leve := CropPlant._carregar_modelo(CampoDePlantas.TRIGO_INTERMEDIARIO)["malha"] as Mesh
	campo.atualizar_zoom(60.0)
	_conferir(lote.mesh == leve and lote.visible_instance_count == 1, "zoom troca a malha sem retirar o trigo")
	var material := no.material_override as ShaderMaterial
	_conferir(leve.surface_get_array_index_len(0) <= 400 * 3, "trigo intermediário respeita o limite de 400 triângulos")
	_conferir(material.shader == CampoDePlantas.SHADER_TRIGO, "trigo intermediário usa o vento das folhas")
	_conferir(material.get_shader_parameter("atlas_cereal") == true, "o lote usa só a faixa dourada do atlas")
	campo.definir_vento(false)
	_conferir(material.shader == CampoDePlantas.SHADER_SEM_VENTO, "trigo respeita vento desligado")
	_conferir(material.get_shader_parameter("atlas_cereal") == true, "ao desligar o vento a cor dourada permanece")
	campo.definir_vento(true)
	_conferir(material.shader == CampoDePlantas.SHADER_TRIGO, "trigo recupera o vento no mesmo zoom")
	var perto := CropPlant._carregar_modelo(CampoDePlantas.TRIGO_PERTO)["malha"] as Mesh
	campo.atualizar_zoom(118.0)
	_conferir(lote.mesh == perto and campo.com_sombra() and campo.com_vento(), "a 10 m o trigo mantém vento e sombra com grãos em volume")
	_conferir(perto.surface_get_array_index_len(0) <= 800 * 3, "trigo próximo respeita o limite de 800 triângulos")
	campo.atualizar_zoom(335.0)
	_conferir(lote.mesh == perto, "a folga evita alternar malhas na borda do zoom")
	campo.atualizar_zoom(360.0)
	_conferir(lote.mesh == modelo["malha"], "o zoom próximo preserva o trigo original")
	_conferir(material.shader == CropPlant.SHADER_PLANTA, "o zoom próximo preserva o shader original")
	var distante := CropPlant._carregar_modelo(CampoDePlantas.TRIGO_DISTANTE)["malha"] as Mesh
	campo.atualizar_zoom(19.0)
	_conferir(lote.mesh == distante and no.lod_bias > 1.0, "a 62 m mantém as espigas sem redução por grade")
	campo.atualizar_zoom(39.0)
	_conferir(lote.mesh == distante, "a folga mantém as espigas na borda da vista distante")
	campo.atualizar_zoom(60.0)
	_conferir(lote.mesh == leve and is_equal_approx(no.lod_bias, 1.0), "ao voltar, restaura o nível de detalhe do trigo")
	campo.atualizar_zoom(37.0)
	_conferir(lote.mesh == leve and no.lod_bias > 1.5, "a 32 m preserva as espigas antes da troca de malha")
	var vizinha := RefCounted.new()
	var base := Vector3(4.1, 0, -0.1)
	campo.por(vizinha, caminho, modelo, 0.0, Transform3D(Basis.IDENTITY, base), base, 1.0)
	var bloco := campo.get_child(1) as MultiMeshInstance3D
	_conferir(campo.lotes() == 2 and bloco.multimesh.mesh == leve, "novo bloco de trigo respeita o zoom atual")
	_conferir(is_equal_approx(bloco.lod_bias, no.lod_bias), "blocos novos e antigos mantêm o mesmo detalhe")
	_conferir(bloco.custom_aabb.has_point(base + Vector3.UP) and bloco.custom_aabb.has_point(base - Vector3.RIGHT * 0.5), "a caixa inclui a espiga e as folhas na borda do bloco")
	var camera := Transform3D(Basis.IDENTITY, Vector3(0, 0, 30))
	campo.atualizar_zoom(36.0, camera, 30.0)
	_conferir(lote.mesh == leve and bloco.multimesh.mesh == distante, "o bloco ao fundo troca antes do bloco mais próximo")
	campo.atualizar_zoom(14.0, camera, 86.0)
	_conferir(lote.mesh == distante and bloco.multimesh.mesh == distante, "no zoom de 100% toda a lavoura mantém as espigas")
	campo.atualizar_zoom(600.0, camera, 30.0, [Plane(Vector3.RIGHT, 3.0)])
	_conferir(lote.mesh == modelo["malha"] and bloco.multimesh.mesh == perto, "só o bloco inteiramente fora da tela reduz a sombra")
	var milho := RefCounted.new()
	var milho_path := CampoDePlantas.MILHO_MADURO
	var completo := CropPlant._carregar_modelo(milho_path)
	campo.por(milho, milho_path, completo, 0.0, Transform3D.IDENTITY, Vector3.ZERO, 1.0)
	var pe := campo.get_child(2) as MultiMeshInstance3D
	var mat := pe.material_override as ShaderMaterial
	_conferir(pe.multimesh.mesh == completo["malha"] and pe.custom_aabb.has_point(Vector3.UP * 1.65), "milho completo inclui o pendão")
	var limites := [800, 400, 300]
	var zoom := [118.0, 60.0, 19.0]
	for i in range(3):
		campo.atualizar_zoom(zoom[i])
		var esperado := CropPlant._carregar_modelo(CampoDePlantas.FAIXAS[milho_path][i])["malha"] as Mesh
		_conferir(pe.multimesh.mesh == esperado and lote.mesh != esperado, "milho e trigo mantêm modelos separados no zoom")
		_conferir(esperado.surface_get_array_index_len(0) <= limites[i] * 3, "milho respeita orçamento Web da faixa %d" % i)
		_conferir(mat.shader == CampoDePlantas.SHADER_TRIGO and mat.get_shader_parameter("textura_albedo") == completo["textura"], "milho mantém vento e atlas")
	campo.atualizar_zoom(39.0)
	_conferir(pe.lod_bias > 2.0, "milho distante não oscila na borda")
	campo.definir_vento(false)
	_conferir(mat.shader == CampoDePlantas.SHADER_SEM_VENTO and mat.get_shader_parameter("atlas_cereal"), "milho sem vento mantém cor")
	campo.atualizar_zoom(360.0)
	_conferir(pe.multimesh.mesh == completo["malha"] and pe.multimesh.visible_instance_count == 1, "milho retorna ao detalhe completo")
	campo.free()


func _testar_zoom_da_cenoura() -> void:
	var campo := CampoDePlantas.new()
	var planta := RefCounted.new()
	var caminho := CampoDePlantas.CENOURA_MADURA
	var modelo := CropPlant._carregar_modelo(caminho)
	campo.por(planta, caminho, modelo, 0.0, Transform3D.IDENTITY, Vector3.ZERO, 1.0)
	var no := campo.get_child(0) as MultiMeshInstance3D
	var mat := no.material_override as ShaderMaterial
	var zoom := [118.0, 60.0, 19.0]
	var limites := [360, 210, 170]
	for i in range(3):
		campo.atualizar_zoom(zoom[i])
		var malha := CropPlant._carregar_modelo(CampoDePlantas.FAIXAS[caminho][i])["malha"] as Mesh
		_conferir(no.multimesh.mesh == malha and malha.surface_get_array_index_len(0) <= limites[i] * 3, "cenoura na faixa %d" % i)
		_conferir(mat.shader == CampoDePlantas.SHADER_TRIGO and mat.get_shader_parameter("textura_albedo") == modelo["textura"], "cenoura mantém vento e atlas")
	campo.definir_sombra(false)
	campo.definir_vento(false)
	_conferir(no.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and mat.shader == CampoDePlantas.SHADER_SEM_VENTO, "cenoura sem sombra e vento")
	campo.atualizar_zoom(360.0)
	_conferir(no.multimesh.mesh == modelo["malha"] and no.multimesh.visible_instance_count == 1, "cenoura volta ao detalhe completo")
	campo.free()


func _testar_zoom_do_morango() -> void:
	var campo := CampoDePlantas.new()
	campo.atualizar_zoom(360.0)
	var morango := RefCounted.new()
	var morango_path := CampoDePlantas.MORANGO_MADURO
	var completo := CropPlant._carregar_modelo(morango_path)
	campo.por(morango, morango_path, completo, 0.0, Transform3D.IDENTITY, Vector3.ZERO, 1.0)
	var pe := campo.get_child(0) as MultiMeshInstance3D
	var mat := pe.material_override as ShaderMaterial
	_conferir(pe.multimesh.mesh == completo["malha"] and pe.custom_aabb.has_point(Vector3.UP * 0.5), "morango completo inclui as folhas ao vento")
	var limites := [800, 400, 300]
	var zoom := [118.0, 60.0, 19.0]
	for i in range(3):
		campo.atualizar_zoom(zoom[i])
		var esperado := CropPlant._carregar_modelo(CampoDePlantas.FAIXAS[morango_path][i])["malha"] as Mesh
		_conferir(pe.multimesh.mesh == esperado, "morango troca a malha com o zoom")
		_conferir(esperado.surface_get_array_index_len(0) <= limites[i] * 3, "morango respeita orçamento Web da faixa %d" % i)
		_conferir(mat.shader == CampoDePlantas.SHADER_TRIGO and mat.get_shader_parameter("textura_albedo") == completo["textura"], "morango mantém vento e atlas")
	campo.atualizar_zoom(39.0)
	_conferir(pe.lod_bias > 2.0, "morango distante não oscila na borda")
	campo.definir_vento(false)
	_conferir(mat.shader == CampoDePlantas.SHADER_SEM_VENTO and mat.get_shader_parameter("atlas_cereal"), "morango sem vento mantém cor")
	campo.atualizar_zoom(360.0)
	_conferir(pe.multimesh.mesh == completo["malha"] and pe.multimesh.visible_instance_count == 1, "morango retorna ao detalhe completo")
	campo.definir_sombra(false)
	_conferir(pe.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "morango desliga sombra de longe")
	campo.free()



func _testar_zoom_rabanete() -> void:
	var campo := CampoDePlantas.new()
	var planta := RefCounted.new()
	var caminho := CampoDePlantas.RABANETE_MADURO
	var modelo := CropPlant._carregar_modelo(caminho)
	campo.atualizar_zoom(380.0)
	campo.por(planta, caminho, modelo, 0.0, Transform3D.IDENTITY, Vector3.ZERO, 0.42)
	var pe := campo.get_child(0) as MultiMeshInstance3D
	var material := pe.material_override as ShaderMaterial
	var limites := [400, 240, 180]
	var pixels := [115.0, 65.0, 25.0]
	for i in range(3):
		campo.atualizar_zoom(pixels[i])
		var faixa := CropPlant._carregar_modelo(CampoDePlantas.FAIXAS[caminho][i])
		var malha := pe.multimesh.mesh
		_conferir(malha == faixa["malha"] and malha.surface_get_array_index_len(0) <= limites[i] * 3, "rabanete respeita a faixa %d" % i)
		_conferir(material.shader == CampoDePlantas.SHADER_TRIGO and faixa["textura"] == modelo["textura"], "rabanete preserva vento e atlas")
	campo.definir_vento(false)
	campo.definir_sombra(false)
	_conferir(material.shader == CampoDePlantas.SHADER_SEM_VENTO and pe.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "rabanete distante sem vento nem sombra")
	campo.atualizar_zoom(380.0)
	campo.definir_sombra(true)
	_conferir(pe.multimesh.mesh == modelo["malha"] and pe.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "rabanete recupera detalhe e sombra")
	campo.free()


func _testar_zoom_tomate() -> void:
	var zoom := [118.0, 60.0, 19.0]
	var campo := CampoDePlantas.new()
	var tomate := RefCounted.new()
	var caminho_tomate := CampoDePlantas.TOMATE_MADURO
	var modelo_tomate := CropPlant._carregar_modelo(caminho_tomate)
	campo.por(tomate, caminho_tomate, modelo_tomate, 0.0, Transform3D.IDENTITY, Vector3.ZERO, 1.0)
	var tomateiro := campo.get_child(-1) as MultiMeshInstance3D
	var material_tomate := tomateiro.material_override as ShaderMaterial
	campo.definir_sombra(false)
	_conferir(tomateiro.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "tomate desliga sombra")
	campo.definir_sombra(true)
	_conferir(tomateiro.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "tomate recupera sombra")
	campo.definir_vento(true)
	for i in range(3):
		campo.atualizar_zoom(zoom[i])
		var malha_tomate := tomateiro.multimesh.mesh
		var arquivo: String = CampoDePlantas.FAIXAS[caminho_tomate][i]
		_conferir(malha_tomate == CropPlant._carregar_modelo(arquivo)["malha"], "tomate troca de faixa %d" % i)
		_conferir(malha_tomate.surface_get_array_index_len(0) <= [650, 370, 300][i] * 3, "custo do tomate %d" % i)
		_conferir(material_tomate.shader == CampoDePlantas.SHADER_TRIGO and material_tomate.get_shader_parameter("textura_albedo") == modelo_tomate["textura"], "tomate mantém vento e atlas")
	campo.definir_vento(false)
	campo.atualizar_zoom(360.0)
	_conferir(tomateiro.multimesh.mesh == modelo_tomate["malha"] and material_tomate.shader == CampoDePlantas.SHADER_SEM_VENTO, "tomate volta ao detalhe completo sem vento")
	campo.free()


func _testar_zoom_da_abobora() -> void:
	var campo := CampoDePlantas.new()
	var planta := RefCounted.new()
	var caminho := CampoDePlantas.ABOBORA_MADURO
	var modelo := CropPlant._carregar_modelo(caminho)
	campo.atualizar_zoom(400.0)
	campo.por(planta, caminho, modelo, 0.0, Transform3D.IDENTITY, Vector3.ZERO, 1.0)
	var pe := campo.get_child(0) as MultiMeshInstance3D
	var mat := pe.material_override as ShaderMaterial
	var limites := [900, 350, 250]
	for i in [0, 1, 2, 1, 0]:
		campo.atualizar_zoom([118.0, 60.0, 19.0][i])
		var malha := CropPlant._carregar_modelo(CampoDePlantas.FAIXAS[caminho][i])["malha"] as Mesh
		_conferir(pe.multimesh.mesh == malha and malha.surface_get_array_index_len(0) <= limites[i] * 3, "abóbora muda de faixa dentro do orçamento")
		_conferir(mat.shader == CampoDePlantas.SHADER_TRIGO and mat.get_shader_parameter("textura_albedo") == modelo["textura"], "abóbora mantém vento e atlas")
	campo.definir_vento(false)
	campo.atualizar_zoom(360.0)
	_conferir(mat.shader == CampoDePlantas.SHADER_SEM_VENTO and pe.multimesh.mesh == modelo["malha"], "abóbora volta ao detalhe completo sem vento")
	campo.free()


func _testar_zoom_alface() -> void:
	var zoom := [118.0, 60.0, 19.0]
	var campo := CampoDePlantas.new()
	campo.definir_vento(false)
	var alface := CampoDePlantas.ALFACE_MADURA
	var cabeca := CropPlant._carregar_modelo(alface)
	var muda := RefCounted.new()
	campo.por(muda, alface, cabeca, 0.0, Transform3D.IDENTITY, Vector3.ZERO, 1.0)
	var horta := campo.get_child(0) as MultiMeshInstance3D
	var folhas := horta.material_override as ShaderMaterial
	_conferir(folhas.shader == CampoDePlantas.SHADER_SEM_VENTO and not folhas.get_shader_parameter("atlas_cereal"), "alface sem vento usa mipmaps")
	campo.definir_vento(true)
	var teto := [600, 340, 150]
	for i in range(3):
		campo.atualizar_zoom(zoom[i])
		var versao := CropPlant._carregar_modelo(CampoDePlantas.FAIXAS[alface][i])
		var malha := versao["malha"] as Mesh
		_conferir(horta.multimesh.mesh == malha and malha.surface_get_array_index_len(0) <= teto[i] * 3, "alface respeita orçamento da faixa %d" % i)
		_conferir(folhas.shader == CampoDePlantas.SHADER_TRIGO and versao["textura"] == cabeca["textura"], "alface mantém vento e atlas")
	campo.atualizar_zoom(360.0)
	_conferir(horta.multimesh.mesh == cabeca["malha"], "alface recupera as folhas do miolo")
	campo.free()


func _menor_versao(malha: ArrayMesh) -> int:
	var dados := RenderingServer.mesh_get_surface(malha.get_rid(), 0)
	var versoes: Array = dados.get("lods", [])
	if versoes.is_empty():
		return 0
	var passo := 4 if malha.surface_get_array_len(0) > 65536 else 2
	return (versoes[-1]["index_data"] as PackedByteArray).size() / passo / 3


func _testar_qualidade() -> void:
	# Nível de partida pelo aparelho.
	_conferir(Qualidade.nivel_sugerido(true, "ANGLE (ARM, Mali-G52 MC2, OpenGL ES 3.2)", 8, 4.0) == Qualidade.Nivel.BAIXA, "celular com placa fraca começa no nível baixo")
	_conferir(Qualidade.nivel_sugerido(true, "Adreno (TM) 720", 4, 8.0) == Qualidade.Nivel.BAIXA, "celular de 4 núcleos começa no nível baixo")
	_conferir(Qualidade.nivel_sugerido(true, "Adreno (TM) 720", 8, 2.0) == Qualidade.Nivel.BAIXA, "celular com pouca memória começa no nível baixo")
	_conferir(Qualidade.nivel_sugerido(true, "Apple GPU", 6, 0.0) == Qualidade.Nivel.MEDIA, "celular sem nada contra começa no nível médio")
	_conferir(Qualidade.nivel_sugerido(true, "Adreno (TM) 830", 8, 8.0) == Qualidade.Nivel.ALTA, "celular topo de linha começa no nível alto")
	_conferir(Qualidade.nivel_sugerido(false, "ANGLE (Intel, Intel(R) UHD Graphics 620)", 8, 8.0) == Qualidade.Nivel.MEDIA, "computador com placa integrada começa no nível médio")
	_conferir(Qualidade.nivel_sugerido(false, "ANGLE (NVIDIA, NVIDIA GeForce RTX 3060)", 12, 8.0) == Qualidade.Nivel.ALTA, "computador com placa dedicada começa no nível alto")
	_conferir(Qualidade.nivel_sugerido(false, "llvmpipe (LLVM 20.1.2, 256 bits)", 4, 8.0) == Qualidade.Nivel.BAIXA, "sem placa de vídeo, nível baixo")
	_conferir(Qualidade.nivel_pelo_nome("media") == Qualidade.Nivel.MEDIA and Qualidade.nivel_pelo_nome("xyz") == Qualidade.AUTOMATICA, "nome do nível vira o nível")
	for nome: String in ["automatica", "baixa", "media", "alta"]:
		_conferir(Textos.tem("opcoes.qualidade_" + nome), "existe o texto da qualidade %s" % nome)

	# Resolução dinâmica: quadros baixos que melhoram ao reduzir a resolução
	# levam ao mínimo do nível e depois ao nível de baixo.
	var melhora := Qualidade.new()
	melhora.nivel = Qualidade.Nivel.ALTA
	melhora.em_celular = true
	var qps := 20.0
	for _i in 40:
		melhora._ajustar(qps)
		qps = minf(qps + 1.0, 44.0)
	_conferir(melhora.nivel < Qualidade.Nivel.ALTA, "no celular, no automático, o nível desce quando nem a resolução mínima resolve")
	melhora.free()
	# No computador o nível não desce sozinho e o 3D não fica borrado.
	var mesa := Qualidade.new()
	mesa.nivel = Qualidade.Nivel.ALTA
	mesa.em_celular = false
	qps = 20.0
	for _i in 40:
		mesa._ajustar(qps)
		qps = minf(qps + 1.0, 44.0)
	_conferir(mesa.nivel == Qualidade.Nivel.ALTA, "no computador o nível não desce sozinho")
	mesa.free()
	# Tela Retina de 3024x1964 no nível baixo, com a resolução dinâmica no mínimo.
	_conferir(Qualidade.escala_para(3024.0 * 1964.0, 2100000.0, 0.7, false, 2.0) >= 0.75, "no computador o 3D nunca fica abaixo de 75% da resolução cheia")
	_conferir(is_equal_approx(Qualidade.escala_para(1920.0 * 1080.0, 2100000.0, 0.7, false, 1.0), 1.0), "num monitor comum o 3D fica na resolução cheia")
	_conferir(Qualidade.escala_para(1081.0 * 2401.0, 900000.0, 1.0, true, 2.6) < 0.7, "no celular o limite de pixels continua valendo")
	# Escolhido pelo jogador, o nível não muda sozinho.
	var fixa := Qualidade.new()
	fixa.escolha = Qualidade.Nivel.ALTA
	fixa.nivel = Qualidade.Nivel.ALTA
	qps = 20.0
	for _i in 40:
		fixa._ajustar(qps)
		qps = minf(qps + 1.0, 44.0)
	_conferir(fixa.nivel == Qualidade.Nivel.ALTA and fixa._fator < 1.0, "o nível escolhido pelo jogador fica, só a resolução desce")
	fixa.free()
	# Navegador preso em 30 quadros: reduzir a resolução não adianta, então ela volta.
	var presa := Qualidade.new()
	presa.nivel = Qualidade.Nivel.ALTA
	for _i in 12:
		presa._ajustar(30.0)
	_conferir(presa.nivel == Qualidade.Nivel.ALTA and is_equal_approx(presa._fator, 1.0), "sem ganho ao reduzir, a resolução volta ao que era")
	presa.free()
	# Com folga, a resolução volta a subir.
	var folga := Qualidade.new()
	folga.nivel = Qualidade.Nivel.MEDIA
	folga._fator = 0.7
	for _i in Qualidade.JANELAS_PARA_SUBIR:
		folga._ajustar(60.0)
	_conferir(folga._fator > 0.7, "com os quadros sobrando, a resolução sobe de novo")
	folga.free()
