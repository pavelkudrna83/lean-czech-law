#!/bin/bash
# Laptopový hlídač formalizace, která běží na serveru (server/formalizace-server.sh). Volá ho lokální n8n flow
# Pravo.Formalizace každou hodinu.
#
# 1. Stáhne ze serverové pracovní složky výsledky převodu do pracovního stromu repa (formalizace/ a moduly
#    lean/Pravo/), novější soubor vyhrává, nic se nemaže. Kusy se pak commitují z laptopu.
# 2. Přečte hlášení, která serverová formalizace připsala do formalizace-hlaseni.jsonl, a ta, která ještě
#    neodešla, spojí do jedné zprávy.
#
# 3. Připojí na serveru pracovní prostor převodu (server/prostor.sh), když po restartu chybí.
#
# Vypíše jeden JSON objekt {notify, text, duvod}. Nedostupný server se nehlásí, ten hlídá TrayApp.
# Proměnné: SERVER, HLASENI_SOUBOR (místní soubor hlášení místo serveru, pro testy), HLIDAC_STAV, BEZ_STAHOVANI=1.
set -uo pipefail
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
SERVER="${SERVER:-server@servers-mac-mini}"
PRACE="/Users/server/pravo-lean/formalizace-prace"
HLIDAC_STAV="${HLIDAC_STAV:-$HOME/.local/state/pravo-lean/formalizace-hlidac.json}"
LOG="$HOME/Library/Logs/pravo-lean-formalizace.log"
SSH=(ssh -n -o BatchMode=yes -o ConnectTimeout=10 "$SERVER")
mkdir -p "$(dirname "$HLIDAC_STAV")"
[ -f "$HLIDAC_STAV" ] || echo '{"precteno":0}' > "$HLIDAC_STAV"
vysledek() { jq -nc --argjson notify "$1" --arg text "$2" --arg duvod "$3" '{notify: $notify, text: $text, duvod: $duvod}'; }

if [ -n "${HLASENI_SOUBOR:-}" ]; then
    hlaseni="$(cat "$HLASENI_SOUBOR" 2>/dev/null)" || { vysledek false "" "nedostupny"; exit 0; }
else
    hlaseni="$("${SSH[@]}" "cat $PRACE/../formalizace-hlaseni.jsonl 2>/dev/null; true")" || { vysledek false "" "nedostupny"; exit 0; }
fi

if [ "${BEZ_STAHOVANI:-0}" != "1" ]; then
    # Serverové n8n nemá v macOS přístup k externím diskům, takže pracovní prostor převodu po restartu serveru sám
    # nepřipojí. Přes SSH to jde. Připojenému prostoru volání jen uklidí staré složky.
    "${SSH[@]}" "$PRACE/server/prostor.sh" 2>&1 > /dev/null | sed "s/^/[$(date '+%F %T')] hlídač: /" >> "$LOG"
    moduly="$(jq -r '.[] | select(.formalizovat == true) | .modul' "$REPO/formalizace/predpisy.json" | sort -u)"
    if rsync -a --update -e "ssh -o BatchMode=yes -o ConnectTimeout=10" --exclude '*.pid' \
            "$SERVER:$PRACE/formalizace/" "$REPO/formalizace/" >/dev/null 2>&1; then
        for m in $moduly; do
            rsync -a --update -e "ssh -o BatchMode=yes -o ConnectTimeout=10" "$SERVER:$PRACE/lean/Pravo/$m/" "$REPO/lean/Pravo/$m/" >/dev/null 2>&1
        done
    else
        printf '[%s] hlídač: výsledky ze serveru nejde stáhnout\n' "$(date '+%F %T')" >> "$LOG"
    fi
fi

precteno="$(jq -r .precteno "$HLIDAC_STAV")"
pocet="$(grep -c . <<< "$hlaseni")"
[ "$pocet" -lt "$precteno" ] && precteno=0
if [ "$pocet" -le "$precteno" ]; then vysledek false "" "nic_noveho"; exit 0; fi
text="$(grep . <<< "$hlaseni" | tail -n +"$((precteno + 1))" | jq -rs 'map(.text) | join(" ")')"
jq --argjson p "$pocet" '.precteno = $p' "$HLIDAC_STAV" > "$HLIDAC_STAV.tmp" && mv "$HLIDAC_STAV.tmp" "$HLIDAC_STAV"
vysledek true "$text" "hlaseni"
