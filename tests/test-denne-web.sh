#!/bin/bash
# Předání souhrnu webu z server/denne.sh pod systémovým bash 3.2 (jako na serveru) se set -euo pipefail:
# souhrn se zapíše do všech datových adresářů webu bez dočasných souborů, rozbitý JSON starý soubor
# nepřepíše a chybějící adresář běh neshodí. Souhrn všech předpisů musí vznikat i jako JSON.
set -u
REPO="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
chyb=0
ok() { echo "OK   $1"; }
chyba() { echo "CHYBA $1"; chyb=$((chyb+1)); }

sed -n '/^publikuj_web() {/,/^}/p' "$REPO/server/denne.sh" > "$T/web.sh"
[ -s "$T/web.sh" ] || { echo "CHYBA: funkce publikuj_web v denne.sh nenalezena"; exit 1; }

spust() {
    PRAVO_WEB_DATA="$1" /bin/bash -c "set -euo pipefail; log() { echo \"\$*\"; }; source '$T/web.sh'; publikuj_web '$2'"
}

mkdir -p "$T/a" "$T/b"
echo '{"pocty":{"problemy":300}}' > "$T/dobry.json"
if spust "$T/a:$T/b" "$T/dobry.json" > "$T/out1" 2>&1 \
   && cmp -s "$T/dobry.json" "$T/a/pravo-souhrn.json" && cmp -s "$T/dobry.json" "$T/b/pravo-souhrn.json"; then
    ok "souhrn je v obou adresářích webu"
else chyba "souhrn není v obou adresářích: $(cat "$T/out1")"; fi
[ -z "$(ls -A "$T/a" | grep -v '^pravo-souhrn.json$')" ] && ok "nezůstal dočasný soubor" || chyba "zůstal dočasný soubor: $(ls -A "$T/a")"

printf '{"pocty":' > "$T/rozbity.json"
if spust "$T/a" "$T/rozbity.json" > "$T/out2" 2>&1; then chyba "rozbitý JSON prošel"
else ok "rozbitý JSON skončí chybou"; fi
cmp -s "$T/dobry.json" "$T/a/pravo-souhrn.json" && ok "rozbitý JSON nepřepsal poslední dobrý souhrn" || chyba "rozbitý JSON přepsal souhrn"

if spust "$T/neni:$T/b" "$T/dobry.json" > "$T/out3" 2>&1 && grep -q "neni" "$T/out3"; then
    ok "chybějící adresář se přeskočí a zapíše do logu"
else chyba "chybějící adresář: $(cat "$T/out3")"; fi

grep -q 'souhrn.cs -- "$3/nalezy.json" "$3/souhrn.html" "$3/pravo-souhrn.json"' "$REPO/server/denne.sh" \
    && ok "souhrn vzniká i jako pravo-souhrn.json" || chyba "souhrn.cs nedostává cestu k pravo-souhrn.json"
grep -q '^krok web publikuj_web "$PRACE/vystup-vse/pravo-souhrn.json"' "$REPO/server/denne.sh" \
    && ok "denní běh předává webu souhrn všech předpisů" || chyba "denní běh nevolá publikuj_web se souhrnem všech předpisů"

grep -q "PRAVO_WEB_DATA:-/Users/server/stage/personix-web-publish/App_Data:/Users/server/shared/personix-web/App_Data}" "$REPO/server/denne.sh" \
    && ok "výchozí cíle jsou staging i produkce" || chyba "výchozí cíle nezahrnují produkční App_Data"

[ "$chyb" -eq 0 ] && echo "Vše OK" || { echo "Chyb: $chyb"; exit 1; }
