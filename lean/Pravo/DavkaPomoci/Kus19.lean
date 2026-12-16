import Pravo.Spravni.Kroky

-- Zákon 151/2025 Sb. o dávce státní sociální pomoci, § 89 až 92: přestupky právnických a
-- podnikajících fyzických osob, příslušnost Úřadu práce, přechodná ustanovení a účinnost.
-- Každá definice v jmenném prostoru Kroky odpovídá jednomu step.. v popisu kusu.

namespace Pravo.DavkaPomoci.Kus19
open Pravo.Spravni

/-- Kdo nesplnil povinnost podle § 89. -/
inductive Osoba where
  | pravnicka
  | podnikajiciFyzicka
  | nepodnikajiciFyzicka
deriving DecidableEq, Repr

/-- Jak bylo potvrzení doručeno. -/
inductive Kanal where
  /-- Do datové schránky určené orgánem nebo přes informační systém dávky. -/
  | datovaSchrankaNeboSystem
  /-- Datovou zprávou podle specifikace komunikace, formátu a struktury. -/
  | strukturovanaZprava
  /-- Jinak, třeba poštou na papíře. -/
  | jinak
deriving DecidableEq, Repr

/-- Orgán, který vede řízení o přestupku a vybírá pokuty. -/
inductive Organ where
  | uradPrace
  | jiny
deriving DecidableEq, Repr

/-- Druh změny, ke které došlo mezi podáním žádosti a 30. 6. 2026. -/
inductive Zmena where
  | slozeniDomacnosti
  | prijem
  | nakladyNaBydleni
  | jina
deriving DecidableEq, Repr

/-- Jak číst „členové pobírali“ v § 91 odst. 5 a 8. Text neříká, zda stačí jeden člen, nebo
musí jít o všechny, proto je to parametr. -/
inductive Vyklad where
  | kteryKoli
  | vsichni
deriving DecidableEq, Repr

/-- Měsíc jako pořadové číslo, leden roku 0 je 0. -/
def mesic (r m : Nat) : Nat := r * 12 + m - 1

namespace Kroky

/-- § 89 odst. 1 a 2: pachatelem může být jen právnická nebo podnikající fyzická osoba. -/
def pachatel (o : Osoba) : Bool := o != .nepodnikajiciFyzicka

/-- § 89 odst. 1: přestupek je nedoručení potvrzení ve lhůtě nebo doručení jinou cestou než
podle písmene a) nebo b). -/
def prestupekPotvrzeni (o : Osoba) (konecLhuty : Nat) (doruceno : Option Nat) (k : Kanal) : Bool :=
  pachatel o &&
    match doruceno with
    | none => true
    | some d => decide (konecLhuty < d) || k == .jinak

/-- § 89 odst. 2: zvláštní příjemce, který nepoužil dávku ve prospěch členů domácnosti. -/
def prestupekZvlastniPrijemce (o : Osoba) (pouzilVeProspech : Bool) : Bool :=
  pachatel o && !pouzilVeProspech

/-- § 89 odst. 3: pokuta nejvýše 100 000 Kč. -/
def pokutaPripustna (castka : Nat) : Bool := decide (castka ≤ 100000)

/-- § 90 odst. 1 a 2: řízení vede a pokuty vybírá Úřad práce. -/
def prislusny (o : Organ) : Bool := o == .uradPrace

/-- § 91 odst. 1: příjemci starých dávek a osoby s nimi posuzované mají nárok nejdříve od
1. 7. 2026, ostatní od vzniku nároku podle zákona. -/
def narokNejdriveOd (prijemceStareDavky : Bool) (vznik : Nat) : Nat :=
  if prijemceStareDavky then max vznik (den 2026 7 1) else vznik

/-- § 91 odst. 2 věta první: žádost příjemce staré dávky podaná do 31. 12. 2025 je žádostí
na červenec 2026. -/
def zadostNaCervenec (prijemceStareDavky : Bool) (podani : Nat) : Bool :=
  prijemceStareDavky && decide (podani ≤ den 2025 12 31)

/-- § 91 odst. 2 věta druhá: rozhodným obdobím pro červenec 2026 jsou tři kalendářní měsíce
před měsícem podání žádosti, výsledek je první a poslední měsíc. -/
def rozhodneObdobi (podani : Nat) : Nat × Nat :=
  let x := zCisla podani
  let i := mesic x.r x.m
  (i - 3, i - 1)

/-- § 91 odst. 2 věta druhá a třetí: ke dni podání žádosti se posuzuje všechno kromě změn
ve složení domácnosti mezi podáním a 30. 6. 2026. Jen ty se hlásí a zohledňují. -/
def zohlednitZmenu (z : Zmena) (podani kdy : Nat) : Bool :=
  z == .slozeniDomacnosti && decide (podani ≤ kdy) && decide (kdy ≤ den 2026 6 30)

