#!/bin/bash
# Formalizace na serveru mac-mini. Volá ho serverové n8n flow Pravo.FormalizaceServer přes sudo -u server -H.
#
#   formalizace-server.sh             každou hodinu: spustí server/formalizace.sh pro každý čekající předpis souběžně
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
export FORMALIZACE_HLASENI="$ULOHA/formalizace-hlaseni.jsonl"

if [ "${1:-}" = live ]; then
    # Živý stav se skládá z live-predpis.json všech předpisů, formalizace ho přepisuje při každém kusu.
    PRAVO_LIVE_MISTNE=1 exec "$REPO/server/live.sh"
fi

if ! orbctl status 2>/dev/null | grep -q Running; then
    orbctl start >/dev/null 2>&1
    for _ in $(seq 30); do docker info >/dev/null 2>&1 && break; sleep 2; done
fi
# Každý nedokončený předpis s formalizovat: true má vlastní převod, nejvýš FORMALIZACE_SOUBEH najednou. Hotové se
# nespouštějí. Když nic nečeká, formalizace.sh si vybere poslední dokončený a jeho hotovo jen jednou dohlásí.
SKRIPT="${FORMALIZACE_SKRIPT:-$REPO/server/formalizace.sh}"
PREDPISY="${PREDPISY_SOUBOR:-$REPO/formalizace/predpisy.json}"
cekajici="$(jq -r --argjson n "${FORMALIZACE_SOUBEH:-3}" \
    '[.[] | select(.formalizovat == true and .formalizace_do == null) | .slozka][:$n][]' "$PREDPISY")"
if [ -z "$cekajici" ]; then
    vysledek="$(PREDPISY_SOUBOR="$PREDPISY" "$SKRIPT")"
    echo "$vysledek"
    # Fronta je hotová a nic neběží, OrbStack pak zbytečně nedrží paměť.
    [ "$(jq -r .duvod <<< "$vysledek")" = "hotovo_uz_hlaseno" ] && orbctl stop >/dev/null 2>&1
    exit 0
fi
for p in $cekajici; do PREDPIS="$p" PREDPISY_SOUBOR="$PREDPISY" "$SKRIPT"; done
