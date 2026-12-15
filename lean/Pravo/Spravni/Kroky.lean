import Pravo.Spravni.Kalendar

-- Pravidla správního řádu (500/2004 Sb.) pro lhůty, doručení a odvolání. Každá definice v
-- jmenném prostoru Kroky odpovídá jednomu step.. v popisu odvolani.flowbiz. Dny jsou pořadová
-- čísla z Kalendar.lean.

namespace Pravo.Spravni

/-- Den, ve kterém lhůta skončí, když ji zákon neposune na pracovní den. -/
def pridejMesice (n k : Nat) : Nat :=
  let x := zCisla n
  let t := x.m - 1 + k
  let r := x.r + t / 12
  let m := t % 12 + 1
  (Datum.mk r m (min x.d (dnuVMesici r m))).cislo

/-- Jak se doručuje písemnost. -/
inductive Doruceni where
  /-- Adresát písemnost převzal v daný den. -/
  | prevzal (den : Nat)
  /-- Písemnost byla uložena a připravena k vyzvednutí, adresát si ji případně vyzvedl. -/
  | ulozeno (pripraveno : Nat) (vyzvednuto : Option Nat)
  /-- Adresát po poučení převzetí odmítl nebo neposkytl součinnost. -/
  | znemoznil (den : Nat)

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

/-- § 84 odst. 1: účastník, kterému rozhodnutí nebylo oznámeno, třicet dnů od chvíle, kdy se
o něm dozvěděl, nejpozději rok od oznámení poslednímu z účastníků. -/
def vcasOdvolaniNeoznamene (dozvedel posledni podani : Nat) : Bool :=
  podani ≤ min (konecDny dozvedel 30) (konecMesice posledni 12)

end Kroky

/-- Konec lhůty ve dnech je vždy nejméně tolik dní po události, kolik lhůta trvá. -/
theorem konecDny_ge (u d : Nat) : u + d ≤ Kroky.konecDny u d := dalsiPracovni_ge _

end Pravo.Spravni
