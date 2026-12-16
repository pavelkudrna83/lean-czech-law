import Pravo.Spravni.Kroky

-- Zákon 151/2025 Sb. o dávce státní sociální pomoci, § 39 až 41: bonus na dítě a pracovní
-- bonus. Částky jsou v haléřích, příjmy a životní minimum v Kč za měsíc. Každá definice
-- v jmenném prostoru Kroky odpovídá jednomu step.. v popisu kus11a.flowbiz.

namespace Pravo.DavkaPomoci.Kus11a
open Pravo.Spravni

/-- Pořadové číslo kalendářního měsíce (rok krát dvanáct plus měsíc), aby šly měsíce porovnávat. -/
def mesicIndex (r m : Nat) : Nat := r * 12 + (m - 1)

/-- Kalendářní měsíc, do kterého padne den `n`. -/
def mesicDne (n : Nat) : Nat :=
  let x := zCisla n
  mesicIndex x.r x.m

/-- Jak číst „po dobu 3 kalendářních měsíců ode dne nabytí právní moci“ v § 39 odst. 3. -/
inductive VykladTriMesice where
  /-- Měsíc právní moci a dva následující. -/
  | odMesicePravniMoci
  /-- Tři celé kalendářní měsíce po měsíci právní moci. -/
  | celeNasledujici
  /-- Tři měsíce ode dne do dne, dotčen je každý měsíc, do kterého doba zasáhne. -/
  | odeDneDoDne
deriving DecidableEq, Repr

/-- Jak číst „o částku odpovídající pětinásobku příslušného indexu“ v § 39 odst. 4. -/
inductive VykladIndexu where
  /-- Pětinásobek hodnoty indexu v korunách (index 106,0 dává 530 Kč). -/
  | petinasobekHodnoty
  /-- Pětinásobek růstu indexu v procentech, vztažený k částce (růst 6 % dává 30 % částky). -/
  | petinasobekRustu
deriving DecidableEq, Repr

/-- Jak číst podmínku „pokud nárok na ně trval v rozhodném období celý kalendářní měsíc“
v § 40 odst. 2 písm. c) a d). -/
inductive VykladCelyMesic where
  /-- Započítat jen měsíce, ve kterých nárok trval celý měsíc. -/
  | poMesicich
  /-- Stačí jeden celý měsíc nároku a započte se celý příjem tohoto druhu z období. -/
  | celeObdobi
deriving DecidableEq, Repr

/-- Druh příjmu člena domácnosti z pohledu § 40 odst. 2. -/
inductive Druh where
  | zavisla
  | osvc
  | nemocenska
  | odmenaPestouna
  | rodicovskyPoPPM
  | rodicovskyJiny
  | zahranicni (obdobny : Druh)
  | jiny
deriving DecidableEq, Repr

/-- Jeden příjem za jeden měsíc rozhodného období. `celyMesic` říká, zda nárok trval celý měsíc. -/
structure Prijem where
  druh : Druh
  castka : Nat
  celyMesic : Bool
deriving DecidableEq, Repr

/-- Příjmy, u kterých § 40 odst. 2 písm. c) a d) vyžaduje nárok po celý kalendářní měsíc. -/
def podminenyCelymMesicem : Druh → Bool
  | .nemocenska => true
  | .odmenaPestouna => true
  | .zahranicni .nemocenska => true
  | _ => false

namespace Kroky

/-- § 39 odst. 2: částka na jedno nezaopatřené dítě v haléřích podle rozhodného příjmu `p`
a životního minima domácnosti `zm`. Písm. c) do 1,43násobku 500 Kč (1 000 Kč, jsou-li všichni
zranitelní), písm. b) do trojnásobku 1 000 Kč, písm. a) od trojnásobku do čtyřnásobku
1 000 Kč krát (4 − p/zm). Zlomek haléře se zahazuje, zaokrouhlení kus neupravuje. -/
def castkaNaDite (vsichniZranitelni : Bool) (p zm : Nat) : Nat :=
  if zm = 0 then 0
  else if 100 * p ≤ 143 * zm then (if vsichniZranitelni then 100000 else 50000)
  else if p < 3 * zm then 100000
  else if p ≤ 4 * zm then 100000 * (4 * zm - p) / zm
  else 0

/-- § 39 odst. 3: zda se částka na dítě nezapočítá za kalendářní měsíc `mesic`, když
rozhodnutí o přestupku nabylo právní moci dne `pravniMoc`. Text nerozhoduje, které tři
měsíce to jsou, proto je výklad parametr. -/
def mesicVyloucen (v : VykladTriMesice) (pravniMoc mesic : Nat) : Bool :=
  let pm := mesicDne pravniMoc
  match v with
  | .odMesicePravniMoci => pm ≤ mesic && mesic ≤ pm + 2
  | .celeNasledujici => pm + 1 ≤ mesic && mesic ≤ pm + 3
  | .odeDneDoDne => pm ≤ mesic && mesic ≤ mesicDne (pridejMesice pravniMoc 3 - 1)

