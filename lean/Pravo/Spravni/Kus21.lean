import Pravo.Spravni.Kroky

-- Prohlídky při odebrání movité věci, předvedení, přizvané osoby, donucovací pokuty a příslušnost
-- orgánu korporace podle § 126 až 130 správního řádu (500/2004 Sb.). Každá definice v jmenném
-- prostoru Kroky odpovídá jednomu step.. v popisu kusu 21.

namespace Pravo.Spravni.Kus21
open Pravo.Spravni
open Pravo.Spravni.Kroky (konecDny)

/-- Čí prostory nebo čí osoba se prohledává. -/
inductive Osoba where
  | povinny
  | jina
deriving DecidableEq, Repr

/-- Kdo podle zákona provádí řízení, aniž by určil konkrétní orgán. -/
inductive Provadi where
  | kraj
  | obec
  | jinaKorporace
  | pravnickaOsoba
deriving DecidableEq, Repr

/-- Orgán, který řízení skutečně provádí. -/
inductive Organ where
  | krajskyUrad
  | obecniUrad
  | vykonnyOrgan
  | statutarniOrgan
deriving DecidableEq, Repr

namespace Kroky

/-- § 126 odst. 2 a 3: prohlídka bytu a jiných místností. U povinného ji musí vyžadovat účel
exekuce a hledaná věc tam podle důvodného předpokladu má být. U jiné osoby, v jejímž objektu
má povinný byt nebo místnosti, stačí, že tam má povinný své věci. -/
def prohlidkaMistnosti (cizi : Osoba) (ucelVyzaduje predpokladVeci maTamVeciPovinneho : Bool) :
    Bool :=
  match cizi with
  | .povinny => ucelVyzaduje && predpokladVeci
  | .jina => maTamVeciPovinneho

/-- § 126 odst. 2 a 5: osobní prohlídka. Jiná osoba smí být prohledána jen při důvodném
podezření a po bezvýsledné výzvě. U povinného odst. 2 žádá jen to, aby to vyžadoval účel
exekuce. Zda podmínky odst. 5 platí i pro povinného, text neříká, proto je to parametr
`vzdyOdst5`. -/
def osobniProhlidka (vzdyOdst5 : Bool) (kdo : Osoba) (ucelVyzaduje podezreni vyzvaBezvysledna : Bool) :
    Bool :=
  let odst5 := podezreni && vyzvaBezvysledna
  match kdo with
  | .povinny => if vzdyOdst5 then ucelVyzaduje && odst5 else ucelVyzaduje || odst5
  | .jina => odst5

/-- § 126 odst. 6: osobní prohlídku provádí osoba stejného pohlaví a na žádost prohledávaného
jen za přítomnosti přizvané osoby. Zda žádost úřad zavazuje, nebo mu podle § 128 jen dává
možnost někoho přizvat, text neříká, proto je to parametr `zadostZavazuje`. -/
def osobniProhlidkaRadna (zadostZavazuje : Bool) (stejnePohlavi zadost prizvanaPritomna : Bool) :
    Bool :=
  stejnePohlavi && (if zadostZavazuje && zadost then prizvanaPritomna else true)

/-- § 126 odst. 7: vykázat z místa lze toho, kdo hrubě ruší provedení úkonu i přes výzvu
k zachování pořádku. -/
def vykazat (hrubeRusi vyzvan : Bool) : Bool := hrubeRusi && vyzvan

/-- § 129 odst. 1: horní hranice donucovací pokuty. Jsou to náklady náhradního výkonu,
a nelze-li náhradní výkon provést, 100 000 Kč. -/
def stropPokuty (nahradniLzeProvest : Bool) (naklady : Nat) : Nat :=
  if nahradniLzeProvest then naklady else 100000

/-- § 129 odst. 1: pokuty se ukládají postupně do výše stropu. Zda strop platí pro každou
pokutu zvlášť, nebo pro jejich součet, text neříká, proto je to parametr `souctem`. -/
def pokutyVLimitu (souctem : Bool) (strop : Nat) (pokuty : List Nat) : Bool :=
  if souctem then pokuty.foldl (· + ·) 0 ≤ strop else pokuty.all (· ≤ strop)

/-- § 129 odst. 1: lhůta k zaplacení pokuty je nejméně 15 dnů od právní moci rozhodnutí.
Vrací poslední den lhůty, nebo nic, když je určená lhůta kratší. -/
def splatnostPokuty (pravniMoc dny : Nat) : Option Nat :=
  if 15 ≤ dny then some (konecDny pravniMoc dny) else none

/-- § 130 odst. 1 až 3: který orgán provádí řízení, když zákon určí jen korporaci nebo
právnickou osobu. -/
def prislusnyOrgan : Provadi → Organ
  | .kraj => .krajskyUrad
  | .obec => .obecniUrad
  | .jinaKorporace => .vykonnyOrgan
  | .pravnickaOsoba => .statutarniOrgan

/-- § 130 odst. 3: za právnickou osobu smí jednat orgán nebo zaměstnanec pověřený statutárním
orgánem, jen když je pověření písemné a oznámené správnímu orgánu. -/
def povereniPlatne (pisemne oznameno : Bool) : Bool := pisemne && oznameno

