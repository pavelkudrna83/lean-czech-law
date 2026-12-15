import Pravo.Spravni.Kroky

-- Pravidla správního řádu (500/2004 Sb.) § 151 až 154: vydání dokladu místo rozhodnutí,
-- rozklad proti rozhodnutí ústředního úřadu a uspokojení žalobce po podání správní žaloby.
-- Každá definice v jmenném prostoru Kroky odpovídá jednomu step.. v popisu kusu.

namespace Pravo.Spravni.Kus27a
open Pravo.Spravni

/-- Co se stalo s pravomocným rozhodnutím, na jehož základě byl vydán doklad. -/
inductive Zasah where
  | zruseni
  | zmena
  | nicotnost
deriving DecidableEq, Repr

/-- Kdo vydal rozhodnutí v prvním stupni. -/
inductive Autor where
  | ustredniUrad
  | ministr
  | statniTajemnik
  | vedouciUradu
  | jinyOrgan
deriving DecidableEq, Repr

/-- Kdo rozhoduje o rozkladu. -/
inductive Rozhodujici where
  | ministr
  | vedouciUradu
deriving DecidableEq, Repr

/-- Jak moc je rozklad důvodný. -/
inductive Duvodnost where
  | plne
  | castecne
  | vubec
deriving DecidableEq, Repr

/-- Čím řízení o rozkladu skončí. -/
inductive Vysledek where
  | zrusitNeboZmenit
  | zamitnout
  /-- Postup podle ustanovení o odvolání, na která odkazuje § 152 odst. 4. -/
  | podleOdvolani
deriving DecidableEq, Repr

/-- Čeho se žalobce ve správním soudnictví domáhá. -/
inductive Zaloba where
  | zruseni
  | nicotnostPar77
  | nicotnostJina
  | trest
deriving DecidableEq, Repr

/-- Čím ho může žalovaný správní orgán uspokojit. -/
inductive Uspokojeni where
  | prezkumneRizeni
  | vysloveniNicotnosti
  | vydaniNeboPostoupeni
  | noveRozhodnuti
deriving DecidableEq, Repr

/-- Opravný prostředek, který má ostatní účastník proti rozhodnutí podle § 153. -/
inductive Prostredek where
  | odvolani
  | prezkum
deriving DecidableEq, Repr

namespace Kroky

/-- § 151 odst. 1: doklad místo písemného rozhodnutí lze vydat, jen když správní orgán žádosti
zcela vyhoví a zákon pro to právo stanoví doklad. -/
def lzeVydatDoklad (zcelaVyhovi zakonStanoviDoklad : Bool) : Bool :=
  zcelaVyhovi && zakonStanoviDoklad

/-- § 151 odst. 2: záznam do spisu má náležitosti podle § 67 odst. 2 a místo odůvodnění seznam
podkladů. -/
def zaznamUplny (nalezitosti seznamPodkladu : Bool) : Bool :=
  nalezitosti && seznamPodkladu

/-- § 151 odst. 3: rozhodnutí nabývá právní moci dnem, kdy účastník doklad převezme. Bez
převzetí text žádný den neurčuje. -/
def pravniMocDokladu (prevzeti : Option Nat) : Option Nat := prevzeti

/-- § 151 odst. 3: odvolání lze ještě podat jen proti rozhodnutí, které nenabylo právní moci. -/
def odvolaniPredPravniMoci (pravniMoc : Option Nat) (podani : Nat) : Bool :=
  match pravniMoc with
  | some p => podani < p
  | none => true

/-- § 151 odst. 4: doklad pozbývá platnost, jen když je rozhodnutí po právní moci zrušeno. -/
def dokladPlatny : Option Zasah → Bool
  | some .zruseni => false
  | _ => true

/-- § 152 odst. 1: rozklad lze podat proti rozhodnutí ústředního úřadu, ministra, státního
tajemníka nebo vedoucího jiného ústředního úřadu v prvním stupni. -/
def lzeRozklad : Autor → Bool
  | .jinyOrgan => false
  | _ => true

/-- § 152 odst. 2: o rozkladu rozhoduje ministr, u jiného ústředního úřadu jeho vedoucí. -/
def oRozkladuRozhoduje (ministerstvo : Bool) : Rozhodujici :=
  if ministerstvo then .ministr else .vedouciUradu

/-- § 152 odst. 1 a 2: o rozkladu rozhoduje tatáž osoba, která napadené rozhodnutí vydala. -/
def rozhodujeOVlastnim (autor : Autor) (ministerstvo : Bool) : Bool :=
  match autor, oRozkladuRozhoduje ministerstvo with
  | .ministr, .ministr => true
  | .vedouciUradu, .vedouciUradu => true
  | _, _ => false

/-- § 152 odst. 3: rozkladová komise má nejméně pět členů a většinu tvoří odborníci, kteří
nejsou zaměstnanci úřadu. -/
def komisePlatna (clenu externich : Nat) : Bool :=
  5 ≤ clenu && externich ≤ clenu && clenu < 2 * externich

