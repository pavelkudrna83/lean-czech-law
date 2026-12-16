import Pravo.Spravni.Kroky

-- Zákon 151/2025 Sb. o dávce státní sociální pomoci, § 42 až 44: nárok domácnosti na jednu
-- dávku, zánik nároku po nulových měsících, zákaz opakované žádosti, výše dávky za měsíc a
-- změny po vzniku nároku na výplatu. Kalendářní měsíc je pořadové číslo rok * 12 + (měsíc - 1),
-- dny jsou pořadová čísla z kalendáře Pravo.Spravni. Každá definice v Kroky odpovídá jednomu
-- step.. v popisu kus11b.flowbiz.

namespace Pravo.DavkaPomoci.Kus11b
open Pravo.Spravni

/-- Pořadové číslo kalendářního měsíce. -/
def mesicIndex (r m : Nat) : Nat := r * 12 + (m - 1)

/-- Kalendářní měsíc, do kterého padne den `n`. -/
def mesicDne (n : Nat) : Nat :=
  let x := zCisla n
  mesicIndex x.r x.m

/-- Poslední den kalendářního měsíce s pořadovým číslem `mi`. -/
def posledniDen (mi : Nat) : Nat :=
  let r := mi / 12
  let m := mi % 12 + 1
  den r m (dnuVMesici r m)

/-- Jak číst „před uplynutím 3 kalendářních měsíců od kalendářního měsíce následujícího“
v § 42 odst. 3. -/
inductive VykladTriMesice where
  /-- Tři měsíce včetně měsíce následujícího po zamítnutí nebo odnětí. -/
  | vcetneNasledujiciho
  /-- Tři měsíce počítané až po měsíci následujícím. -/
  | poNasledujicim
deriving DecidableEq, Repr

/-- Na koho dopadá § 42 odst. 3. -/
inductive VykladZadatele where
  /-- Nárok nevznikne, jen když žádá sám člen, který podle § 17 nárok neměl. -/
  | jenTentyzClen
  /-- Nárok nevznikne, kdykoli je takový člen v domácnosti, ať žádá kdokoli. -/
  | kdokoliZDomacnosti
deriving DecidableEq, Repr

/-- Co je „předchozí posouzení“ v § 44 odst. 1. -/
inductive VykladPosouzeni where
  /-- Předchozí posouzení rozhodného příjmu a nákladů na bydlení. -/
  | jenPrijmu
  /-- Jakékoli předchozí posouzení nároku, i kvůli změně složení domácnosti. -/
  | kazde
deriving DecidableEq, Repr

/-- Od kterého dne se dávka zvýší, když je známo zjištění úřadu i žádost (§ 44 odst. 2 písm. a). -/
inductive VykladZvyseni where
  /-- Rozhoduje dřívější z obou dnů. -/
  | drivejsi
  /-- Rozhoduje den, kdy úřad zjistil potřebu nového posouzení. -/
  | zjisteniUradem
deriving DecidableEq, Repr

/-- Druh změny po vzniku nároku na výplatu dávky. -/
inductive Zmena where
  /-- Změna rozhodného příjmu nebo rozhodných nákladů na bydlení. -/
  | prijemNeboNaklady
  /-- Změna složení domácnosti nebo jiné rozhodné skutečnosti. -/
  | jina
deriving DecidableEq, Repr

namespace Kroky

/-- § 42 odst. 1: členové, kteří splní všechny podmínky, mají společně nárok na jednu dávku. -/
def pocetDavek (splnujePodminky : List Bool) : Nat :=
  if splnujePodminky.any id then 1 else 0

/-- § 42 odst. 1: osoba má nárok jen v jedné domácnosti. Patří-li do více domácností, text
neříká, ve které, proto výsledek chybí (`none`). -/
def domacnostOsoby : List Nat → Option Nat
  | [d] => some d
  | _ => none

/-- § 42 odst. 2 věta první: po stanovení dávky 0 Kč kvůli změně příjmů zjišťuje úřad příjmy
pro další období z úřední povinnosti. -/
def zjistujeZUredniPovinnosti (poVznikuVyplaty zmenaPrijmu : Bool) (vyse : Nat) : Bool :=
  poVznikuVyplaty && zmenaPrijmu && vyse == 0

/-- § 42 odst. 2 věta druhá: je-li dávka čtyři měsíce po sobě 0 Kč, nárok zaniká posledním
dnem třetího z nich. `m0` je měsíc první částky v seznamu. -/
def zanikNaroku (m0 : Nat) (castky : List Nat) : Option Nat := go m0 castky
where
  go : Nat → List Nat → Option Nat
    | m, 0 :: 0 :: 0 :: 0 :: _ => some (posledniDen (m + 2))
    | m, _ :: xs => go (m + 1) xs
    | _, [] => none

