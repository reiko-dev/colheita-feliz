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
	_testar_vigor()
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
	_testar_vigor_desligado()
	_testar_textos()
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
	_conferir(fazenda.colocar_terra(Vector2i(3, 2))["ok"], "dá para colocar tile no canto da área")
	_conferir(fazenda.estado_da_casa(Vector2i(3, 2)) == Farm.Estado.TERRA, "a casa escolhida vira terra")
	_conferir(fazenda.estado_da_casa(Vector2i(0, 0)) == Farm.Estado.LIVRE, "as outras casas continuam livres")
	_conferir(fazenda.colocar_terra(Vector2i(0, 1))["ok"], "o segundo tile pode ficar longe do primeiro")
	_conferir(fazenda.moedas == 40, "colocar tile não gasta moedas")
	_conferir(fazenda.tiles_colocados == 2, "conta os tiles colocados")
	_conferir(fazenda.colocar_terra(Vector2i(0, 1))["motivo"] == Farm.RECUSA_CASA_OCUPADA, "recusa casa ocupada")
	_conferir(fazenda.colocar_terra(Vector2i(4, 0))["motivo"] == Farm.RECUSA_FORA_DA_AREA, "recusa coluna fora da área")
	_conferir(fazenda.colocar_terra(Vector2i(0, -1))["motivo"] == Farm.RECUSA_FORA_DA_AREA, "recusa linha fora da área")

	var pobre := _fazenda_de_teste(4)
	for coluna in 4:
		pobre.colocar_terra(Vector2i(coluna, 0))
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
	_conferir(fazenda.plantar(Vector2i(1, 1), "milho", 100.0)["motivo"] == Farm.RECUSA_SEM_TERRA, "recusa plantar em casa livre")
	_conferir(pobre.plantar(Vector2i(0, 0), "milho", 100.0)["motivo"] == Farm.RECUSA_SEM_SEMENTE, "recusa plantar sem semente")
	_conferir(fazenda.plantar(Vector2i(3, 2), "milho", 100.0)["ok"], "planta no tile de terra")
	_conferir(fazenda.quantidade_de_sementes("milho") == 1, "plantar gasta uma semente")
	_conferir(fazenda.estado_da_casa(Vector2i(3, 2)) == Farm.Estado.PLANTADO, "a casa fica plantada")
	_conferir(_perto(fazenda.plantado_em(Vector2i(3, 2)), 100.0), "guarda o instante do plantio")
	_conferir(fazenda.plantar(Vector2i(3, 2), "milho", 101.0)["motivo"] == Farm.RECUSA_JA_PLANTADO, "recusa plantar em tile já plantado")
	_conferir(fazenda.quantidade_de_sementes("milho") == 1, "plantio recusado não gasta semente")

	# Colher.
	_conferir(fazenda.colher(Vector2i(0, 1), 200.0)["motivo"] == Farm.RECUSA_NADA_PLANTADO, "recusa colher terra vazia")
	_conferir(fazenda.colher(Vector2i(3, 2), 110.0)["motivo"] == Farm.RECUSA_AINDA_CRESCENDO, "recusa colher antes de amadurecer")
	_conferir(not fazenda.esta_madura(Vector2i(3, 2), 114.9), "ainda não está madura um instante antes")
	_conferir(fazenda.esta_madura(Vector2i(3, 2), 115.0), "está madura no fim do tempo")
	var colhida := fazenda.colher(Vector2i(3, 2), 115.0)
	_conferir(colhida["ok"], "colhe quando está madura")
	_conferir(fazenda.quantidade_colhida("milho") == 9, "a colheita vai para o inventário")
	_conferir(fazenda.estado_da_casa(Vector2i(3, 2)) == Farm.Estado.TERRA, "o tile volta a ser terra vazia")
	_conferir(fazenda.plantar(Vector2i(3, 2), "milho", 120.0)["ok"], "dá para plantar de novo no mesmo tile")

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
	_conferir(de_verdade.quantidade_de_sementes("milho") > 0, "a partida de verdade começa com semente de milho")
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
	fazenda.colocar_terra(Vector2i(1, 0))
	fazenda.comprar_semente("milho", 1)
	fazenda.plantar(Vector2i(0, 0), "milho", 50.0)
	var moedas := fazenda.moedas

	# Mover: o tile inteiro vai para outra casa, com o que tem plantado.
	_conferir(fazenda.mover_tile(Vector2i(2, 2), Vector2i(3, 2))["motivo"] == Farm.RECUSA_SEM_TERRA, "recusa mover casa sem tile")
	_conferir(fazenda.mover_tile(Vector2i(0, 0), Vector2i(1, 0))["motivo"] == Farm.RECUSA_CASA_OCUPADA, "recusa mover para casa ocupada")
	_conferir(fazenda.mover_tile(Vector2i(0, 0), Vector2i(0, 0))["motivo"] == Farm.RECUSA_CASA_OCUPADA, "recusa mover para a mesma casa")
	_conferir(fazenda.mover_tile(Vector2i(0, 0), Vector2i(9, 9))["motivo"] == Farm.RECUSA_FORA_DA_AREA, "recusa mover para fora da área")
	_conferir(fazenda.estado_da_casa(Vector2i(0, 0)) == Farm.Estado.PLANTADO, "movimento recusado deixa o tile onde estava")
	_conferir(fazenda.mover_tile(Vector2i(0, 0), Vector2i(3, 2))["ok"], "move o tile plantado para uma casa livre")
	_conferir(fazenda.estado_da_casa(Vector2i(0, 0)) == Farm.Estado.LIVRE, "a casa de origem fica livre")
	_conferir(fazenda.estado_da_casa(Vector2i(3, 2)) == Farm.Estado.PLANTADO, "o destino recebe o tile plantado")
	_conferir(_perto(fazenda.plantado_em(Vector2i(3, 2)), 50.0), "o plantio continua contando do mesmo instante")
	_conferir(fazenda.moedas == moedas, "mover não custa nada")
	_conferir(fazenda.colocar_terra(Vector2i(0, 0))["ok"], "a casa liberada aceita um tile novo")
	moedas = fazenda.moedas

	# Excluir: perda total, sem devolução.
	var colhido := fazenda.quantidade_colhida("milho")
	var sementes := fazenda.quantidade_de_sementes("milho")
	_conferir(fazenda.remover_tile(Vector2i(2, 2))["motivo"] == Farm.RECUSA_SEM_TERRA, "recusa excluir casa sem tile")
	var exclusao := fazenda.remover_tile(Vector2i(3, 2))
	_conferir(exclusao["ok"], "exclui o tile plantado")
	_conferir(String(exclusao.get("cultura", "")) == "milho", "diz o que estava plantado no tile excluído")
	_conferir(fazenda.estado_da_casa(Vector2i(3, 2)) == Farm.Estado.LIVRE, "a casa excluída fica livre")
	_conferir(fazenda.moedas == moedas, "excluir não devolve moedas")
	_conferir(fazenda.quantidade_de_sementes("milho") == sementes, "excluir não devolve semente")
	_conferir(fazenda.quantidade_colhida("milho") == colhido, "excluir não rende colheita")
	_conferir(not fazenda.esta_madura(Vector2i(3, 2), 9999.0), "o que estava plantado some junto")

	_conferir(fazenda.colocar_terra(Vector2i(3, 2))["ok"], "a casa excluída aceita um tile novo")


