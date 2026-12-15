import Pravo.Spravni.Kroky

-- Obecná ustanovení, základní zásady a příslušnost podle § 1 až 12 správního řádu (500/2004 Sb.).
-- Každá definice v jmenném prostoru Kroky odpovídá jednomu step.. v popisu kus01.flowbiz.
-- Dny jsou pořadová čísla z Kalendar.lean.

namespace Pravo.Spravni.Kus01
open Pravo.Spravni

/-- O jaký úkon správního orgánu jde. -/
inductive Ukon where
  /-- Výkon působnosti v oblasti veřejné správy. -/
  | verejnaSprava
  /-- Občanskoprávní, obchodněprávní nebo pracovněprávní úkon. -/
  | soukromopravni
  /-- Vztah mezi orgány téhož územního samosprávného celku v samostatné působnosti. -/
  | uvnitrCelku
deriving DecidableEq, Repr

/-- Stav organizační složky zahraniční právnické osoby v ČR. -/
inductive Slozka where
  | zadna
  | trva
  | zrusena
deriving DecidableEq, Repr

/-- Čeho se řízení týká, pro určení místní příslušnosti. -/
inductive Predmet where
  /-- Činnost účastníka řízení. -/
  | cinnost
  /-- Nemovitost. -/
  | nemovitost
  /-- Podnikatelská činnost fyzické osoby. -/
  | podnikaniFO
  /-- Fyzická osoba: zda má trvalý pobyt v ČR a zda je znám její poslední pobyt v ČR. -/
  | fyzickaOsoba (trvaly posledniZnamy : Bool)
  /-- Tuzemská právnická osoba. -/
  | pravnickaOsoba
  /-- Zahraniční právnická osoba. -/
  | zahranicniPO (slozka : Slozka)
deriving DecidableEq, Repr

/-- Podle čeho se určí místně příslušný správní orgán. -/
inductive Misto where
  | mistoCinnosti
  | mistoNemovitosti
  | mistoPodnikani
  | trvalyPobyt
  | posledniPobyt
  | sidlo
  | sidloSlozky
  | posledniSidloSlozky
deriving DecidableEq, Repr

/-- Dva výklady § 12 věty druhé. -/
inductive Cteni where
  /-- Souhlas nadřízeného je potřeba k dalšímu postoupení i k vrácení. -/
  | souhlasUObou
  /-- Souhlas nadřízeného je potřeba jen k vrácení. -/
  | souhlasJenUVraceni
deriving DecidableEq, Repr

/-- Co může udělat orgán, kterému bylo podání postoupeno a který se má za nepříslušný. -/
inductive Akce where
  | postoupitDalsimu
  | vratit
deriving DecidableEq, Repr

/-- Nejdřívější záznam (orgán, den prvního úkonu nebo podání žádosti). -/
def nejdrive : List (Nat × Nat) → Option (Nat × Nat)
  | [] => none
  | x :: xs =>
    match nejdrive xs with
    | none => some x
    | some y => if x.2 ≤ y.2 then some x else some y

namespace Kroky

/-- § 1 odst. 1 až 3: správní řád se použije na orgán vykonávající působnost ve veřejné
správě, nestanoví-li zvláštní zákon jiný postup, a ne na soukromoprávní úkony ani na vztahy
mezi orgány téhož celku v samostatné působnosti. -/
def pouzijeSe (verejnaSprava : Bool) (ukon : Ukon) (zvlastniJinak : Bool) : Bool :=
  verejnaSprava && ukon == .verejnaSprava && !zvlastniJinak

/-- § 6 odst. 2: podklad musí dotčená osoba dodat sama jen tehdy, když ho vyžaduje právní
předpis, a ani pak ne, když ho úřad má ve vlastní evidenci a osoba o obstarání požádá. -/
def musiDolozitSam (predpisVyzaduje vedeSam pozadal : Bool) : Bool :=
  predpisVyzaduje && !(vedeSam && pozadal)

