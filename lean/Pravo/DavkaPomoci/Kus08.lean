import Pravo.Spravni.Kroky

-- Zákon 151/2025 Sb. o dávce státní sociální pomoci, § 24 až § 28: náklady na bydlení za
-- užívání jiného prostoru k bydlení, ubytovací zařízení, náklady na energie, tuhá paliva a
-- normativní nájemné. Částky jsou celé koruny, příjmy a životní minimum za měsíc.

namespace Pravo.DavkaPomoci.Kus08
open Pravo.Spravni

/-- § 24 odst. 1 a 2, § 25: právní titul, na jehož základě domácnost jiný prostor užívá. -/
inductive Titul where
  | vlastnictvi
  | druzstvo
  | sluzebnost
  | jinyTitul
  | ubytovaciZarizeni
deriving DecidableEq, Repr

/-- Jak číst hranici 1,43násobku, kterou zákon dává do písmene a) i do písmene b). -/
inductive Hranice where
  /-- Příjem přesně na hranici spadá pod písmeno a), energetický paušál. -/
  | prednostA
  /-- Příjem přesně na hranici spadá pod písmeno b), skutečné náklady. -/
  | prednostB
deriving DecidableEq, Repr

/-- Jak číst částku za tuhá paliva v § 26 odst. 4. -/
inductive TuhaVyklad where
  /-- Částka se přičte ke skutečně zaplaceným tuhým palivům. -/
  | navic
  /-- Částka nahradí skutečně zaplacená tuhá paliva. -/
  | misto
deriving DecidableEq, Repr

/-- Jak číst „pětinásobek příslušného indexu“ v § 27 odst. 1. -/
inductive IndexVyklad where
  /-- Pětinásobek hodnoty indexu v bodech, v korunách. -/
  | body
  /-- Pětinásobek procentního růstu indexu, jako podíl z dosavadní částky. -/
  | rust
deriving DecidableEq, Repr

/-- S čím se v § 28 odst. 2 srovnává normativní nájemné větší domácnosti. -/
inductive VyrovnaniVyklad where
  /-- S částkou vypočtenou podle odstavce 1 pro menší domácnost. -/
  | vypoctena
  /-- S částkou už vyhlášenou pro menší domácnost, takže vyrovnání postupuje dál. -/
  | kaskada
deriving DecidableEq, Repr

/-- Pořadové číslo měsíce pro § 27 odst. 2. -/
def mesic (r m : Nat) : Nat := r * 12 + (m - 1)

/-- Řazení vkládáním, pomocná funkce pro decil. -/
def vloz (x : Nat) : List Nat → List Nat
  | [] => [x]
  | y :: ys => if x ≤ y then x :: y :: ys else y :: vloz x ys

/-- Seřazení uhrazených nájemných vzestupně. -/
def serad : List Nat → List Nat
  | [] => []
  | x :: xs => vloz x (serad xs)

namespace Kroky

/-- § 24 odst. 1 písm. a): příjmy domácnosti jsou 1,43násobek životního minima nebo vyšší. -/
def aspon143 (prijem zm : Nat) : Bool := 143 * zm ≤ 100 * prijem

/-- § 24 odst. 1 písm. b): příjmy domácnosti jsou do výše 1,43násobku životního minima. -/
def do143 (prijem zm : Nat) : Bool := 100 * prijem ≤ 143 * zm

/-- § 24 odst. 1 a 2, § 25: část nákladů za energie. Při příjmu nejméně 1,43násobku životního
minima celý energetický paušál, při nižším skutečné náklady nejvýš do 1,2násobku paušálu.
Příjem přesně na hranici splňuje obě písmena, proto o něm rozhoduje parametr `h`. -/
def energieCast (h : Hranice) (prijem zm pausal skutecne : Nat) : Nat :=
  let b := min skutecne (12 * pausal / 10)
  if aspon143 prijem zm && do143 prijem zm then
    match h with
    | .prednostA => pausal
    | .prednostB => b
  else if aspon143 prijem zm then pausal else b

