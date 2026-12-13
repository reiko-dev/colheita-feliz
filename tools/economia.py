#!/usr/bin/env python3
"""Planilha da economia: lê data/ e escreve docs/ECONOMIA.md.

    python3 tools/economia.py              # reescreve docs/ECONOMIA.md
    python3 tools/economia.py --conferir   # falha se o arquivo não bate com data/
    python3 tools/economia.py --simular    # só mostra a simulação do jogador novo

Nada aqui decide regra: os números vêm de data/jogo.json, data/culturas.json,
data/construcoes.json e data/missoes.json, e as contas repetem as de
core/farm.gd. O teste tests/run_tests.gd confere as tabelas com os dados.
Só usa a biblioteca padrão.
"""

from __future__ import annotations

import json
import math
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
DESTINO = RAIZ / "docs" / "ECONOMIA.md"

# Tempos do jogador ativo que não estão em data/: andar de uma casa à vizinha,
# uma ida à Feirinha e uma venda no celeiro.
ANDAR_S = 0.5
LOJA_S = 4.0
VENDA_S = 3.0
NIVEL_ALVO = 5
META_MIN = 30


def ler(nome: str) -> dict:
    return json.loads((RAIZ / "data" / nome).read_text(encoding="utf-8"))


def custo_total_do_objeto(d: dict, construcoes: dict) -> int:
    """Custo inicial mais os materiais de todas as etapas da obra, a preço de Feirinha."""
    total = int(d.get("moedas", 0))
    materiais = construcoes.get("materiais", {})
    for etapa in d.get("obra", {}).get("etapas", []):
        for id_, quantos in etapa.get("materiais", {}).items():
            total += int(quantos) * int(materiais[id_].get("moedas", 0))
    return total


def arredondar(valor: float) -> int:
    """O roundi do Godot: metade vai para longe do zero."""
    return int(math.floor(valor + 0.5)) if valor >= 0 else -int(math.floor(-valor + 0.5))


def tempo(segundos: float) -> str:
    segundos = int(round(segundos))
    if segundos < 60:
        return f"{segundos} s"
    if segundos < 3600:
        minutos, resto = divmod(segundos, 60)
        return f"{minutos} min" if resto == 0 else f"{minutos} min {resto} s"
    horas, resto = divmod(segundos, 3600)
    minutos = resto // 60
    return f"{horas} h" if minutos == 0 else f"{horas} h {minutos} min"


def numero(valor: float) -> str:
    """Inteiro com ponto de milhar, como o jogo mostra."""
    return f"{int(round(valor)):,}".replace(",", ".")


# --- Regras, iguais às de core/farm.gd ---

def xp_para_subir(jogo: dict, nivel: int) -> int:
    niveis = jogo["economia"]["niveis"]
    return max(1, arredondar(float(niveis["xp_base"]) * nivel ** float(niveis["expoente"])))


def preco_da_casa(jogo: dict, compradas: int) -> int:
    regra = jogo["territorio"]["casa"]
    return arredondar(float(regra["moedas_base"]) * (1.0 + compradas / max(1.0, float(regra["escala"]))) ** float(regra["expoente"]))


def preco_do_bloco(jogo: dict, compradas: int, casas: int) -> int:
    soma = sum(preco_da_casa(jogo, compradas + i) for i in range(casas))
    desconto = int(jogo["territorio"].get("desconto_do_bloco_pct", 0))
    return (soma * (100 - desconto) + 50) // 100


def estagio_do_bloco(jogo: dict, bloco: dict) -> int:
    x0, y0 = bloco["origem"]
    for indice, estagio in enumerate(jogo["territorio"]["estagios"]):
        x, y, largura, altura = estagio["limite"]
        if x <= x0 and y <= y0 and x0 + bloco["colunas"] <= x + largura and y0 + bloco["linhas"] <= y + altura:
            return indice
    return len(jogo["territorio"]["estagios"]) - 1


def valor_da_missao(par: list, nivel: int) -> int:
    base = int(par[0]) if par else 0
    por_nivel = int(par[1]) if len(par) > 1 else 0
    return max(0, base + por_nivel * (max(1, nivel) - 1))


