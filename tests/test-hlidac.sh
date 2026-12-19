#!/bin/bash
# Testy rozhodování laptopového hlídače (server/hlidac.sh zjisti) bez serveru:
# stav.json se podstrčí proměnnou STAV_SOUBOR, stav hlídače leží v dočasném adresáři.
#   tests/test-hlidac.sh
set -uo pipefail
cd "$(dirname "$0")/.."
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
ok=0; chyb=0
over() { if [ "$2" = "$3" ]; then ok=$((ok+1)); else chyb=$((chyb+1)); echo "  ✗ $1: čekáno «$2», je «$3»"; fi; }
obsahuje() { case "$3" in *"$2"*) ok=$((ok+1));; *) chyb=$((chyb+1)); echo "  ✗ $1: «$3» neobsahuje «$2»";; esac; }

TED="2026-12-13T09:00:00"
stav() { # vysledek posledni_uspech nove zmizele [prvni_beh]
    jq -n --arg v "$1" --arg u "$2" --argjson n "$3" --argjson z "$4" --argjson p "${5:-false}" '{beh_id:"2026-12-13T07:30:00", den:"2026-12-13", vysledek:$v,
      krok_chyby:(if $v=="ok" then null else "kontrola" end), chyba:(if $v=="ok" then null else "došla paměť" end), posledni_uspech:$u,
      vzorky:(if $v=="ok" then {vystup:{pocet:250, predchozi_pocet:249, prvni_beh:$p, nove:$n, zmizele:$z,
        ukazky_nove:[{kategorie:"zdvojene_slovo", zdroj:"117/1995 Sb.", ustanoveni:"§ 64 odst. 3", cil:null}], ukazky_zmizele:[]},
        "vystup-sirsi":{pocet:729, predchozi_pocet:729, prvni_beh:$p, nove:0, zmizele:0, ukazky_nove:[], ukazky_zmizele:[]}} else {} end)}' > "$TMP/stav.json"
}
zjisti() { STAV_SOUBOR="$TMP/stav.json" HLIDAC_STAV="$TMP/hlidac.json" TED="$TED" BEZ_STAHOVANI_VYSTUPU=1 server/hlidac.sh zjisti; }

stav ok "2026-12-13T07:45:00" 0 0
over "beze změny se nehlásí" false "$(zjisti | jq -r .notify)"

stav ok "2026-12-13T07:45:00" 1 0
v="$(zjisti)"
over "nový nález se hlásí" true "$(jq -r .notify <<< "$v")"
obsahuje "zpráva jmenuje nový nález" "117/1995 Sb. § 64 odst. 3" "$(jq -r .text <<< "$v")"
obsahuje "zpráva má počty" "+1" "$(jq -r .text <<< "$v")"
STAV_SOUBOR="$TMP/stav.json" HLIDAC_STAV="$TMP/hlidac.json" server/hlidac.sh potvrd "$(jq -r .klic <<< "$v")" >/dev/null
over "po potvrzení se stejný běh nehlásí znovu" false "$(zjisti | jq -r .notify)"

rm -f "$TMP/hlidac.json"
stav ok "2026-12-13T07:45:00" 0 0 true
over "první běh se hlásí" true "$(zjisti | jq -r .notify)"

rm -f "$TMP/hlidac.json"
stav ok "2026-12-13T07:45:00" 0 0
jq '.varovani = "zarazeni (kód 134)"' "$TMP/stav.json" > "$TMP/s" && mv "$TMP/s" "$TMP/stav.json"
v="$(zjisti)"
over "selhání nepovinného kroku se hlásí" varovani "$(jq -r .duvod <<< "$v")"
obsahuje "zpráva jmenuje nepovinný krok" "zarazeni (kód 134)" "$(jq -r .text <<< "$v")"
STAV_SOUBOR="$TMP/stav.json" HLIDAC_STAV="$TMP/hlidac.json" server/hlidac.sh potvrd "$(jq -r .klic <<< "$v")" >/dev/null
over "stejné varování se neopakuje" false "$(zjisti | jq -r .notify)"
for i in $(seq 1 59); do STAV_SOUBOR="$TMP/stav.json" HLIDAC_STAV="$TMP/hlidac.json" server/hlidac.sh potvrd "zkouska-$i" >/dev/null; done
over "potvrzení drží mezi posledními 60" false "$(zjisti | jq -r .notify)"
jq '.den = "2026-12-21" | .beh_id = "2026-12-21T07:30:00" | .posledni_uspech = "2026-12-21T07:45:00"' "$TMP/stav.json" > "$TMP/s" && mv "$TMP/s" "$TMP/stav.json"
over "trvající varování se po týdnu připomene" varovani "$(TED=2026-12-21T09:00:00 zjisti | jq -r .duvod)"

jq '.varovani = null | .posoudit = "79/2007 Sb."' "$TMP/stav.json" > "$TMP/s" && mv "$TMP/s" "$TMP/stav.json"
v="$(TED=2026-12-21T09:00:00 zjisti)"
over "změna posouzeného předpisu se hlásí" posoudit "$(jq -r .duvod <<< "$v")"
obsahuje "zpráva jmenuje předpis" "79/2007 Sb." "$(jq -r .text <<< "$v")"
over "zpráva nemluví o chybějícím kroku" 0 "$(jq -r .text <<< "$v" | grep -c 'bez kroku')"
STAV_SOUBOR="$TMP/stav.json" HLIDAC_STAV="$TMP/hlidac.json" server/hlidac.sh potvrd "$(jq -r .klic <<< "$v")" >/dev/null
over "stejná změna se neopakuje" false "$(TED=2026-12-21T09:00:00 zjisti | jq -r .notify)"

rm -f "$TMP/hlidac.json"
stav chyba "2026-12-12T07:45:00" 0 0
v="$(zjisti)"
over "selhání se hlásí" true "$(jq -r .notify <<< "$v")"
obsahuje "zpráva jmenuje krok a chybu" "kontrola: došla paměť" "$(jq -r .text <<< "$v")"

rm -f "$TMP/hlidac.json"
stav ok "2026-12-12T06:00:00" 0 0
v="$(zjisti)"
over "úspěch starší než 26 hodin se hlásí" true "$(jq -r .notify <<< "$v")"
obsahuje "zpráva o vynechaném běhu" "neproběhla" "$(jq -r .text <<< "$v")"
STAV_SOUBOR="$TMP/stav.json" HLIDAC_STAV="$TMP/hlidac.json" server/hlidac.sh potvrd "$(jq -r .klic <<< "$v")" >/dev/null
over "vynechaný běh se hlásí jednou denně" false "$(zjisti | jq -r .notify)"

rm -f "$TMP/hlidac.json"
v="$(STAV_SOUBOR="$TMP/neexistuje.json" HLIDAC_STAV="$TMP/hlidac.json" TED="$TED" BEZ_STAHOVANI_VYSTUPU=1 server/hlidac.sh zjisti)"
over "nedostupný server se nehlásí (hlídá ho TrayApp.ServerReachability)" false "$(jq -r .notify <<< "$v")"
over "nedostupný server má důvod" nedostupny "$(jq -r .duvod <<< "$v")"

echo "Testy hlídače: $ok prošlo, $chyb selhalo"
[ $chyb -eq 0 ]
