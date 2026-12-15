import Pravo.Spravni.Kroky

-- Pravidla správního řádu (500/2004 Sb.) § 49 až 55: ústní jednání, podklady pro rozhodnutí
-- a dokazování listinou, ohledáním a svědeckou výpovědí. Každá definice v Kroky odpovídá
-- jednomu step.. v popisu.

namespace Pravo.Spravni.Kus09
open Pravo.Spravni

/-- Jak číst pětidenní předstih v § 49 odst. 1: od odeslání pozvánky, nebo od jejího doručení. -/
inductive VykladPredstihu where
  | odeslani
  | doruceni
deriving DecidableEq, Repr

/-- Důvod, pro který svědek nesmí vypovídat nebo smí výpověď odepřít (§ 55 odst. 2 až 4). -/
inductive Prekazka where
  /-- Utajovaná skutečnost, svědek zproštěn nebo ne. -/
  | utajovane (zprosten : Bool)
  /-- Státem uložená nebo uznaná mlčenlivost, svědek zproštěn nebo ne. -/
  | mlcenlivost (zprosten : Bool)
  /-- Výpověď by přivodila stíhání svědkovi nebo osobě blízké. -/
  | stihani
  | zadna
deriving DecidableEq, Repr

namespace Kroky

/-- § 49 odst. 1 věta první: ústní jednání se nařídí, když to stanoví zákon nebo když je
nezbytné ke splnění účelu řízení a uplatnění práv účastníků. -/
def naridit (zakonStanovi nezbytne : Bool) : Bool := zakonStanovi || nezbytne

/-- § 49 odst. 1 věta druhá a třetí: účastník musí být o jednání uvědomen nejméně pět dní
předem, ledaže hrozí nebezpečí z prodlení nebo se práva účasti vzdal. Text neříká, zda se
předstih měří od odeslání, nebo od doručení, proto je to parametr `vyklad`. -/
def vcasUvedomen (vyklad : VykladPredstihu) (odeslano : Nat) (doruceni : Doruceni)
    (jednani : Nat) (hroziProdleni vzdalSe : Bool) : Bool :=
  hroziProdleni || vzdalSe ||
    match vyklad with
    | .odeslani => odeslano + 5 ≤ jednani
    | .doruceni => Pravo.Spravni.Kroky.denDoruceni false doruceni + 5 ≤ jednani

/-- § 49 odst. 2 věta první: jednání je neveřejné, ledaže zákon nebo správní orgán určí jinak. -/
def verejne (zakonStanovi organUrcil : Bool) : Bool := zakonStanovi || organUrcil

/-- § 49 odst. 3: návrhu účastníka podle § 27 odst. 1 na veřejné jednání se vyhoví, nemůže-li
vzniknout újma ostatním účastníkům a nebrání-li tomu ochrana podle odstavce 2 věty druhé. -/
def vyhovetNavrhuNaVerejnost (ucastnik27odst1 muzeVzniknoutUjma braniOchrana : Bool) : Bool :=
  ucastnik27odst1 && !muzeVzniknoutUjma && !braniOchrana

/-- § 49 odst. 4: usnesení o návrhu na veřejné jednání se jen poznamená do spisu. Navrhovatel
se o výsledku dozví, jen když sám nahlédne do spisu. -/
def navrhovatelSeDozvi (nahlizelDoSpisu : Bool) : Bool := nahlizelDoSpisu

/-- § 50 odst. 2 věta druhá: na žádost účastníka mu úřad dovolí opatřit podklady sám, nemůže-li
to ohrozit účel řízení. -/
def opatriUcastnik (pozadal ohroziUcel : Bool) : Bool := pozadal && !ohroziUcel

/-- § 50 odst. 3: v řízení z moci úřední o uložení povinnosti zjišťuje úřad i bez návrhu
okolnosti ve prospěch i v neprospěch dotčeného. -/
def zjistovatIVProspech (zMociUredni ukladaPovinnost : Bool) : Bool :=
  zMociUredni && ukladaPovinnost

