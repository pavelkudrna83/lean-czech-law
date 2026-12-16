import Pravo.Spravni.Kroky

-- Složka na bydlení a požadavky na byt podle § 19 a § 20 zákona 151/2025 Sb. Každá definice
-- v namespace Kroky odpovídá jednomu step.. v popisu FlowBizSpec. Částky jsou v korunách,
-- určená část se počítá v desetinách koruny, aby výpočet zůstal přesný.

namespace Pravo.DavkaPomoci.Kus06b
open Pravo.Spravni

namespace Kroky

/-- § 19 odst. 2 a 3: určená část rozhodného příjmu v desetinách koruny. Základ je 0,30 příjmu,
a přesahuje-li příjem dvojnásobek životního minima, přičte se 0,1 z toho, o kolik ho přesahuje. -/
def urcenaCast10 (prijem zivotniMinimum : Nat) : Nat :=
  3 * prijem + (if prijem > 2 * zivotniMinimum then prijem - 2 * zivotniMinimum else 0)

/-- § 19 odst. 1 písm. b): náklady na bydlení přesahují určenou část rozhodného příjmu a určená
část není vyšší než rozhodné náklady na bydlení. -/
def nakladyPrevysuji (prijem zivotniMinimum naklady rozhodneNaklady : Nat) : Bool :=
  let u := urcenaCast10 prijem zivotniMinimum
  u < 10 * naklady && u ≤ 10 * rozhodneNaklady

/-- Stav bytu podle požadavků § 20 písm. a) až j). -/
structure Byt where
  zkolaudovan : Bool
  uzamykatelny : Bool
  obytnaMistnost : Bool
  zachodKoupelna : Bool
  prostorNaVareni : Bool
  pitnaVoda : Bool
  elektrina : Bool
  vetraniVytapeni : Bool
  bezZavad : Bool
  protiepidemicka : Bool
deriving DecidableEq, Repr

/-- § 20: byt splňuje požadavky, jen když platí všechna písmena a) až j). -/
def bytSplnuje (b : Byt) : Bool :=
  b.zkolaudovan && b.uzamykatelny && b.obytnaMistnost && b.zachodKoupelna &&
  b.prostorNaVareni && b.pitnaVoda && b.elektrina && b.vetraniVytapeni &&
  b.bezZavad && b.protiepidemicka

/-- Kde domácnost bydlí. Podmínky pro jiný prostor k bydlení stanoví § 22, který v tomto kusu
není, proto je jeho splnění parametr. -/
inductive Prostor where
  | byt (b : Byt)
  | jiny (splnuje22 : Bool)
deriving DecidableEq, Repr

/-- § 19 odst. 1 písm. c): byt splňuje § 20, jiný prostor § 22. -/
def prostorSplnuje : Prostor → Bool
  | .byt b => bytSplnuje b
  | .jiny s => s

/-- § 19 odst. 1: složka na bydlení je součástí dávky, když domácnost má právní titul, náklady
převyšují určenou část příjmu a prostor splňuje § 20 nebo § 22. -/
def slozkaNaBydleni (titul : Bool) (prijem zivotniMinimum naklady rozhodneNaklady : Nat)
    (prostor : Prostor) : Bool :=
  titul && nakladyPrevysuji prijem zivotniMinimum naklady rozhodneNaklady && prostorSplnuje prostor

/-- Dvě čtení § 20 ve vztahu k § 19 odst. 1 písm. c). -/
inductive Vyklad where
  /-- Úvodní věta § 20 doslova: nevyhovující byt brání nároku na celou dávku. -/
  | celaDavka
  /-- Podle § 19 odst. 1 písm. c): nevyhovující byt vyřadí jen složku na bydlení. -/
  | jenSlozka
deriving DecidableEq, Repr

/-- § 20 úvodní věta: vznik a trvání nároku na dávku podle zvoleného výkladu. Parametr
`ostatniPodminky` shrnuje podmínky nároku mimo tento kus. -/
def narokNaDavku (v : Vyklad) (prostor : Prostor) (ostatniPodminky : Bool) : Bool :=
  match v, prostor with
  | .celaDavka, .byt b => ostatniPodminky && bytSplnuje b
  | _, _ => ostatniPodminky

