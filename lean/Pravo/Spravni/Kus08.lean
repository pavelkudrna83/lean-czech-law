import Pravo.Spravni.Kroky

-- Pravidla správního řádu (500/2004 Sb.) § 41 až 48: navrácení v předešlý stav, podněty,
-- odložení věci a zahájení řízení. Každá definice v Kroky odpovídá jednomu step.. v popisu.

namespace Pravo.Spravni.Kus08
open Pravo.Spravni

/-- Co chce podatel podle § 41 odst. 8 s podáním udělat. -/
inductive ZmenaPodani where
  | zpetvzeti
  | zmenaObsahu
deriving DecidableEq, Repr

/-- Nejmenší den ze seznamu, prázdný seznam nemá žádný. -/
def nejdrivejsi : List Nat → Option Nat
  | [] => none
  | x :: xs => some (xs.foldl min x)

/-- Největší den ze seznamu, prázdný seznam nemá žádný. -/
def nejpozdejsi : List Nat → Option Nat
  | [] => none
  | x :: xs => some (xs.foldl max x)

namespace Kroky

/-- § 41 odst. 2 věta první: o prominutí lze požádat do 15 dnů ode dne, kdy pominula překážka. -/
def vcasZadostOProminuti (pominula zadost : Nat) : Bool :=
  zadost ≤ Pravo.Spravni.Kroky.konecDny pominula 15

/-- § 41 odst. 2 věta druhá: žádostí bez připojeného zmeškaného úkonu se úřad nezabývá. -/
def zabyvaSeZadosti (spojenUkon : Bool) : Bool := spojenUkon

/-- § 41 odst. 2 věta třetí: zmeškání nelze prominout, uplynul-li rok ode dne, kdy měl být
úkon učiněn. Text neříká, zda se rok měří ke dni žádosti, nebo ke dni rozhodnutí úřadu,
proto `rozhodny` je den, který zvolený výklad hlídá. -/
def vRamciRoku (melByt rozhodny : Nat) : Bool :=
  rozhodny ≤ Pravo.Spravni.Kroky.konecMesice melByt 12

/-- § 41 odst. 3: odkladný účinek lze přiznat, hrozí-li podateli vážná újma a nepřeváží-li
újma na právech nabytých v dobré víře nebo na veřejném zájmu. -/
def odkladnyUcinek (vaznaUjma ujmaJinychVetsi : Bool) : Bool :=
  vaznaUjma && !ujmaJinychVetsi

/-- § 41 odst. 2, 4 a 5: úřad promine, je-li žádost včas, s připojeným úkonem, v roční hranici,
důvody byly závažné a nezaviněné a újma jiných zjevně nepřeváží. Parametr `vykladRozhodnuti`
volí, zda roční hranici hlídá den rozhodnutí (true), nebo den žádosti (false). -/
def prominuti (vykladRozhodnuti : Bool) (melByt pominula zadost rozhodnuti : Nat)
    (spojenUkon zavazneNezavinene ujmaJinychVetsi : Bool) : Bool :=
  zabyvaSeZadosti spojenUkon
    && vcasZadostOProminuti pominula zadost
    && vRamciRoku melByt (if vykladRozhodnuti then rozhodnuti else zadost)
    && zavazneNezavinene
    && !ujmaJinychVetsi

/-- § 41 odst. 8 věta první: o povolení změny obsahu podání lze žádat jen do vydání rozhodnutí.
U zpětvzetí text hranici výslovně neuvádí. Parametr `hraniceIProZpetvzeti` volí výklad, podle
kterého hranice platí i pro zpětvzetí. -/
def lzeZadatOZmenu (hraniceIProZpetvzeti : Bool) (co : ZmenaPodani) (vydano : Bool) : Bool :=
  match co with
  | .zmenaObsahu => !vydano
  | .zpetvzeti => if hraniceIProZpetvzeti then !vydano else true

