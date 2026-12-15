import Pravo.Spravni.Kroky

-- Kus 13 správního řádu (500/2004 Sb.): doložka právní moci, usnesení, nicotnost a náklady
-- řízení (§ 75 až § 79). Každá definice v Kroky odpovídá jednomu step.. v popisu kus13.flowbiz.

namespace Pravo.Spravni.Kus13
open Pravo.Spravni
open Pravo.Spravni.Kroky (konecDny)

/-- Ustanovení, podle kterých lze usnesení vydat bez předchozího řízení (§ 76 odst. 2). -/
inductive UsneseniDle where
  | p11o2 | p13o4 | p28o1 | p29o1 | p38o5 | p80o4b | p80o4c
  /-- Jakékoli jiné usnesení. -/
  | jine
deriving DecidableEq, Repr

/-- Jak se usnesení dostane k účastníkům (§ 76 odst. 3). -/
inductive ZpusobUsneseni where
  /-- Usnesení se oznamuje podle § 72. -/
  | oznamujeSe
  /-- Zákon stanoví, že se usnesení pouze poznamená do spisu. -/
  | poznamenaSe
deriving DecidableEq, Repr

/-- Důvod nicotnosti podle § 77. -/
inductive DuvodNicotnosti where
  /-- § 77 odst. 1: orgán nebyl věcně příslušný, `nadrizeny` říká, zda šlo o orgán nadřízený příslušnému. -/
  | vecnaNeprislusnost (nadrizeny : Bool)
  /-- § 77 odst. 2: zjevný vnitřní rozpor. -/
  | vnitrniRozpor
  /-- § 77 odst. 2: právní nebo faktická neuskutečnitelnost. -/
  | neuskutecnitelnost
  /-- § 77 odst. 2: jiná vada, pro kterou nejde o rozhodnutí vůbec. -/
  | jinaVada
deriving DecidableEq, Repr

/-- Kdo nicotnost prohlašuje. -/
inductive Prohlasuje where
  | nadrizenyOrgan
  | soud
  /-- Rozhodnutí není nicotné. -/
  | nikdo
deriving DecidableEq, Repr

/-- Rozsah nicotnosti (§ 77 odst. 3). -/
inductive Rozsah where
  | jenCast
  | celeRozhodnuti
deriving DecidableEq, Repr

namespace Kroky

/-- § 76 odst. 2: usnesení podle vyjmenovaných ustanovení lze vydat bez předchozího řízení,
když týž orgán podle ustálené praxe vydal obdobné usnesení za obdobných okolností. -/
def lzeBezRizeni (u : UsneseniDle) (obdobnePodlePraxe : Bool) : Bool :=
  u != .jine && obdobnePodlePraxe

/-- § 76 odst. 2: účinky usnesení vydaného bez předchozího řízení nastávají jeho vydáním.
U ostatních usnesení kus den účinků neurčuje, proto `none`. -/
def ucinkyOd (bezRizeni : Bool) (vydani : Nat) : Option Nat :=
  if bezRizeni then some vydani else none

/-- § 76 odst. 3: poznamenané usnesení nabývá právní moci poznamenáním. Oznamované usnesení
nabývá právní moci, když bylo oznámeno a nelze proti němu podat odvolání. `odvolaniDo` je
poslední den lhůty k odvolání, `none` znamená, že odvolání podat nelze vůbec. -/
def nabyvaPravniMoci (z : ZpusobUsneseni) (poznamenano : Nat) (oznameno : Option Nat)
    (odvolaniDo : Option Nat) : Option Nat :=
  match z with
  | .poznamenaSe => some poznamenano
  | .oznamujeSe =>
    match oznameno, odvolaniDo with
    | none, _ => none
    | some o, none => some o
    | some o, some k => some (max o (k + 1))

/-- § 76 odst. 5: odvolat se může účastník, jemuž se usnesení oznamuje, ledaže se usnesení
jen poznamená do spisu nebo zákon odvolání vylučuje. Odvolání nemá odkladný účinek. -/
def lzeOdvolatUsneseni (z : ZpusobUsneseni) (zakonVylucuje : Bool) : Bool :=
  z == .oznamujeSe && !zakonVylucuje

