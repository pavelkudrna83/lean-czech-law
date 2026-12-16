import Pravo.Spravni.Kroky

-- Zákon 151/2025 Sb. o dávce státní sociální pomoci, § 5 až 9: příjem ze samostatné výdělečné
-- činnosti, průměrná mzda, zranitelná osoba, osamělý rodič a nezaopatřené dítě. Částky jsou
-- v korunách za kalendářní měsíc. Každá definice v Kroky odpovídá jednomu step.. v popisu.

namespace Pravo.DavkaPomoci.Kus03
open Pravo.Spravni

/-- Druh činnosti člena domácnosti v daném čase. -/
inductive Zdroj where
  /-- Hlavní samostatná výdělečná činnost. -/
  | hlavni
  /-- Vedlejší samostatná výdělečná činnost. -/
  | vedlejsi
  /-- Příjmy podle § 4 odst. 1 písm. a) bodu 3 nebo 4. -/
  | ostatni
deriving DecidableEq, Repr

/-- Stav činnosti v kalendářním měsíci, za který se příjem zjišťuje. -/
inductive Stav where
  | vykonava
  /-- Činnost přerušená, nebo u příjmů podle § 4 žádný příjem v měsíci. -/
  | prerusena
  | ukoncena
deriving DecidableEq, Repr

/-- Pásmo paušálního režimu podle zákona o daních z příjmů. -/
inductive Pasmo where
  | p1
  | p2
  | p3
deriving DecidableEq, Repr

/-- Skutečnosti rozhodné pro § 7 odst. 1. -/
structure Osoba where
  vek : Nat
  starobniDuchod : Bool
  stupenInvalidity : Nat
  materskaNeboPorod : Bool
  rodicDiteteDo4 : Bool
  osamelyRodicDiteteDo15 : Bool
  /-- Pečuje podle písm. f) a je ohlášena jako osoba poskytující pomoc (spor řeší odst. 3). -/
  pecujeOhlasena : Bool
  stupenPrispevkuNaPeci : Nat
  nezaopatreneDite : Bool
  /-- Pořadí kalendářního měsíce po úmrtí manžela nebo partnera, 1 je měsíc následující po úmrtí. -/
  mesicPoUmrtiPartnera : Option Nat
deriving DecidableEq, Repr

namespace Kroky

/-- § 5 odst. 1: daňové přiznání za rok, který bezprostředně předchází roku, v němž začalo
období od 1. července do 30. června obsahující posuzovaný měsíc. -/
def rokPriznani (r m : Nat) : Nat := if 7 ≤ m then r - 1 else r - 2

/-- § 6 odst. 1: jedna dvanáctina součtu měsíčních průměrných mezd za červenec až červen,
zaokrouhlená na celé stokoruny dolů. -/
def prumernaMzda (mzdy : List Nat) : Nat := mzdy.foldl (· + ·) 0 / 12 / 100 * 100

/-- § 5 odst. 1: jedna dvanáctina příjmu z přiznání, u hlavní činnosti nejméně 80 % průměrné
mzdy. Text neříká, zda se hlavní činnost posuzuje za zdaňovací období, nebo za posuzovaný
měsíc, proto je to parametr `podleLoni`. -/
def prijemOdst1 (podleLoni : Bool) (druhLoni druhTed : Zdroj) (zPriznani phm : Nat) : Nat :=
  let druh := if podleLoni then druhLoni else druhTed
  let dvanactina := zPriznani / 12
  match druh with
  | .hlavni => max dvanactina (phm * 80 / 100)
  | _ => dvanactina

/-- § 5 odst. 3: kdo v předchozím zdaňovacím období činnost neměl, započítá se mu 50 %, 10 %
nebo 20 % průměrné mzdy. -/
def prijemNovacek (druh : Zdroj) (phm : Nat) : Nat :=
  match druh with
  | .hlavni => phm * 50 / 100
  | .vedlejsi => phm * 10 / 100
  | .ostatni => phm * 20 / 100

/-- § 5 odst. 4: v paušálním režimu se započítá jedno-, jedenapůl- nebo dvojnásobek průměrné
mzdy podle pásma. -/
def prijemPausal (p : Pasmo) (phm : Nat) : Nat :=
  match p with
  | .p1 => phm
  | .p2 => phm * 3 / 2
  | .p3 => phm * 2

