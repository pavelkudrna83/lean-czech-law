import Pravo.Spravni.Kroky

-- Nové řízení a nové rozhodnutí podle § 101 a § 102 správního řádu (500/2004 Sb.). Každá
-- definice v jmenném prostoru Kroky odpovídá jednomu step.. v popisu kus17b.flowbiz.

namespace Pravo.Spravni.Kus17b
open Pravo.Spravni

/-- Důvod nového řízení podle § 101 písm. a) až e). -/
inductive Duvod where
  /-- Písm. a): nezbytné při postupu podle § 41 odst. 6 věty druhé. -/
  | postup41
  /-- Písm. b): vyhovění žádosti, která byla pravomocně zamítnuta. -/
  | vyhoveniZamitnute
  /-- Písm. c): změna doby platnosti, účinnosti nebo lhůty ke splnění, splátky. -/
  | zmenaDoby
  /-- Písm. d): rozhodnutí zrušil jiný orgán veřejné moci podle zvláštního zákona. -/
  | zrusenoJinymOrganem
  /-- Písm. e): stanoví to zvláštní zákon. -/
  | zvlastniZakon
deriving DecidableEq, Repr

/-- Skutečnosti, na kterých závisí, zda je důvod podle § 101 dán. -/
structure Podnet where
  duvod : Duvod
  nezbytne41 : Bool
  zadostZamitnuta : Bool
  budeVyhoveno : Bool
  vazneDuvody : Bool
  zrusenoJinym : Bool
  zvlastniZakonStanovi : Bool
deriving DecidableEq, Repr

/-- Který správní orgán vede nové řízení. -/
inductive Organ where
  | prvniStupen
  | odvolaci
deriving DecidableEq, Repr

/-- Osoba ve vztahu k původnímu a novému řízení. -/
structure Osoba where
  ucastnikPuvodniho : Bool
  pravniNastupce : Bool
  primoDotcen : Bool
  /-- Je účastníkem podle právního stavu a skutkových okolností v době nového řízení. -/
  ucastnikNyni : Bool
deriving DecidableEq, Repr

/-- Dvě čtení § 102 odst. 3 věty druhé: podmínka přímého dotčení se týká jen právního
nástupce, nebo i účastníka původního řízení. -/
inductive Cteni where
  | jenNastupce
  | oba
deriving DecidableEq, Repr

/-- Jak dopadne žádost o nové řízení. -/
inductive Vysledek where
  | zastaveni
  | noveRizeni
deriving DecidableEq, Repr

/-- Co nové rozhodnutí udělá s původním rozhodnutím. -/
inductive Nasledek where
  | zruseni
  | braniUcinkum
deriving DecidableEq, Repr

namespace Kroky

/-- § 101 písm. c): nová lhůta ke splnění jen z vážných důvodů. Prodloužit lze vždy, zkrátit
jen tehdy, když to zákon dovoluje. -/
def lzeZmenitLhutu (vazne zakonDovolujeZkraceni : Bool) (puvodniKonec novyKonec : Nat) : Bool :=
  vazne && (puvodniKonec ≤ novyKonec || zakonDovolujeZkraceni)

/-- § 101: nové řízení lze vést jen z některého z důvodů v písmenech a) až e). -/
def lzeNoveRizeni (p : Podnet) : Bool :=
  match p.duvod with
  | .postup41 => p.nezbytne41
  | .vyhoveniZamitnute => p.zadostZamitnuta && p.budeVyhoveno
  | .zmenaDoby => p.vazneDuvody
  | .zrusenoJinymOrganem => p.zrusenoJinym
  | .zvlastniZakon => p.zvlastniZakonStanovi

/-- § 102 odst. 1: nové řízení vede orgán prvního stupně. Odvolací orgán jen po obnově
z důvodů, které se týkaly výlučně řízení před ním. -/
def prislusnyOrgan (obnova vylucneOdvolaci : Bool) : Organ :=
  if obnova && vylucneOdvolaci then .odvolaci else .prvniStupen

/-- § 102 odst. 3 věta druhá: kdo smí podat žádost o nové řízení podle § 101. Text nerozhoduje,
ke komu se váže podmínka přímého dotčení, proto je čtení parametr. -/
def muzePodatZadost (c : Cteni) (o : Osoba) : Bool :=
  match c with
  | .jenNastupce => o.ucastnikPuvodniho || (o.pravniNastupce && o.primoDotcen)
  | .oba => (o.ucastnikPuvodniho || o.pravniNastupce) && o.primoDotcen

/-- § 102 odst. 2: účastníkem nového řízení je ten, kdo jím je podle stavu v době nového řízení. -/
def jeUcastnikem (o : Osoba) : Bool := o.ucastnikNyni

/-- § 102 odst. 3 a 4: žádost, která nové řízení neodůvodňuje, vede k zastavení usnesením. -/
def vyrizeniZadosti (c : Cteni) (o : Osoba) (p : Podnet) : Vysledek :=
  if muzePodatZadost c o && lzeNoveRizeni p then .noveRizeni else .zastaveni