/-- § 42 odst. 3: zda žádost v měsíci `zadost` padne do tří měsíců od měsíce následujícího po
měsíci `odejmuti`, od kterého byl nárok zamítnut nebo dávka odňata. Počítání text nerozhoduje. -/
def vLhute (v : VykladTriMesice) (odejmuti zadost : Nat) : Bool :=
  match v with
  | .vcetneNasledujiciho => zadost ≤ odejmuti + 3
  | .poNasledujicim => zadost ≤ odejmuti + 4

/-- § 42 odst. 3: nárok nevznikne. `zadatelVyloucen` říká, že žádá sám člen bez nároku podle
§ 17, `clenVDomacnosti`, že takový člen v domácnosti je. -/
def narokNevznikne (v : VykladZadatele) (vLhute zadatelVyloucen clenVDomacnosti : Bool) : Bool :=
  vLhute && match v with
    | .jenTentyzClen => zadatelVyloucen
    | .kdokoliZDomacnosti => clenVDomacnosti

/-- § 43 odst. 1 a 2: za měsíc náleží celá měsíční částka, i když podmínky trvaly jen část
měsíce, a při dvou částkách v měsíci ta vyšší. Seznam jsou částky za části měsíce. -/
def castkaZaMesic (castky : List Nat) : Nat := castky.foldl max 0

/-- § 44 odst. 1: den dalšího posouzení příjmu a nákladů, tři měsíce od předchozího posouzení.
Co je předchozí posouzení, text nerozhoduje, proto je výklad parametr. -/
def dalsiPosouzeniPrijmu (v : VykladPosouzeni) (posouzeniPrijmu : Nat) (jinaPosouzeni : List Nat) : Nat :=
  match v with
  | .jenPrijmu => pridejMesice posouzeniPrijmu 3
  | .kazde => pridejMesice (jinaPosouzeni.foldl max posouzeniPrijmu) 3

/-- § 44 odst. 1: ke kterému dni se nárok nově posoudí. Jiné změny ke dni změny, příjem
a náklady až v termínu dalšího posouzení. -/
def denNovehoPosouzeni (z : Zmena) (denZmeny terminPrijmu : Nat) : Nat :=
  match z with
  | .jina => denZmeny
  | .prijemNeboNaklady => max denZmeny terminPrijmu

/-- § 44 odst. 2 písm. a): dávka se zvýší ode dne, kdy úřad zjistil potřebu nového posouzení,
nebo kdy o ně bylo požádáno. Který den platí, když nastaly oba, text neříká. -/
def zvyseniOd (v : VykladZvyseni) (zjistil pozadano : Option Nat) : Option Nat :=
  match zjistil, pozadano with
  | some z, some p => some (match v with
    | .drivejsi => min z p
    | .zjisteniUradem => z)
  | some z, none => some z
  | none, some p => some p
  | none, none => none

/-- § 44 odst. 2 písm. b): odnětí, zastavení nebo snížení ode dne po konci období, za které
už byla dávka vyplacena. -/
def snizeniOd (vyplacenoDo : Nat) : Nat := vyplacenoDo + 1

/-- § 43 odst. 2 a § 44 odst. 2 písm. a): dávka za měsíc `mi`, když se zvyšuje ode dne `od`.
Zasáhne-li vyšší částka aspoň část měsíce, náleží za celý měsíc. -/
def davkaVMesici (mi nizsi vyssi od : Nat) : Nat :=
  if od ≤ posledniDen mi then castkaZaMesic [nizsi, vyssi] else nizsi

end Kroky

open Kroky

/-- Happy: § 42 odst. 1, dva ze tří členů splní podmínky, domácnost má jednu dávku. -/
theorem happy_jedna_davka : pocetDavek [true, true, false] = 1 := by decide +kernel

/-- Failing: nikdo podmínky nesplní, dávka není. -/
theorem failing_zadna_davka : pocetDavek [false, false] = 0 := by decide +kernel

/-- Mezera: osoba patří do dvou domácností, text neříká, ve které má nárok. -/
theorem netahlovina_dve_domacnosti : domacnostOsoby [1, 2] = none := by decide +kernel

/-- Happy: dávka 0 Kč po změně příjmů, úřad zjišťuje další příjmy sám. -/
theorem happy_urad_zjistuje_sam : zjistujeZUredniPovinnosti true true 0 = true := by
  decide +kernel

/-- Failing: leden až duben 2027 nula, nárok zanikl 31. 3. 2027. -/
theorem failing_zanik_po_ctyrech_nulach :
    zanikNaroku (mesicIndex 2027 1) [0, 0, 0, 0, 2000] = some (den 2027 3 31) := by
  decide +kernel

/-- Happy: tři nulové měsíce a pak kladná částka, nárok trvá. -/
theorem happy_tri_nuly_narok_trva :
    zanikNaroku (mesicIndex 2027 1) [0, 0, 0, 1500, 0, 0] = none := by decide +kernel

