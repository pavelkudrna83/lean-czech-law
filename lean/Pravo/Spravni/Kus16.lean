import Pravo.Spravni.Kroky

-- Přezkumné řízení podle § 94 až 98 správního řádu (500/2004 Sb.). Každá definice v Kroky
-- odpovídá jednomu step.. v popisu FlowBiz. Dny jsou pořadová čísla z Kalendar.lean.

namespace Pravo.Spravni.Kus16
open Pravo.Spravni

/-- Čím je přezkoumávané rozhodnutí z pohledu § 94 odst. 2. -/
inductive Predmet where
  | souhlasKUkonu
  | vkladKatastr
  | osobniStav
  | jine
deriving DecidableEq, Repr

/-- Dvě čtení § 94 odst. 2 věty první: zda podmínka dobré víry žadatele patří jen k osobnímu
stavu, nebo ke všem vyjmenovaným případům. -/
inductive VykladDobreViry where
  | jenOsobniStav
  | vsechnyPripady
deriving DecidableEq, Repr

/-- Druh usnesení pro § 94 odst. 3. -/
inductive Usneseni where
  | odlozeni
  | zastaveni
  | jine
deriving DecidableEq, Repr

/-- Dvě čtení § 94 odst. 1 věty třetí: odkdy běží třicet dnů na sdělení, že důvody nejsou. -/
inductive VykladSdeleni where
  | odPodnetu
  | odZaveru
deriving DecidableEq, Repr

/-- Kdo provede přezkumné řízení. -/
inductive Organ where
  | vydal
  | nadrizeny
deriving DecidableEq, Repr

/-- Dvě čtení § 96 odst. 1 ve spojení s § 95 odst. 2: kdy se nadřízený „dozvěděl“ o důvodu,
když podnět došel orgánu, který rozhodnutí vydal, a ten věc teprve později předal. -/
inductive VykladDozvedeni where
  | podanimPodnetu
  | predanimVeci
deriving DecidableEq, Repr

/-- Jak přezkumné řízení skončí. -/
inductive Vysledek where
  | zastavenoLhuta
  | zastavenoBezPoruseni
  | zastavenoNepomer
  | zrusenoNeboZmeneno
deriving DecidableEq, Repr

namespace Kroky
open Pravo.Spravni.Kroky

/-- § 94 odst. 2: přezkumné řízení není přípustné u souhlasu k úkonu, vkladu do katastru
a u osobního stavu, nabyl-li žadatel práv v dobré víře, ani u rozhodnutí podle § 97 a u
rozhodnutí podle § 90 odst. 1 písm. b), po kterém už bylo vydáno nové rozhodnutí. -/
def pripustne (v : VykladDobreViry) (p : Predmet) (dobraVira podle97 vraceno90SNovym : Bool) : Bool :=
  if podle97 || vraceno90SNovym then false
  else match p with
    | .jine => true
    | .osobniStav => !dobraVira
    | .souhlasKUkonu | .vkladKatastr =>
      match v with
      | .jenOsobniStav => false
      | .vsechnyPripady => !dobraVira

/-- § 94 odst. 3: samostatně lze přezkoumat jen usnesení o odložení věci a o zastavení řízení,
ostatní jen spolu s rozhodnutím, a to jen má-li to význam pro jeho soulad nebo pro náhradu škody. -/
def prezkoumatUsneseni (u : Usneseni) (spolusRozhodnutim vyznam : Bool) : Bool :=
  match u with
  | .odlozeni | .zastaveni => true
  | .jine => spolusRozhodnutim && vyznam

/-- § 94 odst. 1: neshledá-li správní orgán důvody k přezkumu, sdělí to podateli do 30 dnů. -/
def vcasSdeleni (v : VykladSdeleni) (podnet zaver sdeleni : Nat) : Bool :=
  let pocatek := match v with
    | .odPodnetu => podnet
    | .odZaveru => zaver
  sdeleni ≤ konecDny pocatek 30

/-- § 95 odst. 1 a 2: přezkum provádí nadřízený orgán. Orgán, který rozhodnutí vydal, ho může
provést sám jen na podnět účastníka, kterému plně vyhoví, a jen když tím nikomu jinému
nevznikne újma nebo s tím všichni dotčení souhlasí. -/
def kdoProvede (podnetUcastnika plneVyhovi bezUjmy souhlasVsech : Bool) : Organ :=
  if podnetUcastnika && plneVyhovi && (bezUjmy || souhlasVsech) then .vydal else .nadrizeny

/-- § 96 odst. 1: usnesení o zahájení nejdéle do 2 měsíců od dozvědění se o důvodu,
nejpozději do 1 roku od právní moci rozhodnutí. -/
def vcasZahajeni (dozvedel pravniMoc zahajeni : Nat) : Bool :=
  zahajeni ≤ min (konecMesice dozvedel 2) (konecMesice pravniMoc 12)