/-- § 39 odst. 1 a 3: bonus na dítě je součet částek na děti v domácnosti, vyloučené děti
(`true` v seznamu) se nezapočítají. -/
def bonusNaDeti (castka : Nat) (vylouceneDeti : List Bool) : Nat :=
  (vylouceneDeti.filter (fun b => !b)).length * castka

/-- § 39 odst. 4: nejvyšší možné zvýšení částky v haléřích. `index` je v desetinách procenta
(1060 je 106,0 %). Pod růstem 5 % zvýšit nelze. Strop text vyjadřuje nejasně, proto výklad. -/
def maxZvyseni (v : VykladIndexu) (castka index : Nat) : Option Nat :=
  if index < 1050 then none
  else match v with
    | .petinasobekHodnoty => some (5 * index * 10)
    | .petinasobekRustu => some (castka * 5 * (index - 1000) / 1000)

/-- § 40 odst. 2 písm. a), b), e) a f): druhy příjmů, které se pro pracovní bonus započítávají
bez dalších podmínek, a písm. c) a d) s podmínkou celého měsíce. Písm. e) bere jen
zahraniční obdobu písm. a) až c). -/
def zohlednuje : Druh → Bool
  | .zavisla | .osvc | .nemocenska | .odmenaPestouna | .rodicovskyPoPPM => true
  | .zahranicni .zavisla | .zahranicni .osvc | .zahranicni .nemocenska => true
  | _ => false

/-- § 40 odst. 2: příjem zohledňovaný pro pracovní bonus jako součet započitatelných příjmů
z rozhodného období. -/
def prijemProBonus (v : VykladCelyMesic) (xs : List Prijem) : Nat :=
  let zapocist (x : Prijem) : Bool :=
    zohlednuje x.druh &&
      (!podminenyCelymMesicem x.druh ||
        match v with
        | .poMesicich => x.celyMesic
        | .celeObdobi => xs.any (fun y => y.druh == x.druh && y.celyMesic))
  ((xs.filter zapocist).map (·.castka)).foldl (· + ·) 0

/-- § 40 odst. 1: pracovní bonus je součástí dávky, má-li domácnost příjem zohledňovaný pro
pracovní bonus a je-li aspoň jedna z ostatních částek dávky vyšší než nula. -/
def jeSoucastiBonusu (prijemBonus : Nat) (ostatniCastky : List Nat) : Bool :=
  prijemBonus > 0 && ostatniCastky.any (fun c => c > 0)

/-- § 41: měsíční výše pracovního bonusu v haléřích. Do 1,6násobku životního minima 40 %
příjmu pro bonus (odst. 1). Nad ním 40 % z toho, o co příjem pro bonus převyšuje přesah
rozhodného příjmu nad 1,6násobkem, minus 30 % tohoto přesahu (odst. 2), a vyjde-li odčítaná
část větší, nula (odst. 3). Počítá se v desetinách Kč, aby 1,6násobek vyšel celý. -/
def vysePracovnihoBonusu (p zm b : Nat) : Nat :=
  if 10 * p ≤ 16 * zm then 40 * b
  else
    let presah := 10 * p - 16 * zm
    let a := 4 * (10 * b - presah)
    let c := 3 * presah
    if c > a then 0 else a - c

end Kroky

open Kroky

/-- Happy: § 39 odst. 2 písm. b), příjem dvojnásobek životního minima, 1 000 Kč na dítě. -/
theorem happy_castka_pasmo_b : castkaNaDite false 20000 10000 = 100000 := by decide +kernel

/-- Happy: § 39 odst. 2 písm. a), příjem 3,5násobek životního minima, 500 Kč na dítě. -/
theorem happy_castka_pasmo_a : castkaNaDite false 35000 10000 = 50000 := by decide +kernel

/-- Happy: § 39 odst. 2 písm. c), všichni členové zranitelní, 1 000 Kč na dítě. -/
theorem happy_castka_zranitelni : castkaNaDite true 12000 10000 = 100000 := by decide +kernel

/-- Failing: nad čtyřnásobkem životního minima na dítě nic nepřipadá. -/
theorem failing_castka_nad_ctyrnasobkem : castkaNaDite false 40001 10000 = 0 := by decide +kernel

/-- Failing (sviňárna): příjem přesně 1,43násobek dává 500 Kč na dítě, o korunu vyšší
příjem dává 1 000 Kč. U tří dětí koruna příjmu navíc přinese 1 500 Kč bonusu. -/
theorem failing_skok_na_hranici_143 :
    bonusNaDeti (castkaNaDite false 14300 10000) [false, false, false] = 150000 ∧
    bonusNaDeti (castkaNaDite false 14301 10000) [false, false, false] = 300000 := by
  decide +kernel

/-- Happy: dvě děti, jedno vyloučené podle § 39 odst. 3, bonus je jen za druhé. -/
theorem happy_bonus_jedno_vyloucene : bonusNaDeti 100000 [true, false] = 100000 := by
  decide +kernel

