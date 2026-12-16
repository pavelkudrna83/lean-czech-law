#!/bin/bash
# Zkouška delegování na herním PC: PC hraje dobrovolníka (docs/index-ustanoveni.md, kapitola 6, docs/herni-pc.md).
#
#   server/dobrovolnik-pc.sh priprav <úkol.json>   slepá kopie repa do ~/pravo-lean/dobrovolnik ve WSL a nástroje
#   server/dobrovolnik-pc.sh prace <úkol.json>     převod na PC jeho Claude Code (server/dobrovolnik.sh)
#   server/dobrovolnik-pc.sh stahni <úkol.json>    stáhne šifrovanou odevzdávku a pustí server/prijem.sh
#
# Slepá kopie nemá naše převedené kusy, Lean kusů, obarvení ani výsledky kontrol, aby dobrovolník nemohl opisovat.
# Nástroje se instalují bez sudo do domova ve WSL: .NET SDK (dotnet-install.sh od Microsoftu), age (vydání z GitHubu),
# Claude Code (instalátor claude.ai). Přihlášení do Claude Code dělá Pavel sám (claude, pak /login), agent ho nevidí.
# Před každou akcí se ověří, že se na PC nehraje (herni-pc.sh). PC po práci neuspává. Log ~/Library/Logs/pravo-dobrovolnik-pc.log.
set -uo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
HERNI_PC="${HERNI_PC:-$HOME/.claude/bin/herni-pc.sh}"
read -r -a PC_SSH <<< "${PC_SSH:-ssh -o BatchMode=yes -o ConnectTimeout=10 $("$HERNI_PC" adresa)}"
LOG="${DOBROVOLNIK_PC_LOG:-$HOME/Library/Logs/pravo-dobrovolnik-pc.log}"
AGE_VERZE="v1.4.0"
log() { mkdir -p "$(dirname "$LOG")"; printf '[%s] %s\n' "$(date '+%F %T')" "$*" >> "$LOG"; }
konec() { echo "$2" >&2; log "konec: $2"; exit "$1"; }
wsl_bash() { "${PC_SSH[@]}" "wsl -e bash -lc \"source <(echo $(printf '%s' "$1" | base64 | tr -d '\n') | base64 -d)\""; }
PATH_WSL='export PATH=$HOME/.dotnet:$HOME/.local/bin:$HOME/.elan/bin:$PATH DOTNET_ROOT=$HOME/.dotnet DOTNET_CLI_TELEMETRY_OPTOUT=1'

# Kód bez gitu, dat, výstupů a bez všeho, co prozrazuje náš převod.
tar_slepe() {
    COPYFILE_DISABLE=1 tar -C "$REPO" --exclude .git --exclude data --exclude 'vystup*' --exclude bin --exclude obj \
        --exclude .lake --exclude 'lean/Pravo/Gen' --exclude 'lean/Pravo/*/Kus*.lean' --exclude 'formalizace/*/kusy' \
        --exclude 'formalizace/obarveni' --exclude 'formalizace/*/kontrola.json' --exclude 'formalizace/*/zverejnit.json' \
        --exclude 'formalizace/*/nalezy*' --exclude delegovani --exclude odevzdani -czf - .
}

