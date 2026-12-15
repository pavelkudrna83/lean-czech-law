import Pravo.Spravni.Kroky

-- Část čtvrtá správního řádu (500/2004 Sb.), § 155 až 158, a úvod části páté, § 159.
-- Každá definice v jmenném prostoru Kroky odpovídá jednomu step.. v popisu kusu.
-- Dny jsou pořadová čísla z Kalendar.lean.

namespace Pravo.Spravni.Kus27b
open Pravo.Spravni

/-- Druh úkonu podle § 155 až 157. -/
inductive Ukon where
  | vyjadreni
  | osvedceni
  | overeni
  | sdeleni
deriving DecidableEq, Repr

/-- Část správního řádu, ve které je úkon upraven. -/
inductive Cast where
  | prvni
  | druha
  | treti
  | ctvrta
  | pata
  | sesta
deriving DecidableEq, Repr

/-- Dva možné výklady slov „bez dalšího“ v § 155 odst. 2. -/
inductive Vyklad where
  /-- Úkon se provede hned v den žádosti. -/
  | ihned
  /-- Úkon se provede bez dalšího řízení, ale text neříká kdy. -/
  | bezDalsihoRizeni
deriving DecidableEq, Repr

namespace Kroky

/-- § 155 odst. 1: úkon smí vydat kterýkoli věcně příslušný správní orgán, pokud to nevylučuje
jeho povaha, zejména když není třeba zkoumat skutkový stav ani čerpat z evidence určitého orgánu. -/
def muzeVydatKterykoli (povahaVylucuje zkoumatSkutkovyStav zEvidence : Bool) : Bool :=
  !(povahaVylucuje || zkoumatSkutkovyStav || zEvidence)

/-- § 155 odst. 2: jsou-li splněny předpoklady, správní orgán osvědčení nebo ověření bez dalšího
provede. Výsledek závisí na výkladu slov „bez dalšího“. -/
def radneProvedeno (v : Vyklad) (predpoklady : Bool) (pozadano : Nat) (provedeno : Option Nat) : Bool :=
  match provedeno with
  | none => !predpoklady
  | some p =>
    predpoklady && pozadano ≤ p &&
      (match v with
       | .ihned => p == pozadano
       | .bezDalsihoRizeni => true)

/-- § 155 odst. 3: když úkon nelze vydat, správní orgán to písemně a s důvody sdělí dotčené
osobě, ale jen na její žádost. -/
def musiUvedomit (lzeVydat pozadala : Bool) : Bool := !lzeVydat && pozadala

/-- § 156 odst. 1: vadu vyjádření, osvědčení nebo sdělení správní orgán opraví usnesením, jen když
oprava nikomu nezpůsobí újmu. Ověření text nezmiňuje. -/
def lzeOpravit (u : Ukon) (vadaOpravitelna ujma : Bool) : Bool :=
  u != .overeni && vadaOpravitelna && !ujma

/-- § 156 odst. 2: nezákonný úkon, který nejde opravit, správní orgán zruší s účinky ode dne jeho
vydání. Usnesení lze vydat jen po dobu, kdy účinky trvají. `konecUcinku = none` znamená, že účinky
trvají bez omezení. Výsledkem je den, od kterého zrušení působí. -/
def zruseni (u : Ukon) (rozpor opravitelnyBezUjmy : Bool) (vydano : Nat) (konecUcinku : Option Nat)
    (denUsneseni : Nat) : Option Nat :=
  let ucinkyTrvaji := match konecUcinku with
    | some k => denUsneseni ≤ k
    | none => true
  if u != .overeni && rozpor && !opravitelnyBezUjmy && ucinkyTrvaji then some vydano else none

/-- § 157: úkon nebo nicotné rozhodnutí lze prohlásit za jiný úkon, jehož náležitosti splňuje,
když to nikomu nezpůsobí újmu a orgán byl příslušný k oběma úkonům. -/
def lzePrekvalifikovat (ujma prislusnyKOboum : Bool) : Bool := !ujma && prislusnyKOboum

/-- § 158 odst. 1: část čtvrtá se obdobně použije na jiné úkony, které nejsou upraveny v části
první, třetí, páté, šesté ani čtvrté. -/
def pouzijeCastCtvrta (upravenoV : Option Cast) : Bool :=
  match upravenoV with
  | none => true
  | some .druha => true
  | some _ => false

/-- § 158 odst. 2: § 156 odst. 2 se přiměřeně použije na úkony podle části druhé, třetí, páté
nebo šesté, jejichž zrušení není zvlášť upraveno. -/
def zrusitelnyPodle158 (c : Cast) (zvlastUpraveno : Bool) : Bool :=
  (c == .druha || c == .treti || c == .pata || c == .sesta) && !zvlastUpraveno

/-- § 159 odst. 1 a 2: veřejnoprávní smlouva má aspoň dvě strany, není v rozporu s předpisy,
neobchází je a je v souladu s veřejným zájmem. -/
def platnaSmlouva (stran : Nat) (rozpor obchazi souladSVerejnymZajmem : Bool) : Bool :=
  2 ≤ stran && !rozpor && !obchazi && souladSVerejnymZajmem

