import Pravo.Spravni.Kroky

-- Pravidla § 172 až 177 správního řádu (500/2004 Sb.): návrh a vydání opatření obecné povahy,
-- námitky a připomínky, přezkum opatření a stížnosti. Každá definice v jmenném prostoru Kroky
-- odpovídá jednomu step.. v popisu kus30.flowbiz.

namespace Pravo.Spravni.Kus30
open Pravo.Spravni

/-- Dva způsoby čtení slov „ode dne jeho zveřejnění“ v § 172 odst. 5. -/
inductive VykladZverejneni where
  /-- Lhůta běží ode dne vyvěšení návrhu na úřední desce. -/
  | vyveseni
  /-- Zveřejnění je doručení veřejnou vyhláškou podle § 25, tedy patnáctý den po vyvěšení. -/
  | doruceni
deriving DecidableEq, Repr

/-- Které vyvěšení rozhoduje, když se vyhláška vyvěšuje na více úředních deskách. -/
inductive VykladDesky where
  /-- Rozhoduje vyvěšení na úřední desce správního orgánu. -/
  | vlastni
  /-- Rozhoduje poslední vyvěšení na kterékoli z povinných úředních desek. -/
  | posledni
deriving DecidableEq, Repr

/-- Dva způsoby čtení § 175 odst. 5 a 6 o tom, co se stěžovatel dozví. -/
inductive VykladVyrozumeni where
  /-- Podle odst. 5 je stěžovatel o vyřízení vyrozuměn vždy. -/
  | vzdy
  /-- Podle odst. 6 se o výsledku šetření dozví, jen když o to požádal. -/
  | naZadost
deriving DecidableEq, Repr

/-- Kdo se vyjadřuje k návrhu opatření obecné povahy. -/
inductive Osoba where
  /-- Vlastník nemovitosti, jehož práva související s vlastnictvím mohou být přímo dotčena. -/
  | vlastnik
  /-- Jiná osoba, jejíž oprávněné zájmy mohou být přímo dotčeny. -/
  | jinaDotcena
deriving DecidableEq, Repr

namespace Kroky

/-- § 172 odst. 1: návrh musí být zveřejněn nejméně po dobu 15 dnů. -/
def zverejnenNavrhDost (vyveseni sejmuti : Nat) : Bool := vyveseni + 15 ≤ sejmuti

/-- § 172 odst. 1: návrh je na úřední desce vidět ode dne vyvěšení do dne před sejmutím. -/
def navrhViditelny (vyveseni sejmuti d : Nat) : Bool := vyveseni ≤ d && d < sejmuti

/-- § 172 odst. 3: veřejné projednání se oznámí nejméně 15 dnů předem, při nebezpečí
z prodlení nejméně 5 dní předem. -/
def oznameniProjednaniVcas (oznameni projednani : Nat) (nebezpeci : Bool) : Bool :=
  oznameni + (if nebezpeci then 5 else 15) ≤ projednani

/-- § 172 odst. 4 a 5: připomínky může podat každý přímo dotčený, námitky vlastník nemovitosti
a jiná dotčená osoba jen tehdy, když to správní orgán určí. -/
def muzeNamitky (osoba : Osoba) (urcilOrgan : Bool) : Bool :=
  match osoba with
  | .vlastnik => true
  | .jinaDotcena => urcilOrgan

/-- § 172 odst. 5: poslední den třicetidenní lhůty pro námitky podle toho, co je „zveřejnění“.
Doručení veřejnou vyhláškou nastává patnáctý den po vyvěšení. -/
def konecNamitek (vyklad : VykladZverejneni) (vyveseni : Nat) : Nat :=
  match vyklad with
  | .vyveseni => Pravo.Spravni.Kroky.konecDny vyveseni 30
  | .doruceni => Pravo.Spravni.Kroky.konecDny (vyveseni + 15) 30

/-- § 172 odst. 5: námitky jsou včas, když přijdou nejpozději poslední den lhůty.
Zmeškání nelze prominout, proto funkce nemá žádnou výjimku. -/
def vcasNamitky (vyklad : VykladZverejneni) (vyveseni podani : Nat) : Bool :=
  podani ≤ konecNamitek vyklad vyveseni

/-- § 172 odst. 1 a § 173 odst. 1: den vyvěšení, od kterého se počítá, když se vyhláška vyvěšuje
na desce správního orgánu a na deskách obecních úřadů. -/
def vyveseniRozhodne (vyklad : VykladDesky) (vlastni : Nat) (obce : List Nat) : Nat :=
  match vyklad with
  | .vlastni => vlastni
  | .posledni => obce.foldl max vlastni