func _testar_varias_culturas() -> void:
	var fazenda := Farm.new(
		{"area_jogavel": {"colunas": 4, "linhas": 4}, "economia": {"moedas_iniciais": 50, "sementes_iniciais": {"milho": 1}}},
		{
			"milho": {"tempo_crescimento_s": 15.0, "preco_semente": 5, "colheita_por_tile": 9, "preco_venda": 1},
			"cenoura": {"tempo_crescimento_s": 25.0, "preco_semente": 8, "colheita_por_tile": 9, "preco_venda": 2},
		}
	)
	fazenda.colocar_terra(Vector2i(0, 0))
	fazenda.colocar_terra(Vector2i(1, 0))
	_conferir(fazenda.quantidade_de_sementes("cenoura") == 0, "começa sem semente de cenoura")
	_conferir(fazenda.plantar(Vector2i(1, 0), "cenoura", 0.0)["motivo"] == Farm.RECUSA_SEM_SEMENTE, "sem semente de cenoura não planta cenoura")
	_conferir(fazenda.comprar_semente("cenoura", 2)["ok"] and fazenda.moedas == 34, "compra cenoura pelo preço dela")
	_conferir(fazenda.plantar(Vector2i(0, 0), "milho", 0.0)["ok"], "planta milho num tile")
	_conferir(fazenda.plantar(Vector2i(1, 0), "cenoura", 0.0)["ok"], "planta cenoura no vizinho")
	_conferir(fazenda.quantidade_de_sementes("milho") == 0 and fazenda.quantidade_de_sementes("cenoura") == 1, "cada plantio gasta a semente da sua cultura")
	_conferir(fazenda.cultura_da_casa(Vector2i(1, 0)) == "cenoura", "a casa lembra a cultura plantada")
	var cedo := fazenda.colher(Vector2i(1, 0), 20.0)
	_conferir(cedo["motivo"] == Farm.RECUSA_AINDA_CRESCENDO and String(cedo.get("cultura", "")) == "cenoura", "a recusa diz qual cultura ainda cresce")
	_conferir(fazenda.colher(Vector2i(0, 0), 20.0)["ok"], "o milho, mais rápido, já colhe")
	_conferir(fazenda.colher(Vector2i(1, 0), 25.0)["ok"], "a cenoura colhe no tempo dela")
	_conferir(fazenda.quantidade_colhida("milho") == 9 and fazenda.quantidade_colhida("cenoura") == 9, "cada colheita vai para a sua cultura")
	var antes := fazenda.moedas
	fazenda.vender("cenoura", 9)
	_conferir(fazenda.moedas == antes + 18, "a cenoura vende pelo preço dela")
	_conferir(fazenda.quantidade_colhida("milho") == 9, "vender cenoura não mexe no milho")
	_conferir(fazenda.plantar(Vector2i(0, 0), "cenoura", 30.0)["ok"], "o tile que tinha milho aceita cenoura")


# --- Apoio das regras novas (Vigor, XP, depósito, expansão, save) ---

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
		"moedas_base": 20,
		"fator_moedas": 1.58,
		"vigor_base": 3,
		"vigor_por_compra": 5,
		"nivel_base": 2,
		"niveis_por_compra": 2,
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
		"vigor": {"maximo": 10, "segundos_por_ponto": 30, "custo_do_tile": 2, "tiles_gratis": 0},
		"niveis": {"xp_base": 10, "expoente": 1.0, "nivel_maximo": 10},
	}
	base.merge(economia, true)
	return {
		"area_jogavel": {"colunas": 6, "linhas": 6},
		"economia": base,
		"expansao": _expansao_de_teste() if com_expansao else {},
	}


func _nova(economia: Dictionary = {}, com_expansao: bool = true) -> Farm:
	return Farm.new(_config_de_teste(economia, com_expansao), _culturas_de_teste())


## Estado que a fazenda teria depois de salvar e ler o arquivo de verdade.
func _via_json(dados: Dictionary) -> Dictionary:
	var lido: Variant = JSON.parse_string(JSON.stringify(dados))
	return lido as Dictionary


## Muda campos do estado da fazenda (nível, moedas, Vigor...) como se viessem de um save.
func _com_estado(fazenda: Farm, mudancas: Dictionary) -> void:
	var dados := fazenda.para_dicionario()
	dados.merge(mudancas, true)
	fazenda.carregar(dados)


## Coloca `quantas` terras em linha e planta `cultura` em todas, no instante `agora`.
func _plantar_varias(fazenda: Farm, cultura: String, quantas: int, agora: float, linha: int = 0, primeira_coluna: int = 0) -> Array[Vector2i]:
	var casas: Array[Vector2i] = []
	fazenda.sementes[cultura] = fazenda.quantidade_de_sementes(cultura) + quantas
	for i in quantas:
		var casa := Vector2i(primeira_coluna + i, linha)
		fazenda.colocar_terra(casa, agora)
		fazenda.plantar(casa, cultura, agora)
		casas.append(casa)
	return casas


