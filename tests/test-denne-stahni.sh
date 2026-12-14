#!/bin/bash
# Funkce stahni z server/denne.sh pod systémovým bash 3.2 (jako na serveru) se set -u:
# první stažení (cíl ještě neexistuje) i podmíněné stažení (cíl existuje, curl dostane -z).
set -u
REPO="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
chyb=0

mkdir -p "$T/bin"
cat > "$T/bin/curl" <<'EOF'
#!/bin/bash
echo "$@" >> "$CURL_LOG"
while [ $# -gt 0 ]; do [ "$1" = "-o" ] && { printf 'data' > "$2"; }; shift; done
EOF
chmod +x "$T/bin/curl"

sed -n '/^stahni() {/,/^}/p' "$REPO/server/denne.sh" > "$T/stahni.sh"
[ -s "$T/stahni.sh" ] || { echo "CHYBA: funkce stahni v denne.sh nenalezena"; exit 1; }

spust() {
    CURL_LOG="$T/curl.log" PATH="$T/bin:$PATH" /bin/bash -c "set -euo pipefail; source '$T/stahni.sh'; stahni 'https://example.test/a.txt' '$T/a.txt'"
}

: > "$T/curl.log"
if spust > "$T/out1" 2>&1 && grep -q "staženo a.txt" "$T/out1"; then echo "OK   první stažení bez místní kopie"
else echo "CHYBA první stažení bez místní kopie: $(cat "$T/out1")"; chyb=$((chyb+1)); fi
grep -q -- "-z" "$T/curl.log" && { echo "CHYBA první stažení posílá -z"; chyb=$((chyb+1)); }

: > "$T/curl.log"
if spust > "$T/out2" 2>&1 && grep -q -- "-z $T/a.txt" "$T/curl.log"; then echo "OK   podmíněné stažení s -z"
else echo "CHYBA podmíněné stažení: $(cat "$T/out2") / $(cat "$T/curl.log")"; chyb=$((chyb+1)); fi

grep -q -- "--ipv4" "$T/curl.log" && echo "OK   stahování přes IPv4" || { echo "CHYBA curl nedostal --ipv4 (TLS přes IPv6 na opendata.eselpoint.gov.cz ze serveru visí)"; chyb=$((chyb+1)); }

[ $chyb -eq 0 ] && echo "Vše OK" || { echo "Chyb: $chyb"; exit 1; }
