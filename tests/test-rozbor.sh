#!/bin/bash
# Testy zámku v server/rozbor.sh: souběžné spuštění nic nedělá, zámek po spadlém běhu nebrání dalšímu, po běhu se uklidí.
cd "$(dirname "$0")/.." || exit 1
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
chyby=0
ok() { echo "OK    $1"; }
bad() { echo "CHYBA $1"; chyby=$((chyby + 1)); }
beh() { HOME="$tmp" VYSTUP="$tmp/prazdno" ROZBOR_STAV="$tmp/stav.json" ROZBOR_CACHE="$tmp/rozbor.json" bash server/rozbor.sh | jq -r .duvod; }

[ "$(beh)" = bez_vystupu ] && ok "bez zámku běh pokračuje" || bad "bez zámku běh nepokračuje"
[ ! -e "$tmp/stav.json.zamek" ] && ok "zámek se po běhu uklidí" || bad "zámek po běhu zůstal"
mkdir "$tmp/stav.json.zamek"; echo $$ > "$tmp/stav.json.zamek/pid"
[ "$(beh)" = uz_bezi ] && ok "souběžné spuštění skončí" || bad "souběžné spuštění pokračuje"
[ -e "$tmp/stav.json.zamek" ] && ok "cizí zámek zůstane" || bad "cizí zámek zmizel"
sleep 0 & mrtvy=$!; wait "$mrtvy"; echo "$mrtvy" > "$tmp/stav.json.zamek/pid"
[ "$(beh)" = bez_vystupu ] && ok "zámek po spadlém běhu se odstraní" || bad "zámek po spadlém běhu blokuje"
[ "$chyby" = 0 ] && echo "Vše OK" || { echo "Chyb: $chyby"; exit 1; }
