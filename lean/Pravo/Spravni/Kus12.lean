import Pravo.Spravni.Kroky

-- Pravidla správního řádu (500/2004 Sb.) § 68 až 74: obsah a písemné vyhotovení rozhodnutí,
-- oprava zřejmých nesprávností, lhůty pro vydání rozhodnutí, oznámení, právní moc
-- a vykonatelnost. Každá definice v Kroky odpovídá jednomu step.. v popisu.

namespace Pravo.Spravni.Kus12
open Pravo.Spravni

/-- Jak číst § 71 odst. 3 písm. a): třicet dní navíc jednou bez ohledu na počet důvodů,
nebo až třicet dní za každý z vyjmenovaných důvodů. -/
inductive VykladProdlouzeni where
  | jednou
  | zaKazdyDuvod
deriving DecidableEq, Repr

/-- Jak číst § 73 odst. 1 u více účastníků: rozhodnutí je v právní moci vůči každému
zvlášť, jakmile jemu uplyne lhůta k odvolání, nebo až když ji nemá nikdo. -/
inductive VykladPravniMoci where
  | proKazdeho
  | azPoslednimu
deriving DecidableEq, Repr

/-- Forma opravy zřejmé nesprávnosti podle § 70. -/
inductive FormaOpravy where
  | usneseni
  | rozhodnuti
deriving DecidableEq, Repr

/-- Druh rozhodnutí z pohledu § 72 odst. 3. -/
inductive DruhRozhodnuti where
  | konciRizeni
  | ukladaPovinnost
  | jine
deriving DecidableEq, Repr

namespace Kroky

/-- § 68 odst. 1 a 4: rozhodnutí obsahuje odůvodnění, ledaže správní orgán prvního stupně
všem účastníkům v plném rozsahu vyhoví. -/
def obsahujeOduvodneni (prvniStupen vyhovenoVsem : Bool) : Bool :=
  !(prvniStupen && vyhovenoVsem)

/-- § 68 odst. 5 a 6: poučení je úplné, když uvádí, zda lze podat odvolání, lhůtu, den,
od kterého se počítá, orgán, který rozhoduje, a orgán, u kterého se podává, a nemá-li
odvolání odkladný účinek, také tuto skutečnost. -/
def pouceniUplne (zdaLze lhuta odKdy kdoRozhoduje kdePodat : Bool)
    (odkladnyUcinek uvedenBezOdkladneho : Bool) : Bool :=
  zdaLze && lhuta && odKdy && kdoRozhoduje && kdePodat && (odkladnyUcinek || uvedenBezOdkladneho)

/-- § 70: oprava zřejmé nesprávnosti se provádí usnesením, týká-li se výroku, opravným
rozhodnutím. -/
def formaOpravy (tykaSeVyroku : Bool) : FormaOpravy :=
  if tykaSeVyroku then .rozhodnuti else .usneseni

/-- § 70 věta poslední: odvolat se proti opravě smí jen účastník, který jí může být přímo
dotčen. -/
def odvolaniProtiOprave (ucastnik primoDotcen : Bool) : Bool :=
  ucastnik && primoDotcen

/-- § 71 odst. 3 písm. a): kolik dní nejvýš přibude k základní lhůtě, když nastal daný počet
vyjmenovaných důvodů. Text neříká, zda se třicet dní sčítá za každý důvod, proto je to
parametr `vyklad`. -/
def prodlouzeniA (vyklad : VykladProdlouzeni) (duvodu : Nat) : Nat :=
  if duvodu = 0 then 0
  else match vyklad with
    | .jednou => 30
    | .zaKazdyDuvod => 30 * duvodu

/-- § 71 odst. 3 a 4: poslední den lhůty pro vydání rozhodnutí. Třicet dní od zahájení,
k nim prodloužení podle písm. a), doba nutná podle písm. b) a doba, po kterou lhůta neběží
kvůli opatřování údajů podle § 6 odst. 2. -/
def konecLhutyVydani (vyklad : VykladProdlouzeni) (zahajeni duvoduA dobaB staveni : Nat) : Nat :=
  Pravo.Spravni.Kroky.konecDny zahajeni (30 + prodlouzeniA vyklad duvoduA + dobaB + staveni)

