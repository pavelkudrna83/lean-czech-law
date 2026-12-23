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
printf '#!/bin/bash\n[ "$4" = formalizuj ] && sleep 7\n[ "$4" = vyjimky ] && echo "Nálezů 9, na kontrolu výjimek čeká ${CEKA:-0}"\n[ "$4" = zverejni ] && echo "$7" > "$(dirname "$0")/zneni"\nexit 0\n' > "$TMP/dotnet"; chmod +x "$TMP/bin/curl" "$TMP/dotnet"
STAV="$TMP/home/.local/state/pravo-lean/formalizace-a.json"
spust() {
    while pgrep -f "formalizuj formalizace/a/text.tsv" > /dev/null; do sleep 0.5; done
    echo '[{"slozka":"a","nazev":"A","formalizovat":true}]' > "$TMP/formalizace/predpisy.json"
    echo "{\"celkem\":9,\"prijato\":5,\"nalezu\":0,\"neprijato\":$1}" > "$TMP/formalizace/a/prubeh.json"
    echo "$2" > "$STAV"; rm -f "${STAV%.json}.pid"
    HOME="$TMP/home" DOTNET="$TMP/dotnet" PREDPIS=a "$TMP/server/formalizace.sh" | jq -r .duvod
}
nedavno="$(jq -nc --argjson t "$(date +%s)" '{hotovo: "", hlaseno: "", opakovano: $t, opakovani: 1}')"

over "nepřijatý kus se před hodinou neopakuje" "ceka_na_opakovani" "$(spust '["03"]' "$nedavno")"
over "po pátém opakování se předpis odloží" "odlozeno" "$(spust '["03"]' '{"hotovo":"","hlaseno":"","opakovani":5}')"
over "odložení je zapsané v predpisy.json" "$(date +%F)" "$(jq -r '.[0].odlozeno' "$TMP/formalizace/predpisy.json")"
spust '["03"]' '{"hotovo":"","hlaseno":"","opakovani":1}' > "$TMP/v1"
over "opakování se počítá" "2" "$(jq .opakovani "$STAV")"
spust '["01","02","03","04"]' '{"hotovo":"","hlaseno":"","opakovani":5}' > "$TMP/v2"
over "výpadek mnoha kusů se zkusí znovu" "selhani" "$(cat "$TMP/v2")"
over "výpadek mnoha kusů předpis neodloží" "null" "$(jq -r '.[0].odlozeno' "$TMP/formalizace/predpisy.json")"
over "první průchod bez nepřijatých kusů se spustí" "spusteno" "$(spust '[]' '{"hotovo":"","hlaseno":""}')"

# Kontrola výjimek v hotovém předpisu. PRAVO_KOD ukazuje do dočasné složky, aby se nic nenasazovalo.
mkdir -p "$TMP/lean/Pravo/Spravni" "$TMP/lean/Pravo/A" "$TMP/kod/formalizace" "$TMP/kod/lean/Pravo"; echo základ > "$TMP/lean/Pravo/Cas.lean"; echo '{"kontrola":{"potvrzeno":1}}' > "$TMP/formalizace/a/zverejnit.json"
vyjimky() {
    while pgrep -f "formalizuj formalizace/a/text.tsv" > /dev/null; do sleep 0.5; done
    echo '[{"slozka":"a","nazev":"A","modul":"A","zneni_k":"2026-12-15","formalizovat":true}]' > "$TMP/formalizace/predpisy.json"
    echo '{"celkem":1,"prijato":1,"nalezu":9,"neprijato":[]}' > "$TMP/formalizace/a/prubeh.json"
    echo "$3" > "$STAV"
    HOME="$TMP/home" DOTNET="$TMP/dotnet" PRAVO_KOD="$TMP/kod" PREDPIS=a CEKA="$2" "$TMP/server/formalizace.sh" $1 | jq -r .duvod
}
over "neposouzené nálezy se zkusí znovu" "vyjimky_cekaji 1 null" "$(vyjimky vyjimky 3 '{"hlaseno":""}') $(jq -r '"\(.vyjimky_pokusu) \(.vyjimky)"' "$STAV")"
over "po pátém pokusu se kontrola odloží a nahlásí" "vyjimky_odlozeno odlozeno" "$(vyjimky vyjimky 3 '{"hlaseno":"","vyjimky_pokusu":4}') $(jq -r .vyjimky "$STAV")"
over "posouzený předpis je hotový" "vyjimky_hotovo 1" "$(vyjimky vyjimky 0 '{"hlaseno":""}') $(jq -r .vyjimky "$STAV")"
over "znění je den, ke kterému se text stáhl" "2026-12-15" "$(cat "$TMP/zneni")"
over "dennímu běhu se předá i společný základ" "základ" "$(cat "$TMP/kod/lean/Pravo/Cas.lean")"
over "nový předpis s čekajícími nálezy se za zkontrolovaný neoznačí" "hotovo null" "$(vyjimky dokonci 3 '{"hotovo":"","hlaseno":""}') $(jq -r .vyjimky "$STAV")"
over "nový předpis bez čekajících nálezů ano" "hotovo 1" "$(vyjimky dokonci 0 '{"hotovo":"","hlaseno":""}') $(jq -r .vyjimky "$STAV")"

# Hotový předpis se dokončuje na pozadí, aby hlavní cyklus mohl hned spouštět další převody.
printf '#!/bin/bash\n[ "$4" = zverejni ] && sleep 3\nexit 0\n' > "$TMP/dotnet-pomaly"; chmod +x "$TMP/dotnet-pomaly"
dokonci() {
    echo '[{"slozka":"a","nazev":"A","modul":"A","zneni_k":"2026-12-15","formalizovat":true}]' > "$TMP/formalizace/predpisy.json"
    echo '{"celkem":1,"prijato":1,"nalezu":9,"neprijato":[]}' > "$TMP/formalizace/a/prubeh.json"
    HOME="$TMP/home" DOTNET="$TMP/dotnet-pomaly" PRAVO_KOD="$TMP/kod" PREDPIS=a "$TMP/server/formalizace.sh" | jq -r .duvod
}
echo '{"hotovo":"","hlaseno":""}' > "$STAV"; rm -f "${STAV%.json}.pid" "${STAV%.json}.dokonceni.pid"
zacatek=$(date +%s)
over "hotový předpis se začne dokončovat na pozadí" "dokoncuje" "$(dokonci)"
over "volající na dokončení nečeká" "ano" "$([ $(( $(date +%s) - zacatek )) -lt 3 ] && echo ano || echo ne)"
over "běžící dokončení se nespouští podruhé" "dokoncuje 1" "$(dokonci) $(pgrep -f "formalizace.sh dokonci" | wc -l | tr -d ' ')"
for _ in $(seq 40); do [ "$(jq -r .hotovo "$STAV")" != "" ] && break; sleep 0.25; done
over "dokončení na pozadí zapíše hotovo" "$(date +%F)" "$(jq -r .hotovo "$STAV")"

echo "opakování kusů: $ok v pořádku, $chyb chyb"
[ "$chyb" -eq 0 ]
