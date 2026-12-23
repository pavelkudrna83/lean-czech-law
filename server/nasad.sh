#!/bin/bash
# Nasadí denní kontrolu na server mac-mini a laptopový hlídač a rozbor do lokálního n8n.
#
#   server/nasad.sh              zkopíruje kód a ruční ověření na server, ověří prostředí, nasadí oba flowy
#   server/nasad.sh --spustit    navíc hned spustí jeden běh na serveru (na pozadí, průběh v logu)
#   server/nasad.sh --jen-kod    jen zkopíruje kód (po úpravě pravidel)
#   server/nasad.sh --formalizace  zkopíruje repo do pracovní složky serverové formalizace a nasadí její flowy
#
# Serverový flow jde přes REST API serverového n8n s klíčem z ~/Assistant/.n8n-server-creds,
# laptopový přes ~/n8n/scripts/deploy-workflow.sh. Klíč se nikde nevypisuje.
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
SERVER="${SERVER:-server@servers-mac-mini}"
N8N_SERVER="${N8N_SERVER:-https://servers-mac-mini.tail38e0a.ts.net:17215}"
ULOHA="/Users/server/pravo-lean"
SSH=(ssh -o BatchMode=yes -o ConnectTimeout=10 "$SERVER")

# Nasadí a zapne flow ze souboru n8n/<jméno>.json v serverovém n8n, podle jména ho aktualizuje na místě.
nasad_flow() {
local soubor="$REPO/n8n/$1.json"
key="$(awk -F': ' '/^api_key:/{print $2}' "$HOME/Assistant/.n8n-server-creds")"
[ -n "$key" ] || { echo "chybí api_key v ~/Assistant/.n8n-server-creds" >&2; exit 1; }
api() { curl -sk --max-time 60 --config <(printf 'header = "X-N8N-API-KEY: %s"\n' "$key") -H "Content-Type: application/json" "$@"; }
body="$(jq '{name, nodes, connections, settings}' "$soubor")"
id="$(api "$N8N_SERVER/api/v1/workflows?limit=250" | jq -r --arg n "$1" '.data[] | select(.name == $n) | .id' | head -1)"
if [ -n "$id" ]; then vysledek="$(api -X PUT "$N8N_SERVER/api/v1/workflows/$id" --data "$body")"
else vysledek="$(api -X POST "$N8N_SERVER/api/v1/workflows" --data "$body")"; fi
id="$(jq -r '.id // empty' <<< "$vysledek")"
[ -n "$id" ] || { echo "nasazení selhalo: $(jq -r '.message // .' <<< "$vysledek" | head -c 400)" >&2; exit 1; }
aktivace="$(api -X POST "$N8N_SERVER/api/v1/workflows/$id/publish")"
if [ "$(jq -r '.active // empty' <<< "$aktivace")" = "true" ]; then echo "aktivní: true"
else echo "AKTIVACE SELHALA: $(jq -r '.message // .' <<< "$aktivace" | head -c 200). API klíč potřebuje oprávnění workflow:publish." >&2; exit 1; fi
echo "$1 id=$id"
}

if [ "${1:-}" = "--formalizace" ]; then
    # Pracovní složka serverové formalizace: kopie repa bez .git, nic se nemaže a novější soubor vyhrává.
    # Kód a nové předpisy jdou z laptopu, přijaté kusy a formalizace_do v predpisy.json vznikají na serveru.
    echo "== pracovní složka formalizace na server"
    "${SSH[@]}" "mkdir -p $ULOHA/formalizace-prace ~/Library/Logs"
    rsync -a --update --exclude .git --exclude 'data/' --exclude 'vystup*/' --exclude bin/ --exclude obj/ --exclude .lake/ \
        --exclude 'lean/Pravo/Gen/' --exclude 'delegovani/' --exclude '*.pid' "$REPO/" "$SERVER:$ULOHA/formalizace-prace/"
    "${SSH[@]}" "touch $ULOHA/formalizace-prace/src/*.cs"
    echo "== flow Pravo.FormalizaceServer na serveru"
    nasad_flow Pravo.FormalizaceServer
    echo "== flow Pravo.Formalizace v lokálním n8n (hlídač serverové formalizace)"
    ~/n8n/scripts/deploy-workflow.sh "$REPO/n8n/Pravo.Formalizace.json"
    exit 0
fi

echo "== kód na server"
"${SSH[@]}" "mkdir -p $ULOHA/kod $ULOHA/rucni $ULOHA/data/psp ~/Library/Logs"
# Moduly KusNN.lean bez záznamu kusNN.json jsou rozpracované formalizací a na server nejdou.
rozprac=()
for f in "$REPO"/lean/Pravo/Spravni/Kus*.lean; do
    [ -e "$f" ] || continue
    c="$(basename "$f" .lean)"; c="${c#Kus}"
    [ -f "$REPO/formalizace/500-2004/kusy/kus$c.json" ] || rozprac+=(--exclude "lean/Pravo/Spravni/Kus$c.lean")