/-- § 71 odst. 2 a 3: rozhodnutí je vydáno včas, když bylo do konce lhůty vypraveno,
vyhlášeno, vyvěšeno nebo poznamenáno do spisu. -/
def vydanoVcas (vyklad : VykladProdlouzeni) (zahajeni duvoduA dobaB staveni vydani : Nat) : Bool :=
  vydani ≤ konecLhutyVydani vyklad zahajeni duvoduA dobaB staveni

/-- § 71 odst. 5: nedodržení lhůty se smí dovolávat jen účastník, který je nezpůsobil. -/
def smiSeDovolavat (zpusobil : Bool) : Bool := !zpusobil

/-- § 72 odst. 1: ústní vyhlášení má účinky oznámení, jen když se účastník současně vzdá
nároku na písemné vyhotovení, ledaže zákon stanoví jinak. -/
def ustniVyhlaseniOznamuje (zakonJinak vzdalSe : Bool) : Bool :=
  zakonJinak || vzdalSe

/-- § 72 odst. 2: místo písemného vyhotovení stačí záznam do spisu, jen když se nároku vzdali
všichni účastníci. -/
def jenZaznamDoSpisu (ucastniku vzdaloSe : Nat) : Bool :=
  0 < ucastniku && vzdaloSe == ucastniku

/-- § 72 odst. 3: práva na oznámení se nelze vzdát u rozhodnutí, jímž se řízení končí, a u
rozhodnutí, jímž se účastníkovi ukládá povinnost. -/
def lzeSeVzdatOznameni : DruhRozhodnuti → Bool
  | .konciRizeni => false
  | .ukladaPovinnost => false
  | .jine => true

/-- § 73 odst. 1: v právní moci je rozhodnutí, které bylo oznámeno a proti kterému nelze
podat odvolání. -/
def vPravniMoci (oznameno lzeOdvolat : Bool) : Bool :=
  oznameno && !lzeOdvolat

/-- § 73 odst. 1 s § 83 odst. 1: den právní moci, když se nikdo neodvolá. Je to den po konci
patnáctidenní lhůty k odvolání. Zda rozhoduje oznámení tomuto účastníkovi, nebo poslednímu
z účastníků, text nerozhoduje, proto je to parametr `vyklad`. -/
def denPravniMoci (vyklad : VykladPravniMoci) (tomuto : Nat) (vsem : List Nat) : Nat :=
  match vyklad with
  | .proKazdeho => Pravo.Spravni.Kroky.konecDny tomuto 15 + 1
  | .azPoslednimu => Pravo.Spravni.Kroky.konecDny (vsem.foldl max tomuto) 15 + 1

/-- § 74 odst. 1 a 2: rozhodnutí je vykonatelné dnem právní moci, pozdějším dnem uvedeným
ve výroku, a ukládá-li povinnost k plnění, až po uplynutí lhůty ke splnění. -/
def denVykonatelnosti (pravniMoc : Nat) (pozdejsiDen konecPlneni : Option Nat) : Nat :=
  max pravniMoc (max (pozdejsiDen.getD 0) ((konecPlneni.map (· + 1)).getD 0))

/-- § 74 odst. 1 věta druhá: rozhodnutí je předběžně vykonatelné, nemá-li odvolání odkladný
účinek. -/
def predbezneVykonatelne (odkladnyUcinek : Bool) : Bool := !odkladnyUcinek

end Kroky

open Kroky

/-- Happy: úřad prvního stupně vyhověl všem, odůvodnění není třeba. -/
theorem happy_bez_oduvodneni : obsahujeOduvodneni true true = false := by decide +kernel

/-- Failing: úřad vyhověl jen částečně, odůvodnění musí být. -/
theorem failing_castecne_vyhoveni : obsahujeOduvodneni true false = true := by decide +kernel

/-- Failing: odvolání nemá odkladný účinek a poučení to neuvádí, poučení je vadné. -/
theorem failing_pouceni_bez_odkladneho : pouceniUplne true true true true true false false = false := by
  decide +kernel

/-- Happy: oprava překlepu ve výroku se dělá opravným rozhodnutím. -/
theorem happy_oprava_vyroku : formaOpravy true = .rozhodnuti := by decide +kernel

/-- Failing: účastník, kterého oprava přímo nedotkne, se proti ní odvolat nemůže. -/
theorem failing_oprava_nedotceny : odvolaniProtiOprave true false = false := by decide +kernel

