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
cat > "$TMP/formalizace.sh" <<EOF
#!/bin/bash
echo "predpis \${PREDPIS:-sam}" >> "$TMP/volani"
echo "{\"notify\":false,\"text\":\"\",\"duvod\":\"\${DUVOD:-spusteno}\"}"
EOF
chmod +x "$TMP/home/.orbstack/bin/"* "$TMP/formalizace.sh"

spust() {
    echo "$1" > "$TMP/predpisy.json"; : > "$TMP/volani"
    HOME="$TMP/home" FORMALIZACE_SKRIPT="$TMP/formalizace.sh" PREDPISY_SOUBOR="$TMP/predpisy.json" "${@:2}" \
        server/formalizace-server.sh > "$TMP/vystup"
}

spust '[{"slozka":"a","formalizovat":true,"formalizace_do":"2026-12-18"},{"slozka":"b","formalizovat":true},{"slozka":"c","formalizovat":true},{"slozka":"d"}]' env
over "čekající předpisy běží souběžně, hotové a nevybrané ne" "predpis b|predpis c" "$(grep predpis "$TMP/volani" | paste -sd'|' -)"
over "výsledek za každý spuštěný předpis" "2" "$(wc -l < "$TMP/vystup" | tr -d ' ')"

spust '[{"slozka":"b","formalizovat":true},{"slozka":"c","formalizovat":true},{"slozka":"e","formalizovat":true}]' env FORMALIZACE_SOUBEH=2
over "souběh je omezený" "predpis b|predpis c" "$(grep predpis "$TMP/volani" | paste -sd'|' -)"

spust '[{"slozka":"a","formalizovat":true,"formalizace_do":"2026-12-18"}]' env DUVOD=hotovo_uz_hlaseno
over "hotová fronta: formalizace.sh si sám vybere poslední dokončený" "predpis sam" "$(grep predpis "$TMP/volani" | paste -sd'|' -)"
over "hotová fronta vypne OrbStack" "1" "$(grep -c 'orbctl stop' "$TMP/volani")"

spust '[{"slozka":"b","formalizovat":true}]' env
over "rozpracovaná fronta OrbStack nechá běžet" "0" "$(grep -c 'orbctl stop' "$TMP/volani")"

echo "formalizace na serveru: $ok v pořádku, $chyb chyb"
[ "$chyb" -eq 0 ]