/-- § 91 odst. 3: další rozhodné období je červenec až září 2026. -/
def dalsiRozhodneObdobi : Nat × Nat := (mesic 2026 7, mesic 2026 9)

/-- § 91 odst. 4: první měsíc rozhodného období pro první zvýšení částek je říjen 2025. -/
def prvniMesicValorizace : Nat := mesic 2025 10

/-- § 91 odst. 8: členové domácnosti k 1. 10. 2025 pobírali některou ze starých dávek, podle výkladu. -/
def pobirali (v : Vyklad) (clenove : List Bool) : Bool :=
  match v with
  | .kteryKoli => clenove.any id
  | .vsichni => clenove.all id

/-- § 91 odst. 5: členové domácnosti k 1. 10. 2025 žádnou ze starých dávek nepobírali, podle výkladu. -/
def nepobirali (v : Vyklad) (clenove : List Bool) : Bool :=
  match v with
  | .kteryKoli => clenove.any (fun b => !b)
  | .vsichni => clenove.all (fun b => !b)

/-- § 91 odst. 5 a 8: lhůty pro rozhodnutí o žádosti podané od 1. 10. do 31. 12. 2025. Odstavec 5
dává 90 dní pro domácnosti, které staré dávky nepobíraly, odstavec 8 dává 31. 7. 2026 těm, které
je pobíraly, pokud řízení k tomu dni není přerušeno. Výsledek je seznam všech lhůt, které text dává. -/
def lhutyRozhodnuti (v : Vyklad) (clenove : List Bool) (podani : Nat) (preruseno : Bool) : List Nat :=
  if den 2025 10 1 ≤ podani && podani ≤ den 2025 12 31 then
    (if nepobirali v clenove then [Pravo.Spravni.Kroky.konecDny podani 90] else []) ++
    (if pobirali v clenove && !preruseno then [den 2026 7 31] else [])
  else []

/-- § 91 odst. 6: podpůrný plán u dávky se složkou na živobytí přiznané do 31. 12. 2026 do šesti
měsíců od právní moci. U jiné dávky přechodná lhůta neplatí. -/
def lhutaPodpurnyPlan (slozkaNaZivobyti : Bool) (prizanoDne pravniMoc : Nat) : Option Nat :=
  if slozkaNaZivobyti && decide (prizanoDne ≤ den 2026 12 31) then
    some (Pravo.Spravni.Kroky.konecMesice pravniMoc 6)
  else none

/-- § 91 odst. 7: pro normativní nájemné a vlastnický paušál se za příjemce dávky považuje i
příjemce příspěvku na bydlení, pokud byl poskytován aspoň po část období. -/
def prijemceProNormativ (prijemceDavky prispevekVObdobi : Bool) : Bool :=
  prijemceDavky || prispevekVObdobi

/-- § 92: zákon je účinný od 1. 10. 2025. -/
def ucinny (d : Nat) : Bool := decide (den 2025 10 1 ≤ d)

end Kroky

open Kroky

/-- Happy: zaměstnavatel doručí potvrzení datovou zprávou včas, přestupek to není. -/
theorem happy_potvrzeni_vcas :
    prestupekPotvrzeni .pravnicka (den 2026 3 10) (some (den 2026 3 9)) .strukturovanaZprava = false := by
  decide +kernel

/-- Failing: potvrzení dorazí den po lhůtě, právnická osoba se dopustila přestupku. -/
theorem failing_potvrzeni_pozde :
    prestupekPotvrzeni .pravnicka (den 2026 3 10) (some (den 2026 3 11)) .datovaSchrankaNeboSystem = true := by
  decide +kernel

/-- Failing: potvrzení poslané včas, ale poštou na papíře, je přestupek. -/
theorem failing_potvrzeni_papirem :
    prestupekPotvrzeni .podnikajiciFyzicka (den 2026 3 10) (some (den 2026 3 2)) .jinak = true := by
  decide +kernel

/-- Happy: nepodnikající fyzická osoba se přestupku podle § 89 dopustit nemůže. -/
theorem happy_nepodnikajici_neni_pachatel :
    prestupekZvlastniPrijemce .nepodnikajiciFyzicka false = false := by decide +kernel

/-- Failing: pokuta 120 000 Kč přesahuje strop. -/
theorem failing_pokuta_nad_strop : pokutaPripustna 120000 = false := by decide +kernel

/-- Happy: řízení o přestupku vede Úřad práce. -/
theorem happy_prislusny_urad_prace : prislusny .uradPrace = true := by decide +kernel

/-- Happy: příjemce přídavku na dítě podá žádost 15. 10. 2025, je to žádost na červenec 2026
a nárok vzniká nejdříve 1. 7. 2026. -/
theorem happy_zadost_na_cervenec :
    zadostNaCervenec true (den 2025 10 15) = true ∧
    narokNejdriveOd true (den 2025 10 15) = den 2026 7 1 := by decide +kernel