/-- Happy: § 43 odst. 1 a 2, v měsíci 1 200 Kč a 3 000 Kč, náleží 3 000 Kč. -/
theorem happy_vyssi_castka_za_mesic : castkaZaMesic [1200, 3000] = 3000 := by decide +kernel

/-- Failing: § 42 odst. 3, odnětí od ledna 2027, nová žádost v březnu, nárok nevznikne. -/
theorem failing_zadost_v_lhute :
    narokNevznikne .jenTentyzClen
      (vLhute .vcetneNasledujiciho (mesicIndex 2027 1) (mesicIndex 2027 3)) true true = true := by
  decide +kernel

/-- Výklad: odnětí od ledna 2027, žádost v květnu. Podle jednoho čtení tři měsíce skončily
dubnem a nárok vznikne, podle druhého trvají do května a nevznikne. -/
theorem vyklad_tri_mesice_od_nasledujiciho :
    vLhute .vcetneNasledujiciho (mesicIndex 2027 1) (mesicIndex 2027 5) = false ∧
    vLhute .poNasledujicim (mesicIndex 2027 1) (mesicIndex 2027 5) = true := by decide +kernel

/-- Výklad: v lhůtě nepožádá vyloučený člen, ale jiný člen téže domácnosti. Podle jednoho
čtení nárok vznikne, podle druhého ne. -/
theorem vyklad_zada_jiny_clen :
    narokNevznikne .jenTentyzClen true false true = false ∧
    narokNevznikne .kdokoliZDomacnosti true false true = true := by decide +kernel

/-- Happy: příjem posouzen 1. 1. 2027, další posouzení příjmu 1. 4. 2027. -/
theorem happy_posouzeni_po_trech_mesicich :
    dalsiPosouzeniPrijmu .jenPrijmu (den 2027 1 1) [] = den 2027 4 1 := by decide +kernel

/-- Výklad: příjem posouzen 1. 1. 2027, 15. 2. se kvůli narození dítěte posoudil nárok znovu.
Příjem se znovu posoudí 1. 4., nebo až 15. 5. 2027. -/
theorem vyklad_predchozi_posouzeni :
    dalsiPosouzeniPrijmu .jenPrijmu (den 2027 1 1) [den 2027 2 15] = den 2027 4 1 ∧
    dalsiPosouzeniPrijmu .kazde (den 2027 1 1) [den 2027 2 15] = den 2027 5 15 := by
  decide +kernel

/-- Happy: změna složení domácnosti 10. 3. se posoudí ke dni změny. -/
theorem happy_jina_zmena_ke_dni :
    denNovehoPosouzeni .jina (den 2027 3 10) (den 2027 4 1) = den 2027 3 10 := by decide +kernel

/-- Výklad: člověk požádal o nové posouzení 6. 4. 2027, úřad potřebu zjistil při vyřízení
11. 5. Zvýšení platí od 6. 4., nebo od 11. 5., a dávka za duben je jednou vyšší, jednou nižší. -/
theorem vyklad_den_zvyseni :
    zvyseniOd .drivejsi (some (den 2027 5 11)) (some (den 2027 4 6)) = some (den 2027 4 6) ∧
    zvyseniOd .zjisteniUradem (some (den 2027 5 11)) (some (den 2027 4 6)) = some (den 2027 5 11) ∧
    davkaVMesici (mesicIndex 2027 4) 0 3000 (den 2027 4 6) = 3000 ∧
    davkaVMesici (mesicIndex 2027 4) 0 3000 (den 2027 5 11) = 0 := by decide +kernel

/-- Happy: úřad zjistí pokles příjmu z úřední povinnosti 2. 4. 2027, duben je ve vyšší výši. -/
theorem happy_rychly_urad_zvysi_duben :
    davkaVMesici (mesicIndex 2027 4)  0 3000 (den 2027 4 2) = 3000 := by decide +kernel

/-- Failing (sviňárna): stejná domácnost, úřad příjmy z úřední povinnosti zjistí až 3. 5. 2027.
Za duben dostane 0 Kč místo 3 000 Kč, ač o žádné zvýšení žádat nemusela. -/
theorem failing_pomaly_urad_zkrati_zvyseni :
    zvyseniOd .drivejsi (some (den 2027 5 3)) none = some (den 2027 5 3) ∧
    davkaVMesici (mesicIndex 2027 4) 0 3000 (den 2027 5 3) = 0 := by decide +kernel

/-- Happy: dávka vyplacena do 31. 3. 2027, snížení platí od 1. 4. -/
theorem happy_snizeni_bez_zpetneho_dopadu : snizeniOd (den 2027 3 31) = den 2027 4 1 := by
  decide +kernel

end Pravo.DavkaPomoci.Kus11b
