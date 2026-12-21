#!/bin/bash
# Compila a Faisca.app (Apple Silicon e Intel) e gera dist/Faisca.pkg, .dmg e .zip.
# Precisa de um Mac com as Command Line Tools do Xcode (xcode-select --install).
set -euo pipefail
cd "$(dirname "$0")/.."
VERSAO="${VERSAO:-1.0.0}"; COMPILACAO="${COMPILACAO:-0}"; ID=br.com.ginoterentim.faisca
APP=build/Faisca.app; R="$APP/Contents/Resources"
rm -rf build dist; mkdir -p "$APP/Contents/MacOS" "$R" dist

for arq in arm64 x86_64; do
  echo "Compilando para ${arq}…"
  # ARQUITETURA DE BAIXO NÍVEL: -lsqlite3 necessário para MonitorNotificacoesMac.swift (Camada 3).
  swiftc -O -whole-module-optimization -swift-version 5 -target "$arq-apple-macos14.0" -lsqlite3 -o "build/Faisca-$arq" Sources/*.swift
done
lipo -create -output "$APP/Contents/MacOS/Faisca" build/Faisca-arm64 build/Faisca-x86_64

cp Resources/Info.plist "$APP/Contents/Info.plist"
plutil -replace CFBundleShortVersionString -string "$VERSAO" "$APP/Contents/Info.plist"
plutil -replace CFBundleVersion -string "$COMPILACAO" "$APP/Contents/Info.plist"
cp -R Resources/pecas Resources/satelites Resources/Fonts Resources/*.lproj Resources/esqueleto.json Resources/*.wav Resources/logo-gt-mark.png Resources/barra.png "$R/"
# ARQUITETURA DE BAIXO NÍVEL (Camada 4): empacota a extensão de navegador dentro de Contents/Resources.
cp -R ExtensaoNavegador "$R/ExtensaoNavegador"
CONJ=build/AppIcon.iconset; mkdir -p "$CONJ"
for s in 16 32 128 256 512; do
  sips -z $s $s Resources/icone-1024.png --out "$CONJ/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) Resources/icone-1024.png --out "$CONJ/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$CONJ" -o "$R/AppIcon.icns"

# O macOS associa a permissão de Acessibilidade à assinatura. Com certificado próprio (IDENTIDADE), ela fica presa ao
# certificado. Sem ele, fica presa ao identificador do aplicativo, para não se perder a cada atualização.
if [ -n "${IDENTIDADE:-}" ]; then codesign --force --sign "$IDENTIDADE" --identifier "$ID" "$APP"
else codesign --force --sign - --identifier "$ID" --requirements "=designated => identifier \"$ID\"" "$APP"; fi
codesign --verify --deep --strict "$APP"; codesign -dr - "$APP" 2>&1 | tail -1

"$APP/Contents/MacOS/Faisca" --teste

ditto -c -k --keepParent "$APP" dist/Faisca.zip
RAIZ=build/raiz; mkdir -p "$RAIZ/Applications"; ditto "$APP" "$RAIZ/Applications/Faisca.app"
pkgbuild --analyze --root "$RAIZ" build/componente.plist >/dev/null
plutil -replace 0.BundleIsRelocatable -bool NO build/componente.plist
pkgbuild --root "$RAIZ" --component-plist build/componente.plist --scripts scripts/pkg --identifier "$ID.pkg" --version "$VERSAO" --install-location / build/Faisca-componente.pkg >/dev/null
productbuild --package build/Faisca-componente.pkg dist/Faisca.pkg >/dev/null
mkdir -p build/dmg; ditto "$APP" build/dmg/Faisca.app; ln -s /Applications build/dmg/Aplicativos
hdiutil create -volname "Faísca" -srcfolder build/dmg -ov -format UDZO dist/Faisca.dmg >/dev/null
ls -l dist