/-- § 24 odst. 1 a 2, § 25: část nákladů za samotné bydlení. Vlastník, člen družstva a oprávněný
ze služebnosti dostane 80 % vlastnického paušálu, jinak se počítá uhrazené nájemné nebo cena
ubytování, nejvýš 80 % normativního nájemného. -/
def bydleniCast (t : Titul) (vlastnickyPausal normativni najemne : Nat) : Nat :=
  match t with
  | .vlastnictvi | .druzstvo | .sluzebnost => 8 * vlastnickyPausal / 10
  | .jinyTitul | .ubytovaciZarizeni => min najemne (8 * normativni / 10)

/-- § 24 a § 25: náklady na bydlení za užívání jiného prostoru k bydlení jako součet obou částí. -/
def nakladyJinyProstor (h : Hranice) (t : Titul)
    (vlastnickyPausal normativni najemne prijem zm pausal skutecne : Nat) : Nat :=
  bydleniCast t vlastnickyPausal normativni najemne + energieCast h prijem zm pausal skutecne

/-- § 26 odst. 1: k nájemnému nebo ceně ubytování se přičtou plnění spojená s užíváním bytu
kromě dálkového vytápění, pokud v nich už nejsou. -/
def najemneSeSluzbami (najemne sluzbyBezVytapeni : Nat) (sluzbyVNajemnem : Bool) : Nat :=
  if sluzbyVNajemnem then najemne else najemne + sluzbyBezVytapeni

/-- § 26 odst. 3: skutečné náklady jsou zálohy a vyúčtování zaplacené v rozhodném období po
odečtení vrácených částek. -/
def zaplacenoZaObdobi (zalohy vyuctovano vraceno : Nat) : Nat := zalohy + vyuctovano - vraceno

/-- § 26 odst. 4 a 5: měsíční částka za tuhá paliva podle počtu členů, 1,4násobek, jsou-li
všichni členové zranitelnými osobami. -/
def tuhaPalivaCastka (clenu : Nat) (vsichniZranitelni : Bool) : Nat :=
  let z := match clenu with
    | 0 => 0
    | 1 => 1500
    | 2 => 2000
    | 3 => 2500
    | 4 => 3000
    | _ => 3500
  if vsichniZranitelni then z * 14 / 10 else z

/-- § 26 odst. 2 až 4: skutečné měsíční náklady na energie. Domácnost s příjmem do 1,43násobku
životního minima, která topí tuhými palivy, dostane částku podle odstavce 4. Zda se přičte ke
skutečně zaplaceným palivům, nebo je nahradí, rozhoduje parametr `v`. -/
def skutecneNakladyEnergie (v : TuhaVyklad) (prijem zm ostatni tuhaZaplaceno clenu : Nat)
    (pouzivaTuha vsichniZranitelni : Bool) : Nat :=
  if pouzivaTuha && do143 prijem zm then
    match v with
    | .navic => ostatni + tuhaZaplaceno + tuhaPalivaCastka clenu vsichniZranitelni
    | .misto => ostatni + tuhaPalivaCastka clenu vsichniZranitelni
  else ostatni + tuhaZaplaceno

/-- § 27 odst. 1: vláda smí zvýšit částky, jen když index cen tuhých paliv (počátek období = 100)
vzrostl nejméně o 5 %. -/
def lzeZvysitTuha (index : Nat) : Bool := 105 ≤ index

/-- § 27 odst. 1: nejvyšší přípustné zvýšení částky. Čtení „pětinásobku indexu“ volí `v`. -/
def stropZvyseni (v : IndexVyklad) (castka index : Nat) : Nat :=
  if lzeZvysitTuha index then
    match v with
    | .body => 5 * index
    | .rust => castka * (5 * (index - 100)) / 100
  else 0

/-- § 27 odst. 2: rozhodné období začíná měsícem po konci předchozího rozhodného období a končí
tři měsíce před účinností nařízení. Bez předchozího zvýšení začátek zákon neurčuje. -/
def rozhodneObdobi (konecPredchoziho : Option Nat) (ucinnost : Nat) : Option (Nat × Nat) :=
  match konecPredchoziho with
  | some k => some (k + 1, ucinnost - 3)
  | none => none

