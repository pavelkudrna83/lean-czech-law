import Pravo.Spravni.Kroky

-- § 67 zákona 151/2025 Sb.: posuzování neodůvodnitelné zátěže systému u občanů EU
-- a jejich rodinných příslušníků. Každá definice v Kroky odpovídá jednomu step.. v popisu.

namespace Pravo.DavkaPomoci.Kus16
open Pravo.Spravni

/-- Vzdělání podle § 67 odst. 5 písm. c). -/
inductive Vzdelani where
  | bez
  | stredni
  | vyssiOdborne
  | vysokoskolske
deriving DecidableEq, Repr

/-- Ke kterému dni se posuzuje šestiměsíční ochrana podle § 67 odst. 3 písm. g) a h). -/
inductive Okamzik where
  | podani
  | rozhodnuti
deriving DecidableEq, Repr

/-- Jak číst „o 10 %“ v § 67 odst. 5 písm. e). -/
inductive Procenta where
  /-- Míra v okrese je vyšší než 110 % průměru. -/
  | relativni
  /-- Míra v okrese je vyšší než průměr plus 10 procentních bodů. -/
  | procentniBody
deriving DecidableEq, Repr

/-- Důvody podle § 67 odst. 3 písm. a) až f) a i), které nemají časové omezení. -/
structure Vyjimky where
  nemocenske : Bool
  osvcDuchodove : Bool
  pravoEU : Bool
  drivejsiPojisteni : Bool
  neschopnost : Bool
  uchazecPoRoce : Bool
  odbornaPriprava : Bool
deriving DecidableEq, Repr

namespace Kroky

/-- § 67 odst. 1 a 2: zátěž se posuzuje u občana jiného státu EU, jeho rodinného příslušníka
nebo člena domácnosti takové osoby, je-li hlášen k pobytu déle než 3 měsíce a nemá trvalý pobyt. -/
def posuzujeSe (obcanEUNeboRodina clenDomacnosti trvaly : Bool) (hlasenOd podani : Nat) : Bool :=
  (obcanEUNeboRodina || clenDomacnosti) && pridejMesice hlasenOd 3 < podani && !trvaly

/-- § 67 odst. 3 písm. g) a h): uchazeč je chráněn jen šest měsíců od vzetí do evidence. -/
def chranenUchazec (vzeti kdy : Nat) : Bool :=
  vzeti ≤ kdy && kdy < pridejMesice vzeti 6

/-- § 67 odst. 3 písm. g) a h): den, ke kterému se ochrana posuzuje. Text ho neurčuje. -/
def denPosouzeni : Okamzik → Nat → Nat → Nat
  | .podani, p, _ => p
  | .rozhodnuti, _, r => r

/-- § 67 odst. 3: osoba se nepovažuje za neodůvodnitelnou zátěž, splní-li některý důvod. -/
def nepovazujeSe (v : Vyjimky) (vzetiGH : Option Nat) (kdy : Nat) : Bool :=
  v.nemocenske || v.osvcDuchodove || v.pravoEU || v.drivejsiPojisteni || v.neschopnost ||
  v.uchazecPoRoce || v.odbornaPriprava ||
  (match vzetiGH with
   | some z => chranenUchazec z kdy
   | none => false)

/-- § 67 odst. 5 písm. a): body za délku hlášeného pobytu v měsících. Přesně 3 a 6 let
patří podle textu do dvou pásem, parametr `nahoru` volí vyšší pásmo. -/
def bodyPobyt (nahoru : Bool) (mesice : Nat) : Nat :=
  if mesice ≥ 96 then 8
  else if mesice > 72 || (nahoru && mesice == 72) then 6
  else if mesice > 36 || (nahoru && mesice == 36) then 4
  else if mesice ≥ 12 then 2
  else 0

/-- § 67 odst. 5 písm. b): body za měsíce pojištění nebo přípravy. Nad 60 měsíců text
pásmo nemá, parametr `strop` dává 16 bodů, bez něj 0. -/
def bodyPojisteni (strop : Bool) (m : Nat) : Nat :=
  if m > 60 then (if strop then 16 else 0)
  else if m ≥ 49 then 16
  else if m ≥ 37 then 12
  else if m ≥ 25 then 8
  else if m ≥ 12 then 4
  else 0

/-- § 67 odst. 4 písm. b) a c) a odst. 5 písm. b): doba pojištění a doba přípravy mají jednu
stupnici. Parametr `secist` sečte měsíce, bez něj se boduje každá doba zvlášť. -/
def bodyPojisteniAPriprava (secist strop : Bool) (pojisteni priprava : Nat) : Nat :=
  if secist then bodyPojisteni strop (pojisteni + priprava)
  else bodyPojisteni strop pojisteni + bodyPojisteni strop priprava

/-- § 67 odst. 5 písm. c): body za vzdělání. -/
def bodyVzdelani : Vzdelani → Nat
  | .bez => 0
  | .stredni => 2
  | .vyssiOdborne => 4
  | .vysokoskolske => 6

/-- § 67 odst. 5 písm. d): 4 body, když by osobě nebyla věnována zvýšená péče. -/
def bodyPece (zvysenaPece : Bool) : Nat := if zvysenaPece then 0 else 4

/-- § 67 odst. 5 písm. e) bod 1: míra v okrese přesáhla průměr o více než 10 %. -/
def nadDeset : Procenta → Nat → Nat → Bool
  | .relativni, o, p => o * 10 > p * 11
  | .procentniBody, o, p => o > p + 1000