/-- § 5 odst. 1 až 4: příjem započtený za měsíc. `none` znamená, že § 5 částku neurčuje
(odst. 2). Text neříká, zda odst. 4 má přednost před odst. 1 a 3, proto je to parametr
`pausalPrednost`. `loni` je druh činnosti a příjem z přiznání, `none` když ji člen neměl. -/
def prijemMesic (pausalPrednost podleLoni : Bool) (pausal : Option Pasmo)
    (loni : Option (Zdroj × Nat)) (ted : Zdroj) (stav : Stav) (phm : Nat) : Option Nat :=
  match stav with
  | .prerusena | .ukoncena => none
  | .vykonava =>
    let bezPausalu := match loni with
      | none => prijemNovacek ted phm
      | some (d, x) => prijemOdst1 podleLoni d ted x phm
    match pausal with
    | some p => if pausalPrednost then some (prijemPausal p phm) else some bezPausalu
    | none => some bezPausalu

/-- § 7 odst. 1 písm. a) až i): zda je osoba zranitelná. -/
def zranitelna (o : Osoba) : Bool :=
  68 ≤ o.vek || o.starobniDuchod || 2 ≤ o.stupenInvalidity || o.materskaNeboPorod
    || o.rodicDiteteDo4 || o.osamelyRodicDiteteDo15 || o.pecujeOhlasena
    || 2 ≤ o.stupenPrispevkuNaPeci || o.nezaopatreneDite
    || (match o.mesicPoUmrtiPartnera with
        | some k => 1 ≤ k && k ≤ 12
        | none => false)

/-- § 7 odst. 2: z důvodu péče o děti je v domácnosti zranitelný nejvýš jeden rodič. -/
def pocetZranitelnychRodicu (pecujicichRodicu : Nat) : Nat := min pecujicichRodicu 1

/-- § 7 odst. 3: z více pečujících o tutéž osobu je zranitelný jen ten, koho určí písemná
dohoda. Bez dohody žádný. -/
def zranitelnyPecujici (pecujicich : Nat) (dohoda : Option Nat) (kdo : Nat) : Bool :=
  if pecujicich ≤ 1 then true
  else match dohoda with
    | some k => k == kdo
    | none => false

/-- § 8: osamělý rodič nemá manžela ani partnera a nežije s druhem. -/
def osamelyRodic (manzel partner druh : Bool) : Bool := !(manzel || partner || druh)

end Kroky

open Kroky

/-- Osoba bez jakéhokoli důvodu zranitelnosti, výchozí bod scénářů. -/
def nikdo : Osoba :=
  ⟨40, false, 0, false, false, false, false, 0, false, none⟩

/-- Průměrná mzda pro scénáře: dvanáct měsíců po 45 678 Kč dává po zaokrouhlení 45 600 Kč. -/
def phm : Nat := prumernaMzda (List.replicate 12 45678)

/-- Happy: § 6 zaokrouhlí 45 678 Kč dolů na 45 600 Kč. -/
theorem happy_prumerna_mzda : phm = 45600 := by decide +kernel

/-- Happy: v červenci 2026 začíná nové období, rozhoduje přiznání za rok 2025. -/
theorem happy_rok_priznani_cervenec : rokPriznani 2026 7 = 2025 := by decide +kernel

/-- Failing: v červnu 2028 se pořád počítá z přiznání za rok 2026. Živnost, která v roce 2027
skončila krachem, se započte plným příjmem z dobrého roku 2026. -/
theorem failing_rok_priznani_pul_druheho_roku :
    rokPriznani 2028 6 = 2026 ∧
    prijemMesic true true none (some (.vedlejsi, 600000)) .vedlejsi .vykonava phm = some 50000 :=
  by decide +kernel

/-- Happy: vedlejší činnost s ročním příjmem 120 000 Kč se započte dvanáctinou 10 000 Kč. -/
theorem happy_vedlejsi_dvanactina :
    prijemMesic true true none (some (.vedlejsi, 120000)) .vedlejsi .vykonava phm = some 10000 :=
  by decide +kernel

