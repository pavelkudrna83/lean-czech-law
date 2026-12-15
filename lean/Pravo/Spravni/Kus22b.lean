import Pravo.Spravni.Kroky

-- Pravidla § 133 a § 134 správního řádu (500/2004 Sb.): spory o příslušnost a rozhodování
-- kolegiálního orgánu. Každá definice v Kroky odpovídá jednomu step.. v popisu kus22b.flowbiz.

namespace Pravo.Spravni.Kus22b
open Pravo.Spravni

/-- Kdo rozhoduje spor o příslušnost. -/
inductive Resitel where
  /-- Nejblíže společně nadřízený správní orgán. -/
  | nadrizeny
  /-- Ústřední správní úřady v dohodovacím řízení. -/
  | dohodovaciRizeni
deriving DecidableEq, Repr

/-- Úkon v řízení před kolegiálním orgánem. -/
inductive Ukon where
  | usneseniOUcastnikovi
  | usneseniOZastaveni
  | jineUsneseni
  | ukonNeniRozhodnutim
  | rozhodnuti
deriving DecidableEq, Repr

namespace Kroky

/-- § 133 odst. 2 a 5: spor rozhoduje nejblíže společně nadřízený orgán. Když ho orgány nemají
nebo jde o ústřední úřady, projednají spor ústřední úřady v dohodovacím řízení. Spory samospráv
v samostatné působnosti tato pravidla nepokrývají. -/
def resitelSporu (samosprava ustredni spolecnyNadrizeny : Bool) : Option Resitel :=
  if samosprava then none
  else if !ustredni && spolecnyNadrizeny then some .nadrizeny
  else some .dohodovaciRizeni

/-- § 133 odst. 3: dohodovací řízení je zahájeno dnem, kdy návrh prvního úřadu dojde poslednímu
z ostatních, tedy nejpozdějším dnem doručení návrhu. -/
def zahajeniDohody (doruceni : List Nat) : Nat := doruceni.foldl max 0

/-- § 133 odst. 3: na dohodu mají úřady patnáct dnů od zahájení dohodovacího řízení. -/
def konecDohody (zahajeni : Nat) : Nat := Pravo.Spravni.Kroky.konecDny zahajeni 15

/-- § 133 odst. 3: nedojde-li k dohodě v patnáctidenní lhůtě, vzniká kompetenční spor a úřady
musí podat žalobu k Nejvyššímu správnímu soudu. -/
def vznikaKompetencniSpor (zahajeni : Nat) (dohoda : Option Nat) : Bool :=
  match dohoda with
  | some d => konecDohody zahajeni < d
  | none => true

/-- § 133 odst. 6: po dobu určování příslušnosti nebo trvání sporu neběží lhůty pro úkony
v řízení. Spor bez známého konce (`none`) zastaví lhůty natrvalo. -/
def lhutaBezi (zacatekSporu : Nat) (konecSporu : Option Nat) (d : Nat) : Bool :=
  let stoji := zacatekSporu ≤ d &&
    match konecSporu with
    | some k => d < k
    | none => true
  !stoji

/-- § 133 odst. 6: lhůta ve dnech se prodlouží o dny, kdy kvůli sporu neběžela. -/
def konecLhutySeSporem (udalost dny delkaSporu : Nat) : Nat :=
  Pravo.Spravni.Kroky.konecDny udalost (dny + delkaSporu)

/-- § 134 odst. 1: předseda provádí sám usnesení kromě usnesení o účastenství a o zastavení
řízení a úkony, které nejsou rozhodnutím. Ostatní rozhoduje orgán hlasováním. -/
def predsedaSamostatne : Ukon → Bool
  | .jineUsneseni => true
  | .ukonNeniRozhodnutim => true
  | _ => false

/-- § 134 odst. 2: orgán je způsobilý se usnášet, je-li přítomna nadpoloviční většina všech členů. -/
def zpusobily (clenu pritomno : Nat) : Bool := clenu < 2 * pritomno

/-- § 134 odst. 2: usnesení je přijato nadpoloviční většinou hlasů přítomných členů. -/
def prijato (pritomno pro : Nat) : Bool := pritomno < 2 * pro

/-- § 134 odst. 3: při více než sedmi hlasujících smějí členové hlasovat současně. -/
def soucasneHlasovani (hlasujicich : Nat) : Bool := 7 < hlasujicich

