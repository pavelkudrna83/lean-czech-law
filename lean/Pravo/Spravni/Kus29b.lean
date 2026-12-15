import Pravo.Spravni.Kroky

-- Pravidla § 168 až 171 správního řádu (500/2004 Sb.): účinnost veřejnoprávní smlouvy vůči
-- třetí osobě, příslušnost k rozhodnutí sporu ze smlouvy a vyloučení odvolání. Každá definice
-- v jmenném prostoru Kroky odpovídá jednomu step.. v popisu verejnopravni-smlouva.flowbiz.

namespace Pravo.Spravni.Kus29b
open Pravo.Spravni

/-- Druh veřejnoprávní smlouvy podle paragrafu, kterým se řídí. -/
inductive Druh where
  /-- Smlouva mezi subjekty veřejné správy o plnění jejich úkolů (§ 160). -/
  | par160
  /-- Smlouva správního orgánu s osobou, která by byla účastníkem řízení (§ 161). -/
  | par161
  /-- Smlouva mezi osobami, které by byly účastníky řízení, se souhlasem správního orgánu (§ 162). -/
  | par162
deriving DecidableEq, Repr

/-- Kdo je smluvní stranou. -/
inductive Strana where
  | kraj
  /-- Obec s rozšířenou působností. -/
  | obecORP
  /-- Obec, která není obcí s rozšířenou působností. -/
  | obec
  | spravniOrgan
  | osoba
deriving DecidableEq, Repr

/-- Dva způsoby čtení § 169 odst. 1 písm. a) u smlouvy, kde jsou stranami obce různého druhu. -/
inductive Vyklad where
  /-- Písmeno a) platí, jen když jsou všechny strany obce s rozšířenou působností. -/
  | vsechnyORP
  /-- Písmeno a) platí, když je stranou aspoň jedna obec s rozšířenou působností. -/
  | alesponJednaORP
deriving DecidableEq, Repr

/-- Kdo rozhoduje spor z veřejnoprávní smlouvy. -/
inductive Rozhoduje where
  | ministerstvoVnitra
  | krajskyUrad
  | spolecneNadrizeny
  | nadrizenyStrane
  | souhlasici
deriving DecidableEq, Repr

namespace Kroky

/-- § 168 věta první: smlouva, která není podle § 160 a přímo se dotýká práv nebo povinností
třetí osoby, nabývá účinnosti teprve dnem jejího písemného souhlasu. Bez souhlasu nikdy
(`none`). Ostatní smlouvy jsou tady brány jako účinné dnem uzavření. -/
def ucinnost (druh : Druh) (dotykaTreti : Bool) (uzavreni : Nat) (souhlas : Option Nat) : Option Nat :=
  if druh == .par160 || !dotykaTreti then some uzavreni
  else souhlas.map (fun s => max uzavreni s)

/-- § 168 věta druhá: není-li souhlas třetí osoby získán, může správní orgán místo smlouvy
vydat rozhodnutí ve správním řízení. -/
def rozhodnutiMistoSmlouvy (druh : Druh) (dotykaTreti : Bool) (souhlas : Option Nat) : Bool :=
  druh != .par160 && dotykaTreti && souhlas.isNone

/-- § 169 odst. 1: kdo rozhoduje spor z veřejnoprávní smlouvy. U písmene a) je výklad
parametr `v`, protože text nerozhoduje, zda musí být obcemi s rozšířenou působností všechny
strany. `prevzalMV` říká, zda věc podle písmene b) převzalo Ministerstvo vnitra. -/
def rozhoduje (v : Vyklad) (druh : Druh) (strany : List Strana) (prevzalMV : Bool) : Rozhoduje :=
  match druh with
  | .par160 =>
    let orp : Bool :=
      match v with
      | .vsechnyORP => !strany.isEmpty && strany.all (· == .obecORP)
      | .alesponJednaORP => strany.contains .obecORP
    if strany.contains .kraj || orp then .ministerstvoVnitra
    else if !strany.isEmpty && strany.all (· == .obec) then
      (if prevzalMV then .ministerstvoVnitra else .krajskyUrad)
    else .spolecneNadrizeny
  | .par161 => .nadrizenyStrane
  | .par162 => .souhlasici

/-- § 169 odst. 2: proti rozhodnutí sporu nelze podat odvolání ani rozklad, ať rozhoduje kdokoli. -/
def odvolani (_ : Rozhoduje) : Bool := false

end Kroky

open Kroky

/-- Happy: smlouva podle § 161 uzavřená v pondělí 1. 3. 2027, třetí osoba písemně souhlasí
15. 3. 2027, smlouva je účinná od 15. 3. 2027. -/
theorem happy_smlouva_ucinna_dnem_souhlasu :
    ucinnost .par161 true (den 2027 3 1) (some (den 2027 3 15)) = some (den 2027 3 15) := by decide +kernel

/-- Happy: smlouva, která se třetí osoby přímo nedotýká, je účinná bez jejího souhlasu. -/
theorem happy_smlouva_bez_treti_osoby :
    ucinnost .par162 false (den 2027 3 1) none = some (den 2027 3 1) := by decide +kernel

/-- Failing: třetí osoba nesouhlasí, smlouva účinnosti nenabude a správní orgán smí místo ní
vydat rozhodnutí. -/
theorem failing_smlouva_bez_souhlasu :
    ucinnost .par161 true (den 2027 3 1) none = none ∧
    rozhodnutiMistoSmlouvy .par161 true none = true := by decide +kernel

/-- Failing: smlouva podle § 160 mezi dvěma obcemi, která přímo zasahuje do práv třetí osoby,
je účinná dnem uzavření, i když třetí osoba nikdy nesouhlasila. -/
theorem failing_koordinacni_smlouva_bez_souhlasu_treti :
    ucinnost .par160 true (den 2027 3 1) none = some (den 2027 3 1) ∧
    rozhodnutiMistoSmlouvy .par160 true none = false := by decide +kernel

/-- Happy: stranou smlouvy podle § 160 je kraj, spor rozhoduje Ministerstvo vnitra. -/
theorem happy_spor_kraj_ministerstvo :
    rozhoduje .vsechnyORP .par160 [.kraj, .obec] false = .ministerstvoVnitra := by decide +kernel

/-- Happy: stranami jsou dvě obce bez rozšířené působnosti, spor rozhoduje krajský úřad. -/
theorem happy_spor_obce_krajsky_urad :
    rozhoduje .vsechnyORP .par160 [.obec, .obec] false = .krajskyUrad := by decide +kernel

/-- Výklad: smlouva mezi obcí s rozšířenou působností a obyčejnou obcí. Podle jednoho čtení
nespadá pod písmeno a) ani b) a spor rozhoduje společně nadřízený orgán podle písmene c),
podle druhého ho rozhoduje Ministerstvo vnitra. -/
theorem vyklad_smisene_obce :
    rozhoduje .vsechnyORP .par160 [.obecORP, .obec] false = .spolecneNadrizeny ∧
    rozhoduje .alesponJednaORP .par160 [.obecORP, .obec] false = .ministerstvoVnitra := by decide +kernel

/-- Failing: spor z dohody občana s úřadem podle § 161 rozhoduje nadřízený protistrany
a proti jeho rozhodnutí se nelze odvolat. -/
theorem failing_spor_rozhoduje_nadrizeny_protistrany :
    rozhoduje .vsechnyORP .par161 [.spravniOrgan, .osoba] false = .nadrizenyStrane ∧
    odvolani .nadrizenyStrane = false := by decide +kernel

end Pravo.Spravni.Kus29b
