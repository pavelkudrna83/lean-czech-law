import Pravo.Spravni.Kroky

-- Účinky rozhodnutí v přezkumném řízení a obnova řízení podle § 99 a 100 správního řádu
-- (500/2004 Sb.). Každá definice v Kroky odpovídá jednomu step.. v popisu FlowBiz. Dny jsou
-- pořadová čísla z Kalendar.lean.

namespace Pravo.Spravni.Kus17a
open Pravo.Spravni

/-- Co přezkoumávané rozhodnutí účastníkovi dalo. -/
inductive Predmet where
  | povinnost
  | pravo
deriving DecidableEq, Repr

/-- Odkdy nastávají účinky rozhodnutí v přezkumném řízení. -/
inductive Ucinky where
  /-- Zpětně od právní moci nebo předběžné vykonatelnosti přezkoumávaného rozhodnutí. -/
  | odPrezkoumavaneho
  /-- Od právní moci nebo předběžné vykonatelnosti rozhodnutí v přezkumném řízení. -/
  | odPrezkumneho
deriving DecidableEq, Repr

/-- Dvě čtení § 99 odst. 3 věty před středníkem: k čemu se vztahuje slovo „jeho“. -/
inductive VykladJeho where
  | prezkumne
  | prezkoumavane
deriving DecidableEq, Repr

/-- Dvě čtení § 99 odst. 3: zda výhrada „neodůvodňují-li okolnosti případu jiné řešení“
platí i pro část za středníkem o nesprávných údajích žadatele. -/
inductive VykladVyhrady where
  | celyOdstavec
  | jenPredStrednikem
deriving DecidableEq, Repr

namespace Kroky
open Pravo.Spravni.Kroky

/-- § 99 odst. 2 a 3: odkdy nastávají účinky zrušení nebo změny. `none` znamená, že okolnosti
případu odůvodňují jiné řešení a den určí správní orgán podle § 99 odst. 1. -/
def ucinky (vj : VykladJeho) (vv : VykladVyhrady) (p : Predmet)
    (jineOkolnosti nespravneUdaje : Bool) : Option Ucinky :=
  match p with
  | .povinnost => if jineOkolnosti then none else some .odPrezkoumavaneho
  | .pravo =>
    let zaklad := match vj with
      | .prezkumne => Ucinky.odPrezkumneho
      | .prezkoumavane => Ucinky.odPrezkoumavaneho
    if nespravneUdaje then
      match vv with
      | .celyOdstavec => if jineOkolnosti then none else some .odPrezkoumavaneho
      | .jenPredStrednikem => some .odPrezkoumavaneho
    else if jineOkolnosti then none else some zaklad

/-- § 99 odst. 1: den, od kterého účinky nastávají. -/
def denUcinku (u : Ucinky) (pmPrezkoumavane pmPrezkumne : Nat) : Nat :=
  match u with
  | .odPrezkoumavaneho => pmPrezkoumavane
  | .odPrezkumneho => pmPrezkumne

/-- § 100 odst. 1: důvod obnovy. Nové skutečnosti nebo důkazy, které existovaly a účastník je
nemohl uplatnit, nepravdivé důkazy, nebo zrušené podkladové rozhodnutí, a to jen pokud mohou
odůvodnit jiné řešení. -/
def duvodObnovy (noveANemohl nepravdiveDukazy zrusenPodklad mohouOduvodnitJine : Bool) : Bool :=
  (noveANemohl || nepravdiveDukazy || zrusenPodklad) && mohouOduvodnitJine

/-- § 100 odst. 2: žádost do 3 měsíců od dozvědění o důvodu, nejpozději do 3 let od právní moci.
Kdo mohl důvod uplatnit v odvolacím řízení, obnovy se domáhat nemůže. -/
def vcasZadost (pm dozvedel podani : Nat) (mohlVOdvolani : Bool) : Bool :=
  !mohlVOdvolani && dozvedel ≤ podani &&
    podani ≤ min (konecMesice dozvedel 3) (konecMesice pm 36)

/-- § 100 odst. 3: obnova z moci úřední jen při důvodu podle odst. 1 a veřejném zájmu,
rozhodnutí o obnově musí být vydáno do 3 let od právní moci. -/
def zMociUredni (pm vydani : Nat) (duvod verejnyZajem : Bool) : Bool :=
  duvod && verejnyZajem && vydani ≤ konecMesice pm 36

/-- § 100 odst. 4: při rozhodnutí dosaženém trestným činem běží tříletá lhůta od právní moci
rozsudku. -/
def trestnyCin (pmRozsudku vydani : Nat) : Bool :=
  vydani ≤ konecMesice pmRozsudku 36

/-- § 100 odst. 6 věta první: odkladný účinek žádosti se přizná, hrozí-li vážná újma. -/
def odkladnyZadosti (vaznaUjma : Bool) : Bool := vaznaUjma

