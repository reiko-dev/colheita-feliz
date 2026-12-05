class_name Textos
extends RefCounted
## Todos os textos que o jogador vê, lidos de data/textos.json.
##
## A chave usa pontos para as seções: "hud.dica.escolha_a_terra" é o texto
## "escolha_a_terra" dentro de "dica", dentro de "hud". O arquivo é lido uma
## vez só. Os textos que levam números ou nomes continuam com %d e %s, e
## `valores` entra pelo operador % do GDScript, na ordem em que aparecem.

const CAMINHO := "res://data/textos.json"

static var _dados: Dictionary = {}
static var _carregado := false
## Chaves que já geraram aviso, para avisar uma vez só por chave.
static var _avisadas: Dictionary = {}


## Texto da chave, com `valores` aplicados se vierem. Chave que não existe
## devolve a própria chave (e avisa uma vez).
static func t(chave: String, valores: Variant = null) -> String:
	var texto: Variant = _buscar(chave)
	if typeof(texto) != TYPE_STRING:
		if not _avisadas.has(chave):
			_avisadas[chave] = true
			push_warning("Textos: chave sem texto: %s" % chave)
		return chave
	if valores == null:
		return String(texto)
	return String(texto) % valores


## Verdadeiro se a chave existe e é um texto.
## Número para o saldo do HUD, curto o bastante para a pílula: "12.345",
## "999.999", "1,25 mi", "3.400 mi".
static func numero_curto(valor: int) -> String:
	if absi(valor) < 1000000:
		return _com_pontos(valor)
	var milhoes := float(valor) / 1000000.0
	if absf(milhoes) >= 100.0:
		return _com_pontos(int(milhoes)) + " mi"
	return ("%.2f" % (floorf(milhoes * 100.0) / 100.0)).replace(".", ",") + " mi"


static func _com_pontos(valor: int) -> String:
	var digitos := str(absi(valor))
	var partes: PackedStringArray = []
	while digitos.length() > 3:
		partes.insert(0, digitos.substr(digitos.length() - 3))
		digitos = digitos.substr(0, digitos.length() - 3)
	partes.insert(0, digitos)
	return ("-" if valor < 0 else "") + ".".join(partes)


static func tem(chave: String) -> bool:
	return typeof(_buscar(chave)) == TYPE_STRING


static func _carregar() -> void:
	if _carregado:
		return
	_carregado = true
	var lido: Variant = JSON.parse_string(FileAccess.get_file_as_string(CAMINHO))
	if typeof(lido) == TYPE_DICTIONARY:
		_dados = lido
	else:
		push_error("Não consegui ler %s" % CAMINHO)


## Desce pelas seções até a chave. Nulo se o caminho não existe.
static func _buscar(chave: String) -> Variant:
	_carregar()
	var atual: Variant = _dados
	for parte in chave.split("."):
		if typeof(atual) != TYPE_DICTIONARY or not (atual as Dictionary).has(parte):
			return null
		atual = (atual as Dictionary)[parte]
	return atual
