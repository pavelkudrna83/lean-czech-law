#!/usr/bin/env bash
# Test generátoru souhrnu: JSON pro web vznikne, počty sedí s HTML souhrnem a HTML bez třetího argumentu zůstane stejné.
# Fixture pokrývá všechny větve (stavy řešení, rozbor, doklady, Sněmovna, záměrné nálezy, neznámý typ) a výsledné HTML
# se porovnává s uloženým snímkem. Po záměrné změně HTML: UPDATE_GOLDEN=1 bash tests/test-souhrn.sh
set -u
cd "$(dirname "$0")/.."
fx=tests/fixtures/nalezy-prehled.json
tmp=$(mktemp -d -t souhrn.XXXXXX)
trap 'rm -rf "$tmp"' EXIT
fail=0
export PRAVO_FORMALIZACE=tests/fixtures/formalizace
ok()  { echo "OK    $1"; }
bad() { echo "CHYBA $1"; fail=1; }

dotnet run src/souhrn.cs -- "$fx" "$tmp/a.html" >/dev/null || { echo "CHYBA generátor bez JSON selhal"; exit 1; }
dotnet run src/souhrn.cs -- "$fx" "$tmp/b.html" "$tmp/s.json" >/dev/null || { echo "CHYBA generátor s JSON selhal"; exit 1; }
[ -s "$tmp/s.json" ] && ok "JSON vznikl" || bad "JSON nevznikl"
jq -e . "$tmp/s.json" >/dev/null && ok "JSON je platný" || bad "JSON je neplatný"
cmp -s "$tmp/a.html" "$tmp/b.html" && ok "HTML se třetím argumentem je stejné" || bad "HTML se liší"

problemu=$(jq '.problemu' "$tmp/s.json")
v=$(grep -o 'Počet problémů, které ve Sbírce trvají: <b>[0-9  ]*' "$tmp/b.html" | grep -o '[0-9][0-9  ]*' | tr -d ' ' | tr -d ' ')
[ "$problemu" = "$v" ] && ok "počet trvajících problémů sedí s HTML ($problemu)" || bad "problémů JSON=$problemu HTML=$v"
# Hlavní číslo jsou jen trvající problémy, opravené se počítají zvlášť.
soucet=$(jq '.reseni.nikdo + .reseni.trva + .reseni.tisk' "$tmp/s.json")
[ "$soucet" = "$problemu" ] && ok "problémů = nikdo + trva + tisk" || bad "nikdo+trva+tisk $soucet != $problemu"
vse=$(jq '.problemuVcetneOpravenych' "$tmp/s.json")
[ "$(jq '[.reseni[]]|add' "$tmp/s.json")" = "$vse" ] && ok "součet všech stavů = problémů včetně opravených ($vse)" || bad "součet stavů nesedí s problemuVcetneOpravenych"
[ "$(jq '.reseni.opraveno' "$tmp/s.json")" -gt 0 ] && ok "fixture má opravené nálezy" || bad "fixture nemá opravené nálezy"
pt=$(jq '[.oddily[]|select(.klic!="opraveno")|.typy[].predpisy[].citace]|unique|length' "$tmp/s.json")
[ "$(jq '.predpisuSNalezem' "$tmp/s.json")" = "$pt" ] && ok "předpisů jen s trvajícími problémy ($pt)" || bad "predpisuSNalezem nesedí s předpisy bez opravených ($pt)"
grep -q 'Už opraveno ve Sbírce: <b>' "$tmp/b.html" && ok "opravené jsou ve verdiktu zvlášť" || bad "verdikt nemá opravené zvlášť"
grep -q '<span>novela vyšla, ale chybu přehlédla</span>' "$tmp/b.html" && ok "KPI: novela vyšla, ale chybu přehlédla" || bad "KPI popisek stavu trva"
for r in nikdo trva tisk opraveno; do
  j=$(jq ".reseni.$r" "$tmp/s.json")
  h=$(grep -o "href=\"#$r\"><b>[0-9  ]*</b>" "$tmp/b.html" | grep -o '<b>[0-9  ]*' | grep -o '[0-9][0-9  ]*' | tr -d ' ' | tr -d ' ')
  [ "$j" = "$h" ] && ok "stav $r: $j" || bad "stav $r JSON=$j HTML=$h"