/-- § 102 odst. 5: pozastavení vykonatelnosti působí nejdříve ode dne zahájení nového řízení. -/
def ucinekPozastaveni (zahajeni pozadovano : Nat) : Nat := max zahajeni pozadovano

/-- § 102 odst. 6 věta druhá: právní názor odvolacího orgánu zavazuje, pokud se změnou
právního stavu nebo skutkových okolností nestal bezpředmětným. -/
def nazorZavazny (zmenaStavu : Bool) : Bool := !zmenaStavu

/-- § 102 odst. 9: rozhodnutí podle § 100 nebo § 101 písm. a) původní rozhodnutí ruší,
v ostatních případech brání jeho vykonatelnosti nebo jiným účinkům. -/
def nasledek (podle100 : Bool) (d : Duvod) : Nasledek :=
  if podle100 || d == .postup41 then .zruseni else .braniUcinkum

end Kroky

open Kroky

/-- Podnět k vyhovění dříve zamítnuté žádosti. -/
def podnetVyhoveni : Podnet :=
  ⟨.vyhoveniZamitnute, false, true, true, false, false, false⟩

/-- Účastník původního řízení, kterého původní rozhodnutí přímo nedotýká. -/
def ucastnikNedotceny : Osoba := ⟨true, false, false, true⟩

/-- Nový soused, který není právním nástupcem, ale rozhodnutí se ho přímo dotýká. -/
def novySoused : Osoba := ⟨false, false, true, true⟩

/-- Happy: lhůtu ke splnění do 31. 1. 2027 lze z vážných důvodů prodloužit do 31. 3. 2027. -/
theorem happy_prodlouzeni_lhuty :
    lzeZmenitLhutu true false (den 2027 1 31) (den 2027 3 31) = true := by decide +kernel

/-- Failing: zkrátit lhůtu z 31. 3. na 31. 1. 2027 nejde, když to zákon nedovoluje. -/
theorem failing_zkraceni_bez_zakona :
    lzeZmenitLhutu true false (den 2027 3 31) (den 2027 1 31) = false := by decide +kernel

/-- Failing: bez vážných důvodů nejde lhůtu ani prodloužit. -/
theorem failing_prodlouzeni_bez_vaznych_duvodu :
    lzeZmenitLhutu false false (den 2027 1 31) (den 2027 3 31) = false := by decide +kernel

/-- Happy: dříve zamítnutá žádost, které bude vyhověno, je důvodem nového řízení. -/
theorem happy_vyhoveni_zamitnute :
    vyrizeniZadosti .jenNastupce ⟨true, false, true, true⟩ podnetVyhoveni = .noveRizeni := by
  decide +kernel

/-- Failing: když by novým rozhodnutím vyhověno nebylo, řízení se zastaví. -/
theorem failing_zadost_bez_duvodu :
    vyrizeniZadosti .jenNastupce ⟨true, false, true, true⟩
      { podnetVyhoveni with budeVyhoveno := false } = .zastaveni := by decide +kernel

/-- Happy: nové řízení podle § 101 vede orgán prvního stupně. -/
theorem happy_prislusnost_prvni_stupen : prislusnyOrgan false true = .prvniStupen := by
  decide +kernel

/-- Happy: požadavek na pozastavení od 1. 2. 2027 v řízení zahájeném 15. 2. 2027 působí od 15. 2. -/
theorem happy_pozastaveni_od_zahajeni :
    ucinekPozastaveni (den 2027 2 15) (den 2027 2 1) = den 2027 2 15 := by decide +kernel

/-- Happy: nové rozhodnutí podle písm. a) původní ruší, podle písm. c) jen brání jeho účinkům. -/
theorem happy_nasledek :
    nasledek false .postup41 = .zruseni ∧ nasledek false .zmenaDoby = .braniUcinkum := by
  decide +kernel

/-- Výklad: účastník původního řízení, kterého rozhodnutí přímo nedotýká, žádost podat smí,
nebo nesmí, podle toho, ke komu se váže podmínka přímého dotčení. -/
theorem vyklad_dotceni_ucastnika :
    vyrizeniZadosti .jenNastupce ucastnikNedotceny podnetVyhoveni = .noveRizeni ∧
    vyrizeniZadosti .oba ucastnikNedotceny podnetVyhoveni = .zastaveni := by decide +kernel

/-- Failing: nový soused je v novém řízení účastníkem, ale o nové řízení požádat nesmí
v žádném čtení, protože nebyl účastníkem původního řízení ani právním nástupcem. -/
theorem failing_novy_ucastnik_nemuze_zadat :
    jeUcastnikem novySoused = true ∧
    muzePodatZadost .jenNastupce novySoused = false ∧
    muzePodatZadost .oba novySoused = false := by decide +kernel

end Pravo.Spravni.Kus17b
