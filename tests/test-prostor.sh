#!/bin/bash
# Testy pracovního prostoru převodu (server/prostor.sh) na skutečných malých obrazech disku.
#   tests/test-prostor.sh
set -uo pipefail
cd "$(dirname "$0")/.."
TMP="$(cd "$(mktemp -d)" && pwd -P)"
trap 'hdiutil detach -quiet "$TMP/bod" 2>/dev/null; hdiutil detach -quiet "$TMP/disk" 2>/dev/null; rm -rf "$TMP"' EXIT
ok=0; chyb=0
over() { if [ "$2" = "$3" ]; then ok=$((ok+1)); else chyb=$((chyb+1)); echo "  ✗ $1: čekáno «$2», je «$3»"; fi; }
prostor() { env PROSTOR_DISK="$TMP/disk" PROSTOR_BOD="$TMP/bod" PROSTOR_VELIKOST=60m PRAVO_MIN_SYSTEM_GB=0 PRAVO_MIN_PROSTOR_GB=0 "$@" server/prostor.sh 2> "$TMP/chyba"; }

mkdir "$TMP/disk"
over "bez připojeného disku skončí chybou" "1" "$(prostor env > /dev/null; echo $?)"
over "bez připojeného disku nic nezaloží" "" "$(ls -A "$TMP/disk")"

hdiutil create -quiet -size 200m -fs APFS -volname pravo-test "$TMP/disk.dmg"
hdiutil attach -quiet -nobrowse -mountpoint "$TMP/disk" "$TMP/disk.dmg"
over "založí a připojí prostor" "$TMP/bod/tmp" "$(prostor env)"
over "druhé volání jen vrátí cestu" "$TMP/bod/tmp" "$(prostor env)"

echo velke > "$TMP/bod/tmp/T.lean"; echo male > "$TMP/bod/tmp/t.lean"
over "T.lean a t.lean jsou dva soubory" "velke male" "$(cat "$TMP/bod/tmp/T.lean" "$TMP/bod/tmp/t.lean" | paste -sd' ' -)"
head -c 100000000 /dev/zero > "$TMP/bod/tmp/moc" 2>/dev/null
over "víc než velikost prostoru se nezapíše" "ano" "$([ "$(stat -f %z "$TMP/bod/tmp/moc")" -lt 63000000 ] && echo ano)"
rm "$TMP/bod/tmp/moc"

mkdir "$TMP/bod/tmp/stare" "$TMP/bod/tmp/nove"; touch -t 202601010000 "$TMP/bod/tmp/stare"
prostor env > /dev/null
over "složky starší než den se uklidí" "nove" "$(ls "$TMP/bod/tmp" | grep -E 'stare|nove')"
hdiutil detach -quiet "$TMP/bod"
over "odpojený prostor se připojí i s obsahem" "nove" "$(prostor env > /dev/null; ls "$TMP/bod/tmp" | grep nove)"

over "málo místa na systémovém disku je chyba" "1" "$(prostor env PRAVO_MIN_SYSTEM_GB=999999 > /dev/null; echo $?)"
over "důvod je na chybovém výstupu" "1" "$(grep -c 'na systémovém disku serveru zbývá' "$TMP/chyba")"
over "málo místa v prostoru je chyba" "1" "$(prostor env PRAVO_MIN_PROSTOR_GB=5 > /dev/null; echo $?)"

echo "pracovní prostor: $ok v pořádku, $chyb chyb"
[ "$chyb" -eq 0 ]
