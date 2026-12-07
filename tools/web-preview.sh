#!/usr/bin/env bash
# Builds the Godot game for the web and serves it locally.
#   tools/web-preview.sh setup   -> download Godot + web export templates (idempotent)
#   tools/web-preview.sh build   -> export the game to build/web
#   tools/web-preview.sh serve   -> build, then serve build/web on $PORT (default 8060)
set -euo pipefail

GODOT_VERSION="4.5.1"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT_DIR="$REPO_ROOT/missao_tabuada_espacial - Cópia/jogo"
OUT_DIR="$REPO_ROOT/build/web"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/godot-$GODOT_VERSION"
GODOT_BIN="$CACHE_DIR/Godot_v${GODOT_VERSION}-stable_linux.x86_64"
TEMPLATE_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/${GODOT_VERSION}.stable"
RELEASE_URL="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable"
PORT="${PORT:-8060}"

setup() {
  mkdir -p "$CACHE_DIR" "$TEMPLATE_DIR"
  if [ ! -x "$GODOT_BIN" ]; then
    curl -fL --retry 3 -o "$CACHE_DIR/godot.zip" "$RELEASE_URL/Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip"
    unzip -o -q "$CACHE_DIR/godot.zip" -d "$CACHE_DIR"
    rm -f "$CACHE_DIR/godot.zip"
    chmod +x "$GODOT_BIN"
  fi
  if [ ! -f "$TEMPLATE_DIR/web_nothreads_release.zip" ]; then
    curl -fL --retry 3 -o "$CACHE_DIR/templates.tpz" "$RELEASE_URL/Godot_v${GODOT_VERSION}-stable_export_templates.tpz"
    unzip -o -q -j "$CACHE_DIR/templates.tpz" \
      templates/version.txt templates/web_nothreads_release.zip templates/web_nothreads_debug.zip \
      -d "$TEMPLATE_DIR"
    rm -f "$CACHE_DIR/templates.tpz"
  fi
}

build() {
  setup
  mkdir -p "$OUT_DIR"
  "$GODOT_BIN" --headless --path "$PROJECT_DIR" --import
  "$GODOT_BIN" --headless --path "$PROJECT_DIR" --export-release "Web" "$OUT_DIR/index.html"
}

serve() {
  build
  exec python3 -m http.server "$PORT" --bind 0.0.0.0 --directory "$OUT_DIR"
}

case "${1:-serve}" in
  setup) setup ;;
  build) build ;;
  serve) serve ;;
  *) echo "usage: $0 [setup|build|serve]" >&2; exit 1 ;;
esac
