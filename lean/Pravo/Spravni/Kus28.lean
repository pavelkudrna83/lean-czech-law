import Pravo.Spravni.Kroky

-- Část pátá správního řádu (500/2004 Sb.), § 160 až 164: veřejnoprávní smlouvy.
-- Každá definice v jmenném prostoru Kroky odpovídá jednomu step.. v popisu kusu.
-- Dny jsou pořadová čísla z Kalendar.lean.

namespace Pravo.Spravni.Kus28
open Pravo.Spravni

/-- Předmět smlouvy mezi osobami podle § 160 odst. 1. -/
inductive Predmet where
  /-- Výkon státní správy (§ 160 odst. 5). -/
  | vykonStatniSpravy
  /-- Úkoly ze samostatné působnosti územních samosprávných celků (§ 160 odst. 6). -/
  | samostatnaPusobnost
  /-- Jiné plnění úkolů ve veřejné správě (§ 160 odst. 1). -/
  | jine
deriving DecidableEq, Repr

/-- Kdo rozhoduje spor z dohody podle § 160 odst. 3 a 4. -/
inductive Resitel where
  /-- Správní orgán nejblíže společně nadřízený oběma stranám. -/
  | spolecneNadrizeny
  /-- Ústřední správní úřady nadřízené stranám, v dohodě. -/
  | ustredniUradyVDohode
deriving DecidableEq, Repr

/-- Dva výklady dne uzavření smlouvy, k níž je třeba souhlasu správního orgánu (§ 164 odst. 3). -/
inductive Vyklad where
  /-- Doslovně: uzavřena dnem právní moci souhlasu, i kdyby podpisy ještě chyběly. -/
  | doslovny
  /-- Uzavřena až tehdy, kdy je splněno obojí: podpisy podle odst. 2 a právní moc souhlasu. -/
  | pozdejsi
deriving DecidableEq, Repr

namespace Kroky

/-- § 160 odst. 1, 5 a 6: osoby vykonávající veřejnou správu smějí smlouvu uzavřít. Smlouva o výkonu
státní správy jen podle zvláštního zákona a se souhlasem nadřízeného, smlouva územních celků
o samostatné působnosti jen podle zvláštního zákona. -/
def smiUzavrit (p : Predmet) (vykonavaVerejnouSpravu zvlastniZakon souhlasNadrizeneho : Bool) : Bool :=
  vykonavaVerejnouSpravu &&
    (match p with
     | .vykonStatniSpravy => zvlastniZakon && souhlasNadrizeneho
     | .samostatnaPusobnost => zvlastniZakon
     | .jine => true)

/-- § 160 odst. 4: spor z dohody organizačních složek státu řeší společně nadřízený správní orgán,
jinak ústřední správní úřady nadřízené stranám. Když strana nemá nadřízený ústřední správní úřad,
text nikoho neurčuje. -/
def resitelSporu (maSpolecneNadrizeny obeStranyMajiNadrizenyUstredni : Bool) : Option Resitel :=
  if maSpolecneNadrizeny then some .spolecneNadrizeny
  else if obeStranyMajiNadrizenyUstredni then some .ustredniUradyVDohode
  else none

/-- § 161 odst. 1: smlouvu s budoucím účastníkem namísto rozhodnutí lze uzavřít, jen stanoví-li
tak zvláštní zákon. -/
def smiNahraditRozhodnuti (zvlastniZakon : Bool) : Bool := zvlastniZakon

/-- § 161 odst. 1: smlouva je účinná, jen když je uzavřena a souhlasí všichni ostatní, kdo by byli
účastníky podle § 27 odst. 2 nebo 3. -/
def ucinna161 (uzavrena souhlasOstatnich : Bool) : Bool := uzavrena && souhlasOstatnich

/-- § 161 odst. 2: po uzavření smlouvy správní orgán řízení usnesením zastaví. Na účinnost
smlouvy text nečeká. -/
def zastavitRizeni (uzavrena : Bool) : Bool := uzavrena

