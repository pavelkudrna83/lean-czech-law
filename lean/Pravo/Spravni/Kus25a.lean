import Pravo.Spravni.Kroky

-- § 143 a 144 správního řádu (500/2004 Sb.): řízení na místě a řízení s velkým počtem
-- účastníků. Každá definice v Kroky odpovídá jednomu step.. v popisu.

namespace Pravo.Spravni.Kus25a
open Pravo.Spravni

/-- Důvod, pro který úřední osoba chce uložit povinnost na místě. -/
inductive Duvod where
  /-- Bezprostřední nebezpečí pro život nebo zdraví, vážná majetková újma nebo náhlá havárie. -/
  | nebezpeci
  /-- Důvodná obava, že se povinný bude splnění vyhýbat. -/
  | vyhybani
  /-- Záruka za splnění povinnosti, předběžné nebo pořádkové opatření. -/
  | opatreni
  /-- Řízení navazující na výkon dozoru. -/
  | dozor
  /-- Žádný z důvodů podle § 143 odst. 1. -/
  | zadny
deriving DecidableEq

/-- Kdo je účastníkem řízení z pohledu doručování. -/
inductive Ucastnik where
  /-- Účastník podle § 27 odst. 1 a zda ho správní orgán zná. -/
  | hlavni (znamy : Bool)
  /-- Účastník podle § 27 odst. 2. -/
  | dotceny
deriving DecidableEq

/-- Jak se účastníkovi doručuje. -/
inductive Zpusob where
  | jednotlive
  | vyhlaskou
deriving DecidableEq

namespace Kroky

/-- § 143 odst. 1, 2 a 4: povinnost lze uložit rozhodnutím na místě jen z vyjmenovaného
důvodu, po zjištění stavu věci, a nejde-li o příkaz na místě. -/
def lzeNaMiste (duvod : Duvod) (zjistenStav prikaz : Bool) : Bool :=
  duvod != .zadny && zjistenStav && !prikaz

/-- § 143 odst. 2: odvolání proti rozhodnutí vyhlášenému na místě nemá odkladný účinek,
pokud zvláštní zákon nestanoví jinak. -/
def odkladnyUcinek (zvlastniZakon : Bool) : Bool := zvlastniZakon

/-- § 143 odst. 2: od kterého dne se počítá lhůta k odvolání, text kusu nerozhoduje.
Parametr `odVyhotoveni` volí výklad, že rozhodující je doručení písemného vyhotovení. -/
def vcasOdvolaniNaMiste (odVyhotoveni : Bool) (vyhlaseni doruceniVyhotoveni podani : Nat) : Bool :=
  Pravo.Spravni.Kroky.vcasOdvolani vyhlaseni (if odVyhotoveni then doruceniVyhotoveni else vyhlaseni) podani

/-- § 143 odst. 2: povinnost bez odkladného účinku se plní dřív, než účastník dostane
písemné vyhotovení s odůvodněním. Vrací počet dní, kdy plní bez písemného rozhodnutí. -/
def dnyBezVyhotoveni (zvlastniZakon : Bool) (vyhlaseni doruceniVyhotoveni : Nat) : Nat :=
  if odkladnyUcinek zvlastniZakon then 0 else doruceniVyhotoveni - vyhlaseni

/-- § 144 odst. 1: řízení s velkým počtem účastníků má více než 30 účastníků, nestanoví-li
zvláštní zákon jinou hranici. -/
def velkyPocet (hranice : Option Nat) (pocet : Nat) : Bool :=
  decide (hranice.getD 30 < pocet)

/-- § 144 odst. 2: lhůta ve veřejné vyhlášce nesmí být kratší než 15 dnů ode dne vyvěšení.
Zda se den vyvěšení počítá, text nerozhoduje, proto je to parametr `vcetneDneVyveseni`.
Výklad podle § 40 počítá od následujícího dne. -/
def lhutaVyhlaskyOk (vcetneDneVyveseni : Bool) (vyveseni konecLhuty : Nat) : Bool :=
  if vcetneDneVyveseni then decide (vyveseni + 14 ≤ konecLhuty)
  else decide (Pravo.Spravni.Kroky.konecDny vyveseni 15 ≤ konecLhuty)

/-- § 144 odst. 2: řízení je zahájeno uplynutím lhůty ve vyhlášce, pokud lhůta vyhovuje. -/
def zahajeni (vcetneDneVyveseni : Bool) (vyveseni konecLhuty : Nat) : Option Nat :=
  if lhutaVyhlaskyOk vcetneDneVyveseni vyveseni konecLhuty then some konecLhuty else none

