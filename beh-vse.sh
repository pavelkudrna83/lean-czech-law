#!/usr/bin/env bash
# Celý běh nad všemi druhy předpisů Sbírky: testy, kontrola, přenesení ručního ověření ze složky overeni/,
# Sněmovna, doklady, rozbor jazykovým modelem, HTML přehled a souhrn. Výstup ve vystup-vse/.
#   ./beh-vse.sh [YYYY-MM-DD]
set -euo pipefail
cd "$(dirname "$0")"
DEN="${1:-$(date +%F)}"
OVERENI_ZAKLAD=overeni/nalezy-vse-2026-12-13.json
OVERENI=overeni/overeni-vse-2026-12-13.json

dotnet run src/pravo.cs -- test 2>/dev/null | tail -1
PRAVO_DRUHY=VSE dotnet run src/pravo.cs -- kontrola data vystup-vse "$DEN" 2>/dev/null | grep -vE "…|hotovo|Čtu"
# Ukázky z ručního ověření: zastaralý odkaz v zákoně, prováděcí předpis bez zákona a odkaz, který se brzy rozbije.
dotnet run src/pravo.cs -- overeni "$OVERENI_ZAKLAD" "$OVERENI" vystup-vse/nalezy.json ${UKAZKY:-N0027 N0342 N0284} 2>/dev/null
[ -d data/psp/tisky ] && dotnet run src/pravo.cs -- snemovna data/psp/tisky vystup-vse/nalezy.json 2>/dev/null
[ -f data/020CiselnikSchvalovatel.json.gz ] && { dotnet run src/pravo.cs -- zarazeni data zarazeni/prevodnik.json vystup-vse/nalezy.json | tail -1 || echo "Zařazení selhalo, web bude bez části filtrů"; }
# Doklady ze Sbírky a textů tisků, pak rozbor přes ClaudePool (cache v ~/.local/state/pravo-lean/rozbor.json).
dotnet run src/pravo.cs -- doklady data "$DEN" data/psp/texty vystup-vse/nalezy.json 2>/dev/null | grep -vE "…|hotovo|Čtu"
if curl -sf -m 5 http://127.0.0.1:8765/alive > /dev/null; then
  dotnet run src/pravo.cs -- rozbor "${ROZBOR_CACHE:-$HOME/.local/state/pravo-lean/rozbor.json}" vystup-vse/nalezy.json 2>/dev/null | grep -v "^  rozebráno"
else
  echo "ClaudePool neběží, rozbor jen z cache"
  dotnet run src/pravo.cs -- rozbor "${ROZBOR_CACHE:-$HOME/.local/state/pravo-lean/rozbor.json}" --bez-llm vystup-vse/nalezy.json 2>/dev/null
fi
dotnet run src/pravo.cs -- pouziti pouziti/predpisy.json "$DEN" vystup-vse/nalezy.json 2>/dev/null
dotnet run src/prehled.cs -- vystup-vse/nalezy.json vystup-vse/prehled.html 2>/dev/null | tail -1
dotnet run src/souhrn.cs -- vystup-vse/nalezy.json vystup-vse/souhrn.html 2>/dev/null | tail -1
echo "HOTOVO"