/-- § 28 odst. 1 písm. a) až e): částka na plnění spojená s užíváním bytu. -/
def sluzbyNormativ (clenu : Nat) : Nat :=
  match clenu with
  | 0 => 0
  | 1 => 880
  | 2 => 1240
  | 3 => 1600
  | 4 => 1710
  | _ => 1820

/-- § 28 odst. 1 a 3: úroveň k-tého decilu uhrazených nájemných. Bez údajů není co spočítat. -/
def decil (k : Nat) (l : List Nat) : Option Nat :=
  match l with
  | [] => none
  | _ => (serad l)[(k * l.length + 9) / 10 - 1]?

/-- § 28 odst. 1: normativní nájemné je pátý decil uhrazených nájemných v okrese a kategorii
plus částka na plnění spojená s užíváním bytu. -/
def normativniNajemne (najemne : List Nat) (clenu : Nat) : Option Nat :=
  (decil 5 najemne).map (· + sluzbyNormativ clenu)

/-- § 28 odst. 2 ve čtení „vypočtená“: srovnání s vypočtenou částkou menší domácnosti. -/
def vyrovnejVypoctena : Nat → List Nat → List Nat
  | _, [] => []
  | p, x :: xs => (if x < p then p else x) :: vyrovnejVypoctena x xs

/-- § 28 odst. 2 ve čtení „vyhlášená“: srovnání s už vyrovnanou částkou menší domácnosti. -/
def vyrovnejKaskada : Nat → List Nat → List Nat
  | _, [] => []
  | p, x :: xs =>
    let y := if x < p then p else x
    y :: vyrovnejKaskada y xs

/-- § 28 odst. 2: vyhlášené normativní nájemné pro jedno- až pětičlennou domácnost v okrese. -/
def vyrovnej (v : VyrovnaniVyklad) : List Nat → List Nat
  | [] => []
  | x :: xs =>
    match v with
    | .vypoctena => x :: vyrovnejVypoctena x xs
    | .kaskada => x :: vyrovnejKaskada x xs

end Kroky

open Kroky

/-- Happy: nájemník s příjmem 10 000 Kč při životním minimu 10 000 Kč platí 9 000 Kč, normativ
je 12 000 Kč, energie stojí 2 500 Kč při paušálu 3 000 Kč. Započte se 9 000 + 2 500. -/
theorem happy_najem_pod_stropem :
    nakladyJinyProstor .prednostA .jinyTitul 0 12000 9000 10000 10000 3000 2500 = 11500 := by
  decide +kernel

/-- Failing: nájemné 11 000 Kč přes strop 80 % normativu se započte jen do 9 600 Kč a energie
4 000 Kč jen do 1,2násobku paušálu, tedy 3 600 Kč. -/
theorem failing_najem_nad_stropem :
    nakladyJinyProstor .prednostA .jinyTitul 0 12000 11000 10000 10000 3000 4000 = 13200 := by
  decide +kernel

/-- Happy: vlastník s vlastnickým paušálem 5 000 Kč a příjmem dvojnásobku životního minima
dostane 4 000 Kč a celý energetický paušál 3 000 Kč bez ohledu na skutečné náklady. -/
theorem happy_vlastnik_pausal :
    nakladyJinyProstor .prednostB .vlastnictvi 5000 0 0 20000 10000 3000 500 = 7000 := by
  decide +kernel

/-- Happy: ubytovna podle § 25, cena 6 000 Kč a služby 1 000 Kč mimo cenu se sečtou. -/
theorem happy_ubytovna_se_sluzbami :
    bydleniCast .ubytovaciZarizeni 0 12000 (najemneSeSluzbami 6000 1000 false) = 7000 := by
  decide +kernel

/-- Výklad: příjem přesně 14 300 Kč při životním minimu 10 000 Kč splňuje písmeno a) i b).
Podle jednoho čtení se započte paušál 3 000 Kč, podle druhého skutečné náklady 1 000 Kč. -/
theorem vyklad_hranice_143 :
    aspon143 14300 10000 = true ∧ do143 14300 10000 = true ∧
    energieCast .prednostA 14300 10000 3000 1000 = 3000 ∧
    energieCast .prednostB 14300 10000 3000 1000 = 1000 := by
  decide +kernel

