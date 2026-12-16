#!/bin/bash
# Nasadí kód a Lean 4 na herní PC (Windows, Ubuntu ve WSL2) a změří plný build proti laptopu.
#
#   server/nasad-pc.sh --jen-kod                   vzbudí PC a přenese kód do ~/pravo-lean/kod ve WSL
#   server/nasad-pc.sh                             navíc ověří prostředí a nainstaluje elan s toolchainem
#   server/nasad-pc.sh --build                     navíc plný lake build na PC i na laptopu a porovná časy
#
# Na PC hrají děti. Před přenosem skript živě ověří (herni-pc.sh stav), že se nehraje, a jinak skončí.
# Buzení a kontrolu „hraje se?“ dělá ~/.claude/bin/herni-pc.sh, detail ~/.claude/HERNI-PC.md a docs/herni-pc.md.
# PC po práci neuspává, o tom rozhoduje Pavel (herni-pc.sh uspi). Log: ~/Library/Logs/pravo-nasad-pc.log.
set -uo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
HERNI_PC="${HERNI_PC:-$HOME/.claude/bin/herni-pc.sh}"
read -r -a PC_SSH <<< "${PC_SSH:-ssh -o BatchMode=yes -o ConnectTimeout=10 pavel@10.0.1.14}"
LAKE_LAPTOP="${LAKE_LAPTOP:-$(command -v lake || echo "$HOME/.elan/bin/lake")}"
LOG="${NASAD_PC_LOG:-$HOME/Library/Logs/pravo-nasad-pc.log}"
CIL='$HOME/pravo-lean'   # ve WSL, rozvine se až tam

log() { mkdir -p "$(dirname "$LOG")"; printf '[%s] %s\n' "$(date '+%F %T')" "$*" >> "$LOG"; }
konec() { echo "$2" >&2; log "konec: $2"; exit "$1"; }

# Bash skript ve WSL. Skript jde base64 (přes cmd.exe a wsl.exe se uvozovky nedají spolehlivě předat)
# a spouští se přes source, aby jeho stdin zůstal stdinem ssh (přenos kódu tarem).
wsl_bash() { "${PC_SSH[@]}" "wsl -e bash -lc \"source <(echo $(printf '%s' "$1" | base64 | tr -d '\n') | base64 -d)\""; }

# Tar kódu bez gitu, výstupů, build cache a rozpracovaných kusů (KusNN.lean bez kusNN.json, jako nasad.sh).
tar_kodu() {
    local vynech=(--exclude .git --exclude 'data' --exclude 'vystup*' --exclude bin --exclude obj --exclude .lake --exclude 'lean/Pravo/Gen')
    local slozka modul f c
    while IFS=$'\t' read -r slozka modul; do
        for f in "$REPO/lean/Pravo/$modul"/Kus*.lean; do
            [ -e "$f" ] || continue
            c="$(basename "$f" .lean)"; c="${c#Kus}"
            [ -f "$REPO/formalizace/$slozka/kusy/kus$c.json" ] || vynech+=(--exclude "lean/Pravo/$modul/Kus$c.lean")
        done
    done < <(jq -r '.[] | select(.modul != null) | [.slozka, .modul] | @tsv' "$REPO/formalizace/predpisy.json")
    COPYFILE_DISABLE=1 tar -C "$REPO" "${vynech[@]}" -czf - .
}

REZIM=prostredi
for a in "$@"; do
    case "$a" in
        --volny-potvrzen) ;;   # starý přepínač, volno ověřuje herni-pc.sh stav
        --jen-kod) REZIM=kod ;;
        --build) REZIM=build ;;
        *) konec 64 "Neznámý přepínač $a" ;;
    esac
done

log "start ($REZIM)"
"$HERNI_PC" vzbud || konec 3 "Herní PC se nepodařilo vzbudit."
"$HERNI_PC" stav > /dev/null; rc=$?
[ "$rc" = 0 ] || konec 2 "Herní PC je obsazené nebo nedostupné (herni-pc.sh stav, exit $rc), nic nespouštím."

echo "== kód do WSL ($CIL/kod)"
tar_kodu | wsl_bash "set -e
    mkdir -p $CIL && rm -rf $CIL/kod.novy && mkdir $CIL/kod.novy
    tar -xzf - -C $CIL/kod.novy
    # build cache z minula zůstává, další build je pak přírůstkový
    if [ -d $CIL/kod/lean/.lake ]; then mv $CIL/kod/lean/.lake $CIL/kod.novy/lean/; fi
    rm -rf $CIL/kod && mv $CIL/kod.novy $CIL/kod
    echo \"přeneseno: \$(find $CIL/kod -type f | wc -l) souborů\"" || konec 1 "Přenos kódu selhal."
log "kód přenesen"
[ "$REZIM" = kod ] && { echo "hotovo (jen kód)"; exit 0; }

echo "== prostředí ve WSL"
wsl_bash "set -e
    volno=\$(df -BG --output=avail $CIL | tail -1 | tr -dc 0-9)
    echo \"volno ve WSL: \${volno} GB\"; [ \"\$volno\" -ge 10 ] || { echo 'málo místa ve WSL'; exit 1; }
    if [ ! -x ~/.elan/bin/elan ]; then
        curl -fsSL https://raw.githubusercontent.com/leanprover/elan/master/elan-init.sh -o /tmp/elan-init.sh
        sh /tmp/elan-init.sh -y --no-modify-path --default-toolchain none && rm -f /tmp/elan-init.sh
    fi
    cd $CIL/kod/lean && ~/.elan/bin/elan toolchain install \"\$(cat lean-toolchain)\" 2>&1 | tail -1
    echo \"lean: \$(~/.elan/bin/lean --version)\"" || konec 1 "Příprava prostředí ve WSL selhala."
log "prostředí ok"
[ "$REZIM" = prostredi ] && { echo "hotovo (kód a prostředí)"; exit 0; }

echo "== plný lake build na PC (od nuly)"
vystup="$(wsl_bash "cd $CIL/kod/lean && rm -rf .lake/build
    zacatek=\$(date +%s)
    ~/.elan/bin/lake build 2>&1 | tail -3 >&2; rc=\${PIPESTATUS[0]}
    echo BUILD_S=\$(( \$(date +%s) - zacatek )); exit \$rc")" || konec 1 "Build na PC selhal."
pc_s="$(sed -n 's/^BUILD_S=//p' <<< "$vystup" | tail -1)"

echo "== plný lake build na laptopu (stejný kód, od nuly)"
kopie="$(mktemp -d)"; trap 'rm -rf "$kopie"' EXIT
tar_kodu | tar -xzf - -C "$kopie"
zacatek=$SECONDS
( cd "$kopie/lean" && "$LAKE_LAPTOP" build 2>&1 | tail -3 ) || konec 1 "Build na laptopu selhal."
laptop_s=$(( SECONDS - zacatek ))

zprava="Plný lake build: PC: ${pc_s} s, laptop: ${laptop_s} s"
echo "$zprava"; log "$zprava"
