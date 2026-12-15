import Pravo.Spravni.Kroky

-- Pravidla správního řádu (500/2004 Sb.) § 63 až 67: vykázání z místa úkonu, přerušení
-- a zastavení řízení, obsah a forma rozhodnutí. Každá definice v Kroky odpovídá jednomu
-- step.. v popisu.

namespace Pravo.Spravni.Kus11
open Pravo.Spravni

/-- Jak číst § 65 odst. 1 větu třetí u lhůty, kterou úřad určil spolu s přerušením podle
§ 64 odst. 1 písm. a) nebo b): také neběží, nebo běží, protože je určena právě k odstranění
důvodu přerušení. -/
inductive VykladLhuty where
  | nebezi
  | bezi
deriving DecidableEq, Repr

/-- Druh řízení, které úřad zastavuje. -/
inductive Rizeni where
  | oZadosti
  | zMociUredni
deriving DecidableEq, Repr

namespace Kroky

/-- § 63 odst. 1 a 2: vykázat lze toho, kdo nepřístojným chováním ruší pořádek, a to jen po
předchozím upozornění. Mimo úřední místnosti nelze vykázat vlastníka nebo uživatele prostoru. -/
def vykazatLze (rusiPoradek upozornen vUrednichMistnostech maPravoKProstoru : Bool) : Bool :=
  rusiPoradek && upozornen && (vUrednichMistnostech || !maPravoKProstoru)

/-- § 64 odst. 2: v řízení o žádosti úřad přeruší řízení na požádání žadatele, je-li žadatelů
více, jen když souhlasí všichni. -/
def prerusitNaZadost (zadatelu souhlasi : Nat) : Bool :=
  0 < zadatelu && souhlasi == zadatelu

/-- § 64 odst. 3: v řízení z moci úřední lze na požádání účastníka přerušit z důležitých
důvodů, není-li to v rozporu s veřejným zájmem a souhlasí-li všichni účastníci podle § 27
odst. 1 písm. b). -/
def prerusitZMociUredni (pozadal duleziteDuvody rozporSVerejnymZajmem vsichniSouhlasi : Bool) :
    Bool :=
  pozadal && duleziteDuvody && !rozporSVerejnymZajmem && vsichniSouhlasi

/-- § 65 odst. 1 věta čtvrtá: lhůta pro vydání rozhodnutí přestává běžet už dnem, kdy nastal
důvod přerušení podle § 64 odst. 1, a neskončí dříve než patnáct dnů po skončení přerušení.
Zbytek lhůty se počítá od dne vzniku důvodu, ne od usnesení o přerušení. -/
def konecLhutyRozhodnuti (konecPuvodni duvod konecPreruseni : Nat) : Nat :=
  if duvod ≤ konecPuvodni then
    max (dalsiPracovni (konecPreruseni + (konecPuvodni - duvod)))
      (Pravo.Spravni.Kroky.konecDny konecPreruseni 15)
  else konecPuvodni

/-- § 64 odst. 1 písm. b), § 65 odst. 1 věta třetí a § 66 odst. 1 písm. d): řízení o žádosti
se zastaví, když žadatel ve stanovené lhůtě nezaplatil poplatek. Zda lhůta určená spolu
s přerušením během přerušení běží, text nerozhoduje, proto je to parametr `vyklad`. Přerušení
podle písm. b) trvá, dokud úřad nedostane doklad o zaplacení. -/
def zastavitProNezaplaceni (vyklad : VykladLhuty) (konecLhuty : Nat) (zaplaceno : Option Nat)
    (dnes : Nat) : Bool :=
  let preruseno := zaplaceno.isNone
  let uplynula :=
    match vyklad with
    | .bezi => konecLhuty < dnes
    | .nebezi => !preruseno && konecLhuty < dnes
  uplynula && zaplaceno.isNone

/-- § 65 odst. 2: úřad pokračuje, když odpadla překážka nebo uplynula doba přerušení určená
podle § 64 odst. 2 nebo 3, nebo na požádání toho, kdo o přerušení požádal. -/
def pokracovat (prekazkaOdpadla lhutaUplynula zadostTohoKdoZadal : Bool) : Bool :=
  prekazkaOdpadla || lhutaUplynula || zadostTohoKdoZadal

/-- § 66 odst. 1 písm. a): zpětvzetí žádosti vede k zastavení, souhlasí-li všichni žadatelé
a ve sporném řízení nevznese odpůrce nesouhlas z vážných důvodů. -/
def zastavitPoZpetvzeti (zadatelu souhlasi : Nat) (sporne odpurceNesouhlasi : Bool) : Bool :=
  0 < zadatelu && souhlasi == zadatelu && !(sporne && odpurceNesouhlasi)

/-- § 66 odst. 2 věta druhá: usnesení o zastavení řízení z moci úřední se pouze poznamená do
spisu, účastníkům se neoznamuje. U řízení o žádosti tato část textu nic neříká. -/
def zastaveniSeOznamuje : Rizeni → Bool
  | .zMociUredni => false
  | .oZadosti => true

/-- § 67 odst. 2 a 3: rozhodnutí se vyhotovuje písemně, ledaže zákon stanoví jinak. Ústně
vyhlášené rozhodnutí úřad písemně potvrdí, jen když o to účastník požádá. -/
def pisemnyDokument (zakonUmoznujeUstni pozadalOPotvrzeni : Bool) : Bool :=
  !zakonUmoznujeUstni || pozadalOPotvrzeni

