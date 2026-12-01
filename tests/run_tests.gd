extends SceneTree
## Testes das regras puras (core/) e dos dados (data/), sem abrir janela.
##
## Uso, depois de importar o projeto uma vez:
##   godot --headless --path . -s tests/run_tests.gd
## Sai com código 1 se alguma verificação falhar.

const CAMINHO_CULTURAS := "res://data/culturas.json"

var _total := 0
var _falhas := 0


func _init() -> void:
	_testar_progresso()
	_testar_fases()
	_testar_dados()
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
		if fases.size() >= 1:
			_conferir(_perto(float((fases[0] as Dictionary).get("inicio", -1.0)), 0.0), "%s começa na fase 0.0" % id)
