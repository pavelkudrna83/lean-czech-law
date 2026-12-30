#!/bin/bash
# Denní běh kontroly českého práva na serveru mac-mini. Spouští ho serverové n8n (flow Pravo.DenniKontrola)
# jako uživatel server:  sudo -u server -H /Users/server/pravo-lean/kod/server/denne.sh
#
# Co udělá:
#   1. stáhne otevřené dumpy e-Sbírky a tisky.zip ze psp.cz (jen ty, které se od minula změnily),
#   2. spustí testy, kontrolu výchozího a rozšířeného vzorku a všech druhů předpisů, důkazy v Lean 4 nad všemi druhy, ruční ověření, krok Sněmovna,
#      doklady ze Sbírky a textů tisků, přenos rozboru z laptopu (rucni/rozbor.json), přehled a souhrn,
#   3. porovná nálezy s předchozím úspěšným během (podpříkaz rozdil),
#   4. zapíše stav.json (health check) a řádek do udalosti.jsonl. iMessage posílá laptopový hlídač
#      (flow Pravo.Hlidac v lokálním n8n), protože server zprávy posílat neumí.
#
# Rozložení adresáře úlohy ($ULOHA, výchozí /Users/server/pravo-lean):
#   kod/                kopie repa lean-czech-law (rsync z laptopu)
#   data/               dumpy e-Sbírky, data/psp/tisky.zip a rozbalené data/psp/tisky/, texty tisků v data/psp/texty/
#   rucni/              overeni.json a nalezy-beh4.json pro přenesení ručního ověření, rozbor.json z laptopového rozboru
#   behy/<datum>/       výstupy běhu: vystup/, vystup-sirsi/ a vystup-vse/ (nalezy.json, rozdil.json, prehled.html, souhrn.html)
#   posledni            odkaz na poslední úspěšný běh
#   stav.json           stav posledního běhu, čte ho hlídač
#   udalosti.jsonl      jeden řádek za každý běh
#   davky.json          denní dávky změn pro stránku změn na webu (příkaz davky)
# Log: $LOG (výchozí ~/Library/Logs/pravo-lean.log), ořezává se na posledních 20 000 řádků.
#
# Proměnné pro zkoušku jinde: ULOHA, DOTNET, LOG, PRAVO_WEB_DATA (adresáře dat webu, výchozí staging i produkce), BEZ_STAHOVANI=1 (použije data, která už leží v data/).

set -uo pipefail

ULOHA="${ULOHA:-/Users/server/pravo-lean}"
DOTNET="${DOTNET:-/Users/server/dotnet11/dotnet}"
LAKE="${LAKE:-$HOME/.elan/bin/lake}"
LOG="${LOG:-$HOME/Library/Logs/pravo-lean.log}"
DRUHY_SIRSI="ZAKON,ZAKONUST,VYHLASKA,NARIZVLA"
DUMPY=(001PravniAktZneni 003PravniAktZneniFragment 004PravniAktFragment 006PravniAktMetadata 008PravniAktOdkaz
       030CzechVOCKoncept 032CzechVOCTermin 034CzechVOCVazbaHierarchie)
# Číselník pro zařazení do filtrů na webu a konsolidační vazby, podle kterých se poznají novely předpisů jen pro minulost.
# Bez nich kontrola doběhne, proto jejich stažení není podmínkou.
DUMPY_NEPOVINNE=(020CiselnikSchvalovatel 007PravniAktKonsolidacniVazba)
ZDROJ_ESBIRKA="https://opendata.eselpoint.gov.cz/datove-sady-esbirka"
ZDROJ_TISKY="https://www.psp.cz/eknih/cdrom/opendata/tisky.zip"
DRZET_BEHU=14

export DOTNET_ROOT="$(dirname "$DOTNET")"
export DOTNET_CLI_TELEMETRY_OPTOUT=1
export DOTNET_NOLOGO=1
# Zámky NuGetu ve vlastní složce, aby je nesdílel s dotnetem jiných uživatelů v /tmp/NuGetScratch.
export NUGET_SCRATCH="$HOME/.nuget/scratch"
export PATH="$DOTNET_ROOT:$(dirname "$LAKE"):/usr/bin:/bin:/usr/sbin:/sbin"