/-- § 144 odst. 3: po zveřejnění konceptu lze uplatnit jen námitku, kterou účastník nemohl
uplatnit dříve. Zda „mohl" znamená formální možnost od zahájení řízení, nebo skutečnou
znalost o řízení, text nerozhoduje, proto je to parametr `formalne`. -/
def namitkaPripustna (formalne : Bool) (vznikDuvodu zahajeni dozvedelSe koncept : Nat) : Bool :=
  let mohlOd := if formalne then max vznikDuvodu zahajeni else max vznikDuvodu dozvedelSe
  decide (koncept ≤ mohlOd)

/-- § 144 odst. 4: jeden opatrovník pro více účastníků jen tehdy, když si jejich zájmy
neodporují. -/
def spolecnyOpatrovnik (zajmyVeSporu : Bool) : Bool := !zajmyVeSporu

/-- § 144 odst. 5: lhůta k vyjádření k odvolání ve veřejné vyhlášce nejméně 5 dnů. -/
def lhutaVyjadreniOk (vyveseni konecLhuty : Nat) : Bool :=
  decide (Pravo.Spravni.Kroky.konecDny vyveseni 5 ≤ konecLhuty)

/-- § 144 odst. 6: veřejnou vyhláškou lze doručovat všem kromě známých účastníků podle
§ 27 odst. 1, kterým se doručuje jednotlivě. -/
def zpusobDoruceni : Ucastnik → Zpusob
  | .hlavni true => .jednotlive
  | .hlavni false => .vyhlaskou
  | .dotceny => .vyhlaskou

/-- § 144 odst. 6 a § 83 odst. 1: lhůta k odvolání účastníka podle § 27 odst. 2 běží od
doručení vyhláškou, i když se o rozhodnutí dozvěděl později. -/
def vcasOdvolaniUcastnika (u : Ucastnik) (vydani doruceniVyhlaskou dozvedelSe podani : Nat) : Bool :=
  match zpusobDoruceni u with
  | .vyhlaskou => Pravo.Spravni.Kroky.vcasOdvolani vydani doruceniVyhlaskou podani
  | .jednotlive => Pravo.Spravni.Kroky.vcasOdvolani vydani dozvedelSe podani

end Kroky

open Kroky

/-- Happy: při bezprostředním nebezpečí a zjištěném stavu věci lze povinnost uložit na místě. -/
theorem happy_povinnost_na_miste :
    lzeNaMiste .nebezpeci true false = true := by decide +kernel

/-- Failing: bez zákonného důvodu povinnost na místě uložit nelze. -/
theorem failing_bez_duvodu :
    lzeNaMiste .zadny true false = false := by decide +kernel

/-- Failing: bez zjištění stavu věci povinnost na místě uložit nelze. -/
theorem failing_bez_zjisteni_stavu :
    lzeNaMiste .vyhybani false false = false := by decide +kernel

/-- Happy: 31 účastníků je řízení s velkým počtem účastníků. -/
theorem happy_velky_pocet :
    velkyPocet none 31 = true := by decide +kernel

/-- Failing: 30 účastníků ještě není řízení s velkým počtem účastníků. -/
theorem failing_tricet_ucastniku :
    velkyPocet none 30 = false := by decide +kernel

/-- Happy: vyhláška vyvěšená v úterý 1. 12. 2026 s lhůtou do středy 16. 12. vyhoví oběma výkladům. -/
theorem happy_vyhlaska_patnact_dni :
    zahajeni false (den 2026 12 1) (den 2026 12 16) = some (den 2026 12 16) := by decide +kernel

/-- Failing: lhůta do 10. 12. je kratší než 15 dnů a řízení tak zahájeno není. -/
theorem failing_vyhlaska_kratka_lhuta :
    zahajeni true (den 2026 12 1) (den 2026 12 10) = none := by decide +kernel

/-- Výklad: vyhláška vyvěšená v úterý 1. 12. 2026 s lhůtou do 15. 12. Počítá-li se den
vyvěšení, lhůta vyhoví a řízení je zahájeno. Počítá-li se podle § 40 od dalšího dne, je o den
kratší a řízení zahájeno není. -/
theorem vyklad_vyhlaska_den_vyveseni :
    zahajeni true (den 2026 12 1) (den 2026 12 15) = some (den 2026 12 15) ∧
    zahajeni false (den 2026 12 1) (den 2026 12 15) = none := by decide +kernel

