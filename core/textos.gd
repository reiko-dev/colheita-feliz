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


## Número abreviado com K, M e B, para onde o espaço é curto (o XP do nível):
## 333 fica "333", 1.500 vira "1,5K", 2.000 "2K", 2.340.000 "2,3M" e
## 1.000.000.000 "1B". Corta para baixo, para nunca mostrar mais do que há.
static func numero_abreviado(valor: int) -> String:
	var absoluto := absi(valor)
	var sinal := "-" if valor < 0 else ""
	for faixa: Array in [[1000000000, "B"], [1000000, "M"], [1000, "K"]]:
		var base: int = faixa[0]
		if absoluto >= base:
			@warning_ignore("integer_division")
			var decimos := absoluto / (base / 10)
			@warning_ignore("integer_division")
			var inteiro := decimos / 10
			var resto := decimos % 10
			if resto == 0 or inteiro >= 100:
				return "%s%d%s" % [sinal, inteiro, faixa[1]]
			return "%s%d,%d%s" % [sinal, inteiro, resto, faixa[1]]
	return sinal + str(absoluto)


## Quanto falta, em no máximo três unidades (Vitor, 2026-12-14): até 59 s só
## segundos ("45 s"); até 59 min, minutos e segundos ("12 min 40 s"); até
## 23 h, horas e minutos ("2 h 30 min"); daí em diante dias, horas e minutos
## ("1 dia 4 h 12 min"). Corta o que sobra para baixo, como no exemplo dele
## (2 h 30 min 6 s fica "2 h 30 min"), e a parte zerada some ("2 h", "3 dias
## 5 min"). Nunca mostra "0 s" enquanto ainda falta alguma coisa.
static func tempo_restante(segundos: float) -> String:
	var total := floori(maxf(segundos, 0.0))
	if total < 60:
		return t("formas.segundos", maxi(1, total) if segundos > 0.0 else 0)
	@warning_ignore("integer_division")
	var dias := total / 86400
	@warning_ignore("integer_division")
	var horas := (total % 86400) / 3600
	@warning_ignore("integer_division")
	var minutos := (total % 3600) / 60
	var segs := total % 60
	var partes: Array[String] = []
	if dias > 0:
		partes.append(t("formas.dia_um") if dias == 1 else t("formas.dias", dias))
		if horas > 0:
			partes.append(t("formas.horas", horas))
		if minutos > 0:
			partes.append(t("formas.minutos_curto", minutos))
	elif horas > 0:
		partes.append(t("formas.horas", horas))
		if minutos > 0:
			partes.append(t("formas.minutos_curto", minutos))
	else:
		partes.append(t("formas.minutos_curto", minutos))
		if segs > 0:
			partes.append(t("formas.segundos", segs))
	return " ".join(partes)


## "Colher hoje às 18:40", "Colher amanhã às 08:40" ou "Colher em 16/12 às
## 08:40" para o instante
## `momento` (Unix, segundos), no fuso do aparelho. `agora` também em Unix.
static func quando_fica_pronta(momento: float, agora: float) -> String:
	var fuso := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var alvo := Time.get_datetime_dict_from_unix_time(int(momento) + fuso)
	var hora := "%02d:%02d" % [int(alvo["hour"]), int(alvo["minute"])]
	@warning_ignore("integer_division")
	var dia_alvo := (int(momento) + fuso) / 86400
	@warning_ignore("integer_division")
	var dia_hoje := (int(agora) + fuso) / 86400
	if dia_alvo == dia_hoje:
		return t("acoes.detalhes.colher_hoje", hora)
	if dia_alvo == dia_hoje + 1:
		return t("acoes.detalhes.colher_amanha", hora)
	return t("acoes.detalhes.colher_dia", ["%02d/%02d" % [int(alvo["day"]), int(alvo["month"])], hora])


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