/-- Happy: v měsíci přerušené činnosti se odst. 1 nepoužije. -/
theorem happy_preruseni_nezapocte :
    prijemMesic true true none (some (.hlavni, 600000)) .hlavni .prerusena phm = none :=
  by decide +kernel

/-- Failing: zavedený živnostník s hlavní činností a ročním příjmem 12 000 Kč se počítá
s 36 480 Kč měsíčně, nováček ve stejné situaci jen s 22 800 Kč. -/
theorem failing_zavedeny_hlavni_horsi_nez_novacek :
    prijemMesic true true none (some (.hlavni, 12000)) .hlavni .vykonava phm = some 36480 ∧
    prijemMesic true true none none .hlavni .vykonava phm = some 22800 := by decide +kernel

/-- Failing: u vedlejší činnosti je to naopak, zavedený s nulovým příjmem má 0 Kč, nováček
4 560 Kč měsíčně. -/
theorem failing_novacek_vedlejsi_horsi_nez_zavedeny :
    prijemMesic true true none (some (.vedlejsi, 0)) .vedlejsi .vykonava phm = some 0 ∧
    prijemMesic true true none none .vedlejsi .vykonava phm = some 4560 := by decide +kernel

/-- Výklad: loni hlavní činnost s příjmem 24 000 Kč, letos jen vedlejší vedle zaměstnání.
Podle stavu v zdaňovacím období 36 480 Kč, podle stavu v měsíci 2 000 Kč. -/
theorem vyklad_hlavni_podle_loni_nebo_ted :
    prijemMesic true true none (some (.hlavni, 24000)) .vedlejsi .vykonava phm = some 36480 ∧
    prijemMesic true false none (some (.hlavni, 24000)) .vedlejsi .vykonava phm = some 2000 :=
  by decide +kernel

/-- Výklad: nováček s hlavní činností v paušálním pásmu 1. Má-li přednost odst. 4, započte se
45 600 Kč, má-li přednost odst. 3, jen 22 800 Kč. -/
theorem vyklad_pausal_novacek :
    prijemMesic true true (some .p1) none .hlavni .vykonava phm = some 45600 ∧
    prijemMesic false true (some .p1) none .hlavni .vykonava phm = some 22800 := by decide +kernel

/-- Failing: vedlejší činnost s ročním příjmem 60 000 Kč. Mimo paušál se započte 5 000 Kč,
v paušálním pásmu 1 celá průměrná mzda 45 600 Kč. -/
theorem failing_pausal_vedlejsi_cela_mzda :
    prijemMesic true true none (some (.vedlejsi, 60000)) .vedlejsi .vykonava phm = some 5000 ∧
    prijemMesic true true (some .p1) (some (.vedlejsi, 60000)) .vedlejsi .vykonava phm
      = some 45600 := by decide +kernel

/-- Happy: dva pečující se písemně dohodli, zranitelný je ten první. -/
theorem happy_pecujici_dohoda :
    zranitelnyPecujici 2 (some 1) 1 = true := by decide +kernel

/-- Failing: dva pečující se nedohodnou, zranitelný není ani jeden. -/
theorem failing_pecujici_bez_dohody :
    zranitelnyPecujici 2 none 1 = false ∧ zranitelnyPecujici 2 none 2 = false := by decide +kernel

/-- Happy: pozůstalý je zranitelný ve dvanáctém měsíci po měsíci úmrtí. -/
theorem happy_pozustaly_dvanacty_mesic :
    zranitelna { nikdo with mesicPoUmrtiPartnera := some 12 } = true := by decide +kernel

/-- Failing: ve třináctém měsíci už ne. -/
theorem failing_pozustaly_trinacty_mesic :
    zranitelna { nikdo with mesicPoUmrtiPartnera := some 13 } = false := by decide +kernel

/-- Happy: z obou rodičů pečujících o děti je zranitelný jen jeden. -/
theorem happy_jeden_rodic : pocetZranitelnychRodicu 2 = 1 := by decide +kernel

/-- Failing: rodič žijící s druhem není osamělý. -/
theorem failing_osamely_s_druhem : osamelyRodic false false true = false := by decide +kernel

end Pravo.DavkaPomoci.Kus03