[ $# -eq 2 ] || konec 64 "Použití: server/dobrovolnik-pc.sh priprav|prace|stahni <úkol.json>"
AKCE="$1"; UKOL="$2"
[ -f "$UKOL" ] || konec 64 "Úkol $UKOL neexistuje."
ID="$(jq -r .id "$UKOL")"
# Každý úkol má na PC vlastní kopii, takže víc úkolů může běžet souběžně.
CIL='$HOME/pravo-lean/dobrovolnik-'"$ID"
ZAKLAD='$HOME/pravo-lean/dobrovolnik'
log "start $AKCE $ID"
"$HERNI_PC" vzbud >/dev/null || konec 3 "Herní PC se nepodařilo vzbudit."
"$HERNI_PC" stav >/dev/null; rc=$?
[ "$rc" = 0 ] || konec 2 "Herní PC je obsazené nebo nedostupné (herni-pc.sh stav, exit $rc), nic nespouštím."

case "$AKCE" in
priprav)
    echo "== slepá kopie repa do $CIL"
    tar_slepe | wsl_bash "set -e
        rm -rf $CIL.novy && mkdir -p $CIL.novy && tar -xzf - -C $CIL.novy
        [ -d $CIL/lean/.lake ] && mv $CIL/lean/.lake $CIL.novy/lean/ || true
        [ -d $CIL.novy/lean/.lake ] || { [ -d $ZAKLAD/lean/.lake ] && cp -r $ZAKLAD/lean/.lake $CIL.novy/lean/; } || true
        [ -d $CIL/odevzdani ] && mv $CIL/odevzdani $CIL.novy/ || true
        rm -rf $CIL && mv $CIL.novy $CIL
        echo \"přeneseno: \$(find $CIL -type f | wc -l) souborů, převedených kusů: \$(find $CIL -name 'kus*.flowbiz' | wc -l)\"" \
        || konec 1 "Přenos kopie selhal."
    jq -c . "$UKOL" | wsl_bash "mkdir -p $CIL/ukoly && cat > $CIL/ukoly/$ID.json" || konec 1 "Přenos úkolu selhal."
    echo "== nástroje ve WSL"
    wsl_bash "set -e; $PATH_WSL
        if ! command -v dotnet >/dev/null; then
            curl -fsSL https://dot.net/v1/dotnet-install.sh -o /tmp/dotnet-install.sh
            bash /tmp/dotnet-install.sh --channel 10.0 --install-dir \$HOME/.dotnet >/dev/null && rm /tmp/dotnet-install.sh
        fi
        if ! age --version 2>/dev/null | grep -q ^v1.[4-9]; then
            mkdir -p \$HOME/.local/bin && cd /tmp
            curl -fsSL https://github.com/FiloSottile/age/releases/download/$AGE_VERZE/age-$AGE_VERZE-linux-amd64.tar.gz | tar -xzf -
            mv age/age age/age-keygen \$HOME/.local/bin/ && rm -rf age
        fi
        command -v claude >/dev/null || curl -fsSL https://claude.ai/install.sh | bash >/dev/null
        command -v jq >/dev/null || { curl -fsSL https://github.com/jqlang/jq/releases/download/jq-1.7.1/jq-linux-amd64 -o \$HOME/.local/bin/jq && chmod +x \$HOME/.local/bin/jq; }
        echo \"dotnet \$(dotnet --version), \$(age --version), claude \$(claude --version 2>/dev/null), lake \$(lake --version 2>/dev/null | head -1)\"
        cd $CIL/lean && lake build Pravo.Spravni.Kroky 2>&1 | tail -1" || konec 1 "Příprava nástrojů selhala."
    log "připraveno $ID"
    echo "Připraveno. Přihlášení do Claude Code na PC udělá Pavel: ssh -t pavel@10.0.1.14 "wsl -e bash -lc ~/.local/bin/claude" (pak /login)."
    ;;
prace)
    [ -f "$REPO/prijem/prijemce.age.txt" ] || konec 2 "Chybí veřejný klíč příjmu prijem/prijemce.age.txt (vytvoří Pavel, docs/herni-pc.md)."
    wsl_bash "mkdir -p $CIL/prijem && cat > $CIL/prijem/prijemce.age.txt" < "$REPO/prijem/prijemce.age.txt" || konec 1 "Přenos klíče selhal."
    # Windows uspí PC i během práce (System Idle). Po dobu práce běží na PC server/pc-vzhuru.ps1, který
    # drží požadavek proti spánku jako přehrávač videa. Skončí s SSH spojením nebo nejpozději po třech hodinách.
    scp -o BatchMode=yes -q "$REPO/server/pc-vzhuru.ps1" "${PC_SSH[${#PC_SSH[@]}-1]}:C:/Users/pavel/pc-vzhuru.ps1" || konec 1 "Přenos pc-vzhuru.ps1 selhal."
    "${PC_SSH[@]}" "powershell -NoProfile -ExecutionPolicy Bypass -File C:\\Users\\pavel\\pc-vzhuru.ps1 -Minut 180" >/dev/null 2>&1 &
    VZHURU=$!
    trap 'kill $VZHURU 2>/dev/null' EXIT
    log "PC drženo vzhůru (pid $VZHURU)"
    wsl_bash "$PATH_WSL; cd $CIL && server/dobrovolnik.sh ukoly/$ID.json prijem/prijemce.age.txt" || konec 1 "Práce na PC selhala."
    log "práce hotová $ID"
    ;;
stahni)
    mkdir -p "$REPO/delegovani/odevzdani"
    cil="$REPO/delegovani/odevzdani/$ID.age"
    wsl_bash "cat $CIL/odevzdani/$ID.age" > "$cil" && [ -s "$cil" ] || konec 1 "Odevzdávka $ID na PC není."
    log "staženo $ID ($(wc -c < "$cil") B)"
    "$REPO/server/prijem.sh" "$cil" "$UKOL"
    ;;
*) konec 64 "Neznámá akce $AKCE." ;;
esac
