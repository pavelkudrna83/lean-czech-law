#!/bin/bash
# Formalizace předpisu po kusech přes ClaudePool. Na laptopu ho dřív volal lokální n8n flow Pravo.Formalizace, dnes ho
# na serveru volá každou hodinu server/formalizace-server.sh z flow Pravo.FormalizaceServer.
#
# Když formalizace neběží a zbývají nepřijaté kusy, spustí ji na pozadí (pravo.cs -- formalizuj). Když běží, nedělá nic.
# Hotový předpis dokončí (kontrola nálezů, předání, obarvení) také na pozadí, režimem dokonci.
# Průběh je ve formalizace/prubeh.html (obnovuje se každou minutu) a formalizace/prubeh.json.
#
# Vypíše jeden JSON objekt {notify, text, duvod}. Hotovou formalizaci hlásí jednou, selhání nejvýš jednou za den.
# Log: ~/Library/Logs/pravo-lean-formalizace.log. Proměnné: PREDPIS (složka ve formalizace/, výchozí je první nedokončený
# předpis s formalizovat: true ve formalizace/predpisy.json), DOTNET, LAKE, PRAVO_KOD (kód denního běhu na serveru místo
# nasazení z laptopu), FORMALIZACE_HLASENI (soubor hlášení na serveru). Na serveru ho volá server/formalizace-server.sh.
set -uo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
PREDPISY="${PREDPISY_SOUBOR:-$REPO/formalizace/predpisy.json}"
# Na řadě je první předpis s formalizovat: true bez formalizace_do (ten zapisuje zverejni). Když je hotové všechno,
# zůstává poslední dokončený, aby se jeho hotovo hlásilo jen jednou.
PREDPIS="${PREDPIS:-$(jq -r '[.[] | select(.formalizovat == true)] as $f
    | ([$f[] | select(.formalizace_do == null)][0] // $f[-1] // {slozka: "500-2004"}).slozka' "$PREDPISY")}"
# Režim dalsi jen vypíše, který předpis je na řadě, a nic nespouští.
if [ "${1:-}" = "dalsi" ]; then echo "$PREDPIS"; exit 0; fi
NAZEV="$(jq -r --arg s "$PREDPIS" '.[] | select(.slozka == $s) | .nazev' "$PREDPISY")"
SLOZKA="formalizace/$PREDPIS"
STAV="$HOME/.local/state/pravo-lean/formalizace-$PREDPIS.json"
PID="$HOME/.local/state/pravo-lean/formalizace-$PREDPIS.pid"
LOG="$HOME/Library/Logs/pravo-lean-formalizace.log"
DOTNET="${DOTNET:-$(command -v dotnet || echo /usr/local/share/dotnet/dotnet)}"
DNES="$(date +%F)"

mkdir -p "$(dirname "$STAV")" "$(dirname "$LOG")"
[ -f "$STAV" ] || echo '{"hotovo":"","hlaseno":""}' > "$STAV"
log() { printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$LOG"; }
# Na serveru jde každé hlášení i do FORMALIZACE_HLASENI, odkud ho na telefon pošle laptopový server/formalizace-hlidac.sh.
vysledek() {
    jq -nc --argjson notify "$1" --arg text "$2" --arg duvod "$3" '{notify: $notify, text: $text, duvod: $duvod}'
    if [ "$1" = true ] && [ -n "${FORMALIZACE_HLASENI:-}" ]; then
        jq -nc --arg cas "$(date +%Y-%m-%dT%H:%M:%S)" --arg text "$2" --arg duvod "$3" '{cas: $cas, text: $text, duvod: $duvod}' >> "$FORMALIZACE_HLASENI"
    fi
}

selhani() {
    log "SELHÁNÍ: $1"
    if [ "$(jq -r .hlaseno "$STAV")" = "$DNES" ]; then vysledek false "" "selhani_uz_hlaseno"; exit 0; fi
    jq --arg d "$DNES" '.hlaseno = $d' "$STAV" > "$STAV.tmp" && mv "$STAV.tmp" "$STAV"
    vysledek true "Formalizace ($NAZEV): $1. Průběh je ve formalizace/prubeh.html, log v ~/Library/Logs/pravo-lean-formalizace.log${PRAVO_KOD:+ na serveru}." "selhani"
    exit 0
}

# Kolik nálezů čeká na kontrolu výjimek. Prázdné, když to nejde zjistit.
ceka_vyjimky() { (cd "$REPO" && "$DOTNET" run src/pravo.cs -- vyjimky "$SLOZKA/text.tsv" "$SLOZKA" 2>> "$LOG") | sed -n 's/.*na kontrolu výjimek čeká \([0-9]*\)$/\1/p'; }
stav() { jq "$@" "$STAV" > "$STAV.tmp" && mv "$STAV.tmp" "$STAV"; }

# Nálezy projdou kontrolou druhým modelem (zverejnit.json) a přijaté kusy jdou na server, kde je denní běh předá webu.
predej() {
    local zneni; zneni="$(jq -r --arg s "$PREDPIS" --arg d "$DNES" '[.[] | select(.slozka == $s) | .zneni_k][0] // $d' "$PREDPISY")"
    (cd "$REPO" && "$DOTNET" run src/pravo.cs -- zverejni "$SLOZKA/text.tsv" "$SLOZKA" "$zneni") >> "$LOG" 2>&1 || selhani "kontrola nálezů druhým modelem selhala"
    # Živý stav pro web se jinak zapisuje jen při přepisu kusů, krok kontroly by zůstal na nule.
    (cd "$REPO" && "$DOTNET" run src/pravo.cs -- prubeh "$SLOZKA/text.tsv" "$SLOZKA") >> "$LOG" 2>&1 || log "průběh po kontrole se nepodařilo zapsat"
    if [ -n "${PRAVO_KOD:-}" ]; then
        # Na serveru se přijaté kusy, moduly předpisu a společný základ, na kterém stojí, jen zkopírují do kódu denního běhu.
        local modul; modul="$(jq -r --arg s "$PREDPIS" '.[] | select(.slozka == $s) | .modul' "$PREDPISY")"
        { rsync -a --exclude '*.pid' "$REPO/formalizace/" "$PRAVO_KOD/formalizace/" \
            && rsync -a --update "$REPO"/lean/Pravo/*.lean "$PRAVO_KOD/lean/Pravo/" \
            && rsync -a --update "$REPO/lean/Pravo/Spravni/" "$PRAVO_KOD/lean/Pravo/Spravni/" \
            && rsync -a "$REPO/lean/Pravo/$modul/" "$PRAVO_KOD/lean/Pravo/$modul/"; } >> "$LOG" 2>&1 || selhani "výsledek se nepodařilo předat dennímu běhu"
    else
        "$REPO/server/nasad.sh" --jen-kod >> "$LOG" 2>&1 || selhani "kód se nepodařilo nahrát na server"
    fi
}

# Režim vyjimky: hotový předpis projde znovu kontrolou nálezů. Posoudí se jen nálezy, které k výjimkám verdikt nemají.
# Když některé zbudou, zkusí se znovu za hodinu, po pátém pokusu se to nahlásí a na řadu jde další předpis.
if [ "${1:-}" = "vyjimky" ]; then
    log "kontrola výjimek v hotovém předpisu $PREDPIS"
    stav --argjson t "$(date +%s)" '.vyjimky_opakovano = $t'
    curl -sf -m 5 http://127.0.0.1:8765/alive > /dev/null || selhani "ClaudePool na 127.0.0.1:8765 neodpovídá"
    predej
    ceka="$(ceka_vyjimky)"
    if [ "$ceka" != 0 ]; then
        pokusu=$(($(jq -r '.vyjimky_pokusu // 0' "$STAV") + 1))
        log "na kontrolu výjimek v $PREDPIS dál čeká nálezů: ${ceka:-neznámo}, pokus $pokusu"
        stav --argjson n "$pokusu" '.vyjimky_pokusu = $n'
        [ "$pokusu" -ge 5 ] || { vysledek false "" "vyjimky_cekaji"; exit 0; }
        stav '.vyjimky = "odlozeno"'
        vysledek true "Kontrola výjimek ($NAZEV): ${ceka:-neznámý počet} nálezů se nepodařilo posoudit ani na pátý pokus. Server pokračuje dalším zákonem." "vyjimky_odlozeno"; exit 0
    fi
    stav '.vyjimky = 1'
    log "výjimky v $PREDPIS zkontrolované"
    vysledek false "" "vyjimky_hotovo"; exit 0
fi

DOKONCENI="${PID%.pid}.dokonceni.pid"
if [ "${1:-}" != "dokonci" ]; then
    if [ -f "$DOKONCENI" ] && kill -0 "$(cat "$DOKONCENI")" 2>/dev/null; then vysledek false "" "dokoncuje"; exit 0; fi
    if [ -f "$PID" ] && kill -0 "$(cat "$PID")" 2>/dev/null; then vysledek false "" "bezi"; exit 0; fi
    pgrep -f "formalizuj $SLOZKA/text.tsv" > /dev/null && { vysledek false "" "bezi"; exit 0; }
fi

(cd "$REPO" && "$DOTNET" run src/pravo.cs -- prubeh "$SLOZKA/text.tsv" "$SLOZKA") >> "$LOG" 2>&1 || selhani "nejde vygenerovat průběh"
prubeh="$REPO/$SLOZKA/prubeh.json"
celkem="$(jq -r .celkem "$prubeh")"; prijato="$(jq -r .prijato "$prubeh")"; nalezu="$(jq -r .nalezu "$prubeh")"

if [ "$prijato" = "$celkem" ]; then
    if [ "$(jq -r .hotovo "$STAV")" != "" ]; then vysledek false "" "hotovo_uz_hlaseno"; exit 0; fi
    # Kontrola nálezů a obarvení trvají desítky minut. Běží proto ve vlastním procesu (režim dokonci), aby
    # formalizace-server.sh mezitím spouštěl další převody. Výsledek a hlášení jdou z něj do logu a do FORMALIZACE_HLASENI.
    if [ "${1:-}" != "dokonci" ]; then
        log "dokončuji $PREDPIS na pozadí: kontrola nálezů, předání a obarvení"
        (trap "" HUP; PREDPIS="$PREDPIS" "$0" dokonci; rm -f "$DOKONCENI") >> "$LOG" 2>&1 < /dev/null &
        echo $! > "$DOKONCENI"
        vysledek false "" "dokoncuje"; exit 0
    fi
    predej
    # Obarvení slovníkem a index kandidátů na konflikt (docs/index-ustanoveni.md). Selhání převod neshodí, jen se zaloguje.
    (cd "$REPO" && "$DOTNET" run src/pravo.cs -- obarvi "$PREDPIS" && "$DOTNET" run src/pravo.cs -- index formalizace/obarveni/zname-odkazy.tsv) >> "$LOG" 2>&1 \
        || log "obarvení $PREDPIS nedoběhlo celé, chybějící kusy doplní další běh obarvi"
    potvrzeno="$(jq -r .kontrola.potvrzeno "$REPO/$SLOZKA/zverejnit.json")"
    # Nálezy, které kontrola výjimek nestihla, dobere formalizace-server.sh režimem vyjimky.
    stav --arg d "$DNES" --arg c "$(ceka_vyjimky)" '.hotovo = $d | if $c == "0" then .vyjimky = 1 else . end'
    log "hotovo: $prijato kusů, $nalezu nálezů, potvrzeno $potvrzeno"
    vysledek true "Formalizace ($NAZEV) je hotová: $prijato kusů, $nalezu nálezů, kontrolou prošlo $potvrzeno. Na web je zítra ráno předá denní běh." "hotovo"
    exit 0
fi

curl -sf -m 5 http://127.0.0.1:8765/alive > /dev/null || selhani "ClaudePool na 127.0.0.1:8765 neodpovídá"

neprijato="$(jq -r '.neprijato | join(", ")' "$prubeh")"
[ "${1:-}" = "dokonci" ] && { vysledek false "" "nedokonceno"; exit 0; }
# Kusy, které brána nepřijala, se zkoušejí znovu nejdřív po hodině. Když ani po pátém opakování neprojdou nejvýš tři
# kusy, předpis se odloží pro člověka a jeho místo dostane další zákon. Větší počet kusů ukazuje na výpadek, ne na text.
if [ -n "$neprijato" ]; then
    ted="$(date +%s)"
    if [ $((ted - $(jq -r '.opakovano // 0' "$STAV"))) -lt "${FORMALIZACE_ROZESTUP:-3600}" ]; then vysledek false "" "ceka_na_opakovani"; exit 0; fi
    pokusu="$(jq -r '.opakovani // 0' "$STAV")"
    if [ "$(jq '.neprijato | length' "$prubeh")" -le 3 ]; then
        if [ "$pokusu" -ge 5 ]; then
            jq --arg s "$PREDPIS" --arg d "$DNES" '(.[] | select(.slozka == $s)).odlozeno = $d' "$PREDPISY" > "$PREDPISY.tmp" && mv "$PREDPISY.tmp" "$PREDPISY"
            log "odloženo: kusy $neprijato neprošly ani po $pokusu opakováních"
            vysledek true "Formalizace ($NAZEV) je odložená: kusy $neprijato neprošly ani po $pokusu opakováních, přijato je $prijato z $celkem. Server pokračuje dalším zákonem." "odlozeno"
            exit 0
        fi
        pokusu=$((pokusu + 1))
    fi
    jq --argjson t "$ted" --argjson n "$pokusu" '.opakovano = $t | .opakovani = $n' "$STAV" > "$STAV.tmp" && mv "$STAV.tmp" "$STAV"
fi
log "spouštím formalizaci, přijato $prijato z $celkem${neprijato:+, nepřijaté minule: $neprijato}"
# Celý podproces jde do logu, takže volající (n8n, $(...)) nečeká, až převod doběhne.
(cd "$REPO" && trap "" HUP && exec "$DOTNET" run src/pravo.cs -- formalizuj "$SLOZKA/text.tsv" "$SLOZKA") >> "$LOG" 2>&1 < /dev/null &
echo $! > "$PID"
# Převod, který hned spadne, se hlásí rovnou, ne až další hodinu.
sleep 5
kill -0 "$(cat "$PID")" 2>/dev/null || selhani "převod se nespustil, proces hned skončil (konec logu: $(tail -1 "$LOG"))"
if [ -n "$neprijato" ]; then selhani "minulý běh nepřijal kusy $neprijato, zkouším je znovu"; fi
vysledek false "" "spusteno"
