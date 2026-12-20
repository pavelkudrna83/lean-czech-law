#!/bin/bash
# Příjem odevzdávky dobrovolníka (docs/index-ustanoveni.md, 6.4 až 6.6) na laptopu.
#
#   server/prijem.sh <odevzdávka.age> <úkol.json>
#
# 1. dešifruje soukromým klíčem z ~/n8n/secrets/pravo-prijem-age-key (jinde PRIJEM_KLIC) do dočasné složky,
# 2. rozbalí jen povolené soubory (kusy/kusNN.flowbiz, kusy/kusNN.json, lean/KusNN.lean, denik.json),
# 3. kontrola-odevzdavky: otisky vstupu, pokrytí, popis, statický filtr Leanu (nic z odevzdávky nespouští),
# 4. build a audit axiomů v kontejneru OrbStacku bez sítě, bez roota, s odevzdávkou jen pro čtení,
# 5. porovnání faktů s naším převodem téhož předpisu.
# OrbStack, který skript sám zapnul, na konci zase vypne. Výsledek jde do delegovani/prijem/<id>.txt,
# log ~/Library/Logs/pravo-prijem.log. Exit 0 přijato, 1 odmítnuto, 2 chyba prostředí.
set -uo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
KLIC="${PRIJEM_KLIC:-$HOME/n8n/secrets/pravo-prijem-age-key}"
LOG="${PRIJEM_LOG:-$HOME/Library/Logs/pravo-prijem.log}"
DOCKER="${DOCKER:-docker}"
AGE="${AGE:-age}"
BEZ_KONTEJNERU="${PRIJEM_BEZ_KONTEJNERU:-}"   # jen pro testy skriptu
log() { mkdir -p "$(dirname "$LOG")"; printf '[%s] %s\n' "$(date '+%F %T')" "$*" >> "$LOG"; }
konec() { echo "$2" >&2; log "konec ($1): $2"; exit "$1"; }

