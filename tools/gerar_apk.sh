#!/usr/bin/env bash
# Gera o APK Android com a versão e o build da release.
#
# Uso (na raiz do clone, com o histórico completo):
#   tools/gerar_apk.sh [dev|producao] [debug|release]
#
# Faz o mesmo que o Publicar Web faz na Web: roda tools/configurar_build.py
# (data/build.json, tela de abertura com a versão, version/code e
# version/name do preset Android) e exporta. No fim devolve
# export_presets.cfg e assets/ui/abertura.png como estavam e apaga
# data/build.json, para o build não sujar o git nem o editor. Precisa do Pillow (pip3 install pillow) e do Godot no
# PATH (ou em GODOT=/caminho/do/godot).

set -euo pipefail

AMBIENTE="${1:-dev}"
MODO="${2:-debug}"
GODOT="${GODOT:-godot}"
RAIZ="$(cd "$(dirname "$0")/.." && pwd)"
cd "$RAIZ"

case "$MODO" in
  debug | release) ;;
  *) echo "modo deve ser debug ou release" >&2; exit 2 ;;
esac

GUARDA="$(mktemp -d)"
cp export_presets.cfg "$GUARDA/"
cp assets/ui/abertura.png "$GUARDA/"
devolver() {
  cp "$GUARDA/export_presets.cfg" export_presets.cfg
  cp "$GUARDA/abertura.png" assets/ui/abertura.png
  rm -f data/build.json
  rm -rf "$GUARDA"
}
trap devolver EXIT

python3 tools/configurar_build.py --ambiente "$AMBIENTE" --android
mkdir -p build/android
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . "--export-$MODO" "Android" build/android/colheita-feliz.apk
echo "APK: build/android/colheita-feliz.apk ($(python3 -c 'import json;d=json.load(open("data/build.json"));print("versão", d["versao"], "build", d["build"])'))"
echo "Anote a versão no texto da release ou no envio para a loja."