/-- § 9: správní řízení je postup směřující k rozhodnutí o právech nebo povinnostech
jmenovitě určené osoby. -/
def jeSpravniRizeni (smerujeKRozhodnuti jmenoviteUrcena : Bool) : Bool :=
  smerujeKRozhodnuti && jmenoviteUrcena

/-- § 11 odst. 1: podle čeho se určí místní příslušnost. `none` znamená, že ji podle
odst. 1 určit nelze a nastupuje odst. 2. -/
def urciMisto : Predmet → Option Misto
  | .cinnost => some .mistoCinnosti
  | .nemovitost => some .mistoNemovitosti
  | .podnikaniFO => some .mistoPodnikani
  | .fyzickaOsoba true _ => some .trvalyPobyt
  | .fyzickaOsoba false true => some .posledniPobyt
  | .fyzickaOsoba false false => none
  | .pravnickaOsoba => some .sidlo
  | .zahranicniPO .trva => some .sidloSlozky
  | .zahranicniPO .zrusena => some .posledniSidloSlozky
  | .zahranicniPO .zadna => none

/-- § 11 odst. 2: z více místně příslušných orgánů provede řízení ten, na kterém se dohodnou,
jinak ten, u něhož byla žádost podána nebo který z moci úřední učinil úkon jako první.
`none` znamená, že příslušnost určí usnesením nadřízený orgán (nebo ústřední úřad). -/
def provede (dohoda : Option Nat) (zahajeni : List (Nat × Nat)) : Option Nat :=
  match dohoda with
  | some o => some o
  | none =>
    match nejdrive zahajeni with
    | none => none
    | some p => if (zahajeni.filter (·.2 == p.2)).length == 1 then some p.1 else none

/-- § 12 věta první: podání došlé orgánu, který není věcně nebo místně příslušný, se
bezodkladně postoupí příslušnému orgánu. -/
def postoupitPovinne (vecne mistne : Bool) : Bool := !(vecne && mistne)

/-- § 12 věta druhá: smí orgán, kterému bylo podání postoupeno, jednat bez souhlasu
nadřízeného? Text připouští dvojí čtení, proto je výklad parametr `c`. -/
def smiJednat (c : Cteni) (a : Akce) (souhlas : Bool) : Bool :=
  match a, c with
  | .vratit, _ => souhlas
  | .postoupitDalsimu, .souhlasUObou => souhlas
  | .postoupitDalsimu, .souhlasJenUVraceni => true

/-- § 12: povinnost uvědomit podatele text ukládá jen u prvního postoupení (věta první).
`poradi` je pořadí postoupení, 1 je první. -/
def uvedomitPodatele (poradi : Nat) : Bool := poradi == 1

end Kroky

open Kroky

/-- Happy: obecní úřad vydává povolení v rámci veřejné správy, správní řád se použije. -/
theorem happy_pouzije_se_verejna_sprava :
    pouzijeSe true .verejnaSprava false = true := by decide +kernel

/-- Failing: pracovněprávní úkon úřadu vůči zaměstnanci pod správní řád nespadá. -/
theorem failing_nepouzije_se_pracovnepravni :
    pouzijeSe true .soukromopravni false = false := by decide +kernel

/-- Failing: když zvláštní zákon stanoví jiný postup, správní řád ustoupí. -/
theorem failing_nepouzije_se_zvlastni_zakon :
    pouzijeSe true .verejnaSprava true = false := by decide +kernel

/-- Happy: řízení o povinnosti jmenovitě určené osoby je správní řízení. -/
theorem happy_spravni_rizeni :
    jeSpravniRizeni true true = true := by decide +kernel

/-- Happy: podklad, který žádný předpis nevyžaduje, osoba dodávat nemusí. -/
theorem happy_podklad_nevyzadovan :
    musiDolozitSam false true false = false := by decide +kernel