/-- § 96 odst. 1 a § 95 odst. 2: včasnost zahájení nadřízeným u podnětu, který šel přes orgán,
jenž rozhodnutí vydal. Předání věci nemá v textu žádnou lhůtu. -/
def vcasZahajeniPoPredani (v : VykladDozvedeni) (podnet predani pravniMoc zahajeni : Nat) : Bool :=
  let dozvedel := match v with
    | .podanimPodnetu => podnet
    | .predanimVeci => predani
  vcasZahajeni dozvedel pravniMoc zahajeni

/-- § 96 odst. 3: přezkum předběžného opatření nelze konat, když je rozhodnutí ve věci
vykonatelné nebo účinné anebo zrušené, ledaže jde o náhradu škody. -/
def prezkumPredbeznehoOpatreni (vecUcinna vecZrusena nahradaSkody : Bool) : Bool :=
  !(vecUcinna || vecZrusena) || nahradaSkody

/-- § 97 odst. 2: rozhodnutí v prvním stupni přezkumu lze vydat nejpozději 15 měsíců od
právní moci přezkoumávaného rozhodnutí. -/
def lzeRozhodnout (pravniMoc rozhodnuti : Nat) : Bool :=
  rozhodnuti ≤ konecMesice pravniMoc 15

/-- § 94 odst. 4, § 97 odst. 1 až 3: po uplynutí 15 měsíců se řízení zastaví, bez porušení
předpisu se zastaví, při zjevném nepoměru újmy osoby v dobré víře se zastaví, jinak se
rozhodnutí zruší nebo změní. -/
def vysledek (pravniMoc rozhodnuti : Nat) (poruseno zjevnyNepomer : Bool) : Vysledek :=
  if !lzeRozhodnout pravniMoc rozhodnuti then .zastavenoLhuta
  else if !poruseno then .zastavenoBezPoruseni
  else if zjevnyNepomer then .zastavenoNepomer
  else .zrusenoNeboZmeneno

/-- § 98: zkrácené přezkumné řízení jde, je-li porušení zjevné ze spisu, jsou splněny ostatní
podmínky a není třeba vysvětlení účastníků. -/
def zkracene (zjevneZeSpisu ostatniPodminky bezVysvetleni : Bool) : Bool :=
  zjevneZeSpisu && ostatniPodminky && bezVysvetleni

end Kroky

open Kroky

/-- Happy: rozhodnutí v právní moci 5. 1. 2026, úřad se o vadě dozví 2. 2. a zahájí 20. 3. 2026. -/
theorem happy_zahajeni_vcas :
    vcasZahajeni (den 2026 2 2) (den 2026 1 5) (den 2026 3 20) = true := by decide +kernel

/-- Failing: dva měsíce od dozvědění uplynuly 2. 4. 2026, zahájení 15. 4. je pozdě. -/
theorem failing_zahajeni_po_dvou_mesicich :
    vcasZahajeni (den 2026 2 2) (den 2026 1 5) (den 2026 4 15) = false := by decide +kernel

/-- Failing: úřad se dozví 20. 12. 2026, ale rok od právní moci uplynul 5. 1. 2027,
zahájení 12. 1. 2027 je pozdě, i když dva měsíce ještě neuplynuly. -/
theorem failing_zahajeni_po_roce :
    vcasZahajeni (den 2026 12 20) (den 2026 1 5) (den 2027 1 12) = false := by decide +kernel

/-- Happy: orgán, který rozhodnutí vydal, předá podnět z 2. 2. 2026 hned 9. 2., nadřízený
zahájí 20. 3. a je včas při obou čteních. -/
theorem happy_predani_hned :
    vcasZahajeniPoPredani .podanimPodnetu (den 2026 2 2) (den 2026 2 9) (den 2026 1 5) (den 2026 3 20) = true ∧
    vcasZahajeniPoPredani .predanimVeci (den 2026 2 2) (den 2026 2 9) (den 2026 1 5) (den 2026 3 20) = true := by
  decide +kernel

/-- Failing: podnět došel 2. 2. 2026, orgán ho předá až 4. 1. 2027 a nadřízený zahájí 20. 1. 2027,
tedy do dvou měsíců od předání. Rok od právní moci ale uplynul 5. 1. 2027 a přezkum už nejde. -/
theorem failing_predani_bez_lhuty :
    vcasZahajeniPoPredani .predanimVeci (den 2026 2 2) (den 2027 1 4) (den 2026 1 5) (den 2027 1 20) = false := by
  decide +kernel

/-- Výklad: podnět 2. 2. 2026, předání 1. 4., zahájení 15. 5. 2026. Počítá-li se od podnětu,
je pozdě, počítá-li se od předání, je včas. -/
theorem vyklad_dozvedeni_podnet_nebo_predani :
    vcasZahajeniPoPredani .podanimPodnetu (den 2026 2 2) (den 2026 4 1) (den 2026 1 5) (den 2026 5 15) = false ∧
    vcasZahajeniPoPredani .predanimVeci (den 2026 2 2) (den 2026 4 1) (den 2026 1 5) (den 2026 5 15) = true := by
  decide +kernel