KOD="$ULOHA/kod"
DATA="$ULOHA/data"
DEN="$(date +%F)"
BEH="$ULOHA/behy/$DEN"
PRACE="$ULOHA/behy/.rozpracovany"
HOTOVO=0
BEH_ID="$(date +%Y-%m-%dT%H:%M:%S)"
START="$BEH_ID"
KROK="start"
VAROVANI=""
POSOUDIT=""
ZAMEK="$ULOHA/.zamek"
# Zákony v logice jsou od 30. 12. 2026 stažené z webu, část převodů vznikla ze starých znění zákonů. Složka má jen vrstvy.json.
# Vrátit až po novém převodu a nové kontrole nálezů, s Pavlovým souhlasem: smazat komentář i export.
export PRAVO_FORMALIZACE="${PRAVO_FORMALIZACE:-$ULOHA/formalizace-stazeno}"
# Historie denních dávek pro stránku změn. Leží mimo kód (rsync v nasad.sh by ji smazal) a mimo behy/ (mažou se).
DAVKY="${DAVKY:-$ULOHA/davky.json}"

mkdir -p "$(dirname "$LOG")" "$DATA/psp" "$ULOHA/behy" "$ULOHA/rucni"

log() { printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$LOG"; }

# Stav a událost zapíše na konci běhu, i při selhání. Zápis přes dočasný soubor, aby hlídač nečetl půlku.
zapis_stav() {
    local vysledek="$1" chyba="${2:-}"
    local konec; konec="$(date +%Y-%m-%dT%H:%M:%S)"
    local posledni_uspech=""
    [ -f "$ULOHA/stav.json" ] && posledni_uspech="$(jq -r '.posledni_uspech // ""' "$ULOHA/stav.json" 2>/dev/null)"
    [ "$vysledek" = "ok" ] && posledni_uspech="$konec"
    local vzorky='{}'
    for v in vystup vystup-sirsi vystup-vse; do
        local r="$BEH/$v/rozdil.json"
        [ "$vysledek" = "ok" ] && [ -f "$r" ] || continue
        local reseni; reseni="$(jq -c '.snemovna_stav.reseni // null' "$BEH/$v/nalezy.json" 2>/dev/null || echo null)"
        vzorky="$(jq --arg v "$v" --slurpfile r "$r" --argjson reseni "$reseni" '. + {($v): {
            pocet: $r[0].pocet, predchozi_pocet: $r[0].predchozi_pocet, prvni_beh: ($r[0].prvni_beh // false), reseni: $reseni,
            nove: ($r[0].nove | length), zmizele: ($r[0].zmizele | length),
            ukazky_nove: [$r[0].nove[:5][] | {kategorie, zdroj, ustanoveni, cil, url}],
            ukazky_zmizele: [$r[0].zmizele[:5][] | {kategorie, zdroj, ustanoveni, cil, url}]}}' <<< "$vzorky")"
    done
    jq -n --arg beh_id "$BEH_ID" --arg start "$START" --arg konec "$konec" --arg vysledek "$vysledek" \
        --arg krok "$KROK" --arg chyba "$chyba" --arg posledni_uspech "$posledni_uspech" --arg den "$DEN" \
        --arg beh "$BEH" --arg varovani "$VAROVANI" --arg posoudit "$POSOUDIT" --argjson vzorky "$vzorky" \
        '{beh_id: $beh_id, den: $den, start: $start, konec: $konec, vysledek: $vysledek,
          krok_chyby: (if $vysledek == "ok" then null else $krok end), chyba: (if $chyba == "" then null else $chyba end),
          posledni_uspech: (if $posledni_uspech == "" then null else $posledni_uspech end),
          varovani: (if $varovani == "" then null else $varovani end),
          posoudit: (if $posoudit == "" then null else $posoudit end),
          vystupy: (if $vysledek == "ok" then $beh else null end), vzorky: $vzorky}' > "$ULOHA/stav.json.tmp" \
        && mv "$ULOHA/stav.json.tmp" "$ULOHA/stav.json"
    jq -c 'del(.vzorky[]?.ukazky_nove, .vzorky[]?.ukazky_zmizele)' "$ULOHA/stav.json" >> "$ULOHA/udalosti.jsonl"
}

selhani() {
    local chyba="$1"
    HOTOVO=1
    log "SELHÁNÍ v kroku $KROK: $chyba"
    zapis_stav "chyba" "$chyba"
    rmdir "$ZAMEK" 2>/dev/null
    exit 1
}