/-- § 67 odst. 5 písm. e) body 1 a 2: míra přesáhla průměr přesně o 10 %. -/
def presneDeset : Procenta → Nat → Nat → Bool
  | .relativni, o, p => o * 10 == p * 11
  | .procentniBody, o, p => o == p + 1000

/-- § 67 odst. 5 písm. e): body podle míry nezaměstnanosti v okrese a v ČR v setinách
procenta. `none` znamená, že hodnota nespadá do žádného bodu. -/
def bodyNezamestnanost (v : Procenta) (okres prumer : Nat) : Option Nat :=
  if nadDeset v okres prumer then some 0
  else if presneDeset v okres prumer then none
  else if okres > prumer then some 2
  else if 2 * okres > prumer then some 4
  else if 2 * okres < prumer then some 6
  else none

/-- § 67 odst. 5: součet bodů podle písmen a) až e). -/
def bodyCelkem (a b c d : Nat) (e : Option Nat) : Option Nat :=
  e.map (fun x => a + b + c + d + x)

end Kroky

open Kroky

/-- Žádný důvod podle § 67 odst. 3 bez časového omezení. -/
def zadna : Vyjimky := ⟨false, false, false, false, false, false, false⟩

/-- Happy: občan EU hlášený od 1. 6. 2026 žádá 1. 12. 2026, zátěž se posuzuje. -/
theorem happy_posuzuje_se_obcan_eu :
    posuzujeSe true false false (den 2026 6 1) (den 2026 12 1) = true := by decide +kernel

/-- Failing: hlášený od 1. 10. 2026 žádá 1. 12. 2026, pobyt není delší než 3 měsíce. -/
theorem failing_kratky_pobyt :
    posuzujeSe true false false (den 2026 10 1) (den 2026 12 1) = false := by decide +kernel

/-- Failing: s trvalým pobytem se zátěž neposuzuje. -/
theorem failing_trvaly_pobyt :
    posuzujeSe true false true (den 2020 1 1) (den 2026 12 1) = false := by decide +kernel

/-- Happy: zaměstnanec účastný nemocenského pojištění není neodůvodnitelnou zátěží. -/
theorem happy_nemocenske_pojisteni :
    nepovazujeSe { zadna with nemocenske := true } none (den 2026 12 1) = true := by decide +kernel

/-- Výklad: v evidenci od 1. 7. 2026, žádost 1. 12. 2026, rozhodnutí 20. 1. 2027.
Ke dni žádosti je chráněn, ke dni rozhodnutí už ne. -/
theorem vyklad_sest_mesicu_podani_nebo_rozhodnuti :
    nepovazujeSe zadna (some (den 2026 7 1))
        (denPosouzeni .podani (den 2026 12 1) (den 2027 1 20)) = true ∧
    nepovazujeSe zadna (some (den 2026 7 1))
        (denPosouzeni .rozhodnuti (den 2026 12 1) (den 2027 1 20)) = false := by decide +kernel

/-- Výklad: pobyt přesně 3 roky dá 2, nebo 4 body. -/
theorem vyklad_presne_tri_roky :
    bodyPobyt false 36 = 2 ∧ bodyPobyt true 36 = 4 := by decide +kernel

/-- Výklad: pobyt přesně 6 let dá 4, nebo 6 bodů. -/
theorem vyklad_presne_sest_let :
    bodyPobyt false 72 = 4 ∧ bodyPobyt true 72 = 6 := by decide +kernel

/-- Výklad: 60 měsíců pojištění dá 16 bodů, 61 měsíců podle doslovného znění 0 bodů. -/
theorem vyklad_nad_60_mesicu :
    bodyPojisteni false 60 = 16 ∧ bodyPojisteni false 61 = 0 ∧
    bodyPojisteni true 61 = 16 := by decide +kernel

/-- Výklad: 11 měsíců práce a 11 měsíců studia dá po sečtení 4 body, zvlášť 0 bodů. -/
theorem vyklad_prace_a_studium :
    bodyPojisteniAPriprava true false 11 11 = 4 ∧
    bodyPojisteniAPriprava false false 11 11 = 0 := by decide +kernel

/-- Výklad: průměr 4,00 %, okres 4,50 %. Relativně je to o 12,5 % víc a 0 bodů,
v procentních bodech o 0,5 bodu víc a 2 body. -/
theorem vyklad_deset_procent :
    bodyNezamestnanost .relativni 450 400 = some 0 ∧
    bodyNezamestnanost .procentniBody 450 400 = some 2 := by decide +kernel

/-- Failing: okres přesně na polovině průměru (2,00 % proti 4,00 %) nespadá do žádného bodu. -/
theorem failing_presne_polovina :
    bodyNezamestnanost .relativni 200 400 = none ∧
    bodyNezamestnanost .procentniBody 200 400 = none := by decide +kernel

/-- Failing: okres přesně o 10 % nad průměrem (4,40 % proti 4,00 %) nespadá do žádného bodu. -/
theorem failing_presne_deset_procent :
    bodyNezamestnanost .relativni 440 400 = none := by decide +kernel

/-- Happy: 5 let pobytu, 30 měsíců práce, střední vzdělání, bez zvýšené péče, okres 3,00 %
proti průměru 4,00 % dá 4 + 8 + 2 + 4 + 4 = 22 bodů. -/
theorem happy_body_celkem :
    bodyCelkem (bodyPobyt false 60) (bodyPojisteniAPriprava true false 30 0)
      (bodyVzdelani .stredni) (bodyPece false)
      (bodyNezamestnanost .relativni 300 400) = some 22 := by decide +kernel

end Pravo.DavkaPomoci.Kus16
