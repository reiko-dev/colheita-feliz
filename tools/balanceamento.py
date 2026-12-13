#!/usr/bin/env python3
"""Simulador de balanceamento: lê data/ e escreve docs/BALANCEAMENTO.md.

    python3 tools/balanceamento.py              # reescreve docs/BALANCEAMENTO.md
    python3 tools/balanceamento.py --conferir   # falha se o arquivo não bate com data/
    python3 tools/balanceamento.py --resumo     # só mostra os marcos de cada perfil

docs/ECONOMIA.md (tools/economia.py) lista os números. Este arquivo responde
outra pergunta: com esses números, quanto tempo cada tipo de jogador leva para
chegar a cada ponto do jogo, e quanto pagar ou ver anúncio adianta.

A simulação é por sessão. Em cada sessão o jogador colhe o que deixou
plantado, vende, compra o que dá (ferramentas, construções, celeiro, terra),
gira culturas curtas enquanto sobra tempo e, antes de sair, planta a cultura
mais lucrativa que fica pronta até a próxima sessão. Prêmios de sorteio entram
pelo valor esperado, então o resultado é sempre o mesmo. Só usa a biblioteca
padrão e as regras de tools/economia.py.
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import economia as eco  # noqa: E402

RAIZ = eco.RAIZ
DESTINO = RAIZ / "docs" / "BALANCEAMENTO.md"

DIAS = 720
DIAS_DA_SEASON = 30
# Parte da sessão que vira ação na fazenda; o resto é menu, loja e distração.
APROVEITAMENTO = 0.85
# O jogador só fica esperando, dentro da sessão, cultura de até este tempo.
ESPERA_MAXIMA_S = 300.0
COLOCAR_TERRA_ANDAR_S = eco.ANDAR_S

PERFIS = {
    "casual": {
        "nome": "Casual",
        "descricao": "2 sessões de 8 min por dia (manhã e noite), faz metade das missões, vê 2 anúncios por dia, nunca paga",
        "sessoes": [8.0, 21.0],
        "duracao_s": 8 * 60,
        "anuncios": 2,
        "missoes": 0.5,
        "plano": "",
        "giros_pagos": 0,
        "compra_passe": "se_tiver",
        "pacotes": [],
        "amigos": False,
    },
    "engajado": {
        "nome": "Engajado",
        "descricao": "5 sessões de 15 min por dia, faz todas as missões, vê 10 anúncios por dia, nunca paga",
        "sessoes": [7.5, 12.0, 16.0, 19.5, 22.5],
        "duracao_s": 15 * 60,
        "anuncios": 10,
        "missoes": 1.0,
        "plano": "",
        "giros_pagos": 0,
        "compra_passe": "se_tiver",
        "pacotes": [],
        "amigos": True,
    },
    "pagante": {
        "nome": "Pagante",
        "descricao": "joga como o engajado, com assinatura Ouro, passe premium todo mês, oferta de boas-vindas e 3 giros pagos por dia na roleta de Gemas",
        "sessoes": [7.5, 12.0, 16.0, 19.5, 22.5],
        "duracao_s": 15 * 60,
        "anuncios": 10,
        "missoes": 1.0,
        "plano": "ouro",
        "giros_pagos": 3,
        "compra_passe": "sempre",
        "pacotes": ["boas_vindas"],
        "amigos": True,
    },
    "baleia": {
        "nome": "Baleia",
        "descricao": "joga como o engajado, com assinatura Platina, passe premium e 10 giros pagos por dia na roleta de Gemas, comprando as Gemas que faltarem",
        "sessoes": [7.5, 12.0, 16.0, 19.5, 22.5],
        "duracao_s": 15 * 60,
        "anuncios": 10,
        "missoes": 1.0,
        "plano": "platina",
        "giros_pagos": 10,
        "compra_passe": "sempre",
        "pacotes": ["boas_vindas"],
        "amigos": True,
    },
    "anuncios": {
        "nome": "Maratonista de anúncio",
        "descricao": "joga como o engajado e vê todos os anúncios que o limite deixa, todo dia, sem pagar",
        "sessoes": [7.5, 12.0, 16.0, 19.5, 22.5],
        "duracao_s": 15 * 60,
        "anuncios": 10 ** 6,
        "missoes": 1.0,
        "plano": "",
        "giros_pagos": 0,
        "compra_passe": "se_tiver",
        "pacotes": [],
        "amigos": True,
    },
}

MARCOS_DE_NIVEL = (5, 6, 8, 10, 12, 15, 20, 25, 30, 35, 40)


def com_pct(valor: int, pct: int) -> int:
    """A conta de core/farm.gd: soma a porcentagem, arredondando para baixo."""
    return valor + valor * max(0, pct) // 100


def premio_esperado(premios: list) -> dict:
    """Valor esperado de um giro: {"moedas", "gemas", "xp", "sementes_da_melhor"}."""
    total = sum(max(0, int(p.get("peso", 0))) for p in premios) or 1
    esperado = {"moedas": 0.0, "gemas": 0.0, "xp": 0.0, "sementes_da_melhor": 0.0}
    for premio in premios:
        chance = max(0, int(premio.get("peso", 0))) / total
        for chave in esperado:
            esperado[chave] += chance * float(premio.get("itens", {}).get(chave, 0))
    return esperado


def custo_do_giro(roleta: dict, n: int) -> int:
    """Preço em Gemas do giro pago número n do dia (n começa em 1)."""
    custos = [int(c) for c in roleta.get("custos", [])]
    if not custos:
        return 0
    if n <= len(custos):
        return custos[n - 1]
    custo = float(custos[-1])
    for _ in range(n - len(custos)):
        custo += custo * float(roleta.get("crescimento_depois_pct", 0)) / 100.0
    teto = int(roleta.get("custo_maximo", 0))
    custo = int(math.floor(custo))
    return min(custo, teto) if teto > 0 else custo


class Config:
    def __init__(self) -> None:
        self.jogo = eco.ler("jogo.json")
        self.culturas = eco.ler("culturas.json")
        self.construcoes = eco.ler("construcoes.json")
        self.missoes = eco.ler("missoes.json")
        self.mon = eco.ler("monetizacao.json")
        self.season = eco.ler("season.json")
        self.social = eco.ler("social.json")
        self.roleta_anuncio = self.mon.get("anuncios", {}).get("roleta", {})
        self.roleta_gemas = self.mon.get("roleta_gemas", {})


class Jogador:
    def __init__(self, cfg: Config, perfil: dict) -> None:
        self.cfg = cfg
        self.p = perfil
        economia = cfg.jogo["economia"]
        self.moedas = float(economia["moedas_iniciais"])
        for cultura, quantas in economia.get("sementes_iniciais", {}).items():
            self.moedas += quantas * int(cfg.culturas[cultura]["preco_semente"])
        self.gemas = float(economia.get("gemas_iniciais", 0))
        self.nivel = 1
        self.xp = 0.0
        self.xp_total = 0.0
        self.compradas = 0
        self.blocos = [dict(b, faltam=int(b["colunas"]) * int(b["linhas"])) for b in cfg.jogo["expansao"]["terrenos"]]
        self.celeiro = 0
        self.ferramentas: set[str] = set()
        self.objetos: dict[str, int] = {}
        self.com_terra = 0
        self.plantado: list[tuple[str, int]] = []
        self.materiais_usados = 0
        self.estat = {"colheitas": 0.0, "moedas_ganhas": 0.0, "objetos_comprados": 0.0, "ajudas_dadas": 0.0,
                      "missoes_resgatadas": 0.0, "producao_coletada": 0.0, "unidades_vendidas": 0.0,
                      "missoes_diarias_resgatadas": 0.0}
        self.conquistas: dict[str, int] = {}
        self.dia = 0
        self.gasto_centavos = 0
        self.gemas_por_origem: dict[str, float] = {}
        self.subiu_em: dict[int, int] = {1: 0}
        self.estagio_em: dict[str, int] = {}
        self.comprou_em: dict[str, int] = {}
        self.diario: list[dict] = []
        self.seasons: list[dict] = []
        self.pontos = 0.0
        self.pontos_por_fonte: dict[str, float] = {}
        self.pontos_base = dict(self.estat)
        self.tem_premium = False
        self.renda_do_dia = 0.0
        self.renda_de_ontem = 0.0
        self.xp_do_dia = 0.0
        self.plano = cfg.mon.get("assinaturas", {}).get("planos", {}).get(perfil["plano"], {})
        self.bonus = self.plano.get("bonus", {})

    # --- Regras ---

    def casas(self) -> int:
        area = self.cfg.jogo["area_jogavel"]
        return int(area["colunas"]) * int(area["linhas"]) + self.compradas

    def canteiros(self) -> int:
        # Tamanhos em data/ estão em unidades da grade (4 x 4 por casa); a
        # conta aqui é em casas, onde cabe um canteiro cada.
        por_casa = int(self.cfg.jogo.get("grade", {}).get("unidades_por_casa", 1))

        def em_casas(tamanho) -> int:
            return -(-int(tamanho[0]) // por_casa) * -(-int(tamanho[1]) // por_casa)

        ocupadas = em_casas(self.cfg.jogo["economia"]["deposito"].get("tamanho", [0, 0]))
        for id_, quantos in self.objetos.items():
            ocupadas += quantos * em_casas(self.cfg.construcoes["objetos"][id_].get("tamanho", [1, 1]))
        return max(0, self.casas() - ocupadas)

    def efeito(self, chave: str) -> int:
        return sum(int(self.cfg.construcoes["objetos"][id_].get("efeito", {}).get(chave, 0))
                   for id_, quantos in self.objetos.items() if quantos > 0)

    def capacidade(self) -> int:
        base = int(self.cfg.jogo["economia"]["deposito"]["niveis"][self.celeiro]["capacidade"])
        return com_pct(base, int(self.bonus.get("deposito_pct", 0)))

    def andar(self) -> float:
        pct = 100
        for id_ in self.ferramentas:
            pct = max(pct, int(self.cfg.construcoes["ferramentas"][id_].get("efeito", {}).get("velocidade_pct", 100)))
        return eco.ANDAR_S * 100.0 / pct

    def duracao(self, acao: str) -> float:
        base = float(self.cfg.jogo["acoes"][acao]["duracao_s"])
        for id_ in self.ferramentas:
            efeito = self.cfg.construcoes["ferramentas"][id_].get("efeito", {})
            if efeito.get("acao") == acao:
                base = base * float(efeito.get("duracao_pct", 100)) / 100.0
        return base + self.andar()

    def t_plantar(self) -> float:
        return self.duracao("plantar")

    def t_colher(self) -> float:
        # A venda entra aqui: a cada celeiro cheio, uma ida para vender.
        return self.duracao("colher") + eco.VENDA_S * 9.0 / max(1, self.capacidade())

    def liberadas(self) -> list[str]:
        return [c for c, d in self.cfg.culturas.items() if int(d["nivel_minimo"]) <= self.nivel]

    def melhor_cultura(self) -> str:
        """A regra de privado.melhor_cultura: a de maior nível entre as liberadas."""
        return max(self.liberadas(), key=lambda c: int(self.cfg.culturas[c]["nivel_minimo"]))

    def tempo_de(self, cultura: str) -> float:
        return float(self.cfg.culturas[cultura]["tempo_crescimento_s"]) * (100 - self.efeito("adianto_do_plantio_pct")) / 100.0

    def semente(self, cultura: str) -> int:
        return int(self.cfg.culturas[cultura]["preco_semente"])

    def receita(self, cultura: str) -> float:
        d = self.cfg.culturas[cultura]
        unidades = com_pct(int(d["colheita_por_tile"]), int(self.bonus.get("colheita_pct", 0)))
        valor = unidades * int(d["preco_venda"])
        return valor + valor * self.efeito("bonus_de_venda_pct") // 100

    def lucro(self, cultura: str) -> float:
        return self.receita(cultura) - self.semente(cultura)

    def xp_de(self, cultura: str) -> int:
        return com_pct(int(self.cfg.culturas[cultura]["xp"]), int(self.bonus.get("xp_pct", 0)))

    def ganhar_xp(self, quanto: float) -> None:
        self.xp += quanto
        self.xp_total += quanto
        self.xp_do_dia += quanto
        maximo = int(self.cfg.jogo["economia"]["niveis"]["nivel_maximo"])
        while self.nivel < maximo and self.xp >= eco.xp_para_subir(self.cfg.jogo, self.nivel):
            self.xp -= eco.xp_para_subir(self.cfg.jogo, self.nivel)
            self.nivel += 1
            self.subiu_em[self.nivel] = self.dia

    def pontuar(self, fonte: str, quanto: float) -> None:
        self.pontos += quanto
        self.pontos_por_fonte[fonte] = self.pontos_por_fonte.get(fonte, 0.0) + quanto

    def ganhar_gemas(self, quanto: float, origem: str) -> None:
        self.gemas += quanto
        self.gemas_por_origem[origem] = self.gemas_por_origem.get(origem, 0.0) + quanto

    def entregar(self, itens: dict, vezes: float, origem: str) -> None:
        self.moedas += vezes * float(itens.get("moedas", 0))
        if itens.get("gemas"):
            self.ganhar_gemas(vezes * float(itens["gemas"]), origem)
        self.ganhar_xp(vezes * float(itens.get("xp", 0)))
        # Semente ganha vale o que ela custaria na Feirinha.
        self.moedas += vezes * float(itens.get("sementes_da_melhor", 0)) * self.semente(self.melhor_cultura())

    # --- Sessão ---

    def colher(self, cultura: str, quantos: int) -> None:
        receita = quantos * self.receita(cultura)
        self.moedas += receita
        self.renda_do_dia += quantos * self.lucro(cultura)
        self.estat["moedas_ganhas"] += receita
        self.estat["colheitas"] += quantos
        self.estat["unidades_vendidas"] += quantos * int(self.cfg.culturas[cultura]["colheita_por_tile"])
        self.ganhar_xp(quantos * self.xp_de(cultura))
        cfg = self.cfg.season.get("pontos", {})
        self.pontuar("colheita", quantos * int(self.cfg.culturas[cultura]["xp"]) * float(cfg.get("por_xp_de_colheita", 0)))

    def cultura_de_saida(self, intervalo_s: float) -> str:
        cabem = [c for c in self.liberadas() if self.tempo_de(c) <= intervalo_s]
        if not cabem:
            cabem = [min(self.liberadas(), key=self.tempo_de)]
        return max(cabem, key=self.lucro)

    def reserva(self, intervalo_s: float, limite: int) -> float:
        return min(self.canteiros(), limite) * self.semente(self.cultura_de_saida(intervalo_s))

    def investir(self, intervalo_s: float, limite: int) -> None:
        """Compra o que o dinheiro deixa, guardando o das sementes da saída."""
        construcoes = self.cfg.construcoes
        niveis = self.cfg.jogo["economia"]["deposito"]["niveis"]
        estagios = self.cfg.jogo["territorio"]["estagios"]
        comprou = True
        while comprou:
            comprou = False
            sobra = self.moedas - self.reserva(intervalo_s, limite)
            for id_, d in construcoes["ferramentas"].items():
                if id_ not in self.ferramentas and int(d.get("nivel_minimo", 1)) <= self.nivel and sobra >= int(d["moedas"]):
                    self.moedas -= int(d["moedas"])
                    self.ferramentas.add(id_)
                    self.comprou_em[id_] = self.dia
                    comprou = True
                    break
            if comprou:
                continue
            for id_, d in construcoes["objetos"].items():
                if d.get("tipo") != "construcao":
                    continue
                # Prédio com obra: o custo é o inicial, e os materiais vêm do
                # achado da colheita (não são vendidos por moedas). Conta o
                # total achado, sem separar por material: o rodízio segue o
                # que as obras pedem.
                custo = eco.custo_total_do_objeto(d, construcoes)
                pede = sum(int(q) for etapa in d.get("obra", {}).get("etapas", []) for q in etapa.get("materiais", {}).values())
                a_cada = max(1, int(construcoes.get("achados", {}).get("a_cada_colheitas", 0) or 0))
                achados = int(self.estat["colheitas"] // a_cada) if construcoes.get("achados", {}).get("a_cada_colheitas") else 0
                tem_material = achados - self.materiais_usados >= pede
                if self.objetos.get(id_, 0) < int(d.get("limite", 1)) and int(d.get("nivel_minimo", 1)) <= self.nivel and sobra >= custo and tem_material:
                    self.materiais_usados += pede
                    self.moedas -= custo
                    self.objetos[id_] = self.objetos.get(id_, 0) + 1
                    self.estat["objetos_comprados"] += 1
                    self.comprou_em.setdefault(id_, self.dia)
                    comprou = True
                    break
            if comprou:
                continue
            bloco = next((b for b in self.blocos if b["faltam"] > 0), None)
            preco_do_bloco = eco.preco_do_bloco(self.cfg.jogo, self.compradas, bloco["faltam"]) if bloco else 0
            if self.celeiro + 1 < len(niveis):
                custo = int(niveis[self.celeiro + 1]["moedas"])
                if sobra >= custo and (bloco is None or custo <= max(preco_do_bloco, self.renda_de_ontem)):
                    self.moedas -= custo
                    self.celeiro += 1
                    comprou = True
                    continue
            if bloco is None:
                continue
            estagio = estagios[eco.estagio_do_bloco(self.cfg.jogo, bloco)]
            if int(estagio["nivel_minimo"]) > self.nivel:
                continue
            if sobra >= preco_do_bloco:
                self.moedas -= preco_do_bloco
                self.compradas += bloco["faltam"]
                bloco["faltam"] = 0
                comprou = True
            elif preco_do_bloco > 1.5 * max(self.renda_de_ontem, 1.0):
                # Bloco longe demais: compra casa por casa, sem o desconto.
                preco = eco.preco_da_casa(self.cfg.jogo, self.compradas)
                if sobra >= preco:
                    self.moedas -= preco
                    self.compradas += 1
                    bloco["faltam"] -= 1
                    comprou = True
            if comprou and all(b["faltam"] == 0 for b in self.blocos if eco.estagio_do_bloco(self.cfg.jogo, b) == eco.estagio_do_bloco(self.cfg.jogo, bloco)):
                self.estagio_em.setdefault(str(estagio["id"]), self.dia)

    def sessao(self, intervalo_s: float) -> None:
        tempo = float(self.p["duracao_s"]) * APROVEITAMENTO
        ciclo = self.t_plantar() + self.t_colher()
        limite = max(1, int(tempo / ciclo))
        # Colhe o que ficou plantado.
        for cultura, quantos in self.plantado:
            self.colher(cultura, quantos)
            tempo -= quantos * self.t_colher()
        self.plantado = []
        # Galinheiros e afins.
        for id_, quantos in self.objetos.items():
            producao = self.cfg.construcoes["objetos"][id_].get("producao")
            if producao:
                cada = float(producao["intervalo_s"]) * (100 - min(90, int(self.bonus.get("producao_velocidade_pct", 0)))) / 100.0
                unidades = quantos * min(int(producao["maximo"]), int(self.intervalo_anterior / cada))
                self.moedas += unidades * int(producao["moedas"])
                self.estat["moedas_ganhas"] += unidades * int(producao["moedas"])
                self.estat["producao_coletada"] += unidades
                self.ganhar_xp(unidades * int(producao["xp"]))
        self.investir(intervalo_s, limite)
        # Gira culturas curtas enquanto sobra tempo.
        while True:
            ciclo = self.t_plantar() + self.t_colher()
            limite = max(1, int(float(self.p["duracao_s"]) * APROVEITAMENTO / ciclo))
            final = min(self.canteiros(), limite)
            sobra = tempo - final * self.t_plantar()
            melhor = None
            for cultura in self.liberadas():
                if self.tempo_de(cultura) > ESPERA_MAXIMA_S or self.lucro(cultura) <= 0:
                    continue
                quantos = int(min(final, self.moedas // self.semente(cultura)))
                if quantos <= 0:
                    continue
                terra = max(0, quantos - self.com_terra) * (self.duracao("colocar_terra"))
                duracao = terra + max(quantos * self.t_plantar(), self.tempo_de(cultura) + self.t_plantar()) + quantos * self.t_colher()
                if duracao > sobra:
                    # Menos canteiros, para a rodada caber no que resta.
                    quantos = int(min(quantos, (sobra - self.tempo_de(cultura)) / ciclo))
                    if quantos <= 0:
                        continue
                    terra = max(0, quantos - self.com_terra) * (self.duracao("colocar_terra"))
                    duracao = terra + max(quantos * self.t_plantar(), self.tempo_de(cultura) + self.t_plantar()) + quantos * self.t_colher()
                    if duracao > sobra:
                        continue
                valor = quantos * (self.lucro(cultura) + self.xp_de(cultura)) / duracao
                if melhor is None or valor > melhor[0]:
                    melhor = (valor, cultura, quantos, duracao)
            if melhor is None:
                break
            _, cultura, quantos, duracao = melhor
            self.moedas -= quantos * self.semente(cultura)
            self.com_terra = max(self.com_terra, quantos)
            tempo -= duracao
            self.colher(cultura, quantos)
            self.investir(intervalo_s, limite)
        # Planta para a ausência.
        final = min(self.canteiros(), limite)
        vagas = final
        tempo -= max(0, final - self.com_terra) * self.duracao("colocar_terra")
        self.com_terra = max(self.com_terra, final)
        candidatas = sorted([c for c in self.liberadas() if self.tempo_de(c) <= intervalo_s] or [min(self.liberadas(), key=self.tempo_de)],
                            key=self.lucro, reverse=True)
        for cultura in candidatas:
            quantos = int(min(vagas, self.moedas // self.semente(cultura)))
            if quantos > 0:
                self.moedas -= quantos * self.semente(cultura)
                self.plantado.append((cultura, quantos))
                vagas -= quantos
            if vagas <= 0:
                break

    # --- O dia ---

    def missoes_do_periodo(self, tipo: str) -> tuple[float, float, float]:
        """Moedas, XP e quantidade esperados das missões de um período."""
        config = self.cfg.missoes["periodos"][tipo]
        cabem = [m for m in config["modelos"] if int(m.get("nivel_minimo", 1)) <= self.nivel]
        if not cabem:
            return 0.0, 0.0, 0.0
        quantas = min(int(config["quantidade"]), len(cabem)) * float(self.p["missoes"])
        moedas = sum(eco.valor_da_missao(m["moedas"], self.nivel) for m in cabem) / len(cabem)
        xp = sum(eco.valor_da_missao(m["xp"], self.nivel) for m in cabem) / len(cabem)
        return moedas * quantas, xp * quantas, quantas

    def resgatar_missoes(self, tipo: str) -> None:
        moedas, xp, quantas = self.missoes_do_periodo(tipo)
        self.moedas += moedas
        self.ganhar_xp(xp)
        self.estat["missoes_resgatadas"] += quantas
        if tipo == "diaria":
            self.estat["missoes_diarias_resgatadas"] += quantas
        self.pontuar("missões", quantas * float(self.cfg.season.get("pontos", {}).get("por_missao", {}).get(tipo, 0)))

    def conferir_conquistas(self) -> None:
        for conquista in self.cfg.missoes.get("conquistas", []):
            chave = str(conquista["estatistica"])
            valor = {"@nivel": self.nivel, "@casas": self.casas()}.get(chave, self.estat.get(chave, 0.0))
            feito = self.conquistas.get(conquista["id"], 0)
            while feito < len(conquista["marcos"]) and valor >= conquista["marcos"][feito]["alvo"]:
                self.moedas += float(conquista["marcos"][feito]["moedas"])
                self.ganhar_xp(float(conquista["marcos"][feito]["xp"]))
                feito += 1
            self.conquistas[conquista["id"]] = feito

    def roletas(self) -> None:
        anuncio = self.cfg.roleta_anuncio
        if anuncio.get("premios"):
            por_dia = int(anuncio.get("por_dia", 0))
            por_hora = int(anuncio.get("por_hora", 0))
            # Com limite por hora, o que cabe nas horas em que o jogador está acordado (16 h).
            teto = min(por_dia, por_hora * 16) if por_hora > 0 else por_dia
            giros = min(int(self.p["anuncios"]), teto) + int(anuncio.get("gratis_por_dia", 0))
            self.anuncios_vistos = min(int(self.p["anuncios"]), teto)
            self.entregar(premio_esperado(anuncio["premios"]), giros, "roleta de anúncio")
        gemas = self.cfg.roleta_gemas
        if gemas.get("premios") and gemas.get("ligada", True):
            esperado = premio_esperado(gemas["premios"])
            self.entregar(esperado, int(gemas.get("gratis_por_dia", 0)), "roleta de Gemas")
            for n in range(1, int(self.p["giros_pagos"]) + 1):
                custo = custo_do_giro(gemas, n)
                if self.gemas < custo:
                    if self.p["compra_passe"] != "sempre":
                        break
                    self.comprar_gemas(custo - self.gemas)
                self.ganhar_gemas(-custo, "giros pagos")
                self.entregar(esperado, 1, "roleta de Gemas")

    def comprar_gemas(self, faltam: float) -> None:
        """Compra o pacote de melhor preço por Gema até cobrir o que falta."""
        pacotes = [p for p in self.cfg.mon["pagamentos"]["pacotes"].values() if not p.get("uma_vez")]
        melhor = max(pacotes, key=lambda p: int(p["gemas"]) / int(p["preco_centavos"]))
        while faltam > 0:
            self.ganhar_gemas(int(melhor["gemas"]), "compradas")
            self.gasto_centavos += int(melhor["preco_centavos"])
            faltam -= int(melhor["gemas"])

    def abrir_season(self) -> None:
        self.pontos = 0.0
        self.pontos_por_fonte = {}
        self.pontos_base = dict(self.estat)
        self.missoes_da_season: set[str] = set()
        preco = int(self.cfg.season["passe"]["preco_premium_gemas"])
        self.tem_premium = False
        if self.p["compra_passe"] == "sempre" and self.gemas < preco:
            self.comprar_gemas(preco - self.gemas)
        if self.p["compra_passe"] in ("sempre", "se_tiver") and self.gemas >= preco:
            self.ganhar_gemas(-preco, "passe premium")
            self.tem_premium = True

    def missoes_longas_da_season(self) -> None:
        for missao in self.cfg.season.get("missoes", []):
            if missao["id"] in self.missoes_da_season:
                continue
            chave = str(missao["estatistica"])
            if "@cultura" in chave:
                # A cultura do tema é curta: quem gira culturas curtas na sessão cumpre.
                feito = (self.estat["colheitas"] - self.pontos_base["colheitas"]) * 0.15 * 9
            elif chave == "ajudas_dadas" and not self.p["amigos"]:
                feito = 0
            else:
                feito = self.estat.get(chave, 0.0) - self.pontos_base.get(chave, 0.0)
            if feito >= float(missao["alvo"]):
                self.missoes_da_season.add(missao["id"])
                self.pontuar("missões da Season", float(missao["pontos"]))

    def fechar_season(self) -> None:
        passe = self.cfg.season["passe"]
        nivel = min(len(passe["niveis"]), int(self.pontos // int(passe["pontos_por_nivel"])))
        for degrau in passe["niveis"][:nivel]:
            self.entregar(degrau.get("gratis", {}), 1, "passe gratuito")
            if self.tem_premium:
                self.entregar(degrau.get("premium", {}), 1, "passe premium (prêmios)")
        fim = self.cfg.season.get("fim", {})
        if self.pontos >= float(fim.get("participacao", {}).get("pontos_minimos", 0)):
            self.entregar(fim.get("participacao", {}).get("itens", {}), 1, "fim da Season")
        if nivel >= len(passe["niveis"]):
            self.entregar(fim.get("conclusao_do_passe", {}).get("itens", {}), 1, "fim da Season")
        self.seasons.append({"numero": len(self.seasons) + 1, "pontos": self.pontos, "nivel": nivel, "premium": self.tem_premium,
                             "fontes": dict(self.pontos_por_fonte),
                             "dia_do_passe": getattr(self, "passe_cheio_em", None)})

    def rodar(self, dias: int = DIAS) -> "Jogador":
        horas = sorted(self.p["sessoes"])
        self.intervalo_anterior = 0.0
        self.anuncios_vistos = 0
        for pacote in self.p["pacotes"]:
            dados = self.cfg.mon["pagamentos"]["pacotes"][pacote]
            self.ganhar_gemas(int(dados["gemas"]), "compradas")
            self.gasto_centavos += int(dados["preco_centavos"])
        periodos = self.cfg.mon.get("assinaturas", {}).get("periodos", {})
        for dia in range(dias):
            self.dia = dia
            self.renda_do_dia = 0.0
            self.xp_do_dia = 0.0
            if dia % DIAS_DA_SEASON == 0:
                self.abrir_season()
                self.passe_cheio_em = None
                if self.plano:
                    self.gasto_centavos += int(self.plano["precos_centavos"]["mensal"]) if "mensal" in periodos else 0
            for indice, hora in enumerate(horas):
                proxima = horas[(indice + 1) % len(horas)]
                intervalo = ((proxima - hora) % 24 or 24) * 3600.0 - float(self.p["duracao_s"])
                self.sessao(intervalo)
                self.intervalo_anterior = intervalo
            # Uma vez por dia.
            self.resgatar_missoes("diaria")
            if dia % 7 == 6:
                self.resgatar_missoes("semanal")
                meta = self.cfg.missoes.get("meta_coletiva")
                if meta and self.p["amigos"]:
                    amigos = 3
                    fator = 1.0 + amigos * float(meta.get("bonus_por_amigo_pct", 0)) / 100.0
                    self.moedas += eco.valor_da_missao(meta["moedas"], self.nivel) * fator
                    self.ganhar_xp(eco.valor_da_missao(meta["xp"], self.nivel) * fator)
            if dia % 30 == 29:
                self.resgatar_missoes("mensal")
            if self.p["amigos"]:
                ajuda = self.cfg.social.get("ajuda", {})
                self.estat["ajudas_dadas"] += 5
                self.ganhar_xp(5 * float(ajuda.get("xp", 0)))
            if self.plano.get("diaria"):
                self.entregar(self.plano["diaria"], 1, "assinatura")
            venda = self.cfg.mon.get("gemas", {}).get("ao_vender", {})
            if venda and self.renda_do_dia >= float(venda.get("valor_minimo_da_venda", 0)):
                vendas = len(horas) * 3
                self.ganhar_gemas(min(float(venda.get("maximo_por_dia", 0)), vendas * float(venda.get("chance_pct", 0)) / 100.0 * float(venda.get("quantidade", 1))), "vendas")
            self.roletas()
            self.missoes_longas_da_season()
            passe = self.cfg.season["passe"]
            if self.passe_cheio_em is None and self.pontos >= len(passe["niveis"]) * int(passe["pontos_por_nivel"]):
                self.passe_cheio_em = dia % DIAS_DA_SEASON + 1
            self.conferir_conquistas()
            self.diario.append({"dia": dia, "nivel": self.nivel, "casas": self.casas(), "canteiros": self.canteiros(),
                                "renda": self.renda_do_dia, "xp": self.xp_do_dia, "gemas": self.gemas, "moedas": self.moedas,
                                "celeiro": self.celeiro + 1})
            self.renda_de_ontem = self.renda_do_dia
            if dia % DIAS_DA_SEASON == DIAS_DA_SEASON - 1:
                self.fechar_season()
        return self


def simular(cfg: Config, perfil: str, dias: int = DIAS) -> Jogador:
    return Jogador(cfg, PERFIS[perfil]).rodar(dias)


# --- O documento ---

def dia_de(valor: int | None) -> str:
    if valor is None:
        return "não chega"
    return f"dia {valor + 1}"


def duracao_em_dias(dias: int | None) -> str:
    if dias is None:
        return f"mais de {DIAS} dias"
    dias += 1
    if dias < 14:
        return f"{dias} dias" if dias > 1 else "1º dia"
    if dias < 70:
        return f"{dias} dias ({dias / 7:.0f} semanas)".replace(".", ",")
    return f"{dias} dias ({dias / 30:.1f} meses)".replace(".", ",")


def reais(centavos: float) -> str:
    return "R$ " + f"{centavos / 100:,.2f}".replace(",", "X").replace(".", ",").replace("X", ".")


def decimal(valor: float, casas: int = 1) -> str:
    return f"{valor:.{casas}f}".replace(".", ",")


def resumo(cfg: Config) -> None:
    for id_ in PERFIS:
        j = simular(cfg, id_)
        niveis = {n: j.subiu_em.get(n) for n in MARCOS_DE_NIVEL}
        print(f"== {PERFIS[id_]['nome']}")
        print("  níveis:", {n: (d + 1 if d is not None else None) for n, d in niveis.items()})
        print("  estágios:", {e: d + 1 for e, d in j.estagio_em.items()})
        print("  compras:", {e: d + 1 for e, d in j.comprou_em.items()})
        for dia in (0, 1, 2, 6, 13, 29, 59, 89, 179, 359, 719):
            if dia < len(j.diario):
                d = j.diario[dia]
                print(f"  dia {dia + 1:3d}: nível {d['nivel']:2d} casas {d['casas']:3d} renda {d['renda']:>11,.0f} xp {d['xp']:>9,.0f} gemas {d['gemas']:>7,.0f} celeiro {d['celeiro']}")
        print("  seasons:", [(s["nivel"], s["dia_do_passe"], "P" if s["premium"] else "-") for s in j.seasons[:8]])
        print("  gemas:", {k: round(v) for k, v in j.gemas_por_origem.items()}, "gasto", reais(j.gasto_centavos))


def main() -> int:
    cfg = Config()
    if "--resumo" in sys.argv:
        resumo(cfg)
        return 0
    import balanceamento_doc
    texto = balanceamento_doc.montar(cfg)
    if "--conferir" in sys.argv:
        atual = DESTINO.read_text(encoding="utf-8") if DESTINO.exists() else ""
        if atual != texto:
            print("docs/BALANCEAMENTO.md não bate com data/. Rode: python3 tools/balanceamento.py", file=sys.stderr)
            return 1
        print("docs/BALANCEAMENTO.md confere com data/.")
        return 0
    DESTINO.write_text(texto, encoding="utf-8")
    print(f"Escrito {DESTINO.relative_to(RAIZ)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