end Kroky

open Kroky

/-- Byt, který splňuje všechny požadavky § 20. -/
def bytVPoradku : Byt := ⟨true, true, true, true, true, true, true, true, true, true⟩

/-- Pronajatý byt, který vlastník nikdy nezkolaudoval jako byt. -/
def bytNezkolaudovany : Byt := { bytVPoradku with zkolaudovan := false }

/-- Byt odpojený od elektřiny. -/
def bytBezElektriny : Byt := { bytVPoradku with elektrina := false }

/-- Happy: příjem 20 000 Kč, životní minimum 9 000 Kč, určená část je 6 000 + 200 = 6 200 Kč. -/
theorem happy_urcena_cast_nad_dvojnasobkem :
    urcenaCast10 20000 9000 = 62000 := by decide +kernel

/-- Happy: příjem 15 000 Kč je pod dvojnásobkem životního minima, určená část je 4 500 Kč. -/
theorem happy_urcena_cast_pod_dvojnasobkem :
    urcenaCast10 15000 9000 = 45000 := by decide +kernel

/-- Happy: titul, náklady 9 000 Kč nad určenou částí 6 200 Kč, rozhodné náklady 8 000 Kč, byt v pořádku. -/
theorem happy_slozka_na_bydleni :
    slozkaNaBydleni true 20000 9000 9000 8000 (.byt bytVPoradku) = true := by decide +kernel

/-- Failing: náklady 6 000 Kč nepřesahují určenou část 6 200 Kč. -/
theorem failing_naklady_pod_urcenou_casti :
    slozkaNaBydleni true 20000 9000 6000 8000 (.byt bytVPoradku) = false := by decide +kernel

/-- Failing: skutečné náklady jsou vysoké, ale rozhodné náklady 6 000 Kč jsou pod určenou částí. -/
theorem failing_rozhodne_naklady_pod_urcenou_casti :
    slozkaNaBydleni true 20000 9000 9000 6000 (.byt bytVPoradku) = false := by decide +kernel

/-- Failing: bez právního titulu složka není. -/
theorem failing_bez_titulu :
    slozkaNaBydleni false 20000 9000 9000 8000 (.byt bytVPoradku) = false := by decide +kernel

/-- Failing: nájemník s platnou smlouvou a placeným nájmem přijde o složku, protože vlastník
byt nezkolaudoval. Nic jiného se nezměnilo. -/
theorem failing_byt_nezkolaudovan_najemnik :
    slozkaNaBydleni true 20000 9000 9000 8000 (.byt bytNezkolaudovany) = false := by decide +kernel

/-- Failing: domácnost odpojená od elektřiny pro dluh ztratí složku na bydlení právě ve chvíli,
kdy na splacení dluhu nemá. -/
theorem failing_odpojena_elektrina :
    slozkaNaBydleni true 20000 9000 9000 8000 (.byt bytBezElektriny) = false := by decide +kernel

/-- Výklad: v nezkolaudovaném bytě podle úvodní věty § 20 nevznikne nárok na celou dávku. -/
theorem vyklad_cela_davka_ztracena :
    narokNaDavku .celaDavka (.byt bytNezkolaudovany) true = false := by decide +kernel

/-- Výklad: podle § 19 odst. 1 písm. c) přijde domácnost jen o složku na bydlení a dávka trvá. -/
theorem vyklad_jen_slozka_ztracena :
    narokNaDavku .jenSlozka (.byt bytNezkolaudovany) true = true := by decide +kernel

/-- Výklad: oba výklady dávají pro stejný byt opačný výsledek. -/
theorem vyklad_vyklady_se_lisi :
    narokNaDavku .celaDavka (.byt bytNezkolaudovany) true ≠
      narokNaDavku .jenSlozka (.byt bytNezkolaudovany) true := by decide +kernel

end Pravo.DavkaPomoci.Kus06b