func _testar_vigor() -> void:
	# Máximo 10, um ponto a cada 30 s, os 2 primeiros tiles grátis e depois 2 por tile.
	var fazenda := _nova({"vigor": {"maximo": 10, "segundos_por_ponto": 30, "custo_do_tile": 2, "tiles_gratis": 2}}, false)
	_conferir(fazenda.vigor_maximo() == 10, "o Vigor máximo vem da configuração")
	_conferir(fazenda.vigor(0.0) == 10, "o Vigor começa no máximo")
	_conferir(fazenda.vigor(5000.0) == 10, "cheio, o Vigor não passa do máximo com o tempo")
	_conferir(_perto(fazenda.segundos_para_o_proximo_vigor(0.0), 0.0), "cheio, não falta tempo para o próximo ponto")
	_conferir(_perto(fazenda.espera_por_vigor(10, 0.0), 0.0), "cheio, não há espera por Vigor")
	_conferir(fazenda.tiles_gratis_restantes() == 2, "começa com os tiles grátis da configuração")
	_conferir(fazenda.custo_do_proximo_tile() == 0, "o primeiro tile é grátis")
	_conferir(int(fazenda.pode_colocar_terra(Vector2i(0, 0), 100.0)["vigor"]) == 0, "a consulta do tile grátis diz custo 0")

	# Os tiles grátis não gastam Vigor.
	_conferir(fazenda.colocar_terra(Vector2i(0, 0), 100.0)["ok"], "coloca o primeiro tile grátis")
	_conferir(fazenda.colocar_terra(Vector2i(1, 0), 100.0)["ok"], "coloca o segundo tile grátis")
	_conferir(fazenda.vigor(100.0) == 10, "os tiles grátis não gastam Vigor")
	_conferir(fazenda.tiles_gratis_restantes() == 0, "acabaram os tiles grátis")
	_conferir(fazenda.custo_do_proximo_tile() == 2, "depois dos grátis, cada tile custa o valor da configuração")

	# Os seguintes gastam.
	var terceiro := fazenda.colocar_terra(Vector2i(2, 0), 100.0)
	_conferir(terceiro["ok"] and int(terceiro["vigor"]) == 2, "o terceiro tile custa 2 de Vigor")
	_conferir(fazenda.vigor(100.0) == 8, "o tile pago desconta o Vigor")
	_conferir(fazenda.vigor(129.0) == 8, "29 s depois ainda não voltou nenhum ponto")

	# Gastar no meio de um intervalo não perde a fração já regenerada.
	_conferir(fazenda.vigor(115.0) == 8, "meio intervalo depois ainda são 8 pontos")
	_conferir(fazenda.colocar_terra(Vector2i(3, 0), 115.0)["ok"], "o quarto tile, pago no meio do intervalo")
	_conferir(fazenda.vigor(115.0) == 6, "gastar de novo deixa 6")
	_conferir(fazenda.vigor(129.9) == 6, "ainda 6 um instante antes do ponto")
	_conferir(fazenda.vigor(130.0) == 7, "o próximo ponto chega em t=130, sem perder os 15 s já corridos")
	_conferir(fazenda.vigor(159.9) == 7, "o ponto seguinte só em t=160")
	_conferir(fazenda.vigor(160.0) == 8, "o ponto seguinte chega 30 s depois")
	_conferir(fazenda.vigor(0.0) == 6, "relógio atrasado não regenera Vigor")
	_conferir(_perto(fazenda.segundos_para_o_proximo_vigor(115.0), 15.0), "faltam 15 s para o próximo ponto")
	_conferir(_perto(fazenda.segundos_para_o_proximo_vigor(130.0), 30.0), "recém-chegado um ponto, faltam 30 s para o outro")
	_conferir(_perto(fazenda.espera_por_vigor(6, 115.0), 0.0), "quem já tem o Vigor pedido não espera")
	_conferir(_perto(fazenda.espera_por_vigor(7, 115.0), 15.0), "para ter 7 faltam 15 s")
	_conferir(_perto(fazenda.espera_por_vigor(10, 115.0), 105.0), "para ter 10 faltam 15 + 3 x 30 s")
	_conferir(_perto(fazenda.espera_por_vigor(50, 115.0), 105.0), "pedir mais que o máximo espera só até o máximo")
	_conferir(fazenda.vigor(115.0 + 30.0 * 3.0) == 9, "regenera um ponto por intervalo")
	_conferir(fazenda.vigor(100000.0) == 10, "a regeneração para no máximo")
	_conferir(_perto(fazenda.segundos_para_o_proximo_vigor(100000.0), 0.0), "de volta ao máximo, não falta tempo")

	# Sem Vigor: recusa com o que falta e quanto esperar.
	var seco := _nova({"vigor": {"maximo": 4, "segundos_por_ponto": 30, "custo_do_tile": 2, "tiles_gratis": 0}}, false)
	seco.colocar_terra(Vector2i(0, 0), 0.0)
	seco.colocar_terra(Vector2i(1, 0), 0.0)
	_conferir(seco.vigor(0.0) == 0, "dois tiles pagos esvaziam o Vigor de 4")
	var recusa := seco.colocar_terra(Vector2i(2, 0), 0.0)
	_conferir(recusa["motivo"] == Farm.RECUSA_SEM_VIGOR, "recusa tile sem Vigor")
	_conferir(int(recusa.get("falta", 0)) == 2, "diz quanto Vigor falta")
	_conferir(_perto(float(recusa.get("espera_s", -1.0)), 60.0), "diz quanto tempo esperar (30 s + 30 s)")
	_conferir(seco.estado_da_casa(Vector2i(2, 0)) == Farm.Estado.LIVRE, "tile recusado por Vigor não é colocado")
	_conferir(seco.tiles_colocados == 2 and seco.historico.size() == 2, "recusa por Vigor não conta tile nem entra no histórico")
	_conferir(seco.vigor(0.0) == 0, "a recusa não gasta Vigor")
	recusa = seco.pode_colocar_terra(Vector2i(2, 0), 10.0)
	_conferir(int(recusa.get("falta", 0)) == 2 and _perto(float(recusa.get("espera_s", -1.0)), 50.0), "a espera diminui com o tempo")
	recusa = seco.pode_colocar_terra(Vector2i(2, 0), 30.0)
	_conferir(int(recusa.get("falta", 0)) == 1 and _perto(float(recusa.get("espera_s", -1.0)), 30.0), "com 1 ponto, falta 1 e espera 30 s")
	_conferir(seco.colocar_terra(Vector2i(2, 0), 60.0)["ok"], "com o Vigor regenerado o tile é colocado")
	_conferir(seco.vigor(60.0) == 0, "o tile gastou os 2 pontos regenerados")
	_conferir(seco.colocar_terra(Vector2i(0, 0), 60.0)["motivo"] == Farm.RECUSA_CASA_OCUPADA, "a recusa por casa ocupada vem antes e não gasta Vigor")

	# Plantar e colher nunca gastam Vigor; mover e excluir não gastam nem devolvem.
	var roca := _nova()
	roca.colocar_terra(Vector2i(0, 0), 0.0)
	roca.colocar_terra(Vector2i(1, 0), 0.0)
	var vigor_guardado := roca.vigor(10.0)
	var vigor_em_antes: Variant = roca.para_dicionario()["vigor_em"]
	var vigor_antes: Variant = roca.para_dicionario()["vigor"]
	_conferir(vigor_guardado == 6, "dois tiles pagos, 6 de 10")
	roca.plantar(Vector2i(0, 0), "milho", 0.0)
	_conferir(roca.vigor(10.0) == vigor_guardado, "plantar não gasta Vigor")
	_conferir(roca.colher(Vector2i(0, 0), 10.0)["ok"], "colhe a plantação")
	_conferir(roca.vigor(10.0) == vigor_guardado, "colher não gasta Vigor")
	_conferir(roca.para_dicionario()["vigor"] == vigor_antes and roca.para_dicionario()["vigor_em"] == vigor_em_antes, "plantar e colher não mexem no Vigor guardado")
	_conferir(roca.mover_tile(Vector2i(1, 0), Vector2i(3, 3))["ok"], "move um tile")
	_conferir(roca.vigor(10.0) == vigor_guardado and roca.tiles_colocados == 2, "mover não gasta Vigor nem conta como tile novo")
	_conferir(roca.remover_tile(Vector2i(3, 3))["ok"], "exclui um tile")
	_conferir(roca.vigor(10.0) == vigor_guardado, "excluir não devolve Vigor")
	_conferir(roca.para_dicionario()["vigor"] == vigor_antes and roca.para_dicionario()["vigor_em"] == vigor_em_antes, "mover e excluir não mexem no Vigor guardado")
	_conferir(roca.custo_do_proximo_tile() == 2, "excluir não devolve o tile grátis nem muda o custo do próximo")


func _testar_xp_e_niveis() -> void:
	# Nível 1 pede 10 de XP, nível 2 pede 20 (xp_base 10, expoente 1).
	var fazenda := _nova({"vigor": {}}, false)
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
	var justa := _nova({"vigor": {}}, false)
	_com_estado(justa, {"xp": 7})
	var casa_justa := _plantar_varias(justa, "milho", 1, 0.0)
	justa.colher(casa_justa[0], 10.0)
	_conferir(justa.nivel == 2 and justa.xp == 0, "juntar exatamente o XP do nível sobe com sobra zero")

	# Uma colheita pode subir vários níveis.
	var rica := _nova({"vigor": {}}, false)
	var casa_ouro := _plantar_varias(rica, "ouro", 1, 0.0)
	var salto := rica.colher(casa_ouro[0], 10.0)
	_conferir(int(salto["niveis_ganhos"]) == 2, "45 de XP sobem dois níveis (10 + 20)")
	_conferir(rica.nivel == 3 and rica.xp == 15, "nível 3 com 15 de XP de sobra")

	# O nível não passa do máximo.
	var topo := _nova({"vigor": {}, "niveis": {"xp_base": 10, "expoente": 1.0, "nivel_maximo": 3}}, false)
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
	var curta := _nova({"vigor": {}}, false)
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


