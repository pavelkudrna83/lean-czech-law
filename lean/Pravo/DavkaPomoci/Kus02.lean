import Pravo.Spravni.Kroky

-- Zákon 151/2025 Sb., § 4: co se počítá do rozhodného příjmu, jak se čistí, ve kterém
-- rozhodném období se započte a jak se přepočte cizí měna. Každá definice v jmenném prostoru
-- Kroky odpovídá jednomu step.. v popisu kus02.flowbiz.

namespace Pravo.DavkaPomoci.Kus02
open Pravo.Spravni

/-- Druhy příjmů podle § 4 odst. 1. -/
inductive Druh where
  | zavisla | samostatna | najem | ostatni
  | vyzivneSoud | vyzivneDohoda | vysluhy | prevodPodilu | sluzebnost
  | nahradaMzdy | poslanecEP | nerezident | priplatekZahranici
  | davkyPojisteni | podporaNezam | zahranicniAD
  | davkySSP | pecePrijem | mzdoveNaroky | zahranicniFH
deriving DecidableEq, Repr

namespace Kroky

/-- § 4 odst. 1 písm. a) body 1 a 2: příjmy ze závislé a samostatné činnosti nezaopatřeného
dítěte se nezapočítávají, ostatní vyjmenované příjmy ano. -/
def zapocitatDruh (d : Druh) (nezaopatreneDite : Bool) : Bool :=
  match d with
  | .zavisla | .samostatna => !nezaopatreneDite
  | _ => true

/-- § 4 odst. 1 písm. b) bod 4: příjem z převodu podílu se počítá, výjimka pro cenný papír.
Text nerozhoduje, zda se pět let vztahuje jen k výjimce pro cenný papír (`jenNad5Let = true`),
nebo zda jsou cenné papíry vyjmuty vždy (`jenNad5Let = false`). -/
def zapocitatPrevod (jenNad5Let : Bool) (cennyPapir : Bool) (drzeniLet : Nat) : Bool :=
  if cennyPapir then
    (if jenNad5Let then !(drzeniLet > 5) else false)
  else true

/-- § 4 odst. 1 písm. b) bod 1: výživné stanovené soudem se počítá ve stanovené výši. -/
def vyzivneSoudem (stanoveno : Nat) : Nat := stanoveno

/-- § 4 odst. 1 písm. b) bod 2: výživné z dohody rodičů bez soudu, nejméně 2 500 Kč na první
a 1 000 Kč na každé další dítě. Text nerozhoduje, zda se minimum porovnává s částkou pro každé
dítě zvlášť (`naDite = true`, první dítě je první v seznamu), nebo s celkovým součtem. -/
def vyzivneDohodou (naDite : Bool) (castky : List Nat) : Nat :=
  match castky with
  | [] => 0
  | prvni :: dalsi =>
    if naDite then
      max 2500 prvni + (dalsi.map (fun c => max 1000 c)).foldl (· + ·) 0
    else
      max (2500 + 1000 * dalsi.length) (castky.foldl (· + ·) 0)

/-- § 4 odst. 1 písm. e): příjem ze zahraničí v částce, v jaké byl vyplacen, „popřípadě“ po
odpočtu výdajů, daní a pojistného. Kdy se odečítá, text neříká, proto je to parametr. -/
def zahranicniPrijem (odecist : Bool) (vyplaceno vydaje dane pojistne : Nat) : Nat :=
  if odecist then vyplaceno - vydaje - dane - pojistne else vyplaceno

/-- § 4 odst. 1 písm. a) bod 1 a odst. 4 písm. a): mzda se počítá zúčtovaná, bez ohledu na to,
zda ji zaměstnavatel vyplatil. -/
def zapoctenaMzda (zuctovano _vyplaceno : Nat) : Nat := zuctovano

/-- § 4 odst. 1 písm. h): mzdové nároky jen v rozsahu, který zaměstnavatel nezúčtoval. -/
def mzdoveNaroky (naroky nezuctovano : Nat) : Nat := min naroky nezuctovano

