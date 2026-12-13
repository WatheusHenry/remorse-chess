#!/usr/bin/env bash
# Build completo, como o GitHub Actions faz (dá para rodar local também):
# importa o projeto, roda os testes e, se todos passarem, exporta web/Windows/Linux para dist/.
# Uso: tools/ci.sh [caminho/do/godot]     (python3 tools/fetch_godot.py baixa o Godot e os templates)
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${1:-${GODOT:-godot}}"

echo "== importando"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true

for t in rules ai run tutorial impact hold_reset; do
	echo "== tests/test_$t.gd"
	log=$(mktemp)
	timeout 900 "$GODOT" --headless --path . -s "tests/test_$t.gd" >"$log" 2>&1 || true
	grep -E "FAIL|!!|SCRIPT ERROR|Parse Error|RESULTADO" "$log" || true
	if ! grep -q "RESULTADO: TUDO OK" "$log"; then
		echo "::error::tests/test_$t.gd falhou"
		tail -40 "$log"
		exit 1
	fi
done

echo "== exportando"
tools/export.sh "$GODOT"
