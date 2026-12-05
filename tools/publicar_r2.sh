#!/usr/bin/env bash
# Publica o build Web e as páginas legais num bucket do Cloudflare R2.
#
# Uso: tools/publicar_r2.sh <pasta do build web> <pasta site/>
#
# Variáveis:
#   R2_CONTA               ID da conta do Cloudflare (endpoint S3 do R2)
#   R2_BUCKET              Nome do bucket (um por ambiente)
#   AWS_ACCESS_KEY_ID      Chave de API do R2 (só escrita no bucket)
#   AWS_SECRET_ACCESS_KEY  Segredo da chave de API do R2
#   SIMULAR=1              Só mostra os comandos, não envia nada
#
# O Godot usa nomes fixos (index.wasm, index.pck...), então os arquivos vão
# com cache curto, e index.html e versao.json sem cache, enviados por último:
# quem abrir o jogo durante a publicação ainda recebe o index antigo, e o
# novo só aparece quando o resto já está no bucket. As páginas de site/ vão
# em /legal/.

set -euo pipefail

if [ "$#" -ne 2 ]; then
  echo "uso: $0 <pasta do build web> <pasta site/>" >&2
  exit 2
fi

WEB="$1"
SITE="$2"
SIMULAR="${SIMULAR:-}"

for pasta in "$WEB" "$SITE"; do
  if [ ! -d "$pasta" ]; then
    echo "pasta não encontrada: $pasta" >&2
    exit 2
  fi
done
for arquivo in index.html index.wasm index.pck index.js versao.json; do
  if [ ! -f "$WEB/$arquivo" ]; then
    echo "build incompleto: falta $WEB/$arquivo" >&2
    exit 2
  fi
done

faltando=""
for var in R2_CONTA R2_BUCKET AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY; do
  if [ -z "${!var:-}" ]; then
    faltando="$faltando $var"
  fi
done
if [ -n "$faltando" ] && [ -z "$SIMULAR" ]; then
  echo "faltam variáveis:$faltando" >&2
  exit 2
fi

ENDPOINT="https://${R2_CONTA:-<conta>}.r2.cloudflarestorage.com"
BUCKET="${R2_BUCKET:-<bucket>}"

# O AWS CLI 2.23+ manda cabeçalhos de checksum que o R2 recusa.
export AWS_DEFAULT_REGION="${AWS_DEFAULT_REGION:-auto}"
export AWS_REQUEST_CHECKSUM_CALCULATION=when_required
export AWS_RESPONSE_CHECKSUM_VALIDATION=when_required

SEM_CACHE="no-cache"
CACHE_CURTO="public, max-age=300"

tipo_de() {
  case "$1" in
    *.html) echo "text/html; charset=utf-8" ;;
    *.js) echo "application/javascript" ;;
    *.wasm) echo "application/wasm" ;;
    *.json) echo "application/json" ;;
    *.css) echo "text/css; charset=utf-8" ;;
    *.png) echo "image/png" ;;
    *.svg) echo "image/svg+xml" ;;
    *.ico) echo "image/x-icon" ;;
    *.webmanifest) echo "application/manifest+json" ;;
    *) echo "application/octet-stream" ;;
  esac
}

enviar() {
  local origem="$1" destino="$2" cache="$3"
  local tipo
  tipo="$(tipo_de "$origem")"
  echo "+ $destino  [$tipo | $cache]"
  if [ -n "$SIMULAR" ]; then
    return 0
  fi
  aws s3 cp "$origem" "s3://$BUCKET/$destino" \
    --endpoint-url "$ENDPOINT" \
    --content-type "$tipo" \
    --cache-control "$cache" \
    --only-show-errors
}

echo "Publicando em $BUCKET${SIMULAR:+ (simulado)}"

# 1. Arquivos do jogo, menos os de entrada.
for caminho in "$WEB"/*; do
  [ -f "$caminho" ] || continue
  nome="$(basename "$caminho")"
  case "$nome" in
    index.html | versao.json) continue ;;
  esac
  enviar "$caminho" "$nome" "$CACHE_CURTO"
done

# 2. Páginas legais em /legal/.
for caminho in "$SITE"/*; do
  [ -f "$caminho" ] || continue
  nome="$(basename "$caminho")"
  case "$nome" in
    *.html) enviar "$caminho" "legal/$nome" "$SEM_CACHE" ;;
    *) enviar "$caminho" "legal/$nome" "$CACHE_CURTO" ;;
  esac
done

# 3. Entrada do jogo por último.
enviar "$WEB/versao.json" "versao.json" "$SEM_CACHE"
enviar "$WEB/index.html" "index.html" "$SEM_CACHE"

echo "Publicado."
