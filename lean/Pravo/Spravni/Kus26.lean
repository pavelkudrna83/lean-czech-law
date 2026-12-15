import Pravo.Spravni.Kroky

-- Pravidla § 147 až § 150 správního řádu (500/2004 Sb.): záruka za splnění povinnosti,
-- mezitímní rozhodnutí, rozhodnutí podmíněné závazným stanoviskem a příkaz. Každá definice
-- v jmenném prostoru Kroky odpovídá jednomu step.. v popisu kus26.flowbiz.

namespace Pravo.Spravni.Kus26
open Pravo.Spravni

/-- Odkud pochází povinnost, kterou záruka zajišťuje. -/
inductive Zdroj where
  /-- § 147 odst. 1: povinnost, která může být uložena v řízení. -/
  | rizeni
  /-- § 147 odst. 2: povinnost, která vznikne využitím oprávnění z rozhodnutí. -/
  | opravneni
deriving DecidableEq, Repr

/-- Jak číst § 147 odst. 5 u záruky podle odstavce 2. -/
inductive Vyklad where
  /-- Doslovně: povinnost v řízení uložena nebyla, záruka se tedy vrací. -/
  | doslovny
  /-- Účelově: záruka se drží, dokud povinnost z využití oprávnění není splněna. -/
  | ucelovy
deriving DecidableEq, Repr

/-- Co se se zárukou stane po skončení. -/
inductive Osud where
  | vraci
  | drzi
  | propada
deriving DecidableEq, Repr

namespace Kroky

/-- § 147 odst. 1 a 2: záruku lze přijmout na žádost nebo uložit, stanoví-li to zvláštní
zákon, a jen když může přispět k zajištění účelu řízení. -/
def lzeZaruku (prispeje pozadal zvlastniZakon : Bool) : Bool :=
  prispeje && (pozadal || zvlastniZakon)

/-- § 147 odst. 3: odvolat se proti rozhodnutí o záruce může jen účastník, kterému se
rozhodnutí oznamuje. Odvolání nemá odkladný účinek, záruka se tedy skládá hned. -/
def muzeOdvolatZaruka (oznamenoJemu : Bool) : Bool := oznamenoJemu

/-- § 147 odst. 2 a 4: řízení o žádosti se zastaví, když žadatel v určené lhůtě nesložil
záruku, kterou správní orgán přijal na jeho žádost. -/
def zastavitProNeslozeni (prijataNaPozadani : Bool) (konecLhuty : Nat) (slozeno : Option Nat) : Bool :=
  prijataNaPozadani &&
    match slozeno with
    | some d => konecLhuty < d
    | none => true

/-- § 147 odst. 5: záruka se vrací, byla-li uložená povinnost splněna, nebo když povinnost
v řízení uložena nebyla. U záruky podle odstavce 2 se povinnost v řízení neukládá, zda se
záruka vrací hned, záleží na výkladu. -/
def zarukaSeVraci (v : Vyklad) (z : Zdroj) (ulozena splnena : Bool) : Osud :=
  if splnena then .vraci
  else if !ulozena then
    match z, v with
    | .opravneni, .ucelovy => .drzi
    | _, _ => .vraci
  else .propada

/-- § 147 odst. 5: nesplní-li se povinnost ve lhůtě, peněžitá záruka propadne celá. Vrací se
jen při splnění. Vrací částku, která se složiteli vrátí. -/
def vratitPenezite (zaruka povinnost splneno : Nat) : Nat :=
  if povinnost ≤ splneno then zaruka else 0

/-- § 147 odst. 6: nepeněžitá záruka se prodá na uspokojení pohledávky a přebytek po
odečtení nákladů ocenění a prodeje se vrátí složiteli. -/
def vratitNepenezite (vytezek naklady povinnost splneno : Nat) : Nat :=
  vytezek - naklady - (povinnost - splneno)

/-- § 148 odst. 1: mezitímní rozhodnutí nebo rozhodnutí v části věci jen, když to umožňuje
povaha věci a je to účelné. -/
def lzeCastecne (povahaUmoznuje ucelne : Bool) : Bool := povahaUmoznuje && ucelne

