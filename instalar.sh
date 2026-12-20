#!/bin/bash
# Instala ou atualiza a Faísca na pasta Aplicativos.
# Uso: curl -fsSL https://raw.githubusercontent.com/ginoterentimjr/faisca/main/instalar.sh | bash
set -euo pipefail
URL=https://github.com/ginoterentimjr/faisca/releases/latest/download/Faisca.zip
APP=/Applications/Faisca.app; ID=br.com.ginoterentim.faisca
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
echo "Baixando a Faísca…"
curl -fsSL "$URL" -o "$TMP/Faisca.zip"; ditto -x -k "$TMP/Faisca.zip" "$TMP"
codesign --verify --deep --strict "$TMP/Faisca.app"
if [ -d "$APP" ]; then
  ANTES="$(codesign -dr - "$APP" 2>/dev/null | tail -1 || true)"; DEPOIS="$(codesign -dr - "$TMP/Faisca.app" 2>/dev/null | tail -1 || true)"
  pkill -x Faisca 2>/dev/null || true; sleep 1; rm -rf "$APP"
  if [ "$ANTES" != "$DEPOIS" ]; then tccutil reset Accessibility "$ID" >/dev/null 2>&1 || true; echo "A permissão de Acessibilidade precisa ser liberada de novo."; fi
fi
ditto "$TMP/Faisca.app" "$APP"; xattr -dr com.apple.quarantine "$APP" 2>/dev/null || true
open "$APP"; echo "Pronto. A Faísca está no canto da tela e na barra de menus."
