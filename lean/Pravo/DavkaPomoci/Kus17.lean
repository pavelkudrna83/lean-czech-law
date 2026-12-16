import Pravo.Spravni.Kroky

-- Kus 17 zákona 151/2025 Sb.: neodůvodnitelná zátěž systému (§ 68, 69), orgány a pošta
-- (§ 70, 71), kontrola (§ 72), podání a zahájení řízení (§ 73 až 75), výzva a zastavení
-- řízení (§ 76, 77). Dny jsou pořadová čísla z Kalendar.lean.

namespace Pravo.DavkaPomoci.Kus17
open Pravo.Spravni

/-- Pásmo podle bodového ohodnocení v § 68. -/
inductive Pasmo where
  | neniZatez
  | jeZatez
  | rozhodneUrad
deriving DecidableEq, Repr

/-- Kdo může být orgánem podle § 70 a 71. -/
inductive Organ where
  | uradPrace
  | ministerstvo
  | drzitelLicence
  | jiny
deriving DecidableEq, Repr

/-- Úkony, o které by mohl jít držitel poštovní licence. -/
inductive UkonPosty where
  | prijetiPodani
  | prijetiPodkladu
  | predaniUradu
  | rozhodnuti
deriving DecidableEq, Repr

/-- Kdo chce vstoupit do obydlí podle § 72 odst. 3 a 4. -/
inductive Kontrolor where
  | uradPrace
  | ministerstvo
  | ochranaZdravi
  | stavebniUrad
deriving DecidableEq, Repr

/-- Následek kontroly podle § 72 odst. 5. -/
inductive Nasledek where
  | zadny
  | sankce
deriving DecidableEq, Repr

/-- Forma podání podle § 73. -/
inductive Forma where
  | eIdentita
  | datovaSchranka
  | asistovane
  | listinna
deriving DecidableEq, Repr

/-- Osud řízení o přiznání dávky. -/
inductive Vysledek where
  | pokracuje
  | zastaveno
deriving DecidableEq, Repr

namespace Kroky

/-- § 68 odst. 1 až 3: 20 a více bodů není zátěž, 10 a méně je zátěž, mezi tím rozhoduje
Úřad práce. -/
def pasmoZateze (body : Nat) : Pasmo :=
  if 20 ≤ body then .neniZatez else if body ≤ 10 then .jeZatez else .rozhodneUrad

/-- § 68 odst. 1 až 3: zda je osoba zátěží. V prostředním pásmu rozhoduje uvážení úřadu,
proto je to parametr `uvazeni`. -/
def zatez (body : Nat) (uvazeni : Bool) : Bool :=
  match pasmoZateze body with
  | .neniZatez => false
  | .jeZatez => true
  | .rozhodneUrad => uvazeni

/-- § 68 odst. 4: po změně sociálních poměrů Úřad práce posoudí osobu znovu. -/
def opetovnePosouzeni (zmenaPomeru : Bool) : Bool := zmenaPomeru

/-- § 69 odst. 2: Úřad práce informuje Ministerstvo vnitra jen o rozhodnutí, že osoba
zátěží je. -/
def informovatMV (jeZatez : Bool) : Bool := jeZatez

/-- § 69 odst. 2 a § 68 odst. 4: co Ministerstvo vnitra ví po opětovném posouzení.
Oznamuje se jen výsledek, že osoba zátěží je, takže opačný výsledek k ministerstvu nedojde. -/
def mvVi (puvodne nove : Bool) : Bool := if informovatMV nove then true else puvodne

/-- § 70: orgány státní sociální pomoci jsou Úřad práce a ministerstvo. -/
def jeOrganSSP : Organ → Bool
  | .uradPrace => true
  | .ministerstvo => true
  | _ => false

/-- § 71 odst. 2: pošta smí nejvýš přijímat podání a podklady a předávat je Úřadu práce. -/
def postaSmi : UkonPosty → Bool
  | .rozhodnuti => false
  | _ => true

/-- § 71 odst. 1: pošta vykonává správu, jen když s ní ministerstvo uzavřelo smlouvu. -/
def postaVykonava (smlouva : Bool) (u : UkonPosty) : Bool := smlouva && postaSmi u

/-- § 72 odst. 3 a 4: vstup do obydlí jen se souhlasem. Zaměstnanec orgánu státní sociální
pomoci se prokáže průkazem s oprávněním, hygiena a stavební úřad jen kvůli § 20 nebo 22. -/
def smiVstoupit (k : Kontrolor) (souhlas prukaz ucelBydleni : Bool) : Bool :=
  match k with
  | .uradPrace => souhlas && prukaz
  | .ministerstvo => souhlas && prukaz
  | .ochranaZdravi => souhlas && ucelBydleni
  | .stavebniUrad => souhlas && ucelBydleni