/-- Výklad: rozhodnutí vyhlášené ústně 1. 12. 2026, písemné vyhotovení doručené 14. 12.,
odvolání podané 22. 12. Počítá-li se lhůta od ústního vyhlášení, je pozdě. Počítá-li se
od doručení vyhotovení, je včas. -/
theorem vyklad_odvolani_na_miste :
    vcasOdvolaniNaMiste false (den 2026 12 1) (den 2026 12 14) (den 2026 12 22) = false ∧
    vcasOdvolaniNaMiste true (den 2026 12 1) (den 2026 12 14) (den 2026 12 22) = true := by
  decide +kernel

/-- Failing: povinnost vyhlášená 1. 12. 2026 se plní hned, písemné vyhotovení s odůvodněním
dorazí až 21. 12. Účastník dvacet dní plní a nemá v ruce, proč. -/
theorem failing_plneni_bez_vyhotoveni :
    dnyBezVyhotoveni false (den 2026 12 1) (den 2026 12 21) = 20 := by decide +kernel

/-- Happy: dá-li zvláštní zákon odvolání odkladný účinek, účastník neplní dřív, než má
rozhodnutí v ruce. -/
theorem happy_odkladny_ucinek_zvlastni_zakon :
    dnyBezVyhotoveni true (den 2026 12 1) (den 2026 12 21) = 0 := by decide +kernel

/-- Výklad: řízení zahájeno vyhláškou 16. 11. 2026, soused se o něm dozvěděl 10. 12., koncept
zveřejněn 14. 12. Při formálním výkladu svou námitku ztratil, při výkladu podle skutečné
znalosti ji uplatnit může. -/
theorem vyklad_namitka_po_konceptu :
    namitkaPripustna true (den 2026 11 1) (den 2026 11 16) (den 2026 12 20) (den 2026 12 14) = false ∧
    namitkaPripustna false (den 2026 11 1) (den 2026 11 16) (den 2026 12 20) (den 2026 12 14) = true := by
  decide +kernel

/-- Happy: lhůta k vyjádření k odvolání od 1. 12. 2026 do 7. 12. vyhoví. -/
theorem happy_lhuta_vyjadreni :
    lhutaVyjadreniOk (den 2026 12 1) (den 2026 12 7) = true := by decide +kernel

/-- Failing: lhůta k vyjádření do 4. 12. je kratší než pět dnů. -/
theorem failing_lhuta_vyjadreni :
    lhutaVyjadreniOk (den 2026 12 1) (den 2026 12 4) = false := by decide +kernel

/-- Happy: zájmy si neodporují, jeden opatrovník smí zastupovat více účastníků. -/
theorem happy_spolecny_opatrovnik :
    spolecnyOpatrovnik false = true := by decide +kernel

/-- Failing: protichůdné zájmy vylučují společného opatrovníka. -/
theorem failing_spolecny_opatrovnik :
    spolecnyOpatrovnik true = false := by decide +kernel

/-- Happy: známému účastníkovi podle § 27 odst. 1 se doručuje jednotlivě a odvolání 15 dnů
po převzetí je včas. -/
theorem happy_znamy_ucastnik_jednotlive :
    vcasOdvolaniUcastnika (.hlavni true) (den 2026 11 2) (den 2026 11 20) (den 2026 12 1)
      (den 2026 12 16) = true := by decide +kernel

/-- Failing: rozhodnutí vydané 2. 11. 2026 bylo sousedovi podle § 27 odst. 2 doručeno jen
vyhláškou 20. 11., lhůta k odvolání skončila v pondělí 7. 12. Soused se o rozhodnutí dozvěděl
10. 12. a odvolání podané 14. 12. je opožděné. Známý účastník podle § 27 odst. 1, který
rozhodnutí převzal 10. 12., by se týž den odvolal včas. -/
theorem failing_soused_vyhlaskou :
    vcasOdvolaniUcastnika .dotceny (den 2026 11 2) (den 2026 11 20) (den 2026 12 10)
      (den 2026 12 14) = false ∧
    vcasOdvolaniUcastnika (.hlavni true) (den 2026 11 2) (den 2026 11 20) (den 2026 12 10)
      (den 2026 12 14) = true := by decide +kernel

end Pravo.Spravni.Kus25a