/-- Happy: úřad údaj vede ve vlastní evidenci a osoba požádala, obstará ho úřad. -/
theorem happy_podklad_z_evidence_na_zadost :
    musiDolozitSam true true true = false := by decide +kernel

/-- Failing (sviňárna): úřad údaj sám vede, ale osoba nevěděla, že má požádat,
takže ho musí shánět a donést sama. -/
theorem failing_podklad_z_vlastni_evidence_bez_zadosti :
    musiDolozitSam true true false = true := by decide +kernel

/-- Happy: fyzická osoba s trvalým pobytem, příslušnost podle trvalého pobytu. -/
theorem happy_misto_trvaly_pobyt :
    urciMisto (.fyzickaOsoba true true) = some .trvalyPobyt := by decide +kernel

/-- Happy: bez trvalého pobytu rozhoduje poslední známý pobyt v ČR. -/
theorem happy_misto_posledni_pobyt :
    urciMisto (.fyzickaOsoba false true) = some .posledniPobyt := by decide +kernel

/-- Happy: zahraniční firma po zrušení složky, příslušnost podle jejího posledního sídla. -/
theorem happy_misto_zrusena_slozka :
    urciMisto (.zahranicniPO .zrusena) = some .posledniSidloSlozky := by decide +kernel

/-- Failing: osoba bez jakéhokoli známého pobytu v ČR, odst. 1 příslušnost neurčí. -/
theorem failing_misto_neurcitelne :
    urciMisto (.fyzickaOsoba false false) = none := by decide +kernel

/-- Happy: žádost podána u orgánu 1 v úterý 1. 12. 2026, orgán 2 jednal až ve čtvrtek
3. 12., řízení provede orgán 1. -/
theorem happy_provede_prvni :
    provede none [(1, den 2026 12 1), (2, den 2026 12 3)] = some 1 := by decide +kernel

/-- Happy: dohoda orgánů má přednost před pořadím. -/
theorem happy_provede_dohoda :
    provede (some 2) [(1, den 2026 12 1), (2, den 2026 12 3)] = some 2 := by decide +kernel

/-- Failing: oba orgány začaly týž den 1. 12. 2026, příslušnost musí určit nadřízený. -/
theorem failing_provede_soucasne :
    provede none [(1, den 2026 12 1), (2, den 2026 12 1)] = none := by decide +kernel

/-- Happy: podání došlo místně nepříslušnému úřadu, ten ho musí postoupit. -/
theorem happy_postoupeni_neprislusny :
    postoupitPovinne true false = true := by decide +kernel

/-- Failing: příslušný úřad podání nepostupuje. -/
theorem failing_postoupeni_prislusny :
    postoupitPovinne true true = false := by decide +kernel

/-- Výklad (lemplovina): druhý úřad chce podání bez souhlasu nadřízeného poslat třetímu.
Podle jednoho čtení nesmí, podle druhého smí. -/
theorem vyklad_dalsi_postoupeni_bez_souhlasu :
    smiJednat .souhlasUObou .postoupitDalsimu false = false ∧
    smiJednat .souhlasJenUVraceni .postoupitDalsimu false = true := by decide +kernel

/-- Failing: vrátit podání bez souhlasu nadřízeného nejde podle žádného čtení. -/
theorem failing_vraceni_bez_souhlasu :
    smiJednat .souhlasUObou .vratit false = false ∧
    smiJednat .souhlasJenUVraceni .vratit false = false := by decide +kernel

/-- Happy: o prvním postoupení se podatel dozví. -/
theorem happy_podatel_uvedomen_o_prvnim :
    uvedomitPodatele 1 = true := by decide +kernel

/-- Failing (mezera): o druhém postoupení text uvědomění podatele neukládá. -/
theorem failing_podatel_neuvedomen_o_dalsim :
    uvedomitPodatele 2 = false := by decide +kernel

end Pravo.Spravni.Kus01
