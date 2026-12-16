import Pravo.Spravni.Kroky

-- Zákon 151/2025 Sb., § 29 až § 33: normativní nájemné pro zranitelné osoby, vlastnický
-- a energetický paušál a jejich valorizace. Každá definice v Kroky odpovídá jednomu step..
-- v popisu. Částky jsou v korunách, index je v setinách procenta (10500 je 105,00 %).

namespace Pravo.DavkaPomoci.Kus09
open Pravo.Spravni

/-- Kategorie velikosti domácnosti podle § 29 odst. 1 a § 32 odst. 2. -/
inductive Velikost where
  | jedna
  | dve
  | tri
  | ctyri
  | petAVic
deriving DecidableEq, Repr

/-- Kalendářní měsíc jako pořadové číslo, pro počítání rozhodných období. -/
def mesic (r m : Nat) : Nat := r * 12 + (m - 1)

namespace Kroky

/-- § 29 odst. 1 písm. a) až e): částka na úhradu nákladů spojených s užíváním bytu
pro domácnost zranitelných osob podle počtu členů. -/
def nakladyUzivani : Velikost → Nat
  | .jedna => 1310
  | .dve => 1770
  | .tri => 2230
  | .ctyri => 2370
  | .petAVic => 2380

/-- § 29 odst. 1: normativní nájemné je součet sedmdesátého pátého percentilu uhrazeného
nájemného a částky na náklady spojené s užíváním bytu. -/
def normativniNajemne (percentil : Nat) (v : Velikost) : Nat :=
  percentil + nakladyUzivani v

/-- § 29 odst. 2: větší domácnost nesmí mít nižší normativní nájemné než bezprostředně
menší. Seznam jsou částky podle odst. 1 od nejmenší domácnosti. Text neříká, zda se
srovnává s původní částkou menší domácnosti, nebo s částkou už navýšenou, proto je to
parametr `prubezne`. -/
def vyrovnani (prubezne : Bool) (predchozi : Nat) : List Nat → List Nat
  | [] => []
  | x :: xs =>
    let y := if x < predchozi then predchozi else x
    y :: vyrovnani prubezne (if prubezne then y else x) xs

/-- § 31 odst. 2: vlastnický paušál domácnosti zranitelných osob je 30 % sedmdesátého
pátého percentilu nájemného a částka na náklady spojené s užíváním bytu podle § 29. -/
def vlastnickyPausal (percentil : Nat) (v : Velikost) : Nat :=
  30 * percentil / 100 + nakladyUzivani v

/-- § 30 odst. 1 a § 33 odst. 1: zvýšit lze, jen když index od počátku rozhodného
období vzrostl aspoň o 5 %. -/
def podminkaZvyseni (index : Nat) : Bool := decide (10500 ≤ index)

/-- § 30 odst. 1 a § 33 odst. 1: nejvyšší zvýšení odpovídá pětinásobku indexu. Doslovně
je to pětinásobek čísla indexu v korunách, druhé čtení je pětinásobek růstu indexu
uplatněný na částku. Volbu dělá parametr `doslovne`. -/
def maxZvyseni (doslovne : Bool) (castka index : Nat) : Nat :=
  if doslovne then 5 * index / 100 else castka * 5 * (index - 10000) / 10000

/-- § 30 odst. 2 a § 33 odst. 2: rozhodné období začíná měsícem po posledním měsíci
předchozího rozhodného období. Bez předchozího zvýšení začátek text neurčuje. -/
def zacatekRozhodnehoObdobi (konecPredchoziho : Option Nat) : Option Nat :=
  konecPredchoziho.map (· + 1)

/-- § 30 odst. 2 a § 33 odst. 2: rozhodné období končí měsícem, který o tři měsíce
předchází měsíc účinnosti nařízení. -/
def konecRozhodnehoObdobi (mesicUcinnosti : Nat) : Nat := mesicUcinnosti - 3

/-- § 32 odst. 2: energetický paušál podle počtu členů domácnosti. -/
def energetickyPausal : Velikost → Nat
  | .jedna => 2300
  | .dve => 2800
  | .tri => 3300
  | .ctyri => 3800
  | .petAVic => 4300

/-- § 32 odst. 3: pro domácnost zranitelných osob 1,4násobek částek podle odstavce 1.
Odstavec 1 žádné částky nemá. Doslovně tedy není co násobit (`none`), podle smyslu se
násobí částky odstavce 2. -/
def energetickyPausalZranitelni (doslovne : Bool) (v : Velikost) : Option Nat :=
  if doslovne then none else some (14 * energetickyPausal v / 10)

/-- § 33 odst. 4: úprava podle odhadu platí od prvního dne měsíce po vyhlášení. -/
def ucinnostUpravy (vyhlaseni : Nat) : Nat :=
  let x := zCisla vyhlaseni
  if x.m == 12 then den (x.r + 1) 1 1 else den x.r (x.m + 1) 1

