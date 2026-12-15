import Pravo.Spravni.Kroky

-- Exekuce podle správního řádu (§ 103 až § 112): kdy se exekuce vede, kdo ji vede,
-- vůči komu, v jakých lhůtách a jakým způsobem. Dny jsou pořadová čísla z Kalendar.lean.

namespace Pravo.Spravni.Kus18
open Pravo.Spravni

/-- Kdo vydal exekuční titul v prvním stupni nebo schválil smír. -/
inductive Organ where
  | obecniUrad
  | krajskyUrad
  | jinyOrganUSC
  | organMociVykonne
  | jinyOrgan
deriving DecidableEq, Repr

/-- Kdo exekuci provede. -/
inductive Exekutor where
  | spravceDane
  | titulovyOrgan
  | uradUSC
  | orp
deriving DecidableEq, Repr

/-- Na čí podnět se exekuce nařizuje. -/
inductive Podnet where
  | mocUredni
  | zadostOpravneneho
  | zadostOrganu
deriving DecidableEq, Repr

/-- Povaha nepeněžité povinnosti. -/
inductive Povaha where
  | zastupitelne
  | nezastupitelne
deriving DecidableEq, Repr

/-- Způsob provedení exekuce. -/
inductive Zpusob where
  | nahradniVykon
  | primeVynuceni
  | pokuty
deriving DecidableEq, Repr

/-- Usnesení vydávaná v exekuci. -/
inductive Usneseni where
  | vyzva
  | prikaz
deriving DecidableEq, Repr

/-- Odkud se počítá pětiletá lhůta k nařízení exekuce. -/
inductive Pocatek where
  | puvodniLhuta
  | nahradniLhuta
deriving DecidableEq, Repr

namespace Kroky

/-- § 103 odst. 1 a § 104: exekuce se vede, když je exekuční titul vykonatelný a povinný
povinnost v určené lhůtě dobrovolně nesplnil. -/
def zahajitExekuci (vykonatelny splnil : Bool) : Bool := vykonatelny && !splnil

/-- § 106 odst. 1 a 2: exekuční správní orgán pro peněžitá plnění. -/
def exekutorPenezite (zakonUrcujeTitulovy : Bool) (o : Organ) : Exekutor :=
  if zakonUrcujeTitulovy then .titulovyOrgan else
  match o with
  | .obecniUrad | .krajskyUrad => .titulovyOrgan
  | .jinyOrganUSC => .uradUSC
  | _ => .spravceDane

/-- § 107 odst. 1 a 2: exekuční správní orgán pro nepeněžitá plnění. -/
def exekutorNepenezite : Organ → Exekutor
  | .obecniUrad | .krajskyUrad | .organMociVykonne => .titulovyOrgan
  | .jinyOrganUSC => .uradUSC
  | .jinyOrgan => .orp

/-- § 108 odst. 1 a 2: vůči jinému než povinnému uvedenému v titulu lze exekuci vést, jen když
přechod povinnosti vyplývá ze zákona nebo je prokázán listinou úřadu, soudu nebo notáře. -/
def lzeVymahatVuci (uvedenVTitulu listina zeZakona : Bool) : Bool :=
  uvedenVTitulu || listina || zeZakona

/-- § 108 odst. 4: exekuci lze nařídit nejpozději do pěti let od dne, kdy měla být povinnost
splněna dobrovolně. -/
def vcasNarizeni (splatnost narizeni : Nat) : Bool :=
  narizeni ≤ Pravo.Spravni.Kroky.konecMesice splatnost 60

/-- § 108 odst. 4: exekuci lze provádět nejpozději do deseti let od stejného dne. -/
def vcasProvadeni (splatnost provedeni : Nat) : Bool :=
  provedeni ≤ Pravo.Spravni.Kroky.konecMesice splatnost 120

/-- § 108 odst. 4 ve spojení s § 109: text neříká, zda po exekuční výzvě běží pět let od
původní lhůty, nebo od náhradní lhůty, proto je to parametr `pocatek`. -/
def vcasNarizeniPoVyzve (pocatek : Pocatek) (puvodni : Nat) (nahradni : Option Nat)
    (narizeni : Nat) : Bool :=
  let start := match pocatek, nahradni with
    | .nahradniLhuta, some n => n
    | _, _ => puvodni
  vcasNarizeni start narizeni

/-- § 109 odst. 1: exekuční výzvu lze vydat jen u nepeněžité povinnosti a jen když nehrozí
vážné nebezpečí zmaření účelu exekuce. -/
def lzeVyzvat (nepenezita hroziZmareni : Bool) : Bool := nepenezita && !hroziZmareni