func _testar_deposito() -> void:
	# Cabem 13 unidades: um milho (9) mais um trigo (4) lotam o depósito.
	var fazenda := _nova({"vigor": {}, "deposito": {"capacidade": 13}}, false)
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
	var livre := _nova({"vigor": {}, "deposito": {"capacidade": 0}}, false)
	_conferir(livre.capacidade_do_deposito() == 0, "capacidade zero fica zero")
	_conferir(livre.espaco_no_deposito() >= 1000000, "sem limite, o espaço é enorme")
	var muitos := _plantar_varias(livre, "milho", 6, 0.0)
	for casa in muitos:
		livre.colher(casa, 10.0)
	_conferir(livre.quantidade_colhida("milho") == 54 and livre.ocupacao_do_deposito() == 54, "sem limite, colhe quanto quiser")
	_conferir(livre.espaco_no_deposito() >= 1000000, "sem limite, o espaço continua enorme com o depósito cheio de coisa")
	_conferir(_nova({"vigor": {}, "deposito": {}}, false).capacidade_do_deposito() == 0, "sem bloco de capacidade, não há limite")
	_conferir(_nova({"vigor": {}, "deposito": {"capacidade": -5}}, false).capacidade_do_deposito() == 0, "capacidade negativa vira sem limite")

	# Capacidade menor que uma colheita: nunca cabe.
	var pequena := _nova({"vigor": {}, "deposito": {"capacidade": 5}}, false)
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
	_conferir(duas.vigor(40.0) == uma.vigor(40.0), "%s: o Vigor é o de uma aplicação só" % nome)
	_conferir(duas.historico.size() == uma.historico.size(), "%s: o histórico tem uma transação só" % nome)
	_conferir(JSON.stringify(duas.estatisticas) == JSON.stringify(uma.estatisticas), "%s: as estatísticas são as de uma aplicação só" % nome)
	_conferir(JSON.stringify(duas.para_dicionario()) == JSON.stringify(uma.para_dicionario()), "%s: o estado inteiro é igual" % nome)


func _testar_sem_duplicacao() -> void:
	_conferir_aplica_uma_vez("colocar_terra", _nova, func(f: Farm) -> Dictionary: return f.colocar_terra(Vector2i(1, 1), 20.0, "op1"))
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
	antes.colocar_terra(Vector2i(2, 2), 6.0, "terra-1")
	antes.plantar(Vector2i(2, 2), "milho", 7.0, "plantio-1")
	antes.colher(Vector2i(2, 2), 17.0, "colheita-1")
	var arquivo := _via_json(antes.para_dicionario())
	var depois := Farm.new(_config_de_teste(), _culturas_de_teste())
	depois.carregar(arquivo)
	var estado_antes := JSON.stringify(_via_json(depois.para_dicionario()))
	for repeticao: Dictionary in [
		depois.comprar_semente("milho", 3, 5.0, "compra-1"),
		depois.colocar_terra(Vector2i(2, 2), 6.0, "terra-1"),
		depois.plantar(Vector2i(2, 2), "milho", 7.0, "plantio-1"),
		depois.colher(Vector2i(2, 2), 17.0, "colheita-1"),
	]:
		_conferir(repeticao["ok"] and repeticao.get("repetida", false) == true, "depois de recarregar, repetir um id guardado devolve repetida")
	_conferir(JSON.stringify(_via_json(depois.para_dicionario())) == estado_antes, "depois de recarregar, repetir os ids não muda nada")
	_conferir(depois.quantidade_colhida("milho") == 9 and depois.moedas == antes.moedas, "colheita e moedas continuam as de uma aplicação")
	_conferir(depois.colher(Vector2i(2, 2), 17.0, "colheita-2")["motivo"] == Farm.RECUSA_NADA_PLANTADO, "depois de recarregar, colher o tile já colhido é recusado")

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
	var fazenda := _nova({"vigor": {"maximo": 10, "segundos_por_ponto": 30, "custo_do_tile": 2, "tiles_gratis": 1}})
	_conferir(fazenda.historico.is_empty() and fazenda.estatisticas.is_empty(), "fazenda nova não tem histórico nem estatísticas")
	fazenda.colocar_terra(Vector2i(0, 0), 10.0, "t1")
	fazenda.colocar_terra(Vector2i(1, 0), 20.0, "t2")
	fazenda.comprar_semente("milho", 3, 30.0, "c1")
	fazenda.comprar_semente("trigo", 1, 31.0, "c2")
	fazenda.plantar(Vector2i(0, 0), "milho", 40.0, "p1")
	fazenda.sementes["trigo"] = 1
	fazenda.plantar(Vector2i(1, 0), "trigo", 41.0, "p2")
	fazenda.colher(Vector2i(0, 0), 60.0, "h1")
	fazenda.colher(Vector2i(1, 0), 61.0, "h2")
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

	var t_gratis := fazenda.historico[0]
	_conferir(_perto(float(t_gratis["em"]), 10.0) and String(t_gratis["id"]) == "t1", "o tile guarda o instante e o id")
	_conferir(int(t_gratis["vigor"]) == 0, "o tile grátis não gasta Vigor")
	_conferir(int(fazenda.historico[1]["vigor"]) == -2, "o tile pago registra o Vigor como negativo")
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
	_conferir(String(expansao["terreno"]) == "leste" and int(expansao["moedas"]) == -20 and int(expansao["vigor"]) == -3, "a expansão tem terreno, moedas e Vigor negativos")

	# Estatísticas da vida da fazenda.
	var totais := fazenda.estatisticas
	_conferir(int(totais.get("sementes_compradas", 0)) == 4, "estatística: sementes compradas")
	_conferir(int(totais.get("colheitas", 0)) == 2, "estatística: colheitas")
	_conferir(int(totais.get("unidades_colhidas", 0)) == 13, "estatística: unidades colhidas")
	_conferir(int(totais.get("unidades_vendidas", 0)) == 13, "estatística: unidades vendidas (4 + 9)")
	_conferir(int(totais.get("moedas_ganhas", 0)) == 21, "estatística: moedas ganhas (4 + 17)")

	# O que é recusado não deixa rastro.
	var antes := JSON.stringify(fazenda.para_dicionario())
	fazenda.colocar_terra(Vector2i(50, 50), 90.0, "r1")
	fazenda.comprar_semente("raro", 1, 90.0, "r2")
	fazenda.comprar_semente("milho", 99999, 90.0, "r3")
	fazenda.plantar(Vector2i(4, 4), "milho", 90.0, "r4")
	fazenda.colher(Vector2i(4, 4), 90.0, "r5")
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