[ $# -eq 2 ] || konec 2 "Použití: server/prijem.sh <odevzdávka.age> <úkol.json>"
SOUBOR="$1"; UKOL="$(cd "$(dirname "$2")" && pwd)/$(basename "$2")"
[ -f "$SOUBOR" ] || konec 2 "Odevzdávka $SOUBOR neexistuje."
[ -f "$UKOL" ] || konec 2 "Úkol $UKOL neexistuje."
[ -r "$KLIC" ] || konec 2 "Chybí soukromý klíč příjmu ($KLIC). Vytvoří ho Pavel: age-keygen -o $KLIC"
ID="$(jq -r .id "$UKOL")"; SLOZKA="$(jq -r .slozka "$UKOL")"
MODUL="$(jq -r --arg s "$SLOZKA" '.[] | select(.slozka == $s) | .modul' "$REPO/formalizace/predpisy.json")"
[ -n "$MODUL" ] || konec 2 "Předpis $SLOZKA není v predpisy.json."
log "start $ID ($SOUBOR)"

PRACE="$(mktemp -d)"
ZAPNUL_ORB=""
uklid() {
    chmod -R u+w "$PRACE" 2>/dev/null; rm -rf "$PRACE"
    if [ -n "$ZAPNUL_ORB" ]; then orbctl stop >/dev/null 2>&1; osascript -e 'quit app "OrbStack"' >/dev/null 2>&1; log "OrbStack vypnut"; fi
}
trap uklid EXIT

"$AGE" -d -i "$KLIC" -o "$PRACE/odevzdavka.tar" "$SOUBOR" 2>/dev/null || konec 1 "Odevzdávku nejde dešifrovat naším klíčem."

# Jen povolené cesty, žádné odkazy ani adresáře mimo kusy/ a lean/.
POVOLENO='^(\./)?(kusy/|lean/|kusy/kus[0-9]{2}[ab]*\.(flowbiz|json)|lean/Kus[0-9]{2}[ab]*\.lean|denik\.json)$'
tar -tvf "$PRACE/odevzdavka.tar" | awk '{print substr($1,1,1)}' | grep -qv '[-d]' && konec 1 "Odevzdávka obsahuje odkaz nebo zvláštní soubor."
nepovolene="$(tar -tf "$PRACE/odevzdavka.tar" | grep -Ev "$POVOLENO" | grep -v '^\./$' || true)"
[ -z "$nepovolene" ] || konec 1 "Odevzdávka obsahuje nepovolené soubory: $(echo "$nepovolene" | head -5 | tr '\n' ' ')"
mkdir -p "$PRACE/o" && tar -xf "$PRACE/odevzdavka.tar" -C "$PRACE/o" --no-same-owner --no-same-permissions \
    || konec 1 "Odevzdávku nejde rozbalit."
chmod -R a-w "$PRACE/o"

VYSLEDEK="$REPO/delegovani/prijem/$ID.txt"; mkdir -p "$(dirname "$VYSLEDEK")"
{
    echo "Odevzdávka $ID, přijato $(date '+%F %T')"
    jq -r '"Deník: model \(.model // "?"), nástroje \(.nastroje // "?"), od \(.od // "?") do \(.do // "?")"' "$PRACE/o/denik.json" 2>/dev/null || echo "Deník chybí."
} > "$VYSLEDEK"

echo "== kontrola odevzdávky"
cd "$REPO"
kontrola="$(dotnet run src/pravo.cs -- kontrola-odevzdavky "$UKOL" "formalizace/$SLOZKA/text.tsv" "$PRACE/o" 2>/dev/null)"; rc=$?
echo "$kontrola" | tee -a "$VYSLEDEK"
[ $rc = 0 ] || { echo "ODMÍTNUTO: kontrola" >> "$VYSLEDEK"; konec 1 "Odevzdávka $ID neprošla kontrolou."; }

if [ -z "$BEZ_KONTEJNERU" ]; then
    echo "== build a axiomy v kontejneru bez sítě"
    if ! orbctl status 2>/dev/null | grep -qi running; then
        orbctl start >/dev/null 2>&1 || open -a OrbStack
        ZAPNUL_ORB=1; log "OrbStack zapnut"
        for _ in $(seq 30); do "$DOCKER" info >/dev/null 2>&1 && break; sleep 2; done
    fi
    TOOLCHAIN="$(cat lean/lean-toolchain)"
    otisk="$(cat lean/lakefile.toml lean/Pravo/Audit.lean lean/Pravo/Cas.lean lean/Pravo/Pravidlo.lean $(find lean/Pravo/Spravni -maxdepth 1 -name '*.lean' ! -name 'Kus*' | sort) server/kontejner/* | shasum | cut -c1-8)"
    IMAGE="pravo-lean-build:$otisk"
    if ! "$DOCKER" image inspect "$IMAGE" >/dev/null 2>&1; then
        echo "   stavím image $IMAGE (jednou, potřebuje síť)"
        ctx="$PRACE/ctx"; mkdir -p "$ctx/zaklad/Pravo/Spravni"
        cp lean/lakefile.toml lean/lean-toolchain lean/lake-manifest.json "$ctx/zaklad/"
        cp lean/Pravo/Audit.lean lean/Pravo/Cas.lean lean/Pravo/Pravidlo.lean "$ctx/zaklad/Pravo/"
        find lean/Pravo/Spravni -maxdepth 1 -name '*.lean' ! -name 'Kus*' -exec cp {} "$ctx/zaklad/Pravo/Spravni/" \;
        cp server/kontejner/Dockerfile server/kontejner/over.sh "$ctx/"
        "$DOCKER" build -q --build-arg "TOOLCHAIN=$TOOLCHAIN" -t "$IMAGE" "$ctx" >/dev/null || konec 2 "Image pro build nejde postavit."
    fi
    build="$("$DOCKER" run --rm --network none --read-only --user 1000:1000 --cap-drop ALL \
        --security-opt no-new-privileges --memory 4g --pids-limit 256 \
        --tmpfs /work:rw,exec,size=1g,uid=1000,gid=1000 --tmpfs /tmp:rw,size=64m,uid=1000,gid=1000 \
        -v "$PRACE/o/lean:/odevzdavka:ro" "$IMAGE" "$MODUL" 2>&1)"
    echo "$build" | tee -a "$VYSLEDEK"
    echo "$build" | grep -q '^OK' || { echo "ODMÍTNUTO: build" >> "$VYSLEDEK"; konec 1 "Lean odevzdávky $ID neprošel buildem nebo auditem."; }
fi

echo "== porovnání s naším převodem"
nase="$PRACE/nase"; mkdir -p "$nase/kusy"
cp formalizace/"$SLOZKA"/kusy/kus*.flowbiz "$nase/kusy/" 2>/dev/null
if ls "$nase/kusy"/kus*.flowbiz >/dev/null 2>&1; then
    dotnet run src/pravo.cs -- porovnej-odevzdavky "$UKOL" "$PRACE/o" "$nase" 2>/dev/null | tee -a "$VYSLEDEK"
else
    echo "náš převod $SLOZKA zatím není, porovná se s partnerem" | tee -a "$VYSLEDEK"
fi
echo "PŘIJATO" >> "$VYSLEDEK"
log "přijato $ID"
echo "Odevzdávka $ID přijata, výsledek v ${VYSLEDEK#"$REPO"/}"
