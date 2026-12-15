import Pravo.Spravni.Kroky

-- Kus 31 správního řádu (500/2004 Sb.): nadřízený správní orgán podle § 178, přechodná
-- ustanovení § 179 až § 182, zrušení starého správního řádu (§ 183) a účinnost (§ 184).
-- Každá definice v jmenném prostoru Kroky odpovídá jednomu step.. v popisu kus31.flowbiz.

namespace Pravo.Spravni.Kus31
open Pravo.Spravni

/-- Správní orgány a osoby, mezi kterými § 178 určuje vztah nadřízenosti. -/
inductive Organ where
  /-- Orgán obce. -/
  | organObce
  /-- Orgán kraje, `samostatna` říká, zda jde o řízení v samostatné působnosti. -/
  | organKraje (samostatna : Bool)
  /-- Jiná veřejnoprávní korporace, `dozor` říká, zda je určen orgán pověřený dozorem. -/
  | jinaKorporace (dozor : Bool)
  /-- Osoba pověřená výkonem veřejné správy, `odvolaci` říká, zda zvláštní zákon určil odvolací orgán. -/
  | poverenaOsoba (odvolaci : Bool)
  /-- Ministerstvo, `vyhrada` říká, zda si konkrétní pravomoc vyhradil ministr. -/
  | ministerstvo (vyhrada : Bool)
  /-- Jiný ústřední správní úřad než ministerstvo. -/
  | jinyUstredniUrad
  | krajskyUrad
  | ministerstvoVnitra
  | vecneUstredniUrad
  | dozorovyOrgan
  | odvolaciOrgan
  | poverujiciOrgan
  | statniTajemnik
  | ministr
  /-- Vedoucí jiného ústředního správního úřadu než ministerstva. -/
  | vedouciJinehoUradu
  /-- Orgán, který určuje zvláštní zákon. -/
  | podleZvlastnihoZakona
deriving DecidableEq, Repr

/-- Podle kterého předpisu se postupuje. -/
inductive Predpis where
  /-- Dosavadní předpisy, hlavně zákon č. 71/1967 Sb. -/
  | dosavadni
  /-- Zákon č. 500/2004 Sb. -/
  | novy
deriving DecidableEq, Repr

namespace Kroky

/-- § 184: zákon nabývá účinnosti dnem 1. ledna 2006. -/
def ucinnost : Nat := den 2006 1 1

/-- § 178 odst. 1: nadřízený je orgán určený zvláštním zákonem, jinak orgán, který rozhoduje
o odvolání, popřípadě vykonává dozor. -/
def nadrizenyObecny (zvlastni odvolaci dozor : Option Organ) : Option Organ :=
  match zvlastni, odvolaci with
  | some z, _ => some z
  | none, some o => some o
  | none, none => dozor

/-- § 178 odst. 2: nadřízený orgán pro vyjmenované druhy orgánů. Vedoucím ministerstva je
ministr, proto nadřízeným státního tajemníka i ministra je ministr. -/
def nadrizenyZvlastni : Organ → Option Organ
  | .organObce => some .krajskyUrad
  | .organKraje true => some .ministerstvoVnitra
  | .organKraje false => some .vecneUstredniUrad
  | .jinaKorporace true => some .dozorovyOrgan
  | .jinaKorporace false => none
  | .poverenaOsoba true => some .odvolaciOrgan
  | .poverenaOsoba false => some .poverujiciOrgan
  | .ministerstvo false => some .statniTajemnik
  | .ministerstvo true => some .ministr
  | .jinyUstredniUrad => some .vedouciJinehoUradu
  | .statniTajemnik => some .ministr
  | .ministr => some .ministr
  | .vedouciJinehoUradu => some .vedouciJinehoUradu
  | _ => none

/-- § 179 odst. 1: řízení zahájené před účinností a do ní pravomocně neskončené se dokončí
podle dosavadních předpisů, stejně jako věc, kterou před účinností vrátil odvolací orgán. -/
def predpisDokonceni (zahajeni : Nat) (pravomocne : Option Nat) : Predpis :=
  if ucinnost ≤ zahajeni then .novy
  else match pravomocne with
    | some p => if p < ucinnost then .novy else .dosavadni
    | none => .dosavadni

/-- § 179 odst. 2: přezkumné řízení, obnova a nové rozhodnutí ve věci pravomocně skončené
před účinností se vedou podle nového zákona včetně lhůt k zahájení. -/
def predpisMimoradne (_pravomocne : Nat) : Predpis := .novy

/-- § 179 odst. 3: výkon rozhodnutí zahájený před účinností se dokončí podle dosavadních předpisů. -/
def predpisVykonu (zahajeniVykonu : Nat) : Predpis :=
  if zahajeniVykonu < ucinnost then .dosavadni else .novy