/-- Sviňárna: chudší domácnost s příjmem 14 000 Kč, která šetří a za energie platí 1 000 Kč,
dostane započteno 1 000 Kč. Bohatší domácnost s příjmem 15 000 Kč a stejnými náklady
dostane celý paušál 3 000 Kč. -/
theorem failing_chudsi_dostane_mene :
    energieCast .prednostA 14000 10000 3000 1000 = 1000 ∧
    energieCast .prednostA 15000 10000 3000 1000 = 3000 := by
  decide +kernel

/-- Happy: dvoučlenná domácnost pod hranicí, která topí uhlím, dostane 2 000 Kč za tuhá paliva,
při samých zranitelných členech 2 800 Kč. -/
theorem happy_tuha_paliva :
    tuhaPalivaCastka 2 false = 2000 ∧ tuhaPalivaCastka 2 true = 2800 := by
  decide +kernel

/-- Výklad: domácnost platí 800 Kč za elektřinu a 1 200 Kč měsíčně za uhlí. Když se částka
1 500 Kč přičte k zaplacenému uhlí, vyjde 3 500 Kč, když ho nahradí, 2 300 Kč. -/
theorem vyklad_tuha_paliva_navic_nebo_misto :
    skutecneNakladyEnergie .navic 9000 10000 800 1200 1 true false = 3500 ∧
    skutecneNakladyEnergie .misto 9000 10000 800 1200 1 true false = 2300 := by
  decide +kernel

/-- Failing: při růstu indexu o 4 % vláda částky zvýšit nesmí. -/
theorem failing_tuha_maly_rust :
    lzeZvysitTuha 104 = false ∧ stropZvyseni .body 1500 104 = 0 := by
  decide +kernel

/-- Výklad: index vzrostl na 110. Pětinásobek indexu v bodech dává strop 550 Kč, pětinásobek
růstu o 10 % dává u částky 1 500 Kč strop 750 Kč. -/
theorem vyklad_petinasobek_indexu :
    stropZvyseni .body 1500 110 = 550 ∧ stropZvyseni .rust 1500 110 = 750 := by
  decide +kernel

/-- Happy: předchozí rozhodné období skončilo v březnu 2027, nařízení je účinné od ledna 2028.
Nové období běží od dubna do října 2027. -/
theorem happy_rozhodne_obdobi :
    rozhodneObdobi (some (mesic 2027 3)) (mesic 2028 1) = some (mesic 2027 4, mesic 2027 10) := by
  decide +kernel

/-- Failing: při prvním zvýšení předchozí období neexistuje a začátek nového nejde určit. -/
theorem failing_prvni_rozhodne_obdobi :
    rozhodneObdobi none (mesic 2028 1) = none := by
  decide +kernel

/-- Happy: pátý decil z deseti nájemných je páté nejnižší, pro tříčlennou domácnost se přičte
1 600 Kč. -/
theorem happy_normativ_decil :
    normativniNajemne [9000, 7000, 8000, 10000, 6000, 11000, 12000, 5000, 13000, 14000] 3
      = some 10600 := by
  decide +kernel

/-- Failing: v okrese, kde žádná pětičlenná domácnost s dávkou nájem neplatila, normativ nevyjde. -/
theorem failing_normativ_bez_dat :
    normativniNajemne [] 5 = none := by
  decide +kernel

/-- Výklad: vypočtené normativy pro jednu až pět osob 9 000, 10 000, 8 000, 9 000 a 9 500 Kč.
Při srovnání s vypočtenou částkou zůstane čtyřčlenné domácnosti 9 000 Kč, méně než tříčlenné
s 10 000 Kč. Při srovnání s vyhlášenou částkou dostanou větší domácnosti 10 000 Kč. -/
theorem vyklad_vyrovnani_normativu :
    vyrovnej .vypoctena [9000, 10000, 8000, 9000, 9500] = [9000, 10000, 10000, 9000, 9500] ∧
    vyrovnej .kaskada [9000, 10000, 8000, 9000, 9500] = [9000, 10000, 10000, 10000, 10000] := by
  decide +kernel

end Pravo.DavkaPomoci.Kus08
