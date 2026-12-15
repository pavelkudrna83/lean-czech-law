import Pravo.Spravni.Kroky

-- § 140 až 142 správního řádu: společné řízení, sporné řízení a řízení o určení právního
-- vztahu. Každá definice v jmenném prostoru Kroky odpovídá jednomu step.. v popisu kusu.

namespace Pravo.Spravni.Kus24
open Pravo.Spravni

/-- Usnesení ve společném řízení podle § 140 odst. 1 a 3. -/
inductive UsneseniSpolecne where
  | spojeni
  | vylouceni
deriving DecidableEq, Repr

/-- Jak dopadlo odvolání proti rozhodnutí s podmiňujícím výrokem. -/
inductive VysledekOdvolani where
  | potvrzeno
  | zmeneno
  | zruseno
deriving DecidableEq, Repr

/-- Jak skončilo řízení o odvolání proti rozhodnutí s podmiňujícím výrokem. -/
inductive KonecOdvolani where
  /-- O odvolání bylo rozhodnuto, rozhodnutí nabylo právní moci v daný den. -/
  | rozhodnuto (pravniMoc : Nat) (vysledek : VysledekOdvolani)
  /-- Odvolatel vzal odvolání zpět, žádné rozhodnutí o odvolání nevzniklo. -/
  | zpetVzato (den : Nat)
deriving DecidableEq, Repr

/-- Která rozhodnutí ve společném řízení byla napadena odvoláním (§ 140 odst. 7). -/
inductive Napadeno where
  | nic
  | podminujici
  | navazujici
  | obe
deriving DecidableEq, Repr

/-- Účastník sporného řízení (§ 141 odst. 3). -/
inductive UcastnikSporu where
  | navrhovatel
  | odpurce
  | vedlejsi
deriving DecidableEq, Repr

/-- Úspěch účastníka ve sporném řízení (§ 141 odst. 11). -/
inductive Uspech where
  | plny
  | castecny
  | zadny
deriving DecidableEq, Repr

/-- Proč skončilo předběžné opatření ve sporném řízení (§ 141 odst. 10). -/
inductive KonecOpatreni where
  | vyhovenoNavrhu
  | pravoUspokojeno
  | jinyDuvod
deriving DecidableEq, Repr

namespace Kroky

/-- § 140 odst. 1: řízení lze spojit, týkají-li se téhož předmětu, věcně souvisejí nebo mají
tytéž účastníky a nebrání tomu povaha věci, účel řízení ani ochrana účastníků. Spojit
v průběhu řízení lze jen tehdy, když tím nevznikne nebezpečí újmy některému z účastníků. -/
def lzeSpojit (tentyzPredmet souvisi tiziUcastnici brani vPrubehu ujma : Bool) : Bool :=
  (tentyzPredmet || souvisi || tiziUcastnici) && !brani && (!vPrubehu || !ujma)

/-- § 140 odst. 3: otázku lze vyloučit ze společného řízení k urychlení nebo z jiného
důležitého důvodu. -/
def lzeVyloucit (urychleni dulezityDuvod : Bool) : Bool := urychleni || dulezityDuvod

/-- § 140 odst. 4: usnesení o spojení i o vyloučení se jen poznamená do spisu, účastník
ho tedy nedostane. -/
def ucastnikDostaneUsneseni : UsneseniSpolecne → Bool
  | .spojeni => false
  | .vylouceni => false

/-- § 140 odst. 7: společné rozhodnutí se rozdělí na tolik rozhodnutí, kolik je různých
odvolacích orgánů, nejméně jedno. -/
def pocetRozhodnuti (odvolacichOrganu : Nat) : Nat := max 1 odvolacichOrganu

/-- § 140 odst. 7: odvolání proti rozhodnutí s podmiňujícím výrokem má odkladný účinek
i vůči rozhodnutí s navazujícím výrokem. -/
def odkladnyUcinekNavazujici : Napadeno → Bool
  | .podminujici => true
  | .obe => true
  | .navazujici => true
  | .nic => false

/-- § 140 odst. 7: jsou-li napadena obě rozhodnutí a nelze postupovat podle § 87, řízení
o odvolání proti navazujícímu rozhodnutí se přeruší. -/
def prerusitOdvolaniNavazujici (napadeno : Napadeno) (lzePodle87 : Bool) : Bool :=
  napadeno == .obe && !lzePodle87

/-- § 140 odst. 7: bylo-li napadeno jen podmiňující rozhodnutí, navazující rozhodnutí nabývá
právní moci dnem právní moci rozhodnutí o odvolání. Bez rozhodnutí o odvolání text den
právní moci neurčuje, proto `none`. -/
def pravniMocNavazujiciho : KonecOdvolani → Option Nat
  | .rozhodnuto pm _ => some pm
  | .zpetVzato _ => none

/-- § 140 odst. 7: zrušení nebo změna podmiňujícího rozhodnutí je jen důvodem obnovy
řízení o navazujícím rozhodnutí. -/
def duvodObnovy : KonecOdvolani → Bool
  | .rozhodnuto _ .potvrzeno => false
  | .rozhodnuto _ _ => true
  | .zpetVzato _ => false