/-- § 51 odst. 1: důkazní prostředek lze užít, je-li vhodný a nebyl získán ani proveden
v rozporu s právními předpisy. -/
def pripustnyDukaz (vhodny protipravni : Bool) : Bool := vhodny && !protipravni

/-- § 51 odst. 2: o dokazování mimo jednání musí být účastník vyrozuměn včas. Text žádný počet
dní neuvádí, proto je minimální předstih parametr `minPredstih`. -/
def vcasVyrozumen (minPredstih vyrozumeni dokazovani : Nat) (hroziProdleni vzdalSe : Bool) :
    Bool :=
  hroziProdleni || vzdalSe || vyrozumeni + minPredstih ≤ dokazovani

/-- § 51 odst. 3: po zjištění skutečnosti, která znemožňuje žádosti vyhovět, se dál nedokazuje. -/
def dalsiDokazovani (prekazkaZjistena : Bool) : Bool := !prekazkaZjistena

/-- § 52: úřad provede důkazy potřebné ke zjištění stavu věci bez ohledu na návrhy účastníků. -/
def provestDukaz (potrebny : Bool) : Bool := potrebny

/-- § 55 odst. 2 a 3: svědka nelze vyslechnout o utajovaném nebo o tom, co kryje mlčenlivost,
dokud nebyl zproštěn. -/
def smiVyslechnout : Prekazka → Bool
  | .utajovane z => z
  | .mlcenlivost z => z
  | _ => true

/-- § 55 odst. 4: výpověď může odepřít, kdo by jí přivodil stíhání sobě nebo osobě blízké. -/
def smiOdeprit : Prekazka → Bool
  | .stihani => true
  | _ => false

/-- § 55 odst. 1: vypovídat musí každý, kdo není účastníkem, ledaže brání odstavce 2 až 4. -/
def musiVypovidat (ucastnik : Bool) (p : Prekazka) (odeprel : Bool) : Bool :=
  !ucastnik && smiVyslechnout p && !(smiOdeprit p && odeprel)

/-- § 53 odst. 1 a 2: kdo má potřebnou listinu, musí ji na usnesení předložit, ledaže brání
důvody § 55 odst. 2 až 4. -/
def musiPredlozitListinu (usneseni : Bool) (p : Prekazka) (odeprel : Bool) : Bool :=
  usneseni && smiVyslechnout p && !(smiOdeprit p && odeprel)

/-- § 53 odst. 3: veřejná listina potvrzuje pravdivost obsahu, není-li dokázán opak. -/
def listinaPlatiZaPravdivou (verejna opakDokazan : Bool) : Bool := verejna && !opakDokazan

/-- § 53 odst. 4: cizí veřejnou listinu lze užít, je-li ověřena, nebo stanoví-li mezinárodní
smlouva jinak. -/
def ciziListinaPouzitelna (overena smlouvaJinak : Bool) : Bool := overena || smlouvaJinak

/-- § 53 odst. 6: za přítomnosti účastníků nebo veřejnosti se listina přečte nebo sdělí její
obsah, vždy se učiní záznam do spisu. -/
def precistListinu (nekdoPritomen : Bool) : Bool := nekdoPritomen

/-- § 54 odst. 1 a 2: vlastník, uživatel nebo držitel věci musí ji předložit nebo strpět
ohledání, ledaže brání důvody § 55 odst. 2 až 4. -/
def musiStrpetOhledani (usneseni : Bool) (p : Prekazka) (odeprel : Bool) : Bool :=
  usneseni && smiVyslechnout p && !(smiOdeprit p && odeprel)

/-- § 54 odst. 3: o ohledání na místě se vyrozumí i ten, kdo smí s věcí nakládat, není-li
sám adresátem usnesení. -/
def vyrozumetOpravneneho (jeAdresatem : Bool) : Bool := !jeAdresatem

end Kroky

open Kroky

