#!/bin/bash
# Zařazení předpisů v denním běhu (server/denne.sh) pod systémovým bash 3.2: selhání nepovinného kroku běh nezastaví
# a zapíše varování, povinný krok ho zastaví dál. Ostrý převodník se musí načíst a číselník 020 nesmí být podmínkou stahování.
set -u
REPO="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
chyb=0
over() { if [ "$2" = "$3" ]; then echo "OK   $1"; else echo "CHYBA $1: čekáno «$2», je «$3»"; chyb=$((chyb+1)); fi; }

for f in krok krok_nepovinny; do sed -n "/^$f() {/,/^}/p" "$REPO/server/denne.sh"; done > "$T/kroky.sh"
spust() {
    LOG="$T/log" /bin/bash -c "set -uo pipefail; VAROVANI=''; log() { echo \"\$*\" >> \"\$LOG\"; }; selhani() { echo \"selhani \$1\"; exit 1; }; source '$T/kroky.sh'; $1"
}
over "selhání nepovinného kroku běh nezastaví" "dál, varování: zarazeni (kód 7)" "$(spust 'krok_nepovinny zarazeni bash -c "echo duvod; exit 7"; echo "dál, varování: $VAROVANI"')"
over "důvod je v logu" 1 "$(grep -c duvod "$T/log")"
over "dvě selhání se spojí" "a (kód 1), b (kód 2)" "$(spust 'krok_nepovinny a false; krok_nepovinny b bash -c "exit 2"; echo "$VAROVANI"')"
over "úspěšný nepovinný krok nevaruje" "[]" "$(spust 'krok_nepovinny a true; echo "[$VAROVANI]"')"
over "povinný krok běh zastaví" "selhani  (kód 1)" "$(spust 'krok a false; echo "dál"')"

over "zařazení i jeho číselník jsou nepovinné" 2 "$(grep -cE '^krok_nepovinny zarazeni |krok_nepovinny stahovani-ciselniku ' "$REPO/server/denne.sh")"
over "číselník 020 není mezi povinnými dumpy" 0 "$(sed -n '/^DUMPY=(/,/)/p' "$REPO/server/denne.sh" | grep -c 020)"

# Bez číselníku příkaz skončí až po načtení převodníku, takže hláška o chybějícím 020 znamená, že ostrý převodník je v pořádku.
echo '{"nalezy":[]}' > "$T/nalezy.json"; cp "$T/nalezy.json" "$T/puvodni.json"
v="$(cd "$REPO" && dotnet run src/pravo.cs -- zarazeni "$T" zarazeni/prevodnik.json "$T/nalezy.json" 2>&1)"
over "ostrý převodník se načte" 1 "$(grep -c 'Could not find file.*020CiselnikSchvalovatel' <<< "$v" | sed 's/^[1-9].*/1/')"
cmp -s "$T/nalezy.json" "$T/puvodni.json"; over "neúspěšné zařazení nálezy nezmění" 0 $?

[ "$chyb" -eq 0 ] && echo "Vše OK" || { echo "Chyb: $chyb"; exit 1; }