end Kroky

open Kroky

/-- Happy: v bytě povinného má podle důvodného předpokladu být hledaný obraz, prohlídka smí
proběhnout. -/
theorem happy_prohlidka_bytu_povinneho :
    prohlidkaMistnosti .povinny true true true = true := by decide +kernel

/-- Failing: u povinného bez důvodného předpokladu, že tam věc je, prohlídka bytu nejde. -/
theorem failing_prohlidka_bez_predpokladu :
    prohlidkaMistnosti .povinny true false true = false := by decide +kernel

/-- Failing: povinný má v garáži souseda staré krabice, hledaná věc tam podle ničeho není.
Garáž souseda prohledat lze, vlastní byt povinného za stejných okolností ne. -/
theorem failing_treti_osoba_chranena_mene :
    prohlidkaMistnosti .jina false false true = true ∧
    prohlidkaMistnosti .povinny false false true = false := by decide +kernel

/-- Happy: jiná osoba u sebe podle důvodného podezření ukrývá věc a výzvu nesplnila,
osobní prohlídka je přípustná. -/
theorem happy_osobni_prohlidka_po_vyzve :
    osobniProhlidka true .jina false true true = true := by decide +kernel

/-- Failing: bez předchozí výzvy jinou osobu prohledat nelze. -/
theorem failing_osobni_prohlidka_bez_vyzvy :
    osobniProhlidka true .jina false true false = false := by decide +kernel

/-- Výklad: povinného nikdo nevyzval, účel exekuce ale prohlídku vyžaduje. Podle odst. 2
samotného ho prohledat lze, podle odst. 5 bez výzvy a podezření ne. -/
theorem vyklad_osobni_prohlidka_povinneho_bez_vyzvy :
    osobniProhlidka false .povinny true false false = true ∧
    osobniProhlidka true .povinny true false false = false := by decide +kernel

/-- Happy: prohlídku provádí osoba stejného pohlaví za přítomnosti přizvané osoby. -/
theorem happy_osobni_prohlidka_radna :
    osobniProhlidkaRadna true true true true = true := by decide +kernel

/-- Failing: prohlídku provádí osoba jiného pohlaví. -/
theorem failing_osobni_prohlidka_jine_pohlavi :
    osobniProhlidkaRadna true false false false = false := by decide +kernel

/-- Výklad: prohledávaná žena požádá o přizvanou osobu, úřad nikoho nepřizve. Podle jednoho
čtení je prohlídka nepřípustná, podle druhého (§ 128 „může přizvat“) v pořádku. -/
theorem vyklad_prizvana_osoba_na_zadost :
    osobniProhlidkaRadna true true true false = false ∧
    osobniProhlidkaRadna false true true false = true := by decide +kernel

/-- Happy: kdo hrubě ruší i po výzvě, smí být vykázán. -/
theorem happy_vykazani_po_vyzve : vykazat true true = true := by decide +kernel

/-- Failing: bez výzvy k zachování pořádku vykázat nelze. -/
theorem failing_vykazani_bez_vyzvy : vykazat true false = false := by decide +kernel

/-- Happy: náhradní výkon nelze provést, jedna pokuta 50 000 Kč je pod stropem. -/
theorem happy_pokuta_pod_stropem :
    pokutyVLimitu true (stropPokuty false 0) [50000] = true := by decide +kernel

/-- Failing: náhradní výkon by stál 20 000 Kč, pokuta 30 000 Kč je nad stropem. -/
theorem failing_pokuta_nad_naklady :
    pokutyVLimitu false (stropPokuty true 20000) [30000] = false := by decide +kernel

/-- Výklad: tři postupné pokuty po 80 000 Kč. Platí-li strop pro každou zvlášť, jsou v pořádku,
platí-li pro součet 240 000 Kč, překračují ho. -/
theorem vyklad_strop_pokut_zvlast_nebo_souctem :
    pokutyVLimitu false (stropPokuty false 0) [80000, 80000, 80000] = true ∧
    pokutyVLimitu true (stropPokuty false 0) [80000, 80000, 80000] = false := by decide +kernel

/-- Happy: rozhodnutí o pokutě nabylo právní moci v úterý 1. 12. 2026, patnáctidenní lhůta
končí ve středu 16. 12. -/
theorem happy_splatnost_patnact_dnu :
    splatnostPokuty (den 2026 12 1) 15 = some (den 2026 12 16) := by decide +kernel

/-- Failing: lhůta deset dnů je kratší, než zákon dovoluje. -/
theorem failing_splatnost_deset_dnu :
    splatnostPokuty (den 2026 12 1) 10 = none := by decide +kernel

/-- Happy: zákon svěří řízení obci, provádí ho obecní úřad. -/
theorem happy_obec_obecni_urad : prislusnyOrgan .obec = .obecniUrad := by decide +kernel

/-- Happy: písemné a oznámené pověření zaměstnance platí. -/
theorem happy_povereni_platne : povereniPlatne true true = true := by decide +kernel

/-- Failing: ústní pověření nestačí. -/
theorem failing_povereni_ustni : povereniPlatne false true = false := by decide +kernel

end Pravo.Spravni.Kus21