end Kroky

open Kroky

/-- Happy: kdo ruší jednání v úřadovně a byl upozorněn, může být vykázán. -/
theorem happy_vykazani_v_uradovne : vykazatLze true true true false = true := by decide +kernel

/-- Failing: ohledání na pozemku jeho vlastníka, vlastník vykázat nelze, i když ruší. -/
theorem failing_vykazani_vlastnik : vykazatLze true true false true = false := by decide +kernel

/-- Failing: bez předchozího upozornění nelze vykázat nikoho. -/
theorem failing_vykazani_bez_upozorneni : vykazatLze true false true false = false := by
  decide +kernel

/-- Happy: oba žadatelé o přerušení požádali, úřad řízení přeruší. -/
theorem happy_preruseni_dva_zadatele : prerusitNaZadost 2 2 = true := by decide +kernel

/-- Failing: jeden ze tří žadatelů nesouhlasí, přerušit nelze. -/
theorem failing_preruseni_nesouhlas : prerusitNaZadost 3 2 = false := by decide +kernel

/-- Failing: v řízení z moci úřední je přerušení v rozporu s veřejným zájmem. -/
theorem failing_preruseni_verejny_zajem : prerusitZMociUredni true true true true = false := by
  decide +kernel

/-- Happy: lhůta pro rozhodnutí končí ve středu 3. 2. 2027, důvod přerušení nastal 25. 1.,
přerušení skončilo v pondělí 1. 3. Devět zbývajících dní by skončilo 10. 3., platí ale
nejméně patnáct dní, tedy úterý 16. 3. -/
theorem happy_lhuta_rozhodnuti_patnact_dni :
    konecLhutyRozhodnuti (den 2027 2 3) (den 2027 1 25) (den 2027 3 1) = den 2027 3 16 := by
  decide +kernel

/-- Sviňárna: důvod přerušení nastal už 6. 1. 2027, úřad ale čtyři týdny nic nedělal
a řízení přerušil až 1. 2. Po skončení přerušení 1. 3. se lhůta pro rozhodnutí počítá od 6. 1.
a končí až 30. 3. (29. 3. je Velikonoční pondělí). Kdyby se počítala od usnesení, končila by
16. 3. Dva týdny nečinnosti se úřadu zpětně nezapočítají. -/
theorem failing_lhuta_rozhodnuti_zpetne :
    konecLhutyRozhodnuti (den 2027 2 3) (den 2027 1 6) (den 2027 3 1) = den 2027 3 30 ∧
    konecLhutyRozhodnuti (den 2027 2 3) (den 2027 2 1) (den 2027 3 1) = den 2027 3 16 := by
  decide +kernel

/-- Happy: poplatek zaplacen v lhůtě, řízení se nezastaví podle žádného výkladu. -/
theorem happy_poplatek_zaplacen :
    zastavitProNezaplaceni .bezi (den 2027 1 21) (some (den 2027 1 15)) (den 2027 2 1) = false ∧
    zastavitProNezaplaceni .nebezi (den 2027 1 21) (some (den 2027 1 15)) (den 2027 2 1) = false :=
  by decide +kernel

/-- Výklad: úřad 6. 1. 2027 vyzve k zaplacení poplatku do 21. 1. a řízení přeruší. Žadatel
nezaplatí. Když lhůta během přerušení běží, 1. 2. se řízení zastaví. Když podle § 65 odst. 1
neběží, nikdy neuplyne, protože přerušení trvá až do zaplacení, a řízení zastavit nelze. -/
theorem vyklad_lhuta_k_zaplaceni :
    zastavitProNezaplaceni .bezi (den 2027 1 21) none (den 2027 2 1) = true ∧
    zastavitProNezaplaceni .nebezi (den 2027 1 21) none (den 2027 2 1) = false := by
  decide +kernel

/-- Happy: přerušení na žádost uplynulo, úřad pokračuje. -/
theorem happy_pokracovani : pokracovat false true false = true := by decide +kernel

/-- Failing: ve sporném řízení odpůrce se zpětvzetím z vážných důvodů nesouhlasí. -/
theorem failing_zpetvzeti_odpurce : zastavitPoZpetvzeti 1 1 true true = false := by
  decide +kernel

/-- Happy: jediný žadatel vzal žádost zpět, řízení se zastaví. -/
theorem happy_zpetvzeti : zastavitPoZpetvzeti 1 1 false false = true := by decide +kernel

/-- Sviňárna: řízení z moci úřední se zastaví usnesením, které se jen poznamená do spisu,
takže ten, proti komu řízení běželo, se o konci řízení nedozví. -/
theorem failing_zastaveni_bez_oznameni : zastaveniSeOznamuje .zMociUredni = false := by
  decide +kernel

/-- Happy: rozhodnutí vyhlášené ústně, účastník požádal o písemné potvrzení. -/
theorem happy_pisemne_potvrzeni : pisemnyDokument true true = true := by decide +kernel

/-- Failing: rozhodnutí vyhlášené ústně, o potvrzení nikdo nepožádal, písemný dokument nevznikne. -/
theorem failing_bez_potvrzeni : pisemnyDokument true false = false := by decide +kernel

end Pravo.Spravni.Kus11
