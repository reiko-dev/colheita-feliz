#!/usr/bin/env python3
"""Prepara o projeto para o build de um ambiente (dev ou producao).

- data/servidor.json: URL e chave pública do Supabase do ambiente, vindas de
  SUPABASE_URL e SUPABASE_CHAVE_PUBLICA. Sem elas, dev mantém o arquivo do
  repositório e produção para com erro (nunca publicar produção apontando
  para o banco errado).
  PAGINA_DE_RETORNO (opcional) troca a página para onde o Google devolve quem
  entra pelo celular; sem ela, fica a do repositório.
- data/build.json: versão, commit e ambiente, que a telemetria manda junto
  com cada evento e erro. A versão vem da tag (v1.2.3 -> 1.2.3) ou, fora de
  tag, de application/config/version + "-dev.<commit curto>".

    python3 tools/configurar_build.py --ambiente dev|producao
"""

import argparse
import json
import os
import re
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent


def versao_do_projeto():
    texto = (RAIZ / "project.godot").read_text(encoding="utf-8")
    achado = re.search(r'^config/version="([^"]*)"', texto, re.M)
    return achado.group(1) if achado else "0.0.0"


def commit_atual():
    if os.environ.get("GITHUB_SHA"):
        return os.environ["GITHUB_SHA"]
    try:
        return subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=RAIZ, text=True).strip()
    except (OSError, subprocess.CalledProcessError):
        return ""


def calcular_versao(ref, commit):
    if ref.startswith("refs/tags/v"):
        return ref.removeprefix("refs/tags/v")
    curto = commit[:7] if commit else "local"
    return f"{versao_do_projeto()}-dev.{curto}"


def main():
    argumentos = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    argumentos.add_argument("--ambiente", required=True, choices=["dev", "producao"])
    opcoes = argumentos.parse_args()

    url = os.environ.get("SUPABASE_URL", "").strip()
    chave = os.environ.get("SUPABASE_CHAVE_PUBLICA", "").strip()
    if url and chave:
        if chave.startswith("sb_secret_") or "service_role" in chave:
            print("ERRO: SUPABASE_CHAVE_PUBLICA parece uma chave secreta. O cliente só leva a chave pública.")
            return 1
        servidor = {"url": url, "chave_publica": chave}
        # Página para onde o Google devolve quem entra pelo celular
        # (site/retorno.html). Sem a variável, vale a do repositório.
        retorno = os.environ.get("PAGINA_DE_RETORNO", "").strip()
        if not retorno:
            try:
                atual = json.loads((RAIZ / "data/servidor.json").read_text(encoding="utf-8"))
                retorno = str(atual.get("pagina_de_retorno", ""))
            except (OSError, ValueError):
                retorno = ""
        if retorno:
            servidor["pagina_de_retorno"] = retorno
        (RAIZ / "data/servidor.json").write_text(json.dumps(servidor, indent="\t") + "\n", encoding="utf-8")
        print(f"Servidor do ambiente {opcoes.ambiente}: {url}")
    elif opcoes.ambiente == "producao":
        print("ERRO: produção precisa de SUPABASE_URL e SUPABASE_CHAVE_PUBLICA nas variáveis do ambiente.")
        return 1
    else:
        print("Sem SUPABASE_URL do ambiente: o build usa data/servidor.json do repositório.")

    commit = commit_atual()
    build = {
        "versao": calcular_versao(os.environ.get("GITHUB_REF", ""), commit),
        "commit": commit[:12],
        "ambiente": opcoes.ambiente,
        "gerado_em": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
    }
    (RAIZ / "data/build.json").write_text(json.dumps(build, indent="\t") + "\n", encoding="utf-8")
    print(f"Versão {build['versao']} ({build['ambiente']})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