/-- Happy: řízení zahájeno v pondělí 1. 3. 2027, třicátý den je středa 31. 3., rozhodnutí
vypravené ten den je včas. -/
theorem happy_vydani_tricaty_den :
    vydanoVcas .jednou (den 2027 3 1) 0 0 0 (den 2027 3 31) = true := by decide +kernel

/-- Failing: bez důvodu k prodloužení je rozhodnutí vypravené 1. 4. 2027 pozdě. -/
theorem failing_vydani_pozde :
    vydanoVcas .jednou (den 2027 3 1) 0 0 0 (den 2027 4 1) = false := by decide +kernel

/-- Výklad: řízení zahájeno 1. 3. 2027, úřad nařídil ústní jednání a případ je zvlášť složitý.
Rozhodnutí vypravené v pondělí 31. 5. je včas, jen pokud se třicet dní připočítá za každý
důvod. Při jednom prodloužení lhůta skončila už 30. 4. -/
theorem vyklad_prodlouzeni_dva_duvody :
    vydanoVcas .zaKazdyDuvod (den 2027 3 1) 2 0 0 (den 2027 5 31) = true ∧
    vydanoVcas .jednou (den 2027 3 1) 2 0 0 (den 2027 5 31) = false ∧
    konecLhutyVydani .jednou (den 2027 3 1) 2 0 0 = den 2027 4 30 := by decide +kernel

/-- Sviňárna: žádost podána 1. 3. 2027, úřad si údaje od jiného úřadu opatřuje devadesát dní.
Lhůta pro rozhodnutí se z 31. 3. posune na 29. 6., přestože žadatel na tom nemá žádný podíl. -/
theorem failing_staveni_opatrovani_udaju :
    konecLhutyVydani .jednou (den 2027 3 1) 0 0 0 = den 2027 3 31 ∧
    konecLhutyVydani .jednou (den 2027 3 1) 0 0 90 = den 2027 6 29 := by decide +kernel

/-- Failing: účastník, který průtah sám způsobil, se nedodržení lhůty dovolávat nemůže. -/
theorem failing_dovolani_zpusobil : smiSeDovolavat true = false := by decide +kernel

/-- Failing: rozhodnutí vyhlášené ústně, účastník se písemného vyhotovení nevzdal, oznámeno není. -/
theorem failing_ustni_bez_vzdani : ustniVyhlaseniOznamuje false false = false := by decide +kernel

/-- Happy: oba účastníci se vzdali písemného vyhotovení, stačí záznam do spisu. -/
theorem happy_zaznam_do_spisu : jenZaznamDoSpisu 2 2 = true := by decide +kernel

/-- Failing: oznámení rozhodnutí, kterým řízení končí, se vzdát nelze. -/
theorem failing_vzdani_konecne : lzeSeVzdatOznameni .konciRizeni = false := by decide +kernel

/-- Happy: oznámeno a odvolat se nelze, rozhodnutí je v právní moci. -/
theorem happy_pravni_moc : vPravniMoci true false = true := by decide +kernel

/-- Výklad: účastník A převzal rozhodnutí v úterý 1. 12. 2026, účastník B až v pondělí
4. 1. 2027. Vůči A je podle jednoho čtení rozhodnutí v právní moci 17. 12. 2026, podle druhého
až 20. 1. 2027. -/
theorem vyklad_pravni_moc_vice_ucastniku :
    denPravniMoci .proKazdeho (den 2026 12 1) [den 2027 1 4] = den 2026 12 17 ∧
    denPravniMoci .azPoslednimu (den 2026 12 1) [den 2027 1 4] = den 2027 1 20 := by
  decide +kernel

/-- Happy: právní moc 17. 12. 2026, lhůta ke splnění do 31. 12., vykonatelné od 1. 1. 2027. -/
theorem happy_vykonatelnost :
    denVykonatelnosti (den 2026 12 17) none (some (den 2026 12 31)) = den 2027 1 1 := by
  decide +kernel

/-- Failing: odvolání má odkladný účinek, předběžně vykonatelné rozhodnutí není. -/
theorem failing_predbezna_vykonatelnost : predbezneVykonatelne true = false := by decide +kernel

end Pravo.Spravni.Kus12