/-- § 72 odst. 5: znemožnění kontroly vede k zamítnutí, odnětí nebo snížení dávky. Zda je
znemožněním i odepření souhlasu se vstupem podle odst. 3, text nerozhoduje, proto je to
parametr `odmitnutiJeZnemozneni`. -/
def nasledekKontroly (odmitnutiJeZnemozneni souhlas jinakZnemoznil : Bool) : Nasledek :=
  if jinakZnemoznil || (!souhlas && odmitnutiJeZnemozneni) then .sankce else .zadny

/-- § 73: podání jde činit čtyřmi způsoby, papírový souhlas člena domácnosti jen s úředně
ověřeným podpisem. -/
def podaniPripustne (f : Forma) (souhlasClena overenyPodpis : Bool) : Bool :=
  match f with
  | .listinna => !souhlasClena || overenyPodpis
  | _ => true

/-- § 75 odst. 1 věta druhá: žádost o přiznání dávky jen podle § 73 písm. a) nebo c). -/
def zadostPripustna : Forma → Bool
  | .eIdentita => true
  | .asistovane => true
  | _ => false

/-- § 75 odst. 1 věta první: řízení je zahájeno dnem první žádosti v domácnosti. -/
def zahajeni (zadosti : List Nat) : Option Nat :=
  zadosti.foldl (fun acc d => match acc with
    | none => some d
    | some a => some (min a d)) none

/-- § 74 odst. 1: samostatně jedná i nezletilé dítě, které není nezaopatřené a uzavřelo
smlouvu se zařízením pro děti vyžadující okamžitou pomoc. -/
def samostatnaZpusobilost (zletily nezaopatreny smlouvaZarizeni : Bool) : Bool :=
  zletily || (!nezaopatreny && smlouvaZarizeni)

/-- § 76 odst. 1: lhůta ve výzvě nesmí být kratší než 8 dnů. -/
def lhutaVyzvyOk (dny : Nat) : Bool := 8 ≤ dny

/-- § 76 odst. 1 s § 40 správního řádu: souhlasy doložené nejpozději poslední den lhůty. -/
def splnilVyzvu (doruceni dny : Nat) (dolozeno : Option Nat) : Bool :=
  match dolozeno with
  | some d => d ≤ Pravo.Spravni.Kroky.konecDny doruceni dny
  | none => false

/-- § 76 odst. 1 a § 77 odst. 2: výzva jde společnému zástupci, zastavení ale nastává, když
povinnost nesplní žadatel. Parametr `ctiZadatele` vybírá výklad, kdy rozhoduje jen
nesplnění žadatelem, kterému výzva nemusela být vůbec určena. -/
def zastavit77odst2 (ctiZadatele zastupceJeZadatel splneno : Bool) : Bool :=
  if splneno then false else if ctiZadatele then zastupceJeZadatel else true

/-- § 77 odst. 1 a 2: nesouhlas kteréhokoli člena domácnosti řízení zastaví vždy, jinak
pokračuje, pokud jsou souhlasy doloženy nebo nenastal důvod podle odst. 2. -/
def osudRizeni (nesouhlasClena souhlasyDolozeny zastavitPro2 : Bool) : Vysledek :=
  if nesouhlasClena then .zastaveno
  else if souhlasyDolozeny then .pokracuje
  else if zastavitPro2 then .zastaveno
  else .pokracuje

end Kroky

open Kroky

/-- Happy: osoba s 20 body zátěží systému není bez ohledu na uvážení úřadu. -/
theorem happy_dvacet_bodu_neni_zatez : zatez 20 true = false := by decide +kernel

/-- Failing: osoba s 10 body je zátěží systému bez ohledu na uvážení úřadu. -/
theorem failing_deset_bodu_je_zatez : zatez 10 false = true := by decide +kernel

/-- Happy: s 15 body rozhoduje Úřad práce podle uvážení. -/
theorem happy_patnact_bodu_rozhoduje_urad : pasmoZateze 15 = .rozhodneUrad := by decide +kernel

/-- Vyklad: osoba byla zátěží, po změně poměrů má 25 bodů a zátěží není, ale Ministerstvo
vnitra se o tom nedozví a dál drží původní informaci. -/
theorem vyklad_mv_nevi_o_zlepseni :
    zatez 25 false = false ∧ informovatMV false = false ∧ mvVi true false = true := by
  decide +kernel

