import Pravo.Spravni.Kroky

-- Kus 15 správního řádu (500/2004 Sb.): § 88 až § 93, předání spisu, přezkum a rozhodnutí
-- odvolacího orgánu, zpětvzetí a vzdání se odvolání. Dny jsou pořadová čísla z Kalendar.lean.

namespace Pravo.Spravni.Kus15
open Pravo.Spravni

/-- Co udělá odvolací orgán s odvoláním, které prvoinstanční úřad předal jako opožděné nebo nepřípustné. -/
inductive Postup92 where
  /-- § 92 odst. 1: odvolání zamítne. -/
  | zamitnout
  /-- § 92 odst. 2: věc vrátí úřadu prvního stupně. -/
  | vratitPrvnimuStupni
deriving DecidableEq, Repr

namespace Kroky

/-- § 88 odst. 1: poslední den pro předání spisu, třicet dnů od doručení odvolání, u opožděného
nebo nepřípustného odvolání deset dnů. Konec lhůty se posouvá na pracovní den podle § 40. -/
def lhutaPredani (doruceniOdvolani : Nat) (opozdeneNeboNepripustne : Bool) : Nat :=
  Pravo.Spravni.Kroky.konecDny doruceniOdvolani (if opozdeneNeboNepripustne then 10 else 30)

/-- § 88 odst. 1: úřad prvního stupně předal spis včas. -/
def vcasPredani (doruceniOdvolani : Nat) (opozdeneNeboNepripustne : Bool) (predani : Nat) : Bool :=
  predani ≤ lhutaPredani doruceniOdvolani opozdeneNeboNepripustne

/-- § 88 odst. 2: úřad prvního stupně řízení zastaví, když nastal důvod zastavení a rozhodnutí
o odvolání nemůže mít význam pro náhradu škody. Jiná výjimka tu není. -/
def zastavitPredPredanim (duvodZastaveni vyznamProSkodu : Bool) : Bool :=
  duvodZastaveni && !vyznamProSkodu

/-- § 90 odst. 4: odvolací orgán zruší rozhodnutí a řízení zastaví, když nastala skutečnost pro
zastavení, ledaže jiné rozhodnutí může mít význam pro náhradu škody nebo pro právní nástupce. -/
def zastavitOdvolacim (duvodZastaveni vyznamProSkodu vyznamProNastupce : Bool) : Bool :=
  duvodZastaveni && !(vyznamProSkodu || vyznamProNastupce)

/-- § 90 odst. 6: odvolací orgán rozhodne v lhůtě podle § 71, která běží ode dne předání spisu.
Délku lhůty podle § 71 kus neobsahuje, proto je to parametr `dny71`. -/
def vcasOdvolaciRozhodnuti (predaniSpisu dny71 vydani : Nat) : Bool :=
  vydani ≤ Pravo.Spravni.Kroky.konecDny predaniSpisu dny71

/-- § 90 odst. 1 písm. c): změna rozhodnutí není možná, když by účastníkovi s ukládanou povinností
hrozila ztráta možnosti odvolat se, ani u rozhodnutí samosprávy v samostatné působnosti. -/
def lzeZmenit (hroziZtrataOdvolani samostatnaPusobnost : Bool) : Bool :=
  !hroziZtrataOdvolani && !samostatnaPusobnost

/-- § 90 odst. 3: změna v neprospěch odvolatele je možná jen při odvolání jiného účastníka
s neshodnými zájmy nebo při rozporu s předpisy či jiným veřejným zájmem. -/
def lzeZhorsit (odvolalJinyNeshodny rozporSPredpisyNeboZajmem : Bool) : Bool :=
  odvolalJinyNeshodny || rozporSPredpisyNeboZajmem

/-- § 91 odst. 1: rozhodnutí odvolacího orgánu je v právní moci dnem, kdy bylo oznámeno
poslednímu z odvolatelů a účastníků podle § 27 odst. 1. -/
def pravniMocOdvolaci : List Nat → Option Nat
  | [] => none
  | d :: t => some (t.foldl max d)

/-- § 91 odst. 3 věta poslední: odvolání lze vzít zpět nejpozději do vydání rozhodnutí. Zda
„do vydání" zahrnuje i den vydání, text nerozhoduje, proto je to parametr `vcetneDne`. -/
def zpetvzetiVcas (vcetneDne : Bool) (vydani zpetvzeti : Nat) : Bool :=
  if vcetneDne then zpetvzeti ≤ vydani else zpetvzeti < vydani