/-- § 159 odst. 3: správní orgán smí smlouvu uzavřít, jen když nesnižuje důvěryhodnost veřejné
správy, je účelná a sleduje plnění úkolů veřejné správy. -/
def lzeUzavritOrganem (snizujeDuveru ucelna plniUkoly : Bool) : Bool :=
  !snizujeDuveru && ucelna && plniUkoly

end Kroky

open Kroky

/-- Happy: osvědčení se skutkovým stavem nesouvisí, vydat ho smí kterýkoli věcně příslušný orgán. -/
theorem happy_kterykoli_organ : muzeVydatKterykoli false false false = true := by decide +kernel

/-- Failing: když je třeba čerpat z evidence určitého orgánu, nevydá ho kterýkoli orgán. -/
theorem failing_evidence_urciteho_organu : muzeVydatKterykoli false false true = false := by
  decide +kernel

/-- Happy: žádost v úterý 1. 12. 2026, ověření provedeno týž den, obstojí při obou výkladech. -/
theorem happy_overeni_tyz_den :
    radneProvedeno .ihned true (den 2026 12 1) (some (den 2026 12 1)) = true ∧
    radneProvedeno .bezDalsihoRizeni true (den 2026 12 1) (some (den 2026 12 1)) = true := by
  decide +kernel

/-- Výklad: osvědčení vydané až 15. 12. 2026 na žádost z 1. 12. je podle jednoho čtení „bez dalšího“
opožděné a podle druhého v pořádku. -/
theorem vyklad_bez_dalsiho_dva_vyklady :
    radneProvedeno .ihned true (den 2026 12 1) (some (den 2026 12 15)) = false ∧
    radneProvedeno .bezDalsihoRizeni true (den 2026 12 1) (some (den 2026 12 15)) = true := by
  decide +kernel

/-- Happy: úřad osvědčení vydat nemůže, osoba požádala o důvody a úřad je musí písemně sdělit. -/
theorem happy_duvody_na_pozadani : musiUvedomit false true = true := by decide +kernel

/-- Failing: osoba o důvody nepožádala, úřad nemusí sdělit nic, ani že úkon neprovede. -/
theorem failing_odmitnuti_bez_duvodu : musiUvedomit false false = false := by decide +kernel

/-- Happy: překlep v osvědčení bez újmy komukoli úřad opraví usnesením. -/
theorem happy_oprava_bez_ujmy : lzeOpravit .osvedceni true false = true := by decide +kernel

/-- Failing: oprava, která by někomu způsobila újmu, podle § 156 odst. 1 nejde. -/
theorem failing_oprava_s_ujmou : lzeOpravit .osvedceni true true = false := by decide +kernel

/-- Happy: účinky osvědčení skončily 1. 12. 2027, zrušit je 5. 1. 2028 už nelze. -/
theorem happy_po_skonceni_ucinku_nelze_zrusit :
    zruseni .osvedceni true false (den 2026 12 1) (some (den 2027 12 1)) (den 2028 1 5) = none := by
  decide +kernel

/-- Failing: osvědčení z 1. 12. 2026 s trvalými účinky lze zrušit i 1. 12. 2046 a zrušení
působí zpětně až k 1. 12. 2026. -/
theorem failing_zpetne_zruseni_po_dvaceti_letech :
    zruseni .osvedceni true false (den 2026 12 1) none (den 2046 12 1) = some (den 2026 12 1) := by
  decide +kernel

/-- Failing: vadné ověření nejde podle tohoto kusu opravit ani zrušit. Paragraf 156 ho nezmiňuje
a § 158 odst. 2 se na úkony části čtvrté nevztahuje. -/
theorem failing_overeni_nelze_opravit_ani_zrusit :
    lzeOpravit .overeni true false = false ∧
    zruseni .overeni true false (den 2026 12 1) none (den 2026 12 10) = none ∧
    zrusitelnyPodle158 .ctvrta false = false := by
  decide +kernel

/-- Happy: sdělení, které splňuje náležitosti osvědčení, lze prohlásit za osvědčení. -/
theorem happy_prohlaseni_za_osvedceni : lzePrekvalifikovat false true = true := by decide +kernel

/-- Failing: orgán nebyl příslušný vydat osvědčení, prohlášení nejde. -/
theorem failing_prohlaseni_bez_prislusnosti : lzePrekvalifikovat false false = false := by
  decide +kernel

/-- Happy: úkon zrušitelný podle části druhé bez zvláštní úpravy spadá pod § 156 odst. 2. -/
theorem happy_158_cast_druha : zrusitelnyPodle158 .druha false = true := by decide +kernel

/-- Happy: dvoustranná smlouva v souladu s předpisy a veřejným zájmem obstojí. -/
theorem happy_smlouva_platna : platnaSmlouva 2 false false true = true := by decide +kernel

/-- Failing: jednostranný úkon veřejnoprávní smlouvou není. -/
theorem failing_smlouva_jednostranna : platnaSmlouva 1 false false true = false := by decide +kernel

/-- Failing: smlouva, která snižuje důvěryhodnost veřejné správy, uzavřít nejde. -/
theorem failing_smlouva_snizuje_duveru : lzeUzavritOrganem true true true = false := by
  decide +kernel

end Pravo.Spravni.Kus27b