/-- Happy: orgány státní sociální pomoci jsou Úřad práce a ministerstvo, pošta ne. -/
theorem happy_organy : jeOrganSSP .uradPrace = true ∧ jeOrganSSP .drzitelLicence = false := by
  decide +kernel

/-- Failing: pošta ani se smlouvou nesmí rozhodovat. -/
theorem failing_posta_nerozhoduje : postaVykonava true .rozhodnuti = false := by decide +kernel

/-- Happy: pošta se smlouvou přijme podání. -/
theorem happy_posta_prijme_podani : postaVykonava true .prijetiPodani = true := by decide +kernel

/-- Happy: hygiena smí vstoupit se souhlasem kvůli podmínkám bydlení. -/
theorem happy_hygiena_vstup : smiVstoupit .ochranaZdravi true false true = true := by decide +kernel

/-- Failing: Úřad práce bez souhlasu do obydlí nevstoupí. -/
theorem failing_vstup_bez_souhlasu : smiVstoupit .uradPrace false true false = false := by
  decide +kernel

/-- Vyklad: žadatel odmítne souhlas se vstupem do bytu a jinak kontrolu nemaří. Podle
jednoho výkladu přijde o dávku, podle druhého se mu nestane nic. -/
theorem vyklad_odmitnuti_vstupu_dva_vyklady :
    nasledekKontroly true false false = .sankce ∧ nasledekKontroly false false false = .zadny := by
  decide +kernel

/-- Failing: žádost o dávku datovou schránkou podat nejde. -/
theorem failing_zadost_datovkou : zadostPripustna .datovaSchranka = false := by decide +kernel

/-- Failing: papírový souhlas člena domácnosti bez ověřeného podpisu neobstojí. -/
theorem failing_listinny_souhlas_bez_overeni : podaniPripustne .listinna true false = false := by
  decide +kernel

/-- Happy: řízení začíná dnem první žádosti v domácnosti, ve čtvrtek 3. 12. 2026. -/
theorem happy_zahajeni_prvni_zadost :
    zahajeni [den 2026 12 10, den 2026 12 3] = some (den 2026 12 3) := by decide +kernel

/-- Happy: nezletilé dítě se smlouvou se zařízením jedná samo. -/
theorem happy_samostatna_zpusobilost : samostatnaZpusobilost false false true = true := by
  decide +kernel

/-- Failing: sedmidenní lhůta ve výzvě je příliš krátká. -/
theorem failing_lhuta_sedm_dnu : lhutaVyzvyOk 7 = false := by decide +kernel

/-- Happy: výzva doručena v úterý 1. 12. 2026, souhlasy doloženy ve středu 9. 12. -/
theorem happy_vyzva_osmy_den :
    splnilVyzvu (den 2026 12 1) 8 (some (den 2026 12 9)) = true := by decide +kernel

/-- Failing: o den později je pozdě a řízení se zastaví. -/
theorem failing_vyzva_devaty_den :
    splnilVyzvu (den 2026 12 1) 8 (some (den 2026 12 10)) = false ∧
    osudRizeni false false (zastavit77odst2 false true false) = .zastaveno := by decide +kernel

/-- Happy: výzva doručena 16. 12. 2026, osmý den je Štědrý den, lhůta končí 28. 12. -/
theorem happy_vyzva_pres_vanoce :
    splnilVyzvu (den 2026 12 16) 8 (some (den 2026 12 28)) = true := by decide +kernel

/-- Vyklad: výzva šla společnému zástupci, který není žadatelem, a souhlasy nikdo nedoložil.
Podle jednoho výkladu se řízení zastaví, podle druhého žadatel nic nesplnit neměl a řízení
pokračuje. -/
theorem vyklad_vyzva_zastupci_zastaveni_zadateli :
    osudRizeni false false (zastavit77odst2 false false false) = .zastaveno ∧
    osudRizeni false false (zastavit77odst2 true false false) = .pokracuje := by decide +kernel

/-- Failing: všichni souhlasy doložili, pak jeden člen domácnosti souhlas vezme zpět
a řízení se zastaví celé domácnosti. -/
theorem failing_jeden_clen_zastavi_vsem :
    osudRizeni true true false = .zastaveno ∧ osudRizeni false true false = .pokracuje := by
  decide +kernel

end Pravo.DavkaPomoci.Kus17
