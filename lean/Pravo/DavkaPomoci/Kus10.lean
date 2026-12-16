import Pravo.Spravni.Kroky

-- Zákon 151/2025 Sb., § 34 až § 38: výše složky na bydlení, složka na živobytí, podpůrný
-- plán a bonus na dítě. Každá definice v Kroky odpovídá jednomu step.. v popisu. Částky jsou
-- v korunách, dny jsou pořadová čísla z Kalendar.lean, měsíce jsou pořadová čísla r * 12 + (m - 1).

namespace Pravo.DavkaPomoci.Kus10
open Pravo.Spravni

/-- Člen domácnosti. Kdo je zranitelná osoba, pracovně aktivní nebo nezaopatřené dítě,
určují ustanovení mimo tento kus, proto jsou to vstupní údaje. -/
structure Clen where
  dite : Bool
  aktivni : Bool
  zranitelna : Bool
deriving DecidableEq, Repr

/-- Kalendářní měsíc jako pořadové číslo. -/
def mesic (r m : Nat) : Nat := r * 12 + (m - 1)

/-- Měsíc, do kterého padne den. -/
def mesicDne (n : Nat) : Nat := let x := zCisla n; mesic x.r x.m

/-- První den měsíce s pořadovým číslem `k`. -/
def prvniDen (k : Nat) : Nat := den (k / 12) (k % 12 + 1) 1

/-- Poslední den měsíce s pořadovým číslem `k`. -/
def posledniDen (k : Nat) : Nat := prvniDen (k + 1) - 1

/-- Tři čtení § 34 odst. 2, co znamená vypočítat složku „bez zohlednění“ osoby. -/
inductive VykladBezOsoby where
  /-- Odečte se jen podíl osoby na nákladech, její příjem se dál počítá. -/
  | jenNaklady
  /-- Osoba zmizí z výpočtu úplně, s podílem na nákladech i s příjmem. -/
  | uplne
  /-- Náklady zůstanou celé, vynechá se jen příjem osoby. -/
  | jenPrijem
deriving DecidableEq, Repr

namespace Kroky

/-- § 34 odst. 1: složka na bydlení je rozdíl rozhodných nákladů na bydlení a určené části
rozhodného příjmu, záporný rozdíl dává 0 Kč. -/
def slozkaBydleni (naklady urcenaCast : Nat) : Nat := naklady - urcenaCast

/-- § 34 odst. 2: osoba bez nároku, protože není pracovně aktivní ani zranitelná. -/
def bezNaroku (c : Clen) : Bool := !c.aktivni && !c.zranitelna

/-- § 34 odst. 2: složka na bydlení bez zohlednění osoby bez nároku. Náklady se dělí
rovným dílem mezi `clenu` členů, `podilPct` je určená část příjmu v procentech. Co přesně
se nezohlední, text neříká, proto je to parametr `v`. -/
def bydleniBezOsoby (v : VykladBezOsoby) (naklady clenu podilPct prijemOstatnich prijemOsoby : Nat) : Nat :=
  let nakladyBez := naklady * (clenu - 1) / clenu
  match v with
  | .jenNaklady => slozkaBydleni nakladyBez (podilPct * (prijemOstatnich + prijemOsoby) / 100)
  | .uplne => slozkaBydleni nakladyBez (podilPct * prijemOstatnich / 100)
  | .jenPrijem => slozkaBydleni naklady (podilPct * prijemOstatnich / 100)

/-- § 34 odst. 3: když kterýkoli člen domácnosti opakovaně znemožní posouzení skutečností,
je složka na bydlení celé domácnosti 0 Kč. Seznam drží počet znemožnění u každého člena,
opakovaně znamená aspoň dvakrát. -/
def bydleniPoZnemozneni (znemozneni : List Nat) (vyse : Nat) : Nat :=
  if znemozneni.any (fun k => 2 ≤ k) then 0 else vyse

/-- § 34 odst. 4: den, od kterého je složka na bydlení 0 Kč, je první den čtvrtého měsíce
po měsíci, ve kterém uplynula lhůta k nápravě. -/
def nulaBydleniOd (uplynuti : Nat) : Nat := prvniDen (mesicDne uplynuti + 4)

