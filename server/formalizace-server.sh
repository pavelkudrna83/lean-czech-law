#!/bin/bash
# Formalizace na serveru mac-mini. Volá ho serverové n8n flow Pravo.FormalizaceServer přes sudo -u server -H.
#
#   formalizace-server.sh             každých deset minut: doplní frontu a spustí server/formalizace.sh pro každý čekající předpis
#   formalizace-server.sh live        každé dvě minuty: zapíše živý stav převodu do dat webu (server/live.sh)
#
# Pracovní složka je kopie repa v /Users/server/pravo-lean/formalizace-prace, oddělená od kódu denního běhu (kod/),
# který nasazení z laptopu přepisuje. LLM jde přes serverový ClaudePool, Lean od modelu se překládá v kontejneru
# OrbStacku bez sítě (server/lake-kontejner.sh). OrbStack zapne, když neběží, a vypne ho, když je fronta hotová.
# Hlášení pro telefon jde do ../formalizace-hlaseni.jsonl, posílá je laptopový server/formalizace-hlidac.sh.
set -uo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
ULOHA="$(dirname "$REPO")"
export PATH="$HOME/.orbstack/bin:$HOME/.elan/bin:/usr/bin:/bin:/usr/sbin:/sbin"
export DOTNET="/Users/server/dotnet11/dotnet" DOTNET_ROOT="/Users/server/dotnet11"
export DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1 NUGET_SCRATCH="$HOME/.nuget/scratch"
export LAKE="$REPO/server/lake-kontejner.sh"
export PRAVO_KOD="$ULOHA/kod"
export FORMALIZACE_HLASENI="${FORMALIZACE_HLASENI:-$ULOHA/formalizace-hlaseni.jsonl}"
# Nastavení převodu bez změny kódu: proměnné z nastaveni.env vedle repa, nasazení ho nepřepisuje. FORMALIZACE_MODEL=opus
# vrátí samotný Opus, REVIZE_MODEL=0 vypne revizi. Bez souboru převádí Sonnet a Opus ho reviduje (src/Formalizace.cs, Modely).
NASTAVENI="${FORMALIZACE_NASTAVENI:-$ULOHA/nastaveni.env}"
if [ -f "$NASTAVENI" ]; then set -a; . "$NASTAVENI"; set +a; fi
# Nové převody píšou větnou kostru ze společného slovníku (docs/kostra.md). PRAVO_KOSTRA=0 v nastaveni.env ji vypne.
export PRAVO_KOSTRA="${PRAVO_KOSTRA:-1}"
# Ostrý převod smí brát limit Claude do 80 % pětihodinového a 95 % týdenního okna. Vývojové úlohy (PRAVO_PREDNOST=1)
# smějí do 90 %, posledních 10 % zůstává Pavlovi (rozhodnutí 22. a 23. 12. 2026).
export BRZDA_DEN="${BRZDA_DEN:-0.80}" BRZDA_NOC="${BRZDA_NOC:-0.80}" BRZDA_TYDEN="${BRZDA_TYDEN:-0.95}"

if [ "${1:-}" = live ]; then
    # Živý stav se skládá z live-predpis.json všech předpisů, formalizace ho přepisuje při každém kusu.
    PRAVO_LIVE_MISTNE=1 exec "$REPO/server/live.sh"
fi

if ! orbctl status 2>/dev/null | grep -q Running; then
    orbctl start >/dev/null 2>&1
    for _ in $(seq 30); do docker info >/dev/null 2>&1 && break; sleep 2; done
fi
STAVY="$HOME/.local/state/pravo-lean"
LOG="$HOME/Library/Logs/pravo-lean-formalizace.log"
SKRIPT="${FORMALIZACE_SKRIPT:-$REPO/server/formalizace.sh}"
PREDPISY="${PREDPISY_SOUBOR:-$REPO/formalizace/predpisy.json}"
SOUBEH="${FORMALIZACE_SOUBEH:-6}"
mkdir -p "$STAVY" "$(dirname "$LOG")"
cekajici() { jq -r '.[] | select(.formalizovat == true and .formalizace_do == null and .odlozeno == null) | .slozka' "$PREDPISY"; }
# Hlášení na telefon, od každého druhu nejvýš jedno za den.
ohlas() {
    [ "$(cat "$STAVY/$1-hlaseno" 2>/dev/null)" = "$(date +%F)" ] && return
    date +%F > "$STAVY/$1-hlaseno"
    jq -nc --arg cas "$(date +%Y-%m-%dT%H:%M:%S)" --arg t "Převod zákonů do logiky: $2. Log je na mac-mini v ~/Library/Logs/pravo-lean-formalizace.log." \
        '{cas: $cas, duvod: "selhani", text: $t}' >> "$FORMALIZACE_HLASENI"
}

# Hlídání stání: když ve frontě něco čeká a tři hodiny nepřibyl žádný kus ani kontrola nálezů, přijde hlášení.
# Čekání na obnovení kvóty Claude (src/Brzda.cs) je záměr a nehlásí se. Běží před zámkem, aby odhalilo i zaseknutou instanci.
FORMALIZACE="$(dirname "$PREDPISY")"
if [ -n "$(cekajici)" ]; then
    kvota="$(cekajici | while read -r p; do jq -r '.prave // ""' "$FORMALIZACE/$p/prubeh.json" 2>/dev/null; done | grep -c '^čeká na obnovení kvóty')"
    cerstve="$(find "$FORMALIZACE" -type f \( -path '*/kusy/*' -o -name text.tsv \) -mmin "-${FORMALIZACE_STANI_MINUT:-180}" 2>/dev/null | head -1)"
    # Kontrola nálezů se počítá jen u předpisů ve frontě. Dodatečná kontrola hotových předpisů není postup fronty.
    [ -n "$cerstve" ] || cerstve="$(cekajici | while read -r p; do find "$FORMALIZACE/$p" -maxdepth 1 \( -name zverejnit.json -o -name kontrola.json \) -mmin "-${FORMALIZACE_STANI_MINUT:-180}" 2>/dev/null; done | head -1)"
    if [ "$kvota" -eq 0 ] && [ -z "$cerstve" ]; then ohlas stani "už tři hodiny nic nepřibylo, i když fronta není prázdná a nečeká se na kvótu"; fi
