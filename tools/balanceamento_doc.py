"""O texto de docs/BALANCEAMENTO.md. Chamado por tools/balanceamento.py."""

from __future__ import annotations

import balanceamento as bal
import economia as eco

PERFIS_DA_TABELA = ("casual", "engajado", "pagante", "baleia", "anuncios")
ESTAGIOS_COMPRADOS = ("vizinhos", "sitio", "propriedade", "fazenda")


def dia(valor: int | None) -> str:
    return "depois de 2 anos" if valor is None else f"dia {valor + 1}"


def n(valor: float) -> str:
    return eco.numero(valor)


def d1(valor: float) -> str:
    return bal.decimal(valor, 1)


def d2(valor: float) -> str:
    return bal.decimal(valor, 2)


def gemas_do_mes(valor: float) -> str:
    if valor == 0:
        return ""
    return n(valor) if abs(valor) >= 1000 else d1(valor)


def itens_em_texto(itens: dict) -> str:
    partes = []
    if itens.get("moedas"):
        partes.append(f"{n(itens['moedas'])} Moedinhas")
    if itens.get("gemas"):
        partes.append(f"{itens['gemas']} Gemas" if itens["gemas"] != 1 else "1 Gema")
    if itens.get("xp"):
        partes.append(f"{n(itens['xp'])} XP")
    if itens.get("sementes_da_melhor"):
        quantas = itens["sementes_da_melhor"]
        partes.append(f"{quantas} sementes da melhor cultura liberada" if quantas != 1 else "1 semente da melhor cultura liberada")
    for objeto, quantos in itens.get("objetos", {}).items():
        partes.append(f"{quantos} x {objeto}")
    if itens.get("titulo"):
        partes.append(f"título \"{itens['titulo']}\"")
    return ", ".join(partes)


def gema_em_reais(cfg: bal.Config) -> tuple[float, float]:
    """Preço de uma Gema, em centavos, no pacote mais caro e no mais barato por Gema."""
    precos = [int(p["preco_centavos"]) / int(p["gemas"]) for p in cfg.mon["pagamentos"]["pacotes"].values() if not p.get("uma_vez")]
    return max(precos), min(precos)