# Spustí krok, výstup jde do logu. Při nenulovém kódu běh skončí selháním s posledními řádky výstupu.
krok() {
    KROK="$1"; shift
    log "krok $KROK"
    local vystup
    vystup="$("$@" 2>&1)"
    local kod=$?
    printf '%s\n' "$vystup" | sed 's/^/    /' >> "$LOG"
    [ $kod -eq 0 ] || selhani "$(printf '%s' "$vystup" | tail -3 | tr '\n' ' ' | cut -c1-400) (kód $kod)"
}

# Krok, bez kterého má výsledek jen méně údajů. Při selhání běh pokračuje a důvod jde do logu a do pole varovani
# ve stav.json, odkud ho ohlásí laptopový hlídač.
krok_nepovinny() {
    KROK="$1"; shift
    log "krok $KROK (nepovinný)"
    local vystup
    vystup="$("$@" 2>&1)"
    local kod=$?
    printf '%s\n' "$vystup" | sed 's/^/    /' >> "$LOG"
    [ $kod -eq 0 ] && return 0
    log "krok $KROK selhal (kód $kod), běh pokračuje bez něj"
    VAROVANI="${VAROVANI:+$VAROVANI, }$KROK (kód $kod)"
}

# Uloží denní výsledek do větve `vysledky` veřejného repa, aby byla vidět historie nálezů. Klon leží mimo kód
# (rsync v nasad.sh by ho smazal), commit jen při změně, push bez --force. Selhání neshodí běh, jen se zaloguje.
# Potřebuje deploy klíč s právem zápisu (VYSLEDKY_KLIC), dokud chybí, krok se přeskočí.
uloz_vysledky() {
    local zdroj="$1" klon="${VYSLEDKY_KLON:-$ULOHA/vysledky-git}" klic="${VYSLEDKY_KLIC:-$HOME/.ssh/pravo_vysledky}"
    local repo="${VYSLEDKY_REPO:-git@github.com:pavelkudrna83/lean-czech-law.git}"
    [ -f "$klic" ] || { echo "bez klíče $klic, výsledky se do repa neukládají"; return 0; }
    export GIT_SSH_COMMAND="ssh -i $klic -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout=20"
    if [ ! -d "$klon/.git" ]; then
        git clone --quiet --single-branch --branch vysledky "$repo" "$klon" 2>/dev/null || {
            rm -rf "$klon"; git init --quiet -b vysledky "$klon" && git -C "$klon" remote add origin "$repo"; } || return 1
    fi
    git -C "$klon" fetch --quiet origin vysledky 2>/dev/null && git -C "$klon" reset --quiet --hard origin/vysledky
    mkdir -p "$klon/vysledky"
    cp "$zdroj/nalezy.json" "$zdroj/pravo-souhrn.json" "$klon/vysledky/" || return 1
    [ -f "$zdroj/rozdil.json" ] && cp "$zdroj/rozdil.json" "$klon/vysledky/"
    git -C "$klon" add -A vysledky
    if git -C "$klon" diff --cached --quiet; then echo "výsledky beze změny"; return 0; fi
    git -C "$klon" -c user.name="pravo-lean bot" -c user.email="pravo-lean-bot@users.noreply.github.com" \
        commit --quiet -m "výsledky kontroly $DEN" || return 1
    git -C "$klon" push --quiet origin HEAD:refs/heads/vysledky && echo "výsledky uloženy do větve vysledky"
}

# Stáhne soubor, jen když je na serveru novější než místní kopie. Stažený gzip ověří, než přepíše starý.
# Stahuje přes IPv4, protože TLS přes IPv6 na opendata.eselpoint.gov.cz ze serveru visí.
stahni() {
    local url="$1" cil="$2"
    local cast="$cil.part"
    rm -f "$cast"
    local z=(); [ -f "$cil" ] && z=(-z "$cil")
    curl --ipv4 -fsS --retry 3 --retry-delay 30 --connect-timeout 30 -R ${z[@]+"${z[@]}"} -o "$cast" "$url" || { rm -f "$cast"; return 1; }
    if [ -s "$cast" ]; then
        case "$cil" in *.gz) gzip -t "$cast" || { rm -f "$cast"; echo "poškozený gzip $url"; return 1; } ;; esac
        mv "$cast" "$cil"
        echo "staženo $(basename "$cil") ($(du -h "$cil" | cut -f1))"
    else
        rm -f "$cast"
        echo "beze změny $(basename "$cil")"
    fi
}

