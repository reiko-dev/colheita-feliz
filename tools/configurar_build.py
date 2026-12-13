#!/usr/bin/env python3
"""Prepara o projeto para o build de um ambiente (dev ou producao).

- data/servidor.json: URL e chave pública do Supabase do ambiente, vindas de
  SUPABASE_URL e SUPABASE_CHAVE_PUBLICA. Sem elas, dev mantém o arquivo do
  repositório e produção para com erro (nunca publicar produção apontando
  para o banco errado).
  PAGINA_DE_RETORNO (opcional) troca a página para onde o Google devolve quem
  entra pelo celular; sem ela, fica a do repositório.
- data/build.json: versão, build, commit e ambiente. O jogo mostra a versão
  nas Opções e na tela de abertura, e a telemetria manda junto com cada
  evento e erro. O Publicar Web copia o arquivo para /versao.json.
- assets/ui/abertura.png: a tela de abertura (boot splash) com a versão,
  desenhada por tools/abertura.py.
- Com --android: version/code e version/name do preset Android em
  export_presets.cfg (tools/gerar_apk.sh desfaz depois do export).

Versão e build sobem sozinhos a cada release (regra do Vitor, 2026-12-08):
- build = número de commits até o commit publicado (`git rev-list --count`)
  mais DESLOCAMENTO_DO_BUILD.
  Só cresce no main, é o mesmo no CI e no Mac, e vira o version/code do
  Android. Precisa do histórico completo (checkout com fetch-depth: 0).
- versão = application/config/version (MAJOR.MINOR, ex. "0.1") + "." + build,
  ex. 0.1.412. Para subir MAJOR ou MINOR, troque config/version no
  project.godot. Uma tag de produção tem de ser v<versão> do seu commit; o
  script recusa a tag que não bate.

    python3 tools/configurar_build.py --ambiente dev|producao [--android]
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
    """MAJOR.MINOR de application/config/version (um terceiro número é ignorado)."""
    texto = (RAIZ / "project.godot").read_text(encoding="utf-8")
    achado = re.search(r'^config/version="([^"]*)"', texto, re.M)
    partes = (achado.group(1) if achado else "0.0").split(".")
    if len(partes) < 2 or not all(p.isdigit() for p in partes[:2]):
        raise SystemExit(f"config/version precisa ser MAJOR.MINOR, veio {achado.group(1) if achado else 'nada'}")
    return f"{int(partes[0])}.{int(partes[1])}"


# Somado à contagem de commits. Em 08/12/2026 a versão 0.1.124 saiu de um
# branch (124 commits) que depois entrou no main como um commit só, e o main
# ficou em 114. O deslocamento mantém o build do main acima do que já foi
# publicado. Nunca diminua este número.
# Em 11/12/2026 a prévia 0.2.208 saiu do branch do PR 61; em 13/12 o main
# estava em 194, então o deslocamento subiu de 10 para 30.
DESLOCAMENTO_DO_BUILD = 30


def numero_do_build():
    """Commits até HEAD mais o deslocamento. Recusa clone raso, que daria um número errado."""
    try:
        raso = subprocess.check_output(["git", "rev-parse", "--is-shallow-repository"], cwd=RAIZ, text=True).strip()
        contagem = subprocess.check_output(["git", "rev-list", "--count", "HEAD"], cwd=RAIZ, text=True).strip()
    except (OSError, subprocess.CalledProcessError):
        raise SystemExit("ERRO: o build number vem do git; rode dentro do clone do repositório.")
    if raso == "true":
        raise SystemExit("ERRO: clone raso. O build number precisa do histórico inteiro (git fetch --unshallow ou fetch-depth: 0).")
    return int(contagem) + DESLOCAMENTO_DO_BUILD


def commit_atual():
    if os.environ.get("GITHUB_SHA"):
        return os.environ["GITHUB_SHA"]
    try:
        return subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=RAIZ, text=True).strip()
    except (OSError, subprocess.CalledProcessError):
        return ""


def calcular_versao(build):
    return f"{versao_do_projeto()}.{build}"


def conferir_tag(ref, versao):
    """A tag de produção tem de ser a versão do commit, para não publicar dois nomes."""
    if ref.startswith("refs/tags/"):
        tag = ref.removeprefix("refs/tags/")
        if tag != f"v{versao}":
            raise SystemExit(f"ERRO: a tag {tag} não bate com a versão deste commit. Use a tag v{versao}.")


def atualizar_preset_android(versao, build):
    caminho = RAIZ / "export_presets.cfg"
    texto = caminho.read_text(encoding="utf-8")
    inicio = texto.find('platform="Android"')
    if inicio < 0:
        raise SystemExit("ERRO: export_presets.cfg sem preset Android.")
    opcoes = texto.find("options]", inicio)
    fim = texto.find("\n[preset.", opcoes)
    fim = len(texto) if fim < 0 else fim
    trecho = texto[opcoes:fim]
    trecho, n_codigo = re.subn(r"^version/code=.*$", f"version/code={build}", trecho, flags=re.M)
    trecho, n_nome = re.subn(r'^version/name=.*$', f'version/name="{versao}"', trecho, flags=re.M)
    if n_codigo != 1 or n_nome != 1:
        raise SystemExit("ERRO: não achei version/code e version/name no preset Android.")
    caminho.write_text(texto[:opcoes] + trecho + texto[fim:], encoding="utf-8")
    print(f"Android: version/code={build}, version/name={versao}")


def main():
    argumentos = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    argumentos.add_argument("--ambiente", required=True, choices=["dev", "producao"])
    argumentos.add_argument("--android", action="store_true", help="atualiza version/code e version/name do preset Android")
    argumentos.add_argument("--sem-abertura", action="store_true", help="não redesenha a tela de abertura (só para testes)")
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
    numero = numero_do_build()
    versao = calcular_versao(numero)
    conferir_tag(os.environ.get("GITHUB_REF", ""), versao)
    build = {
        "versao": versao,
        "build": numero,
        "commit": commit[:12],
        "ambiente": opcoes.ambiente,
        "gerado_em": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
    }
    (RAIZ / "data/build.json").write_text(json.dumps(build, indent="\t") + "\n", encoding="utf-8")
    print(f"Versão {versao}, build {numero} ({build['ambiente']})")
    if not opcoes.sem_abertura:
        sys.path.insert(0, str(RAIZ / "tools"))
        import abertura
        abertura.desenhar(RAIZ / "assets/ui/abertura.png", versao, numero, opcoes.ambiente)
    if opcoes.android:
        atualizar_preset_android(versao, numero)
    return 0


if __name__ == "__main__":
    sys.exit(main())