/-- Failing: žádost příjemce podaná 5. 1. 2026 už za žádost na červenec považována není. -/
theorem failing_zadost_po_terminu : zadostNaCervenec true (den 2026 1 5) = false := by decide +kernel

/-- Happy: při žádosti v říjnu 2025 je rozhodným obdobím červenec až září 2025, další je
červenec až září 2026. -/
theorem happy_rozhodne_obdobi :
    rozhodneObdobi (den 2025 10 15) = (mesic 2025 7, mesic 2025 9) ∧
    dalsiRozhodneObdobi = (mesic 2026 7, mesic 2026 9) := by decide +kernel

/-- Happy: narození dítěte v březnu 2026 se pro červenec 2026 zohlední. -/
theorem happy_narozeni_ditete :
    zohlednitZmenu .slozeniDomacnosti (den 2025 10 15) (den 2026 3 1) = true := by decide +kernel

/-- Failing: člověk podal žádost v říjnu 2025 a v březnu 2026 přišel o práci. Dávka za červenec
2026 se počítá z příjmů za červenec až září 2025 a ztráta příjmu se nezohlední, i když od konce
rozhodného období uplynulo deset měsíců. -/
theorem failing_ztrata_prace_nezohlednena :
    zohlednitZmenu .prijem (den 2025 10 15) (den 2026 3 1) = false ∧
    (rozhodneObdobi (den 2025 10 15)).2 + 10 = mesic 2026 7 := by decide +kernel

/-- Happy: domácnost bez starých dávek podá žádost 1. 12. 2025, rozhodnutí do 90 dní, tedy
v pondělí 2. 3. 2026 (devadesátý den je neděle). -/
theorem happy_lhuta_90_dni :
    lhutyRozhodnuti .kteryKoli [false, false] (den 2025 12 1) false = [den 2026 3 2] := by decide +kernel

/-- Výklad: dvoučlenná domácnost, kde k 1. 10. 2025 jen matka pobírala přídavek na dítě. Při
čtení „stačí jeden člen“ platí zároveň 90 dní i 31. 7. 2026, při čtení „všichni členové“ neplatí
žádná z obou lhůt. -/
theorem vyklad_smisena_domacnost :
    lhutyRozhodnuti .kteryKoli [true, false] (den 2025 12 1) false = [den 2026 3 2, den 2026 7 31] ∧
    lhutyRozhodnuti .vsichni [true, false] (den 2025 12 1) false = [] := by decide +kernel

/-- Failing: domácnost pobírala přídavek k 1. 10. 2025, ten skončil v říjnu. Žádost z 1. 12. 2025
už není žádostí na červenec a nárok může vzniknout hned, úřad ale smí rozhodnout až do 31. 7. 2026,
tedy o 151 dní později než u sousední domácnosti, která staré dávky nepobírala nikdy. -/
theorem failing_ukoncena_davka_ceka_do_cervence :
    zadostNaCervenec false (den 2025 12 1) = false ∧
    narokNejdriveOd false (den 2025 12 1) = den 2025 12 1 ∧
    lhutyRozhodnuti .vsichni [true] (den 2025 12 1) false = [den 2026 7 31] ∧
    lhutyRozhodnuti .vsichni [false] (den 2025 12 1) false = [den 2026 3 2] ∧
    den 2026 7 31 - den 2026 3 2 = 151 := by decide +kernel

/-- Výklad: je-li řízení k 31. 7. 2026 přerušeno, lhůta podle odstavce 8 odpadá a text žádnou
náhradní lhůtu nedává. -/
theorem vyklad_preruseni_bez_lhuty :
    lhutyRozhodnuti .vsichni [true] (den 2025 11 3) true = [] := by decide +kernel

/-- Happy: dávka se složkou na živobytí přiznaná v právní moci 15. 3. 2026, plán do 15. 9. 2026. -/
theorem happy_podpurny_plan :
    lhutaPodpurnyPlan true (den 2026 3 1) (den 2026 3 15) = some (den 2026 9 15) := by decide +kernel

/-- Failing: dávka přiznaná v lednu 2027 už přechodnou lhůtu nemá. -/
theorem failing_podpurny_plan_2027 :
    lhutaPodpurnyPlan true (den 2027 1 10) (den 2027 1 25) = none := by decide +kernel

/-- Happy: příjemce příspěvku na bydlení se pro normativní nájemné počítá jako příjemce dávky. -/
theorem happy_normativ_prispevek : prijemceProNormativ false true = true := by decide +kernel

/-- Failing: 30. 9. 2025 zákon ještě účinný nebyl. -/
theorem failing_pred_ucinnosti : ucinny (den 2025 9 30) = false ∧ ucinny (den 2025 10 1) = true := by
  decide +kernel

end Pravo.DavkaPomoci.Kus19
