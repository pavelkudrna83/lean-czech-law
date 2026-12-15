import Pravo.Spravni.Kroky

-- Pravidla § 145 a § 146 správního řádu (500/2004 Sb.): řízení s předstihem žádosti a řízení
-- o výběru žádosti. Každá definice v jmenném prostoru Kroky odpovídá jednomu step.. v popisu.
-- Dny jsou pořadová čísla z Kalendar.lean, okamžiky doručení jsou minuty od dne 0.

namespace Pravo.Spravni.Kus25b
open Pravo.Spravni

/-- Okamžik s přesností na minutu, jak ho § 145 odst. 1 vyžaduje vyznačit. -/
def cas (r m d h mi : Nat) : Nat := den r m d * 1440 + h * 60 + mi

/-- Jak se žádost dostala ke správnímu orgánu. -/
inductive Cesta where
  /-- Žadatel žádost předal osobně. -/
  | osobne
  /-- Žádost přišla poštou, zásilka byla podána v daném okamžiku. -/
  | posta (podano : Nat)
deriving DecidableEq, Repr

/-- Žádost s vyznačeným okamžikem doručení. -/
structure Zadost where
  doruceno : Nat
  cesta : Cesta
deriving DecidableEq, Repr

/-- Výsledek porovnání dvou žádostí. -/
inductive Poradi where
  | prvni
  | druha
  | los
deriving DecidableEq, Repr

/-- Jak skončilo řízení o žádosti s nejlepším pořadím. -/
inductive Vysledek where
  | vyhoveno
  | zamitnuto
  /-- Například žadatel vzal žádost zpět. -/
  | zastaveno
deriving DecidableEq, Repr

/-- Co má správní orgán udělat s ostatními žádostmi. -/
inductive Postup where
  | zastavitOstatni
  | pokracovatDalsi
deriving DecidableEq, Repr

/-- Výsledek hlasování výběrové komise. -/
inductive Doporuceni where
  | prijato
  | neprijato
  | vadnaKomise
deriving DecidableEq, Repr

namespace Kroky

/-- § 145 odst. 1: rozhoduje okamžik doručení. Při současném doručení rozhoduje, kdy byla
zásilka podána na poště, v pochybnostech má přednost osobní předání, jinak los. Text neříká,
zda se osobně předaná žádost s poštovní srovnává podle okamžiku podání (osobní podání je pak
okamžik doručení), nebo zda je to rovnou pochybnost ve prospěch osobní žádosti. Proto je to
parametr `osobnePrednost`. -/
def predstih (osobnePrednost : Bool) (a b : Zadost) : Poradi :=
  if a.doruceno < b.doruceno then .prvni
  else if b.doruceno < a.doruceno then .druha
  else
    match a.cesta, b.cesta with
    | .osobne, .osobne => .los
    | .posta pa, .posta pb =>
      if pa < pb then .prvni else if pb < pa then .druha else .los
    | .osobne, .posta pb =>
      if osobnePrednost then .prvni
      else if a.doruceno < pb then .prvni else if pb < a.doruceno then .druha else .prvni
    | .posta pa, .osobne =>
      if osobnePrednost then .druha
      else if pa < b.doruceno then .prvni else if b.doruceno < pa then .druha else .druha

/-- § 145 odst. 2 věta třetí: vyhoví-li správní orgán žádosti s nejlepším pořadím, řízení
o ostatních zastaví. Při více žádostech se stejným pořadím text nerozhoduje, zda stačí vyhovět
jedné z nich, nebo všem. Proto je to parametr `staciJedna`. -/
def zastavitOstatni (staciJedna : Bool) (vysledky : List Vysledek) : Bool :=
  if staciJedna then vysledky.any (· == .vyhoveno)
  else !vysledky.isEmpty && vysledky.all (· == .vyhoveno)

/-- § 145 odst. 2 věta čtvrtá: zamítne-li správní orgán některou žádost, pokračuje v řízení
o další žádosti v pořadí. -/
def pokracovatDalsi (vysledky : List Vysledek) : Bool :=
  vysledky.any (· == .zamitnuto)

/-- § 145 odst. 2: jednoznačný postup po pravomocném rozhodnutí o nejlepších žádostech.
Když platí obě věty najednou nebo žádná, zákon postup neurčuje a výsledek je `none`. -/
def postupPoRozhodnuti (staciJedna : Bool) (vysledky : List Vysledek) : Option Postup :=
  match zastavitOstatni staciJedna vysledky, pokracovatDalsi vysledky with
  | true, false => some .zastavitOstatni
  | false, true => some .pokracovatDalsi
  | _, _ => none