done
nalezu=$(jq '[(.oddily,.skupiny)[].typy[].predpisy[].nalezy[]]|length' "$tmp/s.json")
karet=$(grep -o 'Ustanovení v e-Sbírce' "$tmp/b.html" | wc -l | tr -d ' ')
[ "$nalezu" = "$karet" ] && ok "počet nálezů sedí s kartami v HTML" || bad "nálezů $nalezu, karet v HTML $karet"
jq -e '.statistiky.typy and .statistiky.druhy and .statistiky.spolehlivost and (.trychtyr|length>0)' "$tmp/s.json" >/dev/null && ok "statistiky a trychtýř jsou přítomné" || bad "chybí statistiky"

# Počty musí sedět všude: problémy = nálezy ve stromu = součet statistik = součet oddílů.
tree=$(jq '[.oddily[].typy[].predpisy[].nalezy[]]|length' "$tmp/s.json")
stat=$(jq '[.statistiky.typy[].celkem]|add' "$tmp/s.json")
oddily=$(jq '[.oddily[].pocet]|add' "$tmp/s.json")
typy=$(jq '[.oddily[].typy[].pocet]|add' "$tmp/s.json")
druhy=$(jq '[.statistiky.druhy[].problemu]|add' "$tmp/s.json")
[ "$vse" = "$tree" ] && ok "problémů včetně opravených = nálezů ve stromu ($tree)" || bad "včetně opravených $vse, ve stromu $tree"
[ "$vse" = "$stat" ] && ok "problémů včetně opravených = součet statistik typů ($stat)" || bad "včetně opravených $vse, součet statistik $stat"
[ "$vse" = "$oddily" ] && [ "$vse" = "$typy" ] && ok "problémů včetně opravených = součet oddílů a typů" || bad "oddíly $oddily typy $typy včetně opravených $vse"
[ "$vse" = "$druhy" ] && ok "problémů včetně opravených = součet podle druhu předpisu" || bad "druhy $druhy včetně opravených $vse"
jq -e '[.statistiky.typy[].typ]|index("nova_kategorie_z_budoucnosti") != null' "$tmp/s.json" >/dev/null && ok "neznámý typ nálezu se nezahodí" || bad "neznámý typ chybí ve statistikách"
jq -e '[.statistiky.typy[].typ]|(index("odkaz_na_zruseny_paragraf") != null)' "$tmp/s.json" >/dev/null && ok "typ odkaz_na_zruseny_paragraf je ve statistikách" || bad "odkaz_na_zruseny_paragraf chybí"
jq -e '[.statistiky.typy[].typ, .oddily[].typy[].typ]|index("odkaz_na_neexistujici_ustanoveni") == null' "$tmp/s.json" >/dev/null && ok "odkaz na neexistující ustanovení se nezveřejňuje" || bad "odkaz na neexistující ustanovení je v souhrnu pro web"

# Trychtýř nese u důvodů vyřazení ukázkový odkaz, nejvýš dva na krok, seřazené podle počtu vyřazených s tím důvodem.
jq -e '.trychtyr[]|select(.klic=="zamerne")|.priklady|length==2' "$tmp/s.json" >/dev/null && ok "záměrné odkazy mají dva příklady" || bad "záměrné odkazy nemají dva příklady"
jq -e '.trychtyr[]|select(.klic=="zamerne")|.priklady[0]|.duvod=="zrusovaci_misto" and .predpis=="89/2012 Sb." and .ustanoveni=="§ 3080 bod 1" and .cil=="40/1964 Sb." and (.url|startswith("https://e-sbirka.gov.cz/")) and (.text|length>0) and .vPredpisu==112 and (.duvodText|length>0)' "$tmp/s.json" >/dev/null && ok "příklad zrušovacího místa má předpis, ustanovení, cíl, úryvek a adresu" || bad "příklad zrušovacího místa je neúplný"
jq -e '.trychtyr[]|select(.klic=="zamerne")|.priklady[1].duvod=="zamerny_text"' "$tmp/s.json" >/dev/null && ok "druhý příklad je záměrný text" || bad "druhý příklad záměrných odkazů"
jq -e '.trychtyr[]|select(.klic=="nazvem")|.priklady[0]|.duvod=="jen_nazvem" and .predpis=="40/2009 Sb."' "$tmp/s.json" >/dev/null && ok "odkazy jen názvem mají příklad" || bad "odkazy jen názvem bez příkladu"
jq -e '[.trychtyr[]|select(.klic=="vporadku" or .klic=="nalez")|has("priklady")]|any|not' "$tmp/s.json" >/dev/null && ok "v pořádku a nálezy příklady nemají" || bad "příklady u kroků v pořádku nebo nález"

