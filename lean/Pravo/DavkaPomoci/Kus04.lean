import Pravo.Spravni.Kroky

-- Pravidla § 10 až 13 zákona 151/2025 Sb. o tom, kdo patří do domácnosti. Každá definice
-- v jmenném prostoru Kroky odpovídá jednomu step.. v popisu kus04.flowbiz.

namespace Pravo.DavkaPomoci.Kus04
open Pravo.Spravni

/-- Který z rodičů. -/
inductive Rodic where
  | matka
  | otec
deriving DecidableEq, Repr

/-- Druhý z rodičů. -/
def Rodic.druhy : Rodic → Rodic
  | .matka => .otec
  | .otec => .matka

/-- Důvod, proč osoba podle § 11 odst. 2 nemusí být členem domácnosti. -/
inductive Duvod11 where
  /-- Dítě v plném přímém zaopatření ústavu nebo zařízení. -/
  | zarizeni
  /-- Vazba, zabezpečovací detence, výkon trestu nebo ústavní ochranné léčení. -/
  | omezeniSvobody
deriving DecidableEq, Repr

/-- Na jakém základě je dítě v zařízení pro péči o děti. -/
inductive ZakladPobytu where
  | rozhodnutiOrganu
  | dohodaSRodicem
  /-- Smlouvu se zařízením uzavřelo dítě samo. -/
  | smlouvaDitete
deriving DecidableEq, Repr

/-- První den měsíce, který je `k` měsíců po měsíci dne `n`. -/
def prvniDenMesicePo (n k : Nat) : Nat :=
  let x := zCisla n
  let t := x.m - 1 + k
  den (x.r + t / 12) (t % 12 + 1) 1

namespace Kroky

/-- § 10 odst. 3 písm. a): dítě svěřené do péče jednoho rodiče není členem domácnosti
druhého rodiče, i když u něj ve skutečnosti bydlí. -/
def clenemURodiceSverene (svereno rodic : Rodic) (skutecneBydli : Bool) : Bool :=
  let _ := skutecneBydli
  svereno == rodic

/-- § 10 odst. 3 písm. b): při společné nebo střídavé péči rozhoduje souhlasné prohlášení,
bez něj se rodiče střídají po třech kalendářních měsících. Kterým rodičem se začíná, zákon
neříká, proto je to parametr `prvni`. Měsíce se počítají od nuly. -/
def domacnostStridave (prohlaseni : Option Rodic) (prvni : Rodic) (mesic : Nat) : Rodic :=
  match prohlaseni with
  | some r => r
  | none => if (mesic / 3) % 2 == 0 then prvni else prvni.druhy

/-- § 10 odst. 3 písm. b): první den, kdy lze souhlasné prohlášení změnit, když se tři
měsíce počítají ode dne prohlášení. -/
def zmenaProhlaseniOdData (prohlaseni : Nat) : Nat := pridejMesice prohlaseni 3

/-- § 10 odst. 3 písm. b): první den, kdy lze souhlasné prohlášení změnit, když se počítají
tři celé kalendářní měsíce po měsíci prohlášení. -/
def zmenaProhlaseniCeleMesice (prohlaseni : Nat) : Nat := prvniDenMesicePo prohlaseni 4

/-- § 10 odst. 2 písm. d) a odst. 6 věta druhá: zletilé dítě bydlící s rodičem se s ním
posuzuje, jen když s ním hradí náklady nebo nemá vlastní domácnost s manželem. Osamělý rodič
s dítětem se s ním posuzuje vždy. -/
def posuzujeSeSRodicem (osamelyRodic hradiSpolecne : Bool) : Bool :=
  osamelyRodic || hradiSpolecne

/-- § 11 odst. 1 a odst. 2 písm. a): dítě v zařízení vypadne z domácnosti rodičů jen při
plném přímém zaopatření na základě rozhodnutí orgánu nebo dohody s rodičem. Nezletilé dítě,
které není nezaopatřené a smlouvu uzavřelo samo, tvoří jednočlennou domácnost. -/
def ditevZarizeniMimoDomacnostRodicu (nezaopatrene plneZaopatreni : Bool) (zaklad : ZakladPobytu) : Bool :=
  match zaklad with
  | .smlouvaDitete => !nezaopatrene
  | _ => plneZaopatreni