/-- § 146 odst. 2: řízení o výběru je zahájeno patnáctým dnem po vyvěšení, jestliže v této
lhůtě vyšlo oznámení alespoň ve dvou hromadných sdělovacích prostředcích. Jinak text den
zahájení neurčuje a výsledek je `none`. -/
def zahajeniVyberu (vyveseni : Nat) (media : List Nat) : Option Nat :=
  if (media.filter (fun d => vyveseni ≤ d && d ≤ vyveseni + 15)).length ≥ 2
  then some (vyveseni + 15) else none

/-- § 146 odst. 2: lhůta pro podávání žádostí nesmí být kratší než třicet dnů. Text neříká,
zda se počítá od vyvěšení, nebo od zahájení řízení patnáctým dnem. Proto je to parametr
`odZahajeni`. -/
def lhutaZadostiOk (odZahajeni : Bool) (vyveseni konecLhuty : Nat) : Bool :=
  let pocatek := if odZahajeni then vyveseni + 15 else vyveseni
  pocatek + 30 ≤ konecLhuty

/-- § 146 odst. 2 věta poslední: po uplynutí lhůty pro podávání žádostí nelze prominout
zmeškání ani změnit žádost. Omluvitelný důvod zmeškání na výsledku nic nemění. -/
def prijataZadost (konecLhuty podani : Nat) (_omluvitelne : Bool) : Bool :=
  podani ≤ konecLhuty

/-- § 146 odst. 3: jiné řízení se přeruší, když žádost ve věci výběru dojde dřív, než je
řízení o výběru zahájeno. Dokud zahájení nenastane (`none`), zůstává přerušené. -/
def prerusitJineRizeni (doslo : Nat) (zahajeni : Option Nat) : Bool :=
  match zahajeni with
  | none => true
  | some z => doslo < z

/-- § 146 odst. 4: do spisu lze nahlížet až po uplynutí lhůty pro podávání žádostí. -/
def nahlizetLze (konecLhuty dnes : Nat) : Bool := konecLhuty < dnes

/-- § 146 odst. 5: ke lhůtě pro vydání rozhodnutí se připočítá délka lhůty pro žádosti. -/
def lhutaRozhodnuti (zakladniDny lhutaZadostiDny : Nat) : Nat := zakladniDny + lhutaZadostiDny

/-- § 146 odst. 6: komise má nejméně tři členy a usnáší se většinou hlasů všech členů. -/
def doporuceniKomise (clenu pro : Nat) : Doporuceni :=
  if clenu < 3 then .vadnaKomise
  else if 2 * pro > clenu then .prijato else .neprijato

end Kroky

open Kroky

/-- Happy: dvě poštovní žádosti doručené v tutéž minutu, dřív podaná zásilka má přednost. -/
theorem happy_predstih_drive_podana_posta :
    predstih false
      ⟨cas 2027 3 2 9 0, .posta (cas 2027 3 1 8 0)⟩
      ⟨cas 2027 3 2 9 0, .posta (cas 2027 3 1 15 0)⟩ = .prvni := by decide +kernel

/-- Happy: žádost doručená o minutu dřív vede bez ohledu na cestu. -/
theorem happy_predstih_o_minutu :
    predstih true ⟨cas 2027 3 2 9 0, .posta (cas 2027 3 1 8 0)⟩
      ⟨cas 2027 3 2 9 1, .osobne⟩ = .prvni := by decide +kernel

/-- Failing: dvě osobní žádosti ve stejné minutě nejde seřadit, rozhoduje los. -/
theorem failing_predstih_los :
    predstih false ⟨cas 2027 3 2 9 0, .osobne⟩ ⟨cas 2027 3 2 9 0, .osobne⟩ = .los := by
  decide +kernel

/-- Výklad: osobní žádost a poštovní zásilka podaná den předem dojdou v tutéž minutu. Podle
okamžiku podání vyhraje pošta, podle pravidla o pochybnostech vyhraje osobní žádost. -/
theorem vyklad_predstih_osobne_proti_poste :
    predstih false ⟨cas 2027 3 2 9 0, .osobne⟩ ⟨cas 2027 3 2 9 0, .posta (cas 2027 3 1 14 0)⟩
      = .druha ∧
    predstih true ⟨cas 2027 3 2 9 0, .osobne⟩ ⟨cas 2027 3 2 9 0, .posta (cas 2027 3 1 14 0)⟩
      = .prvni := by decide +kernel

/-- Happy: nejlepší žádosti bylo vyhověno, ostatní řízení se zastaví. -/
theorem happy_vyhoveno_zastavit :
    postupPoRozhodnuti true [.vyhoveno] = some .zastavitOstatni := by decide +kernel

/-- Happy: nejlepší žádost byla zamítnuta, pokračuje se další v pořadí. -/
theorem happy_zamitnuto_dalsi :
    postupPoRozhodnuti true [.zamitnuto] = some .pokracovatDalsi := by decide +kernel