/-- Happy: pozvánka převzata v úterý 1. 12. 2026, jednání v pondělí 7. 12. je po pěti dnech. -/
theorem happy_uvedomeni_pet_dni :
    vcasUvedomen .doruceni (den 2026 12 1) (.prevzal (den 2026 12 1)) (den 2026 12 7)
      false false = true := by decide +kernel

/-- Failing: pozvánka převzata 3. 12., jednání 7. 12. přichází jen po čtyřech dnech. -/
theorem failing_uvedomeni_ctyri_dny :
    vcasUvedomen .doruceni (den 2026 12 3) (.prevzal (den 2026 12 3)) (den 2026 12 7)
      false false = false := by decide +kernel

/-- Happy: kdo se práva účasti vzdal, nemusí být uvědomen vůbec. -/
theorem happy_vzdal_se_ucasti :
    vcasUvedomen .doruceni (den 2026 12 6) (.prevzal (den 2026 12 6)) (den 2026 12 7)
      false true = true := by decide +kernel

/-- Výklad: pozvánka odeslána a uložena na poště 1. 12. 2026, jednání 8. 12. Počítáno od
odeslání je předstih splněn, počítáno od doručení ne, protože fikce doručení nastane až 11. 12.,
tedy po jednání. -/
theorem vyklad_predstih_odeslani_nebo_doruceni :
    vcasUvedomen .odeslani (den 2026 12 1) (.ulozeno (den 2026 12 1) none) (den 2026 12 8)
        false false = true ∧
    vcasUvedomen .doruceni (den 2026 12 1) (.ulozeno (den 2026 12 1) none) (den 2026 12 8)
        false false = false := by decide +kernel

/-- Výklad: vyrozumění o výslechu svědka mimo jednání den předem. Kdo čte „včas“ jako jakékoli
předchozí vyrozumění, má je za včasné, kdo bere pětidenní předstih z § 49 odst. 1, nemá. -/
theorem vyklad_vcas_bez_poctu_dni :
    vcasVyrozumen 1 (den 2026 12 14) (den 2026 12 15) false false = true ∧
    vcasVyrozumen 5 (den 2026 12 14) (den 2026 12 15) false false = false := by decide +kernel

/-- Failing: navrhovatel veřejného jednání se o zamítnutí návrhu nedozví, dokud nenahlédne do
spisu, a přijde na jednání s tím, že bude veřejné. -/
theorem failing_navrh_na_verejnost_bez_oznameni :
    vyhovetNavrhuNaVerejnost true true false = false ∧ navrhovatelSeDozvi false = false := by
  decide +kernel

/-- Happy: návrhu účastníka podle § 27 odst. 1 se vyhoví, když nikomu nehrozí újma. -/
theorem happy_navrh_na_verejnost :
    vyhovetNavrhuNaVerejnost true false false = true := by decide +kernel

/-- Happy: svědek bez překážky musí vypovídat. -/
theorem happy_svedek_vypovida : musiVypovidat false .zadna false = true := by decide +kernel

/-- Failing: svědek, kterému hrozí stíhání, výpověď odepřel a vypovídat nemusí. -/
theorem failing_svedek_odeprel : musiVypovidat false .stihani true = false := by decide +kernel

/-- Failing: lékaře nezproštěného mlčenlivosti nelze vyslechnout. -/
theorem failing_mlcenlivost : musiVypovidat false (.mlcenlivost false) false = false := by
  decide +kernel

/-- Happy: po zproštění mlčenlivosti musí listinu předložit. -/
theorem happy_listina_po_zprosteni :
    musiPredlozitListinu true (.mlcenlivost true) false = true := by decide +kernel

/-- Happy: veřejná listina platí za pravdivou, dokud nikdo nedokáže opak. -/
theorem happy_verejna_listina : listinaPlatiZaPravdivou true false = true := by decide +kernel

/-- Failing: po zjištění překážky vyhovění žádosti se dál nedokazuje. -/
theorem failing_dalsi_dokazovani : dalsiDokazovani true = false := by decide +kernel

end Pravo.Spravni.Kus09