# --- Simulação do jogador novo ---

class Jogador:
    """Jogador ativo: nunca fica parado enquanto há o que fazer."""

    def __init__(self, jogo: dict, culturas: dict, missoes: dict, com_missoes: bool = True) -> None:
        self.jogo = jogo
        self.culturas = culturas
        economia = jogo["economia"]
        self.t = 0.0
        self.moedas = int(economia["moedas_iniciais"])
        self.sementes = dict(economia.get("sementes_iniciais", {}))
        self.nivel = 1
        self.xp = 0
        self.xp_total = 0
        self.deposito = 0
        self.colheita: dict[str, int] = {}
        self.canteiros: list[list] = []  # [cultura ou None, pronto_em]
        area = jogo["area_jogavel"]
        # O tamanho do celeiro está em unidades da grade (4 x 4 por casa); a
        # simulação conta casas, onde cabe um canteiro cada.
        por_casa = int(jogo.get("grade", {}).get("unidades_por_casa", 1))
        celeiro = economia["deposito"].get("tamanho", [0, 0])
        casas_do_celeiro = -(-int(celeiro[0]) // por_casa) * -(-int(celeiro[1]) // por_casa)
        self.casas_livres = int(area["colunas"]) * int(area["linhas"]) - casas_do_celeiro
        self.casas_compradas = 0
        self.blocos = list(jogo["expansao"]["terrenos"])
        self.estat = {"colheitas": 0, "plantios": 0, "unidades_vendidas": 0, "moedas_ganhas": 0, "sementes_compradas": 0}
        self.subiu_em: dict[int, float] = {1: 0.0}
        self.missoes: list[dict] = []
        if com_missoes:
            config = missoes["periodos"]["diaria"]
            elegiveis = [m for m in config["modelos"] if int(m.get("nivel_minimo", 1)) <= 1]
            quantas = min(int(config["quantidade"]), len(elegiveis))
            for i in range(quantas):
                modelo = elegiveis[i % len(elegiveis)]
                self.missoes.append({
                    "estatistica": modelo["estatistica"],
                    "alvo": max(1, valor_da_missao(modelo["alvo"], 1)),
                    "moedas": valor_da_missao(modelo["moedas"], 1),
                    "xp": valor_da_missao(modelo["xp"], 1),
                    "feita": False,
                })

    def acao(self, nome: str) -> float:
        return float(self.jogo["acoes"][nome]["duracao_s"]) + ANDAR_S

    def capacidade(self) -> int:
        return int(self.jogo["economia"]["deposito"]["niveis"][self.deposito]["capacidade"])

    def guardado(self) -> int:
        return sum(self.colheita.values())

    def ganhar_xp(self, quanto: int) -> None:
        self.xp += quanto
        self.xp_total += quanto
        maximo = int(self.jogo["economia"]["niveis"]["nivel_maximo"])
        while self.nivel < maximo and self.xp >= xp_para_subir(self.jogo, self.nivel):
            self.xp -= xp_para_subir(self.jogo, self.nivel)
            self.nivel += 1
            self.subiu_em[self.nivel] = self.t

    def somar(self, chave: str, quanto: int) -> None:
        self.estat[chave] = self.estat.get(chave, 0) + quanto
        for missao in self.missoes:
            if not missao["feita"] and self.estat.get(missao["estatistica"], 0) >= missao["alvo"]:
                missao["feita"] = True
                self.moedas += missao["moedas"]
                self.ganhar_xp(missao["xp"])

    def vender_tudo(self) -> None:
        if self.guardado() == 0:
            return
        self.t += VENDA_S
        total = sum(q * int(self.culturas[c]["preco_venda"]) for c, q in self.colheita.items())
        unidades = self.guardado()
        self.colheita = {}
        self.moedas += total
        self.somar("unidades_vendidas", unidades)
        self.somar("moedas_ganhas", total)
        self.investir()

    def melhor_cultura(self, vagas: int) -> str | None:
        """A cultura liberada que dá mais XP por segundo, entre as que o
        dinheiro compra para pelo menos metade das vagas; sem nenhuma assim, a
        de maior lucro por segundo que der para comprar."""
        ciclo = max(1, len(self.canteiros) + vagas) * (self.acao("plantar") + self.acao("colher"))
        liberadas = [(c, d) for c, d in self.culturas.items() if int(d["nivel_minimo"]) <= self.nivel]
        fartas = [(c, d) for c, d in liberadas if self.moedas // int(d["preco_semente"]) + self.sementes.get(c, 0) >= max(1, vagas // 2)]
        if fartas:
            return max(fartas, key=lambda par: int(par[1]["xp"]) / max(float(par[1]["tempo_crescimento_s"]), ciclo))[0]
        possiveis = [(c, d) for c, d in liberadas if self.moedas >= int(d["preco_semente"]) or self.sementes.get(c, 0) > 0]
        if not possiveis:
            return None
        return max(possiveis, key=lambda par: (int(par[1]["colheita_por_tile"]) * int(par[1]["preco_venda"]) - int(par[1]["preco_semente"])) / max(float(par[1]["tempo_crescimento_s"]), ciclo))[0]

    def investir(self) -> None:
        """Com dinheiro sobrando: celeiro maior e depois o bloco mais barato."""
        niveis = self.jogo["economia"]["deposito"]["niveis"]
        reserva = 12 * max(int(d["preco_semente"]) for d in self.culturas.values() if int(d["nivel_minimo"]) <= self.nivel)
        if self.deposito + 1 < len(niveis) and self.moedas >= int(niveis[self.deposito + 1]["moedas"]) + reserva:
            self.moedas -= int(niveis[self.deposito + 1]["moedas"])
            self.deposito += 1
            self.t += LOJA_S
        for bloco in list(self.blocos):
            casas = int(bloco["colunas"]) * int(bloco["linhas"])
            preco = preco_do_bloco(self.jogo, self.casas_compradas, casas)
            nivel = int(self.jogo["territorio"]["estagios"][estagio_do_bloco(self.jogo, bloco)]["nivel_minimo"])
            if self.nivel >= nivel and self.moedas >= preco + reserva:
                self.moedas -= preco
                self.casas_compradas += casas
                self.casas_livres += casas
                self.blocos.remove(bloco)
                self.t += LOJA_S
            break

    def rodar(self, nivel_alvo: int, limite_s: float) -> None:
        while self.nivel < nivel_alvo and self.t < limite_s:
            fez = False
            # Colher o que amadureceu, vendendo quando o celeiro enche.
            for canteiro in self.canteiros:
                if canteiro[0] is None or canteiro[1] > self.t:
                    continue
                dados = self.culturas[canteiro[0]]
                quantidade = int(dados["colheita_por_tile"])
                if quantidade > self.capacidade():
                    continue
                if self.guardado() + quantidade > self.capacidade():
                    self.vender_tudo()
                self.t += self.acao("colher")
                self.colheita[canteiro[0]] = self.colheita.get(canteiro[0], 0) + quantidade
                canteiro[0] = None
                self.somar("colheitas", 1)
                self.ganhar_xp(int(dados["xp"]))
                fez = True
            vazios = [c for c in self.canteiros if c[0] is None]
            vagas = len(vazios) + self.casas_livres
            if vagas > 0:
                if self.guardado() > 0 and not any(self.sementes.values()):
                    self.vender_tudo()
                cultura = self.melhor_cultura(vagas)
                if cultura is not None:
                    dados = self.culturas[cultura]
                    comprar = min(vagas - self.sementes.get(cultura, 0), self.moedas // int(dados["preco_semente"]))
                    # A semente é paga no próprio plantio (sem ida à Feirinha).
                    if comprar > 0:
                        self.moedas -= comprar * int(dados["preco_semente"])
                        self.sementes[cultura] = self.sementes.get(cultura, 0) + comprar
                        self.somar("sementes_compradas", comprar)
                    while self.sementes.get(cultura, 0) > 0 and (vazios or self.casas_livres > 0):
                        if vazios:
                            canteiro = vazios.pop()
                        else:
                            self.t += self.acao("colocar_terra")
                            self.casas_livres -= 1
                            canteiro = [None, 0.0]
                            self.canteiros.append(canteiro)
                        self.t += self.acao("plantar")
                        self.sementes[cultura] -= 1
                        canteiro[0] = cultura
                        canteiro[1] = self.t + float(dados["tempo_crescimento_s"])
                        self.somar("plantios", 1)
                        fez = True
            if fez:
                continue
            # Nada para colher nem plantar: vende, investe e espera a próxima.
            if self.guardado() > 0:
                self.vender_tudo()
                continue
            prontos = [c[1] for c in self.canteiros if c[0] is not None]
            if not prontos:
                break
            self.t = max(self.t + 1.0, min(prontos))


def simular(jogo: dict, culturas: dict, missoes: dict, nivel_alvo: int, com_missoes: bool = True, limite_s: float = 40 * 3600.0) -> Jogador:
    jogador = Jogador(jogo, culturas, missoes, com_missoes)
    jogador.rodar(nivel_alvo, limite_s)
    return jogador


# --- O documento ---

def tabela(cabecalho: list[str], linhas: list[list[str]]) -> str:
    saida = ["| " + " | ".join(cabecalho) + " |", "| " + " | ".join("---" for _ in cabecalho) + " |"]
    saida += ["| " + " | ".join(linha) + " |" for linha in linhas]
    return "\n".join(saida)


def montar() -> str:
    jogo = ler("jogo.json")
    culturas = ler("culturas.json")
    construcoes = ler("construcoes.json")
    missoes = ler("missoes.json")
    partes: list[str] = []
    partes.append("# Economia\n")
    partes.append("Este arquivo é gerado por `python3 tools/economia.py` a partir de `data/`. "
                  "Não edite à mão: mude os dados e gere de novo. O CI roda `--conferir`, e "
                  "`tests/run_tests.gd` compara as tabelas com os dados.\n")

    # Culturas.
    partes.append("## Culturas\n")
    partes.append("Um plantio é um canteiro. O lucro é a venda de tudo que o canteiro rende menos a semente. "
                  "Por hora vale para quem replanta assim que amadurece.\n")
    linhas = []
    for id_, d in culturas.items():
        t = float(d["tempo_crescimento_s"])
        receita = int(d["colheita_por_tile"]) * int(d["preco_venda"])
        lucro = receita - int(d["preco_semente"])
        linhas.append([
            id_, str(d["nome"]), str(int(d["nivel_minimo"])), tempo(t), str(int(d["preco_semente"])),
            str(int(d["colheita_por_tile"])), str(int(d["preco_venda"])), str(receita), str(lucro),
            numero(lucro * 3600.0 / t), str(int(d["xp"])), numero(int(d["xp"]) * 3600.0 / t),
        ])
    partes.append(tabela(["id", "Cultura", "Nível", "Tempo", "Semente", "Rende", "Venda/un", "Venda", "Lucro", "Lucro/h", "XP", "XP/h"], linhas))
    partes.append("\nAs culturas longas rendem mais por plantio e menos por hora: quem joga de passagem "
                  "planta as longas, quem fica jogando gira as curtas.\n")

    # Níveis.
    partes.append("## Níveis\n")
    niveis = jogo["economia"]["niveis"]
    partes.append(f"XP para passar do nível n ao seguinte: `{niveis['xp_base']} x n^{niveis['expoente']}`, arredondado. "
                  f"Nível máximo: {niveis['nivel_maximo']}.\n")
    ativo = simular(jogo, culturas, missoes, 12)
    linhas = []
    acumulado = 0
    for nivel in range(1, 21):
        falta = xp_para_subir(jogo, nivel)
        acumulado += falta
        libera = [str(d["nome"]) for d in culturas.values() if int(d["nivel_minimo"]) == nivel + 1]
        libera += [str(d["nome"]) for d in construcoes["objetos"].values() if int(d.get("nivel_minimo", 1)) == nivel + 1]
        libera += [str(d["nome"]) for d in construcoes["ferramentas"].values() if int(d.get("nivel_minimo", 1)) == nivel + 1]
        libera += [str(e["nome"]) for e in jogo["territorio"]["estagios"] if int(e["nivel_minimo"]) == nivel + 1]
        chegou = ativo.subiu_em.get(nivel + 1)
        linhas.append([f"{nivel} → {nivel + 1}", numero(falta), numero(acumulado), tempo(chegou) if chegou is not None else "", ", ".join(libera)])
    partes.append(tabela(["Nível", "XP do nível", "XP acumulado", "Jogo ativo até aqui", "Libera"], linhas))
    partes.append("\n\"Jogo ativo até aqui\" é o tempo da simulação abaixo, sem parar de jogar; depois do nível 12 ela não segue.\n")

    # Simulação.
    partes.append(f"## Jogador novo até o nível {NIVEL_ALVO}\n")
    com = simular(jogo, culturas, missoes, NIVEL_ALVO)
    sem = simular(jogo, culturas, missoes, NIVEL_ALVO, com_missoes=False)
    partes.append(f"Meta: cerca de {META_MIN} minutos de jogo ativo. A simulação joga sem parar: colhe o que amadureceu, "
                  "vende quando o celeiro enche, compra a semente que dá mais XP por segundo entre as liberadas, "
                  "planta em todo canteiro vazio, e com dinheiro sobrando melhora o celeiro e compra o bloco mais barato. "
                  f"Cada ação leva o tempo de `data/jogo.json` mais {str(ANDAR_S).replace(".", ",")} s de caminhada; a Feirinha (celeiro e terrenos) leva {LOJA_S:.0f} s, a semente é paga no plantio e a venda {VENDA_S:.0f} s.\n")
    linhas = []
    for nivel in range(2, NIVEL_ALVO + 1):
        linhas.append([str(nivel), tempo(com.subiu_em[nivel]) if nivel in com.subiu_em else "", tempo(sem.subiu_em[nivel]) if nivel in sem.subiu_em else ""])
    partes.append(tabela(["Chega ao nível", "Com as missões do dia", "Sem missões"], linhas))
    partes.append(f"\nResultado: nível {NIVEL_ALVO} em {tempo(com.subiu_em.get(NIVEL_ALVO, 0))} com as missões diárias "
                  f"e {tempo(sem.subiu_em.get(NIVEL_ALVO, 0))} sem elas.\n")

    # Celeiro.
    partes.append("## Celeiro\n")
    linhas = []
    for indice, d in enumerate(jogo["economia"]["deposito"]["niveis"]):
        linhas.append([str(indice + 1), numero(int(d["capacidade"])), numero(int(d["moedas"]))])
    partes.append(tabela(["Nível", "Capacidade", "Custo da melhoria"], linhas))
    partes.append("")

    # Território.
    partes.append("## Território\n")
    casa = jogo["territorio"]["casa"]
    partes.append(f"Preço da próxima casa para quem já comprou k: `{casa['moedas_base']} x (1 + k/{casa['escala']})^{casa['expoente']}`, arredondado. "
                  f"O bloco inteiro sai com {jogo['territorio']['desconto_do_bloco_pct']}% de desconto sobre a soma das casas que faltam. "
                  "O nível pedido é o do estágio.\n")
    linhas = []
    for estagio in jogo["territorio"]["estagios"]:
        x, y, largura, altura = estagio["limite"]
        linhas.append([str(estagio["id"]), str(estagio["nome"]), str(int(estagio["nivel_minimo"])), f"{largura} x {altura}", str(largura * altura)])
    partes.append(tabela(["id", "Estágio", "Nível", "Tamanho", "Casas"], linhas))
    partes.append("\nPreço de uma casa conforme o jogador cresce:\n")
    linhas = [[str(k), numero(preco_da_casa(jogo, k))] for k in (0, 10, 25, 50, 100, 150, 200, 300, 400, 500, 539)]
    partes.append(tabela(["Casas já compradas", "Preço da próxima"], linhas))
    partes.append("\nBlocos, comprados na ordem de `data/jogo.json` (o preço real depende de quantas casas o jogador já tem):\n")
    linhas = []
    compradas = 0
    total = 0
    for bloco in jogo["expansao"]["terrenos"]:
        casas = int(bloco["colunas"]) * int(bloco["linhas"])
        preco = preco_do_bloco(jogo, compradas, casas)
        total += preco
        estagio = jogo["territorio"]["estagios"][estagio_do_bloco(jogo, bloco)]
        linhas.append([str(bloco["id"]), str(bloco["nome"]), str(estagio["nome"]), str(int(estagio["nivel_minimo"])), str(casas), numero(preco), numero(total)])
        compradas += casas
    partes.append(tabela(["id", "Bloco", "Estágio", "Nível", "Casas", "Preço", "Acumulado"], linhas))
    partes.append("")

    # Construções.
    partes.append("## Construções, decorações e ferramentas\n")
    linhas = []
    for id_, d in construcoes["objetos"].items():
        efeito = ""
        if "efeito" in d:
            efeito = ", ".join(f"{k} {v}" for k, v in d["efeito"].items())
        if "producao" in d:
            p = d["producao"]
            efeito = f"{p['moedas']} moedas e {p['xp']} XP a cada {tempo(p['intervalo_s'])}, até {p['maximo']} ({numero(p['moedas'] * 3600 / p['intervalo_s'])} moedas/h)"
        tamanho = d.get("tamanho", [1, 1])
        preco = f"{int(d['gemas'])} Gemas" if int(d.get("gemas", 0)) > 0 else numero(int(d.get("moedas", 0)))
        total = preco if int(d.get("gemas", 0)) > 0 else numero(custo_total_do_objeto(d, construcoes))
        linhas.append([id_, str(d["nome"]), {"construcao": "Construção", "animal": "Animal"}.get(d.get("tipo"), "Decoração"),
                       f"{tamanho[0]} x {tamanho[1]}", preco, total, str(int(d.get("nivel_minimo", 1))),
                       str(int(d["limite"])) if int(d.get("limite", 0)) > 0 else "sem limite", efeito])
    partes.append(tabela(["id", "Item", "Tipo", "Unidades (0,5 m)", "Preço (inicial, se tem obra)", "Total com materiais", "Nível", "Limite", "Efeito"], linhas))
    partes.append("")

    # Obras por etapas.
    materiais = construcoes.get("materiais", {})
    partes.append("## Obras por etapas\n")
    partes.append("Banca, poço e galinheiro são construídos em etapas: o preço da tabela acima é o custo inicial, e cada etapa pede materiais. Os materiais não ocupam o depósito.\n")
    linhas = []
    for id_, d in construcoes["objetos"].items():
        for indice, etapa in enumerate(d.get("obra", {}).get("etapas", [])):
            receita = ", ".join(f"{q} {materiais[m]['nome_plural'].lower() if q != 1 else materiais[m]['nome'].lower()}" for m, q in etapa["materiais"].items())
            valor = sum(int(q) * int(materiais[m].get("gemas", 0)) for m, q in etapa["materiais"].items())
            linhas.append([str(d["nome"]), f"{indice + 1}. {etapa['nome']}", receita, f"{numero(valor)} Gemas"])
    partes.append(tabela(["Obra", "Etapa", "Materiais", "Completar com Gemas"], linhas))
    partes.append("")
    achados = construcoes.get("achados", {})
    lista = achados.get("materiais", [])
    linhas = [[str(m["nome"]), f"{int(m.get('gemas', 0))} Gemas", str(int(m.get("nivel_minimo", 1))),
               f"{lista.count(id_)} de {len(lista)}"] for id_, m in materiais.items()]
    partes.append(tabela(["Material", "Preço (Gemas)", "Nível", "Vezes no rodízio do achado"], linhas))
    partes.append("")
    partes.append(f"Material não é vendido por moedas (Vitor, 2026-12-13). Achado: a cada {achados.get('a_cada_colheitas', 0)} colheitas o jogador ganha 1 material, seguindo o rodízio acima (mais tábua e prego, que as obras pedem mais). Presente de amigo pode levar materiais junto (quantidade em `data/social.json`). Quem tem pressa completa com Gemas.\n")
    linhas = []
    for id_, d in construcoes["ferramentas"].items():
        efeito = d.get("efeito", {})
        texto = f"{efeito['acao']}: {efeito['duracao_pct']}% do tempo" if "acao" in efeito else f"anda a {efeito.get('velocidade_pct', 100)}% da velocidade"
        linhas.append([id_, str(d["nome"]), numero(int(d.get("moedas", 0))), str(int(d.get("nivel_minimo", 1))), texto])
    partes.append(tabela(["id", "Ferramenta", "Preço", "Nível", "Efeito"], linhas))
    partes.append("")

    # Missões.
    partes.append("## Missões\n")
    partes.append("Cada número é `base + por_nivel x (nível - 1)`, com o nível do jogador quando o período começou. "
                  f"O dia vira à meia-noite de Brasília (UTC{int(missoes['deslocamento_do_dia_h']):+d}), a semana na segunda e o mês no dia 1, pelo relógio do servidor.\n")
    nomes = {"diaria": "Diárias", "semanal": "Semanais", "mensal": "Mensais"}
    for tipo, config in missoes["periodos"].items():
        partes.append(f"### {nomes.get(tipo, tipo)} ({config['quantidade']} por período)\n")
        linhas = []
        for m in config["modelos"]:
            linhas.append([str(m["id"]), str(m["texto"]).replace("%d", "N"), str(int(m.get("nivel_minimo", 1))),
                           f"{m['alvo'][0]} + {m['alvo'][1]}/nível", f"{m['moedas'][0]} + {m['moedas'][1]}/nível", f"{m['xp'][0]} + {m['xp'][1]}/nível"])
        partes.append(tabela(["id", "Missão", "Nível", "Alvo", "Moedas", "XP"], linhas))
        partes.append("")
    partes.append("### Conquistas\n")
    linhas = []
    for c in missoes["conquistas"]:
        marcos = "; ".join(f"{numero(m['alvo'])} → {numero(m['moedas'])} moedas, {numero(m['xp'])} XP" for m in c["marcos"])
        linhas.append([str(c["id"]), str(c["nome"]), str(c["estatistica"]), marcos])
    partes.append(tabela(["id", "Conquista", "Conta", "Marcos"], linhas))
    meta = missoes["meta_coletiva"]
    partes.append("\n### Meta da semana com os amigos\n")
    partes.append(f"O alvo é {meta['alvo_por_participante']} unidades colhidas por participante (o jogador mais os amigos que colheram na semana, até {meta['maximo_de_participantes']}). "
                  f"Quem colheu pelo menos {meta['minimo_para_resgatar']} unidades na semana resgata, com a meta batida, "
                  f"{meta['moedas'][0]} + {meta['moedas'][1]}/nível moedas e {meta['xp'][0]} + {meta['xp'][1]}/nível XP, "
                  f"com {meta['bonus_por_amigo_pct']}% a mais para cada amigo que colheu junto. Participa quem colheu alguma coisa na semana.\n")
    return "\n".join(partes).rstrip() + "\n"


def main() -> int:
    if "--simular" in sys.argv:
        jogo, culturas, missoes = ler("jogo.json"), ler("culturas.json"), ler("missoes.json")
        for com in (True, False):
            jogador = simular(jogo, culturas, missoes, 12, com_missoes=com)
            print("com missões" if com else "sem missões", {n: tempo(t) for n, t in jogador.subiu_em.items()}, "moedas", jogador.moedas, "canteiros", len(jogador.canteiros))
        return 0
    texto = montar()
    if "--conferir" in sys.argv:
        atual = DESTINO.read_text(encoding="utf-8") if DESTINO.exists() else ""
        if atual != texto:
            print("docs/ECONOMIA.md não bate com data/. Rode: python3 tools/economia.py", file=sys.stderr)
            return 1
        print("docs/ECONOMIA.md confere com data/.")
        return 0
    DESTINO.write_text(texto, encoding="utf-8")
    print(f"Escrito {DESTINO.relative_to(RAIZ)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
