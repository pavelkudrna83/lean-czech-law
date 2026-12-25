#!/bin/bash
# Testy serverového spouštění formalizace (server/formalizace-server.sh) bez OrbStacku a ClaudePoolu: orbctl a docker
# jsou podvržené v $HOME/.orbstack/bin, formalizace.sh nahrazuje FORMALIZACE_SKRIPT, seznam předpisů PREDPISY_SOUBOR.
#   tests/test-formalizace-server.sh
set -uo pipefail
cd "$(dirname "$0")/.."
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
ok=0; chyb=0
over() { if [ "$2" = "$3" ]; then ok=$((ok+1)); else chyb=$((chyb+1)); echo "  ✗ $1: čekáno «$2», je «$3»"; fi; }

mkdir -p "$TMP/home/.orbstack/bin"
cat > "$TMP/home/.orbstack/bin/orbctl" <<EOF
#!/bin/bash
echo "orbctl \$*" >> "$TMP/volani"
[ "\$1" = status ] && echo Running
exit 0
EOF
printf '#!/bin/bash\nexit 0\n' > "$TMP/home/.orbstack/bin/docker"
# n8n spouští skript bez konzole a nohup z macOS tam hned skončí chybou.
printf '#!/bin/bash\nexit 127\n' > "$TMP/home/.orbstack/bin/nohup"
cat > "$TMP/formalizace.sh" <<EOF
#!/bin/bash
echo "\${1:-predpis} \${PREDPIS:-sam}" >> "$TMP/volani"
echo "\$PRAVO_TMP" > "$TMP/pravo-tmp"
echo "model \${FORMALIZACE_MODEL:-vychozi} \${REVIZE_MODEL:-vychozi}" >> "$TMP/volani"
echo "kostra \${PRAVO_KOSTRA:-neni}" >> "$TMP/volani"
promenna="DUVOD_\$PREDPIS"
echo "{\"notify\":false,\"text\":\"\",\"duvod\":\"\${!promenna:-spusteno}\"}"
EOF
printf '#!/bin/bash\necho "fronta $*" >> "%s/volani"\n[ -n "$PRIDAT" ] && cp "$PRIDAT" "%s/predpisy.json"\nexit ${FRONTA_KOD:-0}\n' "$TMP" "$TMP" > "$TMP/fronta.sh"; chmod +x "$TMP/fronta.sh"
chmod +x "$TMP/home/.orbstack/bin/"* "$TMP/formalizace.sh"

printf '#!/bin/bash\n[ -z "$PROSTOR_CHYBA" ] || { echo "$PROSTOR_CHYBA" >&2; exit 1; }\necho /prostor/tmp\n' > "$TMP/prostor.sh"; chmod +x "$TMP/prostor.sh"

spust() {
    echo "$1" > "$TMP/predpisy.json"; : > "$TMP/volani"
    HOME="$TMP/home" PROSTOR_SKRIPT="$TMP/prostor.sh" FORMALIZACE_FRONTA="$TMP/fronta.sh" ZAKONY_SOUBOR=zakony.json FORMALIZACE_HLASENI="$TMP/hlaseni" FORMALIZACE_SKRIPT="$TMP/formalizace.sh" PREDPISY_SOUBOR="$TMP/predpisy.json" "${@:2}" \
        server/formalizace-server.sh > "$TMP/vystup"
}

spust '[{"slozka":"a","formalizovat":true,"formalizace_do":"2026-12-18"},{"slozka":"b","formalizovat":true},{"slozka":"c","formalizovat":true},{"slozka":"d"}]' env
over "čekající předpisy běží souběžně, hotové a nevybrané ne" "predpis b|predpis c" "$(grep predpis "$TMP/volani" | paste -sd'|' -)"
over "výsledek za každý spuštěný předpis" "2" "$(wc -l < "$TMP/vystup" | tr -d ' ')"

