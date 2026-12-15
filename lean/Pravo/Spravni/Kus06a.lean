import Pravo.Spravni.Kroky

-- Zástupce účastníka a opatrovník podle § 31 a § 32 správního řádu (500/2004 Sb.).
-- Každá definice v jmenném prostoru Kroky odpovídá jednomu step.. v popisu kus06a.flowbiz.

namespace Pravo.Spravni.Kus06a
open Pravo.Spravni

/-- Důvod pro ustanovení opatrovníka podle písmen § 32 odst. 2. -/
inductive Duvod where
  /-- Písm. a): účastník bez procesní způsobilosti bez zákonného zástupce. -/
  | pismA
  /-- Písm. b): jiná právní překážka a účastník si nezvolil zmocněnce. -/
  | pismB
  /-- Písm. c): právnická osoba bez orgánu způsobilého jednat. -/
  | pismC
  /-- Písm. d): neznámý pobyt nebo sídlo, nebo se prokazatelně nedaří doručovat. -/
  | pismD
  /-- Písm. e): osoba není známa. -/
  | pismE
  /-- Písm. f): zvlášť těžké zdravotní postižení bez možnosti dorozumění. -/
  | pismF
  /-- Písm. g): přechodná duševní porucha. -/
  | pismG
  /-- Písm. h): účastník podle § 27 odst. 1, kterému se nepodařilo oznámit zahájení řízení. -/
  | pismH
  /-- Písm. i): zvláštní zákon. -/
  | pismI
deriving DecidableEq, Repr

/-- Jak rozhodnutí dopadne na účastníka. -/
inductive Dopad where
  /-- Ukládá se mu povinnost. -/
  | povinnost
  /-- Odnímá se mu právo celé. -/
  | odnetiPrava
  /-- Jeho právo se jen omezuje, třeba zatížením pozemku. -/
  | omezeniPrava
  /-- Rozhodnutí se ho týká jinak. -/
  | jiny
deriving DecidableEq, Repr

namespace Kroky

/-- § 32 odst. 1: v rozsahu, v jakém účastník nemá procesní způsobilost, musí ho zastupovat
zákonný zástupce. -/
def musiZakonnyZastupce (procesniZpusobilost : Bool) : Bool := !procesniZpusobilost

/-- § 32 odst. 2 písm. a): opatrovník se ustanoví, když účastník nemá zákonného zástupce nebo ho
zákonný zástupce nemůže zastupovat a zároveň nemá opatrovníka podle zvláštního zákona. -/
def duvodPismA (maZakonnehoZastupce zastupceMuze maOpatrovnikaZvlast : Bool) : Bool :=
  (!maZakonnehoZastupce || !zastupceMuze) && !maOpatrovnikaZvlast

/-- § 32 odst. 3: řízení ukládá povinnost nebo odnímá právo. Zda sem patří i pouhé omezení
práva, text nerozhoduje, proto je to parametr `siroce`. -/
def zatezujici (siroce : Bool) : Dopad → Bool
  | .povinnost => true
  | .odnetiPrava => true
  | .omezeniPrava => siroce
  | .jiny => false

/-- § 32 odst. 2 a 3: opatrovníka správní orgán ustanoví ze všech důvodů odstavce 2, u písmen d)
a e) ale jen tomu, komu se ukládá povinnost nebo odnímá právo. -/
def ustanovitOpatrovnika (siroce : Bool) (duvod : Duvod) (dopad : Dopad) : Bool :=
  match duvod with
  | .pismD | .pismE => zatezujici siroce dopad
  | _ => true

/-- § 32 odst. 3: kde se u písmen d) a e) opatrovník neustanoví, doručuje se veřejnou vyhláškou. -/
def doruceniVyhlaskou (siroce : Bool) (duvod : Duvod) (dopad : Dopad) : Bool :=
  (duvod == .pismD || duvod == .pismE) && !ustanovitOpatrovnika siroce duvod dopad

/-- § 32 odst. 4: opatrovníkem nelze ustanovit toho, u koho je důvodná obava ze zájmu na
výsledku řízení. -/
def lzeUstanovit (zajemNaVysledku : Bool) : Bool := !zajemNaVysledku

/-- § 32 odst. 4: ustanovená osoba musí funkci přijmout, pokud jí v tom nebrání závažné důvody. -/
def musiPrijmout (zavazneDuvody : Bool) : Bool := !zavazneDuvody

/-- § 32 odst. 6: usnesení se oznamuje opatrovníkovi a opatrovanci jen tehdy, když to nevylučuje
povaha věci nebo jeho stav. -/
def oznamitOpatrovanci (vylucuje : Bool) : Bool := !vylucuje

/-- § 32 odst. 7: správní orgán opatrovníka vymění, když nedbá o zájmy opatrovance nebo má
na výsledku řízení vlastní zájem. -/
def vymenitOpatrovnika (nedba zajem : Bool) : Bool := nedba || zajem

/-- § 32 odst. 8: zda je opatrovník v daný den ještě opatrovníkem. Funkce zaniká, jakmile
pominuly důvody, ale správní orgán to jen poznamená do spisu, až se to dozví. Text nerozhoduje,
zda funkce končí už pominutím důvodu (`okamzite`), nebo až poznámkou ve spisu. -/
def opatrovnikTrva (okamzite : Bool) (pominulo : Nat) (poznamka : Option Nat) (d : Nat) : Bool :=
  if okamzite then d < pominulo
  else match poznamka with
    | some p => d < p
    | none => true