stahni_vse() {
    for d in "${DUMPY[@]}"; do stahni "$ZDROJ_ESBIRKA/$d.json.gz" "$DATA/$d.json.gz" || return 1; done
    stahni "$ZDROJ_TISKY" "$DATA/psp/tisky.zip" || return 1
    rm -rf "$DATA/psp/tisky.new" && mkdir -p "$DATA/psp/tisky.new" \
        && unzip -q -o "$DATA/psp/tisky.zip" -d "$DATA/psp/tisky.new" \
        && rm -rf "$DATA/psp/tisky" && mv "$DATA/psp/tisky.new" "$DATA/psp/tisky" \
        && touch -r "$DATA/psp/tisky.zip" "$DATA/psp/tisky/tisky.unl"
}

stahni_nepovinne() {
    local d kod=0
    for d in "${DUMPY_NEPOVINNE[@]}"; do stahni "$ZDROJ_ESBIRKA/$d.json.gz" "$DATA/$d.json.gz" || kod=1; done
    return $kod
}

pravo() { (cd "$KOD" && "$DOTNET" run src/pravo.cs -- "$@"); }

# Předá souhrn webu: do každého adresáře z PRAVO_WEB_DATA (oddělené dvojtečkou) zapíše pravo-souhrn.json
# přes dočasný soubor a přejmenování, takže web nikdy nečte rozepsaný soubor. Neplatný JSON nezapíše.
publikuj_web() {
    local souhrn="$1" cil
    jq -e . "$souhrn" > /dev/null || { log "souhrn pro web není platný JSON: $souhrn"; return 1; }
    local IFS=:
    for cil in ${PRAVO_WEB_DATA:-/Users/server/stage/personix-web-publish/App_Data:/Users/server/shared/personix-web/App_Data}; do
        if [ ! -d "$cil" ]; then log "adresář dat webu chybí, přeskakuji: $cil"; continue; fi
        cp "$souhrn" "$cil/.pravo-souhrn.json.tmp-$$" && mv "$cil/.pravo-souhrn.json.tmp-$$" "$cil/pravo-souhrn.json" \
            || { rm -f "$cil/.pravo-souhrn.json.tmp-$$"; log "zápis souhrnu do $cil selhal"; return 1; }
        log "souhrn předán webu: $cil"
    done
}

if ! mkdir "$ZAMEK" 2>/dev/null; then
    # Zámek starší než 6 hodin patří běhu, který spadl bez úklidu.
    if [ -n "$(find "$ZAMEK" -maxdepth 0 -mmin +360 2>/dev/null)" ]; then
        log "odstraňuji starý zámek"; rmdir "$ZAMEK"; mkdir "$ZAMEK"
    else
        log "běh přeskočen, předchozí ještě běží"; echo "běží jiný běh"; exit 0
    fi
fi
trap 'selhani "přerušeno signálem"' INT TERM HUP
trap '[ "$HOTOVO" = 1 ] || selhani "neočekávaný konec skriptu"' EXIT

log "=== start běhu $BEH_ID"
[ -x "$DOTNET" ] || selhani "chybí $DOTNET"
[ -f "$KOD/src/pravo.cs" ] || selhani "chybí kód v $KOD"

# Běh píše do rozpracovaného adresáře a do behy/<datum> ho přesune až po úspěchu,
# takže selhání nepoškodí poslední úspěšný výsledek, se kterým se příště porovnává.
PREDCHOZI=""
[ -L "$ULOHA/posledni" ] && [ -d "$ULOHA/posledni/" ] && PREDCHOZI="$(readlink "$ULOHA/posledni")"
rm -rf "$PRACE"; mkdir -p "$PRACE"

