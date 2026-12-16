#!/bin/bash
# Práce dobrovolníka na jednom úkolu (docs/index-ustanoveni.md, kapitola 6). Běží v jeho kopii repa.
#
#   server/dobrovolnik.sh <úkol.json> <příjemce.age.txt>
#
# Převede kusy z úkolu jeho Claude Code (PRAVO_LLM=claude, bez ClaudePoolu), sám si je zkontroluje stejnou
# kontrolou jako příjem, zabalí popisy, Lean a deník a zašifruje je veřejným klíčem příjmu do
# odevzdani/<id>.age. Rozpracované odevzdávky tak nikdo jiný nepřečte.
set -uo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
[ $# -eq 2 ] || { echo "Použití: server/dobrovolnik.sh <úkol.json> <příjemce.age.txt>" >&2; exit 64; }
UKOL="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"; PRIJEMCE="$2"
export LAKE="${LAKE:-$(command -v lake || echo "$HOME/.elan/bin/lake")}"
for n in dotnet jq age "${CLAUDE:-claude}" "$LAKE"; do
    command -v "$n" >/dev/null || { echo "Chybí $n." >&2; exit 2; }
done
ID="$(jq -r .id "$UKOL")"; SLOZKA="$(jq -r .slozka "$UKOL")"; MODEL="$(jq -r '.model // "opus"' "$UKOL")"
KUSY="$(jq -r '.kusy | keys | join(",")' "$UKOL")"
MODUL="$(jq -r --arg s "$SLOZKA" '.[] | select(.slozka == $s) | .modul' "$REPO/formalizace/predpisy.json")"
cd "$REPO"
OD="$(date -Iseconds)"
echo "== úkol $ID: převod kusů $KUSY modelem $MODEL"
PRAVO_LLM=claude FORMALIZACE_MODEL="$MODEL" dotnet run src/pravo.cs -- formalizuj "formalizace/$SLOZKA/text.tsv" "formalizace/$SLOZKA" --kusy "$KUSY"

VYSTUP="$(mktemp -d)"; trap 'rm -rf "$VYSTUP"' EXIT
mkdir -p "$VYSTUP/kusy" "$VYSTUP/lean"
for c in ${KUSY//,/ }; do
    for k in "$c" "${c}a" "${c}b"; do
        [ -f "formalizace/$SLOZKA/kusy/kus$k.flowbiz" ] || continue
        cp "formalizace/$SLOZKA/kusy/kus$k.flowbiz" "$VYSTUP/kusy/"
        [ -f "formalizace/$SLOZKA/kusy/kus$k.json" ] && cp "formalizace/$SLOZKA/kusy/kus$k.json" "$VYSTUP/kusy/"
        [ -f "lean/Pravo/$MODUL/Kus$k.lean" ] && cp "lean/Pravo/$MODUL/Kus$k.lean" "$VYSTUP/lean/"
    done
done
nastroje="$(cat src/*.cs | shasum -a 256 | cut -c1-12)"
jq -n --arg model "$MODEL" --arg nastroje "$nastroje" --arg od "$OD" --arg do "$(date -Iseconds)" \
    --arg claude "$("${CLAUDE:-claude}" --version 2>/dev/null)" '{model: $model, claude: $claude, nastroje: $nastroje, od: $od, do: $do}' > "$VYSTUP/denik.json"

echo "== vlastní kontrola (stejná jako u příjmu)"
dotnet run src/pravo.cs -- kontrola-odevzdavky "$UKOL" "formalizace/$SLOZKA/text.tsv" "$VYSTUP" \
    || echo "Kontrola hlásí chyby. Odevzdávka se přesto zabalí, příjem ji posoudí stejně."

mkdir -p odevzdani
tar -C "$VYSTUP" -cf - kusy lean denik.json | age -R "$PRIJEMCE" -o "odevzdani/$ID.age"
echo "Odevzdávka zašifrována: odevzdani/$ID.age ($(wc -c < "odevzdani/$ID.age") B)"