/-- Happy: sdělení 20. 3. 2026 na podnět z 2. 3. je včas při obou čteních. -/
theorem happy_sdeleni_vcas :
    vcasSdeleni .odPodnetu (den 2026 3 2) (den 2026 3 10) (den 2026 3 20) = true ∧
    vcasSdeleni .odZaveru (den 2026 3 2) (den 2026 3 10) (den 2026 3 20) = true := by decide +kernel

/-- Výklad: podnět 2. 3. 2026, úřad uzavře posouzení 4. 5. a sdělí to 25. 5. Od podnětu je to
pozdě, od závěru včas. -/
theorem vyklad_sdeleni_od_kdy :
    vcasSdeleni .odPodnetu (den 2026 3 2) (den 2026 5 4) (den 2026 5 25) = false ∧
    vcasSdeleni .odZaveru (den 2026 3 2) (den 2026 5 4) (den 2026 5 25) = true := by decide +kernel

/-- Happy: běžné rozhodnutí lze přezkoumat při obou čteních. -/
theorem happy_pripustne_jine :
    pripustne .jenOsobniStav .jine false false false = true := by decide +kernel

/-- Failing: rozhodnutí vydané v přezkumném řízení podle § 97 znovu přezkoumat nelze. -/
theorem failing_nepripustne_podle_97 :
    pripustne .vsechnyPripady .jine false true false = false := by decide +kernel

/-- Výklad: vklad do katastru, žadatel nebyl v dobré víře. Patří-li dobrá víra jen k osobnímu
stavu, přezkum nejde, patří-li ke všem případům, přezkum jde. -/
theorem vyklad_dobra_vira_vklad :
    pripustne .jenOsobniStav .vkladKatastr false false false = false ∧
    pripustne .vsechnyPripady .vkladKatastr false false false = true := by decide +kernel

/-- Happy: usnesení o zastavení řízení lze přezkoumat samostatně. -/
theorem happy_usneseni_zastaveni :
    prezkoumatUsneseni .zastaveni false false = true := by decide +kernel

/-- Failing: jiné usnesení samostatně přezkoumat nelze. -/
theorem failing_usneseni_samostatne :
    prezkoumatUsneseni .jine false true = false := by decide +kernel

/-- Happy: orgán, který rozhodnutí vydal, podnětu plně vyhoví a nikomu neublíží, provede přezkum sám. -/
theorem happy_provede_sam :
    kdoProvede true true true false = .vydal := by decide +kernel

/-- Failing: vyhověním by vznikla újma jinému účastníkovi bez jeho souhlasu, věc jde nadřízenému. -/
theorem failing_ujma_jinemu :
    kdoProvede true true false false = .nadrizeny := by decide +kernel

/-- Happy: přezkum zahájen 20. 12. 2026 včas a rozhodnuto 15. 3. 2027, rozhodnutí se zruší. -/
theorem happy_rozhodnuto_do_15_mesicu :
    vcasZahajeni (den 2026 11 2) (den 2026 1 5) (den 2026 12 20) = true ∧
    vysledek (den 2026 1 5) (den 2027 3 15) true false = .zrusenoNeboZmeneno := by decide +kernel

/-- Failing: zahájeno včas 20. 12. 2026, ale úřad rozhodne až 20. 4. 2027, po 15 měsících od
právní moci 5. 1. 2026. Řízení se zastaví a nezákonné rozhodnutí zůstává. -/
theorem failing_zahajeno_vcas_rozhodnuto_pozde :
    vcasZahajeni (den 2026 11 2) (den 2026 1 5) (den 2026 12 20) = true ∧
    vysledek (den 2026 1 5) (den 2027 4 20) true false = .zastavenoLhuta := by decide +kernel

/-- Failing: zjevný nepoměr újmy osoby v dobré víře, řízení se zastaví, i když rozhodnutí je nezákonné. -/
theorem failing_zjevny_nepomer :
    vysledek (den 2026 1 5) (den 2026 6 1) true true = .zastavenoNepomer := by decide +kernel

/-- Happy: předběžné opatření lze přezkoumat kvůli náhradě škody i po zrušení rozhodnutí ve věci. -/
theorem happy_predbezne_skoda :
    prezkumPredbeznehoOpatreni false true true = true := by decide +kernel

/-- Failing: rozhodnutí ve věci je vykonatelné a o škodu nejde, přezkum předběžného opatření nelze. -/
theorem failing_predbezne_po_vykonatelnosti :
    prezkumPredbeznehoOpatreni true false false = false := by decide +kernel

/-- Happy: porušení je zjevné ze spisu, zkrácené řízení jde. -/
theorem happy_zkracene :
    zkracene true true true = true := by decide +kernel

/-- Failing: je třeba vysvětlení účastníků, zkrácené řízení nejde. -/
theorem failing_zkracene_vysvetleni :
    zkracene true true false = false := by decide +kernel

end Pravo.Spravni.Kus16