over "bez nastavení platí výchozí modely" "model vychozi vychozi" "$(grep -m1 model "$TMP/volani")"
over "nové převody píšou větnou kostru" "kostra 1" "$(grep -m1 kostra "$TMP/volani")"
echo 'FORMALIZACE_MODEL=opus' > "$TMP/nastaveni.env"
spust '[{"slozka":"b","formalizovat":true}]' env FORMALIZACE_NASTAVENI="$TMP/nastaveni.env"
over "model se přepne souborem nastavení" "model opus vychozi" "$(grep -m1 model "$TMP/volani")"
echo 'PRAVO_KOSTRA=0' > "$TMP/nastaveni.env"
spust '[{"slozka":"b","formalizovat":true}]' env FORMALIZACE_NASTAVENI="$TMP/nastaveni.env"
over "kostra jde vypnout souborem nastavení" "kostra 0" "$(grep -m1 kostra "$TMP/volani")"

spust '[{"slozka":"b","formalizovat":true},{"slozka":"c","formalizovat":true},{"slozka":"e","formalizovat":true}]' env FORMALIZACE_SOUBEH=2
over "souběh je omezený" "predpis b|predpis c" "$(grep predpis "$TMP/volani" | paste -sd'|' -)"

spust '[{"slozka":"b","formalizovat":true},{"slozka":"c","formalizovat":true},{"slozka":"e","formalizovat":true}]' env FORMALIZACE_SOUBEH=2 DUVOD_b=dokoncuje
over "dokončovaný předpis místo nezabírá" "predpis b|predpis c|predpis e" "$(grep predpis "$TMP/volani" | paste -sd'|' -)"

spust '[{"slozka":"a","formalizovat":true,"formalizace_do":"2026-12-18"}]' env
over "bez zbývajících předpisů se vypne OrbStack" "1" "$(grep -c 'orbctl stop' "$TMP/volani")"

spust '[{"slozka":"b","formalizovat":true}]' env
over "rozpracovaná fronta OrbStack nechá běžet" "0" "$(grep -c 'orbctl stop' "$TMP/volani")"

over "málo čekajících doplní frontu" "1" "$(grep -c '^fronta .*zakony.json formalizace 2' "$TMP/volani")"
over "zámek po běhu zmizí" "ne" "$([ -e "$TMP/home/.local/state/pravo-lean/formalizace-server.pid" ] && echo ano || echo ne)"

spust '[{"slozka":"b","formalizovat":true},{"slozka":"c","formalizovat":true},{"slozka":"e","formalizovat":true},{"slozka":"f","formalizovat":true}]' env FORMALIZACE_SOUBEH=3
over "plná fronta se nedoplňuje" "0" "$(grep -c '^fronta' "$TMP/volani")"

spust '[{"slozka":"b","formalizovat":true,"odlozeno":"2026-12-19"},{"slozka":"c","formalizovat":true}]' env
over "odložený předpis se nespouští" "predpis c" "$(grep predpis "$TMP/volani" | paste -sd'|' -)"

rm -f "$TMP/hlaseni"
spust '[{"slozka":"b","formalizovat":true}]' env FRONTA_KOD=1
spust '[{"slozka":"b","formalizovat":true}]' env FRONTA_KOD=1
over "selhání doplnění se hlásí jednou za den" "1" "$(grep -c 'doplnit frontu' "$TMP/hlaseni")"
over "selhání doplnění nezastaví rozběhnuté předpisy" "predpis b" "$(grep predpis "$TMP/volani")"

echo '[{"slozka":"b","formalizovat":true},{"slozka":"c","formalizovat":true},{"slozka":"e","formalizovat":true}]' > "$TMP/pridano"
spust '[{"slozka":"b","formalizovat":true},{"slozka":"c","formalizovat":true}]' env DUVOD_b=hotovo PRIDAT="$TMP/pridano"
over "po dokončení se další zákon spustí hned" "predpis b|predpis c|predpis e" "$(grep predpis "$TMP/volani" | paste -sd'|' -)"
spust '[{"slozka":"b","formalizovat":true},{"slozka":"c","formalizovat":true},{"slozka":"e","formalizovat":true},{"slozka":"f","formalizovat":true}]' env DUVOD_b=ceka_na_opakovani
over "předpis čekající na opakování nezabírá místo" "predpis b|predpis c|predpis e|predpis f" "$(grep predpis "$TMP/volani" | paste -sd'|' -)"