/-- § 77 odst. 1 a 2: kdo nicotnost prohlašuje. Věcná nepříslušnost nezakládá nicotnost,
vydal-li rozhodnutí orgán nadřízený příslušnému. -/
def kdoProhlasuje : DuvodNicotnosti → Prohlasuje
  | .vecnaNeprislusnost true => .nikdo
  | .vecnaNeprislusnost false => .nadrizenyOrgan
  | _ => .soud

/-- § 78 odst. 3: podnět se dává správnímu orgánu příslušnému k prohlášení nicotnosti.
Vrací, zda takový správní orgán pro daný důvod vůbec existuje. -/
def existujePrislusnyOrgan (d : DuvodNicotnosti) : Bool :=
  kdoProhlasuje d == .nadrizenyOrgan

/-- § 77 odst. 3: nicotná je jen dotčená část, pokud ji lze od zbytku oddělit. -/
def rozsahNicotnosti (oddelitelna : Bool) : Rozsah :=
  if oddelitelna then .jenCast else .celeRozhodnuti

/-- § 78 odst. 1: podnět k prohlášení nicotnosti smí dát účastník, osoba uvedená ve vyhotovení
nebo jejich právní nástupce, který by byl rozhodnutím vázán. -/
def muzeDatPodnet (ucastnik uvedenVRozhodnuti nastupceVazany : Bool) : Bool :=
  ucastnik || uvedenVRozhodnuti || nastupceVazany

/-- § 78 odst. 1: neshledá-li orgán důvody k zahájení řízení, sdělí to podateli do 30 dnů. -/
def sdeleniVcas (podnet sdeleni : Nat) : Bool :=
  sdeleni ≤ konecDny podnet 30

/-- § 79 odst. 4: nárok na náhradu hotových výdajů a ušlého výdělku musí být uplatněn do
8 dnů poté, co náklady vznikly, jinak zaniká. -/
def nahradaVcas (vznik uplatneni : Nat) : Bool :=
  uplatneni ≤ konecDny vznik 8

/-- § 79 odst. 4: den, kdy náklady „vznikly“, u nákladů, které vznikají průběžně od `zacatek`
do `konec`. Text nerozhoduje, zda se počítá po jednotlivých položkách (první položka vznikla
na začátku), nebo až od konce činnosti, proto je to parametr `poPolozkach`. -/
def vznikNakladu (poPolozkach : Bool) (zacatek konec : Nat) : Nat :=
  if poPolozkach then zacatek else konec

/-- § 79 odst. 5: paušální náhradu nákladů orgán uloží účastníkovi, který řízení vyvolal
porušením své právní povinnosti. -/
def ulozitPausal (vyvolalPorusenim : Bool) : Bool := vyvolalPorusenim

end Kroky

open Kroky

/-- Happy: usnesení poznamenané do spisu 1. 12. 2026 je pravomocné týž den. -/
theorem happy_usneseni_poznamenane_pravomocne_hned :
    nabyvaPravniMoci .poznamenaSe (den 2026 12 1) none none = some (den 2026 12 1) := by decide +kernel

/-- Happy: usnesení oznámené 1. 12. 2026, odvolání do středy 16. 12., pravomocné 17. 12. -/
theorem happy_usneseni_pravomocne_po_lhute :
    nabyvaPravniMoci .oznamujeSe 0 (some (den 2026 12 1)) (some (konecDny (den 2026 12 1) 15))
      = some (den 2026 12 17) := by decide +kernel

/-- Failing: usnesení, které se oznamuje, ale oznámeno nebylo, právní moci nenabude. -/
theorem failing_usneseni_neoznamene_bez_pravni_moci :
    nabyvaPravniMoci .oznamujeSe (den 2026 12 1) none none = none := by decide +kernel

/-- Failing: proti usnesení, které se jen poznamená do spisu, se odvolat nelze. -/
theorem failing_odvolani_proti_poznamenanemu :
    lzeOdvolatUsneseni .poznamenaSe false = false := by decide +kernel

/-- Failing: usnesení o účastenství podle § 28 odst. 1 vydané bez řízení 1. 12. 2026 působí
od vydání, ačkoli se ho dotčená osoba dozví až oznámením 14. 12. Odvolání jí může podat,
ale nemá odkladný účinek. -/
theorem failing_usneseni_bez_rizeni_pusobi_pred_oznamenim :
    lzeBezRizeni .p28o1 true = true ∧
    ucinkyOd true (den 2026 12 1) = some (den 2026 12 1) ∧
    den 2026 12 1 < den 2026 12 14 ∧
    lzeOdvolatUsneseni .oznamujeSe false = true := by decide +kernel