/-- § 141 odst. 3: navrhovatel a odpůrce se mohou odvolat vždy, vedlejší účastník jen tehdy,
když se odvolal navrhovatel nebo odpůrce. -/
def pripustneOdvolani (kdo : UcastnikSporu) (odvolalSeHlavni : Bool) : Bool :=
  match kdo with
  | .vedlejsi => odvolalSeHlavni
  | _ => true

/-- § 141 odst. 5: podle § 64 odst. 2 se postupuje jen na shodný návrh obou stran. -/
def postupPodle64odst2 (navrhovatel odpurce : Bool) : Bool := navrhovatel && odpurce

/-- § 141 odst. 6: účastníka lze vyslechnout, jen když skutečnost nelze prokázat jinak. -/
def lzeVyslechnout (jinakNelze : Bool) : Bool := jinakNelze

/-- § 141 odst. 8: smír se schválí, pokud neodporuje právním předpisům ani veřejnému zájmu. -/
def schvalitSmir (odporujePredpisum odporujeZajmu : Bool) : Bool :=
  !odporujePredpisum && !odporujeZajmu

/-- § 141 odst. 9: odvolací orgán přezkoumá jen to, co odvolatel namítl. -/
def prezkoumava (namitnuto : Bool) : Bool := namitnuto

/-- § 141 odst. 10: kdo předběžné opatření navrhl, nahradí újmu, pokud opatření skončilo
jinak než vyhověním návrhu nebo uspokojením jeho práva. -/
def povinnostNahraditUjmu : KonecOpatreni → Bool
  | .jinyDuvod => true
  | _ => false

/-- § 141 odst. 11: při plném úspěchu správní orgán náhradu nákladů přizná vždy. -/
def musiPriznatPlnou (u : Uspech) : Bool := u == .plny

/-- § 141 odst. 11: při částečném úspěchu může přiznat plnou náhradu, šlo-li o nepatrný
neúspěch nebo záviselo-li plnění na znaleckém posudku či úvaze správního orgánu. -/
def muzePriznatPlnou (u : Uspech) (nepatrnyNeuspech posudekNeboUvaha : Bool) : Bool :=
  u == .plny || (u == .castecny && (nepatrnyNeuspech || posudekNeboUvaha))

/-- § 142 odst. 2: zda otázku „může řešit v rámci jiného správního řízení“. Text připouští
dva výklady, proto parametr `abstraktne`: buď stačí, že nějaké jiné řízení v úvahu
přichází, nebo musí jiné řízení skutečně běžet. -/
def lzeJinymRizenim (abstraktne jineRizeniPrichaziVUvahu jineRizeniBezi : Bool) : Bool :=
  if abstraktne then jineRizeniPrichaziVUvahu else jineRizeniBezi

/-- § 142 odst. 1 a 2: správní orgán určí právní vztah, prokáže-li žadatel nezbytnost a nelze-li
vydat osvědčení ani otázku řešit v jiném správním řízení. -/
def urcitPravniVztah (nezbytne lzeOsvedceni lzeJinym : Bool) : Bool :=
  nezbytne && !lzeOsvedceni && !lzeJinym

end Kroky

open Kroky

/-- Happy: dvě řízení téhož účastníka o souvisejících věcech, nic nebrání, spojení na začátku. -/
theorem happy_spojeni_souvisejicich_rizeni :
    lzeSpojit false true true false false false = true := by decide +kernel

/-- Failing: spojit v průběhu řízení nelze, hrozí-li některému účastníkovi újma. -/
theorem failing_spojeni_v_prubehu_s_ujmou :
    lzeSpojit true false false false true true = false := by decide +kernel

/-- Happy: otázku lze vyloučit k urychlení řízení. -/
theorem happy_vylouceni_k_urychleni :
    lzeVyloucit true false = true := by decide +kernel

/-- Sviňárna: spojení v průběhu řízení je podmíněno tím, že účastníkovi nehrozí újma, ale
usnesení o něm účastník nedostane a nemá jak se ozvat. -/
theorem failing_spojeni_bez_vedomi_ucastnika :
    lzeSpojit true false false false true false = true ∧
    ucastnikDostaneUsneseni .spojeni = false := by decide +kernel

/-- Happy: dva různé odvolací orgány znamenají dvě rozhodnutí. -/
theorem happy_dve_rozhodnuti_dva_odvolaci_organy :
    pocetRozhodnuti 2 = 2 ∧ pocetRozhodnuti 0 = 1 := by decide +kernel

/-- Happy: napadena obě rozhodnutí a § 87 nepomůže, odvolání proti navazujícímu se přeruší. -/
theorem happy_preruseni_navazujiciho :
    prerusitOdvolaniNavazujici .obe false = true ∧
    odkladnyUcinekNavazujici .podminujici = true := by decide +kernel

/-- Happy: odvolací orgán 10. 3. 2027 potvrdí podmiňující rozhodnutí, navazující nabývá
právní moci týž den a obnova není potřeba. -/
theorem happy_navazujici_pravni_moc_po_potvrzeni :
    pravniMocNavazujiciho (.rozhodnuto (den 2027 3 10) .potvrzeno) = some (den 2027 3 10) ∧
    duvodObnovy (.rozhodnuto (den 2027 3 10) .potvrzeno) = false := by decide +kernel