/-- § 148 odst. 2: o zbytku věci se rozhoduje až po právní moci dílčího rozhodnutí. -/
def lzeOZbytku (pravniMoc : Option Nat) (dnes : Nat) : Bool :=
  match pravniMoc with
  | some p => p ≤ dnes
  | none => false

/-- § 149 odst. 2: řízení se přeruší, když orgán ví o řízení, v němž má vzniknout závazné
stanovisko. -/
def prerusitKvuliStanovisku (dozvedelSe : Bool) : Bool := dozvedelSe

/-- § 149 odst. 3: stanovisko, které brání vyhovět žádosti, vede k zamítnutí bez dalšího
dokazování. -/
def zamitnoutPodleStanoviska (rizeniOZadosti stanoviskoBrani : Bool) : Bool :=
  rizeniOZadosti && stanoviskoBrani

/-- § 149 odst. 4: po dobu, kdy stanovisko přezkoumává nadřízený dotčeného orgánu, lhůta
odvolacího orgánu neběží. Délka lhůty podle § 88 je parametr `dny`. -/
def konecSeStavenim (zacatek dny staveno : Nat) : Nat :=
  Kroky.konecDny (zacatek + staveno) dny

/-- § 149 odst. 6: zrušení nebo změna stanoviska po právní moci rozhodnutí je důvodem obnovy. -/
def duvodObnovy (denZmeny : Nat) (pravniMoc : Option Nat) : Bool :=
  match pravniMoc with
  | some p => p ≤ denZmeny
  | none => false

/-- § 150 odst. 1: příkazem lze uložit povinnost v řízení z moci úřední nebo ve sporném
řízení, když orgán považuje skutková zjištění za dostatečná. -/
def lzePrikaz (zMociUredni sporne dostatecne : Bool) : Bool :=
  (zMociUredni || sporne) && dostatecne

/-- § 150 odst. 2: kontrolní protokol stačí jako jediný podklad, když ho pořídil týž příslušný
orgán, osobou způsobilou být oprávněnou úřední osobou, kontrolovaný se s ním seznámil nebo
byl vyzván, námitky jsou vyřízeny a o obsahu nejsou pochybnosti. -/
def protokolStaci (tyzOrgan zpusobilaOsoba seznamenNeboVyzvan namitkyVyrizeny bezPochybnosti : Bool) : Bool :=
  tyzOrgan && zpusobilaOsoba && seznamenNeboVyzvan && namitkyVyrizeny && bezPochybnosti

/-- § 150 odst. 3: odpor do osmi dnů od oznámení příkazu. -/
def vcasOdpor (oznameni podani : Nat) : Bool :=
  oznameni ≤ podani && podani ≤ Kroky.konecDny oznameni 8

/-- § 150 odst. 3: příkaz, proti němuž nebyl včas podán odpor, je pravomocný. -/
def pravomocnyPrikaz (oznameni : Nat) (odpor : Option Nat) : Bool :=
  match odpor with
  | some p => !vcasOdpor oznameni p
  | none => true

/-- § 150 odst. 5: příkaz na místě, je-li účastník přítomen, plně uzná důvody a jde o peníze
do 10 000 Kč nebo o nepeněžité plnění proveditelné ihned. -/
def lzeNaMiste (pritomen uznal : Bool) (castka : Option Nat) (ihned : Bool) : Bool :=
  pritomen && uznal &&
    match castka with
    | some c => c ≤ 10000
    | none => ihned

end Kroky

open Kroky

/-- Happy: záruku přijatou na žádost žadatel složil poslední den lhůty, řízení pokračuje. -/
theorem happy_zaruka_slozena_vcas :
    zastavitProNeslozeni true (den 2026 12 18) (some (den 2026 12 18)) = false := by decide +kernel

/-- Failing: záruka složená den po určené lhůtě znamená zastavení řízení o žádosti. -/
theorem failing_zaruka_slozena_pozde :
    zastavitProNeslozeni true (den 2026 12 18) (some (den 2026 12 21)) = true := by decide +kernel

/-- Happy: povinnost 1 000 Kč splněná celá, peněžitá záruka 5 000 Kč se vrací celá. -/
theorem happy_penezita_zaruka_vracena :
    vratitPenezite 5000 1000 1000 = 5000 := by decide +kernel