/-- § 41 odst. 8 věta druhá: zpětvzetí nebo změnu lze povolit jen, hrozí-li podateli vážná újma. -/
def povoleniZmeny (hraniceIProZpetvzeti : Bool) (co : ZmenaPodani) (vydano vaznaUjma : Bool) : Bool :=
  lzeZadatOZmenu hraniceIProZpetvzeti co vydano && vaznaUjma

/-- § 42 věta druhá a třetí: sdělení o vyřízení podnětu se posílá, když o ně podatel požádal
a úřad vůči němu nepostupuje podle § 46 odst. 1 nebo § 47 odst. 1. -/
def zasilaSdeleni (pozadal postupujeVuciNemu : Bool) : Bool :=
  pozadal && !postupujeVuciNemu

/-- § 42 věta druhá: sdělení musí přijít do 30 dnů ode dne, kdy úřad podnět obdržel. -/
def sdeleniVcas (obdrzel sdeleno : Nat) : Bool :=
  sdeleno ≤ Pravo.Spravni.Kroky.konecDny obdrzel 30

/-- § 43 odst. 1: věc se odloží, když úkon zjevně není žádostí, nejde zjistit jeho autora,
nebo k věci není věcně příslušný žádný úřad. -/
def odlozit (zjevneNeniZadosti autorNeznamy zadnyPrislusny : Bool) : Bool :=
  zjevneNeniZadosti || autorNeznamy || zadnyPrislusny

/-- § 44 odst. 1: řízení o žádosti je zahájeno dnem, kdy žádost došla věcně a místně
příslušnému úřadu. -/
def zahajenoZadosti (prislusny : Bool) (doslo : Nat) : Option Nat :=
  if prislusny then some doslo else none

/-- § 44 odst. 2: u společné žádosti rozhoduje den podání posledního z žadatelů. -/
def zahajeniSpolecne (podani : List Nat) : Option Nat := nejpozdejsi podani

/-- § 45 odst. 3: zjevně právně nepřípustnou žádost úřad neprojedná a řízení zastaví. -/
def zastavitNepripustnou (zjevneNepripustna : Bool) : Bool := zjevneNepripustna

/-- § 45 odst. 4: žádost lze zúžit nebo vzít zpět kromě doby od vydání rozhodnutí prvního
stupně do zahájení odvolacího řízení. -/
def lzeVzitZpet (vydanoPrvniStupen zahajenoOdvolaci : Bool) : Bool :=
  !(vydanoPrvniStupen && !zahajenoOdvolaci)

/-- § 46 odst. 1 a 2: řízení z moci úřední je zahájeno prvním oznámením účastníkovi podle § 27
odst. 1, a není-li žádný znám, prvním oznámením jinému účastníkovi. -/
def zahajeniZMoci (hlavnim jinym : List Nat) : Option Nat :=
  match nejdrivejsi hlavnim with
  | some d => some d
  | none => nejdrivejsi jinym

/-- § 48 odst. 1: řízení o téže věci z téhož důvodu u jiného úřadu brání zahájení. -/
def prekazkaRizeni (zahajenoJinde tataVec tentyzDuvod : Bool) : Bool :=
  zahajenoJinde && tataVec && tentyzDuvod

/-- § 48 odst. 2: totéž právo nebo tutéž povinnost lze z téhož důvodu téže osobě přiznat
nebo uložit jen jednou. -/
def lzePriznatZnovu (uzPriznanoZTehozDuvodu : Bool) : Bool := !uzPriznanoZTehozDuvodu

end Kroky

open Kroky

/-- Happy: úkon měl být učiněn 2. 3. 2026, překážka pominula 10. 3., žádost 20. 3. je včas
a úřad zmeškání promine. -/
theorem happy_prominuti_vcas :
    prominuti false (den 2026 3 2) (den 2026 3 10) (den 2026 3 20) (den 2026 4 15)
      true true false = true := by decide +kernel

