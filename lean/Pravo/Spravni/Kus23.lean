import Pravo.Spravni.Kroky

-- Pravidla § 135 až 139 správního řádu (500/2004 Sb.): součinnost policie, dotčené orgány,
-- vysvětlení, zajištění důkazu a předběžná informace. Každá definice v jmenném prostoru Kroky
-- odpovídá jednomu step.. v popisu kusu. Dny jsou pořadová čísla z Kalendar.lean.

namespace Pravo.Spravni.Kus23
open Pravo.Spravni

/-- Kdo může být dotčeným orgánem podle § 136. -/
inductive Organ where
  /-- Orgán, o kterém to stanoví zvláštní zákon. -/
  | zvlastniZakon
  /-- Orgán příslušný k závaznému stanovisku nebo vyjádření, které je podkladem rozhodnutí. -/
  | stanoviskoPodklad
  /-- Územní samosprávný celek ve věci jeho práva na samosprávu. -/
  | samospravaVeVeciSamospravy
  /-- Územní samosprávný celek v jiné věci. -/
  | samospravaJinak
  /-- Jiný orgán bez vztahu k věci. -/
  | jiny
deriving DecidableEq, Repr

/-- Jak dopadla dřívější žádost o předběžnou informaci v téže věci. -/
inductive Zadost where
  /-- Správní orgán předběžnou informaci poskytl. -/
  | poskytnuta
  /-- Žadatel neodstranil vady podání a informace nebyla poskytnuta. -/
  | neposkytnutaProVady
deriving DecidableEq, Repr

/-- Jaké byly údaje, na jejichž základě byla předběžná informace vydána. -/
structure Udaje where
  nepravdive : Bool
  neuplne : Bool
  zkreslene : Bool
  zatajene : Bool
  /-- Zda vadu údajů způsobil žadatel. Text § 139 odst. 4 s tímto údajem nepracuje. -/
  zavinilZadatel : Bool
deriving DecidableEq, Repr

/-- Vydaná předběžná informace a události, které mohou ukončit její platnost. -/
structure Informace where
  vydana : Nat
  platnostDo : Option Nat
  ucinnostNovehoPredpisu : Option Nat
  zmenaOkolnosti : Option Nat
  udaje : Udaje
deriving DecidableEq, Repr

namespace Kroky

/-- § 135: správní orgán může požádat policii o součinnost, hrozí-li ztížení nebo zmaření
úkonu, nebo nebezpečí osobám či majetku. -/
def lzePozadatPolicii (hrozbaMareni hrozbaNebezpeci : Bool) : Bool :=
  hrozbaMareni || hrozbaNebezpeci

/-- § 136 odst. 1 a 2: zda má orgán postavení dotčeného orgánu. -/
def jeDotcenyOrgan : Organ → Bool
  | .zvlastniZakon => true
  | .stanoviskoPodklad => true
  | .samospravaVeVeciSamospravy => true
  | .samospravaJinak => false
  | .jiny => false

/-- § 136 odst. 5: společný úkon správního orgánu a dotčeného orgánu nesmí být vydání
rozhodnutí, oba musí souhlasit a účastníkům nesmí hrozit újma. -/
def lzeSpolecnyUkon (jeVydaniRozhodnuti souhlasOrganu souhlasDotceneho hroziUjma : Bool) : Bool :=
  !jeVydaniRozhodnuti && souhlasOrganu && souhlasDotceneho && !hroziUjma

/-- § 136 odst. 6: rozpor se řeší dohodovacím řízením, ne však rozpor se samosprávou ve věci
jejího práva na samosprávu. -/
def resiSeDohodovacimRizenim (protistrana : Organ) : Bool :=
  jeDotcenyOrgan protistrana && protistrana != .samospravaVeVeciSamospravy

/-- § 137 odst. 1 a 2: povinnost podat vysvětlení vzniká, jen když rozhodné skutečnosti nelze
zjistit jiným úředním postupem a osoba nemá důvod vysvětlení odepřít. -/
def povinnostVysvetleni (jinyPostupMozny duvodOdepreni : Bool) : Bool :=
  !jinyPostupMozny && !duvodOdepreni

/-- § 137 odst. 2: pořádková pokuta za bezdůvodné odepření vysvětlení nejvýš 5 000 Kč. -/
def pokutaZaOdepreniPripustna (jinyPostupMozny duvodOdepreni odeprel : Bool) (castka : Nat) : Bool :=
  povinnostVysvetleni jinyPostupMozny duvodOdepreni && odeprel && castka ≤ 5000

/-- § 137 odst. 4: záznam o podání vysvětlení nelze použít jako důkazní prostředek. -/
def zaznamJeDukaz : Bool := false