hlasi_stani() { rm -f "$TMP/hlaseni" "$TMP/home/.local/state/pravo-lean/stani-hlaseno"; spust '[{"slozka":"b","formalizovat":true}]' env; grep -c 'tři hodiny' "$TMP/hlaseni" 2>/dev/null; }
mkdir -p "$TMP/b/kusy"; echo '{"prave":"formalizuje se kus 01/3"}' > "$TMP/b/prubeh.json"
touch -t 202601010000 "$TMP/b/kusy/kus01.json"
over "stání bez nového kusu se hlásí" "1" "$(hlasi_stani)"
echo '{"prave":"čeká na obnovení kvóty Claude do 18. 12. 13:20"}' > "$TMP/b/prubeh.json"
over "čekání na kvótu není stání" "" "$(hlasi_stani)"
echo '{"prave":"formalizuje se kus 01/3"}' > "$TMP/b/prubeh.json"; touch "$TMP/b/kusy/kus01.json"
over "čerstvý kus není stání" "" "$(hlasi_stani)"

bash -c 'exec -a formalizace-server sleep 30' & drzi=$!
sleep 0.3; echo "$drzi" > "$TMP/home/.local/state/pravo-lean/formalizace-server.pid"
spust '[{"slozka":"b","formalizovat":true}]' env
over "druhá instance nic nedělá" "bezi_jina_instance" "$(jq -r .duvod "$TMP/vystup")"
kill "$drzi"; wait "$drzi" 2>/dev/null
spust '[{"slozka":"b","formalizovat":true}]' env
over "zámek po mrtvém procesu nepřekáží" "predpis b" "$(grep predpis "$TMP/volani")"

mkdir -p "$TMP/a" "$TMP/b"; touch "$TMP/a/zverejnit.json" "$TMP/b/zverejnit.json"
HOTOVE='[{"slozka":"a","formalizace_do":"2026-12-18"},{"slozka":"b","formalizace_do":"2026-12-19"},{"slozka":"c","formalizace_do":"2026-12-19"}]'
spust "$HOTOVE" env; sleep 1
over "hotový předpis jde na kontrolu výjimek, vždy jeden" "vyjimky a" "$(grep '^vyjimky' "$TMP/volani" | paste -sd'|' -)"
echo '{"vyjimky":1}' > "$TMP/home/.local/state/pravo-lean/formalizace-a.json"
spust "$HOTOVE" env; sleep 1
over "zkontrolovaný se přeskočí a bere se další" "vyjimky b" "$(grep '^vyjimky' "$TMP/volani" | paste -sd'|' -)"
echo '{"vyjimky":1}' > "$TMP/home/.local/state/pravo-lean/formalizace-b.json"
spust "$HOTOVE" env; sleep 1
over "předpis bez zveřejněných nálezů se nekontroluje" "" "$(grep '^vyjimky' "$TMP/volani" | paste -sd'|' -)"

echo '{"vyjimky":"odlozeno"}' > "$TMP/home/.local/state/pravo-lean/formalizace-a.json"
echo "{\"vyjimky_opakovano\":$(date +%s)}" > "$TMP/home/.local/state/pravo-lean/formalizace-b.json"
mkdir -p "$TMP/c"; touch "$TMP/c/zverejnit.json"
spust "$HOTOVE" env; sleep 1
over "odložený a čerstvě zkoušený předpis nezdrží další" "vyjimky c" "$(grep '^vyjimky' "$TMP/volani" | paste -sd'|' -)"

spust '[{"slozka":"b","formalizovat":true}]' env
over "převod dostane dočasnou složku ve vlastním prostoru" "/prostor/tmp" "$(cat "$TMP/pravo-tmp")"
rm -f "$TMP/hlaseni"
spust '[{"slozka":"b","formalizovat":true}]' env PROSTOR_CHYBA="zbývá jen 1 GB"
over "bez místa se nic nespustí" "" "$(grep -vE "^orbctl status" "$TMP/volani")"
over "bez místa přijde hlášení s důvodem" "1" "$(grep -c 'zbývá jen 1 GB' "$TMP/hlaseni")"
over "důvod je i ve výstupu" "bez_prostoru" "$(jq -r .duvod "$TMP/vystup")"

echo "formalizace na serveru: $ok v pořádku, $chyb chyb"
[ "$chyb" -eq 0 ]
