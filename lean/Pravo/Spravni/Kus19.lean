import Pravo.Spravni.Kroky

-- Exekuce podle správního řádu (§ 113 až § 120): odložení, přerušení a zastavení exekuce,
-- exekuční náklady, námitky, společná ustanovení a náhradní výkon. Dny jsou pořadová čísla
-- z Kalendar.lean.

namespace Pravo.Spravni.Kus19
open Pravo.Spravni

/-- Důvody zastavení exekuce podle písmen § 115. -/
inductive Duvod where
  | a | b | c | d | e | f | g
deriving DecidableEq, Repr

/-- Kdo nahradí exekuční náklady. -/
inductive Platce where
  | povinny
  | zadatelOZastaveni
  | nikdo
deriving DecidableEq, Repr

/-- Kdo by chtěl podat námitky. -/
inductive Osoba where
  | povinny
  | jinaSPovinnosti
  | opravneny
deriving DecidableEq, Repr

/-- Proti čemu námitky směřují. -/
inductive Predmet where
  | odlozeni
  | prikazVyklizeni
  | zastaveni
  | jiny
deriving DecidableEq, Repr

/-- Jak povinný při exekuci naložil s přemístěnými věcmi. -/
inductive Prohlaseni where
  | zadne
  | ustni
  | pisemne
deriving DecidableEq, Repr

/-- Komu přemístěné věci patří. -/
inductive Vlastnik where
  | povinny
  | stat
  | samosprava
deriving DecidableEq, Repr

namespace Kroky

/-- § 113 odst. 1: exekuci lze odložit nebo přerušit ze závažných důvodů, zejména při žádosti
o posečkání s důvěryhodným příslibem splnění bez zmaření účelu, nebo bez žádosti, když se šetří
důvody zastavení. Stanoví-li to zákon, orgán tak učiní vždy. -/
def odlozit (zadostPosekani splniVeLhute nehroziZmareni setreniZastaveni jinyZavaznyDuvod
    zakon : Bool) : Bool :=
  (zadostPosekani && splniVeLhute && nehroziZmareni) || setreniZastaveni || jinyZavaznyDuvod || zakon

/-- § 113 odst. 2: po pominutí důvodů odložení orgán v exekuci pokračuje, pokud ji nezastavil. -/
def pokracovat (duvodyPominuly zastaveno : Bool) : Bool := duvodyPominuly && !zastaveno

/-- § 115: exekuce se zastaví, je-li dán některý z důvodů písm. a) až g). -/
def zastavit (d : Option Duvod) : Bool := d.isSome

/-- § 116 odst. 1 a 2 čtené samostatně: při zastavení podle písm. e) nebo f) náklady nehradí
povinný, při zastavení podle písm. c) je hradí ten, kdo o zastavení požádal. -/
def platceBezOdst4 : Option Duvod → Platce
  | some .e | some .f => .nikdo
  | some .c => .zadatelOZastaveni
  | _ => .povinny

/-- § 116 odst. 4 čtený doslova: byl-li vydán exekuční příkaz, povinný hradí náklady vždy. -/
def platceSOdst4 (d : Option Duvod) (prikaz : Bool) : Platce :=
  if prikaz then .povinny else platceBezOdst4 d

/-- § 116 odst. 3: paušál 2 000 Kč a hotové výdaje. -/
def vyseNakladu (hotoveVydaje : Nat) : Nat := 2000 + hotoveVydaje

/-- § 116 odst. 5: rozvrh nákladů společných úkonů poměrně podle rozsahu vymáhaných povinností. -/
def rozvrh (naklady podil celkem : Nat) : Nat := naklady * podil / celkem

/-- § 117 odst. 1: námitky může podat jen povinný nebo jiná osoba, které z úkonu plyne povinnost. -/
def muzeNamitat : Osoba → Bool
  | .povinny | .jinaSPovinnosti => true
  | .opravneny => false

/-- § 117 odst. 1 a 2: námitky jen proti neodvolatelnému úkonu a jen dokud nebyl vykonán. -/
def namitkyPripustne (neodvolatelny : Bool) (vykonano : Option Nat) (podani : Nat) : Bool :=
  neodvolatelny && match vykonano with
    | some v => podani < v
    | none => true

/-- § 117 odst. 3: kdy mají námitky odkladný účinek. -/
def odkladnyUcinek (p : Predmet) (d : Option Duvod) (rozhodnutiOrganu : Bool) : Bool :=
  match p with
  | .odlozeni | .prikazVyklizeni | .zastaveni => true
  | .jiny =>
    rozhodnutiOrganu || match d with
      | some .a | some .b | some .e | some .f | some .g => true
      | _ => false

