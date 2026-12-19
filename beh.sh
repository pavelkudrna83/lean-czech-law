#!/usr/bin/env bash
# Celý běh vzorku: testy, kontrola dat e-Sbírky, přenesení ručního ověření a HTML přehled.
#   ./beh.sh [YYYY-MM-DD]
set -euo pipefail
cd "$(dirname "$0")"
DEN="${1:-$(date +%F)}"

dotnet run src/pravo.cs -- test 2>/dev/null | tail -1
dotnet run src/pravo.cs -- kontrola data vystup "$DEN" 2>/dev/null | grep -vE "…|hotovo|Čtu"
if [ -f vystup/overeni.json ] && [ -f vystup/nalezy-beh4.json ]; then
  # Ukázky: id nálezů staršího běhu, které ruční ověření vybralo jako nejsrozumitelnější skutečné chyby.
  dotnet run src/pravo.cs -- overeni vystup/nalezy-beh4.json vystup/overeni.json vystup/nalezy.json ${UKAZKY:-N0933 N0828 N0918} 2>/dev/null
fi
dotnet run src/pravo.cs -- pouziti pouziti/predpisy.json "$DEN" vystup/nalezy.json 2>/dev/null
dotnet run src/prehled.cs -- vystup/nalezy.json vystup/prehled.html 2>/dev/null | tail -1
dotnet run src/souhrn.cs -- vystup/nalezy.json vystup/souhrn.html 2>/dev/null | tail -1
echo "HOTOVO"