/-- § 162 odst. 1 a 2: smlouvu mezi účastníky lze uzavřít, nevylučuje-li to povaha věci ani
zvláštní zákon, a se souhlasem správního orgánu. Přistoupení orgánu ke smlouvě je souhlas. -/
def souhlas162 (povahaVylucuje zakonVylucuje souhlasVydan pristoupil : Bool) : Bool :=
  !povahaVylucuje && !zakonVylucuje && (souhlasVydan || pristoupil)

/-- § 163 odst. 2: zrušení návrhu působí, jen když dojde nejpozději současně s návrhem. -/
def zruseniUcinne (doselNavrh doseloZruseni : Nat) : Bool := doseloZruseni ≤ doselNavrh

/-- § 163 odst. 3: návrh trvá v den `t`, pokud už působí, neuplynula lhůta pro přijetí (určená,
nebo přiměřená doba podle písm. b) a odmítnutí ještě nedošlo navrhovateli. -/
def navrhTrva (dosel konecLhuty : Nat) (odmitnuti : Option Nat) (t : Nat) : Bool :=
  dosel ≤ t && t ≤ konecLhuty &&
    (match odmitnuti with
     | some o => t < o
     | none => true)

/-- § 164 odst. 2: při současné přítomnosti je smlouva uzavřena podpisem poslední strany, jinak
dnem, kdy podepsaný návrh dojde navrhovateli. -/
def denUzavreni (pritomni : Bool) (posledniPodpis doselNavrhovateli : Nat) : Nat :=
  if pritomni then posledniPodpis else doselNavrhovateli

/-- § 164 odst. 3: když je třeba souhlasu správního orgánu, je smlouva uzavřena dnem právní moci
souhlasu. Souhlas daný přistoupením (§ 162 odst. 2) právní moc nemá, pak den uzavření chybí.
Jak se den určí, když souhlas nabude právní moci dřív než podpisy, záleží na výkladu. -/
def denUzavreniSeSouhlasem (v : Vyklad) (podpisy : Nat) (pravniMocSouhlasu : Option Nat) : Option Nat :=
  match pravniMocSouhlasu with
  | none => none
  | some pm =>
    match v with
    | .doslovny => some pm
    | .pozdejsi => some (max podpisy pm)

/-- § 164 odst. 4: překlad smlouvy v jazyce národnostní menšiny platí správní orgán, když ho sám
vyžaduje a jsou splněny podmínky § 16 odst. 4. -/
def prekladPlatiOrgan (organVyzaduje jazykMensiny podminky16 : Bool) : Bool :=
  organVyzaduje && jazykMensiny && podminky16

end Kroky

open Kroky

/-- Happy: kraj a obec svěří výkon státní správy smlouvou, zvláštní zákon to dovoluje a nadřízený
souhlasí. -/
theorem happy_smlouva_o_vykonu_statni_spravy :
    smiUzavrit .vykonStatniSpravy true true true = true := by decide +kernel

/-- Failing: bez souhlasu nadřízeného správního orgánu smlouvu o výkonu státní správy uzavřít nelze. -/
theorem failing_vykon_bez_souhlasu_nadrizeneho :
    smiUzavrit .vykonStatniSpravy true true false = false := by decide +kernel

/-- Failing: obce bez zvláštního zákona smlouvu o samostatné působnosti uzavřít nemohou. -/
theorem failing_samosprava_bez_zakona :
    smiUzavrit .samostatnaPusobnost true false false = false := by decide +kernel

/-- Happy: dvě složky jednoho ministerstva mají společně nadřízený orgán, ten rozhodne spor. -/
theorem happy_spor_resi_spolecne_nadrizeny :
    resitelSporu true true = some .spolecneNadrizeny := by decide +kernel

/-- Vyklad: dohoda ministerstva s orgánem mimo soustavu správních orgánů nemá nikoho, kdo by spor
rozhodl. -/
theorem vyklad_spor_bez_resitele :
    resitelSporu false false = none := by decide +kernel

/-- Failing: § 161 odst. 1 a 2. Smlouva je uzavřena, řízení se zastaví, soused jako účastník podle
§ 27 odst. 2 souhlas odmítne. Smlouva neplatí a řízení, které by skončilo rozhodnutím, už neběží. -/
theorem failing_rizeni_zastaveno_smlouva_neucinna :
    (zastavitRizeni true, ucinna161 true false) = (true, false) := by decide +kernel