/-- § 182 odst. 1: ustanovení o nicotnosti se použijí jen na úkony učiněné po účinnosti.
Zda má přednost § 179 odst. 1, podle kterého se staré řízení dokončí podle dosavadních
předpisů, text nerozhoduje, proto je to parametr `prednost179`. -/
def nicotnostPouzitelna (prednost179 : Bool) (zahajeni : Nat) (pravomocne : Option Nat)
    (ukon : Nat) : Bool :=
  if prednost179 && predpisDokonceni zahajeni pravomocne == .dosavadni then false
  else ucinnost ≤ ukon

/-- § 182 odst. 2: vznik veřejnoprávní smlouvy a nároky vzniklé před účinností se posuzují
podle dosavadních předpisů, jinak se smlouva řídí novým zákonem. -/
def predpisSmlouvy (vznikNaroku : Nat) : Predpis :=
  if vznikNaroku < ucinnost then .dosavadni else .novy

end Kroky

open Kroky

/-- Happy: nadřízeným orgánu obce je krajský úřad. -/
theorem happy_obec_krajsky_urad :
    nadrizenyZvlastni .organObce = some .krajskyUrad := by decide +kernel

/-- Happy: v samostatné působnosti kraje je nadřízeným Ministerstvo vnitra. -/
theorem happy_kraj_samostatna_mv :
    nadrizenyZvlastni (.organKraje true) = some .ministerstvoVnitra := by decide +kernel

/-- Happy: když zvláštní zákon nadřízený orgán určí, rozhoduje on, ne odvolací orgán. -/
theorem happy_zvlastni_zakon_ma_prednost :
    nadrizenyObecny (some .podleZvlastnihoZakona) (some .odvolaciOrgan) none
      = some .podleZvlastnihoZakona := by decide +kernel

/-- Happy: pověřená osoba bez určeného odvolacího orgánu má nad sebou orgán, který ji pověřil. -/
theorem happy_poverena_osoba_poverujici :
    nadrizenyZvlastni (.poverenaOsoba false) = some .poverujiciOrgan := by decide +kernel

/-- Failing: korporace, nad kterou nikdo není pověřen dozorem, nadřízený orgán nemá. -/
theorem failing_korporace_bez_dozoru :
    nadrizenyZvlastni (.jinaKorporace false) = none := by decide +kernel

/-- Výklad: nadřízeným ministra je vedoucí ministerstva, tedy ministr sám. -/
theorem vyklad_ministr_sam_sobe_nadrizeny :
    nadrizenyZvlastni .ministr = some .ministr := by decide +kernel

/-- Výklad: nadřízeným vedoucího jiného ústředního úřadu je vedoucí téhož úřadu, tedy on sám. -/
theorem vyklad_vedouci_sam_sobe_nadrizeny :
    nadrizenyZvlastni .vedouciJinehoUradu = some .vedouciJinehoUradu := by decide +kernel

/-- Happy: řízení zahájené 3. 10. 2005 a neskončené do Nového roku se dokončí podle starého řádu. -/
theorem happy_rizeni_2005_dosavadni :
    predpisDokonceni (den 2005 10 3) none = .dosavadni := by decide +kernel

/-- Happy: řízení zahájené 2. 1. 2006 už běží podle nového zákona. -/
theorem happy_rizeni_2006_novy :
    predpisDokonceni (den 2006 1 2) none = .novy := by decide +kernel

/-- Happy: obnova řízení skončeného pravomocně v roce 2004 se vede podle nového zákona. -/
theorem happy_obnova_stare_veci_novy :
    predpisMimoradne (den 2004 6 1) = .novy := by decide +kernel

/-- Failing: exekuce zahájená 15. 12. 2005 nový zákon nepoužije. -/
theorem failing_vykon_2005_dosavadni :
    predpisVykonu (den 2005 12 15) = .dosavadni := by decide +kernel

/-- Failing: úkon učiněný 20. 12. 2005 nelze posoudit jako nicotný podle nového zákona. -/
theorem failing_nicotnost_ukon_2005 :
    nicotnostPouzitelna false (den 2005 9 1) none (den 2005 12 20) = false := by decide +kernel

/-- Výklad A: řízení zahájené 1. 9. 2005, rozhodnutí vydané 2. 3. 2006. Má-li přednost
§ 179 odst. 1, nicotnost podle nového zákona se nepoužije. -/
theorem vyklad_nicotnost_stare_rizeni_prednost_179 :
    nicotnostPouzitelna true (den 2005 9 1) none (den 2006 3 2) = false := by decide +kernel

/-- Výklad B: tatáž fakta, má-li přednost § 182 odst. 1, nicotnost se použije. -/
theorem vyklad_nicotnost_stare_rizeni_prednost_182 :
    nicotnostPouzitelna false (den 2005 9 1) none (den 2006 3 2) = true := by decide +kernel

/-- Happy: nárok ze smlouvy vzniklý v březnu 2006 se posuzuje podle nového zákona. -/
theorem happy_smlouva_narok_2006 :
    predpisSmlouvy (den 2006 3 1) = .novy := by decide +kernel

end Pravo.Spravni.Kus31
