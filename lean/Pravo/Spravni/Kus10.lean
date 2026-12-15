import Pravo.Spravni.Kroky

-- Pravidla správního řádu (500/2004 Sb.) § 56 až 62: znalecký posudek, předběžná otázka
-- a zajišťovací prostředky (předvolání, předvedení, předběžné opatření, pořádková pokuta).
-- Každá definice v Kroky odpovídá jednomu step.. v popisu.

namespace Pravo.Spravni.Kus10
open Pravo.Spravni

/-- Otázka, o které si správní orgán chce učinit úsudek (§ 57 odst. 1 písm. c). -/
inductive Otazka where
  | trestnyCin
  | prestupek
  | jinyDelikt
  | osobniStav
  | jina
deriving DecidableEq, Repr

/-- Jak číst předstih předvolání v § 59: od odeslání předvolání, nebo od jeho doručení. -/
inductive VykladPredstihu where
  | odeslani
  | doruceni
deriving DecidableEq, Repr

/-- Jak číst „bez omluvy" v § 62 odst. 1 písm. a): stačí jakákoli omluva, nebo jen náležitá
jako v § 60 odst. 1. -/
inductive VykladOmluvy where
  | jakakoli
  | nalezita
deriving DecidableEq, Repr

namespace Kroky

/-- § 56: znalce úřad ustanoví, když rozhodnutí závisí na odborném posouzení, které úřední
osoby neumějí a které nelze opatřit od jiného správního orgánu. -/
def ustanovitZnalce (trebaOdbornosti uredniOsobyUmi jinyOrganMuze : Bool) : Bool :=
  trebaOdbornosti && !uredniOsobyUmi && !jinyOrganMuze

/-- § 57 odst. 1 písm. c): úsudek si úřad smí učinit, jen když nejde o trestný čin, přestupek,
jiný správní delikt ani o osobní stav. -/
def smiUsudek : Otazka → Bool
  | .jina => true
  | _ => false

/-- § 57 odst. 2 věta druhá: po výzvě podle odst. 1 písm. b) lze v řízení pokračovat, když
lhůta určená úřadem uplynula a žádost v ní podána nebyla. -/
def pokracovatPoVyzve (konecLhuty : Nat) (podano : Option Nat) (dnes : Nat) : Bool :=
  konecLhuty < dnes &&
    match podano with
    | some p => konecLhuty < p
    | none => true

/-- § 58: zajišťovací prostředek jen tehdy a v takovém rozsahu, jak to vyžaduje zajištění
průběhu a účelu řízení. -/
def pouzitZajisteni (vyzadujeUcel vRozsahu : Bool) : Bool := vyzadujeUcel && vRozsahu

/-- § 59: předvolání se doručuje do vlastních rukou zpravidla nejméně pět dní předem. Text
neříká, zda se předstih měří od odeslání, nebo od doručení, proto je to parametr `vyklad`.
Nevyzvednutá písemnost je doručena fikcí podle § 24 (funkce `denDoruceni`). -/
def vcasPredvolani (vyklad : VykladPredstihu) (odeslano : Nat) (doruceni : Doruceni)
    (jednani : Nat) : Bool :=
  match vyklad with
  | .odeslani => odeslano + 5 ≤ jednani
  | .doruceni => Pravo.Spravni.Kroky.denDoruceni false doruceni + 5 ≤ jednani

/-- § 60 odst. 1: předvést lze účastníka nebo svědka, který se na předvolání nedostavil bez
náležité omluvy nebo bez dostatečných důvodů. -/
def predvestLze (dostavilSe nalezitaOmluva : Bool) : Bool := !dostavilSe && !nalezitaOmluva

/-- § 61 odst. 2 věta první: o žádosti účastníka o předběžné opatření musí být rozhodnuto
do deseti dnů. -/
def vcasRozhodnutiPO (pozadano rozhodnuto : Nat) : Bool :=
  rozhodnuto ≤ Pravo.Spravni.Kroky.konecDny pozadano 10

/-- § 61 odst. 2 věta třetí: odvolat se proti předběžnému opatření smí jen účastník, kterému
se rozhodnutí oznamuje. -/
def muzeOdvolatPO (jeUcastnik oznameno : Bool) : Bool := jeUcastnik && oznameno

/-- § 61 odst. 3: předběžné opatření skončí dnem zrušení, a když je úřad nezruší, až dnem,
kdy se rozhodnutí ve věci stalo vykonatelným. -/
def konecPO (zruseno : Option Nat) (vykonatelne : Nat) : Nat :=
  match zruseno with
  | some z => min z vykonatelne
  | none => vykonatelne

/-- § 62 odst. 1 písm. a): pořádková pokuta tomu, kdo závažně ztěžuje postup tím, že se bez
omluvy nedostaví. Zda brání pokutě jakákoli omluva, nebo jen náležitá, text nerozhoduje,
proto je to parametr `vyklad`. -/
def pokutaZaNedostaveni (vyklad : VykladOmluvy) (zavazneZtezuje dostavilSe omluvil nalezita : Bool) :
    Bool :=
  zavazneZtezuje && !dostavilSe &&
    match vyklad with
    | .jakakoli => !omluvil
    | .nalezita => !(omluvil && nalezita)

/-- § 62 odst. 1 a 3: pokuta nejvýše 50 000 Kč a ne v hrubém nepoměru k závažnosti následku
a významu předmětu řízení. -/
def pokutaVyse (castka : Nat) (hrubyNepomer : Bool) : Bool := castka ≤ 50000 && !hrubyNepomer