/-- § 32 odst. 8 s § 83 odst. 1: odvolání proti rozhodnutí doručenému opatrovníkovi. Bylo-li
opatrovníkovi doručeno, když už jím nebyl, lhůta od tohoto doručení neběží. -/
def vcasOdvolaniPresOpatrovnika (okamzite : Bool) (pominulo : Nat) (poznamka : Option Nat)
    (vydani doruceno podani : Nat) : Bool :=
  if opatrovnikTrva okamzite pominulo poznamka doruceno then
    Kroky.vcasOdvolani vydani doruceno podani
  else vydani ≤ podani

end Kroky

open Kroky

/-- Happy: nezletilý bez procesní způsobilosti musí mít zákonného zástupce. -/
theorem happy_nezpusobily_zakonny_zastupce : musiZakonnyZastupce false = true := by decide +kernel

/-- Happy: dítě bez rodičů a bez opatrovníka podle zvláštního zákona dostane opatrovníka. -/
theorem happy_pismA_bez_zastupce : duvodPismA false true false = true := by decide +kernel

/-- Failing: má-li opatrovníka podle zvláštního zákona, správní orgán dalšího neustanoví. -/
theorem failing_pismA_ma_zvlastniho : duvodPismA false true true = false := by decide +kernel

/-- Happy: člověku neznámého pobytu, kterému se ukládá povinnost, se ustanoví opatrovník. -/
theorem happy_neznamy_pobyt_povinnost :
    ustanovitOpatrovnika false .pismD .povinnost = true := by decide +kernel

/-- Failing: člověku neznámého pobytu, jehož se rozhodnutí jen týká, se opatrovník neustanoví
a doručuje se mu veřejnou vyhláškou. -/
theorem failing_neznamy_pobyt_jen_vyhlaska :
    ustanovitOpatrovnika false .pismD .jiny = false ∧
    doruceniVyhlaskou false .pismD .jiny = true := by decide +kernel

/-- Výklad: majiteli pozemku neznámého pobytu, kterému se právo jen omezuje, se podle širšího
čtení opatrovník ustanoví, podle užšího čtení dostane jen veřejnou vyhlášku. -/
theorem vyklad_omezeni_prava :
    ustanovitOpatrovnika true .pismD .omezeniPrava = true ∧
    ustanovitOpatrovnika false .pismD .omezeniPrava = false ∧
    doruceniVyhlaskou false .pismD .omezeniPrava = true := by decide +kernel

/-- Failing: soused se zájmem na výsledku řízení opatrovníkem být nemůže. -/
theorem failing_opatrovnik_se_zajmem : lzeUstanovit true = false := by decide +kernel

/-- Happy: opatrovník, který nedbá o zájmy opatrovance, se vymění. -/
theorem happy_vymena_nedbaleho : vymenitOpatrovnika true false = true := by decide +kernel

/-- Happy: opatrovník převzal rozhodnutí ve středu 11. 11. 2026, důvody trvají, odvolání
podané ve čtvrtek 26. 11. je patnáctý den lhůty. -/
theorem happy_odvolani_pres_opatrovnika :
    vcasOdvolaniPresOpatrovnika true (den 2026 12 31) none
      (den 2026 11 10) (den 2026 11 11) (den 2026 11 26) = true := by decide +kernel

/-- Failing: tytéž důvody trvají a odvolání v pondělí 7. 12. je opožděné. -/
theorem failing_odvolani_pres_opatrovnika_pozde :
    vcasOdvolaniPresOpatrovnika true (den 2026 12 31) none
      (den 2026 11 10) (den 2026 11 11) (den 2026 12 7) = false := by decide +kernel

/-- Výklad: účastník se 2. 11. 2026 vrátil a důvod opatrovnictví pominul, úřad to poznamenal
do spisu až 30. 11. Rozhodnutí převzal opatrovník 11. 11. Podle čtení „funkce zaniká hned“
už opatrovníkem nebyl a odvolání podané 7. 12. je včas. Podle čtení „platí až poznámka“ lhůta
uběhla 26. 11. a odvolání je opožděné. -/
theorem vyklad_zanik_opatrovnika :
    opatrovnikTrva true (den 2026 11 2) (some (den 2026 11 30)) (den 2026 11 11) = false ∧
    opatrovnikTrva false (den 2026 11 2) (some (den 2026 11 30)) (den 2026 11 11) = true ∧
    vcasOdvolaniPresOpatrovnika true (den 2026 11 2) (some (den 2026 11 30))
      (den 2026 11 10) (den 2026 11 11) (den 2026 12 7) = true ∧
    vcasOdvolaniPresOpatrovnika false (den 2026 11 2) (some (den 2026 11 30))
      (den 2026 11 10) (den 2026 11 11) (den 2026 12 7) = false := by decide +kernel

/-- Happy: opatrovance, který usnesení vnímat může, úřad o ustanovení opatrovníka vyrozumí. -/
theorem happy_oznameni_opatrovanci : oznamitOpatrovanci false = true := by decide +kernel

/-- Happy: kdo nemá závažný důvod, musí funkci opatrovníka přijmout. -/
theorem happy_povinnost_prijmout : musiPrijmout false = true := by decide +kernel

end Pravo.Spravni.Kus06a