/-- § 138 odst. 1: důkaz lze před zahájením řízení zajistit při důvodné obavě, že později
nepůjde provést, a když může podstatně ovlivnit rozhodnutí. -/
def lzeZajistitDukaz (predZahajenim obavaZtraty podstatnyVliv : Bool) : Bool :=
  predZahajenim && obavaZtraty && podstatnyVliv

/-- § 138 odst. 1: usnesení lze oznámit dodatečně, jen hrozí-li nebezpečí z prodlení a nejde
o osobu, která musí poskytnout osobní součinnost. -/
def lzeOznamitDodatecne (nebezpeciZProdleni osobniSoucinnost : Bool) : Bool :=
  nebezpeciZProdleni && !osobniSoucinnost

/-- § 138 odst. 3: právo být přítomen zajištění důkazu mají budoucí účastníci jen tehdy,
nehrozí-li nebezpečí z prodlení. -/
def pravoBytPritomen (nebezpeciZProdleni znamUradu : Bool) : Bool :=
  !nebezpeciZProdleni && znamUradu

/-- § 138 odst. 3: vyrozumění o zajištění důkazu. Text nestanoví žádný předstih, splní ho
každé vyrozumění nejpozději v den úkonu. -/
def vyrozumeniSplneno (vyrozumeni ukon : Nat) : Bool :=
  vyrozumeni ≤ ukon

/-- § 139 odst. 1 a 2: předběžnou informaci lze poskytnout, stanoví-li to zvláštní zákon,
týká-li se otázky, o které orgán rozhoduje, a žadatel odstranil vady podání. -/
def lzePoskytnoutInformaci (zvlastniZakon prislusiOrganu vadyOdstraneny : Bool) : Bool :=
  zvlastniZakon && prislusiOrganu && vadyOdstraneny

/-- § 139 odst. 3, první výklad: „požadovat jen jednou“ počítá každou žádost, i tu, která
skončila bez informace pro neodstraněné vady. -/
def lzeZnovuPocitajiZadosti (drivejsi : List Zadost) : Bool :=
  drivejsi.isEmpty

/-- § 139 odst. 3, druhý výklad: počítá se jen žádost, na kterou byla informace poskytnuta. -/
def lzeZnovuPocitajiPoskytnute (drivejsi : List Zadost) : Bool :=
  !drivejsi.contains .poskytnuta

/-- § 139 odst. 4: předběžná informace je od počátku neplatná, byla-li vydána na základě
údajů nepravdivých, neúplných, zkreslených nebo zatajených, bez ohledu na to, kdo vadu způsobil. -/
def neplatnaOdPocatku (u : Udaje) : Bool :=
  u.nepravdive || u.neuplne || u.zkreslene || u.zatajene

/-- § 139 odst. 4: předběžná informace platí, dokud neuplyne omezená doba platnosti, nenabude
účinnosti rozporný předpis a nezmění se rozhodné okolnosti. -/
def platiInformace (i : Informace) (dnes : Nat) : Bool :=
  !neplatnaOdPocatku i.udaje &&
  i.vydana ≤ dnes &&
  (match i.platnostDo with | some d => dnes ≤ d | none => true) &&
  (match i.ucinnostNovehoPredpisu with | some z => dnes < z | none => true) &&
  (match i.zmenaOkolnosti with | some z => dnes < z | none => true)

end Kroky

/-- Bezvadné údaje. -/
def cisteUdaje : Udaje := ⟨false, false, false, false, false⟩

/-- Informace vydaná 1. 3. 2027 bez omezení, ke které 1. 7. 2027 nabude účinnosti nový předpis. -/
def infoSeZmenouPredpisu : Informace :=
  ⟨den 2027 3 1, none, some (den 2027 7 1), none, cisteUdaje⟩

/-- Happy: hrozí-li zmaření úkonu, může orgán požádat policii. -/
theorem happy_policie_pri_hrozbe_mareni :
    Kroky.lzePozadatPolicii true false = true := by decide +kernel

/-- Failing: bez hrozby policii o součinnost žádat nelze. -/
theorem failing_policie_bez_hrozby :
    Kroky.lzePozadatPolicii false false = false := by decide +kernel

/-- Happy: obec ve věci samosprávy má postavení dotčeného orgánu. -/
theorem happy_obec_ve_veci_samospravy_je_dotcena :
    Kroky.jeDotcenyOrgan .samospravaVeVeciSamospravy = true := by decide +kernel

/-- Failing: rozpor s obcí ve věci samosprávy se dohodovacím řízením neřeší. -/
theorem failing_rozpor_se_samospravou_bez_dohodovaciho_rizeni :
    Kroky.resiSeDohodovacimRizenim .samospravaVeVeciSamospravy = false := by decide +kernel

/-- Failing: vydat rozhodnutí společně s dotčeným orgánem nejde ani se souhlasem obou. -/
theorem failing_spolecne_rozhodnuti :
    Kroky.lzeSpolecnyUkon true true true false = false := by decide +kernel

