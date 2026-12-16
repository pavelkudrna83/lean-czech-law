import Pravo.Spravni.Kroky

-- § 64 až 66 zákona 151/2025 Sb.: mlčenlivost a předávání údajů, přeplatky na dávce a regresní
-- náhrada. Částky jsou v celých korunách, dny jsou pořadová čísla z Kalendar.lean.

namespace Pravo.DavkaPomoci.Kus15
open Pravo.Spravni

/-- Kdo zavinil, že dávka byla vyplacena ve vyšší částce. -/
inductive Kdo where
  | prijemce
  | clen
  | jiny
deriving DecidableEq, Repr

/-- Kdo žádá orgán státní sociální pomoci o údaj (§ 64 odst. 3). -/
inductive Zadatel where
  | socialniZabezpeceni
  | ospod
  | spravceDane
  | zdravotniPojistovna
  | trestniRizeni
  | zpravodajskaSluzba
  | soudNeboSpravniOrgan
  | nku
  | ochrance
  | jiny
deriving DecidableEq, Repr

/-- Jak číst hranici 300 Kč u přeplatku složeného z více výplat. -/
inductive VykladPrahu where
  | souhrn
  | kazdaVyplata
deriving DecidableEq, Repr

/-- Jak číst výjimku pro „nové rozhodnutí v téže věci“. -/
inductive VykladNoveho where
  | jenPoZruseni
  | jakekoli
deriving DecidableEq, Repr

/-- Jak číst zánik nároku na regresní náhradu po sedmi letech. -/
inductive VykladZaniku where
  | vzdy
  | jenDoRozhodnuti
deriving DecidableEq, Repr

namespace Kroky

/-- § 64 odst. 1: zproštění mlčenlivosti dává jen ten, v jehož zájmu mlčenlivost je, písemně
a s rozsahem a účelem. -/
def zprosteniMlcenlivosti (odChraneneOsoby pisemne sRozsahemAUcelem : Bool) : Bool :=
  odChraneneOsoby && pisemne && sRozsahemAUcelem

/-- § 64 odst. 2 a 3: údaj lze sdělit se souhlasem osoby, bez něj jen orgánům z výčtu na výzvu. -/
def smiSdelitUdaj (z : Zadatel) (souhlas vyzva : Bool) : Bool :=
  souhlas || (vyzva && z != .jiny)

/-- § 64 odst. 5: Úřad práce písemně sdělí, že rozhodný příjem nepřevýšil 1,5násobek životního
minima, pokud domácnost pobírá dávku s bonusem na dítě. -/
def potvrzeniProStipendium (bonusNaDite : Bool) (prijem zivotniMinimum : Nat) : Bool :=
  bonusNaDite && prijem * 2 ≤ zivotniMinimum * 3

/-- § 65 odst. 1: přeplatek zaviněný příjemcem nebo členem domácnosti vrací vždy příjemce dávky. -/
def povinenVratitPreplatek : Kdo → Option Kdo
  | .prijemce => some .prijemce
  | .clen => some .prijemce
  | .jiny => none

/-- § 65 odst. 2: povinnost vrátit nevzniká, když přeplatek nepřesahuje 300 Kč. -/
def preplatekKVraceni (castka : Nat) : Bool := castka > 300

/-- § 65 odst. 2: částka k vrácení u přeplatku z více výplat podle toho, zda se hranice 300 Kč
měří na celý přeplatek, nebo na každou výplatu. -/
def preplatekKVraceniVyplat (v : VykladPrahu) (vyplaty : List Nat) : Nat :=
  match v with
  | .souhrn =>
    let s := vyplaty.foldl (· + ·) 0
    if preplatekKVraceni s then s else 0
  | .kazdaVyplata => (vyplaty.filter preplatekKVraceni).foldl (· + ·) 0

/-- § 65 odst. 3 věta druhá: o vrácení lze rozhodnout nejpozději do tří let od výplaty dávky. -/
def vcasRozhodnutiPreplatek (vyplaceno vydani : Nat) : Bool :=
  vydani ≤ Pravo.Spravni.Kroky.konecMesice vyplaceno 36

