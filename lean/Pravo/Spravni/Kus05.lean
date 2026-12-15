import Pravo.Spravni.Kroky

-- Kus 05 správního řádu (500/2004 Sb.): doručování veřejnou vyhláškou (§ 25), úřední deska
-- (§ 26), účastníci řízení (§ 27 a 28), procesní způsobilost (§ 29) a úkony právnické osoby
-- (§ 30). Každá definice v jmenném prostoru Kroky odpovídá jednomu step.. v popisu kus05.flowbiz.
-- Dny jsou pořadová čísla z Kalendar.lean.

namespace Pravo.Spravni.Kus05
open Pravo.Spravni

/-- Komu se doručuje, z pohledu § 25 odst. 1. -/
inductive Adresat where
  | neznamyPobyt
  /-- Osoba, které se prokazatelně nedaří doručovat. -/
  | nedariSe
  /-- Osoba, která není známa. -/
  | neznama
  /-- Další případ, kdy vyhlášku stanoví zákon. -/
  | stanoviZakon
  /-- Známá osoba se známou adresou, které se dá doručit. -/
  | dosazitelna
deriving DecidableEq, Repr

/-- Kdo doručuje veřejnou vyhláškou podle § 25 odst. 2 a 5. -/
inductive Puvodce where
  | spravniOrgan
  /-- Fyzická osoba vykonávající působnost v oblasti veřejné správy. -/
  | fyzickaOsoba
deriving DecidableEq, Repr

/-- Na čí úřední desce se vyhláška vyvěsí. -/
inductive Deska where
  | vlastni
  | obecnihoUradu
deriving DecidableEq, Repr

/-- Kdo zveřejňuje obsah úřední desky dálkově podle § 26 odst. 1, 3 a 4. -/
inductive Zverejnovatel where
  | samOrgan
  /-- Obec s rozšířenou působností na základě veřejnoprávní smlouvy. -/
  | orpSmlouvou
  /-- U obecního úřadu se postupuje podle zvláštního zákona. -/
  | zvlastniZakon
  /-- Nadřízený orgán sám nebo jím pověřený podřízený orgán. -/
  | nadrizeny
deriving DecidableEq, Repr

/-- Druh řízení podle § 27 odst. 1. -/
inductive Rizeni where
  | oZadosti
  | zMociUradni
deriving DecidableEq, Repr

/-- Jak se věc osoby týká. -/
inductive Vztah where
  | zadatel
  /-- Pro společenství práv nebo povinností se na ni rozhodnutí musí vztahovat. -/
  | spolecenstvi
  /-- Rozhodnutí jí má založit, změnit nebo zrušit právo či povinnost, nebo je deklarovat. -/
  | zakladaPravo
  /-- Rozhodnutím může být přímo dotčena ve svých právech nebo povinnostech. -/
  | primoDotcena
  /-- Účastenství stanoví zvláštní zákon, `pravo` říká, zda jí rozhodnutí zakládá právo či povinnost. -/
  | zvlastniZakon (pravo : Bool)
  | nedotcena
deriving DecidableEq, Repr

/-- Postavení účastníka podle § 27. -/
inductive Postaveni where
  | odst1
  | odst2
  | neniUcastnik
deriving DecidableEq, Repr

/-- Způsobilost k právním úkonům fyzické osoby podle § 29 odst. 1 a 2. -/
inductive Zpusobilost where
  | plna
  | omezena
  | zbavena
deriving DecidableEq, Repr

namespace Kroky

/-- § 25 odst. 1: veřejnou vyhláškou se doručuje osobám neznámého pobytu nebo sídla, osobám, jimž
se prokazatelně nedaří doručovat, osobám neznámým a v dalších případech podle zákona. -/
def verejnouVyhlaskou : Adresat → Bool
  | .dosazitelna => false
  | _ => true

/-- § 25 odst. 2 a 5: správní orgán vyvěšuje na své úřední desce, fyzická osoba vykonávající
působnost na úřední desce obecního úřadu v místě výkonu působnosti. -/
def deskaVyhlasky : Puvodce → Deska
  | .spravniOrgan => .vlastni
  | .fyzickaOsoba => .obecnihoUradu