/-- § 34 odst. 4 věta druhá: náprava je včas, když přijde nejpozději poslední den třetího
měsíce po měsíci, ve kterém lhůta uplynula. -/
def napravaVcas (uplynuti naprava : Nat) : Bool := decide (naprava ≤ posledniDen (mesicDne uplynuti + 3))

/-- § 34 odst. 4: výše složky na bydlení v den `d`. Konec nulového období text neurčuje,
proto pozdní náprava nulu neukončí. -/
def bydleniPoLhute (uplynuti : Nat) (naprava : Option Nat) (vyse d : Nat) : Nat :=
  match naprava with
  | some n => if napravaVcas uplynuti n then vyse else if nulaBydleniOd uplynuti ≤ d then 0 else vyse
  | none => if nulaBydleniOd uplynuti ≤ d then 0 else vyse

/-- § 35: složka na živobytí je součástí dávky, když příjem nepřevyšuje 1,43násobek
životního minima domácnosti. -/
def maSlozkuZivobyti (prijem zivotniMinimum : Nat) : Bool := decide (prijem * 100 ≤ zivotniMinimum * 143)

/-- § 36 odst. 2: částka na životní potřeby člena. U dítěte jeho životní minimum, u aktivní
nebo zranitelné osoby existenční minimum, jinak 0 Kč. -/
def castkaPotreby (zm em : Nat) (c : Clen) : Nat :=
  if c.dite then zm else if c.aktivni || c.zranitelna then em else 0

/-- § 36 odst. 3: zda se částka osoby podle odst. 2 písm. b) v měsíci `m` navyšuje. Navyšuje
se v měsících před zpracováním plánu a v měsíci, kdy osoba plán plní. Zda osoba plní plán
už v měsíci, kdy byl zpracován, text nerozhoduje, proto je to parametr `mesicZpracovaniPlni`. -/
def navyseniZaPlan (mesicZpracovaniPlni : Bool) (zpracovani : Option Nat) (plni : Bool) (m : Nat) : Bool :=
  match zpracovani with
  | none => true
  | some z => if m < z then true else if m == z then plni || mesicZpracovaniPlni else plni

/-- § 36 odst. 5: navýšení o polovinu rozdílu životního a existenčního minima jednotlivce,
když osoba v předchozím měsíci odpracovala aspoň 30 hodin veřejné služby. -/
def navyseniVerejnaSluzba (hodin zmJednotlivce em : Nat) : Nat :=
  if 30 ≤ hodin then (zmJednotlivce - em) / 2 else 0

/-- § 36 odst. 1, 3, 4 a 5: částka na životní potřeby osoby podle odst. 2 písm. b) se všemi
navýšeními. `dieta` je částka z vyhlášky ministerstva. -/
def potrebyAktivni (zm em : Nat) (zaPlan : Bool) (dieta hodinSluzby zmJednotlivce : Nat) : Nat :=
  em + (if zaPlan then zm - em else 0) + dieta + navyseniVerejnaSluzba hodinSluzby zmJednotlivce em

/-- § 36 odst. 1: složka na živobytí. Věta „od kterého se odečte 30 % tohoto příjmu“ se dá
vztáhnout k příjmu (odečte se 70 % příjmu) nebo k rozdílu (odečte se 130 % příjmu). Volbu
dělá parametr `odPrijmu`. -/
def slozkaZivobyti (odPrijmu : Bool) (potreby prijem : Nat) : Nat :=
  if odPrijmu then potreby - (prijem - 30 * prijem / 100)
  else (potreby - prijem) - 30 * prijem / 100

/-- § 37 odst. 1: Úřad práce zpracuje podpůrný plán nejpozději do 3 měsíců od právní moci
rozhodnutí o přiznání dávky. -/
def planVcas (pravniMoc zpracovani : Nat) : Bool := decide (zpracovani ≤ Pravo.Spravni.Kroky.konecMesice pravniMoc 3)

/-- § 37 odst. 1 věta třetí: když nejde stanovit žádné opatření, hledí se na plán jako na plněný. -/
def planPlnen (zadnaOpatreni plni : Bool) : Bool := zadnaOpatreni || plni

/-- § 37 odst. 3: člen, který nesdělí údaje nebo nespolupracuje, má částku na životní
potřeby ve výši existenčního minima. Zda to částku jen shora omezí, nebo ji na existenční
minimum nastaví i tomu, kdo měl podle § 36 odst. 2 písm. c) 0 Kč, text nerozhoduje,
proto je to parametr `nastavi`. -/
def potrebyNespolupracujici (nastavi spolupracuje : Bool) (em puvodni : Nat) : Nat :=
  if spolupracuje then puvodni else if nastavi then em else min em puvodni

