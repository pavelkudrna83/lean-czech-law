#!/bin/bash
# Pracovní prostor převodu na serveru: diskový obraz s pevnou velikostí na velkém externím disku. Dočasné soubory modelu
# jdou do něj, takže systémový disk nese jen kód a rozdělané kusy a převod nikdy nezabere víc, než kolik má obraz.
# Obraz rozlišuje velikost písmen, T.lean a t.lean jsou v něm dva soubory.
#
#   server/prostor.sh    připojí prostor (poprvé ho založí), uklidí složky starší než den a vypíše cestu pro PRAVO_TMP
#
# Exit 1 a důvod na chybovém výstupu, když prostor nejde připojit nebo dochází místo v něm či na systémovém disku.
# Proměnné: PROSTOR_DISK (připojený svazek), PROSTOR_BOD (kam se obraz připojí), PROSTOR_VELIKOST,
# PRAVO_MIN_SYSTEM_GB a PRAVO_MIN_PROSTOR_GB (stejné prahy drží za běhu převodu src/Misto.cs).
set -uo pipefail
ULOHA="$(cd "$(dirname "$0")/../.." && pwd)"
DISK="${PROSTOR_DISK:-/Volumes/photos}"
OBRAZ="$DISK/.pravo-prostor/pravo.sparsebundle"
BOD="${PROSTOR_BOD:-$ULOHA/prostor}"
VELIKOST="${PROSTOR_VELIKOST:-20g}"
konec() { echo "$1" >&2; exit 1; }
pripojeno() { mount | grep -qF " on $1 ("; }
volno_gb() { df -g "$1" | awk 'NR==2 {print $4}'; }

if ! pripojeno "$BOD"; then
    # Bez připojeného svazku by obraz vznikl v prázdné složce na systémovém disku.
    pripojeno "$DISK" || konec "disk $DISK pro pracovní prostor není připojený"
    if [ ! -d "$OBRAZ" ]; then
        mkdir -p "$(dirname "$OBRAZ")" && hdiutil create -quiet -size "$VELIKOST" -type SPARSEBUNDLE \
            -fs "Case-sensitive APFS" -volname pravo-prostor "$OBRAZ" || konec "pracovní prostor $OBRAZ nejde založit"
    fi
    mkdir -p "$BOD" && hdiutil attach -quiet -nobrowse -owners on -mountpoint "$BOD" "$OBRAZ" \
        && pripojeno "$BOD" || konec "pracovní prostor $OBRAZ nejde připojit"
fi
mkdir -p "$BOD/tmp" || konec "do pracovního prostoru $BOD nejde zapisovat"
find "$BOD/tmp" -mindepth 1 -maxdepth 1 -mtime +0 -exec rm -rf {} + 2>/dev/null

system="$(volno_gb "$ULOHA")"; prostor="$(volno_gb "$BOD")"
[ "${system:-0}" -ge "${PRAVO_MIN_SYSTEM_GB:-10}" ] || konec "na systémovém disku serveru zbývá jen ${system:-?} GB"
[ "${prostor:-0}" -ge "${PRAVO_MIN_PROSTOR_GB:-2}" ] || konec "v pracovním prostoru převodu zbývá jen ${prostor:-?} GB"
echo "$BOD/tmp"