/-- § 4 odst. 2: od příjmu se odečtou výdaje, pojistné a daň. -/
def cistyPrijem (hruby vydaje pojistne dan : Nat) : Nat := hruby - vydaje - pojistne - dan

/-- § 4 odst. 3 věta první: každý příjem se počítá samostatně, ztráta jednoho druhu se od
jiného neodečte. -/
def soucetSamostatne (vysledky : List Int) : Nat :=
  (vysledky.map Int.toNat).foldl (· + ·) 0

/-- § 4 odst. 3 věta druhá: vrácený přeplatek a doměřená daň změní příjem v tom rozhodném
období, ve kterém ke změně došlo. -/
def upravaVObdobi (zacatek konec denZmeny prijem preplatek domereno : Nat) : Nat :=
  if zacatek ≤ denZmeny && denZmeny ≤ konec then prijem + preplatek - domereno else prijem

/-- § 4 odst. 4 a 5: den, podle kterého se určí rozhodné období. Pro samostatnou činnost,
nájem a ostatní příjmy text nic neříká (`none`). U výživného ze zahraničí se odst. 4 písm. b)
a odst. 5 rozcházejí, `prednost5` volí odst. 5. -/
def denZapocteni (prednost5 : Bool) (d : Druh) (zeZahranici : Bool)
    (zuctovano vyplaceno stanoveno : Nat) : Option Nat :=
  if zeZahranici && prednost5 then some vyplaceno else
  match d with
  | .zavisla | .nahradaMzdy | .poslanecEP | .nerezident | .priplatekZahranici => some zuctovano
  | .vyzivneSoud | .vyzivneDohoda => some stanoveno
  | .vysluhy | .prevodPodilu | .sluzebnost | .davkyPojisteni | .podporaNezam
  | .davkySSP | .pecePrijem | .mzdoveNaroky => some vyplaceno
  | .zahranicniAD | .zahranicniFH => some vyplaceno
  | .samostatna | .najem | .ostatni => none

/-- § 4 odst. 6: cizí měna se přepočte kurzem k prvnímu dni rozhodného období, zdaňovaný
příjem způsobem pro daň z příjmů. Kurz je v Kč za jednotku. -/
def prepocetMeny (zdanovany : Bool) (castka kurzPrvniDen kurzDanovy : Nat) : Nat :=
  castka * (if zdanovany then kurzDanovy else kurzPrvniDen)

end Kroky

open Kroky

/-- Happy: zaměstnanec s hrubou mzdou 40 000 Kč, pojistným 4 640 Kč a daní 4 000 Kč má čistý
příjem 31 360 Kč. -/
theorem happy_cisty_prijem : cistyPrijem 40000 0 4640 4000 = 31360 := by decide +kernel

/-- Happy: ztráta z nájmu 5 000 Kč se od mzdy 20 000 Kč neodečte. -/
theorem happy_ztrata_se_nezapocte : soucetSamostatne [20000, -5000] = 20000 := by decide +kernel

/-- Happy: brigáda nezaopatřeného dítěte se nezapočítá. -/
theorem happy_dite_brigada : zapocitatDruh .zavisla true = false := by decide +kernel

/-- Failing: nájem nezaopatřeného dítěte výjimku nemá a započítá se. -/
theorem failing_dite_najem : zapocitatDruh .najem true = true := by decide +kernel

/-- Happy: dávka vyplacená 10. 2. 2027 se započte do období, kam padá 10. 2. 2027. -/
theorem happy_davka_vyplacena :
    denZapocteni false .davkySSP false (den 2027 1 31) (den 2027 2 10) (den 2027 1 1)
      = some (den 2027 2 10) := by decide +kernel