/-- § 25 odst. 2 věta třetí: písemnost se považuje za doručenou patnáctým dnem po vyvěšení. Zda
se i tento den posouvá podle § 40 odst. 1 písm. c), text nerozhoduje, proto je to parametr `posun`. -/
def fikceVyhlasky (posun : Bool) (vyveseni : Nat) : Nat :=
  if posun then Kroky.konecDny vyveseni 15 else vyveseni + 15

/-- § 25 odst. 2: doručeno je patnáctým dnem po vyvěšení, jen když v téže lhůtě proběhlo i
zveřejnění umožňující dálkový přístup. Bez něj text den doručení neurčuje, výsledek je `none`. -/
def denDoruceniVyhlaskou (posun : Bool) (vyveseni : Nat) (dalkove : Option Nat) : Option Nat :=
  match dalkove with
  | some e => if e ≤ fikceVyhlasky posun vyveseni then some (fikceVyhlasky posun vyveseni) else none
  | none => none

/-- § 25 odst. 2: kolik dní před doručením měl adresát písemnost dálkově k dispozici. -/
def dnyDalkovehoPristupu (doruceni dalkove : Nat) : Nat := doruceni - dalkove

/-- § 25 odst. 3: doručující orgán zašle písemnost obecním úřadům nejpozději v den vyvěšení. -/
def zaslanoObcimVcas (vyveseni zaslano : Nat) : Bool := zaslano ≤ vyveseni

/-- § 25 odst. 3 a § 26 odst. 4: písemnost visí na úřední desce nejméně 15 dnů. -/
def visiDostatecne (vyveseni sejmuti : Nat) : Bool := vyveseni + 15 ≤ sejmuti

/-- § 25 odst. 3 věta druhá: dnem vyvěšení je den vyvěšení u doručujícího orgánu, vyvěšení na
deskách obcí den doručení neovlivní. Vrací, kolik dní před doručením visela písemnost u obce. -/
def dnyNaDesceObce (posun : Bool) (vyveseniOrgan vyveseniObec : Nat) : Nat :=
  fikceVyhlasky posun vyveseniOrgan - vyveseniObec

/-- § 25 odst. 4: týká-li se vyhláška práv národnostní menšiny a ve správním obvodu je zřízen
výbor pro národnostní menšiny, uveřejní se i v jazyce menšiny. -/
def vJazyceMensiny (tykaSeMensiny vyborZrizen : Bool) : Bool := tykaSeMensiny && vyborZrizen

/-- § 26 odst. 1 a 2: úřední desku zřizuje každý správní orgán, fyzická osoba jen tehdy, když
působnost vykonává v souvislosti s předmětem podnikání. -/
def zrizujeDesku (fyzickaOsoba podnikaniSouvisi : Bool) : Bool :=
  !fyzickaOsoba || podnikaniSouvisi

/-- § 26 odst. 1, 3 a 4: kdo zajistí dálkové zveřejnění obsahu úřední desky. -/
def kdoZverejnuje (schopen smlouva obecniUrad : Bool) : Zverejnovatel :=
  if schopen then .samOrgan
  else if smlouva then .orpSmlouvou
  else if obecniUrad then .zvlastniZakon
  else .nadrizeny

/-- § 27 odst. 1 až 3: postavení osoby v řízení. -/
def ucastnik : Rizeni → Vztah → Postaveni
  | .oZadosti, .zadatel => .odst1
  | .oZadosti, .spolecenstvi => .odst1
  | .zMociUradni, .zakladaPravo => .odst1
  | .oZadosti, .zakladaPravo => .odst2
  | _, .primoDotcena => .odst2
  | _, .zvlastniZakon true => .odst1
  | _, .zvlastniZakon false => .odst2
  | _, _ => .neniUcastnik

/-- § 28 odst. 1: v pochybnostech se za účastníka považuje i ten, kdo to tvrdí, dokud se
neprokáže opak. -/
def povazovanZaUcastnika (tvrdi prokazanOpak : Bool) : Bool := tvrdi && !prokazanOpak

/-- § 28 odst. 2: kdo uspěl s odvoláním proti usnesení, že není účastníkem, smí zmeškaný úkon
učinit do 15 dnů od oznámení rozhodnutí o odvolání. -/
def vcasDodatecnyUkon (odvolaniVyhoveno : Bool) (oznameni podani : Nat) : Bool :=
  odvolaniVyhoveno && decide (podani ≤ Kroky.konecDny oznameni 15)

