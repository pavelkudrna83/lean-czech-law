#!/bin/bash
# Náhrada za `lake build <modul>` pro formalizaci na serveru: přeloží jeden kus Leanu napsaný modelem
# v kontejneru bez sítě, bez roota, jen pro čtení a s omezenou pamětí, a ověří, že jeho věty stojí jen
# na standardních axiomech (server/kontejner/over.sh). Formalizace ho dostane v proměnné LAKE.
#
#   (cd lean && server/lake-kontejner.sh build Pravo.<Modul>.KusNN)
#
# Vypíše výstup buildu, řádky bez slova error doplní předponou "error: ", protože brána formalizace
# bere jen ty. Exit 0 přijato, 1 build nebo audit neprošel, 2 špatné volání.
# Proměnné: DOCKER (výchozí docker), LAKE_KONTEJNER_IMAGE (jinak ho vybere a případně postaví kontejner/image.sh).
set -uo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
DOCKER="${DOCKER:-docker}"

[ "${1:-}" = build ] && [ $# -eq 2 ] || { echo "error: lake-kontejner umí jen build <modul>" >&2; exit 2; }
IFS=. read -r koren predpis kus zbytek <<< "$2"
soubor="Pravo/$predpis/$kus.lean"
[ "$koren" = Pravo ] && [ -z "$zbytek" ] && [ -f "$soubor" ] || { echo "error: modul $2 nemá soubor $soubor" >&2; exit 2; }

image="${LAKE_KONTEJNER_IMAGE:-$(DOCKER="$DOCKER" "$REPO/server/kontejner/image.sh")}" \
    || { echo "error: image pro build nejde připravit"; exit 1; }
vstup="$(mktemp -d)"; trap 'rm -rf "$vstup"' EXIT
cp "$soubor" "$vstup/"
chmod -R a+rX "$vstup"

vystup="$("$DOCKER" run --rm --network none --read-only --user 1000:1000 --cap-drop ALL \
    --security-opt no-new-privileges --memory 4g --pids-limit 256 \
    --tmpfs /work:rw,exec,size=1g,uid=1000,gid=1000 --tmpfs /tmp:rw,size=64m,uid=1000,gid=1000 \
    -v "$vstup:/odevzdavka:ro" "$image" "$predpis" 2>&1)"
kod=$?
if [ $kod -eq 0 ] && grep -q '^OK' <<< "$vystup"; then echo "$vystup"; exit 0; fi
sed '/error/!s/^/error: /' <<< "$vystup"
exit 1
