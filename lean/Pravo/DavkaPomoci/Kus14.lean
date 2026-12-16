import Pravo.Spravni.Kroky

-- Zákon 151/2025 Sb., § 57 až 63: informační systém dávky, povinnost třetích osob sdělit
-- rozhodné údaje, doručování výzev přes informační systém a lhůty pro odpověď.

namespace Pravo.DavkaPomoci.Kus14
open Pravo.Spravni

/-- Kdo je vyzván ke sdělení údajů. -/
inductive Osoba where
  | zamestnavatel
  | dodavatelEnergie
  | banka
  | jina
deriving DecidableEq, Repr

/-- Orgán, který řeší sociální situaci domácnosti. -/
inductive Organ where
  | organSocialniPomoci
  | poverenyObecniUrad
  | obecSRozsirenouPusobnosti
  | ujezdniUrad
  | jinyOrganVerejneMoci
deriving DecidableEq, Repr

/-- Dvě čtení věty „povinná osoba je pak povinna sdělovat výhradně přes informační systém". -/
inductive VykladVyhradne where
  /-- Kdo má smlouvu, odpovídá jen přes systém, ať výzva přišla jakkoli. -/
  | kdykoliSeSmlouvou
  /-- Jen na výzvu, která přišla přes systém. -/
  | jenNaVyzvuPresSystem
deriving DecidableEq, Repr

/-- Dvě čtení § 62: podle nadpisu, nebo podle textu. -/
inductive Vyklad62 where
  | podleNadpisu
  | podleTextu
deriving DecidableEq, Repr

namespace Kroky

/-- § 59 odst. 1: výzvu přes informační systém dávky smí orgán poslat jen tomu, s kým má
ministerstvo písemnou smlouvu. -/
def smiVyzvatPresSystem (smlouva : Bool) : Bool := smlouva

/-- § 59 odst. 1: zda je odpověď podaná správným kanálem. Bez smlouvy kanál § 59 neomezuje. -/
def odpovedSpravnymKanalem (v : VykladVyhradne) (smlouva vyzvaPresSystem odpovedPresSystem : Bool) : Bool :=
  if !smlouva then true
  else match v with
    | .kdykoliSeSmlouvou => odpovedPresSystem
    | .jenNaVyzvuPresSystem => if vyzvaPresSystem then odpovedPresSystem else true

/-- Konec lhůty `k` pracovních dnů počítané ode dne po události. -/
def konecPracovnich : Nat → Nat → Nat
  | 0, n => n
  | k + 1, n => konecPracovnich k (dalsiPracovni (n + 1))

/-- § 59 odst. 2 a 3: výzva přes systém je doručena prvním přihlášením povinné osoby, nejpozději
posledním ze tří pracovních dnů od učinění výzvy. -/
def denDoruceniPresSystem (uciniteni : Nat) (prihlaseni : Option Nat) : Nat :=
  let fikce := konecPracovnich 3 uciniteni
  match prihlaseni with
  | some p => if p ≤ fikce then p else fikce
  | none => fikce

/-- § 59 odst. 4 a § 60 odst. 1: lhůta je osm dnů, orgán smí určit delší, kratší ne. -/
def delkaLhuty (urcena : Option Nat) : Nat :=
  match urcena with
  | some d => max 8 d
  | none => 8

/-- § 59 odst. 4: konec lhůty pro odpověď na výzvu doručenou přes systém. -/
def konecLhutyPresSystem (uciniteni : Nat) (prihlaseni : Option Nat) (urcena : Option Nat) : Nat :=
  Pravo.Spravni.Kroky.konecDny (denDoruceniPresSystem uciniteni prihlaseni) (delkaLhuty urcena)

/-- § 59 odst. 4, § 60 odst. 1, § 61 a § 63 odst. 2: zda zákon dává lhůtu pro odpověď.
Lhůtu má výzva přes systém a zaměstnavatel či dodavatel energií bez smlouvy. Banka a ostatní
povinné osoby bez smlouvy ani smluvní strana s výzvou mimo systém lhůtu nemají. -/
def konecLhuty (o : Osoba) (smlouva vyzvaPresSystem : Bool) (doruceni : Nat) (urcena : Option Nat) : Option Nat :=
  if smlouva && vyzvaPresSystem then some (Pravo.Spravni.Kroky.konecDny doruceni (delkaLhuty urcena))
  else if !smlouva && (o == .zamestnavatel || o == .dodavatelEnergie) then
    some (Pravo.Spravni.Kroky.konecDny doruceni (delkaLhuty urcena))
  else none

/-- Sdělení je včas, když je podané nejpozději poslední den lhůty. -/
def vcasSdeleni (konec podani : Nat) : Bool := podani ≤ konec

/-- § 57 odst. 1: systém vede ministerstvo. Ve dnech výpadku se do něj nelze přihlásit. -/
def lzePrihlasit (vypadek : List Nat) (d : Nat) : Bool := !vypadek.contains d