/-- Happy: kdo bez důvodu odepře vysvětlení, které jinak zjistit nejde, může dostat 5 000 Kč. -/
theorem happy_pokuta_za_odepreni_vysvetleni :
    Kroky.pokutaZaOdepreniPripustna false false true 5000 = true := by decide +kernel

/-- Failing: pokuta 5 001 Kč přesahuje strop. -/
theorem failing_pokuta_nad_strop :
    Kroky.pokutaZaOdepreniPripustna false false true 5001 = false := by decide +kernel

/-- Failing: lze-li skutečnost zjistit jinak, povinnost vysvětlení nevzniká a pokuta nejde. -/
theorem failing_pokuta_kdyz_slo_zjistit_jinak :
    Kroky.pokutaZaOdepreniPripustna true false true 1000 = false := by decide +kernel

/-- Failing: záznam o vysvětlení není důkaz. -/
theorem failing_zaznam_jako_dukaz : Kroky.zaznamJeDukaz = false := by decide +kernel

/-- Happy: svědek odjíždí natrvalo do ciziny, důkaz lze zajistit před zahájením řízení. -/
theorem happy_zajisteni_dukazu :
    Kroky.lzeZajistitDukaz true true true = true := by decide +kernel

/-- Failing: osobě, která musí poskytnout osobní součinnost, nelze usnesení oznámit dodatečně. -/
theorem failing_dodatecne_oznameni_pri_soucinnosti :
    Kroky.lzeOznamitDodatecne true true = false := by decide +kernel

/-- Failing: při nebezpečí z prodlení nemá budoucí účastník právo být u zajištění důkazu. -/
theorem failing_pritomnost_pri_nebezpeci :
    Kroky.pravoBytPritomen true true = false := by decide +kernel

/-- Výklad: vyrozumění doručené v pondělí 14. 6. 2027 o zajištění důkazu téhož dne text
splňuje, i když se účastník nemá jak dostavit. -/
theorem vyklad_vyrozumeni_v_den_ukonu :
    Kroky.vyrozumeniSplneno (den 2027 6 14) (den 2027 6 14) = true := by decide +kernel

/-- Happy: zvláštní zákon informaci připouští, otázka patří orgánu a vady jsou odstraněny. -/
theorem happy_predbezna_informace :
    Kroky.lzePoskytnoutInformaci true true true = true := by decide +kernel

/-- Failing: bez zvláštního zákona předběžnou informaci požadovat nelze. -/
theorem failing_informace_bez_zvlastniho_zakona :
    Kroky.lzePoskytnoutInformaci false true true = false := by decide +kernel

/-- Happy: informace vydaná 1. 3. 2027 platí 30. 6. 2027, den před účinností nového předpisu. -/
theorem happy_informace_plati_pred_zmenou :
    Kroky.platiInformace infoSeZmenouPredpisu (den 2027 6 30) = true := by decide +kernel

/-- Failing: 1. 7. 2027 nabude účinnosti nový předpis a informace přestává platit. -/
theorem failing_informace_po_zmene_predpisu :
    Kroky.platiInformace infoSeZmenouPredpisu (den 2027 7 1) = false := by decide +kernel

/-- Sviňárna: informace propadla 1. 7. 2027 změnou zákona, kterou žadatel nezpůsobil, a novou
informaci v téže věci už požadovat nemůže ani podle mírnějšího výkladu. -/
theorem svinarna_informace_propadla_nelze_znovu :
    Kroky.platiInformace infoSeZmenouPredpisu (den 2027 7 1) = false ∧
    Kroky.lzeZnovuPocitajiZadosti [.poskytnuta] = false ∧
    Kroky.lzeZnovuPocitajiPoskytnute [.poskytnuta] = false := by decide +kernel

/-- Sviňárna: žadatel nezavinil, že údaje byly neúplné, a informace je přesto od počátku
neplatná, stejně jako kdyby údaje zatajil. -/
theorem svinarna_neuplne_udaje_bez_zavineni :
    Kroky.neplatnaOdPocatku ⟨false, true, false, false, false⟩ =
    Kroky.neplatnaOdPocatku ⟨false, false, false, true, true⟩ ∧
    Kroky.neplatnaOdPocatku ⟨false, true, false, false, false⟩ = true := by decide +kernel

/-- Výklad: první žádost skončila bez informace pro neodstraněné vady. Podle jednoho čtení
§ 139 odst. 3 už žadatel podruhé žádat nesmí, podle druhého smí. -/
theorem vyklad_jednou_po_zadosti_s_vadami :
    Kroky.lzeZnovuPocitajiZadosti [.neposkytnutaProVady] = false ∧
    Kroky.lzeZnovuPocitajiPoskytnute [.neposkytnutaProVady] = true := by decide +kernel

end Pravo.Spravni.Kus23
