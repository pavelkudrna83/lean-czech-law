#!/bin/bash
# Uvnitř kontejneru: zkopíruje základ do /work (tmpfs), přidá Lean z odevzdávky (/odevzdavka, jen pro čtení),
# postaví jeho moduly a ověří, že věty stojí jen na standardních axiomech. Vypisuje OK nebo CHYBA s důvodem.
set -uo pipefail
MODUL="${1:?jméno modulu, třeba Spravni}"
cp -r /zaklad/. /work/ && cd /work
cil="Pravo/$MODUL"; mkdir -p "$cil"
moduly=(); vety=()
for f in /odevzdavka/Kus*.lean; do
    [ -e "$f" ] || { echo "CHYBA odevzdávka nemá Lean"; exit 1; }
    jmeno="$(basename "$f" .lean)"
    cp "$f" "$cil/$jmeno.lean"
    moduly+=("Pravo.$MODUL.$jmeno")
    ns="$(sed -n 's/^namespace \([A-Za-z0-9_.]*\).*/\1/p' "$f" | head -1)"
    while read -r v; do vety+=("${ns:+$ns.}$v"); done < <(sed -n 's/^theorem \([A-Za-z_][A-Za-z0-9_]*\).*/\1/p' "$f")
done
LAKE=~/.elan/bin/lake
if ! $LAKE build "${moduly[@]}" > build.log 2>&1; then
    echo "CHYBA build"; grep -m 20 'error' build.log; exit 1
fi
{ for m in "${moduly[@]}"; do echo "import $m"; done; echo "import Pravo.Audit"
  [ ${#vety[@]} -gt 0 ] && echo "#jen_standardni_axiomy ${vety[*]}"; } > AuditOdevzdavky.lean
if ! $LAKE env lean AuditOdevzdavky.lean > audit.log 2>&1; then
    echo "CHYBA axiomy"; head -20 audit.log; exit 1
fi
echo "OK ${#moduly[@]} modulů, ${#vety[@]} vět"