# Texty nálezů pro web jsou strukturované úseky, ne HTML.
jq -e '[.oddily[].typy[].predpisy[].nalezy[] | (.co,.stav) | type] | all(. == "array")' "$tmp/s.json" >/dev/null && ok "co a stav jsou pole úseků" || bad "co/stav nejsou pole"
jq -e '[.. | objects | select(has("typ") and has("text") and (.typ=="odkaz")) | has("url")] | length > 0 and all' "$tmp/s.json" >/dev/null && ok "odkazy mají url" || bad "odkaz bez url nebo žádný odkaz"
jq -e '[.oddily[].typy[].predpisy[].nalezy[] | (.co,.stav)[]] as $a | [$a[] | select((.typ=="text" or .typ=="odkaz") and ((keys-["typ","text","url"])|length==0))] | length == ($a|length)' "$tmp/s.json" >/dev/null && ok "úseky mají jen typ text a odkaz" || bad "neznámý úsek v co/stav"
jq -e '[.oddily[].typy[].predpisy[].nalezy[] | (.co,.stav)[] | select(.typ=="text") | .text | select(test("<a |</a>|&(amp|lt|gt|quot);"))] | length == 0' "$tmp/s.json" >/dev/null && ok "texty úseků jsou bez HTML" || bad "text úseku obsahuje HTML nebo entity"
jq -e '[.oddily[].typy[].predpisy[].nalezy[] | select(.nadpis|test("<|&"))] | length == 0' "$tmp/s.json" >/dev/null && ok "nadpisy jsou prostý text" || bad "nadpis má entity"