/-- § 33 odst. 4: úprava podle odhadu smí být nejvýš v rozsahu odhadu. -/
def upravaVRozsahu (puvodni odhad nova : Nat) : Bool :=
  decide (nova ≤ puvodni + odhad) && decide (puvodni ≤ nova + odhad)

end Kroky

/-- Happy: jednočlenná domácnost zranitelných, percentil 8 000 Kč, normativní nájemné 9 310 Kč. -/
theorem happy_normativni_jednoclenna :
    Kroky.normativniNajemne 8000 .jedna = 9310 := by decide +kernel

/-- Happy: dvoučlenná domácnost vyšla níž než jednočlenná a dostane částku jednočlenné. -/
theorem happy_vyrovnani_dvouclenna :
    Kroky.vyrovnani false 0 [9000, 8500, 10000, 11000, 12000]
      = [9000, 9000, 10000, 11000, 12000] := by decide +kernel

/-- Výklad: jednočlenná 10 000, dvoučlenná 8 000, tříčlenná 9 000 Kč. Při srovnání s původní
částkou dostane tříčlenná 9 000 Kč, tedy méně než dvoučlenná po navýšení. Při srovnání
s navýšenou částkou dostane 10 000 Kč. -/
theorem vyklad_vyrovnani_retez :
    Kroky.vyrovnani false 0 [10000, 8000, 9000, 9500, 9600] = [10000, 10000, 9000, 9500, 9600] ∧
    Kroky.vyrovnani true 0 [10000, 8000, 9000, 9500, 9600] = [10000, 10000, 10000, 10000, 10000] := by
  decide +kernel

/-- Happy: vlastnický paušál jednočlenné domácnosti při percentilu 8 000 Kč je 3 710 Kč. -/
theorem happy_vlastnicky_pausal :
    Kroky.vlastnickyPausal 8000 .jedna = 3710 := by decide +kernel

/-- Happy: index vzrostl o 6 %, vláda smí zvyšovat. -/
theorem happy_zvyseni_sest_procent :
    Kroky.podminkaZvyseni 10600 = true := by decide +kernel

/-- Failing: index vzrostl jen o 4 %, zvýšení nejde. -/
theorem failing_zvyseni_ctyri_procenta :
    Kroky.podminkaZvyseni 10400 = false := by decide +kernel

/-- Výklad: index 106 %, částka 1 310 Kč. Doslovně je strop 530 Kč, při pětinásobku růstu
393 Kč. -/
theorem vyklad_petinasobek_indexu :
    Kroky.maxZvyseni true 1310 10600 = 530 ∧ Kroky.maxZvyseni false 1310 10600 = 393 := by
  decide +kernel

/-- Happy: předchozí rozhodné období skončilo v září 2025, nové začíná v říjnu 2025. Nařízení
účinné od dubna 2027 má rozhodné období do ledna 2027. -/
theorem happy_rozhodne_obdobi :
    Kroky.zacatekRozhodnehoObdobi (some (mesic 2025 9)) = some (mesic 2025 10) ∧
    Kroky.konecRozhodnehoObdobi (mesic 2027 4) = mesic 2027 1 := by decide +kernel

/-- Failing: při prvním zvýšení žádné předchozí rozhodné období není a začátek nelze určit. -/
theorem failing_prvni_rozhodne_obdobi :
    Kroky.zacatekRozhodnehoObdobi none = none := by decide +kernel

/-- Happy: energetický paušál jednočlenné domácnosti je 2 300 Kč. -/
theorem happy_energeticky_pausal :
    Kroky.energetickyPausal .jedna = 2300 := by decide +kernel

/-- Výklad: doslovně odstavec 1 částky nemá a zranitelná domácnost nedostane nic navíc.
Podle smyslu má jednočlenná zranitelná domácnost 3 220 Kč. -/
theorem vyklad_energeticky_zranitelni_odkaz :
    Kroky.energetickyPausalZranitelni true .jedna = none ∧
    Kroky.energetickyPausalZranitelni false .jedna = some 3220 := by decide +kernel

/-- Happy: úprava vyhlášená v úterý 15. 12. 2026 platí od 1. 1. 2027. -/
theorem happy_ucinnost_upravy :
    Kroky.ucinnostUpravy (den 2026 12 15) = den 2027 1 1 := by decide +kernel

/-- Failing: odhad navýšení je 200 Kč, úprava o 300 Kč jde nad jeho rozsah. -/
theorem failing_uprava_nad_odhad :
    Kroky.upravaVRozsahu 2300 200 2600 = false := by decide +kernel

end Pravo.DavkaPomoci.Kus09
