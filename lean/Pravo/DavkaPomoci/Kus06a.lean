import Pravo.Spravni.Kroky

-- Zákon 151/2025 Sb., § 17 a § 18: kdy majetek členů domácnosti vylučuje nárok na dávku
-- a jak se ze složek skládá výše dávky. Každá definice v jmenném prostoru Kroky odpovídá
-- jednomu step.. v popisu kusu. Dny jsou pořadová čísla z Kalendar.lean, částky v korunách,
-- složky dávky v haléřích.

namespace Pravo.DavkaPomoci.Kus06a
open Pravo.Spravni

/-- Proč vlastnictví stavby skončilo. -/
inductive Zanik where
  /-- Vlastnictví trvá, nebo skončilo jinak než exekucí (prodej, insolvence, darování). -/
  | jinak
  /-- Vlastnictví zaniklo z důvodu exekuce. -/
  | exekuce
deriving DecidableEq, Repr

/-- Stavba pro bydlení podle § 17 odst. 1, tedy i jednotka s bytem nebo rekreační stavba. -/
structure Stavba where
  /-- Podíl členů domácnosti na stavbě, čitatel. -/
  citatel : Nat
  /-- Podíl členů domácnosti na stavbě, jmenovatel. -/
  jmenovatel : Nat
  /-- Den, kdy vlastnictví skončilo, `none` když trvá. -/
  konec : Option Nat
  /-- Proč vlastnictví skončilo. -/
  duvod : Zanik
  /-- Členové domácnosti ji užívají, nebo do konce vlastnictví užívali, ke svému bydlení. -/
  bydli : Bool
deriving DecidableEq, Repr

/-- Dvě čtení slov „celou stavbu" u podílového spoluvlastnictví v § 17 odst. 1. -/
inductive VykladPodilu where
  /-- Počítá se každý podíl na stavbě, protože spoluvlastnictví je vždy k celé věci. -/
  | kazdyPodil
  /-- Počítá se jen stavba, kterou členové domácnosti mají celou. -/
  | celaStavba
deriving DecidableEq, Repr

/-- Dvě čtení výjimek v § 17 odst. 2 vůči stavbám prodaným v posledních dvanácti měsících. -/
inductive VykladVyjimek where
  /-- Výjimky platí jen pro stavby, které členové domácnosti stále vlastní. -/
  | jenVlastnene
  /-- Výjimky platí i pro stavby prodané během dvanácti měsíců před žádostí. -/
  | iProdane
deriving DecidableEq, Repr

/-- Dvě čtení slov „první podání žádosti" v § 17 odst. 2. -/
inductive VykladPrvniZadosti where
  /-- První žádost vůbec, i když byla zamítnuta. -/
  | prvniVubec
  /-- První žádost v současném období, kdy domácnost o dávku žádá. -/
  | prvniVRade
deriving DecidableEq, Repr

/-- Druh peněžních prostředků podle § 17 odst. 5 a 6. -/
inductive DruhProstredku where
  /-- Hotovost. -/
  | hotovost
  /-- Účet u banky a jiné obdobné instituce. -/
  | ucet
  /-- Daňově podporované spoření na stáří nebo pojištění dlouhodobé péče. -/
  | penzijni
  /-- Stavební spoření se státním příspěvkem. -/
  | stavebniSporeni
  /-- Prostředky získané z fundace. -/
  | fundace
  /-- Prostředky z veřejné sbírky. -/
  | sbirka
deriving DecidableEq, Repr

/-- Seznam staveb bez první, která splňuje podmínku. -/
def odeberPrvni (p : Stavba → Bool) : List Stavba → List Stavba
  | [] => []
  | s :: t => if p s then t else s :: odeberPrvni p t

namespace Kroky

/-- § 17 odst. 1: období dvanácti měsíců přede dnem podání žádosti začíná dnem stejného
označení o rok dřív. -/
def zacatekObdobi (zadost : Nat) : Nat :=
  let x := zCisla zadost
  (Datum.mk (x.r - 1) x.m (min x.d (dnuVMesici (x.r - 1) x.m))).cislo

/-- § 17 odst. 1: přihlíží se ke stavbě, kterou členové mají nebo v období dvanácti měsíců
měli ve vlastnictví nebo podílovém spoluvlastnictví, ne však ke stavbě, o kterou přišli
exekucí. -/
def stavbaSePosuzuje (vp : VykladPodilu) (zadost : Nat) (s : Stavba) : Bool :=
  let podil : Bool := match vp with
    | .kazdyPodil => 0 < s.citatel
    | .celaStavba => 0 < s.jmenovatel && s.jmenovatel ≤ s.citatel
  let vObdobi : Bool := match s.konec with
    | none => true
    | some k => zacatekObdobi zadost ≤ k
  let exekuce : Bool := match s.konec, s.duvod with
    | some _, .exekuce => true
    | _, _ => false
  podil && vObdobi && !exekuce