if [ "${BEZ_STAHOVANI:-0}" != "1" ]; then krok stahovani stahni_vse; krok_nepovinny stahovani-ciselniku stahni_nepovinne; fi
krok testy pravo test
krok kontrola pravo kontrola "$DATA" "$PRACE/vystup" "$DEN"
krok kontrola-sirsi env PRAVO_DRUHY="$DRUHY_SIRSI" bash -c 'cd "$1" && "$2" run src/pravo.cs -- kontrola "$3" "$4" "$5"' _ "$KOD" "$DOTNET" "$DATA" "$PRACE/vystup-sirsi" "$DEN"
krok kontrola-vse env PRAVO_DRUHY=VSE bash -c 'cd "$1" && "$2" run src/pravo.cs -- kontrola "$3" "$4" "$5"' _ "$KOD" "$DOTNET" "$DATA" "$PRACE/vystup-vse" "$DEN"
# Důkazy v Lean 4 pro nálezy všech druhů: generátor zapíše moduly do lean/Pravo/Gen a k nálezům pole "lean",
# lake build je ověří a kontrola axiomů odmítne sorry i native_decide. Selhání důkazu zastaví běh jako každý jiný krok.
krok lean-generovani pravo lean "$PRACE/vystup-vse/nalezy.json" "$PRACE/vystup-vse/osnovy.json" "$KOD/lean"
krok lean-overeni bash -c 'cd "$1/lean" && "$2" build 2>&1 | grep -vE "^(✔|⣿)" | tail -20; exit "${PIPESTATUS[0]}"' _ "$KOD" "$LAKE"
if [ -f "$ULOHA/rucni/overeni.json" ] && [ -f "$ULOHA/rucni/nalezy-beh4.json" ]; then
    # Ukázky: id nálezů staršího běhu, které ruční ověření vybralo jako nejsrozumitelnější skutečné chyby (stejně jako beh.sh).
    krok overeni pravo overeni "$ULOHA/rucni/nalezy-beh4.json" "$ULOHA/rucni/overeni.json" "$PRACE/vystup/nalezy.json" N0933 N0828 N0918
fi
# Ruční ověření všech druhů je v repu (overeni/), takže přijde na server s kódem.
krok overeni-vse pravo overeni "$KOD/overeni/nalezy-vse-2026-12-13.json" "$KOD/overeni/overeni-vse-2026-12-13.json" "$PRACE/vystup-vse/nalezy.json" N0027 N0342 N0284
for v in vystup vystup-sirsi vystup-vse; do
    krok "snemovna-$v" pravo snemovna "$DATA/psp/tisky" "$PRACE/$v/nalezy.json"
done
# Obor, ministerstvo a výbor předpisů s nálezem pro filtry na webu. Potřebuje výsledek kroku Sněmovna.
# Bez něj web ukáže jen záložky Závažnost a Proces.
krok_nepovinny zarazeni pravo zarazeni "$DATA" "$KOD/zarazeni/prevodnik.json" "$PRACE/vystup/nalezy.json" "$PRACE/vystup-sirsi/nalezy.json" "$PRACE/vystup-vse/nalezy.json"
# Doklady ze Sbírky a z textů tisků (kde se cíl ruší, nástupce, přechodná ustanovení, období bez řešení) pro všechny vzorky naráz.
krok doklady pravo doklady "$DATA" "$DEN" "$DATA/psp/texty" "$PRACE/vystup/nalezy.json" "$PRACE/vystup-sirsi/nalezy.json" "$PRACE/vystup-vse/nalezy.json"
# Rozbor jazykovým modelem dělá laptop (ClaudePool), sem nahrává cache. Server ji jen přenese k nálezům se stejným otiskem.
if [ -f "$ULOHA/rucni/rozbor.json" ]; then
    krok rozbor-prenos pravo rozbor "$ULOHA/rucni/rozbor.json" --bez-llm "$PRACE/vystup/nalezy.json" "$PRACE/vystup-sirsi/nalezy.json" "$PRACE/vystup-vse/nalezy.json"