/-- Sviňárna: odvolací orgán 10. 3. 2027 podmiňující rozhodnutí zruší, navazující rozhodnutí
přesto téhož dne nabude právní moci a člověk se musí domáhat obnovy řízení. -/
theorem failing_navazujici_pravni_moc_po_zruseni :
    pravniMocNavazujiciho (.rozhodnuto (den 2027 3 10) .zruseno) = some (den 2027 3 10) ∧
    duvodObnovy (.rozhodnuto (den 2027 3 10) .zruseno) = true := by decide +kernel

/-- Lemplovina: odvolání proti podmiňujícímu rozhodnutí bylo 10. 3. 2027 vzato zpět, rozhodnutí
o odvolání nevzniklo a text den právní moci navazujícího rozhodnutí neurčí. -/
theorem vyklad_navazujici_po_zpetvzeti :
    pravniMocNavazujiciho (.zpetVzato (den 2027 3 10)) = none := by decide +kernel

/-- Happy: odpůrce se odvolá patnáctý den po převzetí, odvolání je včas i přípustné. -/
theorem happy_odvolani_odpurce :
    Pravo.Spravni.Kroky.vcasOdvolani (den 2026 11 30) (den 2026 12 1) (den 2026 12 16) = true ∧
    pripustneOdvolani .odpurce false = true := by decide +kernel

/-- Sviňárna: vedlejší účastník podá odvolání včas, ale navrhovatel ani odpůrce se neodvolali,
takže je nepřípustné. -/
theorem failing_vedlejsi_odvolani_bez_hlavniho :
    Pravo.Spravni.Kroky.vcasOdvolani (den 2026 11 30) (den 2026 12 1) (den 2026 12 16) = true ∧
    pripustneOdvolani .vedlejsi false = false := by decide +kernel

/-- Happy: vedlejší účastník se může odvolat, když se odvolal navrhovatel. -/
theorem happy_vedlejsi_odvolani_s_hlavnim :
    pripustneOdvolani .vedlejsi true = true := by decide +kernel

/-- Failing: rozhodnutí bez jednání podle § 64 odst. 2 nejde, navrhne-li ho jen navrhovatel. -/
theorem failing_64_jen_navrhovatel :
    postupPodle64odst2 true false = false := by decide +kernel

/-- Happy: výslech účastníka, když skutečnost jinak prokázat nelze. -/
theorem happy_vyslech_ucastnika :
    lzeVyslechnout true = true := by decide +kernel

/-- Failing: smír odporující veřejnému zájmu se neschválí. -/
theorem failing_smir_proti_verejnemu_zajmu :
    schvalitSmir false true = false := by decide +kernel

/-- Failing: odvolací orgán nepřezkoumá, co odvolatel nenamítl. -/
theorem failing_prezkum_bez_namitky :
    prezkoumava false = false := by decide +kernel

/-- Happy: předběžné opatření skončilo vyhověním návrhu, újma se nenahrazuje. -/
theorem happy_opatreni_vyhoveno :
    povinnostNahraditUjmu .vyhovenoNavrhu = false := by decide +kernel

/-- Failing: předběžné opatření bylo zrušeno z jiného důvodu, navrhovatel nahradí újmu. -/
theorem failing_opatreni_zruseno :
    povinnostNahraditUjmu .jinyDuvod = true := by decide +kernel

/-- Happy: plný úspěch znamená povinnou náhradu nákladů. -/
theorem happy_naklady_plny_uspech :
    musiPriznatPlnou .plny = true := by decide +kernel

/-- Happy: částečný úspěch, výše plnění závisela na znaleckém posudku, plná náhrada je možná. -/
theorem happy_naklady_posudek :
    muzePriznatPlnou .castecny false true = true := by decide +kernel

/-- Failing: kdo neměl úspěch, plnou náhradu nedostane. -/
theorem failing_naklady_bez_uspechu :
    muzePriznatPlnou .zadny true true = false := by decide +kernel

/-- Happy: žadatel prokáže nezbytnost, osvědčení ani jiné řízení nepřichází v úvahu. -/
theorem happy_urceni_pravniho_vztahu :
    urcitPravniVztah true false (lzeJinymRizenim true false false) = true := by decide +kernel

/-- Failing: o vztahu lze vydat osvědčení, určovací řízení se nevede. -/
theorem failing_urceni_lze_osvedceni :
    urcitPravniVztah true true false = false := by decide +kernel

/-- Lemplovina: jiné řízení by o vztahu rozhodnout mohlo, ale neběží. Podle jednoho výkladu
žadatel neuspěje, podle druhého ano. -/
theorem vyklad_urceni_jine_rizeni :
    urcitPravniVztah true false (lzeJinymRizenim true true false) = false ∧
    urcitPravniVztah true false (lzeJinymRizenim false true false) = true := by decide +kernel

end Pravo.Spravni.Kus24