/-- Happy: všichni ostatní souhlasí, smlouva je účinná a řízení se zastaví oprávněně. -/
theorem happy_smlouva_misto_rozhodnuti :
    (smiNahraditRozhodnuti true, zastavitRizeni true, ucinna161 true true) = (true, true, true) := by
  decide +kernel

/-- Happy: správní orgán ke smlouvě účastníků přistoupí, souhlas se má za udělený. -/
theorem happy_souhlas_pristoupenim :
    souhlas162 false false false true = true := by decide +kernel

/-- Failing: povaha věci převod práv vylučuje, ani přistoupení orgánu to nezmění. -/
theorem failing_povaha_veci_vylucuje :
    souhlas162 true false false true = false := by decide +kernel

/-- Happy: zrušení došlo 1. 3. 2027 spolu s návrhem, návrh nepůsobí. -/
theorem happy_zruseni_soucasne :
    zruseniUcinne (den 2027 3 1) (den 2027 3 1) = true := by decide +kernel

/-- Failing: zrušení dojde o den později, navrhovatel zůstává vázán. -/
theorem failing_zruseni_pozde :
    zruseniUcinne (den 2027 3 1) (den 2027 3 2) = false := by decide +kernel

/-- Happy: návrh došel 1. 3. 2027, lhůta do 31. 3., přijetí 15. 3. je včas. -/
theorem happy_navrh_trva :
    navrhTrva (den 2027 3 1) (den 2027 3 31) none (den 2027 3 15) = true := by decide +kernel

/-- Failing: odmítnutí došlo 10. 3., 15. 3. už návrh neexistuje. -/
theorem failing_navrh_odmitnut :
    navrhTrva (den 2027 3 1) (den 2027 3 31) (some (den 2027 3 10)) (den 2027 3 15) = false := by
  decide +kernel

/-- Failing: lhůta pro přijetí uplynula 31. 3., přijetí 1. 4. je pozdě. -/
theorem failing_navrh_po_lhute :
    navrhTrva (den 2027 3 1) (den 2027 3 31) none (den 2027 4 1) = false := by decide +kernel

/-- Happy: strany nejsou přítomny, podepsaný návrh dojde navrhovateli 22. 3. 2027. -/
theorem happy_uzavreni_dojitim :
    denUzavreni false (den 2027 3 18) (den 2027 3 22) = den 2027 3 22 := by decide +kernel

/-- Vyklad: souhlas nabude právní moci 1. 2. 2027, poslední podpis dojde 1. 3. Doslovně je smlouva
uzavřena 1. 2., kdy ještě nikdo nepodepsal, podle druhého výkladu až 1. 3. -/
theorem vyklad_souhlas_pred_podpisy :
    (denUzavreniSeSouhlasem .doslovny (den 2027 3 1) (some (den 2027 2 1)),
     denUzavreniSeSouhlasem .pozdejsi (den 2027 3 1) (some (den 2027 2 1)))
      = (some (den 2027 2 1), some (den 2027 3 1)) := by decide +kernel

/-- Vyklad: správní orgán ke smlouvě přistoupil (§ 162 odst. 2), souhlas právní moc nemá. Podle
§ 164 odst. 3 den uzavření není, podle § 164 odst. 2 je to den posledního podpisu 22. 3. 2027. -/
theorem vyklad_pristoupeni_bez_pravni_moci :
    (denUzavreniSeSouhlasem .doslovny (den 2027 3 22) none,
     some (denUzavreni false (den 2027 3 18) (den 2027 3 22)))
      = (none, some (den 2027 3 22)) := by decide +kernel

/-- Happy: orgán si vyžádá překlad smlouvy psané slovensky a podmínky § 16 odst. 4 jsou splněny. -/
theorem happy_preklad_plati_organ :
    prekladPlatiOrgan true true true = true := by decide +kernel

/-- Failing: podmínky § 16 odst. 4 splněny nejsou, překlad platí strana. -/
theorem failing_preklad_plati_strana :
    prekladPlatiOrgan true true false = false := by decide +kernel

end Pravo.Spravni.Kus28