/-- § 100 odst. 6 věta druhá: rozhodnutí o obnově má odkladný účinek, pokud napadené
rozhodnutí nebylo vykonáno, ledaže byl vyloučen podle § 85 odst. 2 nebo účinky zanikly. -/
def odkladnyObnovy (vykonano vyloucen zaniklo : Bool) : Bool :=
  !vykonano && !vyloucen && !zaniklo

/-- § 100 odst. 6 věta třetí: zamítnutí žádosti se oznamuje jen žadateli, ten se může odvolat. -/
def oznamitZamitnuti (jeZadatel : Bool) : Bool := jeZadatel

end Kroky

open Kroky

/-- Happy: zrušená pokuta, účinky nastanou zpětně od právní moci 1. 3. 2024. -/
theorem happy_povinnost_zpetne :
    (ucinky .prezkumne .celyOdstavec .povinnost false false).map
      (denUcinku · (den 2024 3 1) (den 2026 11 2)) = some (den 2024 3 1) := by decide +kernel

/-- Failing: dávka přiznaná na nesprávné údaje žadatele se odebírá zpětně od 1. 3. 2024. -/
theorem failing_pravo_nespravne_udaje :
    ucinky .prezkumne .jenPredStrednikem .pravo false true = some .odPrezkoumavaneho := by
  decide +kernel

/-- Výklad: podle toho, k čemu se vztahuje „jeho“, se právo odebere od 2. 11. 2026, nebo zpětně
od 1. 3. 2024. -/
theorem vyklad_jeho_pravni_moc :
    (ucinky .prezkumne .celyOdstavec .pravo false false).map
        (denUcinku · (den 2024 3 1) (den 2026 11 2)) = some (den 2026 11 2) ∧
    (ucinky .prezkoumavane .celyOdstavec .pravo false false).map
        (denUcinku · (den 2024 3 1) (den 2026 11 2)) = some (den 2024 3 1) := by decide +kernel

/-- Výklad: žadatel uvedl nesprávný údaj a okolnosti odůvodňují jiné řešení. Podle jednoho čtení
orgán smí určit jiný den, podle druhého musí odebrat právo zpětně. -/
theorem vyklad_vyhrada_za_strednikem :
    ucinky .prezkumne .celyOdstavec .pravo true true = none ∧
    ucinky .prezkumne .jenPredStrednikem .pravo true true = some .odPrezkoumavaneho := by
  decide +kernel

/-- Happy: právní moc 10. 1. 2023, o důvodu se dozvěděl 2. 6. 2025, žádost 29. 8. 2025. -/
theorem happy_zadost_vcas :
    vcasZadost (den 2023 1 10) (den 2025 6 2) (den 2025 8 29) false = true := by decide +kernel

/-- Failing: žádost 5. 9. 2025 je po třech měsících od dozvědění. -/
theorem failing_zadost_po_trech_mesicich :
    vcasZadost (den 2023 1 10) (den 2025 6 2) (den 2025 9 5) false = false := by decide +kernel

/-- Failing: kdo mohl důvod uplatnit v odvolání, obnovy se nedomůže. -/
theorem failing_mohl_v_odvolani :
    vcasZadost (den 2023 1 10) (den 2025 6 2) (den 2025 6 10) true = false := by decide +kernel

/-- Failing: soud zrušil podkladové rozhodnutí až 2. 3. 2026, účastník se to dozvěděl 5. 3. 2026
a žádá 20. 3. 2026. Tři roky od právní moci 10. 1. 2023 už uplynuly, žádost je pozdě. -/
theorem failing_podklad_zrusen_po_trech_letech :
    duvodObnovy false false true true = true ∧
    vcasZadost (den 2023 1 10) (den 2026 3 5) (den 2026 3 20) false = false := by decide +kernel

/-- Happy: obnova z moci úřední vydaná 2. 12. 2025 je v tříleté lhůtě. -/
theorem happy_z_moci_uredni :
    zMociUredni (den 2023 1 10) (den 2025 12 2) true true = true := by decide +kernel

/-- Failing: bez veřejného zájmu obnova z moci úřední nejde. -/
theorem failing_bez_verejneho_zajmu :
    zMociUredni (den 2023 1 10) (den 2025 12 2) true false = false := by decide +kernel

/-- Happy: rozsudek o trestném činu nabyl právní moci 15. 6. 2026, lhůta běží od něj. -/
theorem happy_trestny_cin :
    trestnyCin (den 2026 6 15) (den 2028 1 10) = true := by decide +kernel

/-- Happy: nevykonané rozhodnutí se po obnově nevykoná. -/
theorem happy_odkladny_ucinek :
    odkladnyObnovy false false false = true := by decide +kernel

/-- Failing: vykonané rozhodnutí odkladný účinek obnovy nezastaví. -/
theorem failing_uz_vykonano :
    odkladnyObnovy true false false = false := by decide +kernel

end Pravo.Spravni.Kus17a