/-- § 65 odst. 3 věta třetí: tříletá lhůta neplatí pro nové rozhodnutí v téže věci. `predchozi`
je den dřívějšího rozhodnutí a zda bylo zrušeno. -/
def lzeVydatRozhodnuti (v : VykladNoveho) (vyplaceno : Nat) (predchozi : Option (Nat × Bool))
    (vydani : Nat) : Bool :=
  if vcasRozhodnutiPreplatek vyplaceno vydani then true else
  match predchozi with
  | none => false
  | some (d, zruseno) =>
    vcasRozhodnutiPreplatek vyplaceno d &&
      (match v with
       | .jenPoZruseni => zruseno
       | .jakekoli => true)

/-- § 66 odst. 1: regresní náhradu platí ten, kdo údaje nepředložil nebo zkreslil, kromě členů
domácnosti. -/
def povinenRegres : Kdo → Bool
  | .jiny => true
  | _ => false

/-- § 66 odst. 1 a 3: výše náhrady je rozdíl mezi vyplacenou a náležející dávkou. -/
def regresniNahrada (vyplaceno melo : Nat) : Nat := vyplaceno - melo

/-- § 66 odst. 3: povinnost uhradit nevzniká, když náhrada nedosahuje 300 Kč. -/
def regresKUhrade (castka : Nat) : Bool := castka ≥ 300

/-- § 66 odst. 2: více viníků odpovídá společně a nerozdílně, každý za celou částku. -/
def spolecneANerozdilne (vyse pocet : Nat) : List Nat := List.replicate pocet vyse

/-- § 66 odst. 4 a 5: povinnost vzniká rozhodnutím, nárok zaniká uplynutím sedmi let od výplaty.
Zda zánik dopadá i na nárok už přiznaný rozhodnutím, text neříká, proto parametr `v`. -/
def regresVymahatelny (v : VykladZaniku) (vyplaceno : Nat) (rozhodnuti : Option Nat)
    (dnes : Nat) : Bool :=
  let konec := pridejMesice vyplaceno 84
  match rozhodnuti with
  | none => false
  | some r =>
    r ≤ konec &&
      (match v with
       | .vzdy => dnes ≤ konec
       | .jenDoRozhodnuti => true)

end Kroky

open Kroky

/-- Happy: správce daně dostane údaj na výzvu i bez souhlasu osoby. -/
theorem happy_sdeleni_spravci_dane :
    smiSdelitUdaj .spravceDane false true = true := by decide +kernel

/-- Failing: soukromá osoba bez souhlasu dotčené osoby údaj nedostane. -/
theorem failing_sdeleni_bez_souhlasu :
    smiSdelitUdaj .jiny false true = false := by decide +kernel

/-- Failing: ústní zproštění mlčenlivosti nestačí. -/
theorem failing_zprosteni_ustne :
    zprosteniMlcenlivosti true false true = false := by decide +kernel

/-- Happy: příjem 14 000 Kč při životním minimu 10 000 Kč je pod 1,5násobkem, potvrzení se vydá. -/
theorem happy_potvrzeni_stipendium :
    potvrzeniProStipendium true 14000 10000 = true := by decide +kernel

/-- Failing: příjem 15 001 Kč je nad hranicí 15 000 Kč. -/
theorem failing_potvrzeni_nad_hranici :
    potvrzeniProStipendium true 15001 10000 = false := by decide +kernel

/-- Sviňárna: přeplatek zavinil člen domácnosti, vrací ho příjemce dávky a člen sám neplatí ani
regresní náhradu. -/
theorem svinarna_prijemce_vraci_za_clena :
    povinenVratitPreplatek .clen = some .prijemce ∧ povinenRegres .clen = false := by decide +kernel