/-- § 11 odst. 3: osoba podle odstavce 2 přestane být členem domácnosti prvním dnem
druhého měsíce po měsíci, ve kterém skutečnost nastala. -/
def konecClenstvi (udalost : Nat) : Nat := prvniDenMesicePo udalost 2

/-- § 11 odst. 2 a 3: je osoba v daný den ještě členem domácnosti. -/
def clenDomacnosti (udalost : Option (Duvod11 × Nat)) (dotaz : Nat) : Bool :=
  match udalost with
  | none => true
  | some (_, u) => dotaz < konecClenstvi u

end Kroky

open Kroky

/-- Happy: otec nastoupí do vazby 10. 3. 2027, za člena domácnosti se nepovažuje od 1. 5. 2027. -/
theorem happy_vazba_konec_clenstvi :
    clenDomacnosti (some (.omezeniSvobody, den 2027 3 10)) (den 2027 5 1) = false := by decide +kernel

/-- Failing: 30. 4. 2027 se otec ve vazbě pořád počítá do domácnosti. -/
theorem failing_vazba_jeste_clen :
    clenDomacnosti (some (.omezeniSvobody, den 2027 3 10)) (den 2027 4 30) = true := by decide +kernel

/-- Happy: přes konec roku, nástup 5. 12. 2026 znamená konec členství 1. 2. 2027. -/
theorem happy_konec_clenstvi_pres_rok :
    konecClenstvi (den 2026 12 5) = den 2027 2 1 := by decide +kernel

/-- Výklad: bez prohlášení je dítě v lednu u matky, nebo u otce, podle toho, kdo je „první“. -/
theorem vyklad_stridava_pece_kdo_prvni :
    domacnostStridave none .matka 0 = .matka ∧ domacnostStridave none .otec 0 = .otec := by decide +kernel

/-- Happy: se souhlasným prohlášením je dítě po celou dobu u určeného rodiče. -/
theorem happy_stridava_pece_prohlaseni :
    domacnostStridave (some .otec) .matka 4 = .otec := by decide +kernel

/-- Výklad: prohlášení z 15. 1. 2027 jde změnit od 15. 4. 2027, nebo až od 1. 5. 2027. -/
theorem vyklad_zmena_prohlaseni :
    zmenaProhlaseniOdData (den 2027 1 15) = den 2027 4 15 ∧
    zmenaProhlaseniCeleMesice (den 2027 1 15) = den 2027 5 1 := by decide +kernel

/-- Failing: otec, u kterého dítě skutečně bydlí, ho nemůže počítat do domácnosti, když je
soudem svěřené matce. -/
theorem failing_svereno_matce_bydli_u_otce :
    clenemURodiceSverene .matka .otec true = false := by decide +kernel

/-- Failing: osamělá matka, která s prarodiči nehradí náklady, se s nimi posuzuje, vdaná
matka ve stejné situaci ne. -/
theorem failing_osamely_rodic_vzdy_s_prarodici :
    posuzujeSeSRodicem true false = true ∧ posuzujeSeSRodicem false false = false := by decide +kernel

/-- Failing: nezaopatřené dítě, které samo uzavřelo smlouvu se zařízením, z domácnosti rodičů
nevypadne. -/
theorem failing_dite_smlouva_zarizeni :
    ditevZarizeniMimoDomacnostRodicu true true .smlouvaDitete = false := by decide +kernel

/-- Happy: dítě umístěné rozhodnutím soudu do plného zaopatření není členem domácnosti. -/
theorem happy_dite_rozhodnuti_zarizeni :
    ditevZarizeniMimoDomacnostRodicu true true .rozhodnutiOrganu = true := by decide +kernel

end Pravo.DavkaPomoci.Kus04