/-- Výklad: rozhodnutí nabylo právní moci 15. 1. 2027. Duben 2027 je podle jednoho čtení
vyloučený, podle druhého ne, a leden naopak. -/
theorem vyklad_tri_mesice_ode_dne :
    mesicVyloucen .odMesicePravniMoci (den 2027 1 15) (mesicIndex 2027 4) = false ∧
    mesicVyloucen .celeNasledujici (den 2027 1 15) (mesicIndex 2027 4) = true ∧
    mesicVyloucen .odeDneDoDne (den 2027 1 15) (mesicIndex 2027 4) = true ∧
    mesicVyloucen .odMesicePravniMoci (den 2027 1 15) (mesicIndex 2027 1) = true ∧
    mesicVyloucen .celeNasledujici (den 2027 1 15) (mesicIndex 2027 1) = false := by
  decide +kernel

/-- Failing: pátý měsíc po právní moci už vyloučený není při žádném čtení. -/
theorem failing_vylouceni_skoncilo :
    mesicVyloucen .odeDneDoDne (den 2027 1 15) (mesicIndex 2027 5) = false := by decide +kernel

/-- Výklad: index vzrostl na 106,0 %. Strop zvýšení částky 1 000 Kč je podle jednoho čtení
530 Kč, podle druhého 300 Kč. -/
theorem vyklad_strop_zvyseni :
    maxZvyseni .petinasobekHodnoty 100000 1060 = some 53000 ∧
    maxZvyseni .petinasobekRustu 100000 1060 = some 30000 := by decide +kernel

/-- Failing: růst indexu 4,9 % na zvýšení nestačí. -/
theorem failing_index_pod_pet_procent :
    maxZvyseni .petinasobekRustu 100000 1049 = none := by decide +kernel

/-- Výklad: nemocenská celý leden 10 000 Kč a půl února 5 000 Kč. Podle jednoho čtení se
započte jen leden, podle druhého i únor. -/
theorem vyklad_nemocenska_cely_mesic :
    prijemProBonus .poMesicich
      [⟨.nemocenska, 10000, true⟩, ⟨.nemocenska, 5000, false⟩] = 10000 ∧
    prijemProBonus .celeObdobi
      [⟨.nemocenska, 10000, true⟩, ⟨.nemocenska, 5000, false⟩] = 15000 := by decide +kernel

/-- Failing (sviňárna): kdo onemocní v polovině měsíce (mzda 10 000 Kč a nemocenská 6 000 Kč),
má pro bonus jen mzdu. Kdo je nemocný celý měsíc (nemocenská 12 000 Kč), má víc. -/
theorem failing_kratsi_nemoc_horsi :
    prijemProBonus .poMesicich [⟨.zavisla, 10000, false⟩, ⟨.nemocenska, 6000, false⟩] = 10000 ∧
    prijemProBonus .celeObdobi [⟨.zavisla, 10000, false⟩, ⟨.nemocenska, 6000, false⟩] = 10000 ∧
    prijemProBonus .poMesicich [⟨.nemocenska, 12000, true⟩] = 12000 := by decide +kernel

/-- Failing (sviňárna): rodičovský příspěvek po peněžité pomoci v mateřství se započte,
obdobná zahraniční dávka po zahraniční mateřské ne. -/
theorem failing_zahranicni_rodicovsky :
    prijemProBonus .poMesicich [⟨.rodicovskyPoPPM, 8000, true⟩] = 8000 ∧
    prijemProBonus .poMesicich [⟨.zahranicni .rodicovskyPoPPM, 8000, true⟩] = 0 := by
  decide +kernel

/-- Happy: mzda se započte a domácnost má jinou kladnou částku dávky, bonus je součástí dávky. -/
theorem happy_bonus_je_soucasti :
    jeSoucastiBonusu (prijemProBonus .poMesicich [⟨.zavisla, 15000, true⟩]) [0, 120000] = true := by
  decide +kernel

/-- Failing: ostatní částky dávky jsou nulové, pracovní bonus součástí dávky není. -/
theorem failing_bonus_bez_ostatnich_castek :
    jeSoucastiBonusu 15000 [0, 0] = false := by decide +kernel

/-- Happy: § 41 odst. 1, příjem 15 000 Kč pod 1,6násobkem minima 10 000 Kč, bonus 40 %, tedy 6 000 Kč. -/
theorem happy_bonus_pod_hranici : vysePracovnihoBonusu 15000 10000 15000 = 600000 := by
  decide +kernel

/-- Happy: § 41 odst. 2, příjem 20 000 Kč, přesah 4 000 Kč, bonus 40 % z 16 000 minus 30 % ze
4 000, tedy 6 400 − 1 200 = 5 200 Kč. -/
theorem happy_bonus_nad_hranici : vysePracovnihoBonusu 20000 10000 20000 = 520000 := by
  decide +kernel

/-- Failing: § 41 odst. 3, příjem 40 000 Kč, odčítaná část 7 200 Kč převýší 6 400 Kč, bonus 0 Kč. -/
theorem failing_bonus_nulovy : vysePracovnihoBonusu 40000 10000 40000 = 0 := by decide +kernel

end Pravo.DavkaPomoci.Kus11a