## Fazenda com um pouco de tudo: tiles, plantação, colheita, XP, Vigor gasto,
## terreno comprado, histórico e estatísticas.
func _fazenda_rica() -> Farm:
	var fazenda := _nova()
	fazenda.colocar_terra(Vector2i(0, 0), 100.0, "a")
	fazenda.colocar_terra(Vector2i(1, 0), 115.0, "b")
	fazenda.comprar_semente("milho", 3, 116.0)
	fazenda.plantar(Vector2i(0, 0), "milho", 120.0)
	fazenda.plantar(Vector2i(1, 0), "milho", 121.0)
	fazenda.colher(Vector2i(0, 0), 130.0)
	_com_estado(fazenda, {"nivel": 2})
	fazenda.comprar_terreno("leste", 140.0, "terreno")
	fazenda.colocar_terra(Vector2i(7, 0), 150.0)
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
	for instante: float in [100.0, 150.0, 160.0, 189.0, 190.0, 1000.0]:
		_conferir(carregada.vigor(instante) == original.vigor(instante), "carregar reproduz o Vigor em t=%d" % int(instante))
	_conferir(carregada.vigor(160.0) == 3, "o Vigor de t=160 é o esperado das contas (2 guardados + 1 regenerado)")
	_conferir(_perto(carregada.segundos_para_o_proximo_vigor(160.0), original.segundos_para_o_proximo_vigor(160.0)), "a fração já regenerada também foi guardada")
	_conferir(carregada.quantidade_de_sementes("milho") == original.quantidade_de_sementes("milho"), "carregar reproduz as sementes")
	_conferir(carregada.quantidade_colhida("milho") == 5 and carregada.ocupacao_do_deposito() == 5, "carregar reproduz a colheita")
	_conferir(carregada.tiles_colocados == 3 and carregada.casas_com_terra().size() == 3, "carregar reproduz os tiles colocados")
	_conferir(carregada.estado_da_casa(Vector2i(0, 0)) == Farm.Estado.TERRA, "o tile colhido volta como terra vazia")
	_conferir(carregada.estado_da_casa(Vector2i(1, 0)) == Farm.Estado.PLANTADO and carregada.cultura_da_casa(Vector2i(1, 0)) == "milho", "o tile plantado volta com a cultura")
	_conferir(_perto(carregada.plantado_em(Vector2i(1, 0)), 121.0), "o tile plantado volta com o instante do plantio")
	_conferir(carregada.estado_da_casa(Vector2i(7, 0)) == Farm.Estado.TERRA, "o tile do terreno comprado volta")
	_conferir(carregada.terrenos_do_jogador() == original.terrenos_do_jogador() and carregada.terrenos_do_jogador().has("leste"), "carregar reproduz os terrenos")
	_conferir(carregada.dentro_da_area(Vector2i(8, 5)), "o terreno carregado conta na área jogável")
	_conferir(carregada.historico.size() == original.historico.size() and carregada.historico.size() == 9, "carregar reproduz o histórico")
	_conferir(String(carregada.historico[0]["tipo"]) == Farm.TIPO_TILE and String(carregada.historico.back()["tipo"]) == Farm.TIPO_VENDA, "o histórico volta na mesma ordem")
	for chave: String in original.estatisticas:
		_conferir(int(carregada.estatisticas.get(chave, -1)) == int(original.estatisticas[chave]), "carregar reproduz a estatística %s" % chave)
	_conferir(JSON.stringify(_via_json(carregada.para_dicionario())) == JSON.stringify(_via_json(original.para_dicionario())), "salvar a fazenda carregada dá o mesmo save")

	# Planta que amadureceu com o jogo fechado.
	var plantada := _nova()
	plantada.colocar_terra(Vector2i(2, 2), 900.0)
	plantada.plantar(Vector2i(2, 2), "milho", 1000.0)
	var depois := Farm.new(_config_de_teste(), _culturas_de_teste())
	depois.carregar(_via_json(plantada.para_dicionario()))
	_conferir(depois.estado_da_casa(Vector2i(2, 2)) == Farm.Estado.PLANTADO, "a planta continua plantada depois de carregar")
	_conferir(not depois.esta_madura(Vector2i(2, 2), 1009.0), "ainda não está madura antes do fim do tempo")
	_conferir(depois.esta_madura(Vector2i(2, 2), 1000.0 + 10.0), "amadureceu com o jogo fechado: madura quando passa o tempo")
	_conferir(depois.casas_maduras(5000.0) == [Vector2i(2, 2)], "a casa aparece entre as maduras")
	_conferir(depois.colher(Vector2i(2, 2), 5000.0)["ok"] and depois.quantidade_colhida("milho") == 9, "e dá para colher")

	# O que não existe mais nas regras é deixado de fora.
	var base := _via_json(_nova().para_dicionario())
	var estranho := base.duplicate(true)
	estranho["sementes"] = {"milho": 5, "nabo": 9}
	estranho["colheita"] = {"trigo": 2, "nabo": 4}
	estranho["terrenos"] = ["inicial", "fantasma", "leste", "leste"]
	estranho["casas"] = [
		{"x": 0, "y": 0, "cultura": "nabo", "plantado_em": 5.0},
		{"x": 1, "y": 0, "cultura": "milho", "plantado_em": 8.0},
		{"x": 50, "y": 50, "cultura": "", "plantado_em": 0.0},
		{"x": 7, "y": 1, "cultura": "", "plantado_em": 0.0},
		{"x": -9, "y": 0, "cultura": "milho", "plantado_em": 1.0},
		"lixo",
	]
	var tolerante := _nova()
	tolerante.carregar(estranho)
	_conferir(not tolerante.sementes.has("nabo") and tolerante.quantidade_de_sementes("milho") == 5, "cultura desconhecida some das sementes")
	_conferir(not tolerante.colheita.has("nabo") and tolerante.quantidade_colhida("trigo") == 2, "cultura desconhecida some da colheita")
	_conferir(tolerante.estado_da_casa(Vector2i(0, 0)) == Farm.Estado.TERRA and tolerante.cultura_da_casa(Vector2i(0, 0)) == "", "casa com cultura desconhecida vira terra vazia")
	_conferir(tolerante.cultura_da_casa(Vector2i(1, 0)) == "milho", "casa com cultura conhecida continua plantada")
	_conferir(tolerante.estado_da_casa(Vector2i(50, 50)) == Farm.Estado.LIVRE, "casa fora da área é ignorada")
	_conferir(tolerante.estado_da_casa(Vector2i(-9, 0)) == Farm.Estado.LIVRE, "casa à esquerda da área também")
	_conferir(tolerante.estado_da_casa(Vector2i(7, 1)) == Farm.Estado.TERRA, "casa no terreno que o save lista é aceita")
	_conferir(tolerante.casas_com_terra().size() == 3, "só as 3 casas válidas entram")
	var esperados: Array[String] = ["inicial", "leste"]
	_conferir(tolerante.terrenos_do_jogador() == esperados, "terreno desconhecido e repetido é ignorado")
	var sem_terreno := base.duplicate(true)
	sem_terreno["casas"] = [{"x": 7, "y": 1, "cultura": "", "plantado_em": 0.0}]
	var sozinha := _nova()
	sozinha.carregar(sem_terreno)
	_conferir(sozinha.estado_da_casa(Vector2i(7, 1)) == Farm.Estado.LIVRE, "casa de terreno que o save não lista é ignorada")
	_conferir(sozinha.tiles_colocados == 0, "ignorar a casa não conta como tile colocado")

	# Save com campos faltando carrega com os padrões.
	var vazia := _nova()
	vazia.carregar({})
	_conferir(vazia.moedas == 100 and vazia.gemas == 7, "sem moedas e gemas no save, valem as iniciais")
	_conferir(vazia.nivel == 1 and vazia.xp == 0, "sem nível e XP, começa no nível 1 sem XP")
	_conferir(vazia.vigor(0.0) == 10 and vazia.vigor(12345.0) == 10, "sem Vigor no save, começa cheio")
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
	var vigor_alto := _nova()
	_com_estado(vigor_alto, {"vigor": 999})
	_conferir(vigor_alto.vigor(0.0) == 10, "Vigor acima do máximo no save é limitado ao máximo")
	_com_estado(vigor_alto, {"vigor": -4, "vigor_em": 0.0})
	_conferir(vigor_alto.vigor(0.0) == 0, "Vigor negativo no save vira zero")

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
	var fazenda := _nova({"moedas_iniciais": 1000, "vigor": {"maximo": 12, "segundos_por_ponto": 30, "custo_do_tile": 2, "tiles_gratis": 0}})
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
	_conferir(fazenda.limites_do_mapa() == Rect2i(-3, -2, 35, 34), "o mapa cobre todos os terrenos, comprados ou não")
	_conferir(not fazenda.dentro_da_area(Vector2i(7, 0)) and not fazenda.dentro_da_area(Vector2i(-1, 0)), "antes da compra, as casas do terreno novo estão fora da área")
	_conferir(fazenda.colocar_terra(Vector2i(7, 0), 0.0)["motivo"] == Farm.RECUSA_FORA_DA_AREA, "não dava para colocar tile no terreno ainda não comprado")

	# A curva de custo: moedas_base x fator^n arredondado, Vigor e nível crescendo por compra.
	var custo := fazenda.custo_da_expansao()
	_conferir(int(custo["moedas"]) == 20 and int(custo["vigor"]) == 3 and int(custo["nivel"]) == 2, "primeira expansão: 20 moedas, 3 de Vigor, nível 2")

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
	_conferir(pobre["motivo"] == Farm.RECUSA_SEM_MOEDAS and int(pobre.get("falta", 0)) == 10, "recusa por moedas e diz quanto falta (20 - 10)")
	_com_estado(fazenda, {"moedas": 1000, "vigor": 1, "vigor_em": 0.0})
	var cansada := fazenda.comprar_terreno("leste", 0.0)
	_conferir(cansada["motivo"] == Farm.RECUSA_SEM_VIGOR and int(cansada.get("falta", 0)) == 2, "recusa por Vigor e diz quanto falta (3 - 1)")
	_conferir(_perto(float(cansada.get("espera_s", -1.0)), 60.0), "e quanto esperar (30 s + 30 s)")
	_conferir(fazenda.moedas == 1000 and fazenda.vigor(0.0) == 1 and fazenda.terrenos_do_jogador() == so_inicial, "nenhuma recusa gasta moedas ou Vigor nem entrega terreno")
	_conferir(fazenda.historico.is_empty(), "nenhuma recusa entra no histórico")
	_com_estado(fazenda, {"vigor": 12})

	# Primeira compra: o terreno do leste.
	var compra := fazenda.comprar_terreno("leste", 0.0)
	_conferir(compra["ok"] and int(compra["moedas"]) == 20 and int(compra["vigor"]) == 3, "compra o terreno do leste")
	_conferir(fazenda.moedas == 980, "a compra desconta as moedas")
	_conferir(fazenda.vigor(0.0) == 9, "a compra desconta o Vigor")
	var dois: Array[String] = ["inicial", "leste"]
	_conferir(fazenda.terrenos_do_jogador() == dois, "o terreno comprado entra na lista do jogador")
	var restantes: Array[String] = ["alem", "oeste", "longe", "quina"]
	_conferir(fazenda.terrenos_a_venda() == restantes, "o terreno comprado sai da lista de venda")
	_conferir(fazenda.pode_comprar_terreno("leste")["motivo"] == Farm.RECUSA_TERRENO_JA_COMPRADO, "recusa comprar o mesmo terreno duas vezes")
	_conferir(fazenda.comprar_terreno("leste", 0.0)["motivo"] == Farm.RECUSA_TERRENO_JA_COMPRADO and fazenda.moedas == 980, "e a segunda tentativa não cobra")
	_conferir(fazenda.dentro_da_area(Vector2i(6, 0)) and fazenda.dentro_da_area(Vector2i(8, 5)), "a área cresce com o terreno do leste")
	_conferir(not fazenda.dentro_da_area(Vector2i(9, 0)) and not fazenda.dentro_da_area(Vector2i(7, 6)), "e só com ele")
	_conferir(fazenda.limites_da_area() == Rect2i(0, 0, 9, 6), "os limites da área incluem o terreno comprado")
	_conferir(fazenda.limites_do_mapa() == Rect2i(-3, -2, 35, 34), "os limites do mapa não mudam com a compra")
	_conferir(fazenda.colocar_terra(Vector2i(7, 0), 0.0)["ok"], "agora dá para colocar tile no terreno novo")
	_conferir(fazenda.mover_tile(Vector2i(7, 0), Vector2i(8, 5))["ok"], "e mover tile para dentro dele")
	_conferir(String(fazenda.historico[0]["tipo"]) == Farm.TIPO_EXPANSAO, "a compra entra no histórico")

	# Segunda compra: o terreno de além só encosta no do leste.
	custo = fazenda.custo_da_expansao()
	_conferir(int(custo["moedas"]) == 32 and int(custo["vigor"]) == 8 and int(custo["nivel"]) == 4, "segunda expansão: 20 x 1,58 = 32 moedas, 3 + 5 = 8 de Vigor, nível 4")
	_conferir(fazenda.pode_comprar_terreno("alem")["motivo"] == Farm.RECUSA_NIVEL_BAIXO, "depois de comprar o do leste, o de além é vizinho, mas pede nível 4")
	_conferir(fazenda.vigor(0.0) == 7, "o tile colocado no terreno novo gastou 2 de Vigor (9 - 2)")
	_com_estado(fazenda, {"nivel": 4, "vigor": 12})
	var alem := fazenda.comprar_terreno("alem", 0.0)
	_conferir(alem["ok"], "com nível 4 compra o terreno de além, que encosta no do leste")
	_conferir(fazenda.moedas == 948, "a segunda compra custou 32")
	_conferir(fazenda.vigor(0.0) == 4, "a segunda compra gastou 8 de Vigor (12 - 8)")
	_conferir(fazenda.dentro_da_area(Vector2i(10, 2)) and not fazenda.dentro_da_area(Vector2i(10, 3)), "a área de além tem 3 linhas")

	# Terceira compra: custo de Vigor limitado ao máximo, e coordenadas negativas.
	custo = fazenda.custo_da_expansao()
	_conferir(int(custo["moedas"]) == 50, "terceira expansão: 20 x 1,58^2 = 49,9 arredonda para 50 moedas")
	_conferir(int(custo["vigor"]) == 12, "3 + 2 x 5 = 13 fica limitado ao máximo de 12")
	_conferir(int(custo["nivel"]) == 6, "nível 6 na terceira")
	_com_estado(fazenda, {"nivel": 6})
	var espera := fazenda.pode_comprar_terreno("oeste", 0.0)
	_conferir(espera["motivo"] == Farm.RECUSA_SEM_VIGOR and int(espera.get("falta", 0)) == 8, "com 4 de Vigor faltam 8 para os 12 da terceira")
	_conferir(_perto(float(espera.get("espera_s", -1.0)), 240.0), "e a espera é de 240 s (30 s + 7 x 30 s)")
	_conferir(not fazenda.dentro_da_area(Vector2i(-1, 0)), "antes da compra, coordenada negativa está fora")
	_conferir(fazenda.comprar_terreno("oeste", 240.0)["ok"], "esperando o Vigor, compra o terreno do oeste")
	_conferir(fazenda.moedas == 898 and fazenda.vigor(240.0) == 0, "a terceira gastou 50 moedas e os 12 de Vigor")
	_conferir(fazenda.dentro_da_area(Vector2i(-1, 0)) and fazenda.dentro_da_area(Vector2i(-3, 5)), "a área cresce para coordenadas negativas")
	_conferir(not fazenda.dentro_da_area(Vector2i(-4, 0)) and not fazenda.dentro_da_area(Vector2i(-1, 6)), "e só até onde o terreno vai")
	_com_estado(fazenda, {"vigor": 12})
	_conferir(fazenda.colocar_terra(Vector2i(-2, 3), 240.0)["ok"], "dá para colocar tile em coordenada negativa")
	_conferir(fazenda.estado_da_casa(Vector2i(-2, 3)) == Farm.Estado.TERRA, "e o tile fica lá")
	var quatro: Array[String] = ["inicial", "leste", "alem", "oeste"]
	_conferir(fazenda.terrenos_do_jogador() == quatro, "os terrenos ficam na ordem da compra")
	_conferir(fazenda.limites_da_area() == Rect2i(-3, 0, 15, 6), "os limites da área cobrem leste, além e oeste")
	_conferir(fazenda.pode_comprar_terreno("longe")["motivo"] == Farm.RECUSA_TERRENO_DISTANTE, "o terreno distante continua distante")
	var quina_agora: String = fazenda.pode_comprar_terreno("quina")["motivo"]
	_conferir(quina_agora != Farm.RECUSA_TERRENO_DISTANTE, "o terreno da quina passa a encostar no do oeste depois que ele é comprado")

	# Carregar um save com terrenos mantém a área.
	var recarregada := _nova({"moedas_iniciais": 1000, "vigor": {"maximo": 12, "segundos_por_ponto": 30, "custo_do_tile": 2, "tiles_gratis": 0}})
	recarregada.carregar(_via_json(fazenda.para_dicionario()))
	_conferir(recarregada.terrenos_do_jogador() == quatro and recarregada.dentro_da_area(Vector2i(-2, 3)), "o save carrega os terrenos e as casas deles")
	_conferir(recarregada.estado_da_casa(Vector2i(-2, 3)) == Farm.Estado.TERRA, "e os tiles em coordenadas negativas")
	_conferir(int(recarregada.custo_da_expansao()["moedas"]) == int(fazenda.custo_da_expansao()["moedas"]), "a curva de custo continua de onde parou")

	# O arredondamento é para o mais próximo, não para baixo.
	var curva := _nova({"moedas_iniciais": 1000})
	_com_estado(curva, {"nivel": 10})
	_conferir(int(curva.custo_da_expansao()["moedas"]) == 20, "sem compras, o custo é a base")
	curva.comprar_terreno("leste", 0.0)
	_conferir(int(curva.custo_da_expansao()["moedas"]) == 32, "20 x 1,58 = 31,6 arredonda para 32")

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