/-- § 29 odst. 1 a 2: procesní způsobilost podle způsobilosti k právním úkonům, při omezení
ji osoba nemá v rozsahu omezení. -/
def procesneZpusobily (z : Zpusobilost) (ukonVRozsahuOmezeni : Bool) : Bool :=
  match z with
  | .plna => true
  | .omezena => !ukonVRozsahuOmezeni
  | .zbavena => false

/-- § 29 odst. 5: úkony ve společných věcech činí účastníci společně, jinak jen podle zvláštního zákona. -/
def spolecnyUkon (pocetUcastniku pocetPodepsanych : Nat) (vyjimkaZakona : Bool) : Bool :=
  vyjimkaZakona || pocetPodepsanych == pocetUcastniku

/-- § 30 odst. 2 a 5: v téže věci jedná za právnickou osobu současně jen jedna osoba a každý,
kdo jedná, musí prokázat své oprávnění. -/
def platnyUkonPO (soucasneJednajicich : Nat) (prokazalOpravneni : Bool) : Bool :=
  soucasneJednajicich == 1 && prokazalOpravneni

end Kroky

open Kroky

/-- Happy: osobě neznámého pobytu se doručuje veřejnou vyhláškou. -/
theorem happy_vyhlaska_neznamy_pobyt : verejnouVyhlaskou .neznamyPobyt = true := by decide +kernel

/-- Failing: osobě se známou adresou, které se dá doručit, se vyhláškou nedoručuje. -/
theorem failing_vyhlaska_dosazitelna : verejnouVyhlaskou .dosazitelna = false := by decide +kernel

/-- Happy: fyzická osoba s veřejnou působností vyvěšuje na desce obecního úřadu. -/
theorem happy_fyzicka_osoba_deska_obce : deskaVyhlasky .fyzickaOsoba = .obecnihoUradu := by decide +kernel

/-- Happy: vyvěšeno i zveřejněno dálkově v úterý 1. 12. 2026, doručeno ve středu 16. 12. -/
theorem happy_vyhlaska_patnacty_den :
    denDoruceniVyhlaskou false (den 2026 12 1) (some (den 2026 12 1)) = some (den 2026 12 16) := by
  decide +kernel

/-- Failing: bez zveřejnění umožňujícího dálkový přístup se doručení nezdaří. -/
theorem failing_vyhlaska_bez_dalkoveho_zverejneni :
    denDoruceniVyhlaskou false (den 2026 12 1) none = none := by decide +kernel

/-- Failing: dálkové zveřejnění až po patnáctém dni nestačí, den doručení text neurčuje. -/
theorem failing_vyhlaska_dalkove_pozde :
    denDoruceniVyhlaskou false (den 2026 12 1) (some (den 2026 12 17)) = none := by decide +kernel

/-- Sviňárna: úřad vyvěsí 1. 12. 2026, na internet písemnost dá až 15. 12. Doručeno je stejně
16. 12. a člověk, který sleduje jen internet, měl na seznámení jediný den. -/
theorem svinarna_dalkove_az_ctrnacty_den :
    denDoruceniVyhlaskou false (den 2026 12 1) (some (den 2026 12 15)) = some (den 2026 12 16) ∧
    dnyDalkovehoPristupu (den 2026 12 16) (den 2026 12 15) = 1 := by decide +kernel

/-- Výklad: vyvěšeno v pátek 4. 12. 2026, patnáctý den je sobota 19. 12. Bez posunu je doručeno
v sobotu a odvolání podané v úterý 5. 1. 2027 je pozdě, s posunem na pondělí 21. 12. je včas. -/
theorem vyklad_vyhlaska_patnacty_den_sobota :
    fikceVyhlasky false (den 2026 12 4) = den 2026 12 19 ∧
    fikceVyhlasky true (den 2026 12 4) = den 2026 12 21 ∧
    vcasOdvolani (den 2026 12 1) (fikceVyhlasky false (den 2026 12 4)) (den 2027 1 5) = false ∧
    vcasOdvolani (den 2026 12 1) (fikceVyhlasky true (den 2026 12 4)) (den 2027 1 5) = true := by
  decide +kernel

