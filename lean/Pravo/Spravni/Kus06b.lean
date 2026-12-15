import Pravo.Spravni.Kroky

-- Zastoupení na základě plné moci, účinky zastoupení a společný zmocněnec (§ 33 až 35
-- správního řádu). Každá definice v jmenném prostoru Kroky odpovídá jednomu step.. v popisu.

namespace Pravo.Spravni.Kus06b
open Pravo.Spravni

/-- § 33 odst. 2: rozsah, pro který může být zmocnění uděleno. -/
inductive Rozsah where
  /-- Písm. a): určitý úkon, skupina úkonů nebo část řízení. -/
  | ukon
  /-- Písm. b): celé řízení. -/
  | celeRizeni
  /-- Písm. c): neurčitý počet budoucích řízení s určitým předmětem. -/
  | budouciRizeni
  /-- Písm. d): jiný rozsah podle zvláštního zákona. -/
  | zvlastniZakon
deriving DecidableEq, Repr

/-- § 34 odst. 2: komu úřad písemnost doručuje. -/
inductive Adresat where
  | zastupce
  | zastoupeny
deriving DecidableEq, Repr

namespace Kroky

/-- § 33 odst. 1: v téže věci smí mít účastník současně jen jednoho zmocněnce. -/
def lzeZvolitZmocnence (dosavadnichZmocnencu : Nat) : Bool := dosavadnichZmocnencu == 0

/-- § 33 odst. 2 písm. c): plná moc pro budoucí řízení musí mít úředně ověřený podpis, nebo být
udělena do protokolu, a musí být u úřadu do zahájení řízení. Zda stačí uložení v týž den, kdy
se řízení zahajuje, text nerozhoduje, proto je to parametr `vcetneDne`. -/
def ucinnaGeneralniPlnaMoc (overenyPodpis doProtokolu : Bool) (ulozeno zahajeni : Nat)
    (vcetneDne : Bool) : Bool :=
  (overenyPodpis || doProtokolu) &&
    (if vcetneDne then decide (ulozeno ≤ zahajeni) else decide (ulozeno < zahajeni))

/-- § 33 odst. 3: zmocněnec smí pověřit jinou osobu, jen když to plná moc výslovně dovoluje.
Zvláštní zákon může stanovit jinak (`some` výsledek). -/
def smiSubstituci (vyslovneDovoleno : Bool) (zvlastniZakon : Option Bool) : Bool :=
  match zvlastniZakon with
  | some z => z
  | none => vyslovneDovoleno

/-- § 34 odst. 2 věta první: písemnosti se doručují jen zástupci, kromě případů, kdy má
zastoupený něco vykonat osobně. -/
def adresat (osobniUkon : Bool) : Adresat :=
  if osobniUkon then .zastoupeny else .zastupce

/-- § 34 odst. 2 věta druhá: doručení zastoupenému nemá účinky pro běh lhůt. Zda to platí i
tehdy, když se zastoupenému doručuje podle výjimky pro osobní úkon, text nerozhoduje, proto je
to parametr `vyjimkaSpousti`. Výsledek `none` znamená, že lhůta nezačala běžet. -/
def konecLhuty (komu : Adresat) (osobniUkon vyjimkaSpousti : Bool) (doruceni dny : Nat) :
    Option Nat :=
  match komu with
  | .zastupce => some (Pravo.Spravni.Kroky.konecDny doruceni dny)
  | .zastoupeny =>
    if osobniUkon && vyjimkaSpousti then some (Pravo.Spravni.Kroky.konecDny doruceni dny)
    else none

/-- § 34 odst. 3: v pochybnostech o rozsahu zastoupení platí zastoupení pro celé řízení. -/
def rozsahVPochybnosti (zjisteny : Option Rozsah) : Rozsah := zjisteny.getD .celeRizeni

/-- § 34 odst. 4: úřad může uznat úkony jiné osoby za úkony zástupce, jen když o to účastník
požádá a jinému účastníkovi nemůže vzniknout újma. -/
def uznatUkony (zadostUcastnika mozneUjmaJinemu : Bool) : Bool :=
  zadostUcastnika && !mozneUjmaJinemu

/-- § 35 odst. 2 věta první: společného zástupce lze ustanovit, když účastníci na výzvu
společného zmocněnce nezvolili a lze čekat průtahy. -/
def lzeUstanovitSpolecnehoZastupce (vyzva zvolili prutahy : Bool) : Bool :=
  vyzva && !zvolili && prutahy

/-- § 35 odst. 2 věta druhá: do ustanovení společného zástupce smí úřad doručovat uložením
u sebe, pokud na to výzva upozornila. Konec tohoto období zákon váže jen na ustanovení. -/
def doruceniUlozenim (upozorneniVeVyzve : Bool) (ustanoveni : Option Nat) (d : Nat) : Bool :=
  upozorneniVeVyzve &&
    match ustanoveni with
    | some u => decide (d < u)
    | none => true

/-- § 35 odst. 2 věta třetí: funkce společného zástupce trvá od ustanovení do dne, kdy
účastníci oznámí zvolení společného zmocněnce. V ten den už zanikla. -/
def funkceZastupceTrva (ustanoveni : Nat) (oznameniZmocnence : Option Nat) (d : Nat) : Bool :=
  decide (ustanoveni ≤ d) &&
    match oznameniZmocnence with
    | some o => decide (d < o)
    | none => true

end Kroky

open Kroky

/-- Happy: účastník bez zmocněnce si ho může zvolit. -/
theorem happy_prvni_zmocnenec : lzeZvolitZmocnence 0 = true := by decide +kernel

