#!/bin/bash
# Testy server/prijem.sh bez kontejneru: dešifrování, povolené soubory a kontrola odevzdávky.
# Odevzdávka je náš vlastní převod kusů 1 až 3 Správního řádu, klíč je jednorázový testovací.
set -uo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"; cd "$REPO"
T="$(mktemp -d)"; trap 'chmod -R u+w "$T"; rm -rf "$T"' EXIT
export PRIJEM_KLIC="$T/klic" PRIJEM_LOG="$T/log" PRIJEM_BEZ_KONTEJNERU=1
age-keygen -o "$T/klic" 2>/dev/null; age-keygen -y "$T/klic" > "$T/pub"
dotnet run src/pravo.cs -- ukol formalizace/500-2004/text.tsv formalizace/500-2004 1 3 "$T/ukol.json" >/dev/null 2>&1
ok=0; chyb=0
over() { if [ "$2" = "$3" ]; then ok=$((ok+1)); else chyb=$((chyb+1)); echo "  ✗ $1: čekáno exit $2, je $3"; fi; }
odevzdavka() {  # adresář -> zašifrovaný soubor
    tar -C "$1" -cf - "${@:3}" | age -R "${KLIC_PUB:-$T/pub}" -o "$2"
}
mkdir -p "$T/o/kusy" "$T/o/lean"
cp formalizace/500-2004/kusy/kus0[1-3].flowbiz "$T/o/kusy/"; cp lean/Pravo/Spravni/Kus0[1-3].lean "$T/o/lean/"; echo '{}' > "$T/o/denik.json"

odevzdavka "$T/o" "$T/dobra.age" kusy lean denik.json
server/prijem.sh "$T/dobra.age" "$T/ukol.json" >/dev/null 2>&1; over "poctivá odevzdávka projde" 0 $?

age-keygen -o "$T/cizi" 2>/dev/null; age-keygen -y "$T/cizi" > "$T/cizi.pub"
KLIC_PUB="$T/cizi.pub" odevzdavka "$T/o" "$T/cizi.age" kusy lean denik.json
server/prijem.sh "$T/cizi.age" "$T/ukol.json" >/dev/null 2>&1; over "cizí klíč" 1 $?

echo x > "$T/o/skript.sh"; odevzdavka "$T/o" "$T/navic.age" kusy lean denik.json skript.sh; rm "$T/o/skript.sh"
server/prijem.sh "$T/navic.age" "$T/ukol.json" >/dev/null 2>&1; over "podstrčený soubor" 1 $?

ln -s /etc/passwd "$T/o/kusy/kus09.json"; odevzdavka "$T/o" "$T/odkaz.age" kusy lean denik.json; rm "$T/o/kusy/kus09.json"
server/prijem.sh "$T/odkaz.age" "$T/ukol.json" >/dev/null 2>&1; over "symbolický odkaz" 1 $?

printf '\ntheorem t : True := by sorry\n' >> "$T/o/lean/Kus02.lean"; odevzdavka "$T/o" "$T/sorry.age" kusy lean denik.json
server/prijem.sh "$T/sorry.age" "$T/ukol.json" >/dev/null 2>&1; over "sorry v Leanu" 1 $?

rm "$T/o/kusy/kus03.flowbiz"; odevzdavka "$T/o" "$T/chybi.age" kusy lean denik.json
server/prijem.sh "$T/chybi.age" "$T/ukol.json" >/dev/null 2>&1; over "chybějící kus" 1 $?

rm -rf "$REPO/delegovani/prijem/500-2004-01-03.txt"
echo "příjem: $ok v pořádku, $chyb chyb"; [ $chyb = 0 ]