/-- Happy: rozhodnutí věcně nepříslušného orgánu prohlásí za nicotné nadřízený orgán. -/
theorem happy_nicotnost_neprislusnost :
    kdoProhlasuje (.vecnaNeprislusnost false) = .nadrizenyOrgan := by decide +kernel

/-- Failing: rozhodl-li orgán nadřízený příslušnému, rozhodnutí nicotné není. -/
theorem failing_nicotnost_rozhodl_nadrizeny :
    kdoProhlasuje (.vecnaNeprislusnost true) = .nikdo := by decide +kernel

/-- Výklad: u vnitřně rozporného rozhodnutí nicotnost vyslovuje soud, správní orgán příslušný
k prohlášení neexistuje, takže podnět podle § 78 odst. 3 nemá komu jít. -/
theorem vyklad_nicotnost_podnet_bez_adresata :
    kdoProhlasuje .vnitrniRozpor = .soud ∧ existujePrislusnyOrgan .vnitrniRozpor = false := by
  decide +kernel

/-- Happy: oddělitelný nicotný výrok padá sám, zbytek rozhodnutí zůstává. -/
theorem happy_nicotnost_jen_cast : rozsahNicotnosti true = .jenCast := by decide +kernel

/-- Happy: podnět smí dát právní nástupce, který by byl rozhodnutím vázán. -/
theorem happy_podnet_nastupce : muzeDatPodnet false false true = true := by decide +kernel

/-- Failing: osoba, která není účastníkem ani uvedena v rozhodnutí, podnět dát nesmí. -/
theorem failing_podnet_cizi_osoba : muzeDatPodnet false false false = false := by decide +kernel

/-- Happy: podnět 1. 12. 2026, sdělení ve čtvrtek 31. 12. je ještě včas. -/
theorem happy_podnet_sdeleni_vcas :
    sdeleniVcas (den 2026 12 1) (den 2026 12 31) = true := by decide +kernel

/-- Failing: sdělení až 4. 1. 2027 je po lhůtě. -/
theorem failing_podnet_sdeleni_pozde :
    sdeleniVcas (den 2026 12 1) (den 2027 1 4) = false := by decide +kernel

/-- Happy: náklady vznikly v úterý 1. 12. 2026, nárok uplatněný ve středu 9. 12. je včas. -/
theorem happy_nahrada_osmy_den :
    nahradaVcas (den 2026 12 1) (den 2026 12 9) = true := by decide +kernel

/-- Happy: náklady z pátku 18. 12. 2026, osmý den je sobota 26. 12., lhůta končí v pondělí 28. 12. -/
theorem happy_nahrada_pres_vanoce :
    nahradaVcas (den 2026 12 18) (den 2026 12 28) = true := by decide +kernel

/-- Failing: svědek měl náklady 1. 12. 2026, o nároku se dozvěděl později a uplatnil ho 10. 12.
Nárok zanikl, i když o něm nevěděl. -/
theorem failing_nahrada_devaty_den_zanika :
    nahradaVcas (den 2026 12 1) (den 2026 12 10) = false := by decide +kernel

/-- Výklad: opatrovník vykonává funkci 1. až 20. 12. 2026 a náhradu uplatní 22. 12. Počítá-li
se vznik po položkách, je nárok za první dny zaniklý. Počítá-li se od konce činnosti, je včas. -/
theorem vyklad_nahrada_prubezne_naklady :
    nahradaVcas (vznikNakladu true (den 2026 12 1) (den 2026 12 20)) (den 2026 12 22) = false ∧
    nahradaVcas (vznikNakladu false (den 2026 12 1) (den 2026 12 20)) (den 2026 12 22) = true := by
  decide +kernel

/-- Happy: kdo řízení vyvolal porušením povinnosti, platí paušální náhradu. -/
theorem happy_pausal_porusitel : ulozitPausal true = true := by decide +kernel

/-- Failing: kdo povinnost neporušil, paušál neplatí. -/
theorem failing_pausal_bez_poruseni : ulozitPausal false = false := by decide +kernel

end Pravo.Spravni.Kus13