/-- Happy: doručující orgán zaslal písemnost obcím v den vyvěšení a obec ji nechala viset 15 dnů. -/
theorem happy_obce_zaslano_a_vyveseno :
    zaslanoObcimVcas (den 2026 12 1) (den 2026 12 1) = true ∧
    visiDostatecne (den 2026 12 2) (den 2026 12 17) = true := by decide +kernel

/-- Failing: obec sejmula písemnost po deseti dnech. -/
theorem failing_obec_sejmula_drive :
    visiDostatecne (den 2026 12 2) (den 2026 12 12) = false := by decide +kernel

/-- Sviňárna: doručující orgán vyvěsí 1. 12. 2026, obec v místě, kde lidé žijí, až 14. 12.
Doručeno je 16. 12. a na desce obce visela písemnost před doručením jen dva dny. -/
theorem svinarna_obec_vyvesila_pozde :
    fikceVyhlasky false (den 2026 12 1) = den 2026 12 16 ∧
    dnyNaDesceObce false (den 2026 12 1) (den 2026 12 14) = 2 := by decide +kernel

/-- Happy: vyhláška o právech menšiny v obvodu s výborem pro menšiny se zveřejní i v jejím jazyce. -/
theorem happy_vyhlaska_v_jazyce_mensiny : vJazyceMensiny true true = true := by decide +kernel

/-- Failing: fyzická osoba, jejíž působnost nesouvisí s podnikáním, úřední desku nezřizuje. -/
theorem failing_fyzicka_osoba_bez_desky : zrizujeDesku true false = false := by decide +kernel

/-- Happy: orgán, který neumí zveřejnit dálkově a smlouvu s ORP nemá, zastoupí nadřízený. -/
theorem happy_dalkove_zverejni_nadrizeny :
    kdoZverejnuje false false false = .nadrizeny := by decide +kernel

/-- Happy: žadatel je účastníkem podle § 27 odst. 1. -/
theorem happy_ucastnik_zadatel : ucastnik .oZadosti .zadatel = .odst1 := by decide +kernel

/-- Happy: soused přímo dotčený stavbou je účastníkem podle § 27 odst. 2. -/
theorem happy_ucastnik_primo_dotceny : ucastnik .oZadosti .primoDotcena = .odst2 := by decide +kernel

/-- Failing: osoba, které se rozhodnutí netýká, účastníkem není. -/
theorem failing_ucastnik_nedotceny : ucastnik .zMociUradni .nedotcena = .neniUcastnik := by decide +kernel

/-- Happy: kdo tvrdí, že je účastník, se za něj považuje, dokud se neprokáže opak. -/
theorem happy_tvrzene_ucastenstvi : povazovanZaUcastnika true false = true := by decide +kernel

/-- Happy: odvolání proti vyloučení vyhověno, oznámeno 1. 12. 2026, zmeškaný úkon 16. 12. je včas. -/
theorem happy_dodatecny_ukon :
    vcasDodatecnyUkon true (den 2026 12 1) (den 2026 12 16) = true := by decide +kernel

/-- Failing: zmeškaný úkon o den později už nejde. -/
theorem failing_dodatecny_ukon_pozde :
    vcasDodatecnyUkon true (den 2026 12 1) (den 2026 12 17) = false := by decide +kernel

/-- Failing: osoba s omezenou způsobilostí k právním úkonům nemůže sama činit úkon v rozsahu omezení. -/
theorem failing_omezena_v_rozsahu : procesneZpusobily .omezena true = false := by decide +kernel

/-- Happy: osoba s omezenou způsobilostí k právním úkonům smí sama činit úkon mimo rozsah omezení. -/
theorem happy_omezena_mimo_rozsah : procesneZpusobily .omezena false = true := by decide +kernel

/-- Failing: ve společné věci podepsal jen jeden ze dvou spoluvlastníků. -/
theorem failing_spolecny_ukon_jeden : spolecnyUkon 2 1 false = false := by decide +kernel

/-- Happy: za právnickou osobu jedná jedna osoba, která prokázala oprávnění. -/
theorem happy_ukon_po : platnyUkonPO 1 true = true := by decide +kernel

/-- Failing: za právnickou osobu jednají v téže věci současně dva lidé. -/
theorem failing_ukon_po_dva : platnyUkonPO 2 true = false := by decide +kernel

end Pravo.Spravni.Kus05
