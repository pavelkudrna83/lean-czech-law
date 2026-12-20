import Pravo.Cas
import Pravo.Pravidlo

-- Pravidla správního řádu (500/2004 Sb.) pro lhůty, doručení a odvolání. Každá definice v
-- jmenném prostoru Kroky odpovídá jednomu step.. v popisu odvolani.flowbiz. Dny jsou pořadová
-- čísla z Kalendar.lean.

namespace Pravo.Spravni

/-- Jak se doručuje písemnost. -/
inductive Doruceni where
  /-- Adresát písemnost převzal v daný den. -/
  | prevzal (den : Nat)
  /-- Písemnost byla uložena a připravena k vyzvednutí, adresát si ji případně vyzvedl. -/
  | ulozeno (pripraveno : Nat) (vyzvednuto : Option Nat)
  /-- Adresát po poučení převzetí odmítl nebo neposkytl součinnost. -/
  | znemoznil (den : Nat)

/-- Osoba, které správní orgán rozhodnutí neoznámil (§ 84). Dny jsou pořadová čísla. -/
structure Neoznameny where
  /-- Účastník podle § 27 odst. 1: žadatel, nebo ten, komu rozhodnutí přímo dává či bere právo nebo povinnost. -/
  hlavniUcastnik : Bool
  /-- Den, kdy se dozvěděl o vydání rozhodnutí a o řešení otázky. -/
  dozvedel : Nat
  /-- Den, kdy se s rozhodnutím prokazatelně seznámil. -/
  seznamil : Option Nat
  /-- Den oznámení poslednímu z účastníků, kterým bylo oznámeno. -/
  posledni : Nat

open Pravo.Cas

namespace Kroky

/-- § 40 odst. 1 písm. a) a c): lhůta ve dnech začíná den po události a končí-li o víkendu
nebo ve svátek, končí nejbližší příští pracovní den. -/
def konecDny (udalost dny : Nat) : Nat := dalsiPracovni (udalost + dny)

/-- § 40 odst. 1 písm. b) a c): lhůta v měsících končí dnem stejného označení, a není-li
v měsíci, posledním dnem měsíce. Rok je dvanáct měsíců. -/
def konecMesice (udalost mesice : Nat) : Nat := dalsiPracovni (pridejMesice udalost mesice)

/-- § 24 odst. 1: nevyzvednutá písemnost je doručena posledním dnem desetidenní lhůty.
Zda se i tato lhůta posouvá podle § 40 odst. 1 písm. c), text nerozhoduje, proto je to
parametr `posun`. -/
def fikce (posun : Bool) (pripraveno : Nat) : Nat :=
  if posun then konecDny pripraveno 10 else pripraveno + 10

/-- § 24 odst. 1 a 4: den doručení. -/
def denDoruceni (posun : Bool) : Doruceni → Nat
  | .prevzal d => d
  | .ulozeno p (some v) => if v ≤ fikce posun p then v else fikce posun p
  | .ulozeno p none => fikce posun p
  | .znemoznil d => d

/-- § 83 odst. 1: odvolání lze podat až po vydání rozhodnutí a nejpozději v patnáctidenní
lhůtě od oznámení. Odvolání podané před oznámením se bere jako podané první den lhůty. -/
def vcasOdvolani (vydani oznameni podani : Nat) : Bool :=
  vydani ≤ podani && podani ≤ konecDny oznameni 15

/-- § 83 odst. 2: při vadném poučení patnáct dnů od oznámení opravného usnesení,
nejpozději však devadesát dnů od oznámení rozhodnutí. -/
def vcasOdvolaniVadnePouceni (oznameni : Nat) (opravne : Option Nat) (podani : Nat) : Bool :=
  let strop := konecDny oznameni 90
  match opravne with
  | some o => podani ≤ min (konecDny o 15) strop
  | none => podani ≤ strop

/-- § 84 odst. 1: osoba, které rozhodnutí nebylo oznámeno, se může odvolat do třiceti dnů ode dne, kdy se o něm
dozvěděla, nejpozději do jednoho roku od oznámení poslednímu z účastníků. Následek je poslední den lhůty. -/
def odvolaniNeoznameneho : Pravidlo Neoznameny Nat where
  ustanoveni := "par_84-odst_1"
  plati := fun _ => true
  vyjimky := [
    { ustanoveni := "par_84-odst_1"
      citace := "Ustanovení tohoto odstavce neplatí pro účastníky uvedené v § 27 odst. 1."
      plati := fun u => u.hlavniUcastnik },
    { ustanoveni := "par_84-odst_2"
      citace := "Neoznámení rozhodnutí se nemůže dovolávat ten, kdo se s ním prokazatelně seznámil."
      plati := fun u => u.seznamil.isSome }]
  nasledek := fun u => min ((Lhuta.dny 30).konec u.dozvedel) ((Lhuta.roky 1).konec u.posledni)

/-- § 84: odvolání osoby, které rozhodnutí nebylo oznámeno, je včas. Kdo se s rozhodnutím prokazatelně seznámil, na
toho se hledí jako na doručení s chybějícím poučením podle § 83 odst. 2. Hlavnímu účastníkovi lhůta neběží. -/
def vcasOdvolaniPodle84 (u : Neoznameny) (podani : Nat) : Bool :=
  match odvolaniNeoznameneho.pouzij u, u.seznamil with
  | some konec, _ => podani ≤ konec
  | none, some den => vcasOdvolaniVadnePouceni den none podani
  | none, none => true

/-- § 84 odst. 1 pro vedlejšího účastníka (§ 27 odst. 2 a 3), který se s rozhodnutím prokazatelně neseznámil. -/
def vcasOdvolaniNeoznamene (dozvedel posledni podani : Nat) : Bool :=
  vcasOdvolaniPodle84 ⟨false, dozvedel, none, posledni⟩ podani

end Kroky

/-- Konec lhůty ve dnech je vždy nejméně tolik dní po události, kolik lhůta trvá. -/
theorem konecDny_ge (u d : Nat) : u + d ≤ Kroky.konecDny u d := dalsiPracovni_ge _

end Pravo.Spravni