/-- Výklad: dvě žádosti se stejným pořadím, jedné vyhověno a druhá zamítnuta. Když stačí
vyhovět jedné, platí třetí i čtvrtá věta najednou a postup nejde určit. Když je třeba vyhovět
všem, pokračuje se další žádostí. -/
theorem vyklad_shodne_poradi_vyhoveno_i_zamitnuto :
    postupPoRozhodnuti true [.vyhoveno, .zamitnuto] = none ∧
    postupPoRozhodnuti false [.vyhoveno, .zamitnuto] = some .pokracovatDalsi := by
  decide +kernel

/-- Failing: první žadatel vzal žádost zpět a řízení bylo zastaveno. Zákon neříká, co
s ostatními žádostmi, zůstávají přerušené. -/
theorem failing_zastaveno_bez_postupu :
    postupPoRozhodnuti true [.zastaveno] = none ∧
    postupPoRozhodnuti false [.zastaveno] = none := by decide +kernel

/-- Happy: vyvěšeno 1. 3. 2027, dvě média do 16. 3., řízení je zahájeno 16. 3. -/
theorem happy_zahajeni_vyberu :
    zahajeniVyberu (den 2027 3 1) [den 2027 3 3, den 2027 3 10] = some (den 2027 3 16) := by
  decide +kernel

/-- Failing: oznámení vyšlo jen v jednom médiu, den zahájení zákon neurčuje. -/
theorem failing_zahajeni_jedno_medium :
    zahajeniVyberu (den 2027 3 1) [den 2027 3 3, den 2027 3 20] = none := by decide +kernel

/-- Happy: lhůta do 30. 4. je dost dlouhá při obou výkladech. -/
theorem happy_lhuta_zadosti :
    lhutaZadostiOk false (den 2027 3 1) (den 2027 4 30) = true ∧
    lhutaZadostiOk true (den 2027 3 1) (den 2027 4 30) = true := by decide +kernel

/-- Výklad: vyvěšeno 1. 3., lhůta pro žádosti do 31. 3. Od vyvěšení je to třicet dnů, ale od
zahájení 16. 3. zbývá jen patnáct. -/
theorem vyklad_lhuta_zadosti_od_ceho :
    lhutaZadostiOk false (den 2027 3 1) (den 2027 3 31) = true ∧
    lhutaZadostiOk true (den 2027 3 1) (den 2027 3 31) = false := by decide +kernel

/-- Happy: žádost podaná poslední den lhůty je přijata. -/
theorem happy_zadost_posledni_den :
    prijataZadost (den 2027 4 30) (den 2027 4 30) false = true := by decide +kernel

/-- Failing: žadatel byl v nemocnici a podal žádost den po lhůtě. Zmeškání nelze prominout
ani s omluvitelným důvodem. -/
theorem failing_vyber_nemoc_bez_prominuti :
    prijataZadost (den 2027 4 30) (den 2027 5 3) true = false := by decide +kernel

/-- Happy: žádost došla před zahájením výběru, jiné řízení se přeruší. -/
theorem happy_preruseni_pred_zahajenim :
    prerusitJineRizeni (den 2027 2 20) (some (den 2027 3 16)) = true := by decide +kernel

/-- Failing: výběr se nikdy nezahájí a jiné řízení zůstává přerušené bez konce. -/
theorem failing_preruseni_bez_zahajeni :
    prerusitJineRizeni (den 2027 2 20) none = true := by decide +kernel

/-- Failing: v poslední den lhůty pro žádosti do spisu nahlížet nelze. -/
theorem failing_nahlizeni_v_lhute :
    nahlizetLze (den 2027 4 30) (den 2027 4 30) = false := by decide +kernel

/-- Happy: den po lhůtě pro žádosti lze do spisu nahlížet. -/
theorem happy_nahlizeni_po_lhute :
    nahlizetLze (den 2027 4 30) (den 2027 5 1) = true := by decide +kernel

/-- Happy: šedesátidenní lhůta pro žádosti prodlouží třicetidenní lhůtu pro rozhodnutí na
devadesát dnů. -/
theorem happy_lhuta_rozhodnuti :
    lhutaRozhodnuti 30 60 = 90 := by decide +kernel

/-- Happy: tříčlenná komise, dva hlasy pro, doporučení je přijato. -/
theorem happy_komise_dva_ze_tri :
    doporuceniKomise 3 2 = .prijato := by decide +kernel

/-- Failing: čtyřčlenná komise hlasuje dva proti dvěma a doporučení nevznikne. -/
theorem failing_komise_pat :
    doporuceniKomise 4 2 = .neprijato := by decide +kernel

/-- Failing: dvoučlenná komise nesplňuje zákonné minimum. -/
theorem failing_komise_dva_clenove :
    doporuceniKomise 2 2 = .vadnaKomise := by decide +kernel

end Pravo.Spravni.Kus25b
