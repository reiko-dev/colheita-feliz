#!/usr/bin/env python3
"""Publica a configuração de economia (data/) no banco, como migração.

O cliente lê data/*.json direto. O servidor lê a tabela public.config_jogo.
Este script garante que os dois usam a mesma fonte: ele gera uma migração em
supabase/migrations/ com o conteúdo atual de data/jogo.json,
data/culturas.json, data/social.json, data/construcoes.json,
data/missoes.json, data/monetizacao.json e data/season.json.

Uso:
    python3 tools/publicar_config.py             # gera a migração se data/ mudou
    python3 tools/publicar_config.py --conferir  # sai com 1 se falta publicar

Rode depois de mudar qualquer número em data/ e faça commit da migração
gerada. O CI roda --conferir.
"""

import hashlib
import json
import re
import sys
from datetime import datetime, timezone
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
MIGRACOES = RAIZ / "supabase" / "migrations"
FONTES = {
    "jogo": RAIZ / "data" / "jogo.json",
    "culturas": RAIZ / "data" / "culturas.json",
    "social": RAIZ / "data" / "social.json",
    "construcoes": RAIZ / "data" / "construcoes.json",
    "missoes": RAIZ / "data" / "missoes.json",
    "monetizacao": RAIZ / "data" / "monetizacao.json",
    "season": RAIZ / "data" / "season.json",
}
MARCA = "-- hash-da-config: "


# Campos das culturas que são só de apresentação (modelos e alturas de cada
# fase). O servidor não usa, e sem eles trocar um modelo não pede publicação.
SO_DO_CLIENTE = ("fases",)
SO_DO_CLIENTE_NOS_OBJETOS = ("modelo", "modelo_por_codigo", "altura", "placeholder", "icone")


def carregar() -> dict:
    config = {chave: json.loads(caminho.read_text(encoding="utf-8")) for chave, caminho in FONTES.items()}
    config["culturas"] = {
        cultura: {campo: valor for campo, valor in dados.items() if campo not in SO_DO_CLIENTE}
        for cultura, dados in config["culturas"].items()
    }
    # Nas construções, modelo, altura e a marca de provisório também são só do cliente.
    for grupo in ("objetos", "ferramentas"):
        config["construcoes"][grupo] = {
            item: {campo: valor for campo, valor in dados.items() if campo not in SO_DO_CLIENTE_NOS_OBJETOS}
            for item, dados in config["construcoes"].get(grupo, {}).items()
        }
    return config


def canonico(dados) -> str:
    return json.dumps(dados, ensure_ascii=False, sort_keys=True, separators=(",", ":"))


def hash_de(dados) -> str:
    return hashlib.sha256(canonico(dados).encode("utf-8")).hexdigest()


def ultimo_hash_publicado() -> str:
    """Hash gravado na migração de configuração mais recente, ou ''."""
    for arquivo in sorted(MIGRACOES.glob("*_config_do_jogo.sql"), reverse=True):
        for linha in arquivo.read_text(encoding="utf-8").splitlines():
            if linha.startswith(MARCA):
                return linha[len(MARCA):].strip()
    return ""


def sql_da_migracao(config: dict, hash_total: str) -> str:
    linhas = [
        "-- Configuração de economia publicada a partir de data/.",
        "-- Arquivo gerado por tools/publicar_config.py. Não edite à mão.",
        MARCA + hash_total,
        "",
    ]
    for chave, dados in config.items():
        texto = canonico(dados)
        # O JSON vai entre $cfg$...$cfg$; a marca não pode aparecer nele.
        assert "$cfg$" not in texto
        linhas += [
            "insert into public.config_jogo (chave, dados, hash)",
            f"values ('{chave}', $cfg${texto}$cfg$::jsonb, '{hash_de(dados)}')",
            "on conflict (chave) do update",
            "set dados = excluded.dados, hash = excluded.hash, publicado_em = now();",
            "",
        ]
    return "\n".join(linhas)


def proximo_nome() -> Path:
    """Nome com carimbo de tempo depois de todas as migrações que já existem."""
    carimbo = int(datetime.now(timezone.utc).strftime("%Y%m%d%H%M%S"))
    for arquivo in MIGRACOES.glob("*.sql"):
        achado = re.match(r"(\d{14})_", arquivo.name)
        if achado:
            carimbo = max(carimbo, int(achado.group(1)) + 1)
    return MIGRACOES / f"{carimbo}_config_do_jogo.sql"


def main() -> int:
    config = carregar()
    hash_total = hash_de(config)
    publicado = ultimo_hash_publicado()
    if "--conferir" in sys.argv:
        if publicado == hash_total:
            print("Configuração em dia com data/.")
            return 0
        print("data/ mudou e a configuração não foi publicada.")
        print("Rode: python3 tools/publicar_config.py e faça commit da migração.")
        return 1
    if publicado == hash_total:
        print("Nada a publicar: a última migração já tem este conteúdo.")
        return 0
    destino = proximo_nome()
    destino.write_text(sql_da_migracao(config, hash_total), encoding="utf-8")
    print(f"Migração gerada: {destino.relative_to(RAIZ)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
