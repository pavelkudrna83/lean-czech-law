#!/bin/bash
# Pošle živý stav práce (formalizace/pravo-live.json) webu na server, na staging i produkci. Volá ho lokální
# n8n flow Pravo.Live každé dvě minuty. Soubor jde jen tehdy, když se od posledního odeslání změnil.
#
# Soubor obsahuje jen stavy kroků a čísla (vyrábí ho src/Live.cs), web ho načte bez restartu.
# Vypíše jeden JSON objekt {notify, text, duvod}. Selhání hlásí nejvýš jednou za den.
# Na serveru (PRAVO_LIVE_MISTNE=1, volá ho serverový flow Pravo.FormalizaceServer) jde soubor do adresářů dat webu
# místní kopií bez SSH.
# Proměnné: SERVER, PRAVO_LIVE_CILE (adresáře dat webu na serveru oddělené dvojtečkou), PRAVO_LIVE_MISTNE, PRAVO_LIVE_SOUBOR.
set -uo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
SOUBOR="${PRAVO_LIVE_SOUBOR:-$REPO/formalizace/pravo-live.json}"
SERVER="${SERVER:-server@servers-mac-mini.tail38e0a.ts.net}"
CILE="${PRAVO_LIVE_CILE:-/Users/server/stage/personix-web-publish/App_Data:/Users/server/shared/personix-web/App_Data}"
STAV="$HOME/.local/state/pravo-lean/live.json"
LOG="$HOME/Library/Logs/pravo-lean-live.log"
DNES="$(date +%F)"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

mkdir -p "$(dirname "$STAV")" "$(dirname "$LOG")"
[ -f "$STAV" ] || echo '{"sha":"","hlaseno":""}' > "$STAV"
log() { printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$LOG"; }
vysledek() { jq -nc --argjson notify "$1" --arg text "$2" --arg duvod "$3" '{notify: $notify, text: $text, duvod: $duvod}'; }

[ -f "$SOUBOR" ] || { vysledek false "" "bez_souboru"; exit 0; }
jq -e '.cisla and .skupiny' "$SOUBOR" > /dev/null 2>&1 || { log "soubor není platný stav, neposílám"; vysledek false "" "neplatny"; exit 0; }
sha="$(shasum -a 256 "$SOUBOR" | cut -c1-64)"
[ "$sha" = "$(jq -r .sha "$STAV")" ] && { vysledek false "" "beze_zmeny"; exit 0; }

SSH=(ssh -o BatchMode=yes -o ConnectTimeout=10 "$SERVER")
odeslano=true
IFS=':' read -ra adresare <<< "$CILE"
for cil in "${adresare[@]}"; do
    # Zápis přes dočasný soubor a přejmenování, web tak nikdy nečte rozepsaný soubor.
    if [ -n "${PRAVO_LIVE_MISTNE:-}" ]; then
        cp "$SOUBOR" "$cil/.pravo-live.json.tmp" && mv "$cil/.pravo-live.json.tmp" "$cil/pravo-live.json"
    else
        scp -q -o BatchMode=yes -o ConnectTimeout=10 "$SOUBOR" "$SERVER:$cil/.pravo-live.json.tmp" \
            && "${SSH[@]}" "mv '$cil/.pravo-live.json.tmp' '$cil/pravo-live.json'"
    fi
    if [ $? -eq 0 ]; then
        log "odesláno do $cil"
    else
        log "SELHÁNÍ: nejde zapsat do $SERVER:$cil"
        odeslano=false
    fi
done

if $odeslano; then
    jq --arg s "$sha" '.sha = $s' "$STAV" > "$STAV.tmp" && mv "$STAV.tmp" "$STAV"
    vysledek false "" "odeslano"
elif [ "$(jq -r .hlaseno "$STAV")" = "$DNES" ]; then
    vysledek false "" "selhani_uz_hlaseno"
else
    jq --arg d "$DNES" '.hlaseno = $d' "$STAV" > "$STAV.tmp" && mv "$STAV.tmp" "$STAV"
    vysledek true "Živý stav kontroly práva se nepodařilo poslat na server. Log je v ~/Library/Logs/pravo-lean-live.log." "selhani"
fi
