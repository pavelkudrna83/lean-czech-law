#!/bin/bash
# Testy výběru předpisu, který laptopová formalizace převádí (server/formalizace.sh dalsi), bez ClaudePoolu:
# seznam předpisů se podstrčí proměnnou PREDPISY_SOUBOR.
#   tests/test-formalizace-vyber.sh
set -uo pipefail
cd "$(dirname "$0")/.."
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
ok=0; chyb=0
over() { if [ "$2" = "$3" ]; then ok=$((ok+1)); else chyb=$((chyb+1)); echo "  ✗ $1: čekáno «$2», je «$3»"; fi; }
vyber() { echo "$1" > "$TMP/predpisy.json"; PREDPISY_SOUBOR="$TMP/predpisy.json" server/formalizace.sh dalsi; }

over "první předpis k převodu" "151-2025" "$(vyber '[{"slozka":"500-2004"},{"slozka":"151-2025","formalizovat":true}]')"
over "dokončený se přeskočí" "110-1998" "$(vyber '[{"slozka":"151-2025","formalizovat":true,"formalizace_do":"2026-12-16T10:00:00+01:00"},{"slozka":"110-1998","formalizovat":true}]')"
over "rozběhnutý, ale nedokončený zůstává na řadě" "151-2025" "$(vyber '[{"slozka":"151-2025","formalizovat":true,"formalizace_od":"2026-12-15T23:05:40+01:00"},{"slozka":"110-1998","formalizovat":true}]')"
over "když je všechno hotové, zůstává poslední dokončený" "151-2025" "$(vyber '[{"slozka":"151-2025","formalizovat":true,"formalizace_do":"2026-12-16T10:00:00+01:00"}]')"
over "bez předpisu k převodu výchozí Správní řád" "500-2004" "$(vyber '[{"slozka":"500-2004"}]')"
PREDPIS=110-1998 over "proměnná PREDPIS má přednost" "110-1998" "$(echo '[{"slozka":"151-2025","formalizovat":true}]' > "$TMP/predpisy.json"; PREDPIS=110-1998 PREDPISY_SOUBOR="$TMP/predpisy.json" server/formalizace.sh dalsi)"

echo "výběr předpisu: $ok v pořádku, $chyb chyb"
[ "$chyb" -eq 0 ]