func _testar_caminho() -> void:
	var area := Rect2i(0, 0, 6, 6)
	var bloqueadas := {}
	var livre := func(casa: Vector2i) -> bool: return area.has_point(casa) and not bloqueadas.has(casa)

	# Grade livre: vai direto.
	var reto := Caminho.achar(Vector2i(0, 0), Vector2i(3, 0), livre)
	_conferir(reto == [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)], "em grade livre anda em linha reta")
	var diagonal := Caminho.achar(Vector2i(0, 0), Vector2i(3, 3), livre)
	_conferir(diagonal == [Vector2i(0, 0), Vector2i(1, 1), Vector2i(2, 2), Vector2i(3, 3)], "em grade livre vai pela diagonal")
	var misto := Caminho.achar(Vector2i(0, 0), Vector2i(4, 2), livre)
	_conferir(misto.size() == 5 and _caminho_e_valido(misto, Vector2i(0, 0), Vector2i(4, 2), bloqueadas), "diagonal e reta juntas: 4 passos, o menor caminho")
	var volta := Caminho.achar(Vector2i(5, 5), Vector2i(0, 0), livre)
	_conferir(volta.size() == 6 and volta.front() == Vector2i(5, 5) and volta.back() == Vector2i(0, 0), "o caminho de volta tem o mesmo tamanho")
	_conferir(Caminho.achar(Vector2i(2, 2), Vector2i(2, 2), livre) == [Vector2i(2, 2)], "de == ate devolve uma casa só")
	_conferir(Caminho.achar(Vector2i(2, 2), Vector2i(2, 2), func(_c: Vector2i) -> bool: return false) == [Vector2i(2, 2)], "de == ate vale até com tudo bloqueado")

	# Desvia de casas bloqueadas: um muro com uma brecha embaixo.
	for linha in 5:
		bloqueadas[Vector2i(2, linha)] = true
	var desvio := Caminho.achar(Vector2i(0, 2), Vector2i(4, 2), livre)
	_conferir(_caminho_e_valido(desvio, Vector2i(0, 2), Vector2i(4, 2), bloqueadas), "desvia do muro sem pisar em casa bloqueada")
	_conferir(desvio.has(Vector2i(2, 5)), "e passa pela brecha")
	_conferir(desvio.size() > 5, "o desvio é mais longo que o caminho reto")

	# Não corta quina.
	bloqueadas.clear()
	bloqueadas[Vector2i(1, 0)] = true
	bloqueadas[Vector2i(0, 1)] = true
	_conferir(Caminho.achar(Vector2i(0, 0), Vector2i(1, 1), livre).is_empty(), "diagonal entre duas casas bloqueadas não passa")
	bloqueadas.clear()
	bloqueadas[Vector2i(1, 0)] = true
	var quina := Caminho.achar(Vector2i(0, 0), Vector2i(1, 1), livre)
	_conferir(quina == [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)], "com uma casa do lado bloqueada, a diagonal também não corta a quina")

	# As pontas valem mesmo bloqueadas.
	bloqueadas.clear()
	bloqueadas[Vector2i(0, 0)] = true
	bloqueadas[Vector2i(3, 0)] = true
	var pontas := Caminho.achar(Vector2i(0, 0), Vector2i(3, 0), livre)
	_conferir(pontas.size() == 4 and pontas.front() == Vector2i(0, 0) and pontas.back() == Vector2i(3, 0), "início e fim valem mesmo bloqueados")
	_conferir(_caminho_e_valido(pontas, Vector2i(0, 0), Vector2i(3, 0), bloqueadas), "e o meio não pisa em bloqueada")

	# Destino cercado: não há caminho (a área limita a busca).
	bloqueadas.clear()
	for passo in Caminho.VIZINHAS:
		bloqueadas[Vector2i(3, 3) + passo] = true
	_conferir(Caminho.achar(Vector2i(0, 0), Vector2i(3, 3), livre).is_empty(), "destino cercado devolve vazio")
	bloqueadas.erase(Vector2i(3, 4))
	var fresta := Caminho.achar(Vector2i(0, 0), Vector2i(3, 3), livre)
	_conferir(not fresta.is_empty() and _caminho_e_valido(fresta, Vector2i(0, 0), Vector2i(3, 3), bloqueadas), "com uma fresta, o caminho aparece")
	_conferir(fresta[fresta.size() - 2] == Vector2i(3, 4), "e entra pela fresta")
	bloqueadas.clear()
	_conferir(Caminho.achar(Vector2i(0, 0), Vector2i(20, 20), livre).is_empty(), "destino fora da área livre devolve vazio")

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
	var iniciais: Dictionary = economia.get("sementes_iniciais", {})
	var alguma_liberada := false
	for id: String in iniciais:
		if todas.has(id) and int((todas[id] as Dictionary).get("nivel_minimo", 0)) == 1:
			alguma_liberada = true
	_conferir(alguma_liberada, "pelo menos uma cultura da semente inicial é do nível 1")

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
			cabe = cabe and com_deposito.dentro_da_area(Vector2i(x, y))
	_conferir(cabe, "o depósito começa dentro da área inicial")
	_conferir(com_deposito.limites_da_area().get_area() - lugar.get_area() >= 16, "sobra espaço para plantar com o depósito no lugar")
	for id: String in iniciais:
		if todas.has(id):
			var por_tile := int((todas[id] as Dictionary).get("colheita_por_tile", 0))
			_conferir(capacidade >= 4 * por_tile, "o depósito comporta a colheita de 4 tiles de %s" % id)

	# Vigor: dá para pagar um tile e a primeira expansão.
	var vigor: Dictionary = economia.get("vigor", {})
	var expansao: Dictionary = config.get("expansao", {})
	var maximo := int(vigor.get("maximo", 0))
	_conferir(maximo >= int(vigor.get("custo_do_tile", 0)) and maximo > 0, "o Vigor máximo paga um tile")
	_conferir(maximo >= int(expansao.get("vigor_base", 0)), "o Vigor máximo paga a primeira expansão")
	_conferir(float(vigor.get("segundos_por_ponto", 0.0)) > 0.0, "o Vigor regenera")
	_conferir(int(vigor.get("tiles_gratis", 0)) >= 0, "tiles grátis não é negativo")

	# Níveis: a curva sobe e o máximo passa de 1.
	var real := Farm.new(config, todas)
	_conferir(real.nivel_maximo() >= 2, "há mais de um nível")
	_conferir(real.xp_para_subir(2) > real.xp_para_subir(1) and real.xp_para_subir(1) > 0, "cada nível pede mais XP que o anterior")
	_conferir(real.vigor(0.0) == real.vigor_maximo(), "a partida de verdade começa com o Vigor cheio")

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
			var custo_antes := simulada.custo_da_expansao()
			if simulada.comprar_terreno(id, agora)["ok"]:
				custos.append(custo_antes)
				andou = true
	_conferir(simulada.terrenos_a_venda().is_empty(), "todos os terrenos da configuração podem ser comprados")
	_conferir(custos.size() == terrenos.size(), "foram compradas todas as expansões")
	if custos.size() >= 2:
		_conferir(int(custos[1]["moedas"]) > int(custos[0]["moedas"]), "a segunda expansão custa mais moedas que a primeira")
		_conferir(int(custos[1]["vigor"]) >= int(custos[0]["vigor"]) and int(custos[1]["nivel"]) > int(custos[0]["nivel"]), "a segunda expansão pede mais Vigor e nível")
	for custo: Dictionary in custos:
		_conferir(int(custo["vigor"]) <= real.vigor_maximo(), "o Vigor de cada expansão cabe no máximo")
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
			"tamanho": [2, 2],
			"canto_inicial": [4, 0],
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
	_conferir(fazenda.retangulo_do_deposito() == Rect2i(4, 0, 2, 2), "o depósito começa no canto inicial")
	_conferir(fazenda.casa_e_do_deposito(Vector2i(5, 1)), "a casa (5, 1) é do depósito")
	_conferir(not fazenda.casa_e_do_deposito(Vector2i(3, 1)), "a casa (3, 1) não é do depósito")

	# Tile não entra na casa do depósito.
	_conferir(fazenda.pode_colocar_terra(Vector2i(4, 0), 0.0)["motivo"] == Farm.RECUSA_CASA_OCUPADA, "não dá para colocar terra em cima do depósito")
	fazenda.colocar_terra(Vector2i(0, 0), 0.0)
	_conferir(fazenda.pode_mover_tile(Vector2i(0, 0), Vector2i(5, 0))["motivo"] == Farm.RECUSA_CASA_OCUPADA, "não dá para mover um tile para cima do depósito")

	# Mover a construção.
	_conferir(fazenda.pode_mover_deposito(Vector2i(5, 5))["motivo"] == Farm.RECUSA_FORA_DA_AREA, "o depósito não pode sair da área")
	_conferir(fazenda.pode_mover_deposito(Vector2i(0, 0))["motivo"] == Farm.RECUSA_CASA_OCUPADA, "o depósito não pode ficar em cima de um tile")
	_conferir(fazenda.pode_mover_deposito(Vector2i(4, 1))["ok"], "o depósito pode ir para um lugar que cruza o lugar atual")
	_conferir(fazenda.mover_deposito(Vector2i(2, 3))["ok"], "mover o depósito para casas livres funciona")
	_conferir(fazenda.retangulo_do_deposito() == Rect2i(2, 3, 2, 2), "o depósito mudou de lugar")
	_conferir(fazenda.pode_colocar_terra(Vector2i(4, 0), 0.0)["ok"], "o lugar antigo do depósito ficou livre")
	_conferir(fazenda.mover_deposito(Vector2i(0, 0))["ok"] == false and fazenda.retangulo_do_deposito().position == Vector2i(2, 3), "movimento recusado não muda o lugar")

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
	_conferir(copia.nivel_do_deposito == 3 and copia.retangulo_do_deposito() == Rect2i(2, 3, 2, 2), "o save guarda o nível e o lugar do depósito")
	_conferir(_via_json(copia.para_dicionario()) == _via_json(fazenda.para_dicionario()), "o estado com depósito vai e volta igual")

	# Save antigo, sem depósito e com tile no canto inicial: a construção procura lugar livre.
	var velha := _nova(_economia_com_deposito())
	var dados := velha.para_dicionario()
	dados.erase("deposito")
	dados["casas"] = [{"x": 4, "y": 0, "cultura": "", "plantado_em": 0.0}, {"x": 0, "y": 0, "cultura": "", "plantado_em": 0.0}]
	velha.carregar(_via_json(dados))
	_conferir(velha.casas_com_terra().size() == 2, "o save antigo mantém os tiles")
	var achado := velha.retangulo_do_deposito()
	var livre := true
	for x in range(achado.position.x, achado.end.x):
		for y in range(achado.position.y, achado.end.y):
			livre = livre and velha.dentro_da_area(Vector2i(x, y)) and velha.estado_da_casa(Vector2i(x, y)) == Farm.Estado.LIVRE
	_conferir(livre, "no save antigo o depósito vai para casas livres")
	_conferir(velha.nivel_do_deposito == 1, "no save antigo o depósito começa no nível 1")


