#!/bin/bash
# Celý převod malého předpisu s podvrženým ClaudePoolem a lake: velký kus se půlí před dotazem, menší na timeout,
# přerušený dotaz se pošle znovu a další běh převádí jen to, co chybí.
#   tests/test-formalizace-deleni.sh
set -uo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d)"; pool=""; trap '[ -n "$pool" ] && kill "$pool"; rm -rf "$T"' EXIT
ok=0; chyb=0
over() { if [ "$2" = "$3" ]; then ok=$((ok+1)); else chyb=$((chyb+1)); echo "  ✗ $1: čekáno «$2», je «$3»"; fi; }
DOTNET="${DOTNET:-$HOME/.dotnet/dotnet}"; [ -x "$DOTNET" ] || DOTNET=dotnet

# Kus 01 má § 1 až 4 a přes 2 000 znaků, jeho půlky se vejdou. § 1 a 2 se utnou na čas, § 3 a 4 jednou přeruší.
mkdir -p "$T/formalizace/a" "$T/lean/Pravo"; cp -R "$REPO/lean/Pravo/Spravni" "$REPO"/lean/Pravo/{Cas,Pravidlo}.lean "$T/lean/Pravo/"
echo '[{"slozka":"a","nazev":"A","modul":"Zkouska","predpis":"1/2026 Sb.","vrstva":"Zákony"}]' > "$T/formalizace/predpisy.json"
for i in 1 2 3 4; do printf 'par_%s\t§ %s %s\n' "$i" "$i" "$(printf 'x%.0s' {1..800})"; done > "$T/formalizace/a/text.tsv"
cat > "$T/pool.js" <<'JS'
const fs = require('fs'), log = process.argv[2], videno = {};
require('http').createServer((q, s) => {
  let t = ''; q.on('data', d => t += d).on('end', () => {
    if (q.url !== '/query') return s.end('{}');
    const { name, prompt } = JSON.parse(t);
    if (name.endsWith('-revize')) { fs.appendFileSync(log, name.split('-').at(-2) + 'r\n'); return s.end(JSON.stringify({ result: '[]' })); }
    const cislo = name.split('-').pop(), n = videno[cislo] = (videno[cislo] || 0) + 1;
    fs.appendFileSync(log, cislo + '\n');
    if (cislo === '01a') { s.statusCode = 504; return s.end('{"error":"timeout"}'); }
    if (cislo === '01b' && n === 1) { s.statusCode = 500; return s.end('{"error":"Process stdout closed"}'); }
    if (cislo === '01ab' && !fs.existsSync(log + '.druhy')) { s.statusCode = 500; return s.end('{"error":"jina chyba"}'); }
    const par = [...prompt.split('TEXT KUSU')[1].split('FLOWBIZSPEC')[0].matchAll(/^\s*par_(\d)\t/gm)].map(m => m[1]);
    const flowbiz = par.map(p => `FLOW P${p} ustanoveni..par${p}\n  FINISH`).join('\n');
    s.end(JSON.stringify({ result: JSON.stringify({ flowbiz, lean: 'namespace Kroky\nend Kroky\n', nalezy: [], odkazy_eu: [] }) }));
  });
}).listen(0, '127.0.0.1', function () { fs.writeFileSync(log + '.port', String(this.address().port)); });
JS
node "$T/pool.js" "$T/dotazy" & pool=$!
for _ in {1..50}; do [ -s "$T/dotazy.port" ] && break; sleep 0.1; done
prevod() { (cd "$T" && PRAVO_BRZDA=0 LAKE=/usr/bin/true CLAUDEPOOL="http://127.0.0.1:$(cat "$T/dotazy.port")" \
    "$DOTNET" run "$REPO/src/pravo.cs" -- formalizuj formalizace/a/text.tsv formalizace/a > "$T/vystup" 2>&1) || tail -5 "$T/vystup"; }
hotove() { ls "$T/formalizace/a/kusy" | sed -n 's/^kus\(.*\)\.json$/\1/p' | xargs; }

prevod
over "velký kus se vcelku neposílá, utnutý se půlí, přerušený zopakuje, přijaté reviduje" "01a 01aa 01aar 01ab 01b 01b 01br" "$(xargs < "$T/dotazy")"
over "přijaté části" "01aa 01b" "$(hotove)"
over "kus s nepřijatou částí není hotový" "0 01" "$(jq -r '"\(.prijato) \(.neprijato|join(","))"' "$T/formalizace/a/prubeh.json")"

touch "$T/dotazy.druhy"; : > "$T/dotazy"; prevod
over "další běh převádí jen chybějící část" "01ab 01abr" "$(xargs < "$T/dotazy")"
over "kus ze všech částí je hotový" "1 " "$(jq -r '"\(.prijato) \(.neprijato|join(","))"' "$T/formalizace/a/prubeh.json")"

: > "$T/dotazy"; prevod
over "hotový předpis se Clauda neptá" "" "$(xargs < "$T/dotazy")"

echo "dělení kusů: $ok v pořádku, $chyb chyb"
[ "$chyb" -eq 0 ]