/-- § 118 odst. 2: účastníkem je povinný. -/
def ucastnik : Osoba → Bool
  | .povinny => true
  | _ => false

/-- § 118 odst. 3: zmeškání úkonu v exekuci nelze prominout, ať je důvod jakýkoli. -/
def lzeProminout (_omluvitelnyDuvod : Bool) : Bool := false

/-- § 119 odst. 1: náhradní výkon jinou osobou jen u zastupitelné práce a s jejím souhlasem. -/
def poveritJinou (zastupitelne souhlas : Bool) : Bool := zastupitelne && souhlas

/-- § 119 odst. 3 věta první: věci se uskladní, pokud povinný písemně neprohlásil, že je opustil. -/
def uskladnit (p : Prohlaseni) : Bool := p != .pisemne

/-- § 119 odst. 3 věta čtvrtá: věci připadnou státu, prohlásí-li povinný, že je opustil, bez
požadavku písemné formy. -/
def opusteno (p : Prohlaseni) : Bool := p != .zadne

/-- § 119 odst. 3: šestiměsíční doba uskladnění běží od uskladnění, ne od informování povinného. -/
def konecUskladneni (uskladneno : Nat) : Nat := Pravo.Spravni.Kroky.konecMesice uskladneno 6

/-- § 119 odst. 3: kolik dní na vyzvednutí povinnému zbude od chvíle, kdy je informován. -/
def zbyvaDnu (uskladneno informovan : Nat) : Nat := konecUskladneni uskladneno - informovan

/-- § 119 odst. 3: komu věci patří. Opuštěné věci státu, nevyzvednuté státu, nebo samosprávě,
vede-li exekuci její orgán. -/
def vlastnik (p : Prohlaseni) (samospravaVedeExekuci : Bool) (uskladneno : Nat)
    (vyzvednuto : Option Nat) : Vlastnik :=
  if opusteno p then .stat else
  match vyzvednuto with
  | some v => if v ≤ konecUskladneni uskladneno then .povinny
      else if samospravaVedeExekuci then .samosprava else .stat
  | none => if samospravaVedeExekuci then .samosprava else .stat

/-- § 119 odst. 4: lhůta k zaplacení zálohy nesmí být kratší než 8 dnů od právní moci usnesení. -/
def lhutaZalohyPripustna (dny : Nat) : Bool := 8 ≤ dny

/-- § 119 odst. 4: záloha je zaplacena včas, nejpozději posledním dnem určené lhůty. -/
def zalohaVcas (pravniMoc dny zaplaceno : Nat) : Bool :=
  zaplaceno ≤ Pravo.Spravni.Kroky.konecDny pravniMoc dny

end Kroky

open Kroky

/-- Happy: povinný požádal o posečkání, slibně se chová a účel exekuce nehrozí zmařit. -/
theorem happy_odlozeni_posekani : odlozit true true true false false false = true := by decide +kernel

/-- Failing: posečkání hrozí zmařit účel exekuce a jiný důvod není. -/
theorem failing_odlozeni_zmareni : odlozit true true false false false false = false := by
  decide +kernel

/-- Happy: po pominutí důvodů odložení orgán v exekuci pokračuje. -/
theorem happy_pokracovani : pokracovat true false = true := by decide +kernel

/-- Happy: povinnost po nařízení zanikla, exekuce se zastaví. -/
theorem happy_zastaveni_zanik : zastavit (some .a) = true := by decide +kernel

/-- Failing: bez důvodu podle § 115 se exekuce nezastaví. -/
theorem failing_zastaveni_bez_duvodu : zastavit none = false := by decide +kernel

/-- Happy: paušál a hotové výdaje 1 500 Kč dávají 3 500 Kč. -/
theorem happy_vyse_nakladu : vyseNakladu 1500 = 3500 := by decide +kernel

/-- Happy: náklady 3 000 Kč, povinný nese třetinu vymáhaných povinností, zaplatí 1 000 Kč. -/
theorem happy_rozvrh : rozvrh 3000 1 3 = 1000 := by decide +kernel

/-- Výklad: exekuce nařízená k vymožení neexistující povinnosti, exekuční příkaz vydán. Podle
odst. 1 povinný nehradí nic, podle doslovného odst. 4 hradí vždy. -/
theorem vyklad_naklady_neexistujici_povinnost :
    platceBezOdst4 (some .e) = .nikdo ∧ platceSOdst4 (some .e) true = .povinny := by decide +kernel

