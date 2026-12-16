#!/bin/bash
# Testy nasazení na herní PC (server/nasad-pc.sh) bez PC: herni-pc.sh, ssh a laptopový lake jsou podvržené,
# repozitář je malá kopie v dočasném adresáři.
#   tests/test-nasad-pc.sh
set -uo pipefail
cd "$(dirname "$0")/.."
SKRIPT="$PWD/server/nasad-pc.sh"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
ok=0; chyb=0
over() { if [ "$2" = "$3" ]; then ok=$((ok+1)); else chyb=$((chyb+1)); echo "  ✗ $1: čekáno «$2», je «$3»"; fi; }
obsahuje() { case "$3" in *"$2"*) ok=$((ok+1));; *) chyb=$((chyb+1)); echo "  ✗ $1: «$3» neobsahuje «$2»";; esac; }
neobsahuje() { case "$3" in *"$2"*) chyb=$((chyb+1)); echo "  ✗ $1: «$3» obsahuje «$2»";; *) ok=$((ok+1));; esac; }

# Malý repozitář: dva předpisy, u DavkaPomoci je Kus02 rozpracovaný (bez kus02.json).
R="$TMP/repo"; mkdir -p "$R/server" "$R/lean/Pravo/Spravni" "$R/lean/Pravo/DavkaPomoci" "$R/lean/.lake/build" \
    "$R/formalizace/500-2004/kusy" "$R/formalizace/151-2025/kusy" "$R/vystup" "$R/.git" "$R/src"
echo '[{"slozka":"500-2004","modul":"Spravni"},{"slozka":"151-2025","modul":"DavkaPomoci"}]' > "$R/formalizace/predpisy.json"
echo 'leanprover/lean4:v4.37.0' > "$R/lean/lean-toolchain"; echo 'name = "pravo"' > "$R/lean/lakefile.toml"
touch "$R/lean/Pravo/Spravni/Kus01.lean" "$R/formalizace/500-2004/kusy/kus01.json" \
      "$R/lean/Pravo/DavkaPomoci/Kus01.lean" "$R/formalizace/151-2025/kusy/kus01.json" \
      "$R/lean/Pravo/DavkaPomoci/Kus02.lean" "$R/lean/.lake/build/x.olean" "$R/vystup/velky.json" "$R/.git/HEAD" "$R/src/pravo.cs"
cp "$SKRIPT" "$R/server/nasad-pc.sh"

# Podvržený herni-pc.sh: volání do $TMP/herni, exit kód stavu z FAKE_STAV_RC.
cat > "$TMP/herni-pc.sh" <<'EOF'
#!/bin/bash
echo "$*" >> "$FAKE/herni"
[ "$1" = stav ] && exit "${FAKE_STAV_RC:-0}"
exit 0
EOF
# Podvržené ssh: každé volání uloží dekódovaný skript (base64 mezi „echo“ a „|“) a stdin.
cat > "$TMP/ssh" <<'EOF'
#!/bin/bash
n=$(( $(cat "$FAKE/n" 2>/dev/null || echo 0) + 1 )); echo $n > "$FAKE/n"
args="$*"; enc="$(sed -n 's/.*echo \([A-Za-z0-9+\/=]*\) | base64 -d.*/\1/p' <<< "$args")"
printf '%s' "$enc" | base64 -D > "$FAKE/skript$n" 2>/dev/null
cat > "$FAKE/stdin$n"
grep -q 'lake build' "$FAKE/skript$n" && echo "BUILD_S=42"
exit 0
EOF
cat > "$TMP/lake" <<'EOF'
#!/bin/bash
echo "laptop $*" >> "$FAKE/lake"
EOF
chmod +x "$TMP/herni-pc.sh" "$TMP/ssh" "$TMP/lake"

spust() { rm -rf "$TMP/f"; mkdir -p "$TMP/f"
    FAKE="$TMP/f" HERNI_PC="$TMP/herni-pc.sh" PC_SSH="$TMP/ssh" LAKE_LAPTOP="$TMP/lake" NASAD_PC_LOG="$TMP/f/log" \
        "$R/server/nasad-pc.sh" "$@" > "$TMP/f/out" 2>&1; echo $?; }

over "starý přepínač --volny-potvrzen se snese" 0 "$(spust --jen-kod --volny-potvrzen)"

over "obsazené PC zastaví" 2 "$(FAKE_STAV_RC=2 spust --jen-kod)"
over "obsazené PC: žádné ssh" "" "$(cat "$TMP/f/n" 2>/dev/null)"
obsahuje "obsazené PC: nejdřív vzbudit" "vzbud" "$(cat "$TMP/f/herni")"

over "--jen-kod projde" 0 "$(spust --jen-kod)"
over "--jen-kod: jedno ssh" 1 "$(cat "$TMP/f/n")"
obsah="$(tar -tzf "$TMP/f/stdin1" | sort | tr '\n' ' ')"
obsahuje "přenese lakefile" "lean/lakefile.toml" "$obsah"
obsahuje "přenese hotový kus" "lean/Pravo/DavkaPomoci/Kus01.lean" "$obsah"
neobsahuje "vynechá rozpracovaný kus" "DavkaPomoci/Kus02.lean" "$obsah"
neobsahuje "vynechá .git" ".git/" "$obsah"
neobsahuje "vynechá výstupy" "vystup/" "$obsah"
neobsahuje "vynechá build cache" ".lake/" "$obsah"
neobsahuje "bez macOS metadat" "._" "$obsah"
obsahuje "rozbalí do WSL a zachová build cache" ".lake" "$(cat "$TMP/f/skript1")"

over "--build projde" 0 "$(spust --build)"
vse="$(cat "$TMP/f"/skript*)"
obsahuje "--build: elan" "elan" "$vse"
obsahuje "--build: toolchain z lean-toolchain" "lean-toolchain" "$vse"
obsahuje "--build: plný build" "lake build" "$vse"
obsahuje "--build: měří i laptop" "laptop build" "$(cat "$TMP/f/lake")"
obsahuje "--build: hlásí čas PC" "PC: 42 s" "$(cat "$TMP/f/out")"
obsahuje "--build: zapíše log" "PC: 42 s" "$(cat "$TMP/f/log")"

echo "nasad-pc: $ok ok, $chyb chyb"
[ "$chyb" -eq 0 ]
