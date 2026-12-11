#!/usr/bin/env bash
# Gera as versões para publicar (itch.io) em dist/: web, Windows e Linux, já em .zip.
# Uso: tools/export.sh [caminho/do/godot]   (precisa dos export templates 4.8 instalados:
#      no editor, Editor > Manage Export Templates > Download and Install)
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${1:-${GODOT:-godot}}"
rm -rf dist
mkdir -p dist/web dist/windows dist/linux
touch dist/.gdignore   # o Godot não importa o que sai aqui
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . --export-release "Web" dist/web/index.html
"$GODOT" --headless --path . --export-release "Windows" dist/windows/Remorse.exe
"$GODOT" --headless --path . --export-release "Linux" dist/linux/Remorse.x86_64
chmod +x dist/linux/Remorse.x86_64
(cd dist/web && zip -qr ../remorse-web.zip .)          # index.html na raiz do zip, como o itch pede
(cd dist/windows && zip -qr ../remorse-windows.zip .)
(cd dist/linux && zip -qr ../remorse-linux.zip .)
ls -lh dist/*.zip
