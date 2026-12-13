#!/usr/bin/env bash
# Test generátoru HTML přehledu: soubor vznikne, obsahuje všechna id a nenačítá nic externího.
set -u
cd "$(dirname "$0")/.."
fx=tests/fixtures/nalezy-prehled.json
out=$(mktemp -t prehled.XXXXXX).html
trap 'rm -f "$out"' EXIT
fail=0
ok()  { echo "OK    $1"; }
bad() { echo "CHYBA $1"; fail=1; }

dotnet run src/prehled.cs -- "$fx" "$out" || { echo "CHYBA generátor selhal"; exit 1; }
[ -s "$out" ] && ok "soubor vznikl" || bad "soubor nevznikl"

chybi=0
for id in $(jq -r '.nalezy[].id' "$fx"); do
  grep -q "\"$id\"" "$out" || { bad "chybí id $id"; chybi=1; }
done
[ $chybi = 0 ] && ok "všech $(jq '.nalezy|length' "$fx") id je ve stránce"

# vložená data musí jít znovu přečíst jako JSON
sed -n 's/^<script id="data" type="application\/json">\(.*\)<\/script>$/\1/p' "$out" | jq -e '.nalezy|length>0' >/dev/null && ok "vložený JSON je platný" || bad "vložený JSON je neplatný"

grep -Eiq '<script[^>]+src=' "$out" && bad "externí script" || ok "žádný externí script"
grep -Eiq '<link[^>]+href=' "$out" && bad "externí link" || ok "žádný <link>"
grep -Eiq '@import|url\(\s*["'"'"']?https?:|src="https?:|<img[^>]+src="(https?:)?//' "$out" && bad "externí styl/obrázek" || ok "žádný externí styl ani obrázek"
grep -q 'TESTOVACI_FIXTURA' "$out" && bad "fixturní klíč uniká do stránky" || ok "bez fixturního klíče"
grep -q 'experiment, ne právní stanovisko' "$out" && ok "patička s upozorněním" || bad "chybí upozornění"
grep -q 'Co jsme vyřadili a proč' "$out" && ok "sekce vyřazených" || bad "chybí sekce vyřazených"
pribehy=$(sed -n '/id="pribehy"/,/<\/section>/p' "$out")
echo "$pribehy" | grep -q 'class="pribeh"' && ok "příběhy jsou vykreslené" || bad "chybí příběhy"
echo "$pribehy" | grep -q 'nesrozumitelném' && bad "dlouhý název v příbězích" || ok "příběhy bez dlouhých názvů"
exit $fail