/-- Failing: druhého zmocněnce v téže věci současně mít nelze. -/
theorem failing_druhy_zmocnenec : lzeZvolitZmocnence 1 = false := by decide +kernel

/-- Happy: generální plná moc s ověřeným podpisem uložená 1. 12. 2026 platí pro řízení
zahájené 15. 12. 2026. -/
theorem happy_generalni_plna_moc_vcas :
    ucinnaGeneralniPlnaMoc true false (den 2026 12 1) (den 2026 12 15) false = true := by
  decide +kernel

/-- Failing: bez ověřeného podpisu a bez protokolu generální plná moc neplatí. -/
theorem failing_generalni_plna_moc_neovereny_podpis :
    ucinnaGeneralniPlnaMoc false false (den 2026 12 1) (den 2026 12 15) true = false := by
  decide +kernel

/-- Failing: plná moc uložená až po zahájení řízení pro ně neplatí. -/
theorem failing_generalni_plna_moc_pozde :
    ucinnaGeneralniPlnaMoc true false (den 2026 12 16) (den 2026 12 15) true = false := by
  decide +kernel

/-- Výklad: plná moc uložená v týž den, kdy řízení začalo (15. 12. 2026), podle jednoho čtení
platí a podle druhého ne. -/
theorem vyklad_generalni_plna_moc_stejny_den :
    ucinnaGeneralniPlnaMoc true false (den 2026 12 15) (den 2026 12 15) true = true ∧
    ucinnaGeneralniPlnaMoc true false (den 2026 12 15) (den 2026 12 15) false = false := by
  decide +kernel

/-- Happy: plná moc substituci výslovně dovoluje. -/
theorem happy_substituce_dovolena : smiSubstituci true none = true := by decide +kernel

/-- Failing: bez výslovného dovolení zmocněnec nikoho dalšího pověřit nesmí. -/
theorem failing_substituce_bez_dovoleni : smiSubstituci false none = false := by decide +kernel

/-- Happy: běžná písemnost jde zástupci a lhůta 15 dnů od 1. 12. 2026 končí 16. 12. -/
theorem happy_doruceni_zastupci :
    adresat false = .zastupce ∧
    konecLhuty .zastupce false false (den 2026 12 1) 15 = some (den 2026 12 16) := by
  decide +kernel

/-- Failing: úřad omylem doručil běžnou písemnost jen účastníkovi, lhůta nezačne běžet
v žádném čtení. -/
theorem failing_doruceni_jen_zastoupenemu :
    konecLhuty .zastoupeny false true (den 2026 12 1) 15 = none ∧
    konecLhuty .zastoupeny false false (den 2026 12 1) 15 = none := by
  decide +kernel

/-- Výklad: předvolání k osobnímu úkonu se podle zákona doručuje zastoupenému. Podle jednoho
čtení osmidenní lhůta od 1. 12. 2026 skončí 9. 12., podle druhého vůbec nezačne běžet. -/
theorem vyklad_osobni_ukon_lhuta :
    adresat true = .zastoupeny ∧
    konecLhuty .zastoupeny true true (den 2026 12 1) 8 = some (den 2026 12 9) ∧
    konecLhuty .zastoupeny true false (den 2026 12 1) 8 = none := by
  decide +kernel

/-- Happy: když rozsah plné moci nejde zjistit, zástupce jedná v celém řízení. -/
theorem happy_pochybnost_cele_rizeni : rozsahVPochybnosti none = .celeRizeni := by decide +kernel

/-- Happy: na žádost účastníka a bez újmy jiným lze úkony jiné osoby uznat. -/
theorem happy_uznani_ukonu : uznatUkony true false = true := by decide +kernel

/-- Failing: hrozí-li újma jinému účastníkovi, úkony uznat nelze. -/
theorem failing_uznani_ukonu_ujma : uznatUkony true true = false := by decide +kernel

/-- Happy: po marné výzvě a hrozbě průtahů úřad smí ustanovit společného zástupce. -/
theorem happy_ustanoveni_spolecneho_zastupce :
    lzeUstanovitSpolecnehoZastupce true false true = true := by decide +kernel

/-- Failing: bez předchozí výzvy společného zástupce ustanovit nelze. -/
theorem failing_ustanoveni_bez_vyzvy :
    lzeUstanovitSpolecnehoZastupce false false true = false := by decide +kernel

/-- Happy: funkce společného zástupce ustanoveného 1. 12. 2026 trvá 14. 12. a zaniká 15. 12.,
kdy účastníci oznámí svého zmocněnce. -/
theorem happy_funkce_zanika_oznamenim :
    funkceZastupceTrva (den 2026 12 1) (some (den 2026 12 15)) (den 2026 12 14) = true ∧
    funkceZastupceTrva (den 2026 12 1) (some (den 2026 12 15)) (den 2026 12 15) = false := by
  decide +kernel

/-- Failing: bez upozornění ve výzvě úřad doručovat uložením u sebe nesmí. -/
theorem failing_ulozeni_bez_upozorneni : doruceniUlozenim false none (den 2026 12 20) = false := by
  decide +kernel

/-- Failing (sviňárna): výzva z 1. 12. 2026 měla patnáctidenní lhůtu do 16. 12. Úřad
společného zástupce nikdy neustanoví, a tak smí ještě 16. 12. 2027, rok po lhůtě, doručovat
uložením u sebe, aniž by se to účastníci dozvěděli. -/
theorem failing_ulozeni_bez_casoveho_omezeni :
    Pravo.Spravni.Kroky.konecDny (den 2026 12 1) 15 + 365 ≤ den 2027 12 16 ∧
    doruceniUlozenim true none (den 2027 12 16) = true := by
  decide +kernel

end Pravo.Spravni.Kus06b
