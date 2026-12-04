class_name Missoes
extends RefCounted
## Regras puras das missões: em que período um instante cai e quais missões
## cada período tem. Sem relógio, sem cena e sem sorteio: o mesmo período dá
## sempre as mesmas missões, aqui e no servidor (privado.gerar_missoes).
##
## Os modelos ficam em data/missoes.json. Cada número de um modelo é um par
## [base, por_nivel]: o valor é `base + por_nivel * (nivel - 1)`, com o nível
## que o jogador tinha quando o período começou para ele.

const DIARIA := "diaria"
const SEMANAL := "semanal"
const MENSAL := "mensal"
const TIPOS: Array[String] = [DIARIA, SEMANAL, MENSAL]
const DIA := 86400


## Número do período em que `agora` cai e o instante em que ele acaba:
## {"numero", "fim"}. O dia vira à meia-noite do fuso do jogo
## (`deslocamento_h` horas em relação ao UTC), a semana vira de domingo para
## segunda e o mês no dia 1.
static func periodo(tipo: String, agora: float, deslocamento_h: int) -> Dictionary:
	var desloc := deslocamento_h * 3600
	var hora_local := floori(agora) + desloc
	var dia := floori(float(hora_local) / DIA)
	match tipo:
		SEMANAL:
			# O dia 0 (1/1/1970) foi uma quinta: somar 3 leva a virada para a segunda.
			var semana := floori(float(dia + 3) / 7.0)
			return {"numero": semana, "fim": float(((semana + 1) * 7 - 3) * DIA - desloc)}
		MENSAL:
			var data := Time.get_datetime_dict_from_unix_time(hora_local)
			var ano := int(data["year"])
			var mes := int(data["month"])
			var seguinte := {"year": ano + (1 if mes == 12 else 0), "month": 1 if mes == 12 else mes + 1, "day": 1, "hour": 0, "minute": 0, "second": 0}
			return {"numero": ano * 12 + mes - 1, "fim": float(Time.get_unix_time_from_datetime_dict(seguinte) - desloc)}
	return {"numero": dia, "fim": float((dia + 1) * DIA - desloc)}


## Valor de um par [base, por_nivel] no nível dado.
static func valor(par: Variant, nivel: int) -> int:
	if typeof(par) != TYPE_ARRAY or (par as Array).is_empty():
		return 0
	var base := int(par[0])
	var por_nivel := int(par[1]) if (par as Array).size() > 1 else 0
	return maxi(0, base + por_nivel * (maxi(1, nivel) - 1))


## As missões do período `numero`. `config` é a parte do tipo em
## data/missoes.json ({"quantidade", "modelos"}). `estatistica` devolve o
## valor atual de uma estatística da fazenda: fica guardado como "inicio", e o
## progresso é o quanto ela subiu desde então.
static func gerar(config: Dictionary, numero: int, nivel: int, estatistica: Callable) -> Array:
	var elegiveis: Array = []
	var modelos: Variant = config.get("modelos", [])
	if typeof(modelos) == TYPE_ARRAY:
		for modelo: Variant in modelos:
			if typeof(modelo) == TYPE_DICTIONARY and int(modelo.get("nivel_minimo", 1)) <= nivel:
				elegiveis.append(modelo)
	var lista: Array = []
	var quantas := mini(int(config.get("quantidade", 0)), elegiveis.size())
	for i in quantas:
		var modelo: Dictionary = elegiveis[posmod(numero * quantas + i, elegiveis.size())]
		var nome := String(modelo.get("estatistica", ""))
		lista.append({
			"id": String(modelo.get("id", "")),
			"estatistica": nome,
			"alvo": maxi(1, valor(modelo.get("alvo"), nivel)),
			"inicio": int(estatistica.call(nome)),
			"moedas": valor(modelo.get("moedas"), nivel),
			"xp": valor(modelo.get("xp"), nivel),
			"resgatada": false,
		})
	return lista