/-- Failing: z povinnosti 1 000 Kč chybí 100 Kč a peněžitá záruka 5 000 Kč propadne celá. -/
theorem failing_penezita_propadne_cela :
    vratitPenezite 5000 1000 900 = 0 := by decide +kernel

/-- Výklad: stejná situace u nepeněžité záruky v hodnotě 5 000 Kč s náklady prodeje 500 Kč,
složitel dostane zpět 4 400 Kč. Peněžitý složitel nedostane nic. -/
theorem vyklad_nepenezita_vraci_prebytek :
    vratitNepenezite 5000 500 1000 900 = 4400 ∧ vratitPenezite 5000 1000 900 = 0 := by decide +kernel

/-- Výklad: záruka podle odst. 2, oprávnění ještě nevyužito. Doslovně se vrací hned,
protože povinnost v řízení uložena nebyla. -/
theorem vyklad_opravneni_doslovne_vraci :
    zarukaSeVraci .doslovny .opravneni false false = .vraci := by decide +kernel

/-- Výklad: tatáž situace podle účelu ustanovení, záruka zůstává u úřadu. -/
theorem vyklad_opravneni_ucelove_drzi :
    zarukaSeVraci .ucelovy .opravneni false false = .drzi := by decide +kernel

/-- Happy: o zbytku věci lze rozhodnout po právní moci mezitímního rozhodnutí. -/
theorem happy_zbytek_po_pravni_moci :
    lzeOZbytku (some (den 2026 12 10)) (den 2026 12 15) = true := by decide +kernel

/-- Failing: před právní mocí o zbytku věci rozhodnout nelze. -/
theorem failing_zbytek_pred_pravni_moci :
    lzeOZbytku (some (den 2026 12 20)) (den 2026 12 15) = false := by decide +kernel

/-- Happy: třicetidenní lhůta od 1. 12. 2026 se o dvacet dní přezkumu stanoviska posune
z 31. 12. 2026 na 20. 1. 2027. -/
theorem happy_staveni_lhuty_stanovisko :
    konecSeStavenim (den 2026 12 1) 30 0 = den 2026 12 31 ∧
    konecSeStavenim (den 2026 12 1) 30 20 = den 2027 1 20 := by decide +kernel

/-- Happy: změna stanoviska po právní moci rozhodnutí je důvodem obnovy. -/
theorem happy_obnova_po_zmene_stanoviska :
    duvodObnovy (den 2026 12 15) (some (den 2026 11 2)) = true := by decide +kernel

/-- Happy: příkaz oznámen v pondělí 7. 12. 2026, odpor v úterý 15. 12. je osmý den. -/
theorem happy_odpor_osmy_den :
    vcasOdpor (den 2026 12 7) (den 2026 12 15) = true := by decide +kernel

/-- Failing: odpor ve středu 16. 12. je opožděný a příkaz je pravomocný. -/
theorem failing_odpor_devaty_den :
    vcasOdpor (den 2026 12 7) (den 2026 12 16) = false ∧
    pravomocnyPrikaz (den 2026 12 7) (some (den 2026 12 16)) = true := by decide +kernel

/-- Happy: osmý den je Štědrý den, lhůta pro odpor končí v pondělí 28. 12. 2026. -/
theorem happy_odpor_pres_vanoce :
    vcasOdpor (den 2026 12 16) (den 2026 12 28) = true := by decide +kernel

/-- Happy: přítomný účastník uzná přestupek, pokuta 10 000 Kč jde vydat na místě. -/
theorem happy_prikaz_na_miste :
    lzeNaMiste true true (some 10000) false = true := by decide +kernel

/-- Failing: pokuta 10 001 Kč na místě vydat nejde. -/
theorem failing_prikaz_na_miste_nad_limit :
    lzeNaMiste true true (some 10001) false = false := by decide +kernel

/-- Failing: protokol, s nímž kontrolovaný nebyl seznámen ani k tomu vyzván, nestačí. -/
theorem failing_protokol_bez_seznameni :
    protokolStaci true true false true true = false := by decide +kernel

end Pravo.Spravni.Kus26