end Kroky

open Kroky

/-- Happy: úřad nemá odborníka a jiný orgán posouzení nedá, znalce ustanoví. -/
theorem happy_znalec_ustanoven : ustanovitZnalce true false false = true := by decide +kernel

/-- Failing: posouzení umí dát jiný správní orgán, znalec se neustanoví. -/
theorem failing_znalec_jiny_organ : ustanovitZnalce true false true = false := by decide +kernel

/-- Failing: o tom, zda byl spáchán přestupek, si úřad úsudek učinit nesmí. -/
theorem failing_usudek_prestupek : smiUsudek .prestupek = false := by decide +kernel

/-- Happy: lhůta k žádosti skončila 15. 1. 2027, nikdo nic nepodal, 18. 1. úřad pokračuje. -/
theorem happy_pokracovat_po_vyzve :
    pokracovatPoVyzve (den 2027 1 15) none (den 2027 1 18) = true := by decide +kernel

/-- Failing: žádost byla podána v lhůtě, úřad pokračovat nesmí. -/
theorem failing_pokracovat_zadost_podana :
    pokracovatPoVyzve (den 2027 1 15) (some (den 2027 1 14)) (den 2027 1 18) = false := by
  decide +kernel

/-- Happy: předvolání převzaté v pondělí 1. 2. 2027 na jednání 8. 2. je včas podle obou výkladů. -/
theorem happy_predvolani_prevzato :
    vcasPredvolani .odeslani (den 2027 1 29) (.prevzal (den 2027 2 1)) (den 2027 2 8) = true ∧
    vcasPredvolani .doruceni (den 2027 1 29) (.prevzal (den 2027 2 1)) (den 2027 2 8) = true := by
  decide +kernel

/-- Výklad: předvolání odeslané 29. 1. 2027 a uložené 1. 2. na jednání 8. 2. Adresát si ho
nevyzvedl. Měřeno od odeslání je předstih dost, měřeno od doručení fikcí 11. 2. bylo
předvolání doručeno až po jednání. -/
theorem vyklad_predstih_predvolani :
    vcasPredvolani .odeslani (den 2027 1 29) (.ulozeno (den 2027 2 1) none) (den 2027 2 8) = true ∧
    vcasPredvolani .doruceni (den 2027 1 29) (.ulozeno (den 2027 2 1) none) (den 2027 2 8) = false := by
  decide +kernel

/-- Failing: svědek se nedostavil a náležitě se neomluvil, lze ho předvést. -/
theorem failing_predvedeni : predvestLze false false = true := by decide +kernel

/-- Happy: žádost o předběžné opatření v pondělí 4. 1. 2027, rozhodnuto 14. 1. je včas. -/
theorem happy_po_do_deseti_dnu : vcasRozhodnutiPO (den 2027 1 4) (den 2027 1 14) = true := by
  decide +kernel

/-- Failing: rozhodnuto až 15. 1. 2027, desetidenní lhůta je překročena. -/
theorem failing_po_po_lhute : vcasRozhodnutiPO (den 2027 1 4) (den 2027 1 15) = false := by
  decide +kernel

/-- Happy: účastník, kterému bylo opatření oznámeno, se smí odvolat. -/
theorem happy_odvolani_po_ucastnik : muzeOdvolatPO true true = true := by decide +kernel

/-- Failing (sviňárna): jiná osoba, které opatření něco přikazuje a které je oznámeno, ale
není účastníkem, se odvolat nesmí. -/
theorem failing_odvolani_po_jina_osoba : muzeOdvolatPO false true = false := by decide +kernel

/-- Happy: důvod pominul 1. 2. 2027, úřad opatření zrušil 3. 2., opatření skončí 3. 2. -/
theorem happy_po_zruseno_bezodkladne :
    konecPO (some (den 2027 2 3)) (den 2027 6 1) = den 2027 2 3 := by decide +kernel

/-- Failing (sviňárna): důvod pominul 1. 2. 2027, úřad opatření nezrušil, člověk je jím vázán
až do vykonatelnosti rozhodnutí 1. 6., tedy přes sto dní navíc. -/
theorem failing_po_nezruseno :
    den 2027 2 1 + 100 < konecPO none (den 2027 6 1) := by decide +kernel

/-- Výklad: svědek se nedostavil a poslal omluvu, kterou úřad nepovažuje za náležitou. Podle
jednoho čtení pokutu dostat nemůže, podle druhého ano. -/
theorem vyklad_pokuta_omluva :
    pokutaZaNedostaveni .jakakoli true false true false = false ∧
    pokutaZaNedostaveni .nalezita true false true false = true := by decide +kernel

/-- Happy: kdo se náležitě omluvil, pokutu nedostane podle žádného výkladu. -/
theorem happy_pokuta_nalezita_omluva :
    pokutaZaNedostaveni .jakakoli true false true true = false ∧
    pokutaZaNedostaveni .nalezita true false true true = false := by decide +kernel

/-- Failing: pokuta 60 000 Kč překračuje strop. -/
theorem failing_pokuta_nad_strop : pokutaVyse 60000 false = false := by decide +kernel

/-- Happy: pokuta 5 000 Kč bez hrubého nepoměru je přípustná. -/
theorem happy_pokuta_v_mezich : pokutaVyse 5000 false = true := by decide +kernel

end Pravo.Spravni.Kus10