def montar(cfg: bal.Config) -> str:
    T = eco.tabela
    jogo, culturas, construcoes = cfg.jogo, cfg.culturas, cfg.construcoes
    sim = {id_: bal.simular(cfg, id_) for id_ in bal.PERFIS}
    eng, cas = sim["engajado"], sim["casual"]
    partes: list[str] = []
    P = partes.append

    P("# Balanceamento da economia\n")
    P("Este arquivo é gerado por `python3 tools/balanceamento.py` a partir de `data/`. Não edite à mão: mude os números em `data/`, "
      "rode `python3 tools/economia.py`, `python3 tools/balanceamento.py` e `python3 tools/publicar_config.py`, e confira as tabelas daqui. "
      "A lista de todos os números está em `docs/ECONOMIA.md`; aqui fica o porquê deles e o que a simulação diz.\n")

    # ------------------------------------------------------------------
    P("## Resumo\n")
    P("Antes deste balanceamento os números tinham sido escolhidos só para cada fase funcionar. Simulando o jogo inteiro com eles, "
      "quem jogava 5 vezes por dia comprava o território todo no 2º dia e chegava ao nível 40 no 4º; quem jogava 2 vezes por dia "
      "terminava tudo em uma semana e meia. O jogo acabava antes da primeira Season.\n")
    fim_eng, fim_cas = eng.estagio_em.get("fazenda"), cas.estagio_em.get("fazenda")
    P("Com os números de agora:\n")
    P(f"- O jogador engajado completa o território em {bal.duracao_em_dias(fim_eng)} e chega ao nível 40 em {bal.duracao_em_dias(eng.subiu_em.get(40))}.")
    P(f"- O jogador casual completa o território em {bal.duracao_em_dias(fim_cas)} e chega ao nível 20 em {bal.duracao_em_dias(cas.subiu_em.get(20))}.")
    pag, bale, mar = sim["pagante"], sim["baleia"], sim["anuncios"]
    P(f"- Pagar não é preciso para nada: tudo o que existe no jogo se compra com Moedinhas. O pagante completa o território no {dia(pag.estagio_em.get('fazenda'))}, "
      f"contra o {dia(fim_eng)} de quem joga igual sem pagar.")
    P(f"- A roleta de anúncio não quebra a economia: quem vê todos os anúncios que o limite deixa, todos os dias, completa o território no {dia(mar.estagio_em.get('fazenda'))}. "
      "O que ela dá de verdade são Gemas, em quantidade pequena.")
    P("- A roleta de Gemas tem um giro grátis por dia e giros pagos com preço que sobe a cada giro do dia. Os primeiros giros são baratos; do oitavo em diante o preço dobra a cada giro.")
    P("- Os testes de regra não dependem mais dos números de `data/`: eles rodam com uma configuração congelada (`supabase/tests/apoio/config_dos_testes.sql`).\n")

    # ------------------------------------------------------------------
    P("## Como a simulação funciona\n")
    P("A simulação joga por sessão, durante dois anos. Em cada sessão o jogador colhe o que deixou plantado, vende, compra o que o dinheiro deixa "
      "(ferramentas, construções, celeiro e terra, nessa ordem), gira culturas curtas enquanto sobra tempo e, antes de sair, planta a cultura de maior lucro "
      "que fica pronta até a sessão seguinte. Cada canteiro custa o tempo de plantar e de colher de `data/jogo.json`, mais a caminhada e as idas ao celeiro para vender. "
      f"De cada sessão, {int(bal.APROVEITAMENTO * 100)}% do tempo vira ação na fazenda. Prêmios de sorteio entram pelo valor esperado.\n")
    linhas = [[p["nome"], p["descricao"]] for p in (bal.PERFIS[id_] for id_ in PERFIS_DA_TABELA)]
    P(T(["Perfil", "Como joga"], linhas))
    P("\nO que a simulação não conta: decorações (são gasto por gosto), presentes e rega de amigos (adiantam pouco), e o tempo que o jogador perde por distração. "
      "Ela também joga sempre do melhor jeito, então um jogador de verdade tende a ficar um pouco atrás dela.\n")

    # ------------------------------------------------------------------
    P("## Marcos de cada perfil\n")
    P("Dia em que cada perfil chega a cada ponto, contando do primeiro dia de jogo.\n")
    cab = ["Marco"] + [bal.PERFIS[id_]["nome"] for id_ in PERFIS_DA_TABELA]
    linhas = []
    for nivel in bal.MARCOS_DE_NIVEL:
        libera = [str(d["nome"]) for d in culturas.values() if int(d["nivel_minimo"]) == nivel]
        libera += [str(e["nome"]) for e in jogo["territorio"]["estagios"] if int(e["nivel_minimo"]) == nivel]
        rotulo = f"Nível {nivel}" + (f" (libera {', '.join(libera)})" if libera else "")
        linhas.append([rotulo] + [dia(sim[id_].subiu_em.get(nivel)) for id_ in PERFIS_DA_TABELA])
    nomes_dos_estagios = {str(e["id"]): str(e["nome"]) for e in jogo["territorio"]["estagios"]}
    for estagio in ESTAGIOS_COMPRADOS:
        linhas.append([f"{nomes_dos_estagios[estagio]} completo"] + [dia(sim[id_].estagio_em.get(estagio)) for id_ in PERFIS_DA_TABELA])
    P(T(cab, linhas))
    P("\nComo cada perfil está em alguns dias:\n")
    linhas = []
    for id_ in ("casual", "engajado"):
        for marca in (0, 2, 6, 13, 29, 59, 89, 179, 359):
            reg = sim[id_].diario[marca]
            linhas.append([bal.PERFIS[id_]["nome"], str(marca + 1), str(reg["nivel"]), str(reg["casas"]), str(reg["celeiro"]), n(reg["renda"]), n(reg["xp"])])
    P(T(["Perfil", "Dia", "Nível", "Casas", "Celeiro", "Lucro do dia", "XP do dia"], linhas))
    teto = int(bal.PERFIS["casual"]["duracao_s"] * bal.APROVEITAMENTO / (cas.t_plantar() + cas.t_colher()))
    P(f"\nO lucro do casual para de crescer perto de {n(teto)} canteiros: é o que cabe colher e replantar em uma sessão de {bal.PERFIS['casual']['duracao_s'] // 60} minutos, já com as quatro ferramentas. "
      "Para ele, a terra além disso é espaço para decorar. Isso vem do tempo das ações, não dos preços.\n")

    # ------------------------------------------------------------------
    P("## Metas que os números perseguem\n")
    P(T(["Meta", "Resultado"], [
        ["Nível 5 em cerca de 30 minutos de jogo sem parar", "ver \"Jogador novo até o nível 5\" em `docs/ECONOMIA.md`"],
        ["Primeiro bloco de terra na primeira sessão", f"custa {n(eco.preco_do_bloco(jogo, 0, 18))} Moedinhas"],
        ["Quintais vizinhos completos na primeira semana do engajado", dia(eng.estagio_em.get("vizinhos"))],
        ["Pequeno sítio completo em cerca de duas semanas do engajado", dia(eng.estagio_em.get("sitio"))],
        ["Território inteiro em 4 a 6 meses do engajado", dia(fim_eng)],
        ["Território inteiro em cerca de um ano do casual", dia(fim_cas)],
        ["O nível nunca trava a compra de terra por muito tempo", "cada estágio é liberado antes de o anterior estar completo, nos dois perfis"],
        ["Nível 40 depois do território, para sobrar objetivo", f"engajado: {dia(eng.subiu_em.get(40))}; casual: {dia(cas.subiu_em.get(40))}"],
        ["Pagar adianta pouco e nunca é preciso", f"pagante {dia(pag.estagio_em.get('fazenda'))}, baleia {dia(bale.estagio_em.get('fazenda'))}, engajado {dia(fim_eng)}"],
    ]))
    P("")

    # ------------------------------------------------------------------
    P("## Culturas\n")
    P("O lucro por canteiro cresce com o tempo da cultura, mas menos que o tempo: nas culturas de 15 minutos para cima, dobrar o tempo rende de 50% a 60% a mais. "
      "Assim quem volta mais vezes ganha mais por dia, e quem volta poucas vezes não fica para trás por muito. "
      "A semente custa perto de metade do que a colheita rende, então uma colheita quase dobra o dinheiro posto nela.\n")
    linhas = []
    for id_, d in culturas.items():
        t = float(d["tempo_crescimento_s"])
        receita = int(d["colheita_por_tile"]) * int(d["preco_venda"])
        lucro = receita - int(d["preco_semente"])
        linhas.append([str(d["nome"]), str(int(d["nivel_minimo"])), eco.tempo(t), str(int(d["preco_semente"])), str(receita), str(lucro),
                       n(lucro * 3600.0 / t), str(int(d["xp"])), n(int(d["xp"]) * 3600.0 / t)])
    P(T(["Cultura", "Nível", "Tempo", "Semente", "Venda do canteiro", "Lucro", "Lucro por hora", "XP", "XP por hora"], linhas))

    def por_dia(perfil: str, chave: str) -> tuple[float, list[str]]:
        """Soma por canteiro e por dia, com todas as culturas liberadas."""
        horas = sorted(bal.PERFIS[perfil]["sessoes"])
        total, usadas = 0.0, []
        for i, hora in enumerate(horas):
            intervalo = ((horas[(i + 1) % len(horas)] - hora) % 24 or 24) * 3600.0 - bal.PERFIS[perfil]["duracao_s"]
            cabem = [c for c, d in culturas.items() if float(d["tempo_crescimento_s"]) <= intervalo]
            melhor = max(cabem, key=lambda c: int(culturas[c]["colheita_por_tile"]) * int(culturas[c]["preco_venda"]) - int(culturas[c]["preco_semente"]))
            d = culturas[melhor]
            total += (int(d["colheita_por_tile"]) * int(d["preco_venda"]) - int(d["preco_semente"])) if chave == "lucro" else int(d["xp"])
            usadas.append(str(d["nome"]))
        return total, usadas

    lucro_e, usadas_e = por_dia("engajado", "lucro")
    lucro_c, usadas_c = por_dia("casual", "lucro")
    xp_e, _ = por_dia("engajado", "xp")
    xp_c, _ = por_dia("casual", "xp")
    P(f"\nCom todas as culturas liberadas, um canteiro rende por dia {n(lucro_e)} Moedinhas e {n(xp_e)} XP para o engajado ({', '.join(usadas_e)}) "
      f"e {n(lucro_c)} Moedinhas e {n(xp_c)} XP para o casual ({', '.join(usadas_c)}). O engajado ganha {d1(lucro_e / lucro_c)} vez o que o casual ganha por canteiro, "
      "jogando 2,5 vezes mais sessões.\n")
    P("O XP cresce bem menos que o lucro com o tempo da cultura. O motivo é a conta do nível: o XP do dia já cresce sozinho com o número de canteiros, "
      "e se também crescesse muito com a cultura os últimos níveis sairiam em poucos dias.\n")
    P("As culturas longas foram espalhadas até o nível 15 para o jogador ter o que liberar por mais tempo. Depois do nível 15 só os estágios de território pedem nível.\n")

    # ------------------------------------------------------------------
    P("## Níveis\n")
    niveis = jogo["economia"]["niveis"]
    P(f"XP para passar do nível n ao seguinte: `{niveis['xp_base']} x n^{niveis['expoente']:g}`. Com expoente inteiro a conta dá o mesmo número no aparelho e no servidor, sem depender de arredondamento.\n")
    linhas = []
    acumulado = 0
    alvo = {n_: None for n_ in (2, 3, 4, 5, 6, 7, 9, 10, 12, 15, 20, 25, 30, 35, 40)}
    for nivel in range(1, int(niveis["nivel_maximo"])):
        acumulado += eco.xp_para_subir(jogo, nivel)
        if nivel + 1 in alvo:
            linhas.append([str(nivel + 1), n(eco.xp_para_subir(jogo, nivel)), n(acumulado), dia(eng.subiu_em.get(nivel + 1)), dia(cas.subiu_em.get(nivel + 1))])
    P(T(["Nível", "XP do último degrau", "XP acumulado", "Engajado", "Casual"], linhas))
    P("\nA curva antiga (`120 x n^1.8`) pedia 1,3 milhão de XP até o nível 40, e um engajado com a fazenda grande fazia isso em poucos dias. "
      "A nova começa mais leve (o nível 2 sai no primeiro minuto de jogo) e termina bem mais pesada.\n")

    # ------------------------------------------------------------------
    P("## Moedinhas por hora e por dia, por nível\n")
    P("\"Jogando sem parar\" é o melhor que dá para tirar girando uma cultura sem sair do jogo, com os canteiros que o engajado tem ao chegar no nível e as ferramentas já liberadas. "
      "As duas últimas colunas são o lucro do dia inteiro de cada perfil no dia em que chega ao nível; como o engajado passa do nível 1 ao 6 no primeiro dia, essas linhas repetem o mesmo dia.\n")
    linhas = []
    for nivel in (1, 2, 3, 4, 5, 6, 7, 9, 12, 15, 20, 25, 30, 40):
        quando = eng.subiu_em.get(nivel)
        if quando is None:
            continue
        canteiros = eng.diario[max(0, quando - 1)]["canteiros"] if quando > 0 else eng.diario[0]["canteiros"] if nivel > 3 else 32
        ferramentas = {f for f, d in construcoes["ferramentas"].items() if int(d.get("nivel_minimo", 1)) <= nivel}
        modelo = bal.Jogador(cfg, bal.PERFIS["engajado"])
        modelo.nivel = nivel
        modelo.ferramentas = ferramentas
        modelo.celeiro = eng.diario[quando]["celeiro"] - 1
        ciclo = modelo.t_plantar() + modelo.t_colher()
        melhor = max(modelo.liberadas(), key=lambda c: min(canteiros / max(modelo.tempo_de(c), 1.0), 1.0 / ciclo) * modelo.lucro(c))
        por_hora = min(canteiros / max(modelo.tempo_de(melhor), 1.0), 1.0 / ciclo) * modelo.lucro(melhor) * 3600.0
        quando_c = cas.subiu_em.get(nivel)
        linhas.append([str(nivel), str(canteiros), str(culturas[melhor]["nome"]), n(por_hora), n(eng.diario[quando]["renda"]),
                       n(cas.diario[quando_c]["renda"]) if quando_c is not None else ""])
    P(T(["Nível", "Canteiros do engajado", "Melhor cultura para girar", "Moedinhas por hora jogando sem parar", "Lucro do dia, engajado", "Lucro do dia, casual"], linhas))
    P("")

    # ------------------------------------------------------------------
    P("## Para onde vão as Moedinhas\n")
    casa = jogo["territorio"]["casa"]
    P(f"O território é o grande destino do dinheiro. Preço da próxima casa para quem já comprou k: `{casa['moedas_base']} x (1 + k/{casa['escala']})^{casa['expoente']}`. "
      "A curva é íngreme de propósito: o lucro do dia cresce com os canteiros e com as culturas novas, e a terra precisa acompanhar para cada estágio durar mais que o anterior.\n")
    linhas = []
    compradas = 0
    total_terra = 0
    inicio = {"vizinhos": 0}
    for indice, estagio in enumerate(jogo["territorio"]["estagios"][1:], start=1):
        casas = sum(int(b["colunas"]) * int(b["linhas"]) for b in jogo["expansao"]["terrenos"] if eco.estagio_do_bloco(jogo, b) == indice)
        soma = sum(eco.preco_da_casa(jogo, compradas + i) for i in range(casas))
        id_ = str(estagio["id"])
        anterior = ESTAGIOS_COMPRADOS[ESTAGIOS_COMPRADOS.index(id_) - 1] if id_ != "vizinhos" else None
        def dias(j: bal.Jogador) -> str:
            fim = j.estagio_em.get(id_)
            comeco = j.estagio_em.get(anterior, 0) if anterior else 0
            return "" if fim is None else str(fim - comeco + (1 if anterior is None else 0))
        linhas.append([str(estagio["nome"]), str(int(estagio["nivel_minimo"])), str(casas), n(eco.preco_da_casa(jogo, compradas)),
                       n(eco.preco_da_casa(jogo, compradas + casas - 1)), n(soma), dias(eng), dias(cas)])
        compradas += casas
        total_terra += soma
    P(T(["Estágio", "Nível", "Casas", "Primeira casa", "Última casa", "Soma das casas", "Dias do engajado", "Dias do casual"], linhas))
    P(f"\nSoma de todas as casas: {n(total_terra)} Moedinhas (o bloco inteiro sai {jogo['territorio']['desconto_do_bloco_pct']}% mais barato).\n")
    celeiro = sum(int(d["moedas"]) for d in jogo["economia"]["deposito"]["niveis"])
    ferramentas = sum(int(d["moedas"]) for d in construcoes["ferramentas"].values())
    obras = sum(eco.custo_total_do_objeto(d, construcoes) * int(d.get("limite", 1)) for d in construcoes["objetos"].values() if d.get("tipo") == "construcao")
    enfeites = sum(int(d["moedas"]) * int(d.get("limite", 1)) for d in construcoes["objetos"].values() if d.get("tipo") not in ("construcao", "animal"))
    animais = sum(int(d["moedas"]) * int(d.get("limite", 1)) for d in construcoes["objetos"].values() if d.get("tipo") == "animal")
    animais_gemas = sum(int(d.get("gemas", 0)) * int(d.get("limite", 1)) for d in construcoes["objetos"].values() if d.get("tipo") == "animal")
    P(T(["Destino", "Total", "Quando pesa"], [
        ["Território", n(total_terra), "do primeiro dia ao fim"],
        ["Celeiro, do nível 2 ao 10", n(celeiro), "cada nível custa perto de um dia de lucro da fase em que faz falta"],
        ["Ferramentas (as 4)", n(ferramentas), "primeiro e segundo dia"],
        ["Construções (banca, poço e 2 galinheiros)", n(obras), "primeira semana"],
        ["Decorações, comprando o limite de todas", n(enfeites), "quando o jogador quiser"],
        ["Animais pagos em moedas, comprando o limite", n(animais), f"depois do nível 9; os outros custam {n(animais_gemas)} Gemas no total, e o simulador não compra animais"],
    ]))
    P("\nA banca dá 10% a mais em toda venda para sempre, por isso deixou de custar o mesmo que uma decoração. "
      "O ovo do galinheiro passou a valer 40 Moedinhas: no começo um galinheiro cheio é um bom dinheiro, e depois vira detalhe, porque o valor do ovo não cresce com o nível.\n")

    # ------------------------------------------------------------------
    P("## Missões e conquistas\n")
    P("A recompensa de cada missão é `base + por_nivel x (nível - 1)`. Como o lucro do dia cresce bem mais rápido que o nível, a parte das missões no dinheiro do jogador cai com o tempo:\n")
    linhas = []
    for id_ in ("casual", "engajado"):
        for marca in (0, 6, 29, 89, 179):
            reg = sim[id_].diario[marca]
            modelo = bal.Jogador(cfg, bal.PERFIS[id_])
            modelo.nivel = reg["nivel"]
            moedas, xp, _ = modelo.missoes_do_periodo("diaria")
            linhas.append([bal.PERFIS[id_]["nome"], str(marca + 1), str(reg["nivel"]), n(moedas), f"{d1(100.0 * moedas / max(1.0, reg['renda']))}%", n(xp), f"{d1(100.0 * xp / max(1.0, reg['xp']))}%"])
    P(T(["Perfil", "Dia", "Nível", "Moedinhas das diárias", "Parte do lucro do dia", "XP das diárias", "Parte do XP do dia"], linhas))
    P("\nPor isso o peso das missões foi posto nos pontos da Season (ver abaixo), que são o que move o passe. "
      "Os alvos também sobem com o nível, para a missão continuar pedindo alguma coisa de quem tem a fazenda grande. "
      "As conquistas ganharam um último marco cada (100.000 colheitas, 1 bilhão em vendas, nível 40, 1.000 missões) e prêmios na escala nova.\n")

    # ------------------------------------------------------------------
    P("## Gemas\n")
    caro, barato = gema_em_reais(cfg)
    P(f"Uma Gema custa de {bal.reais(barato)} a {bal.reais(caro)}, conforme o pacote. As Gemas compram o passe premium ({cfg.season['passe']['preco_premium_gemas']} Gemas), giros da roleta de Gemas e os cavalos tordilho, pampa e garanhão (como na Mini Fazenda, só o cavalo marrom saía por moedas). "
      "Nada disso dá ponto de Season.\n")
    P("Média por mês no primeiro ano de cada perfil (negativo é gasto):\n")
    origens = ["vendas", "roleta de anúncio", "roleta de Gemas", "passe gratuito", "passe premium (prêmios)", "fim da Season", "assinatura", "compradas", "passe premium", "giros pagos"]
    ano = {id_: bal.simular(cfg, id_, 360) for id_ in PERFIS_DA_TABELA}
    linhas = []
    for origem in origens:
        linhas.append([origem[0].upper() + origem[1:]] + [gemas_do_mes(ano[id_].gemas_por_origem.get(origem, 0.0) / 12.0) for id_ in PERFIS_DA_TABELA])
    linhas.append(["Saldo depois de um ano"] + [n(ano[id_].gemas) for id_ in PERFIS_DA_TABELA])
    linhas.append(["Gasto em dinheiro por mês"] + [bal.reais(ano[id_].gasto_centavos / 12.0) if ano[id_].gasto_centavos else "nada" for id_ in PERFIS_DA_TABELA])
    P(T(["Gemas por mês"] + [bal.PERFIS[id_]["nome"] for id_ in PERFIS_DA_TABELA], linhas))
    venda = cfg.mon["gemas"]["ao_vender"]
    passe = cfg.season["passe"]
    gratis = sum(int(x.get("gratis", {}).get("gemas", 0)) for x in passe["niveis"])
    premium = sum(int(x.get("premium", {}).get("gemas", 0)) for x in passe["niveis"])
    P(f"\n- Quem não paga e joga todo dia junta por mês mais do que o passe premium custa, então o passe premium é alcançável sem pagar.")
    P(f"- O passe premium devolve {premium} das {passe['preco_premium_gemas']} Gemas para quem chega ao nível 20, mais Moedinhas, sementes, decorações e títulos. Antes devolvia as 150, e quem completasse um passe nunca mais precisaria de Gemas. A trilha gratuita dá {gratis} Gemas.")
    P(f"- A Gema achada ao vender ficou em {venda['chance_pct']}% de chance, em venda de {n(venda['valor_minimo_da_venda'])} Moedinhas ou mais, até {venda['maximo_por_dia']} por dia. O teto é o que protege: com as vendas grandes do fim do jogo, o limite antigo de 3 por dia seria batido todo dia por quem vendesse aos poucos.")
    P("- A recompensa diária das assinaturas passou a dar Gemas em quantidade que faz diferença (5, 10 e 18 por dia) e sementes da melhor cultura, que valem em qualquer nível. Os preços em reais não mudaram.\n")

    # ------------------------------------------------------------------
    P("## Roleta de anúncio\n")
    ra = cfg.roleta_anuncio
    esp = bal.premio_esperado(ra["premios"])
    total = sum(int(p["peso"]) for p in ra["premios"])
    P(f"Um giro grátis por dia sem anúncio, e depois um giro por anúncio visto: até {ra.get('por_hora', 0)} por hora e {ra['por_dia']} por dia, com {ra['intervalo_s']} s entre um e outro.\n")
    P(T(["Prêmio", "Chance"], [[itens_em_texto(p["itens"]), f"{d1(100.0 * int(p['peso']) / total)}%"] for p in ra["premios"]]))
    P(f"\nValor esperado de um giro: {d2(esp['gemas'])} Gema, {n(esp['moedas'])} Moedinhas, {d2(esp['sementes_da_melhor'])} semente e {d1(esp['xp'])} XP.\n")
    teto = min(int(ra["por_dia"]), int(ra.get("por_hora", 0)) * 16) if int(ra.get("por_hora", 0)) > 0 else int(ra["por_dia"])
    linhas = []
    for nome, vistos in (("2 anúncios por dia (casual)", 2), ("10 anúncios por dia (engajado)", 10), (f"{teto} anúncios por dia (o teto)", teto)):
        giros = vistos + int(ra.get("gratis_por_dia", 0))
        linhas.append([nome, d1(giros * esp["gemas"]), n(30 * giros * esp["gemas"]), bal.reais(30 * giros * esp["gemas"] * barato), n(giros * esp["moedas"]), d1(giros * esp["sementes_da_melhor"])])
    P(T(["Quem", "Gemas por dia", "Gemas por mês", "Valor dessas Gemas no pacote maior", "Moedinhas por dia", "Sementes por dia"], linhas))
    d7e, d7m = eng.diario[6], mar.diario[6]
    P(f"\nPor que não quebra a economia: as Moedinhas do giro são fixas e pequenas. No 1º dia do engajado, {teto} anúncios dariam cerca de {n((teto + 1) * esp['moedas'])} Moedinhas contra {n(eng.diario[0]['renda'])} de lucro jogando; "
      f"no 7º dia, contra {n(d7e['renda'])}. Na simulação, o maratonista de anúncio completa cada estágio praticamente no mesmo dia do engajado "
      f"({', '.join(dia(mar.estagio_em.get(e)) for e in ESTAGIOS_COMPRADOS)} contra {', '.join(dia(eng.estagio_em.get(e)) for e in ESTAGIOS_COMPRADOS)}). "
      f"O que ele ganha são Gemas: perto de {n(30 * (teto + 1) * esp['gemas'])} por mês, depois de assistir {n(30 * teto)} anúncios.\n")
    P("Do lado da receita: cada anúncio visto até o fim paga ao jogo uma fração de centavo a poucos centavos (depende do país, da rede e da época; não há medição ainda, é preciso conferir no AdMob depois de ligar). "
      f"O giro entrega em média {d2(esp['gemas'])} Gema, que no pacote maior vale {bal.reais(esp['gemas'] * barato)}. Se o anúncio pagar menos que isso, baixe o peso dos prêmios de Gema; se pagar bem mais, há folga para ser mais generoso.\n")

    # ------------------------------------------------------------------
    P("## Roleta de Gemas\n")
    rg = cfg.roleta_gemas
    if rg.get("premios"):
        esp = bal.premio_esperado(rg["premios"])
        total = sum(int(p["peso"]) for p in rg["premios"])
        P(f"Um giro grátis por dia. Os giros pagos do dia custam cada vez mais: {', '.join(str(c) for c in rg['custos'])} Gemas, e depois {rg['crescimento_depois_pct']}% a mais a cada giro, até {n(rg['custo_maximo'])}. A conta zera à meia-noite de Brasília.\n")
        P(T(["Prêmio", "Chance"], [[itens_em_texto(p["itens"]), f"{d1(100.0 * int(p['peso']) / total)}%"] for p in rg["premios"]]))
        P(f"\nValor esperado de um giro: {d2(esp['gemas'])} Gema de volta, {d1(esp['sementes_da_melhor'])} sementes da melhor cultura, {n(esp['moedas'])} Moedinhas e {d1(esp['xp'])} XP.\n")
        linhas = []
        acumulado = 0
        for giro in range(1, 15):
            custo = bal.custo_do_giro(rg, giro)
            acumulado += custo
            linhas.append([str(giro), n(custo), n(acumulado), bal.reais(acumulado * barato), f"{d1(100.0 * esp['gemas'] / custo)}%"])
        P(T(["Giro pago do dia", "Custo", "Gasto no dia até aqui", "Em reais, no pacote maior", "Gemas que voltam, em média"], linhas))
        arroz = max(culturas.values(), key=lambda d: int(d["nivel_minimo"]))
        valor = esp["sementes_da_melhor"] * int(arroz["preco_semente"]) + esp["moedas"]
        P(f"\nComo ler: os 3 primeiros giros pagos são o hábito diário de quem tem Gemas (custam {sum(bal.custo_do_giro(rg, g) for g in (1, 2, 3))} no total e devolvem perto de um quarto em Gemas). "
          "Dali em diante cada giro sai mais caro pelo mesmo prêmio. É a ideia do Vitor: a baleia pode continuar, e o jogo aceita, mas o custo fica alto de propósito.\n")
        P(f"O prêmio principal são sementes da melhor cultura liberada, porque valem em qualquer nível. No fim do jogo um giro vale em média {n(valor)} Moedinhas em sementes e dinheiro, "
          f"contra {n(eng.diario[359]['renda'])} de lucro por dia do engajado. Dez giros pagos por dia custam {n(sum(bal.custo_do_giro(rg, g) for g in range(1, 11)))} Gemas "
          f"({bal.reais(sum(bal.custo_do_giro(rg, g) for g in range(1, 11)) * barato)} por dia) e adiantam o território da baleia do {dia(fim_eng)} para o {dia(bale.estagio_em.get('fazenda'))}. "
          "Dá vantagem de conforto, não de ranking: semente não é ponto de Season, e o XP da roleta é pequeno.\n")

    # ------------------------------------------------------------------
    P("## Pagar não é obrigatório\n")
    linhas = []
    for id_ in ("engajado", "anuncios", "pagante", "baleia"):
        j = sim[id_]
        linhas.append([bal.PERFIS[id_]["nome"], bal.reais(ano[id_].gasto_centavos / 12.0) if ano[id_].gasto_centavos else "nada",
                       dia(j.subiu_em.get(20)), dia(j.estagio_em.get("propriedade")), dia(j.estagio_em.get("fazenda")), dia(j.subiu_em.get(40))])
    P(T(["Perfil", "Gasto por mês", "Nível 20", "Propriedade rural completa", "Território completo", "Nível 40"], linhas))
    P("\n- Não existe item, cultura, terra ou construção que só se compre com dinheiro ou com Gemas.")
    P("- O que a assinatura adianta vem de três lugares: o celeiro maior (menos idas para vender), o XP a mais (5% ou 10%) e, na Platina, 10% a mais de colheita. A Platina é o único ponto em que pagar rende Moedinhas direto, e o teto é esses 10%.")
    P("- Os pontos de Season não levam nenhum bônus de assinatura. Isso é regra do servidor e tem teste.\n")

    # ------------------------------------------------------------------
    P("## Season e passe\n")
    pontos = cfg.season["pontos"]
    por_missao = pontos["por_missao"]
    P(f"O passe tem {len(passe['niveis'])} níveis de {n(passe['pontos_por_nivel'])} pontos: {n(len(passe['niveis']) * int(passe['pontos_por_nivel']))} no total. "
      f"Colher dá {pontos['por_xp_de_colheita']} ponto por XP de tabela da cultura (mais {pontos['bonus_da_cultura_pct']}% na cultura do tema). "
      f"Missão resgatada dá {n(por_missao['diaria'])} (diária), {n(por_missao['semanal'])} (semanal) e {n(por_missao['mensal'])} (mensal). "
      f"As 5 missões longas da Season somam {n(sum(int(m['pontos']) for m in cfg.season['missoes']))}.\n")
    P("Antes, colher valia 10 pontos por XP e as missões quase nada: quem tinha a fazenda grande completava o passe no primeiro dia só colhendo, e quem estava começando não completava. "
      "Agora as missões são a maior parte dos pontos de quem está começando, e a colheita separa quem joga mais no ranking.\n")
    linhas = []
    for id_ in ("casual", "engajado"):
        for numero in (1, 2, 6, 12):
            s = sim[id_].seasons[numero - 1]
            fontes = s["fontes"]
            linhas.append([bal.PERFIS[id_]["nome"], str(numero), n(fontes.get("colheita", 0)), n(fontes.get("missões", 0)), n(fontes.get("missões da Season", 0)),
                           n(s["pontos"]), f"{s['nivel']} de {len(passe['niveis'])}", f"dia {s['dia_do_passe']}" if s["dia_do_passe"] else "não completa"])
    P(T(["Perfil", "Season", "Pontos de colheita", "Pontos de missões", "Pontos das missões longas", "Total", "Nível do passe", "Completa o passe no"], linhas))
    P("\nO casual chega a cerca de dois terços do passe, e o engajado completa na terceira semana. "
      "Os prêmios do passe em Moedinhas são fixos, então os degraus de sementes são os que mais valem para quem já está adiantado.\n")

    # ------------------------------------------------------------------
    P("## O que mudou, arquivo por arquivo\n")
    P(T(["Arquivo", "O que mudou"], [
        ["`data/culturas.json`", "Semente, preço de venda, XP e nível de todas as culturas menos o milho (que só mudou o XP, de 2 para 3). Tempos e quantidade por canteiro não mudaram."],
        ["`data/jogo.json`", "Curva de XP, custos do celeiro e curva de preço da casa. Moedas e sementes iniciais, tempos das ações e níveis dos estágios não mudaram."],
        ["`data/construcoes.json`", "Preços de construções, decorações e ferramentas; valor e XP do ovo. Efeitos, limites e níveis não mudaram."],
        ["`data/missoes.json`", "Alvos e prêmios das missões, marcos das conquistas e meta da semana."],
        ["`data/monetizacao.json`", "Gema ao vender, prêmios das duas roletas e recompensa diária das assinaturas. Limites das roletas, custos dos giros, pacotes e preços em reais não mudaram."],
        ["`data/season.json`", "Pontos por colheita e por missão, pontos por nível do passe, prêmios do passe, alvos das missões longas e mínimo para o prêmio de participação."],
        ["`supabase/migrations/*_config_do_jogo.sql`", "Migração gerada com a configuração nova. Só vale no Supabase real depois de aplicada, o que precisa do ok do Vitor."],
        ["`supabase/tests/`", "Os testes de regra passam a rodar com `apoio/config_dos_testes.sql`, a configuração de antes do balanceamento, para número de `data/` não quebrar teste de regra."],
    ]))
    P("")

    # ------------------------------------------------------------------
    P("## Limites conhecidos e o que pede mudança de regra\n")
    P("Estes pontos não se resolvem trocando número em `data/`:\n")
    P("- **Prêmio fixo em Moedinhas envelhece.** Missões, roletas, passe e ovo pagam valores que não acompanham o lucro do jogador. As sementes da melhor cultura acompanham, e por isso viraram o prêmio principal. O conserto de verdade é um tipo de prêmio em Moedinhas que escale com o nível.")
    P("- **Recompensa de missão linear no nível.** Vale o mesmo raciocínio: no fim do jogo a missão diária vale pouco em dinheiro. Hoje o que a sustenta são os pontos de Season.")
    P("- **Fazenda grande pede sessão longa.** Colher e replantar 572 canteiros leva cerca de 16 minutos mesmo com as ferramentas. Quem joga sessões curtas não aproveita o território todo. Uma ferramenta de plantar e colher em área resolveria.")
    P("- **Depois do nível 15 não há nada novo para liberar** além de dois estágios de terra. Mais culturas, construções e animais dariam motivo aos níveis altos.")
    P("- **Faltam destinos para as Gemas.** Hoje são só o passe premium e a roleta. Decorações exclusivas por Gemas seriam o destino mais seguro, porque não dão vantagem.")
    P("- **Sem dados reais.** Tudo aqui é simulação. Com jogadores de verdade, os primeiros números a conferir são: tempo até o primeiro bloco, dia em que o jogador médio completa os quintais vizinhos, Gemas ganhas por dia e quantos anúncios por dia as pessoas veem de fato.\n")
    return "\n".join(partes).rstrip() + "\n"
