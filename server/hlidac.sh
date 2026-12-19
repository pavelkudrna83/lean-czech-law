#!/bin/bash
# Laptopový hlídač denní kontroly práva na serveru mac-mini. Volá ho lokální n8n flow Pravo.Hlidac.
#
#   hlidac.sh zjisti        přečte stav.json ze serveru, stáhne poslední výstupy do vystup-server/
#                           a vypíše {notify, text, klic, duvod}
#   hlidac.sh potvrd <klic> zapamatuje si, že zpráva s tímto klíčem odešla (volá se až po sent:true)
#
# Hlásí se:
#   - selhání běhu (jednou za běh),
#   - úspěšný běh, ve kterém přibyly nebo zmizely nálezy, a první běh (jednou za běh),
#   - úspěšný běh, kterému selhal nepovinný krok (jednou za týden, dokud to trvá),
#   - poslední úspěch starší než 26 hodin (jednou za den).
# Nedostupný server se nehlásí, ten hlídá TrayApp.ServerReachability.
#
# Proměnné: SERVER, STAV_SOUBOR (místní stav.json místo serveru, pro testy), HLIDAC_STAV, TED, BEZ_STAHOVANI_VYSTUPU=1.
set -uo pipefail

SERVER="${SERVER:-server@servers-mac-mini}"
ULOHA_SERVER="/Users/server/pravo-lean"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
HLIDAC_STAV="${HLIDAC_STAV:-$HOME/.local/state/pravo-lean/hlidac.json}"
TED="${TED:-$(date +%Y-%m-%dT%H:%M:%S)}"
MAX_HODIN=26
SSH=(ssh -n -o BatchMode=yes -o ConnectTimeout=10 "$SERVER")

mkdir -p "$(dirname "$HLIDAC_STAV")"
[ -f "$HLIDAC_STAV" ] || echo '{"oznameno":[]}' > "$HLIDAC_STAV"

case "${1:-}" in
potvrd)
    klic="${2:?chybí klíč}"
    jq --arg k "$klic" '.oznameno = ((.oznameno - [$k]) + [$k] | .[-60:])' "$HLIDAC_STAV" > "$HLIDAC_STAV.tmp" && mv "$HLIDAC_STAV.tmp" "$HLIDAC_STAV"
    echo "{\"potvrzeno\":\"$klic\"}"
    ;;
