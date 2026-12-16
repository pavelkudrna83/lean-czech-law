import Pravo.Spravni.Kroky

-- Zákon 151/2025 Sb., § 45 až 47: příjemce dávky, zvláštní příjemce, výplata dávky a přímá
-- úhrada nákladů na bydlení. Každá definice v jmenném prostoru Kroky odpovídá jednomu step..
-- v popisu kus12a.flowbiz. Kalendářní měsíce se počítají jako pořadová čísla `mesic r m`.

namespace Pravo.DavkaPomoci.Kus12a
open Pravo.Spravni

/-- Pořadové číslo kalendářního měsíce, aby šlo měsíce sčítat a porovnávat. -/
def mesic (r m : Nat) : Nat := r * 12 + (m - 1)

/-- Jak se počítá „dvanáctý kalendářní měsíc od měsíce" v § 46 odst. 1. -/
inductive Pocitani where
  /-- Měsíc, od kterého se počítá, je první z dvanácti. -/
  | vcetne
  /-- Prvním z dvanácti je až měsíc následující. -/
  | odNasledujiciho
deriving DecidableEq, Repr

/-- Na který měsíc se v § 46 odst. 3 vztahuje „od kalendářního měsíce následujícího". -/
inductive VykladZmeny where
  /-- Měsíc, ve kterém se peníze posílají. -/
  | mesicVyplaty
  /-- Měsíc, za který dávka náleží. Vyplácí se o měsíc později. -/
  | mesicNaroku
deriving DecidableEq, Repr

/-- Způsob výplaty podle § 46 odst. 2. -/
inductive Zpusob where
  | ucetPrijemce
  | ucetManzelaNeboPartnera
  | postovniPoukaz
deriving DecidableEq, Repr

/-- Měsíc, ve kterém součet malých částek od měsíce `od` poprvé dosáhne 300 Kč. -/
def mesicDosazeni (od : Nat) : List Nat → Nat → Option Nat
  | [], _ => none
  | c :: cs, s => if 300 ≤ s + c then some od else mesicDosazeni (od + 1) cs (s + c)

namespace Kroky

/-- § 45 odst. 2: zvláštního příjemce lze ustanovit, je-li dán některý ze tří důvodů
a ustanovovaná osoba s tím souhlasí. -/
def lzeUstanovitZvlastnihoPrijemce (neniUcel poskozeniDomacnosti nemuzePrijimat souhlas : Bool) : Bool :=
  (neniUcel || poskozeniDomacnosti || nemuzePrijimat) && souhlas

/-- § 46 odst. 1 věta první: dávka za měsíc `b` se vyplácí v měsíci bezprostředně následujícím. -/
def mesicRadneVyplaty (b : Nat) : Nat := b + 1

/-- § 46 odst. 1 věta druhá: nejzazší měsíc výplaty malých částek, dvanáctý měsíc od prvního
měsíce pod 300 Kč. Jak se dvanáct měsíců počítá, text nerozhoduje, proto parametr. -/
def stropMalych (p : Pocitani) (prvni : Nat) : Nat :=
  match p with
  | .vcetne => prvni + 11
  | .odNasledujiciho => prvni + 12

/-- § 46 odst. 1 věta druhá: částky pod 300 Kč za měsíce od `od` se vyplatí v měsíci po dosažení
součtu 300 Kč, nejpozději v měsíci stropu odvozeného od měsíce `prvni`. -/
def mesicVyplatyMalych (p : Pocitani) (prvni od : Nat) (castky : List Nat) : Nat :=
  let strop := stropMalych p prvni
  let dle := match mesicDosazeni od castky 0 with
    | some m => min (m + 1) strop
    | none => strop
  max (od + 1) dle

/-- § 46 odst. 2: na účet lze vyplácet, jen má-li příjemce v době určení způsobu výplaty právo
s účtem disponovat. Poštovní poukaz jde vždy. -/
def pripustnyZpusob (z : Zpusob) (pravoDisponovatPriUrceni : Bool) : Bool :=
  match z with
  | .postovniPoukaz => true
  | _ => pravoDisponovatPriUrceni