/-- Výklad: výživné ze zahraničí na říjen 2026 vyplacené 15. 12. 2026. Podle odst. 4 písm. b)
patří do října, podle odst. 5 do prosince. -/
theorem vyklad_vyzivne_ze_zahranici :
    denZapocteni false .vyzivneSoud true 0 (den 2026 12 15) (den 2026 10 1) = some (den 2026 10 1) ∧
    denZapocteni true .vyzivneSoud true 0 (den 2026 12 15) (den 2026 10 1) = some (den 2026 12 15) :=
  by decide +kernel

/-- Netahlovina: pro příjem ze samostatné činnosti odst. 4 období neurčuje. -/
theorem failing_osvc_bez_obdobi :
    denZapocteni false .samostatna false (den 2027 1 31) (den 2027 2 10) 0 = none := by decide +kernel

/-- Výklad: dohoda rodičů 3 000 Kč na první a 500 Kč na druhé dítě. Po dětech se počítá
4 000 Kč, při porovnání součtu jen 3 500 Kč. Při opačném pořadí dětí po dětech 5 500 Kč. -/
theorem vyklad_minimum_vice_deti :
    vyzivneDohodou true [3000, 500] = 4000 ∧
    vyzivneDohodou false [3000, 500] = 3500 ∧
    vyzivneDohodou true [500, 3000] = 5500 := by decide +kernel

/-- Failing: soud stanovil 1 500 Kč a počítá se 1 500 Kč, rodiče se dohodli na stejných
1 500 Kč bez soudu a počítá se 2 500 Kč, které rodina nikdy nedostane. -/
theorem failing_dohoda_vs_soud :
    vyzivneSoudem 1500 = 1500 ∧ vyzivneDohodou true [1500] = 2500 ∧
    vyzivneDohodou false [1500] = 2500 := by decide +kernel

/-- Failing: zaměstnavatel zúčtoval 30 000 Kč a nic nevyplatil. Do příjmu jde 30 000 Kč a
mzdové nároky za tutéž částku se už nepřičtou. -/
theorem failing_zuctovana_nevyplacena_mzda :
    zapoctenaMzda 30000 0 = 30000 ∧ mzdoveNaroky 30000 0 = 0 := by decide +kernel

/-- Failing: přeplatek na dani za rok 2025 ve výši 12 000 Kč. Vrátí-li ho finanční úřad
20. 1. 2027, příjem za leden 2027 vyskočí z 8 000 na 20 000 Kč. Vrátí-li ho až 5. 2., leden
zůstane 8 000 Kč. O tom, kam příjem padne, rozhoduje úřad, ne člověk. -/
theorem failing_preplatek_podle_data_uradu :
    upravaVObdobi (den 2027 1 1) (den 2027 1 31) (den 2027 1 20) 8000 12000 0 = 20000 ∧
    upravaVObdobi (den 2027 1 1) (den 2027 1 31) (den 2027 2 5) 8000 12000 0 = 8000 :=
  by decide +kernel

/-- Výklad: cenný papír držený čtyři roky. Když se pět let váže jen na výjimku, příjem se
počítá, když jsou cenné papíry vyjmuty vždy, nepočítá se. -/
theorem vyklad_cenny_papir_ctyri_roky :
    zapocitatPrevod true true 4 = true ∧ zapocitatPrevod false true 4 = false := by decide +kernel

/-- Výklad: důchod ze zahraničí 20 000 Kč s daní 3 000 Kč. Podle čtení „v částce, jak byl
vyplacen“ se počítá 20 000 Kč, po odpočtu 17 000 Kč. -/
theorem vyklad_zahranicni_popripade :
    zahranicniPrijem false 20000 0 3000 0 = 20000 ∧
    zahranicniPrijem true 20000 0 3000 0 = 17000 := by decide +kernel

/-- Happy: 500 EUR mimo daňový režim při kurzu 25 Kč je 12 500 Kč. -/
theorem happy_prepocet_meny : prepocetMeny false 500 25 24 = 12500 := by decide +kernel

end Pravo.DavkaPomoci.Kus02