zjisti)
    if [ -n "${STAV_SOUBOR:-}" ]; then
        stav="$(cat "$STAV_SOUBOR" 2>/dev/null)"
    else
        stav="$("${SSH[@]}" cat "$ULOHA_SERVER/stav.json" 2>/dev/null)"
    fi
    if [ -z "$stav" ] || ! jq -e . >/dev/null 2>&1 <<< "$stav"; then
        echo '{"notify":false,"duvod":"nedostupny"}'; exit 0
    fi
    if [ "${BEZ_STAHOVANI_VYSTUPU:-0}" != "1" ] && [ "$(jq -r .vysledek <<< "$stav")" = "ok" ]; then
        rsync -a --delete -e "ssh -o BatchMode=yes -o ConnectTimeout=10" "$SERVER:$ULOHA_SERVER/posledni/" "$REPO/vystup-server/" >/dev/null 2>&1
    fi
    jq -n --argjson s "$stav" --slurpfile h "$HLIDAC_STAV" --arg ted "$TED" --argjson max "$MAX_HODIN" --arg repo "$REPO" '
        def cas: sub("\\.[0-9]+"; "") | strptime("%Y-%m-%dT%H:%M:%S") | mktime;
        def den($d): ($d[8:10] | tonumber | tostring) + ". " + ($d[5:7] | tonumber | tostring) + ".";
        def nazev: if . == "vystup" then "zákony" elif . == "vystup-sirsi" then "zákony, vyhlášky a nařízení" else "všechny předpisy" end;
        def misto: .zdroj + (if .ustanoveni and .ustanoveni != "celý předpis" then " " + .ustanoveni else "" end)
                   + (if .cil then " → " + .cil else "" end) + " (" + ({odkaz_na_zruseny_predpis: "odkaz na zrušený předpis", odkaz_na_zruseny_paragraf: "odkaz na zrušené ustanovení",
                                odkaz_na_neexistujici_ustanoveni: "odkaz na neexistující ustanovení", nemozne_datum: "nemožné datum",
                                zdvojene_slovo: "zdvojené slovo", rozbije_se_brzy: "odkaz se brzy rozbije", zmocneni_ze_zruseneho_predpisu: "prováděcí předpis bez zákona"}[.kategorie] // .kategorie) + ")";
        ($h[0].oznameno) as $oznameno
        | ($s.posledni_uspech) as $uspech
        | ((($ted | cas) - (if $uspech then ($uspech | cas) else 0 end)) / 3600) as $hodin
        | ($s.vzorky // {}) as $vz
        | ([$vz[] | .nove + .zmizele] | add // 0) as $zmen
        | ([$vz[] | .prvni_beh] | any) as $prvni
        | ("varovani-" + ((($ted | cas) / 604800) | floor | tostring) + "-" + ($s.varovani // "")) as $klic_varovani
        | if $s.vysledek != "ok" and ($oznameno | index("chyba-" + $s.beh_id) | not) then
            {notify: true, duvod: "selhani", klic: ("chyba-" + $s.beh_id),
             text: ("Kontrola práva na serveru selhala " + den($s.den) + " v kroku " + ($s.krok_chyby // "?") + ": " + ($s.chyba // "?")
                    + ". Log je na mac-mini v ~/Library/Logs/pravo-lean.log.")}
          elif $s.vysledek == "ok" and ($zmen > 0 or $prvni) and ($oznameno | index("beh-" + $s.beh_id) | not) then
            {notify: true, duvod: (if $prvni then "prvni_beh" else "zmena" end), klic: ("beh-" + $s.beh_id),
             text: ("Kontrola práva " + den($s.den) + (if $prvni then " (první běh na serveru)" else "" end) + ": "
                    + ([$vz | to_entries[] | (.key | nazev) + " " + (.value.pocet | tostring) + " nálezů"
                        + (if .value.prvni_beh then "" else " (nové +" + (.value.nove | tostring) + ", zmizelé −" + (.value.zmizele | tostring) + ")" end)] | join(", "))
                    + "."
                    + (if $prvni then "" else
                        ([$vz[] | .ukazky_nove[]] | unique_by(.zdroj, .ustanoveni, .cil, .kategorie) | .[:3]
                          | if length > 0 then " Nové: " + (map(misto) | join("; ")) + "." else "" end)
                        + ([$vz[] | .ukazky_zmizele[]] | unique_by(.zdroj, .ustanoveni, .cil, .kategorie) | .[:3]
                          | if length > 0 then " Zmizelé: " + (map(misto) | join("; ")) + "." else "" end)
                      end)
                    + " Přehled: " + $repo + "/vystup-server/vystup/prehled.html")}
          elif $s.vysledek == "ok" and $s.varovani != null and ($oznameno | index($klic_varovani) | not) then
            {notify: true, duvod: "varovani", klic: $klic_varovani,
             text: ("Kontrola práva " + den($s.den) + " doběhla, ale bez kroku " + $s.varovani
                    + ". Filtry na webu mohou být neúplné. Log je na mac-mini v ~/Library/Logs/pravo-lean.log.")}
          elif $s.vysledek == "ok" and $s.posoudit != null and ($oznameno | index("posoudit-" + $s.posoudit) | not) then
            {notify: true, duvod: "posoudit", klic: ("posoudit-" + $s.posoudit),
             text: ("Kontrola práva " + den($s.den) + ": změnily se předpisy, u kterých jsme posuzovali, jestli se dají použít na nový případ ("
                    + $s.posoudit + "). Je potřeba je posoudit znovu v pouziti/predpisy.json. Do té doby je web počítá mezi chyby jako nejisté.")}
          elif $hodin > $max and ($oznameno | index("stale-" + $ted[0:10]) | not) then
            {notify: true, duvod: "vynechany_beh", klic: ("stale-" + $ted[0:10]),
             text: ("Kontrola práva na serveru neproběhla úspěšně "
                    + (if $uspech then "od " + den($uspech[0:10]) + " (" + ($hodin | floor | tostring) + " hodin)" else "ani jednou" end)
                    + ". Poslední běh: " + ($s.vysledek // "?") + (if $s.krok_chyby then " v kroku " + $s.krok_chyby else "" end) + ".")}
          else {notify: false, duvod: "nic_noveho"} end'
    ;;
*)
    echo "Použití: hlidac.sh zjisti | potvrd <klic>" >&2; exit 2 ;;
esac