done
# Převedené předpisy (složky ve formalizace/, moduly v lean/Pravo/ a predpisy.json) vyrábí server a na laptopu nemusí být
# celé. Proto se jen doplňují novějšími soubory a nikdy se nemažou. Zbytek kódu se zrcadlí.
bez=(--exclude .git --exclude 'data/' --exclude 'vystup*/' --exclude bin/ --exclude obj/ --exclude .lake/ --exclude 'lean/Pravo/Gen/')
rsync -a --delete "${bez[@]}" --exclude '/formalizace/*/' --exclude '/formalizace/predpisy.json' --exclude '/formalizace/prubeh.*' --exclude '/formalizace/*live*.json' --exclude '/delegovani/odevzdani/' --exclude '/lean/Pravo/*/' "$REPO/" "$SERVER:$ULOHA/kod/"
# Relativní cesty od kořene repa: rsync v macOS neumí zkrátit cestu značkou /./ a založil by na serveru celou cestu z laptopu.
(cd "$REPO" && rsync -aR --update ${rozprac[@]+"${rozprac[@]}"} "${bez[@]}" formalizace lean/Pravo "$SERVER:$ULOHA/kod/")
for f in overeni.json nalezy-beh4.json; do
    [ -f "$REPO/vystup/$f" ] && rsync -a "$REPO/vystup/$f" "$SERVER:$ULOHA/rucni/$f"
done
[ -f "$HOME/.local/state/pravo-lean/rozbor.json" ] && rsync -a "$HOME/.local/state/pravo-lean/rozbor.json" "$SERVER:$ULOHA/rucni/rozbor.json"
# rsync zachová časy z laptopu. Když jsou starší než poslední sestavení na serveru, dotnet run by pustil starou
# zkompilovanou verzi, proto se zdrojáky po nahrání označí jako změněné.
"${SSH[@]}" "touch $ULOHA/kod/src/*.cs"
[ "${1:-}" = "--jen-kod" ] && { echo "hotovo (jen kód)"; exit 0; }

echo "== prostředí na serveru"
"${SSH[@]}" 'set -e
    /Users/server/dotnet11/dotnet --list-runtimes | grep "Microsoft.NETCore.App 11" || { echo "chybí runtime .NET 11 v /Users/server/dotnet11"; exit 1; }
    for n in jq unzip curl gzip; do [ -x /usr/bin/$n ] || { echo "chybí /usr/bin/$n"; exit 1; }; done
    volno=$(df -g /Users/server | awk "NR==2 {print \$4}")
    echo "volno na disku: ${volno} GB"; [ "$volno" -ge 10 ] || { echo "málo místa, dumpy potřebují asi 2,5 GB a druhou kopii při stahování"; exit 1; }
    # Lean 4 pro důkazy: elan v domově uživatele server, toolchain podle lean/lean-toolchain. Denní běh pak na síti nezávisí.
    if [ ! -x ~/.elan/bin/elan ]; then
        curl -fsSL https://raw.githubusercontent.com/leanprover/elan/master/elan-init.sh -o /tmp/elan-init.sh
        sh /tmp/elan-init.sh -y --no-modify-path --default-toolchain none && rm -f /tmp/elan-init.sh
    fi
    cd '"$ULOHA"'/kod/lean && ~/.elan/bin/elan toolchain install "$(cat lean-toolchain)" && ~/.elan/bin/lake build Pravo.Zaklad Pravo.Audit | tail -1
    cd '"$ULOHA"'/kod && DOTNET_ROOT=/Users/server/dotnet11 /Users/server/dotnet11/dotnet run src/pravo.cs -- test | tail -1'

echo "== flow Pravo.DenniKontrola na serveru"
nasad_flow Pravo.DenniKontrola

echo "== flowy Pravo.Hlidac a Pravo.Rozbor v lokálním n8n"
~/n8n/scripts/deploy-workflow.sh "$REPO/n8n/Pravo.Hlidac.json"
~/n8n/scripts/deploy-workflow.sh "$REPO/n8n/Pravo.Rozbor.json"

if [ "${1:-}" = "--spustit" ]; then
    echo "== jeden běh na serveru (na pozadí)"
    "${SSH[@]}" "nohup $ULOHA/kod/server/denne.sh > /dev/null 2>&1 &"
    echo "běží, průběh: ssh $SERVER tail -f ~/Library/Logs/pravo-lean.log"
fi