/-- § 62: zda orgán musí při řešení sociální situace domácnosti využívat systém. -/
def vyuzivaSystem (v : Vyklad62) (o : Organ) : Bool :=
  match v with
  | .podleTextu => true
  | .podleNadpisu => o != .jinyOrganVerejneMoci

end Kroky

open Kroky

/-- Výpadek systému ve všech třech pracovních dnech po výzvě z pondělí 4. 1. 2027. -/
def vypadekLeden : List Nat := [den 2027 1 5, den 2027 1 6, den 2027 1 7]

/-- Happy: výzva přes systém v pondělí 4. 1. 2027, banka se přihlásí v úterý 5. 1. a lhůta
skončí ve středu 13. 1. -/
theorem happy_vyzva_pres_system_prihlaseni :
    denDoruceniPresSystem (den 2027 1 4) (some (den 2027 1 5)) = den 2027 1 5 ∧
    konecLhutyPresSystem (den 2027 1 4) (some (den 2027 1 5)) none = den 2027 1 13 := by decide +kernel

/-- Happy: výzva ve středu 23. 12. 2026 bez přihlášení je doručena až 30. 12., protože svátky a
víkend se do tří pracovních dnů nepočítají. Lhůta skončí ve čtvrtek 7. 1. 2027. -/
theorem happy_fikce_pres_vanoce :
    denDoruceniPresSystem (den 2026 12 23) none = den 2026 12 30 ∧
    konecLhutyPresSystem (den 2026 12 23) none none = den 2027 1 7 := by decide +kernel

/-- Happy: zaměstnavatel bez smlouvy, výzva doručena v pondělí 4. 1. 2027, lhůta do úterý 12. 1. -/
theorem happy_zamestnavatel_osm_dnu :
    konecLhuty .zamestnavatel false false (den 2027 1 4) none = some (den 2027 1 12) := by decide +kernel

/-- Happy: orgán určí patnáct dnů, kratší lhůtu než osm dnů určit nemůže. -/
theorem happy_delsi_lhuta :
    delkaLhuty (some 15) = 15 ∧ delkaLhuty (some 3) = 8 := by decide +kernel

/-- Failing: odpověď ve čtvrtek 14. 1. 2027 na výzvu doručenou přihlášením 5. 1. je pozdě. -/
theorem failing_sdeleni_po_lhute :
    vcasSdeleni (konecLhutyPresSystem (den 2027 1 4) (some (den 2027 1 5)) none) (den 2027 1 14) = false := by decide +kernel

/-- Failing: bez smlouvy nesmí orgán poslat výzvu přes systém. -/
theorem failing_vyzva_bez_smlouvy : smiVyzvatPresSystem false = false := by decide +kernel

/-- Sviňárna: systém, který vede ministerstvo, je mimo provoz celé tři pracovní dny po výzvě.
Výzva se přesto považuje za doručenou ve čtvrtek 7. 1. a lhůta skončí 15. 1. stejně, jako
kdyby systém běžel. -/
theorem svinarna_vypadek_systemu_fikce_bezi :
    (vypadekLeden.all fun d => !lzePrihlasit vypadekLeden d) = true ∧
    denDoruceniPresSystem (den 2027 1 4) none = den 2027 1 7 ∧
    konecLhutyPresSystem (den 2027 1 4) none none = den 2027 1 15 := by decide +kernel

/-- Lemplovina: smluvní zaměstnavatel dostal výzvu datovou schránkou a odpověděl datovou
schránkou. Podle jednoho čtení § 59 odst. 1 odpověděl správně, podle druhého ne. -/
theorem vyklad_vyhradne_vyzva_mimo_system :
    odpovedSpravnymKanalem .kdykoliSeSmlouvou true false false = false ∧
    odpovedSpravnymKanalem .jenNaVyzvuPresSystem true false false = true := by decide +kernel

/-- Lemplovina: podle textu § 62 musí systém využívat každý orgán veřejné moci, podle nadpisu
jen vyjmenované úřady. -/
theorem vyklad_62_jiny_organ :
    vyuzivaSystem .podleTextu .jinyOrganVerejneMoci = true ∧
    vyuzivaSystem .podleNadpisu .jinyOrganVerejneMoci = false := by decide +kernel

/-- Netahlovina: banka bez smlouvy ani smluvní strana, které výzva přišla mimo systém, nemají
v zákoně žádnou lhůtu, zatímco zaměstnavatel ve stejné situaci má osm dnů. -/
theorem failing_banka_bez_lhuty :
    konecLhuty .banka false false (den 2027 1 4) none = none ∧
    konecLhuty .zamestnavatel true false (den 2027 1 4) none = none ∧
    konecLhuty .zamestnavatel false false (den 2027 1 4) none = some (den 2027 1 12) := by decide +kernel

end Pravo.DavkaPomoci.Kus14