func _testar_vigor_desligado() -> void:
	var fazenda := _nova({"vigor": {"ativo": false, "maximo": 10, "segundos_por_ponto": 30, "custo_do_tile": 2, "tiles_gratis": 0}})
	_conferir(not fazenda.vigor_ativo(), "Vigor desligado pela chave")
	_conferir(fazenda.custo_do_proximo_tile() == 0, "com o Vigor desligado o tile não custa Vigor")
	for i in 8:
		fazenda.colocar_terra(Vector2i(i % 6, i / 6), float(i))
	_conferir(fazenda.casas_com_terra().size() == 8, "com o Vigor desligado dá para colocar tiles sem esperar")
	_conferir(int(fazenda.custo_da_expansao()["vigor"]) == 0, "com o Vigor desligado a expansão não custa Vigor")
	_conferir(_nova().vigor_ativo(), "sem a chave, o Vigor continua ligado")


func _testar_textos() -> void:
	var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/textos.json"))
	_conferir(typeof(dados) == TYPE_DICTIONARY and not (dados as Dictionary).is_empty(), "textos.json abre")
	_conferir(Textos.tem("recusas.fora_da_area"), "Textos.tem acha chave existente")
	_conferir(not Textos.tem("nao.existe"), "Textos.tem recusa chave inexistente")
	_conferir(Textos.t("recusas.fora_da_area") == "Fora da área jogável.", "Textos.t devolve o texto")
	_conferir(Textos.t("formas.moeda_varias", 3) == "3 moedas", "Textos.t aplica um valor")
	_conferir(Textos.t("avisos.vendeu", [2, "1 moeda"]) == "Vendeu 2 por 1 moeda.", "Textos.t aplica vários valores")
	_conferir(Textos.t("nao.existe") == "nao.existe", "chave inexistente devolve a própria chave")