/-- § 37 odst. 5: plnění plánu se vyhodnotí nejméně jednou za tři měsíce. -/
def vyhodnoceniVcas (posledni dalsi : Nat) : Bool := decide (dalsi ≤ Pravo.Spravni.Kroky.konecMesice posledni 3)

/-- § 38: bonus na dítě, když je v domácnosti nezaopatřené dítě, příjem nepřesahuje
čtyřnásobek životního minima a každý nezranitelný člen je pracovně aktivní. -/
def maBonus (clenove : List Clen) (prijem zivotniMinimum : Nat) : Bool :=
  clenove.any (·.dite) && decide (prijem ≤ 4 * zivotniMinimum) &&
    clenove.all (fun c => c.zranitelna || c.aktivni)

end Kroky

open Kroky

def rodicAktivni : Clen := ⟨false, true, false⟩
def rodicNeaktivni : Clen := ⟨false, false, false⟩
/-- Dítě je ve scénářích vedeno jako zranitelná osoba, definice je mimo tento kus. -/
def diteZranitelne : Clen := ⟨true, false, true⟩

/-- Happy: náklady 12 000 Kč, určená část příjmu 4 500 Kč, složka na bydlení je 7 500 Kč. -/
theorem happy_bydleni_rozdil : slozkaBydleni 12000 4500 = 7500 := by decide +kernel

/-- Failing: určená část příjmu převyšuje náklady, složka na bydlení je 0 Kč. -/
theorem failing_bydleni_vysoky_prijem : slozkaBydleni 6000 7000 = 0 := by decide +kernel

/-- Výklad: tříčlenná domácnost, náklady 12 000 Kč, určená část 30 %, ostatní mají příjem
10 000 Kč, osoba bez nároku 6 000 Kč. Podle tří čtení vyjde 3 200, 5 000 nebo 9 000 Kč. -/
theorem vyklad_bydleni_bez_osoby :
    bydleniBezOsoby .jenNaklady 12000 3 30 10000 6000 = 3200 ∧
    bydleniBezOsoby .uplne 12000 3 30 10000 6000 = 5000 ∧
    bydleniBezOsoby .jenPrijem 12000 3 30 10000 6000 = 9000 := by decide +kernel

/-- Happy: nikdo nic opakovaně neznemožnil, složka na bydlení zůstává 7 500 Kč. -/
theorem happy_bydleni_bez_znemozneni : bydleniPoZnemozneni [0, 1, 0] 7500 = 7500 := by decide +kernel

/-- Failing: jeden dospělý dvakrát znemožní posouzení, matka s dítětem, kteří nic
neprovedli, přijdou o celou složku na bydlení. -/
theorem failing_bydleni_cizi_znemozneni : bydleniPoZnemozneni [0, 2, 0] 7500 = 0 := by decide +kernel

/-- Happy: lhůta k nápravě uplynula 15. 3. 2027, náprava 30. 6. 2027 je poslední možný den. -/
theorem happy_naprava_posledni_den :
    bydleniPoLhute (den 2027 3 15) (some (den 2027 6 30)) 7500 (den 2027 7 15) = 7500 := by decide +kernel

/-- Failing: bez nápravy je složka na bydlení od 1. 7. 2027 nulová. -/
theorem failing_bez_napravy_od_cervence :
    nulaBydleniOd (den 2027 3 15) = den 2027 7 1 ∧
    bydleniPoLhute (den 2027 3 15) none 7500 (den 2027 7 1) = 0 := by decide +kernel

/-- Failing: náprava 1. 7. 2027 je o den pozdě a text neříká, kdy nula skončí. -/
theorem failing_naprava_o_den_pozde :
    bydleniPoLhute (den 2027 3 15) (some (den 2027 7 1)) 7500 (den 2027 12 1) = 0 := by decide +kernel

/-- Happy: příjem 14 000 Kč při životním minimu 10 000 Kč, složka na živobytí náleží. -/
theorem happy_zivobyti_nalezi : maSlozkuZivobyti 14000 10000 = true := by decide +kernel

