#!/usr/bin/env python3
"""Monitor de produção do Colheita Feliz.

Roda no GitHub Actions (.github/workflows/monitor.yml) e confere:

1. O site da versão Web responde (WEB_URL) e o motor (index.wasm) está lá.
2. O Supabase responde (SUPABASE_URL + SUPABASE_CHAVE_PUBLICA, /auth/v1/health).
3. O resumo da última hora (função resumo_da_operacao, com a chave secreta
   SUPABASE_CHAVE_SECRETA): erros do cliente acima do limite viram alerta.
4. Com --limpar, apaga eventos e erros velhos (limpar_operacao_antiga).

Cada conferência só roda se as variáveis dela existirem. Sai com 0 e escreve
em $GITHUB_OUTPUT `alerta=` com o texto do problema (vazio se está tudo bem)
e o resumo em $GITHUB_STEP_SUMMARY. Só usa a biblioteca padrão.

    python3 tools/monitor.py [--horas 1] [--limpar]
"""

import argparse
import json
import os
import sys
import urllib.error
import urllib.request

TEMPO_LIMITE_S = 20


def pedir(url, metodo="GET", corpo=None, cabecalhos=None):
    dados = json.dumps(corpo).encode() if corpo is not None else None
    pedido = urllib.request.Request(url, data=dados, method=metodo, headers=cabecalhos or {})
    if dados is not None:
        pedido.add_header("Content-Type", "application/json")
    pedido.add_header("User-Agent", "colheita-feliz-monitor")
    try:
        with urllib.request.urlopen(pedido, timeout=TEMPO_LIMITE_S) as resposta:
            return resposta.status, resposta.read()
    except urllib.error.HTTPError as erro:
        return erro.code, erro.read()
    except Exception as erro:  # sem rede, DNS, tempo esgotado
        return 0, str(erro).encode()


def conferir_site(url, problemas, linhas):
    base = url.rstrip("/")
    codigo, _ = pedir(base + "/")
    linhas.append(f"- Site `{base}`: HTTP {codigo}")
    if codigo != 200:
        problemas.append(f"O site da versão Web não respondeu (HTTP {codigo}).")
        return
    codigo, _ = pedir(base + "/index.wasm", metodo="HEAD")
    linhas.append(f"- Motor `index.wasm`: HTTP {codigo}")
    if codigo != 200:
        problemas.append(f"O site abriu mas o index.wasm não (HTTP {codigo}).")


def conferir_supabase(url, chave, problemas, linhas):
    codigo, _ = pedir(url.rstrip("/") + "/auth/v1/health", cabecalhos={"apikey": chave})
    linhas.append(f"- Supabase Auth: HTTP {codigo}")
    if codigo != 200:
        problemas.append(f"O Supabase (Auth) não respondeu (HTTP {codigo}).")


def chamar_rpc(url, chave_secreta, funcao, parametros):
    cabecalhos = {"apikey": chave_secreta, "Authorization": f"Bearer {chave_secreta}"}
    codigo, corpo = pedir(f"{url.rstrip('/')}/rest/v1/rpc/{funcao}", "POST", parametros, cabecalhos)
    try:
        return codigo, json.loads(corpo or b"null")
    except json.JSONDecodeError:
        return codigo, corpo.decode(errors="replace")[:300]


def avaliar_resumo(resumo, limite_erros, limite_jogadores, problemas, linhas):
    """Separado para ser testado sem rede."""
    linhas.append(
        f"- Última(s) {resumo.get('horas')} h: {resumo.get('jogadores_ativos', 0)} jogadores ativos, "
        f"{resumo.get('jogadores_novos', 0)} novos, {resumo.get('operacoes', 0)} operações, "
        f"{resumo.get('eventos', 0)} eventos, {resumo.get('erros', 0)} erros do cliente "
        f"em {resumo.get('jogadores_com_erro', 0)} jogadores"
    )
    for erro in resumo.get("erros_mais_frequentes", []):
        linhas.append(f"  - {erro.get('vezes')}x ({erro.get('jogadores')} jog.) `{erro.get('origem')}`: {erro.get('mensagem')}")
    if int(resumo.get("erros", 0)) > limite_erros:
        problemas.append(f"{resumo.get('erros')} erros do cliente na janela (limite {limite_erros}).")
    if int(resumo.get("jogadores_com_erro", 0)) > limite_jogadores:
        problemas.append(f"{resumo.get('jogadores_com_erro')} jogadores com erro na janela (limite {limite_jogadores}).")


def main():
    argumentos = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    argumentos.add_argument("--horas", type=int, default=1)
    argumentos.add_argument("--limpar", action="store_true")
    opcoes = argumentos.parse_args()

    env = os.environ
    problemas, linhas = [], []

    if env.get("WEB_URL"):
        conferir_site(env["WEB_URL"], problemas, linhas)
    url = env.get("SUPABASE_URL", "")
    if url and env.get("SUPABASE_CHAVE_PUBLICA"):
        conferir_supabase(url, env["SUPABASE_CHAVE_PUBLICA"], problemas, linhas)
    secreta = env.get("SUPABASE_CHAVE_SECRETA", "")
    if url and secreta:
        codigo, resumo = chamar_rpc(url, secreta, "resumo_da_operacao", {"p_horas": opcoes.horas})
        if codigo == 200 and isinstance(resumo, dict):
            avaliar_resumo(
                resumo,
                int(env.get("LIMITE_ERROS") or 200),
                int(env.get("LIMITE_JOGADORES_COM_ERRO") or 20),
                problemas,
                linhas,
            )
        else:
            problemas.append(f"O resumo da operação falhou (HTTP {codigo}): {resumo}")
        if opcoes.limpar:
            codigo, limpos = chamar_rpc(url, secreta, "limpar_operacao_antiga", {})
            linhas.append(f"- Limpeza dos dados velhos: HTTP {codigo} {limpos}")
    if not linhas:
        linhas.append("- Nada configurado ainda: defina as variáveis do ambiente `operacao` (ver docs/OPERACAO.md).")

    relatorio = "\n".join(["## Monitor de produção", ""] + linhas)
    if problemas:
        relatorio += "\n\n### Problemas\n" + "\n".join(f"- {p}" for p in problemas)
    print(relatorio)
    if env.get("GITHUB_STEP_SUMMARY"):
        with open(env["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as arquivo:
            arquivo.write(relatorio + "\n")
    if env.get("GITHUB_OUTPUT"):
        with open(env["GITHUB_OUTPUT"], "a", encoding="utf-8") as arquivo:
            arquivo.write("alerta<<FIM\n" + "\n".join(problemas) + "\nFIM\n")
            arquivo.write("relatorio<<FIM\n" + relatorio + "\nFIM\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
