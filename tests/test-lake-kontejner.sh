#!/bin/bash
# Testy server/lake-kontejner.sh bez kontejneru: docker se podstrčí skriptem, který zapíše argumenty
# a vrátí připravený výstup. Ověřuje izolaci běhu, předání jediného modulu a převod výstupu pro bránu formalizace.
#   tests/test-lake-kontejner.sh
set -uo pipefail
cd "$(dirname "$0")/.."
REPO="$(pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
ok=0; chyb=0
over() { if [ "$2" = "$3" ]; then ok=$((ok+1)); else chyb=$((chyb+1)); echo "  ✗ $1: čekáno «$2», je «$3»"; fi; }
obsahuje() { if grep -qF -- "$2" <<< "$3"; then ok=$((ok+1)); else chyb=$((chyb+1)); echo "  ✗ $1: chybí «$2» v «$3»"; fi; }

# Falešný docker: argumenty do args.txt, obsah připojené složky do mount.txt, výstup a kód z proměnných.
cat > "$TMP/docker" <<'EOF'
#!/bin/bash
printf '%s\n' "$@" > "$FAKE_DIR/args.txt"
for a in "$@"; do case "$a" in *:/odevzdavka:ro) ls "${a%%:/odevzdavka:ro}" > "$FAKE_DIR/mount.txt" ;; esac; done
printf '%b' "$FAKE_VYSTUP"; exit "$FAKE_KOD"
EOF
chmod +x "$TMP/docker"
mkdir -p "$TMP/lean/Pravo/SocialniSluzby"
echo 'import Pravo.Spravni.Kroky' > "$TMP/lean/Pravo/SocialniSluzby/Kus07a.lean"
echo 'import Pravo.Spravni.Kroky' > "$TMP/lean/Pravo/SocialniSluzby/Kus08.lean"
spust() { (cd "$TMP/lean" && FAKE_DIR="$TMP" FAKE_VYSTUP="$1" FAKE_KOD="$2" DOCKER="$TMP/docker" LAKE_KONTEJNER_IMAGE=pravo-lean-build:test \
    "$REPO/server/lake-kontejner.sh" build Pravo.SocialniSluzby.Kus07a); }

vystup="$(spust 'OK 1 modulů, 2 vět\n' 0)"; kod=$?
over "úspěšný build vrací 0" "0" "$kod"
args="$(cat "$TMP/args.txt")"
obsahuje "bez sítě" "--network"$'\n'"none" "$args"
obsahuje "jen pro čtení" "--read-only" "$args"
obsahuje "bez práv" "--cap-drop"$'\n'"ALL" "$args"
obsahuje "image" "pravo-lean-build:test" "$args"
over "modul předpisu jako argument" "SocialniSluzby" "$(tail -1 "$TMP/args.txt")"
over "do kontejneru jde jen překládaný kus" "Kus07a.lean" "$(cat "$TMP/mount.txt")"

vystup="$(spust 'CHYBA build\nPravo/SocialniSluzby/Kus07a.lean:3:4: error: unknown identifier\n' 1)"; kod=$?
over "neúspěšný build vrací 1" "1" "$kod"
obsahuje "chyba Leanu projde" "error: unknown identifier" "$vystup"

vystup="$(spust 'CHYBA axiomy\nvěta stojí na sorryAx\n' 1)"; kod=$?
over "neprošlý audit vrací 1" "1" "$kod"
obsahuje "důvod auditu je vidět bráně, která bere jen řádky s error" "error: věta stojí na sorryAx" "$vystup"

(cd "$TMP/lean" && DOCKER="$TMP/docker" LAKE_KONTEJNER_IMAGE=x "$REPO/server/lake-kontejner.sh" env lean X.lean >/dev/null 2>&1); kod=$?
over "jiný příkaz než build odmítne" "2" "$kod"
(cd "$TMP/lean" && DOCKER="$TMP/docker" LAKE_KONTEJNER_IMAGE=x "$REPO/server/lake-kontejner.sh" build Pravo.SocialniSluzby.Kus99 >/dev/null 2>&1); kod=$?
over "chybějící soubor modulu" "2" "$kod"

echo "lake v kontejneru: $ok v pořádku, $chyb chyb"
[ "$chyb" -eq 0 ]