/-- Failing: příjem 14 400 Kč už převyšuje 1,43násobek životního minima. -/
theorem failing_zivobyti_nenalezi : maSlozkuZivobyti 14400 10000 = false := by decide +kernel

/-- Výklad: částky na potřeby 10 000 Kč a příjem 5 000 Kč dávají podle čtení 6 500 Kč
nebo 3 500 Kč. -/
theorem vyklad_zivobyti_tricet_procent :
    slozkaZivobyti true 10000 5000 = 6500 ∧ slozkaZivobyti false 10000 5000 = 3500 := by decide +kernel

/-- Happy: aktivní dospělý s existenčním minimem 3 000 Kč, životním 5 000 Kč, plní plán
a měl 30 hodin veřejné služby, dostane 3 000 + 2 000 + 1 000 Kč. -/
theorem happy_potreby_aktivni_navyseni :
    potrebyAktivni 5000 3000 true 0 30 5000 = 6000 := by decide +kernel

/-- Failing: 29 hodin veřejné služby na navýšení nestačí. -/
theorem failing_sluzba_29_hodin : navyseniVerejnaSluzba 29 5000 3000 = 0 := by decide +kernel

/-- Failing: osoba, která není aktivní ani zranitelná, má částku na potřeby 0 Kč. -/
theorem failing_potreby_neaktivni : castkaPotreby 5000 3000 rodicNeaktivni = 0 := by decide +kernel

/-- Výklad: plán zpracován v březnu 2027 a plnění v březnu ještě nebylo vyhodnoceno.
Podle jednoho čtení se za březen navyšuje, podle druhého ne. -/
theorem vyklad_mesic_zpracovani_planu :
    navyseniZaPlan true (some (mesic 2027 3)) false (mesic 2027 3) = true ∧
    navyseniZaPlan false (some (mesic 2027 3)) false (mesic 2027 3) = false ∧
    navyseniZaPlan false (some (mesic 2027 3)) false (mesic 2027 2) = true := by decide +kernel

/-- Happy: právní moc 1. 2. 2027, lhůta pro plán padne na sobotní svátek 1. 5., končí
v pondělí 3. 5. 2027. -/
theorem happy_plan_vcas : planVcas (den 2027 2 1) (den 2027 5 3) = true := by decide +kernel

/-- Failing: plán zpracovaný 4. 5. 2027 je po lhůtě. -/
theorem failing_plan_pozde : planVcas (den 2027 2 1) (den 2027 5 4) = false := by decide +kernel

/-- Výklad: osoba bez nároku má podle § 36 odst. 2 písm. c) 0 Kč. Když nespolupracuje na
plánu, dostane podle doslovného čtení § 37 odst. 3 existenční minimum 3 000 Kč, spolupráce
by jí dala 0 Kč. -/
theorem vyklad_nespolupracujici_neaktivni :
    potrebyNespolupracujici true false 3000 (castkaPotreby 5000 3000 rodicNeaktivni) = 3000 ∧
    potrebyNespolupracujici false false 3000 (castkaPotreby 5000 3000 rodicNeaktivni) = 0 ∧
    potrebyNespolupracujici true true 3000 (castkaPotreby 5000 3000 rodicNeaktivni) = 0 := by decide +kernel

/-- Happy: plnění plánu vyhodnoceno 1. 2. a znovu 3. 5. 2027 je včas. -/
theorem happy_vyhodnoceni_vcas : vyhodnoceniVcas (den 2027 2 1) (den 2027 5 3) = true := by decide +kernel

/-- Happy: oba rodiče pracovně aktivní, dítě v domácnosti, bonus náleží. -/
theorem happy_bonus_aktivni_rodice :
    maBonus [rodicAktivni, rodicAktivni, diteZranitelne] 30000 10000 = true := by decide +kernel

/-- Failing: jeden rodič není pracovně aktivní, dítě o bonus přijde, i když druhý rodič pracuje. -/
theorem failing_bonus_neaktivni_rodic :
    maBonus [rodicAktivni, rodicNeaktivni, diteZranitelne] 30000 10000 = false := by decide +kernel

/-- Failing: příjem nad čtyřnásobkem životního minima, bonus nenáleží. -/
theorem failing_bonus_vysoky_prijem :
    maBonus [rodicAktivni, rodicAktivni, diteZranitelne] 40001 10000 = false := by decide +kernel

end Pravo.DavkaPomoci.Kus10