/-- § 17 odst. 2 věta první: nepřihlíží se k jedné stavbě, kterou členové užívají ke svému
bydlení. -/
def vyjimkaBydleni (vv : VykladVyjimek) (s : Stavba) : Bool :=
  s.bydli && (match vv with
    | .jenVlastnene => s.konec.isNone
    | .iProdane => true)

/-- § 17 odst. 2 věta druhá: po dobu ochrany se nepřihlíží k jedné stavbě, kterou členové
neužívají ke svému bydlení. -/
def vyjimkaNeuzivana (vv : VykladVyjimek) (s : Stavba) : Bool :=
  !s.bydli && (match vv with
    | .jenVlastnene => s.konec.isNone
    | .iProdane => true)

/-- § 17 odst. 2 věta druhá: tříletá ochrana běží od prvního podání žádosti. Jiné počátky
(nabytí stavby během dávky, zahrnutí nového člena) se předávají jako `prvniVRade`. -/
def pocatekOchrany (vz : VykladPrvniZadosti) (prvniVubec prvniVRade : Nat) : Nat :=
  match vz with
  | .prvniVubec => prvniVubec
  | .prvniVRade => prvniVRade

/-- § 17 odst. 2 věta druhá: ochrana trvá tři roky od počátku. -/
def ochranaTrva (pocatek den : Nat) : Bool :=
  pocatek ≤ den && den < pridejMesice pocatek 36

/-- § 17 odst. 1 a 2: domácnost je vyloučena, když po odečtení obou výjimek zbývá stavba,
ke které se přihlíží. -/
def vyloucenStavbou (vp : VykladPodilu) (vv : VykladVyjimek) (zadost : Nat)
    (pocatek : Option Nat) (stavby : List Stavba) : Bool :=
  let posuzovane := stavby.filter (stavbaSePosuzuje vp zadost)
  let poBydleni := odeberPrvni (vyjimkaBydleni vv) posuzovane
  let zbytek := match pocatek with
    | some p => if ochranaTrva p zadost then odeberPrvni (vyjimkaNeuzivana vv) poBydleni
                else poBydleni
    | none => poBydleni
  !zbytek.isEmpty

/-- § 17 odst. 3: domácnost je vyloučena, má-li víc osobních automobilů než zletilých členů. -/
def vyloucenAuty (auta zletili : Nat) : Bool := zletili < auta

/-- § 17 odst. 5 a 6: do peněžních prostředků se počítá hotovost a účty, ne penzijní a
stavební spoření, prostředky z fundace a z veřejných sbírek. -/
def zapocitatelny : DruhProstredku → Bool
  | .hotovost => true
  | .ucet => true
  | .penzijni => false
  | .stavebniSporeni => false
  | .fundace => false
  | .sbirka => false

/-- § 17 odst. 4 a 5: souhrn peněžních prostředků všech členů domácnosti. -/
def souhrnProstredku : List (DruhProstredku × Nat) → Nat
  | [] => 0
  | (d, c) :: t => (if zapocitatelny d then c else 0) + souhrnProstredku t

/-- § 17 odst. 4 písm. a) až e): hranice podle počtu členů domácnosti. -/
def limitProstredku (clenu : Nat) : Nat :=
  match clenu with
  | 0 | 1 => 200000
  | 2 => 250000
  | 3 => 300000
  | 4 => 350000
  | _ => 400000

/-- § 17 odst. 4: domácnost je vyloučena, když souhrn prostředků hranici přesahuje. -/
def vyloucenProstredky (clenu : Nat) (prostredky : List (DruhProstredku × Nat)) : Bool :=
  limitProstredku clenu < souhrnProstredku prostredky

/-- § 18: dávka na měsíc je součet složek v haléřích zaokrouhlený na celé koruny nahoru. -/
def vyseDavky (bydleni zivobyti bonus pracovni : Nat) : Nat :=
  (bydleni + zivobyti + bonus + pracovni + 99) / 100

end Kroky

/-- Happy: domácnost bydlí ve vlastním bytě a jinou stavbu nemá, nárok nevylučuje. -/
theorem happy_vlastni_byt_kde_bydli :
    Kroky.vyloucenStavbou .kazdyPodil .jenVlastnene (den 2026 12 15) (some (den 2026 12 15))
      [⟨1, 1, none, .jinak, true⟩] = false := by decide +kernel

/-- Failing: vedle bytu, kde bydlí, vlastní celou chatu i celou zděděnou chalupu. Tříletá
ochrana kryje jen jednu z nich. -/
theorem failing_byt_chata_chalupa :
    Kroky.vyloucenStavbou .kazdyPodil .jenVlastnene (den 2026 12 15) (some (den 2026 12 15))
      [⟨1, 1, none, .jinak, true⟩, ⟨1, 1, none, .jinak, false⟩, ⟨1, 1, none, .jinak, false⟩]
      = true := by decide +kernel

/-- Happy: dům prodaný 30. 11. 2025 je mimo dvanáct měsíců před žádostí 15. 12. 2026. -/
theorem happy_prodej_pred_vice_nez_rokem :
    Kroky.vyloucenStavbou .kazdyPodil .jenVlastnene (den 2026 12 15) (some (den 2026 12 15))
      [⟨1, 1, some (den 2025 11 30), .jinak, true⟩] = false := by decide +kernel