/-- Happy: patnáctý den od pominutí překážky 10. 3. 2026 je středa 25. 3., žádost je ještě včas. -/
theorem happy_prominuti_patnacty_den :
    vcasZadostOProminuti (den 2026 3 10) (den 2026 3 25) = true := by decide +kernel

/-- Failing: žádost 26. 3. 2026 je šestnáctý den po pominutí překážky a je opožděná. -/
theorem failing_prominuti_sestnacty_den :
    vcasZadostOProminuti (den 2026 3 10) (den 2026 3 26) = false := by decide +kernel

/-- Failing: žádost bez připojeného zmeškaného úkonu úřad neprojedná. -/
theorem failing_bez_zmeskaneho_ukonu :
    prominuti false (den 2026 3 2) (den 2026 3 10) (den 2026 3 20) (den 2026 4 15)
      false true false = false := by decide +kernel

/-- Failing: podatel překážku zavinil, zmeškání se nepromine. -/
theorem failing_zavinena_prekazka :
    prominuti false (den 2026 3 2) (den 2026 3 10) (den 2026 3 20) (den 2026 4 15)
      true false false = false := by decide +kernel

/-- Sviňárna: úkon měl být učiněn 2. 3. 2026, člověk byl bez své viny nezpůsobilý jednat až do
1. 4. 2027 a požádal hned 6. 4. 2027. Žádost je v patnáctidenní lhůtě, ale rok už uplynul,
takže prominout nelze. -/
theorem failing_prekazka_delsi_nez_rok :
    prominuti false (den 2026 3 2) (den 2027 4 1) (den 2027 4 6) (den 2027 4 20)
      true true false = false := by decide +kernel

/-- Výklad A: roční hranici hlídá den žádosti. Žádost 15. 2. 2027 je v roce, úřad rozhodne
20. 4. 2027 a zmeškání promine. -/
theorem vyklad_rok_ke_dni_zadosti :
    prominuti false (den 2026 3 2) (den 2027 2 10) (den 2027 2 15) (den 2027 4 20)
      true true false = true := by decide +kernel

/-- Výklad B: roční hranici hlídá den rozhodnutí. Stejná včasná žádost, ale úřad rozhodne až
20. 4. 2027 a zmeškání prominout nesmí. Výsledek závisí na tom, jak rychle úřad pracuje. -/
theorem vyklad_rok_ke_dni_rozhodnuti :
    prominuti true (den 2026 3 2) (den 2027 2 10) (den 2027 2 15) (den 2027 4 20)
      true true false = false := by decide +kernel

/-- Happy: podateli hrozí vážná újma a jiní by neutrpěli víc, odkladný účinek lze přiznat. -/
theorem happy_odkladny_ucinek : odkladnyUcinek true false = true := by decide +kernel

/-- Failing: újma na právech jiných by převážila, odkladný účinek přiznat nelze. -/
theorem failing_odkladny_ucinek : odkladnyUcinek true true = false := by decide +kernel

/-- Happy: změna obsahu podání před vydáním rozhodnutí při hrozbě vážné újmy. -/
theorem happy_zmena_pred_vydanim :
    povoleniZmeny false .zmenaObsahu false true = true := by decide +kernel

/-- Failing: o změnu obsahu po vydání rozhodnutí už požádat nelze. -/
theorem failing_zmena_po_vydani :
    povoleniZmeny false .zmenaObsahu true true = false := by decide +kernel

/-- Výklad A: hranice „do vydání rozhodnutí“ mluví jen o změně, o povolení zpětvzetí lze žádat
i po vydání. -/
theorem vyklad_zpetvzeti_bez_hranice :
    povoleniZmeny false .zpetvzeti true true = true := by decide +kernel

/-- Výklad B: hranice platí i pro zpětvzetí, stejná žádost po vydání nejde. -/
theorem vyklad_zpetvzeti_s_hranici :
    povoleniZmeny true .zpetvzeti true true = false := by decide +kernel

