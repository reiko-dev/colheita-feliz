#!/usr/bin/env bash
# Publica exclusivamente a prévia Web (R2 colheita-web-dev).
# O operador deve conferir CI, migrações e rollback antes do --execute.
set -euo pipefail

if [ "$#" -ne 3 ] || { [ "$3" != "--dry-run" ] && [ "$3" != "--execute" ]; }; then
  echo "Uso: $0 <pasta web-dev> <commit SHA completo> --dry-run|--execute" >&2
  exit 2
fi
web="$1"
sha="$2"
mode="$3"
bucket="colheita-web-dev"

python3 - "$web" "$sha" <<'PY'
import json, pathlib, re, sys
root = pathlib.Path(sys.argv[1])
sha = sys.argv[2]
if not re.fullmatch(r"[0-9a-f]{40}", sha):
    sys.exit("Commit esperado deve ser o SHA completo.")
for name in ("index.html", "index.js", "index.wasm", "index.pck", "versao.json"):
    p = root / name
    if not p.is_file() or p.is_symlink() or not p.stat().st_size:
        sys.exit("Artefato incompleto: " + name)
for p in root.iterdir():
    if not p.is_file() or p.is_symlink() or not re.fullmatch(r"[A-Za-z0-9_.-]+", p.name) or p.name.startswith("."):
        sys.exit("Entrada inesperada no artefato: " + p.name)
v = json.loads((root / "versao.json").read_text())
if v.get("ambiente") != "dev" or v.get("commit") != sha[:12]:
    sys.exit("Artefato não corresponde ao commit/alvo dev esperado: " + str(v))
print(json.dumps(v, ensure_ascii=False))
PY

tipo() {
  case "$1" in
    *.html) echo 'text/html; charset=utf-8' ;;
    *.js) echo 'application/javascript' ;;
    *.wasm) echo 'application/wasm' ;;
    *.pck) echo 'application/octet-stream' ;;
    *.json) echo 'application/json' ;;
    *.png) echo 'image/png' ;;
    *.svg) echo 'image/svg+xml' ;;
    *.ico) echo 'image/x-icon' ;;
    *.css) echo 'text/css; charset=utf-8' ;;
    *.webmanifest) echo 'application/manifest+json' ;;
    *) echo 'application/octet-stream' ;;
  esac
}

enviar() {
  local nome="$1" cache="$2" mime
  mime="$(tipo "$nome")"
  printf '→ %s/%s | %s | %s\n' "$bucket" "$nome" "$mime" "$cache"
  if [ "$mode" = "--execute" ]; then
    npx --no-install wrangler r2 object put "$bucket/$nome" \
      --file "$web/$nome" --content-type "$mime" --cache-control "$cache" --remote
  fi
}

for f in "$web"/*; do
  nome="$(basename "$f")"
  case "$nome" in index.html|versao.json) continue ;; esac
  enviar "$nome" 'public, max-age=300'
done
# Entradas por último; o procedimento não é atômico, pois os nomes são fixos.
enviar versao.json 'no-cache'
enviar index.html 'no-cache'
echo "FIM_OK ($mode)"