# Pole pro řazení nálezů na webu: nikdoNeresi je u každého nálezu pravdivostní hodnota, od je datum ISO jen tam, kde ho nález v datech má.
jq -e '[.oddily[].typy[].predpisy[].nalezy[] | .nikdoNeresi | type] | all(. == "boolean")' "$tmp/s.json" >/dev/null && ok "nikdoNeresi je u každého nálezu boolean" || bad "nikdoNeresi chybí nebo není boolean"
jq -e '[.oddily[].typy[].predpisy[].nalezy[] | select(has("od")) | .od | test("^[0-9]{4}-[0-9]{2}-[0-9]{2}$")] | length > 0 and all' "$tmp/s.json" >/dev/null && ok "od je datum ISO" || bad "od chybí nebo není datum ISO"
for spec in "30:2020-03-01:true" "31:2020-03-01:false" "35:null:false" "32:null:false"; do
  i=${spec%%:*}; rest=${spec#*:}; od=${rest%%:*}; nn=${rest#*:}
  id=$(jq -r ".nalezy[$i].id" "$fx")
  got=$(jq -r --arg id "$id" '[.oddily[].typy[].predpisy[].nalezy[] | select(.id==$id)][0] | "\(.od // "null"):\(.nikdoNeresi)"' "$tmp/s.json")
  [ "$got" = "$od:$nn" ] && ok "nález $id: od a nikdoNeresi ($got)" || bad "nález $id má $got, čekáno $od:$nn"
done

# Původ chyby a důkaz v Lean se dostanou do JSON pro web i do HTML.
jq -e '[.oddily[].typy[].predpisy[].nalezy[] | select(.id=="N0002")][0] | (.puvod | test("zrušil předpis 3/2020")) and (.lean.veta == "Pravo.Gen.n0002")' "$tmp/s.json" >/dev/null && ok "původ a důkaz v JSON" || bad "původ nebo důkaz v JSON chybí"
grep -q 'Kdo chybu způsobil</dt><dd>Ustanovení zrušil předpis 3/2020 Sb.' "$tmp/b.html" && ok "původ v HTML" || bad "původ v HTML chybí"
grep -q 'ověřeno v Lean 4, věta Pravo.Gen.n0002' "$tmp/b.html" && ok "důkaz v HTML" || bad "důkaz v HTML chybí"

# Shoda s číslovkou.
if grep -q 'v 1 předpisech' "$tmp/b.html"; then bad "v HTML zůstalo 'v 1 předpisech'"; else ok "HTML bez 'v 1 předpisech'"; fi
grep -q 'v 1 předpisu' "$tmp/b.html" && ok "HTML má 'v 1 předpisu'" || bad "HTML nemá 'v 1 předpisu'"
if grep -q ' jsou v předpisech, které mění\| už jsou opravené' "$tmp/b.html"; then bad "verdikt má větu závislou na čísle"; else ok "verdikt nezávisí na čísle"; fi

# KPI popisky jsou samostatné texty, ne zmenšený název oddílu: velká písmena vlastních jmen zůstanou.
grep -q '<span>už opraveno ve Sbírce</span>' "$tmp/b.html" && ok "KPI: už opraveno ve Sbírce" || bad "KPI popisek 'už opraveno ve Sbírce' chybí"
grep -q '<span>na cestě ve Sněmovně</span>' "$tmp/b.html" && ok "KPI: na cestě ve Sněmovně" || bad "KPI popisek 'na cestě ve Sněmovně' chybí"
if grep -q 've sbírce\|ve sněmovně' "$tmp/b.html"; then bad "KPI má vlastní jméno malým písmenem"; else ok "KPI bez malých vlastních jmen"; fi

# Shoda s číslovkou v počtech: 1 nález / 2 nálezy / 5 nálezů, 1 problém / 2 problémy / 5 problémů.
tvar() { if [ "$1" = 1 ]; then echo "$2"; elif [ "$1" -ge 2 ] && [ "$1" -le 4 ]; then echo "$3"; else echo "$4"; fi; }
jq '.nalezy |= map(.reseni = "nikdo")' "$fx" > "$tmp/fx-nikdo.json"; fx_puvodni=$fx; fx=$tmp/fx-nikdo.json
for n in 1 2 5; do
  jq --argjson n "$n" '.nalezy |= .[0:$n]' "$fx" > "$tmp/slice.json"
  dotnet run src/souhrn.cs -- "$tmp/slice.json" "$tmp/slice.html" "$tmp/slice-s.json" >/dev/null || { bad "generátor pro $n nálezů selhal"; continue; }
  p=$(jq '.problemu' "$tmp/slice-s.json"); v=$(jq '.nalezuVse' "$tmp/slice-s.json")
  fp=$(tvar "$p" "trvající problém" "trvající problémy" "trvajících problémů"); fv=$(tvar "$v" nález nálezy nálezů)
  grep -q "<span>$fp v [0-9]* př" "$tmp/slice.html" && ok "KPI: $p $fp" || bad "KPI pro $p problémů nemá tvar '$fp'"
  grep -q "stane $v $fv</b>" "$tmp/slice.html" && ok "trychtýř: $v $fv" || bad "trychtýř pro $v nálezů nemá tvar '$fv'"
done
fx=$fx_puvodni

# Nadpis nálezu nese cíl odkazu a ustanovení jsou čitelná (pril -> příloha, cast -> část).
jq '.nalezy[0].zdroj.ustanoveni="pril 1 bod 1:2 bod 1 bod 2" | .nalezy[0].cil.ustanoveni="pril 3 bod 1"
  | .nalezy[1].zdroj.ustanoveni="§ 22 odst. 4 písm. c)" | .nalezy[1].cil.ustanoveni="§ 20 odst. 6"
  | .nalezy[2].zdroj.ustanoveni="§ 5" | .nalezy[2].cil.ustanoveni="celý předpis" | .nalezy[2].kategorie="odkaz_na_zruseny_predpis"
  | .nalezy[3].zdroj.ustanoveni="cast 3" | .nalezy[3].cil=null' "$fx" > "$tmp/nad.json"
dotnet run src/souhrn.cs -- "$tmp/nad.json" "$tmp/nad.html" "$tmp/nad-s.json" >/dev/null || bad "generátor pro nadpisy selhal"
nadpis() { jq -r --arg id "$1" '[.oddily[].typy[].predpisy[].nalezy[] | select(.id==$id)][0].nadpis' "$tmp/nad-s.json"; }
c0=$(jq -r '.nalezy[0].cil.citace' "$tmp/nad.json"); c1=$(jq -r '.nalezy[1].cil.citace' "$tmp/nad.json"); c2=$(jq -r '.nalezy[2].cil.citace' "$tmp/nad.json")
[ "$(nadpis N0001)" = "příloha 1 bod 1:2 bod 1 bod 2 → $c0 příloha 3 bod 1" ] && ok "nadpis: příloha a cíl" || bad "nadpis N0001: $(nadpis N0001)"
[ "$(nadpis N0002)" = "§ 22 odst. 4 písm. c) → $c1 § 20 odst. 6" ] && ok "nadpis: zdroj → cíl s ustanovením" || bad "nadpis N0002: $(nadpis N0002)"
[ "$(nadpis N0003)" = "§ 5 → $c2" ] && ok "nadpis: cíl celý předpis je jen citace" || bad "nadpis N0003: $(nadpis N0003)"
[ "$(nadpis N0004)" = "část 3" ] && ok "nadpis: bez cíle zůstane jen zdroj, cast -> část" || bad "nadpis N0004: $(nadpis N0004)"
grep -q "<b>příloha 1 bod 1:2 bod 1 bod 2 → $c0 příloha 3 bod 1</b>" "$tmp/nad.html" && ok "HTML má nadpis s cílem" || bad "HTML nemá nadpis s cílem"
if grep -q 'pril ' "$tmp/nad.html"; then bad "HTML obsahuje surové 'pril '"; else ok "HTML bez surového 'pril '"; fi

# HTML a JSON se zapisují atomicky přes dočasný soubor, po běhu žádný nezůstane a starý soubor se přepíše celý.
out="$tmp/atomic"; mkdir -p "$out"; echo "starý obsah" > "$out/s.html"
dotnet run src/souhrn.cs -- "$fx" "$out/s.html" "$out/s.json" >/dev/null || bad "zápis do existujících souborů selhal"
left=$(ls -A "$out" | grep -v '^s\.html$' | grep -v '^s\.json$' | wc -l | tr -d ' ')
[ "$left" = "0" ] && ok "po zápisu nezůstal dočasný soubor" || bad "zbyly dočasné soubory: $(ls -A "$out")"
grep -q 'starý obsah' "$out/s.html" && bad "starý obsah HTML zůstal" || ok "HTML přepsáno celé"
# Zápis do neexistující složky selže nahlas a nenechá po sobě nic.
if dotnet run src/souhrn.cs -- "$fx" "$tmp/nenalezeno/s.html" >/dev/null 2>&1; then bad "zápis do neexistující složky měl selhat"; else ok "zápis do neexistující složky selže"; fi

# Snímek HTML výstupu hlídá, že se HTML nemění bez záměru.
[ "$(jq '.formalizace | length' "$tmp/s.json")" = "1" ] && ok "formalizace v JSON pro web" || bad "formalizace v JSON chybí"
[ "$(jq -r '.formalizace[0].nalezy[0].typ' "$tmp/s.json")" = "svinarna" ] && ok "nález formalizace nese typ" || bad "typ nálezu formalizace"
# Příběh jde na web bez pracovního označení.
mkdir -p "$tmp/pribeh/x"
cp tests/fixtures/formalizace/platnost.json "$tmp/pribeh/"; cp tests/fixtures/formalizace/500-2004/{text.tsv,zneni.json} "$tmp/pribeh/x/"
jq '.nalezy[0].lean = {veta: "A.b", tvrzeni: "Failing (sviňárna): člověk přijde o práci."}' tests/fixtures/formalizace/500-2004/zverejnit.json > "$tmp/pribeh/x/zverejnit.json"
PRAVO_FORMALIZACE="$tmp/pribeh" dotnet run src/souhrn.cs -- "$fx" "$tmp/p.html" "$tmp/p.json" >/dev/null
[ "$(jq -r '.formalizace[0].nalezy[0].lean.tvrzeni' "$tmp/p.json")" = "Člověk přijde o práci." ] && ok "příběh bez pracovního označení" || bad "příběh má pracovní označení"
# Nález zapsaný dvakrát pod stejným id jde na web jednou.
cp -R tests/fixtures/formalizace "$tmp/form"
for f in "$tmp"/form/*/zverejnit.json; do jq '.nalezy += [.nalezy[0]] | .kontrola.celkem += 1 | .kontrola.potvrzeno += 1' "$f" > "$tmp/f" && mv "$tmp/f" "$f"; done
PRAVO_FORMALIZACE="$tmp/form" dotnet run src/souhrn.cs -- "$fx" "$tmp/d.html" "$tmp/d.json" >/dev/null
[ "$(jq -c .formalizace "$tmp/d.json")" = "$(jq -c .formalizace "$tmp/s.json")" ] && ok "zdvojený nález se počítá jednou" || bad "zdvojený nález"
[ "$(jq -r '.formalizace[0].zneniK' "$tmp/s.json")" = "2026-12-15" ] && ok "znění formalizace" || bad "znění formalizace"
[ "$(jq -r '.pokryti.skupiny[1].vrstvy[0].nazev' "$tmp/s.json")" = "Nejvyšší správní soud" ] && ok "pokrytí vrstev v JSON" || bad "pokrytí vrstev v JSON chybí"

# Převod z jiného než dnes účinného znění na web nesmí, ani když jeho znění není zapsané nebo platnost nikdo neověřil.
bez_prevodu() { PRAVO_FORMALIZACE="$1" dotnet run src/souhrn.cs -- "$fx" "$tmp/n.html" "$tmp/n.json" >/dev/null; [ "$(jq '.formalizace | length' "$tmp/n.json")" = "0" ] && ok "$2" || bad "$2"; }
cp -R tests/fixtures/formalizace "$tmp/stare"; echo '{"den":"2026-12-11","predpisy":{"500/2004 Sb.":4}}' > "$tmp/stare/platnost.json"
bez_prevodu "$tmp/stare" "převod ze starého znění na web nejde"
cp -R tests/fixtures/formalizace "$tmp/nezapsane"; rm "$tmp/nezapsane/500-2004/zneni.json"
bez_prevodu "$tmp/nezapsane" "převod bez zapsaného znění na web nejde"
cp -R tests/fixtures/formalizace "$tmp/neoverene"; rm "$tmp/neoverene/platnost.json"
bez_prevodu "$tmp/neoverene" "převod bez ověřené platnosti na web nejde"

# Nález, u kterého program našel chybu v citaci, na web nejde a nepočítá se.
id=$(jq -r '[.oddily[]|select(.klic!="opraveno")|.typy[].predpisy[].nalezy[].id][0]' "$tmp/s.json")
jq --arg i "$id" '(.nalezy[]|select(.id==$i)).citace_chyby = ["citovaný text v uvedeném ustanovení doslova není"]' "$fx" > "$tmp/cit.json"
dotnet run src/souhrn.cs -- "$tmp/cit.json" "$tmp/c.html" "$tmp/c.json" >/dev/null
[ "$(jq --arg i "$id" '[..|objects|select(.id?==$i)]|length' "$tmp/c.json")" = "0" ] && [ "$(jq .problemu "$tmp/c.json")" = "$((problemu - 1))" ] && ok "nález s chybnou citací na web nejde" || bad "nález s chybnou citací na web nejde"

# Denní dávky změn jdou na web, jen když je souhrn dostane (PRAVO_DAVKY).
[ "$(jq 'has("davky")' "$tmp/s.json")" = "false" ] && ok "bez dávek pole davky chybí" || bad "pole davky bez PRAVO_DAVKY"
echo '[{"den":"2026-12-30","nove":2,"zmizele":1,"prevedeno":0,"prevedene":[],"popis":"Kontrola našla 2 nové nálezy a 1 nález zmizel."}]' > "$tmp/davky.json"
PRAVO_DAVKY="$tmp/davky.json" dotnet run src/souhrn.cs -- "$fx" "$tmp/dv.html" "$tmp/dv.json" >/dev/null
[ "$(jq -r '.davky[0].popis' "$tmp/dv.json")" = "Kontrola našla 2 nové nálezy a 1 nález zmizel." ] && ok "dávky v JSON pro web" || bad "dávky v JSON pro web chybí"

golden=tests/fixtures/souhrn-golden.html
if [ "${UPDATE_GOLDEN:-}" = "1" ]; then cp "$tmp/b.html" "$golden"; echo "SNÍMEK přepsán: $golden"; fi
if [ -f "$golden" ] && cmp -s "$tmp/b.html" "$golden"; then ok "HTML odpovídá snímku"; else bad "HTML se liší od snímku $golden (diff: diff $golden <vygenerované>)"; [ -f "$golden" ] && diff "$golden" "$tmp/b.html" | head -20; fi
# Seznam zákonů pro web (zakony.json vedle nalezy.json): každý zákon s oblastmi a počtem zveřejněných nálezů.
jq -e '.zakony|length == 3' "$tmp/s.json" >/dev/null && ok "seznam zákonů je v JSON" || bad "seznam zákonů chybí"
cekano=$(jq '[.oddily[]|select(.klic!="opraveno")|.typy[].predpisy[]|select(.citace=="101/2001 Sb.")|.nalezy[]]|length' "$tmp/s.json")
jq -e --argjson c "$cekano" '.zakony[]|select(.citace=="101/2001 Sb.")|.nalezu == $c and $c > 0' "$tmp/s.json" >/dev/null && ok "počet trvajících nálezů zákona sedí se stromem ($cekano)" || bad "počet nálezů zákona nesedí"
# Zákon, jehož jediné nálezy jsou už opravené, má 0 trvajících.
jq '(.nalezy[] | select(.zdroj.citace=="101/2001 Sb.") | .reseni) = "opraveno"' "$fx" > "$tmp/opr.json"
PRAVO_ZAKONY=tests/fixtures/zakony.json dotnet run src/souhrn.cs -- "$tmp/opr.json" "$tmp/opr.html" "$tmp/opr-s.json" >/dev/null || bad "generátor pro opravený zákon selhal"
jq -e '.zakony[]|select(.citace=="101/2001 Sb.")|.nalezu == 0' "$tmp/opr-s.json" >/dev/null && ok "zákon jen s opravenými nálezy má 0 trvajících" || bad "opravené nálezy se počítají u zákona"
jq -e '.zakony[]|select(.citace=="500/2004 Sb.")|.nalezu == 0 and (.oblasti|length) == 2' "$tmp/s.json" >/dev/null && ok "zákon bez nálezu má 0 a své oblasti" || bad "zákon bez nálezu nebo oblasti"

# Filtry pro web: fáze a příčina u nálezu, zařazení jen u předpisů se zveřejněným nálezem.
jq -e '[.oddily[].typy[].predpisy[].nalezy[].faze] | length > 0 and all(IN("nikdo","trva","ceka","ted","po","opraveno"))' "$tmp/s.json" >/dev/null && ok "každý nález má známou fázi" || bad "nález bez fáze nebo neznámá fáze"
jq -e '.oddily[] | .klic as $k | [.typy[].predpisy[].nalezy[].faze] | if $k=="tisk" then all(IN("ceka","ted","po")) else all(. == $k) end' "$tmp/s.json" | grep -q false && bad "fáze neodpovídá oddílu" || ok "fáze odpovídá oddílu"
jq -e '[.oddily[].typy[].predpisy[].nalezy[]|select(.pricina=="51/2003 Sb.")]|length > 0' "$tmp/s.json" >/dev/null && ok "příčina je cíl odkazu" || bad "příčina chybí"
jq -e '.zarazeni.predpisy | has("101/2001 Sb.") and (has("999/2099 Sb.")|not)' "$tmp/s.json" >/dev/null && ok "zařazení jen u předpisů s nálezem" || bad "zařazení předpisů"
jq -e '.zarazeni.predpisy["500/2004 Sb."].obory == ["urady-a-obce"]' "$tmp/s.json" >/dev/null && ok "zařazený je i předpis převedený do logiky" || bad "převedený předpis nemá zařazení"
jq 'del(.zarazeni) | del(.nalezy[].faze)' "$fx" > "$tmp/stare.json"
dotnet run src/souhrn.cs -- "$tmp/stare.json" "$tmp/stare.html" "$tmp/stare-s.json" >/dev/null && jq -e '(has("zarazeni")|not) and ([.oddily[]|select(.klic=="tisk")|.typy[].predpisy[].nalezy[].faze]|all(.=="ceka"))' "$tmp/stare-s.json" >/dev/null && ok "data bez zařazení projdou" || bad "data bez zařazení"

# Předpis, který se už nedá použít na nový případ, není v chybách a má svou skupinu i s dokladem. Nejistý v chybách zůstává.
jq -e '(.minulost|length)==1 and (.minulost[0]|.citace=="79/2007 Sb." and .pocet==2 and .cile==["242/2004 Sb."] and (.doklad.text|length)>0 and (.doklad.url|endswith("#par_3-odst_6")) and .zruseni=="po-uprave" and .odkazujici==["75/2015 Sb."])' "$tmp/s.json" >/dev/null && ok "předpis jen pro minulost má svou skupinu s dokladem a skupinou zrušení" || bad "skupina minulost"
jq -e '[.oddily[].typy[].predpisy[].citace]|index("79/2007 Sb.") == null' "$tmp/s.json" >/dev/null && ok "předpis jen pro minulost není v chybách" || bad "předpis jen pro minulost je v chybách"
jq -e '.nejistePouziti == 1 and ([.oddily[].typy[].predpisy[].nalezy[]|select(.pouziti)]|length) == 1' "$tmp/s.json" >/dev/null && ok "nejistý nález zůstává v chybách a je označený" || bad "nejistý nález"
[ "$(jq '.nalezuVse' "$tmp/s.json")" = "$(jq '.problemuVcetneOpravenych + .zamernych + ([.skupiny[].pocet]|add) + ([.minulost[].pocet]|add)' "$tmp/s.json")" ] && ok "všechny nálezy = chyby + skupiny + vyřazené + minulost" || bad "součet skupin nesedí"

# Skupiny vedle hlavního čísla: budoucí chyby, záměrné odkazy do zrušeného práva a překlepy, které novela neopraví.
jq -e '[.skupiny[].klic] == ["zamerne","brzy","mimo_novelu"] and all(.skupiny[]; .pocet > 0 and .pocet == ([.typy[].predpisy[].nalezy[]]|length))' "$tmp/s.json" >/dev/null && ok "skupiny mají svůj strom nálezů a počty sedí" || bad "skupiny chybí nebo jejich počty nesedí"
jq -e '([.skupiny[]|select(.klic=="brzy")|.typy[].predpisy[].nalezy[].id]|index("N0006") != null) and ([.oddily[].typy[].predpisy[].nalezy[].id]|index("N0006") == null)' "$tmp/s.json" >/dev/null && ok "budoucí chyba není mezi dnešními" || bad "budoucí chyba je mezi dnešními"
jq -e '[.skupiny[]|select(.klic=="zamerne")|.typy[].predpisy[].nalezy[]|(.proc|length > 0) and (.proc|test("zrušené ho zajímat nemusí")) and ([.co[].text]|add|test("odkaz záměrný"))]|length == 2 and all' "$tmp/s.json" >/dev/null && ok "záměrný odkaz říká, že je záměrný a proč vadí" || bad "popis záměrného odkazu"
jq -e '[.oddily[].typy[].predpisy[].nalezy[].id] as $a | [.skupiny[].typy[].predpisy[].nalezy[].id] as $b | ($a - $b) == $a and (($a+$b)|unique|length) == (($a+$b)|length)' "$tmp/s.json" >/dev/null && ok "nález je jen v jednom seznamu" || bad "nález je ve dvou seznamech"
jq -e '[.. | objects | select(.id?=="N0103")][0] | .zmocneniIPodle[0].citace == "427/2011 Sb." and ([.co[].text]|add|test("Opírá se ale i o platný předpis: 427/2011 Sb."))' "$tmp/s.json" >/dev/null && ok "zmocnění podle platného i zrušeného zákona to říká" || bad "popis smíšeného zmocnění"
grep -q 'Prováděcí předpis zčásti bez zákona' "$tmp/b.html" && ok "smíšené zmocnění má v HTML vlastní název" || bad "smíšené zmocnění v HTML"
jq -e '.problemu == ([.statistiky.typy[].trvajicich]|add)' "$tmp/s.json" >/dev/null && ok "součet tabulky typů = hlavní číslo" || bad "součet tabulky typů se liší od hlavního čísla"
grep -q "<tr class=\"celkem\">.*<td class=\"c\">$problemu</td><td class=\"c\">[0-9]*</td></tr></table>" "$tmp/b.html" && ok "řádek Celkem v HTML = hlavní číslo" || bad "řádek Celkem v HTML se liší od hlavního čísla"

# Kontrakt generátor -> web: web testuje načtení JSON vyrobeného z této fixture. Kopie ve webu musí odpovídat výstupu generátoru.
# Cestu lze změnit proměnnou WEB_FIXTURE, UPDATE_GOLDEN=1 kopii přepíše.
webfx="${WEB_FIXTURE:-/Users/pavelkudrna/RiderProjects/personix-web/test/Web.Tests/Law/Data/pravo-souhrn-fixture.json}"
if [ "${UPDATE_GOLDEN:-}" = "1" ]; then mkdir -p "$(dirname "$webfx")" && cp "$tmp/s.json" "$webfx" && echo "KOPIE pro web přepsána: $webfx"; fi
if [ -f "$webfx" ] && cmp -s "$tmp/s.json" "$webfx"; then ok "kopie JSON ve webu odpovídá generátoru"; else bad "kopie JSON ve webu ($webfx) se liší od výstupu generátoru, přegeneruj UPDATE_GOLDEN=1 bash tests/test-souhrn.sh"; fi
exit $fail
