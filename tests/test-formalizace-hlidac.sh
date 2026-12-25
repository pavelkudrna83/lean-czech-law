#!/bin/bash
# Testy server/formalizace-hlidac.sh bez serveru: hlášení serverové formalizace se podstrčí místním souborem.
# Ověřuje, že každé hlášení odejde jednou a že se nové hlášení spojí do jedné zprávy.
#   tests/test-formalizace-hlidac.sh
set -uo pipefail
cd "$(dirname "$0")/.."
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
ok=0; chyb=0
over() { if [ "$2" = "$3" ]; then ok=$((ok+1)); else chyb=$((chyb+1)); echo "  ✗ $1: čekáno «$2», je «$3»"; fi; }
zjisti() { HLASENI_SOUBOR="$TMP/hlaseni.jsonl" HLIDAC_STAV="$TMP/stav.json" BEZ_STAHOVANI=1 server/formalizace-hlidac.sh; }

v="$(zjisti)"
over "bez hlášení nic" "false" "$(jq -r .notify <<< "$v")"

echo '{"cas":"2026-12-18T09:10:00","text":"Formalizace (A) je hotová.","duvod":"hotovo"}' >> "$TMP/hlaseni.jsonl"
v="$(zjisti)"
over "nové hlášení se pošle" "true" "$(jq -r .notify <<< "$v")"
over "text hlášení" "Formalizace (A) je hotová." "$(jq -r .text <<< "$v")"
v="$(zjisti)"
over "podruhé už ne" "false" "$(jq -r .notify <<< "$v")"

echo '{"cas":"2026-12-18T10:10:00","text":"Formalizace (B): selhání.","duvod":"selhani"}' >> "$TMP/hlaseni.jsonl"
echo '{"cas":"2026-12-18T11:10:00","text":"Formalizace (B) je hotová.","duvod":"hotovo"}' >> "$TMP/hlaseni.jsonl"
v="$(zjisti)"
over "dvě nová hlášení v jedné zprávě" "Formalizace (B): selhání. Formalizace (B) je hotová." "$(jq -r .text <<< "$v")"

v="$(HLASENI_SOUBOR="$TMP/neni.jsonl" HLIDAC_STAV="$TMP/stav2.json" BEZ_STAHOVANI=1 server/formalizace-hlidac.sh)"
over "nedostupné hlášení nic nehlásí" "false" "$(jq -r .notify <<< "$v")"

mkdir "$TMP/bin"; printf '#!/bin/bash\necho "$*" >> "%s/ssh"\n' "$TMP" > "$TMP/bin/ssh"; printf '#!/bin/bash\nexit 0\n' > "$TMP/bin/rsync"; chmod +x "$TMP/bin/"*
PATH="$TMP/bin:$PATH" HOME="$TMP" HLASENI_SOUBOR="$TMP/hlaseni.jsonl" HLIDAC_STAV="$TMP/stav.json" server/formalizace-hlidac.sh > /dev/null 2>&1
over "připojí na serveru pracovní prostor" "1" "$(grep -c 'formalizace-prace/server/prostor.sh' "$TMP/ssh")"

echo "hlídač formalizace: $ok v pořádku, $chyb chyb"
[ "$chyb" -eq 0 ]
