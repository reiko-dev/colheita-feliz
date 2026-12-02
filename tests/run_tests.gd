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