/-- § 46 odst. 3: změna účtu nebo způsobu výplaty platí od měsíce po měsíci žádosti. -/
def naNovyUcet (v : VykladZmeny) (mesicZadosti mesicVyplaty : Nat) : Bool :=
  match v with
  | .mesicVyplaty => mesicZadosti + 1 ≤ mesicVyplaty
  | .mesicNaroku => mesicZadosti + 1 ≤ mesicVyplaty - 1

/-- § 46 odst. 4: do ciziny se dávka vyplácí, jen stanoví-li to přímo použitelný předpis EU. -/
def vyplatitDoCiziny (predpisEU : Bool) : Bool := predpisEU

/-- § 47 odst. 1: o přímé úhradě lze rozhodnout, když členům domácnosti vznikl nárok na dávku
a hrozí jim ztráta bydlení. -/
def lzePrimaUhrada (narok hrozbaZtraty : Bool) : Bool := narok && hrozbaZtraty

/-- § 47 odst. 1: přímá úhrada je nejvýš ve výši dávky. -/
def vysePrimeUhrady (naklady davka : Nat) : Nat := min naklady davka

/-- § 47 odst. 3: přímá úhrada trvá, dokud Úřad práce nezjistí, že hrozba ztráty bydlení pominula. -/
def trvaPrimaUhrada (uradZjistilKonecHrozby : Bool) : Bool := !uradZjistilKonecHrozby

end Kroky

open Kroky

/-- Happy: obecní sociální pracovnice souhlasí a příjemce výplatu přijímat nemůže, ustanovit ji lze. -/
theorem happy_zvlastni_prijemce_se_souhlasem :
    lzeUstanovitZvlastnihoPrijemce false false true true = true := by decide +kernel

/-- Failing: bez souhlasu ustanovované osoby zvláštního příjemce ustanovit nelze. -/
theorem failing_zvlastni_prijemce_bez_souhlasu :
    lzeUstanovitZvlastnihoPrijemce true true true false = false := by decide +kernel

/-- Happy: dávka za listopad 2026 se vyplácí v prosinci 2026. -/
theorem happy_radna_vyplata :
    mesicRadneVyplaty (mesic 2026 11) = mesic 2026 12 := by decide +kernel

/-- Happy: 100 Kč měsíčně od ledna 2027, v březnu součet dosáhne 300 Kč, výplata v dubnu
při obou způsobech počítání. -/
theorem happy_male_castky_dosahnou_300 :
    mesicVyplatyMalych .vcetne (mesic 2027 1) (mesic 2027 1) [100, 100, 100] = mesic 2027 4 ∧
    mesicVyplatyMalych .odNasledujiciho (mesic 2027 1) (mesic 2027 1) [100, 100, 100] = mesic 2027 4 := by
  decide +kernel

/-- Failing: 20 Kč měsíčně od ledna 2027, 300 Kč by se sešlo až v březnu 2028. Výplata v únoru
2028 je pozdě při obou výkladech, strop je dřív. -/
theorem failing_male_castky_unor_2028_pozde :
    (decide (mesic 2028 2 ≤ mesicVyplatyMalych .vcetne (mesic 2027 1) (mesic 2027 1) (List.replicate 15 20))) = false ∧
    (decide (mesic 2028 2 ≤ mesicVyplatyMalych .odNasledujiciho (mesic 2027 1) (mesic 2027 1) (List.replicate 15 20))) = false := by
  decide +kernel

/-- Výklad: týž případ, 20 Kč měsíčně od ledna 2027. Podle toho, zda se leden počítá jako první
z dvanácti měsíců, musí být peníze venku do konce prosince 2027, nebo až do konce ledna 2028. -/
theorem vyklad_dvanacty_mesic :
    mesicVyplatyMalych .vcetne (mesic 2027 1) (mesic 2027 1) (List.replicate 15 20) = mesic 2027 12 ∧
    mesicVyplatyMalych .odNasledujiciho (mesic 2027 1) (mesic 2027 1) (List.replicate 15 20) = mesic 2028 1 := by
  decide +kernel

