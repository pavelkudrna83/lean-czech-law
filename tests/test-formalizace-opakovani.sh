#!/bin/bash
# Testy opakování a odložení nepřijatých kusů (server/formalizace.sh) nad kopií skriptu, bez převodu a ClaudePoolu:
# dotnet i curl jsou podvržené, stav převodu je v připraveném prubeh.json.
#   tests/test-formalizace-opakovani.sh
set -uo pipefail
cd "$(dirname "$0")/.."
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
ok=0; chyb=0
over() { if [ "$2" = "$3" ]; then ok=$((ok+1)); else chyb=$((chyb+1)); echo "  ✗ $1: čekáno «$2», je «$3»"; fi; }

mkdir -p "$TMP/server" "$TMP/formalizace/a" "$TMP/bin" "$TMP/home/.local/state/pravo-lean"
# Skript si PATH skládá sám, podvržený curl proto musí přijít až za jeho nastavením.
sed "s|^export PATH=.*|export PATH=\"$TMP/bin:/opt/homebrew/bin:/usr/bin:/bin\"|" server/formalizace.sh > "$TMP/server/formalizace.sh"
chmod +x "$TMP/server/formalizace.sh"
printf '#!/bin/bash\nexit 0\n' > "$TMP/bin/curl"
printf '#!/bin/bash\n[ "$4" = formalizuj ] && sleep 7\nexit 0\n' > "$TMP/dotnet"; chmod +x "$TMP/bin/curl" "$TMP/dotnet"
STAV="$TMP/home/.local/state/pravo-lean/formalizace-a.json"
spust() {
    while pgrep -f "formalizuj formalizace/a/text.tsv" > /dev/null; do sleep 0.5; done
    echo '[{"slozka":"a","nazev":"A","formalizovat":true}]' > "$TMP/formalizace/predpisy.json"
    echo "{\"celkem\":9,\"prijato\":5,\"nalezu\":0,\"neprijato\":$1}" > "$TMP/formalizace/a/prubeh.json"
    echo "$2" > "$STAV"; rm -f "${STAV%.json}.pid"
    HOME="$TMP/home" DOTNET="$TMP/dotnet" PREDPIS=a "$TMP/server/formalizace.sh" | jq -r .duvod
}
ted="$(date +%s)"

over "nepřijatý kus se před hodinou neopakuje" "ceka_na_opakovani" "$(spust '["03"]' "{\"hotovo\":\"\",\"hlaseno\":\"\",\"opakovano\":$ted,\"opakovani\":1}")"
over "po pátém opakování se předpis odloží" "odlozeno" "$(spust '["03"]' '{"hotovo":"","hlaseno":"","opakovani":5}')"
over "odložení je zapsané v predpisy.json" "$(date +%F)" "$(jq -r '.[0].odlozeno' "$TMP/formalizace/predpisy.json")"
spust '["03"]' '{"hotovo":"","hlaseno":"","opakovani":1}' > "$TMP/v1"
over "opakování se počítá" "2" "$(jq .opakovani "$STAV")"
spust '["01","02","03","04"]' '{"hotovo":"","hlaseno":"","opakovani":5}' > "$TMP/v2"
over "výpadek mnoha kusů se zkusí znovu" "selhani" "$(cat "$TMP/v2")"
over "výpadek mnoha kusů předpis neodloží" "null" "$(jq -r '.[0].odlozeno' "$TMP/formalizace/predpisy.json")"
over "první průchod bez nepřijatých kusů se spustí" "spusteno" "$(spust '[]' '{"hotovo":"","hlaseno":""}')"

echo "opakování kusů: $ok v pořádku, $chyb chyb"
[ "$chyb" -eq 0 ]