fi

# Dočasné soubory modelu jdou do vlastního prostoru s pevnou velikostí mimo systémový disk. Bez něj, nebo když dochází
# místo, se nic nového nespouští. Běžící převody čekají před dalším dotazem samy (src/Misto.cs).
CHYBA="$STAVY/prostor.chyba"
if ! PRAVO_TMP="$("${PROSTOR_SKRIPT:-$REPO/server/prostor.sh}" 2> "$CHYBA")"; then
    duvod="$(tail -1 "$CHYBA")"
    echo "[$(date '+%F %T')] převody čekají na místo: $duvod" >> "$LOG"
    ohlas prostor "převody čekají, $duvod"
    jq -nc '{notify: false, text: "", duvod: "bez_prostoru"}'; exit 0
fi
export PRAVO_TMP

# Běží vždy jen jedna instance: kontrola nálezů velkého zákona trvá déle než rozestup spouštění.
ZAMEK="$STAVY/formalizace-server.pid"
if ! (set -o noclobber; echo $$ > "$ZAMEK") 2>/dev/null; then
    if pid="$(cat "$ZAMEK" 2>/dev/null)" && [ -n "$pid" ] && ps -o command= -p "$pid" 2>/dev/null | grep -q formalizace-server; then
        echo '{"notify":false,"text":"","duvod":"bezi_jina_instance"}'; exit 0
    fi
    echo $$ > "$ZAMEK"
fi
trap 'rm -f "$ZAMEK"' EXIT

# Najednou běží nejvýš FORMALIZACE_SOUBEH převodů. Právě dokončený, dokončovaný (kontrola nálezů na pozadí) nebo odložený
# předpis a předpis, jehož nepřijaté kusy čekají na opakování, místo nezabírá a hned se bere další.
bezi=0; opakuji=0; dokoncuji=0; videne=" "
projdi() {
    local p vysledek
    for p in $(cekajici); do
        [ "$bezi" -lt "$SOUBEH" ] || return
        [[ "$videne" == *" $p "* ]] && continue
        videne+="$p "
        vysledek="$(PREDPIS="$p" PREDPISY_SOUBOR="$PREDPISY" "$SKRIPT")"
        echo "$vysledek"
        case "$(jq -r .duvod <<< "$vysledek")" in
            hotovo|hotovo_uz_hlaseno|odlozeno) ;;
            ceka_na_opakovani) opakuji=$((opakuji + 1)) ;;
            dokoncuje) dokoncuji=$((dokoncuji + 1)) ;;
            *) bezi=$((bezi + 1)) ;;
        esac
    done
}
projdi
# Ve frontě je vždy o jeden zákon víc, než kolik jich smí běžet, aby po dokončení nebylo na co čekat. Další zákony se
# doplňují podle formalizace/fronta.json ze seznamu platných zákonů, který píše denní běh.
potreba=$((SOUBEH + 1 + opakuji + dokoncuji))
zakony="${ZAKONY_SOUBOR:-$(ls -d "$ULOHA"/behy/20*/vystup-vse/zakony.json 2>/dev/null | tail -1)}"
# Příprava textu jednoho zákona trvá asi dvě minuty, proto se přidávají po jednom a každý se spustí hned.
while ceka="$(cekajici | grep -c .)"; [ "$ceka" -lt "$potreba" ]; do
    (cd "$REPO" && ${FORMALIZACE_FRONTA:-"$DOTNET" run src/pravo.cs -- fronta} "$ULOHA/data" "$zakony" formalizace "$((ceka + 1))") >> "$LOG" 2>&1 \
        || { ohlas fronta "nejde doplnit frontu dalších zákonů"; break; }
    [ "$(cekajici | grep -c .)" -gt "$ceka" ] || break
    projdi
done
# Hotové předpisy projdou jeden po druhém kontrolou výjimek (formalizace.sh vyjimky). Běží na pozadí, protože kontrola
# může čekat na obnovení kvóty a fronta převodů na ni čekat nemá.
KONTROLA="$STAVY/vyjimky.pid"
if ! { [ -f "$KONTROLA" ] && ps -o command= -p "$(cat "$KONTROLA")" 2>/dev/null | grep -q "vyjimky"; }; then
    for p in $(jq -r '.[] | select(.formalizace_do != null) | .slozka' "$PREDPISY"); do
        [ -f "$FORMALIZACE/$p/zverejnit.json" ] || continue
        # Hotové a odložené se přeskočí, nedokončené se zkouší znovu nejdřív po hodině.
        [ "$(jq -r --argjson t "$(date +%s)" --argjson r "${FORMALIZACE_ROZESTUP:-3600}" '(.vyjimky // null) != null or $t - (.vyjimky_opakovano // 0) < $r' "$STAVY/formalizace-$p.json" 2>/dev/null)" = true ] && continue
        (trap "" HUP; export PREDPIS="$p" PREDPISY_SOUBOR="$PREDPISY"; exec bash "$SKRIPT" vyjimky) >> "$LOG" 2>&1 < /dev/null &
        echo $! > "$KONTROLA"
        break
    done
fi
# Když nic nezbývá, OrbStack zbytečně nedrží paměť.
[ -n "$(cekajici)" ] || orbctl stop >/dev/null 2>&1