/-- Výklad: od ledna do března 2027 po 100 Kč, v dubnu výplata 300 Kč. Od června 2027 zase
20 Kč měsíčně. Když je „prvním" měsícem leden (první vůbec), strop je prosinec 2027. Když je to
červen (první nové řady), strop je květen 2028. -/
theorem vyklad_prvni_mesic_po_vyplate :
    mesicVyplatyMalych .vcetne (mesic 2027 1) (mesic 2027 6) (List.replicate 15 20) = mesic 2027 12 ∧
    mesicVyplatyMalych .vcetne (mesic 2027 6) (mesic 2027 6) (List.replicate 15 20) = mesic 2028 5 := by
  decide +kernel

/-- Happy: na účet manžela lze vyplácet, má-li příjemce při určení způsobu výplaty právo s ním
disponovat. -/
theorem happy_ucet_manzela_s_dispozici :
    pripustnyZpusob .ucetManzelaNeboPartnera true = true := by decide +kernel

/-- Failing: bez dispozičního práva na účet manžela vyplácet nelze. -/
theorem failing_ucet_manzela_bez_dispozice :
    pripustnyZpusob .ucetManzelaNeboPartnera false = false := by decide +kernel

/-- Happy: změna účtu požadovaná v prosinci 2026 se u výplaty v únoru 2027 projeví při obou výkladech. -/
theorem happy_zmena_uctu_unor :
    naNovyUcet .mesicVyplaty (mesic 2026 12) (mesic 2027 2) = true ∧
    naNovyUcet .mesicNaroku (mesic 2026 12) (mesic 2027 2) = true := by decide +kernel

/-- Sviňárna: dávka jde na účet partnera, se kterým se příjemkyně rozešla. O změnu účtu požádá
1. 12. 2026, prosincová výplata přesto odejde na starý účet, ať se § 46 odst. 3 čte jakkoli. -/
theorem svinarna_vyplata_na_ucet_byvaleho_partnera :
    naNovyUcet .mesicVyplaty (mesic 2026 12) (mesic 2026 12) = false ∧
    naNovyUcet .mesicNaroku (mesic 2026 12) (mesic 2026 12) = false := by decide +kernel

/-- Výklad: táž žádost z prosince 2026. Lednová výplata 2027 jde na nový účet, pokud „měsíc"
znamená měsíc výplaty, a ještě na starý, pokud znamená měsíc, za který dávka náleží. -/
theorem vyklad_zmena_uctu_leden :
    naNovyUcet .mesicVyplaty (mesic 2026 12) (mesic 2027 1) = true ∧
    naNovyUcet .mesicNaroku (mesic 2026 12) (mesic 2027 1) = false := by decide +kernel

/-- Happy: předpis EU výplatu do ciziny stanoví, dávka se tam vyplatí. -/
theorem happy_cizina_podle_eu : vyplatitDoCiziny true = true := by decide +kernel

/-- Failing: bez předpisu EU se do ciziny nevyplácí. -/
theorem failing_cizina_bez_eu : vyplatitDoCiziny false = false := by decide +kernel

/-- Happy: nárok vznikl a hrozí ztráta bydlení, nájem 9 000 Kč, dávka 6 500 Kč, přímo se
pronajímateli pošle 6 500 Kč. -/
theorem happy_prima_uhrada :
    lzePrimaUhrada true true = true ∧ vysePrimeUhrady 9000 6500 = 6500 := by decide +kernel

/-- Failing: bez hrozby ztráty bydlení o přímé úhradě rozhodnout nelze. -/
theorem failing_prima_uhrada_bez_hrozby : lzePrimaUhrada true false = false := by decide +kernel

/-- Failing: jakmile Úřad práce zjistí, že hrozba pominula, přímá úhrada končí. -/
theorem failing_prima_uhrada_skonci : trvaPrimaUhrada true = false := by decide +kernel

end Pravo.DavkaPomoci.Kus12a