/-- Sviňárna: přesně 300 Kč přeplatku se nevrací, ale přesně 300 Kč regresní náhrady se platí. -/
theorem svinarna_prah_300_dvoji_metr :
    preplatekKVraceni 300 = false ∧ regresKUhrade 300 = true := by decide +kernel

/-- Lemplovina: tři měsíční přeplatky po 200 Kč. Měřeno celkem se vrací 600 Kč, měřeno po
výplatách nic. -/
theorem vyklad_prah_souhrn_nebo_vyplata :
    preplatekKVraceniVyplat .souhrn [200, 200, 200] = 600 ∧
    preplatekKVraceniVyplat .kazdaVyplata [200, 200, 200] = 0 := by decide +kernel

/-- Happy: dávka vyplacena 15. 1. 2026, rozhodnutí o vrácení 1. 12. 2028 je včas. -/
theorem happy_preplatek_rozhodnuti_vcas :
    vcasRozhodnutiPreplatek (den 2026 1 15) (den 2028 12 1) = true := by decide +kernel

/-- Failing: rozhodnutí 20. 1. 2029 je po třech letech od výplaty. -/
theorem failing_preplatek_rozhodnuti_pozde :
    vcasRozhodnutiPreplatek (den 2026 1 15) (den 2029 1 20) = false := by decide +kernel

/-- Lemplovina: v červnu 2026 úřad rozhodl, nezrušeno. Nové rozhodnutí v březnu 2031 je podle
jednoho výkladu vyloučené, podle druhého přípustné bez časového omezení. -/
theorem vyklad_nove_rozhodnuti_bez_lhuty :
    lzeVydatRozhodnuti .jenPoZruseni (den 2026 1 15) (some (den 2026 6 1, false)) (den 2031 3 1) = false ∧
    lzeVydatRozhodnuti .jakekoli (den 2026 1 15) (some (den 2026 6 1, false)) (den 2031 3 1) = true := by
  decide +kernel

/-- Sviňárna: úřad vydá vadné rozhodnutí, to se zruší, a o vrácení pak smí rozhodnout třeba
po deseti letech. -/
theorem svinarna_nove_rozhodnuti_po_deseti_letech :
    lzeVydatRozhodnuti .jenPoZruseni (den 2026 1 15) (some (den 2026 6 1, true)) (den 2036 1 15) = true := by
  decide +kernel

/-- Happy: vyplaceno 5 000 Kč místo 3 500 Kč, náhrada 1 500 Kč se platí. -/
theorem happy_regres_vyse :
    regresniNahrada 5000 3500 = 1500 ∧ regresKUhrade 1500 = true := by decide +kernel

/-- Failing: náhrada 299 Kč se odepíše. -/
theorem failing_regres_pod_prahem :
    regresKUhrade (regresniNahrada 3799 3500) = false := by decide +kernel

/-- Happy: dvě osoby odpovídají každá za celých 1 500 Kč. -/
theorem happy_regres_spolecne :
    spolecneANerozdilne 1500 2 = [1500, 1500] := by decide +kernel

/-- Lemplovina: vyplaceno 1. 2. 2026, rozhodnutí 1. 6. 2032, dlužník v březnu 2033 ještě dluží.
Podle jednoho výkladu nárok zanikl, podle druhého trvá. -/
theorem vyklad_zanik_regresu_po_rozhodnuti :
    regresVymahatelny .vzdy (den 2026 2 1) (some (den 2032 6 1)) (den 2033 3 1) = false ∧
    regresVymahatelny .jenDoRozhodnuti (den 2026 2 1) (some (den 2032 6 1)) (den 2033 3 1) = true := by
  decide +kernel

/-- Failing: rozhodnutí vydané po sedmi letech od výplaty už povinnost nezaloží. -/
theorem failing_regres_rozhodnuti_po_zaniku :
    regresVymahatelny .jenDoRozhodnuti (den 2026 2 1) (some (den 2033 3 1)) (den 2033 3 1) = false := by
  decide +kernel

end Pravo.DavkaPomoci.Kus15