fi
# Poslední kontrola před zveřejněním: každý nález se porovná přímo s dumpy e-Sbírky. Nález, který nesedí, souhrn vyřadí a hlídač to ohlásí.
krok zdroj pravo zdroj "$DATA" "$DEN" "$PRACE/vystup/nalezy.json" "$PRACE/vystup-sirsi/nalezy.json" "$PRACE/vystup-vse/nalezy.json"
nesedi="$(jq -r .zdroj_stav.nesedi "$PRACE/vystup-vse/nalezy.json")"
[ "$nesedi" = 0 ] || { log "se zdrojem nesouhlasí $nesedi nálezů"; VAROVANI="${VAROVANI:+$VAROVANI, }zdroj ($nesedi nálezů nesouhlasí s e-Sbírkou)"; }
# Dá se předpis s nálezem použít na nový případ? Posouzení s doklady je v repu, potřebuje výsledek rozboru.
# Kdo na předpisy jen pro minulost věcně odkazuje a jestli je stát novelizuje. Zpřesní skupinu minulost na tři skupiny zrušení.
krok_nepovinny pouziti-fakta pravo pouziti-fakta "$DATA" "$DEN" "$KOD/pouziti/predpisy.json" "$PRACE/vystup-vse/pouziti-fakta.json" "$PRACE/vystup-vse/nalezy.json"
krok pouziti pravo pouziti "$KOD/pouziti/predpisy.json" "$DEN" "$PRACE/vystup/nalezy.json" "$PRACE/vystup-sirsi/nalezy.json" "$PRACE/vystup-vse/nalezy.json" --fakta "$PRACE/vystup-vse/pouziti-fakta.json"
znovu="$(jq -r '.pouziti_stav.znovu_posoudit | join(", ")' "$PRACE/vystup-vse/nalezy.json")"
[ -z "$znovu" ] || POSOUDIT="$znovu"
# Základní kontrola před webem: citovaný text musí doslova stát v odkazovaném ustanovení dnešního znění. Když krok selže, běh skončí a web
# nechá včerejší data.
krok citace pravo citace "$DATA" "$DEN" "$PRACE/vystup-vse/nalezy.json"
# Seznam platných zákonů s oblastmi práva podle věcného rejstříku e-Sbírky. Souhrn webu k němu doplní počty nálezů.
krok zakony pravo zakony "$DATA" "$PRACE/vystup-vse/zakony.json"
# Z kterého znění smí být převody do logiky na webu. Převod z jiného než dnes účinného znění souhrn vynechá, bez tohoto kroku vynechá všechny.
krok_nepovinny platnost pravo platnost "$DATA" "$PRAVO_FORMALIZACE" "$DEN"
# Velikost účinného znění každého zákona, podle ní web odhaduje, kolik času zabere převést zbytek do logiky.
krok velikosti pravo velikosti "$DATA" "$PRACE/vystup-vse/zakony.json"
for v in vystup vystup-sirsi vystup-vse; do
    krok "rozdil-$v" pravo rozdil "${PREDCHOZI:-/neexistuje}/$v/nalezy.json" "$PRACE/$v/nalezy.json" "$PRACE/$v/rozdil.json"
    # Dávka dne pro stránku změn na webu: nálezy ze vzorku, který jde na web, a převod do logiky z predpisy.json.
    [ "$v" = vystup-vse ] && krok_nepovinny davky pravo davky "$DAVKY" "$PRACE/$v/rozdil.json" "$KOD/formalizace/predpisy.json" "$DEN"
    krok "prehled-$v" bash -c 'cd "$1" && "$2" run src/prehled.cs -- "$3/nalezy.json" "$3/prehled.html"' _ "$KOD" "$DOTNET" "$PRACE/$v"
    krok "souhrn-$v" env PRAVO_DAVKY="$DAVKY" bash -c 'cd "$1" && "$2" run src/souhrn.cs -- "$3/nalezy.json" "$3/souhrn.html" "$3/pravo-souhrn.json"' _ "$KOD" "$DOTNET" "$PRACE/$v"
done
krok web publikuj_web "$PRACE/vystup-vse/pravo-souhrn.json"
uloz_vysledky "$PRACE/vystup-vse" >> "$LOG" 2>&1 || log "uložení výsledků do repa selhalo (běh pokračuje)"

KROK="uklid"
rm -rf "$BEH" && mv "$PRACE" "$BEH" || selhani "nepodařilo se přesunout výstupy do $BEH"
ln -sfn "$BEH" "$ULOHA/posledni"
ls -1d "$ULOHA"/behy/????-??-?? 2>/dev/null | sort -r | tail -n +"$((DRZET_BEHU + 1))" | while read -r stary; do rm -rf "$stary"; done
zapis_stav "ok"
HOTOVO=1
log "=== hotovo $(jq -c '.vzorky | map_values({pocet, nove, zmizele})' "$ULOHA/stav.json")"
tail -n 20000 "$LOG" > "$LOG.tmp" && mv "$LOG.tmp" "$LOG"
rmdir "$ZAMEK" 2>/dev/null
cat "$ULOHA/stav.json"