/-- § 109 odst. 3 a § 111 odst. 3: proti exekuční výzvě ani exekučnímu příkazu se nelze odvolat. -/
def lzeOdvolat : Usneseni → Bool
  | .vyzva => false
  | .prikaz => false

/-- § 110: z moci úřední nařizuje exekuci jen příslušný exekuční orgán, jinak na žádost. -/
def lzeNaridit (p : Podnet) (prislusny : Bool) : Bool :=
  match p with
  | .mocUredni => prislusny
  | .zadostOpravneneho => true
  | .zadostOrganu => true

/-- § 112: náhradní výkon jen u zastupitelných plnění, přímé vynucení jen u nezastupitelných,
donucovací pokuty u obou. -/
def pripustnyZpusob : Povaha → Zpusob → Bool
  | .zastupitelne, .nahradniVykon => true
  | .nezastupitelne, .primeVynuceni => true
  | _, .pokuty => true
  | _, _ => false

end Kroky

open Kroky

/-- Happy: vykonatelné rozhodnutí, povinnost nesplněna, exekuce se vede. -/
theorem happy_zahajeni : zahajitExekuci true false = true := by decide +kernel

/-- Failing: povinný splnil včas, exekuce se nevede. -/
theorem failing_splneno : zahajitExekuci true true = false := by decide +kernel

/-- Happy: pokutu uloženou ministerstvem vymáhá obecný správce daně. -/
theorem happy_penezite_spravce_dane :
    exekutorPenezite false .organMociVykonne = .spravceDane := by decide +kernel

/-- Happy: nepeněžitou povinnost od subjektu mimo moc výkonnou vymáhá obec s rozšířenou působností. -/
theorem happy_nepenezite_orp : exekutorNepenezite .jinyOrgan = .orp := by decide +kernel

/-- Failing: proti někomu, kdo není v titulu a přechod nemá doložený listinou ani zákonem, nelze. -/
theorem failing_cizi_osoba : lzeVymahatVuci false false false = false := by decide +kernel

/-- Happy: splatnost 15. 1. 2020, exekuce nařízena 2. 12. 2024, tedy do pěti let. -/
theorem happy_narizeni_do_peti_let :
    vcasNarizeni (den 2020 1 15) (den 2024 12 2) = true := by decide +kernel

/-- Failing: nařízení 3. 2. 2025 je po pěti letech od 15. 1. 2020. -/
theorem failing_narizeni_po_peti_letech :
    vcasNarizeni (den 2020 1 15) (den 2025 2 3) = false := by decide +kernel

/-- Failing: provádět exekuci v roce 2030 po splatnosti 15. 1. 2020 už nelze. -/
theorem failing_provadeni_po_deseti_letech :
    vcasProvadeni (den 2020 1 15) (den 2030 2 1) = false := by decide +kernel

/-- Výklad: původní lhůta 15. 1. 2020, výzva určila náhradní lhůtu do 1. 3. 2021, příkaz vydán
3. 2. 2025. Počítáno od původní lhůty je pozdě, od náhradní lhůty včas. -/
theorem vyklad_pet_let_od_puvodni_lhuty :
    vcasNarizeniPoVyzve .puvodniLhuta (den 2020 1 15) (some (den 2021 3 1)) (den 2025 2 3) = false := by
  decide +kernel

/-- Výklad: stejný případ počítaný od náhradní lhůty vychází jako včasný. -/
theorem vyklad_pet_let_od_nahradni_lhuty :
    vcasNarizeniPoVyzve .nahradniLhuta (den 2020 1 15) (some (den 2021 3 1)) (den 2025 2 3) = true := by
  decide +kernel

/-- Failing: výzvu nelze vydat, hrozí-li zmaření účelu exekuce. -/
theorem failing_vyzva_hrozi_zmareni : lzeVyzvat true true = false := by decide +kernel

/-- Failing: proti exekučnímu příkazu se nelze odvolat. -/
theorem failing_odvolani_prikaz : lzeOdvolat .prikaz = false := by decide +kernel

/-- Failing: nepříslušný orgán nemůže nařídit exekuci z moci úřední. -/
theorem failing_narizeni_neprislusny : lzeNaridit .mocUredni false = false := by decide +kernel

/-- Happy: vyklizení bytu jako nezastupitelné plnění se provede přímým vynucením. -/
theorem happy_prime_vynuceni : pripustnyZpusob .nezastupitelne .primeVynuceni = true := by
  decide +kernel

/-- Failing: náhradní výkon nelze u nezastupitelného plnění. -/
theorem failing_nahradni_vykon_nezastupitelne :
    pripustnyZpusob .nezastupitelne .nahradniVykon = false := by decide +kernel

end Pravo.Spravni.Kus18