/-- § 172 odst. 5: správní orgán zjistí stanovisko osoby, které by vyřízení námitky přímo
ovlivnilo oprávněné zájmy jinak než návrh, ledaže je změna zjevně i v její prospěch. -/
def zjistitStanovisko (primoOvlivni zjevneVProspech : Bool) : Bool :=
  primoOvlivni && !zjevneVProspech

/-- § 173 odst. 1: opatření nabývá účinnosti patnáctým dnem po dni vyvěšení, při hrozbě vážné
újmy veřejnému zájmu už dnem vyvěšení. -/
def ucinnostOOP (vaznaUjma : Bool) (vyveseni : Nat) : Nat :=
  if vaznaUjma then vyveseni else vyveseni + 15

/-- § 173 odst. 3: povinnost určenou opatřením lze vymáhat jen na základě rozhodnutí, které ji
prohlásilo a jmenovitě uvádí povinnou osobu. -/
def exekuceMozna (rozhodnutiVydano jmenovite : Bool) : Bool := rozhodnutiVydano && jmenovite

/-- § 174 odst. 2: usnesení o zahájení přezkumného řízení lze vydat do 3 let od účinnosti. -/
def vcasZahajeniPrezkumu (ucinnost usneseni : Nat) : Bool :=
  ucinnost ≤ usneseni && usneseni ≤ Pravo.Spravni.Kroky.konecMesice ucinnost 36

/-- § 175 odst. 1: stížnost je přípustná, jen když zákon neposkytuje jiný prostředek ochrany. -/
def stiznostPripustna (jinyProstredek : Bool) : Bool := !jinyProstredek

/-- § 175 odst. 5: stížnost se vyřídí do 60 dnů od doručení. Překročit lhůtu lze, když nejde
zajistit podklady, a horní hranici text nestanoví. -/
def vcasVyrizeniStiznosti (doruceni vyrizeni : Nat) (chybiPodklady : Bool) : Bool :=
  chybiPodklady || vyrizeni ≤ Pravo.Spravni.Kroky.konecDny doruceni 60

/-- § 175 odst. 5 a 6: zda se stěžovatel dozví, jak byla stížnost vyřízena. -/
def stezovatelVyrozumen (vyklad : VykladVyrozumeni) (pozadal : Bool) : Bool :=
  match vyklad with
  | .vzdy => true
  | .naZadost => pozadal

end Kroky

open Kroky

/-- Happy: návrh vyvěšen v pondělí 4. 1. 2027, námitky podané 1. 2. jsou včas při obou čteních. -/
theorem happy_namitky_vcas :
    vcasNamitky .vyveseni (den 2027 1 4) (den 2027 2 1) = true ∧
    vcasNamitky .doruceni (den 2027 1 4) (den 2027 2 1) = true := by decide +kernel

/-- Failing: námitky podané 19. 2. 2027 jsou pozdě při obou čteních a zmeškání nelze prominout. -/
theorem failing_namitky_pozde :
    vcasNamitky .vyveseni (den 2027 1 4) (den 2027 2 19) = false ∧
    vcasNamitky .doruceni (den 2027 1 4) (den 2027 2 19) = false := by decide +kernel

/-- Výklad: návrh vyvěšen 4. 1. 2027, námitky podané 10. 2. Počítá-li se od vyvěšení, lhůta
skončila 3. 2. a námitky jsou pozdě. Počítá-li se od doručení vyhláškou 19. 1., lhůta končí
18. 2. a námitky jsou včas. -/
theorem vyklad_namitky_od_vyveseni_nebo_doruceni :
    vcasNamitky .vyveseni (den 2027 1 4) (den 2027 2 10) = false ∧
    vcasNamitky .doruceni (den 2027 1 4) (den 2027 2 10) = true := by decide +kernel

/-- Výklad: správní orgán vyvěsil 4. 1. 2027, obecní úřad až 11. 1. Opatření je účinné 19. 1.,
nebo 26. 1., podle toho, které vyvěšení rozhoduje. Námitky podané 8. 2. jsou podle jednoho
čtení pozdě a podle druhého včas. -/
theorem vyklad_ktera_deska_rozhoduje :
    ucinnostOOP false (vyveseniRozhodne .vlastni (den 2027 1 4) [den 2027 1 11]) = den 2027 1 19 ∧
    ucinnostOOP false (vyveseniRozhodne .posledni (den 2027 1 4) [den 2027 1 11]) = den 2027 1 26 ∧
    vcasNamitky .vyveseni (vyveseniRozhodne .vlastni (den 2027 1 4) [den 2027 1 11]) (den 2027 2 8) = false ∧
    vcasNamitky .vyveseni (vyveseniRozhodne .posledni (den 2027 1 4) [den 2027 1 11]) (den 2027 2 8) = true := by
  decide +kernel