/-- § 91 odst. 3 věta první a druhá: den zastavení odvolacího řízení. Seznam obsahuje pro každého
odvolatele den zpětvzetí nebo `none`. Při čtení `kazdyZastavi` stačí první věta a řízení zastaví
první zpětvzetí, jinak rozhoduje druhá věta a zastaví ho až zpětvzetí posledního z odvolatelů. -/
def zastaveniOdvolacihoRizeni (kazdyZastavi : Bool) (zpetvzeti : List (Option Nat)) : Option Nat :=
  match zpetvzeti.filterMap id with
  | [] => none
  | d :: t =>
    if kazdyZastavi then some (t.foldl min d)
    else if t.length + 1 == zpetvzeti.length then some (t.foldl max d) else none

/-- § 91 odst. 3 věta třetí: napadené rozhodnutí nabývá právní moci dnem následujícím po zastavení. -/
def pravniMocPoZpetvzeti (kazdyZastavi : Bool) (zpetvzeti : List (Option Nat)) : Option Nat :=
  (zastaveniOdvolacihoRizeni kazdyZastavi zpetvzeti).map (· + 1)

/-- § 91 odst. 4: když se všichni účastníci vzdali odvolání, rozhodnutí nabývá právní moci den
po posledním vzdání. -/
def pravniMocVzdani : List Nat → Option Nat
  | [] => none
  | d :: t => some (t.foldl max d + 1)

/-- § 92: opožděné nebo nepřípustné odvolání odvolací orgán zamítne, včasné a přípustné vrátí
úřadu prvního stupně. Včasnost se počítá podle § 83 odst. 1. -/
def postup92 (vydani oznameni podani : Nat) (pripustne : Bool) : Postup92 :=
  if pripustne && Pravo.Spravni.Kroky.vcasOdvolani vydani oznameni podani then .vratitPrvnimuStupni
  else .zamitnout

end Kroky

open Kroky

/-- Happy: odvolání doručeno v úterý 1. 12. 2026, spis předán ve středu 30. 12. je v lhůtě. -/
theorem happy_predani_do_30_dnu :
    vcasPredani (den 2026 12 1) false (den 2026 12 30) = true := by decide +kernel

/-- Failing: spis předaný v pondělí 4. 1. 2027 je po lhůtě, ta skončila ve čtvrtek 31. 12. -/
theorem failing_predani_po_lhute :
    vcasPredani (den 2026 12 1) false (den 2027 1 4) = false := by decide +kernel

/-- Happy: u opožděného odvolání desátý den je pátek 11. 12. a předání ten den je včas. -/
theorem happy_predani_opozdeneho_10_dnu :
    vcasPredani (den 2026 12 1) true (den 2026 12 11) = true := by decide +kernel

/-- Failing: u opožděného odvolání je předání v pondělí 14. 12. po lhůtě. -/
theorem failing_predani_opozdeneho_po_lhute :
    vcasPredani (den 2026 12 1) true (den 2026 12 14) = false := by decide +kernel

/-- Happy: spis předán 4. 1. 2027, odvolací orgán rozhodne 1. 2. v třicetidenní lhůtě. -/
theorem happy_odvolaci_rozhodnuti_vcas :
    vcasOdvolaciRozhodnuti (den 2027 1 4) 30 (den 2027 2 1) = true := by decide +kernel

/-- Failing: rozhodnutí 4. 2. 2027 je po třicetidenní lhůtě od předání 4. 1. -/
theorem failing_odvolaci_rozhodnuti_pozde :
    vcasOdvolaciRozhodnuti (den 2027 1 4) 30 (den 2027 2 4) = false := by decide +kernel

/-- Failing: odvolání doručeno 1. 12. 2026, úřad předá spis až 1. 6. 2027, pět měsíců po lhůtě.
Odvolací orgán přesto rozhodne 25. 6. 2027 včas, protože jeho lhůta běží až od předání.
Průtah úřadu prvního stupně se celý přenese na odvolatele. -/
theorem failing_pozdni_predani_prodlouzi_cekani :
    vcasPredani (den 2026 12 1) false (den 2027 6 1) = false ∧
    vcasOdvolaciRozhodnuti (den 2027 6 1) 30 (den 2027 6 25) = true := by decide +kernel