/-- Failing a sviňárna: o domov přišli 3. 8. 2026. Při exekuci se k němu nepřihlíží, při
prodeji v insolvenci nebo dobrovolném prodeji na splacení dluhů ano a nárok zaniká. -/
theorem failing_insolvence_na_rozdil_od_exekuce :
    Kroky.vyloucenStavbou .kazdyPodil .jenVlastnene (den 2026 12 15) (some (den 2026 12 15))
      [⟨1, 1, some (den 2026 8 3), .exekuce, true⟩] = false ∧
    Kroky.vyloucenStavbou .kazdyPodil .jenVlastnene (den 2026 12 15) (some (den 2026 12 15))
      [⟨1, 1, some (den 2026 8 3), .jinak, true⟩] = true := by decide +kernel

/-- Výklad: domácnost bydlí v nájmu a zdědila šestinu domu a osminu chaty. Počítá-li se
každý podíl, ochrana kryje jen jeden a nárok zaniká. Počítá-li se jen celá stavba, nárok
trvá. -/
theorem vyklad_podil_na_stavbe :
    Kroky.vyloucenStavbou .kazdyPodil .jenVlastnene (den 2026 12 15) (some (den 2026 12 15))
      [⟨1, 6, none, .jinak, false⟩, ⟨1, 8, none, .jinak, false⟩] = true ∧
    Kroky.vyloucenStavbou .celaStavba .jenVlastnene (den 2026 12 15) (some (den 2026 12 15))
      [⟨1, 6, none, .jinak, false⟩, ⟨1, 8, none, .jinak, false⟩] = false := by decide +kernel

/-- Výklad: rodina 3. 8. 2026 prodala jediný byt, ve kterém bydlela, a teď je v nájmu.
Platí-li výjimka jen pro stavby, které stále vlastní, nárok nemá. Platí-li i pro prodané,
nárok má. -/
theorem vyklad_prodany_domov :
    Kroky.vyloucenStavbou .kazdyPodil .jenVlastnene (den 2026 12 15) (some (den 2026 12 15))
      [⟨1, 1, some (den 2026 8 3), .jinak, true⟩] = true ∧
    Kroky.vyloucenStavbou .kazdyPodil .iProdane (den 2026 12 15) (some (den 2026 12 15))
      [⟨1, 1, some (den 2026 8 3), .jinak, true⟩] = false := by decide +kernel

/-- Výklad: domácnost poprvé žádala 15. 1. 2026 a byla zamítnuta, znovu žádá 1. 3. 2029.
Vlastní celý zděděný dům, ve kterém nebydlí. Běží-li ochrana od první žádosti vůbec,
skončila 15. 1. 2029 a nárok není. Běží-li od nové žádosti, nárok je. -/
theorem vyklad_prvni_zadost :
    Kroky.vyloucenStavbou .kazdyPodil .jenVlastnene (den 2029 3 1)
      (some (Kroky.pocatekOchrany .prvniVubec (den 2026 1 15) (den 2029 3 1)))
      [⟨1, 1, none, .jinak, false⟩] = true ∧
    Kroky.vyloucenStavbou .kazdyPodil .jenVlastnene (den 2029 3 1)
      (some (Kroky.pocatekOchrany .prvniVRade (den 2026 1 15) (den 2029 3 1)))
      [⟨1, 1, none, .jinak, false⟩] = false := by decide +kernel

/-- Happy: dva zletilí a dvě auta, nárok trvá. -/
theorem happy_auto_na_dospeleho : Kroky.vyloucenAuty 2 2 = false := by decide +kernel

/-- Failing: jeden zletilý a dvě auta, nárok zaniká. -/
theorem failing_dve_auta_jeden_dospely : Kroky.vyloucenAuty 2 1 = true := by decide +kernel

/-- Happy: dvoučlenná domácnost má přesně 250 000 Kč, hranici nepřesahuje. -/
theorem happy_prostredky_na_hranici :
    Kroky.vyloucenProstredky 2 [(.ucet, 240000), (.hotovost, 10000)] = false := by decide +kernel

/-- Failing: o korunu víc a nárok zaniká. -/
theorem failing_prostredky_o_korunu_vic :
    Kroky.vyloucenProstredky 2 [(.ucet, 240000), (.hotovost, 10001)] = true := by decide +kernel

/-- Happy: penzijní spoření a stavební spoření se do hranice jednočlenné domácnosti nepočítají. -/
theorem happy_penzijni_se_nepocita :
    Kroky.vyloucenProstredky 1
      [(.ucet, 150000), (.penzijni, 300000), (.stavebniSporeni, 120000)] = false := by
  decide +kernel

/-- Happy: složky 5 120,50 + 4 000 + 0 + 1 000,01 Kč dají dávku 10 121 Kč. -/
theorem happy_davka_zaokrouhleni : Kroky.vyseDavky 512050 400000 0 100001 = 10121 := by
  decide +kernel

end Pravo.DavkaPomoci.Kus06a