/-- § 152 odst. 3: senát má nejméně pět členů a většina přítomných jsou odborníci zvenčí. -/
def senatMuzeJednat (senat pritomnych pritomnychExternich : Nat) : Bool :=
  5 ≤ senat && pritomnych ≤ senat && pritomnychExternich ≤ pritomnych &&
    pritomnych < 2 * pritomnychExternich

/-- § 152 odst. 4 a 5: rozhodnutí lze zrušit nebo změnit, když se tím plně vyhoví rozkladu
a nikomu nevznikne újma, ledaže s tím dotčení souhlasí. Jinak písmeno b) dává jen zamítnutí.
Zda je výčet odstavce 5 úplný, nebo vedle něj platí přes odstavec 4 i ustanovení o odvolání,
text nerozhoduje, proto je to parametr `uplnyVycet`. -/
def vysledekRozkladu (uplnyVycet : Bool) (d : Duvodnost) (ujma souhlas : Bool) : Vysledek :=
  if d == .plne && (!ujma || souhlas) then .zrusitNeboZmenit
  else if d == .vubec || uplnyVycet then .zamitnout
  else .podleOdvolani

/-- § 153 odst. 1: čím lze žalobce uspokojit podle toho, čeho se žalobou domáhá. -/
def zpusobUspokojeni : Zaloba → Uspokojeni
  | .zruseni => .prezkumneRizeni
  | .nicotnostPar77 => .vysloveniNicotnosti
  | .nicotnostJina => .vydaniNeboPostoupeni
  | .trest => .noveRozhodnuti

/-- § 153 odst. 2: rozhodnutí vyžaduje souhlas nadřízeného, a je-li třeba doplnit řízení,
už k jeho zahájení. Práva ostatních účastníků měnit nesmí, ledaže s tím souhlasí. -/
def lzeVydatUspokojeni (doplnit souhlasKZahajeni souhlasKVydani meniOstatnim souhlasOstatnich : Bool) :
    Bool :=
  (if doplnit then souhlasKZahajeni else souhlasKVydani) && (!meniOstatnim || souhlasOstatnich)

/-- § 153 odst. 2: rozhodnutí nabývá právní moci dnem právní moci soudního rozhodnutí
o zastavení řízení. Bez zastavení text žádný den neurčuje. -/
def pravniMocUspokojeni (zastaveniPravniMoc : Option Nat) : Option Nat := zastaveniPravniMoc

/-- § 153 odst. 2: sdělí-li žalobce soudu, že je uspokojen, nemá odvolání ani rozklad nikdo
a přezkumné řízení není přípustné nikdy. -/
def prostredkyOstatnich (uspokojen : Bool) : List Prostredek :=
  if uspokojen then [] else [.odvolani]

end Kroky

open Kroky

/-- Happy: žádosti se zcela vyhoví a zákon stanoví doklad, takže stačí vydat doklad. -/
theorem happy_doklad_misto_rozhodnuti : lzeVydatDoklad true true = true := by decide +kernel

/-- Failing: při částečném vyhovění doklad místo rozhodnutí vydat nejde. -/
theorem failing_doklad_castecne_vyhoveni : lzeVydatDoklad false true = false := by decide +kernel

/-- Failing: záznam bez seznamu podkladů nenahradí odůvodnění. -/
theorem failing_zaznam_bez_podkladu : zaznamUplny true false = false := by decide +kernel

/-- Happy: doklad převzatý v pondělí 4. 1. 2027 je pravomocný týž den. -/
theorem happy_pravni_moc_dnem_prevzeti :
    pravniMocDokladu (some (den 2027 1 4)) = some (den 2027 1 4) := by decide +kernel

/-- Failing: soused, který je také účastníkem, podá odvolání v pátek 8. 1. 2027. Podle běžné
patnáctidenní lhůty by bylo včas, ale rozhodnutí je pravomocné už od převzetí dokladu
žadatelem 4. 1., takže odvolání míří proti pravomocnému rozhodnutí. -/
theorem failing_doklad_ostatni_ucastnik_po_pravni_moci :
    vcasOdvolani (den 2027 1 4) (den 2027 1 4) (den 2027 1 8) = true ∧
    odvolaniPredPravniMoci (pravniMocDokladu (some (den 2027 1 4))) (den 2027 1 8) = false := by
  decide +kernel

/-- Výklad: když doklad nikdo nepřevezme, text žádný den právní moci neurčuje. -/
theorem vyklad_doklad_neprevzat : pravniMocDokladu none = none := by decide +kernel

/-- Happy: zrušením pravomocného rozhodnutí pozbývá doklad platnost. -/
theorem happy_doklad_po_zruseni_neplati : dokladPlatny (some .zruseni) = false := by decide +kernel