/-- § 134 odst. 2 a 4: o námitce podjatosti hlasuje orgán bez člena, proti němuž směřuje.
Text neříká, zda se tento člen počítá mezi přítomné, proto je to parametr `pocitatVyloucene`.
`pritomno` zahrnuje vyloučeného člena. Výsledek `none` znamená, že orgán není způsobilý se
usnést a postupuje se podle § 14 odst. 4. -/
def namitkaPrijata (pocitatVyloucene : Bool) (clenu pritomno pro : Nat) : Option Bool :=
  let p := if pocitatVyloucene then pritomno else pritomno - 1
  if zpusobily clenu p then some (prijato p pro) else none

end Kroky

open Kroky

/-- Happy: orgány mají společně nadřízený orgán, spor rozhodne on. -/
theorem happy_spor_rozhodne_nadrizeny :
    resitelSporu false false true = some .nadrizeny := by decide +kernel

/-- Happy: spor mezi ministerstvy jde rovnou do dohodovacího řízení. -/
theorem happy_spor_ministerstev_dohoda :
    resitelSporu false true true = some .dohodovaciRizeni := by decide +kernel

/-- Failing: spor obcí v samostatné působnosti § 133 nepokrývá. -/
theorem failing_spor_samosprav_mimo :
    resitelSporu true false true = none := by decide +kernel

/-- Happy: návrhy došly 1. a 3. 12. 2026, řízení začalo 3. 12., dohoda v pátek 18. 12. je včas. -/
theorem happy_dohoda_patnacty_den :
    zahajeniDohody [den 2026 12 1, den 2026 12 3] = den 2026 12 3 ∧
    vznikaKompetencniSpor (den 2026 12 3) (some (den 2026 12 18)) = false := by decide +kernel

/-- Failing: dohoda až v pondělí 21. 12. přišla pozdě, vznikl kompetenční spor. -/
theorem failing_dohoda_pozde :
    vznikaKompetencniSpor (den 2026 12 3) (some (den 2026 12 21)) = true := by decide +kernel

/-- Happy: spor trval od 1. do 20. 12. 2026, od 21. 12. lhůta zase běží. -/
theorem happy_lhuta_bezi_po_sporu :
    lhutaBezi (den 2026 12 1) (some (den 2026 12 21)) (den 2026 12 21) = true := by decide +kernel

/-- Failing: spor u nadřízeného orgánu nemá žádnou lhůtu, a když ho nikdo nerozhodne, lhůta stojí
ještě 1. 1. 2028 a třicetidenní lhůta od 1. 12. 2026 při čtyřsetdenním sporu skončí až v roce 2028. -/
theorem failing_spor_lhuty_bez_konce :
    lhutaBezi (den 2026 12 1) none (den 2028 1 1) = false ∧
    den 2027 12 31 < konecLhutySeSporem (den 2026 12 1) 30 400 := by decide +kernel

/-- Happy: ze sedmi členů jsou přítomni čtyři a tři hlasují pro, usnesení je přijato. -/
theorem happy_usneseni_vetsinou :
    zpusobily 7 4 = true ∧ prijato 4 3 = true := by decide +kernel

/-- Failing: přítomni jen tři ze sedmi, orgán se nemůže usnášet. -/
theorem failing_usneseni_bez_kvora :
    zpusobily 7 3 = false := by decide +kernel

/-- Failing: šest přítomných, tři pro a tři se zdrží, usnesení přijato není. -/
theorem failing_usneseni_remiza :
    prijato 6 3 = false := by decide +kernel

/-- Happy: běžné procesní usnesení vydá předseda sám. -/
theorem happy_predseda_sam :
    predsedaSamostatne .jineUsneseni = true := by decide +kernel

/-- Failing: o zastavení řízení předseda sám rozhodnout nesmí. -/
theorem failing_predseda_zastaveni :
    predsedaSamostatne .usneseniOZastaveni = false := by decide +kernel

/-- Happy: devět hlasujících smí hlasovat současně, sedm ne. -/
theorem happy_soucasne_hlasovani :
    soucasneHlasovani 9 = true ∧ soucasneHlasovani 7 = false := by decide +kernel

/-- Výklad: pětičlenný orgán, přítomni čtyři včetně napadeného člena, pro námitku hlasují dva ze
tří hlasujících. Když se napadený počítá mezi přítomné, námitka neprojde, když ne, projde. -/
theorem vyklad_namitka_dva_vyklady :
    namitkaPrijata true 5 4 2 = some false ∧
    namitkaPrijata false 5 4 2 = some true := by decide +kernel

/-- Výklad: sedmičlenný orgán, přítomni čtyři včetně napadeného. Podle jednoho čtení je orgán
usnášeníschopný a námitku zamítne, podle druhého usnášeníschopný není vůbec. -/
theorem vyklad_namitka_kvorum :
    namitkaPrijata true 7 4 2 = some false ∧
    namitkaPrijata false 7 4 2 = none := by decide +kernel

end Pravo.Spravni.Kus22b