/-- Výklad: exekuci nařízenou na žádost zastavil žadatel, exekuční příkaz vydán. Podle odst. 2
platí žadatel, podle odst. 4 povinný. -/
theorem vyklad_naklady_zastaveni_na_zadost :
    platceBezOdst4 (some .c) = .zadatelOZastaveni ∧ platceSOdst4 (some .c) true = .povinny := by
  decide +kernel

/-- Happy: námitky podané den před výkonem příkazu jsou přípustné. -/
theorem happy_namitky_pred_vykonem :
    namitkyPripustne true (some (den 2027 2 10)) (den 2027 2 9) = true := by decide +kernel

/-- Failing: příkaz byl doručen 1. 2. 2027 a týž den vykonán, námitky z 2. 2. už podat nelze. -/
theorem failing_namitky_vykonano_v_den_doruceni :
    namitkyPripustne true (some (den 2027 2 1)) (den 2027 2 2) = false := by decide +kernel

/-- Happy: námitky proti příkazu k vyklizení mají odkladný účinek. -/
theorem happy_odkladny_vyklizeni : odkladnyUcinek .prikazVyklizeni none false = true := by
  decide +kernel

/-- Failing: běžné námitky bez důvodu z § 115 a bez rozhodnutí orgánu odkladný účinek nemají. -/
theorem failing_odkladny_bezny : odkladnyUcinek .jiny (some .d) false = false := by decide +kernel

/-- Výklad: odkladný účinek námitek proti zastavení existuje, ale oprávněný, kterému zastavení
škodí, námitky podat nesmí. -/
theorem vyklad_opravneny_bez_namitek :
    odkladnyUcinek .zastaveni none false = true ∧ muzeNamitat .opravneny = false := by
  decide +kernel

/-- Failing: zmeškání úkonu nelze prominout ani z omluvitelného důvodu. -/
theorem failing_prominuti : lzeProminout true = false := by decide +kernel

/-- Happy: zastupitelnou práci provede jiná osoba, která souhlasí. -/
theorem happy_nahradni_vykon : poveritJinou true true = true := by decide +kernel

/-- Happy: věci uskladněné 4. 1. 2027, povinný informován týž den a vyzvedne si je 1. 6. 2027. -/
theorem happy_vyzvednuti_vcas :
    vlastnik .zadne false (den 2027 1 4) (some (den 2027 6 1)) = .povinny := by decide +kernel

/-- Failing: věci uskladněné 4. 1. 2027 si povinný vyzvedne až 1. 9. 2027, připadly státu. -/
theorem failing_vyzvednuti_pozde :
    vlastnik .zadne false (den 2027 1 4) (some (den 2027 9 1)) = .stat := by decide +kernel

/-- Sviňárna: věci uskladněné 4. 1. 2027, úřad povinného informuje až 28. 6. 2027. Lhůta končí
ve středu 7. 7. 2027 a na vyzvednutí zbude devět dnů. Zmeškání nelze prominout. -/
theorem failing_pozde_informovan :
    zbyvaDnu (den 2027 1 4) (den 2027 6 28) = 9 ∧ lzeProminout true = false := by decide +kernel

/-- Sviňárna: informace přijde až 1. 8. 2027, kdy už věci státu připadly. Na vyzvednutí nezbývá nic. -/
theorem failing_informovan_po_lhute :
    zbyvaDnu (den 2027 1 4) (den 2027 8 1) = 0 ∧
    vlastnik .zadne false (den 2027 1 4) none = .stat := by decide +kernel

/-- Výklad: povinný ústně prohlásí, že věci opustil. Podle věty první je úřad musí uskladnit,
podle věty čtvrté už připadly státu. -/
theorem vyklad_ustni_opusteni : uskladnit .ustni = true ∧ opusteno .ustni = true := by
  decide +kernel

/-- Výklad: exekuci vede obec. Nevyzvednuté věci připadnou obci, opuštěné věci státu. -/
theorem vyklad_obec_nebo_stat :
    vlastnik .zadne true (den 2027 1 4) none = .samosprava ∧
    vlastnik .pisemne true (den 2027 1 4) none = .stat := by decide +kernel

/-- Happy: usnesení o záloze nabylo právní moci 1. 3. 2027, lhůta 8 dnů, zaplaceno 9. 3. -/
theorem happy_zaloha_vcas : zalohaVcas (den 2027 3 1) 8 (den 2027 3 9) = true := by decide +kernel

/-- Failing: lhůtu k zaplacení zálohy nelze určit kratší než 8 dnů. -/
theorem failing_zaloha_kratka_lhuta : lhutaZalohyPripustna 5 = false := by decide +kernel

end Pravo.Spravni.Kus19