/-- Výklad: stejný důvod zastavení, rozhodnutí o odvolání má význam jen pro právní nástupce.
Před předáním spisu úřad prvního stupně řízení zastaví, po předání odvolací orgán nezastaví. -/
theorem vyklad_nastupci_podle_chvile_predani :
    zastavitPredPredanim true false = true ∧ zastavitOdvolacim true false true = false := by
  decide +kernel

/-- Happy: změna rozhodnutí je možná, když nehrozí ztráta odvolání a nejde o samosprávu. -/
theorem happy_zmena_mozna : lzeZmenit false false = true := by decide +kernel

/-- Failing: změnu nelze provést, když by účastníkovi hrozila ztráta možnosti odvolat se. -/
theorem failing_zmena_ztrata_odvolani : lzeZmenit true false = false := by decide +kernel

/-- Happy: odvolal jen jeden účastník a rozhodnutí je v souladu s předpisy, zhoršit ho nelze. -/
theorem happy_zakaz_zhorseni : lzeZhorsit false false = false := by decide +kernel

/-- Happy: oznámeno 3. 12. a 7. 12. 2026, právní moc nastává 7. 12. -/
theorem happy_pravni_moc_odvolaciho :
    pravniMocOdvolaci [den 2026 12 3, den 2026 12 7] = some (den 2026 12 7) := by decide +kernel

/-- Failing: zpětvzetí den po vydání rozhodnutí už nejde. -/
theorem failing_zpetvzeti_po_vydani :
    zpetvzetiVcas true (den 2026 12 10) (den 2026 12 11) = false := by decide +kernel

/-- Výklad: zpětvzetí v den vydání rozhodnutí je podle jednoho čtení včas a podle druhého ne. -/
theorem vyklad_zpetvzeti_v_den_vydani :
    zpetvzetiVcas true (den 2026 12 10) (den 2026 12 10) = true ∧
    zpetvzetiVcas false (den 2026 12 10) (den 2026 12 10) = false := by decide +kernel

/-- Happy: oba odvolatelé vzali odvolání zpět 1. 12. a 3. 12. 2026, právní moc 4. 12. -/
theorem happy_pravni_moc_po_zpetvzeti_vsech :
    pravniMocPoZpetvzeti false [some (den 2026 12 1), some (den 2026 12 3)] = some (den 2026 12 4) := by
  decide +kernel

/-- Výklad: ze dvou odvolatelů vzal odvolání zpět jen jeden. Podle první věty je řízení zastaveno
a rozhodnutí je 2. 12. v právní moci, podle druhé věty řízení běží dál. -/
theorem vyklad_zpetvzeti_jednoho_ze_dvou :
    pravniMocPoZpetvzeti true [some (den 2026 12 1), none] = some (den 2026 12 2) ∧
    pravniMocPoZpetvzeti false [some (den 2026 12 1), none] = none := by decide +kernel

/-- Happy: účastníci se vzdali odvolání 1. 12. a 3. 12. 2026, právní moc 4. 12. -/
theorem happy_vzdani_vsech :
    pravniMocVzdani [den 2026 12 1, den 2026 12 3] = some (den 2026 12 4) := by decide +kernel

/-- Happy: odvolání podané patnáctý den je včas, odvolací orgán věc vrátí prvnímu stupni. -/
theorem happy_92_vcasne_vratit :
    postup92 (den 2026 11 30) (den 2026 12 1) (den 2026 12 16) true = .vratitPrvnimuStupni := by
  decide +kernel

/-- Failing: odvolání podané šestnáctý den odvolací orgán zamítne. -/
theorem failing_92_opozdene_zamitnout :
    postup92 (den 2026 11 30) (den 2026 12 1) (den 2026 12 17) true = .zamitnout := by
  decide +kernel

/-- Výklad: odvolání doručeno 1. 12. 2026, odvolací orgán věc vrátí 15. 1. 2027. Třicetidenní
lhůta pro předání spisu počítaná od doručení odvolání už v tu chvíli uplynula a jiná lhůta
pro nové předání v textu není. -/
theorem vyklad_vraceni_bez_lhuty :
    vcasPredani (den 2026 12 1) false (den 2027 1 15) = false := by decide +kernel

end Pravo.Spravni.Kus15