/-- Happy: podnět došel 1. 12. 2026, sdělení 31. 12. 2026 je třicátý den. -/
theorem happy_sdeleni_podnetu :
    zasilaSdeleni true false && sdeleniVcas (den 2026 12 1) (den 2026 12 31) = true := by
  decide +kernel

/-- Failing: sdělení až 4. 1. 2027 je po lhůtě. -/
theorem failing_sdeleni_podnetu_pozde :
    sdeleniVcas (den 2026 12 1) (den 2027 1 4) = false := by decide +kernel

/-- Happy: kdo o sdělení nepožádal, žádné nedostane. -/
theorem happy_sdeleni_bez_pozadani : zasilaSdeleni false false = false := by decide +kernel

/-- Failing: podání, k jehož vyřízení není příslušný žádný úřad, se odloží. -/
theorem failing_odlozeni_bez_prislusnosti : odlozit false false true = true := by decide +kernel

/-- Happy: řádná žádost se neodkládá. -/
theorem happy_zadost_se_neodklada : odlozit false false false = false := by decide +kernel

/-- Happy: žádost došla příslušnému úřadu 7. 12. 2026, řízení je zahájeno týž den. -/
theorem happy_zahajeni_zadosti :
    zahajenoZadosti true (den 2026 12 7) = some (den 2026 12 7) := by decide +kernel

/-- Failing: u nepříslušného úřadu řízení zahájeno není. -/
theorem failing_zahajeni_neprislusny :
    zahajenoZadosti false (den 2026 12 7) = none := by decide +kernel

/-- Happy: tři společní žadatelé podali 1., 10. a 7. 12. 2026, řízení začíná 10. 12. -/
theorem happy_zahajeni_spolecne :
    zahajeniSpolecne [den 2026 12 1, den 2026 12 10, den 2026 12 7] = some (den 2026 12 10) := by
  decide +kernel

/-- Failing: zjevně nepřípustnou žádost úřad zastaví. -/
theorem failing_nepripustna_zadost : zastavitNepripustnou true = true := by decide +kernel

/-- Happy: před vydáním rozhodnutí lze žádost vzít zpět. -/
theorem happy_zpetvzeti_pred_vydanim : lzeVzitZpet false false = true := by decide +kernel

/-- Failing: mezi vydáním rozhodnutí prvního stupně a zahájením odvolacího řízení zpět nejde. -/
theorem failing_zpetvzeti_mezi_stupni : lzeVzitZpet true false = false := by decide +kernel

/-- Happy: dvěma hlavním účastníkům oznámeno 3. a 1. 12. 2026, řízení začíná 1. 12. -/
theorem happy_zahajeni_z_moci :
    zahajeniZMoci [den 2026 12 3, den 2026 12 1] [] = some (den 2026 12 1) := by decide +kernel

/-- Happy: hlavní účastník není znám, rozhoduje první oznámení jinému účastníkovi. -/
theorem happy_zahajeni_jinemu_ucastnikovi :
    zahajeniZMoci [] [den 2026 12 9, den 2026 12 4] = some (den 2026 12 4) := by decide +kernel

/-- Failing: bez oznámení komukoli řízení z moci úřední zahájeno není. -/
theorem failing_zahajeni_bez_oznameni : zahajeniZMoci [] [] = none := by decide +kernel

/-- Failing: o téže věci z téhož důvodu už běží řízení jinde. -/
theorem failing_litispendence : prekazkaRizeni true true true = true := by decide +kernel

/-- Failing: totéž právo z téhož důvodu už bylo přiznáno. -/
theorem failing_res_iudicata : lzePriznatZnovu true = false := by decide +kernel

/-- Happy: jiný důvod, překážka řízení není. -/
theorem happy_bez_prekazky : prekazkaRizeni true true false = false := by decide +kernel

end Pravo.Spravni.Kus08