/-- Výklad: po změně rozhodnutí nebo vyslovení nicotnosti zůstává doklad podle textu platný. -/
theorem vyklad_doklad_po_zmene_a_nicotnosti :
    dokladPlatny (some .zmena) = true ∧ dokladPlatny (some .nicotnost) = true := by decide +kernel

/-- Happy: proti rozhodnutí státního tajemníka lze podat rozklad a rozhoduje ministr. -/
theorem happy_rozklad_statni_tajemnik :
    lzeRozklad .statniTajemnik = true ∧ rozhodujeOVlastnim .statniTajemnik true = false := by
  decide +kernel

/-- Failing: proti rozhodnutí jiného než ústředního orgánu se rozklad nepodává. -/
theorem failing_rozklad_jiny_organ : lzeRozklad .jinyOrgan = false := by decide +kernel

/-- Failing: rozhodl-li v prvním stupni ministr, o rozkladu rozhoduje znovu tentýž ministr. -/
theorem failing_ministr_rozhoduje_o_vlastnim :
    lzeRozklad .ministr = true ∧ rozhodujeOVlastnim .ministr true = true := by decide +kernel

/-- Happy: sedmičlenná komise se čtyřmi odborníky zvenčí je složena správně. -/
theorem happy_komise_sedm_ctyri : komisePlatna 7 4 = true := by decide +kernel

/-- Failing: šestičlenná komise se třemi odborníky zvenčí nemá jejich většinu. -/
theorem failing_komise_sest_tri : komisePlatna 6 3 = false := by decide +kernel

/-- Happy: pětičlenný senát, přítomni všichni, tři z nich zvenčí. -/
theorem happy_senat_pet : senatMuzeJednat 5 5 3 = true := by decide +kernel

/-- Failing: čtyřčlenný senát jednat nemůže. -/
theorem failing_senat_ctyri : senatMuzeJednat 4 4 3 = false := by decide +kernel

/-- Happy: plně důvodný rozklad bez újmy jiným vede ke zrušení nebo změně. -/
theorem happy_rozklad_plne_vyhoveno :
    vysledekRozkladu true .plne false false = .zrusitNeboZmenit := by decide +kernel

/-- Failing: nedůvodný rozklad se zamítne. -/
theorem failing_rozklad_neduvodny :
    vysledekRozkladu true .vubec false false = .zamitnout := by decide +kernel

/-- Výklad: rozklad důvodný jen zčásti. Při čtení odstavce 5 jako úplného výčtu se musí
zamítnout, při čtení s odkazem na odvolání podle odstavce 4 se rozhodne jinak. -/
theorem vyklad_rozklad_castecne_duvodny :
    vysledekRozkladu true .castecne false false = .zamitnout ∧
    vysledekRozkladu false .castecne false false = .podleOdvolani := by decide +kernel

/-- Výklad: plně důvodný rozklad, jehož vyhovění by poškodilo jiného účastníka bez jeho
souhlasu. Úplný výčet vede k zamítnutí, druhé čtení k postupu podle odvolání. -/
theorem vyklad_rozklad_ujma_jinemu :
    vysledekRozkladu true .plne true false = .zamitnout ∧
    vysledekRozkladu false .plne true false = .podleOdvolani := by decide +kernel

/-- Happy: žalobu na snížení trestu lze uspokojit novým rozhodnutím. -/
theorem happy_uspokojeni_trest : zpusobUspokojeni .trest = .noveRozhodnuti := by decide +kernel

/-- Happy: bez doplnění řízení stačí souhlas nadřízeného k vydání a práva ostatních se nemění. -/
theorem happy_uspokojeni_se_souhlasem :
    lzeVydatUspokojeni false false true false false = true := by decide +kernel

/-- Failing: je-li třeba doplnit řízení, nestačí souhlas nadřízeného až k vydání. -/
theorem failing_uspokojeni_souhlas_pozde :
    lzeVydatUspokojeni true false true false false = false := by decide +kernel

/-- Happy: soud zastaví řízení, usnesení je pravomocné 1. 2. 2027 a tím dnem i rozhodnutí úřadu. -/
theorem happy_uspokojeni_pravni_moc :
    pravniMocUspokojeni (some (den 2027 2 1)) = some (den 2027 2 1) := by decide +kernel

/-- Výklad: když soud řízení nezastaví, text žádný den právní moci rozhodnutí úřadu neurčuje. -/
theorem vyklad_uspokojeni_bez_zastaveni : pravniMocUspokojeni none = none := by decide +kernel

/-- Failing: úřad bez souhlasu změní práva souseda, takže rozhodnutí vydat nesměl. Žalobce
přesto sdělí soudu, že je uspokojen, a soused nemá odvolání ani přezkum. -/
theorem failing_uspokojeni_ostatni_bez_ochrany :
    lzeVydatUspokojeni false false true true false = false ∧
    prostredkyOstatnich true = [] := by decide +kernel

end Pravo.Spravni.Kus27a