/-- Failing: návrh visel zákonných 15 dnů od 4. do 18. 1. 2027 a 19. 1. byl sejmut. Vlastník,
který přijde 25. 1., ho na desce nenajde, ačkoli lhůta pro námitky ještě běží. -/
theorem failing_navrh_sejmut_pred_koncem_namitek :
    zverejnenNavrhDost (den 2027 1 4) (den 2027 1 19) = true ∧
    navrhViditelny (den 2027 1 4) (den 2027 1 19) (den 2027 1 25) = false ∧
    vcasNamitky .vyveseni (den 2027 1 4) (den 2027 1 25) = true := by decide +kernel

/-- Failing: návrh sejmutý po 14 dnech nebyl zveřejněn dost dlouho. -/
theorem failing_navrh_kratce :
    zverejnenNavrhDost (den 2027 1 4) (den 2027 1 18) = false := by decide +kernel

/-- Happy: veřejné projednání 19. 1. 2027 oznámené 4. 1. je oznámeno včas. -/
theorem happy_projednani_oznameno_vcas :
    oznameniProjednaniVcas (den 2027 1 4) (den 2027 1 19) false = true := by decide +kernel

/-- Failing: projednání 15. 1. oznámené 4. 1. je pozdě, při nebezpečí z prodlení stačí 9. 1. -/
theorem failing_projednani_oznameno_pozde :
    oznameniProjednaniVcas (den 2027 1 4) (den 2027 1 15) false = false ∧
    oznameniProjednaniVcas (den 2027 1 4) (den 2027 1 9) true = true := by decide +kernel

/-- Happy: vlastník nemovitosti námitky podat může, jiná dotčená osoba jen s určením orgánu. -/
theorem happy_kdo_muze_namitky :
    muzeNamitky .vlastnik false = true ∧ muzeNamitky .jinaDotcena true = true := by decide +kernel

/-- Failing: jiná dotčená osoba bez určení správního orgánu námitky podat nemůže. -/
theorem failing_jina_osoba_bez_urceni :
    muzeNamitky .jinaDotcena false = false := by decide +kernel

/-- Happy: opatření účinné 19. 1. 2027, přezkum zahájený v pondělí 21. 1. 2030 je včas, protože
19. 1. 2030 je sobota. -/
theorem happy_prezkum_vcas :
    vcasZahajeniPrezkumu (den 2027 1 19) (den 2030 1 21) = true := by decide +kernel

/-- Failing: přezkum zahájený 22. 1. 2030 je pozdě. -/
theorem failing_prezkum_pozde :
    vcasZahajeniPrezkumu (den 2027 1 19) (den 2030 1 22) = false := by decide +kernel

/-- Failing: povinnost z opatření nelze vymáhat bez rozhodnutí, které osobu jmenovitě uvádí. -/
theorem failing_exekuce_bez_rozhodnuti :
    exekuceMozna true false = false ∧ exekuceMozna false false = false := by decide +kernel

/-- Happy: stížnost doručená 1. 2. 2027 a vyřízená 1. 3. je vyřízena včas. -/
theorem happy_stiznost_vcas :
    vcasVyrizeniStiznosti (den 2027 2 1) (den 2027 3 1) false = true := by decide +kernel

/-- Failing: stížnost vyřízená 6. 4. 2027 bez nedostatku podkladů je vyřízena pozdě. -/
theorem failing_stiznost_pozde :
    vcasVyrizeniStiznosti (den 2027 2 1) (den 2027 4 6) false = false := by decide +kernel

/-- Výklad: když nejde zajistit podklady, je i vyřízení po dvou letech v souladu s textem. -/
theorem vyklad_stiznost_bez_stropu :
    vcasVyrizeniStiznosti (den 2027 2 1) (den 2029 2 1) true = true := by decide +kernel

/-- Výklad: stěžovatel, který o vyrozumění zvlášť nepožádal, se podle odst. 5 dozví o vyřízení,
podle odst. 6 o výsledku šetření ne. -/
theorem vyklad_stiznost_vyrozumeni_bez_zadosti :
    stezovatelVyrozumen .vzdy false = true ∧ stezovatelVyrozumen .naZadost false = false := by
  decide +kernel

/-- Failing: stížnost není přípustná, když zákon poskytuje jiný prostředek ochrany. -/
theorem failing_stiznost_jiny_prostredek :
    stiznostPripustna true = false := by decide +kernel

/-- Happy: stanovisko se zjišťuje, když vyřízení námitky osobu přímo ovlivní a není zjevně
v její prospěch. -/
theorem happy_zjistit_stanovisko :
    zjistitStanovisko true false = true ∧ zjistitStanovisko true true = false := by decide +kernel

end Pravo.Spravni.Kus30
