#!/bin/bash
# Laptopová formalizace předpisu po kusech přes ClaudePool. Volá ho lokální n8n flow Pravo.Formalizace každou hodinu.
#
# Když formalizace neběží a zbývají nepřijaté kusy, spustí ji na pozadí (pravo.cs -- formalizuj). Když běží, nedělá nic.
# Průběh je ve formalizace/prubeh.html (obnovuje se každou minutu) a formalizace/prubeh.json.
#
# Vypíše jeden JSON objekt {notify, text, duvod}. Hotovou formalizaci hlásí jednou, selhání nejvýš jednou za den.
# Log: ~/Library/Logs/pravo-lean-formalizace.log. Proměnné: PREDPIS (složka ve formalizace/, výchozí je první
# předpis s formalizovat: true ve formalizace/predpisy.json), DOTNET.
set -uo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
PREDPIS="${PREDPIS:-$(jq -r '[.[] | select(.formalizovat == true)][0].slozka // "500-2004"' "$REPO/formalizace/predpisy.json")}"
NAZEV="$(jq -r --arg s "$PREDPIS" '.[] | select(.slozka == $s) | .nazev' "$REPO/formalizace/predpisy.json")"
SLOZKA="formalizace/$PREDPIS"
STAV="$HOME/.local/state/pravo-lean/formalizace-$PREDPIS.json"
PID="$HOME/.local/state/pravo-lean/formalizace-$PREDPIS.pid"
LOG="$HOME/Library/Logs/pravo-lean-formalizace.log"
DOTNET="${DOTNET:-$(command -v dotnet || echo /usr/local/share/dotnet/dotnet)}"
DNES="$(date +%F)"

mkdir -p "$(dirname "$STAV")" "$(dirname "$LOG")"
[ -f "$STAV" ] || echo '{"hotovo":"","hlaseno":""}' > "$STAV"
log() { printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$LOG"; }
vysledek() { jq -nc --argjson notify "$1" --arg text "$2" --arg duvod "$3" '{notify: $notify, text: $text, duvod: $duvod}'; }

selhani() {
    log "SELHÁNÍ: $1"
    if [ "$(jq -r .hlaseno "$STAV")" = "$DNES" ]; then vysledek false "" "selhani_uz_hlaseno"; exit 0; fi
    jq --arg d "$DNES" '.hlaseno = $d' "$STAV" > "$STAV.tmp" && mv "$STAV.tmp" "$STAV"
    vysledek true "Formalizace ($NAZEV): $1. Průběh je ve formalizace/prubeh.html, log v ~/Library/Logs/pravo-lean-formalizace.log." "selhani"
    exit 0
}

if [ -f "$PID" ] && kill -0 "$(cat "$PID")" 2>/dev/null; then vysledek false "" "bezi"; exit 0; fi
pgrep -f "formalizuj $SLOZKA/text.tsv" > /dev/null && { vysledek false "" "bezi"; exit 0; }

(cd "$REPO" && "$DOTNET" run src/pravo.cs -- prubeh "$SLOZKA/text.tsv" "$SLOZKA") >> "$LOG" 2>&1 || selhani "nejde vygenerovat průběh"
prubeh="$REPO/formalizace/prubeh.json"
celkem="$(jq -r .celkem "$prubeh")"; prijato="$(jq -r .prijato "$prubeh")"; nalezu="$(jq -r .nalezu "$prubeh")"

if [ "$prijato" = "$celkem" ]; then
    if [ "$(jq -r .hotovo "$STAV")" != "" ]; then vysledek false "" "hotovo_uz_hlaseno"; exit 0; fi
    # Nálezy projdou kontrolou druhým modelem (zverejnit.json) a přijaté kusy jdou na server, kde je denní běh předá webu.
    (cd "$REPO" && "$DOTNET" run src/pravo.cs -- zverejni "$SLOZKA/text.tsv" "$SLOZKA" "$DNES") >> "$LOG" 2>&1 || selhani "kontrola nálezů druhým modelem selhala"
    "$REPO/server/nasad.sh" --jen-kod >> "$LOG" 2>&1 || selhani "kód se nepodařilo nahrát na server"
    potvrzeno="$(jq -r .kontrola.potvrzeno "$REPO/$SLOZKA/zverejnit.json")"
    jq --arg d "$DNES" '.hotovo = $d' "$STAV" > "$STAV.tmp" && mv "$STAV.tmp" "$STAV"
    log "hotovo: $prijato kusů, $nalezu nálezů, potvrzeno $potvrzeno"
    vysledek true "Formalizace ($NAZEV) je hotová: $prijato kusů, $nalezu nálezů, kontrolou prošlo $potvrzeno. Na web je zítra ráno předá denní běh." "hotovo"
    exit 0
fi

curl -sf -m 5 http://127.0.0.1:8765/alive > /dev/null || selhani "ClaudePool na 127.0.0.1:8765 neodpovídá"

neprijato="$(jq -r '.neprijato | join(", ")' "$prubeh")"
log "spouštím formalizaci, přijato $prijato z $celkem${neprijato:+, nepřijaté minule: $neprijato}"
(cd "$REPO" && nohup "$DOTNET" run src/pravo.cs -- formalizuj "$SLOZKA/text.tsv" "$SLOZKA" >> "$LOG" 2>&1 & echo $! > "$PID")
if [ -n "$neprijato" ]; then selhani "minulý běh nepřijal kusy $neprijato, zkouším je znovu"; fi
vysledek false "" "spusteno"
