#!/bin/bash
# Laptopový rozbor nálezů jazykovým modelem. Volá ho lokální n8n flow Pravo.Rozbor každou hodinu.
#
# Když hlídač stáhl do vystup-server/ novější výstupy, než jaké už prošly rozborem:
#   1. pošle nové a změněné nálezy přes ClaudePool (pravo.cs -- rozbor, cache v ~/.local/state/pravo-lean/rozbor.json),
#   2. znovu vygeneruje prehled.html a souhrn.html ve vystup-server/,
#   3. nahraje cache na server do rucni/rozbor.json, aby ji příští denní běh přenesl do serverových výstupů.
#
# Vypíše jeden JSON objekt {notify, text, duvod}. Selhání hlásí nejvýš jednou za den.
# Log: ~/Library/Logs/pravo-lean-rozbor.log. Proměnné: SERVER, ROZBOR_CACHE, ROZBOR_STAV, DOTNET, VYSTUP.
set -uo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
SERVER="${SERVER:-server@servers-mac-mini}"
CACHE="${ROZBOR_CACHE:-$HOME/.local/state/pravo-lean/rozbor.json}"
STAV="${ROZBOR_STAV:-$HOME/.local/state/pravo-lean/rozbor-stav.json}"
LOG="$HOME/Library/Logs/pravo-lean-rozbor.log"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
DOTNET="${DOTNET:-$(command -v dotnet || echo /usr/local/share/dotnet/dotnet)}"
VYSTUP="${VYSTUP:-$REPO/vystup-server}"
DNES="$(date +%F)"

mkdir -p "$(dirname "$CACHE")" "$(dirname "$LOG")"
[ -f "$STAV" ] || echo '{"zpracovano":"","hlaseno":""}' > "$STAV"
log() { printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$LOG"; }

vysledek() { jq -nc --argjson notify "$1" --arg text "$2" --arg duvod "$3" '{notify: $notify, text: $text, duvod: $duvod}'; }

selhani() {
    log "SELHÁNÍ: $1"
    if [ "$(jq -r .hlaseno "$STAV")" = "$DNES" ]; then vysledek false "" "selhani_uz_hlaseno"; exit 0; fi
    jq --arg d "$DNES" '.hlaseno = $d' "$STAV" > "$STAV.tmp" && mv "$STAV.tmp" "$STAV"
    vysledek true "Rozbor nálezů kontroly práva selhal: $1. Log je v ~/Library/Logs/pravo-lean-rozbor.log." "selhani"
    exit 0
}

# Běh může na obnovení kvóty čekat hodiny. Další hodinové spuštění mezitím nic nedělá. Zámek po spadlém běhu se pozná podle PID.
ZAMEK="$STAV.zamek"
if ! mkdir "$ZAMEK" 2>/dev/null; then
    if kill -0 "$(cat "$ZAMEK/pid" 2>/dev/null || echo x)" 2>/dev/null; then vysledek false "" "uz_bezi"; exit 0; fi
    log "odstraňuji zámek po spadlém běhu"
    rm -rf "$ZAMEK"
    mkdir "$ZAMEK" 2>/dev/null || { vysledek false "" "uz_bezi"; exit 0; }
fi
echo $$ > "$ZAMEK/pid"
trap 'rm -rf "$ZAMEK"' EXIT
trap "exit 143" TERM INT HUP

soubory=()
for v in vystup vystup-sirsi vystup-vse; do [ -f "$VYSTUP/$v/nalezy.json" ] && soubory+=("$VYSTUP/$v/nalezy.json"); done
[ ${#soubory[@]} -gt 0 ] || { vysledek false "" "bez_vystupu"; exit 0; }
# Výstupy ze serveru bez kroku doklady (před jeho nasazením) se nerozebírají, model by neměl z čeho vycházet.
for f in "${soubory[@]}"; do jq -e '.doklady_stav' "$f" > /dev/null 2>&1 || { vysledek false "" "bez_dokladu"; exit 0; }; done

otisk="$(cat "${soubory[@]}" | shasum -a 256 | cut -c1-16)"
# Výstupy, které už rozborem prošly, mají otisk uložený i s polem "rozbor", proto se porovnává jen zdrojový otisk.
if [ "$(jq -r .zpracovano "$STAV")" = "$otisk" ]; then vysledek false "" "nic_noveho"; exit 0; fi

curl -sf -m 5 http://127.0.0.1:8765/alive > /dev/null || selhani "ClaudePool na 127.0.0.1:8765 neodpovídá"

log "rozbor ${soubory[*]}"
(cd "$REPO" && "$DOTNET" run src/pravo.cs -- rozbor "$CACHE" "${soubory[@]}") >> "$LOG" 2>&1 || selhani "příkaz rozbor skončil chybou"
# Fakta o předpisech jen pro minulost spočítal denní běh na serveru a leží vedle nálezů.
fakta=(); [ -f "$VYSTUP/vystup-vse/pouziti-fakta.json" ] && fakta=(--fakta "$VYSTUP/vystup-vse/pouziti-fakta.json")
(cd "$REPO" && "$DOTNET" run src/pravo.cs -- pouziti pouziti/predpisy.json "$DNES" "${soubory[@]}" ${fakta[@]+"${fakta[@]}"}) >> "$LOG" 2>&1 || selhani "příkaz pouziti skončil chybou"
for v in vystup vystup-sirsi vystup-vse; do
    [ -f "$VYSTUP/$v/nalezy.json" ] || continue
    (cd "$REPO" && "$DOTNET" run src/prehled.cs -- "$VYSTUP/$v/nalezy.json" "$VYSTUP/$v/prehled.html" \
        && "$DOTNET" run src/souhrn.cs -- "$VYSTUP/$v/nalezy.json" "$VYSTUP/$v/souhrn.html") >> "$LOG" 2>&1 || selhani "přehled nebo souhrn $v selhal"
done

if rsync -a -e "ssh -o BatchMode=yes -o ConnectTimeout=10" "$CACHE" "$SERVER:/Users/server/pravo-lean/rucni/rozbor.json" >> "$LOG" 2>&1; then
    log "cache nahrána na server"
else
    log "cache se na server nenahrála (server nedostupný), zkusí se příště"
fi

novy="$(cat "${soubory[@]}" | shasum -a 256 | cut -c1-16)"
jq --arg o "$otisk" --arg n "$novy" '.zpracovano = $n | .zdroj = $o' "$STAV" > "$STAV.tmp" && mv "$STAV.tmp" "$STAV"
bez="$(jq -r '.rozbor_stav.bez_rozboru // 0' "$VYSTUP/vystup-vse/nalezy.json" 2>/dev/null || echo 0)"
log "hotovo, bez rozboru zůstalo $bez nálezů"
[ "$bez" -gt 0 ] && selhani "$bez nálezů zůstalo bez rozboru (ClaudePool neodpověděl na všechny dávky)"
vysledek false "" "hotovo"
