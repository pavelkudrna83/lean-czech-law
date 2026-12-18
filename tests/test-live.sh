#!/bin/bash
# Testy server/live.sh v místním režimu (na serveru): soubor jde do adresářů dat webu kopií a přejmenováním,
# bez SSH, a jen tehdy, když se změnil.
#   tests/test-live.sh
set -uo pipefail
cd "$(dirname "$0")/.."
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
ok=0; chyb=0
over() { if [ "$2" = "$3" ]; then ok=$((ok+1)); else chyb=$((chyb+1)); echo "  ✗ $1: čekáno «$2», je «$3»"; fi; }
mkdir -p "$TMP/stage" "$TMP/prod"
echo '{"cisla":{},"skupiny":[]}' > "$TMP/live.json"
posli() { HOME="$TMP" PRAVO_LIVE_MISTNE=1 PRAVO_LIVE_SOUBOR="$TMP/live.json" PRAVO_LIVE_CILE="$TMP/stage:$TMP/prod" server/live.sh; }

over "první odeslání" "odeslano" "$(posli | jq -r .duvod)"
over "staging má soubor" "$(cat "$TMP/live.json")" "$(cat "$TMP/stage/pravo-live.json")"
over "produkce má soubor" "$(cat "$TMP/live.json")" "$(cat "$TMP/prod/pravo-live.json")"
over "bez dočasného souboru" "" "$(ls -A "$TMP/prod" | grep tmp)"
over "beze změny se neposílá" "beze_zmeny" "$(posli | jq -r .duvod)"
echo '{"cisla":{"a":1},"skupiny":[]}' > "$TMP/live.json"
over "změna se pošle" "odeslano" "$(posli | jq -r .duvod)"
over "nový obsah" '{"cisla":{"a":1},"skupiny":[]}' "$(cat "$TMP/prod/pravo-live.json")"

echo "živý stav: $ok v pořádku, $chyb chyb"
[ "$chyb" -eq 0 ]
