import Pravo.Spravni.Kroky

-- Pravidla § 13 až 16 správního řádu (500/2004 Sb.): dožádání, vyloučení úředních osob,
-- vedení řízení a jednací jazyk. Každá definice v Kroky odpovídá jednomu step.. v popisu kusu.

namespace Pravo.Spravni.Kus02
open Pravo.Spravni

/-- Postavení dožádaného orgánu vůči orgánu, který ho dožádal. -/
inductive Vztah where
  | podrizeny
  | nadrizeny
  | jiny
deriving DecidableEq, Repr

/-- Důvod, pro který dožádaný orgán odmítá úkon provést. -/
inductive DuvodOdmitnuti where
  /-- § 13 odst. 4 věta první: dožádání je v rozporu s právními předpisy. -/
  | rozporSPredpisy
  /-- § 13 odst. 4 věta druhá: vážné ohrožení vlastních úkolů. -/
  | ohrozeniUkolu
  /-- § 13 odst. 4 věta druhá: neúměrné náklady. -/
  | neumerneNaklady
deriving DecidableEq, Repr

/-- Dvě čtení § 13 odst. 4 věty třetí: na které odmítnutí se vztahuje předchozí souhlas. -/
inductive VykladSouhlasu where
  /-- Souhlas nadřízeného je potřeba ke každému odmítnutí, i pro rozpor s předpisy. -/
  | naVsechnaOdmitnuti
  /-- Souhlas je potřeba jen k odmítnutí z důvodů věty druhé. -/
  | jenNaDruhouVetu
deriving DecidableEq, Repr

/-- Kdo vykonává úkon v řízení. -/
inductive Role where
  | uredniOsoba
  | vedouciUstrednihoUradu
  | statniTajemnik
  | znalec
  | tlumocnik
deriving DecidableEq, Repr

/-- Jazyk, ve kterém účastník jedná. -/
inductive Jazyk where
  | cesky
  | slovensky
  | mensinovy
  | cizi
deriving DecidableEq, Repr

/-- Kdo nese náklady tlumočníka. -/
inductive Platce where
  | ucastnik
  | spravniOrgan
deriving DecidableEq, Repr

namespace Kroky

/-- § 13 odst. 1: dožádat lze o úkon, který by příslušný orgán sám provedl jen s obtížemi
nebo s neúčelnými náklady, anebo který by nemohl provést vůbec. -/
def dozadatLze (obtizne nemoznne : Bool) : Bool := obtizne || nemoznne

/-- § 13 odst. 3: dožádaný úkon se provede do třiceti dnů od doručení dožádání. Nadřízený
může lhůtu prodloužit o dobu nezbytně nutnou, text nestanoví žádný strop, proto je délka
prodloužení volný parametr. -/
def konecDozadani (doruceni prodlouzeni : Nat) : Nat :=
  Pravo.Spravni.Kroky.konecDny doruceni (30 + prodlouzeni)

/-- § 13 odst. 3: úkon je proveden včas, když je proveden nejpozději poslední den lhůty. -/
def vcasDozadani (doruceni prodlouzeni provedeni : Nat) : Bool :=
  provedeni ≤ konecDozadani doruceni prodlouzeni

/-- § 13 odst. 4 věta první a druhá: zda je důvod odmítnutí přípustný. Důvody věty druhé
smí použít jen orgán, který není dožadujícímu podřízen. -/
def duvodPripustny (vztah : Vztah) : DuvodOdmitnuti → Bool
  | .rozporSPredpisy => true
  | _ => vztah != .podrizeny

/-- § 13 odst. 4 věta třetí: zda je k odmítnutí potřeba předchozí souhlas nadřízeného. -/
def souhlasPotreba (v : VykladSouhlasu) (d : DuvodOdmitnuti) : Bool :=
  match v with
  | .naVsechnaOdmitnuti => true
  | .jenNaDruhouVetu => d != .rozporSPredpisy

/-- § 13 odst. 4: dožádaný orgán smí úkon odmítnout, když má přípustný důvod a souhlas,
je-li souhlas potřeba. -/
def odmitnoutLze (v : VykladSouhlasu) (vztah : Vztah) (d : DuvodOdmitnuti) (souhlas : Bool) : Bool :=
  duvodPripustny vztah d && (!souhlasPotreba v d || souhlas)

/-- § 14 odst. 1, 5, 6 a 7: zda je osoba vyloučena. Vedoucí ústředních úřadů a státní tajemníci
vyloučeni být nemohou, znalci a tlumočníci jen pro zájem na výsledku, ne pro účast na jiném
stupni. -/
def vyloucena (r : Role) (zajem jinyStupen : Bool) : Bool :=
  match r with
  | .vedouciUstrednihoUradu => false
  | .statniTajemnik => false
  | .znalec => zajem
  | .tlumocnik => zajem
  | .uredniOsoba => zajem || jinyStupen

/-- § 14 odst. 2 a 6: k námitce podjatosti se přihlédne, ledaže účastník o důvodu prokazatelně
věděl a námitku neuplatnil bez zbytečného odkladu. Délka „zbytečného odkladu“ je parametr. -/
def namitkaPrihledne (r : Role) (vedel : Option Nat) (podani odklad : Nat) : Bool :=
  match r with
  | .vedouciUstrednihoUradu => false
  | .statniTajemnik => false
  | _ =>
    match vedel with
    | some v => podani ≤ v + odklad
    | none => true

/-- § 14 odst. 3: dokud představený neposoudí vyloučení, smí osoba činit jen neodkladné úkony,
po posouzení jen tehdy, když vyloučena není. -/
def smiUkon (posouzeno vylouc nesneseOdkladu : Bool) : Bool :=
  if posouzeno then !vylouc else nesneseOdkladu

/-- § 14 odst. 4: náhradu určí představený, a nelze-li nikoho určit, věc přejde na nadřízený
orgán. Výsledek `true` znamená, že spis jde nadřízenému orgánu. -/
def spisNadrizenemu (jinaOsobaKDispozici : Bool) : Bool := !jinaOsobaKDispozici

/-- § 15 odst. 1: sdělení lze přítomnému účastníku učinit ústně, netrvá-li na písemné formě. -/
def smiUstne (pritomen trvaNaPisemne : Bool) : Bool := pritomen && !trvaNaPisemne

/-- § 15 odst. 3: mlčenlivosti zprošťuje jen zvláštní zákon nebo souhlas dotčené osoby. -/
def zprostenMlcenlivosti (zvlastniZakon souhlasDotceneho : Bool) : Bool :=
  zvlastniZakon || souhlasDotceneho

/-- § 16 odst. 1 a 4: zda smí účastník jednat v daném jazyce. -/
def jazykPripusten (obcanMensiny : Bool) : Jazyk → Bool
  | .cesky => true
  | .slovensky => true
  | .mensinovy => obcanMensiny
  | .cizi => false

/-- § 16 odst. 2: cizojazyčnou písemnost je třeba doložit úředně ověřeným překladem, ledaže
správní orgán sdělí, že překlad nevyžaduje. -/
def prekladNutny (cizojazycna organUpustil : Bool) : Bool := cizojazycna && !organUpustil

/-- § 16 odst. 3 a 4: náklady tlumočníka nese účastník, s výjimkou občana z tradiční národnostní
menšiny. Zda řízení zahájil úřad z moci úřední, text pro náklady nerozlišuje, parametr
`_zMociUredni` proto výsledek nemění. -/
def nakladyTlumocnika (_zMociUredni obcanMensiny : Bool) : Platce :=
  if obcanMensiny then .spravniOrgan else .ucastnik

/-- § 16 odst. 5: neslyšícím a hluchoslepým ustanovuje tlumočníka nebo prostředníka sám
správní orgán. -/
def ustanovujeOrgan (neslysici hluchoslepy : Bool) : Bool := neslysici || hluchoslepy

end Kroky

open Kroky

/-- Happy: dožádání doručeno v pondělí 4. 1. 2027, úkon provedený ve středu 3. 2. je třicátý den. -/
theorem happy_dozadani_tricaty_den :
    vcasDozadani (den 2027 1 4) 0 (den 2027 2 3) = true := by decide +kernel

/-- Failing: úkon provedený o den později je po lhůtě. -/
theorem failing_dozadani_po_lhute :
    vcasDozadani (den 2027 1 4) 0 (den 2027 2 4) = false := by decide +kernel

/-- Happy: nadřízený prodloužil lhůtu o čtrnáct dnů, úkon 15. 2. 2027 je včas. -/
theorem happy_dozadani_prodlouzeno :
    vcasDozadani (den 2027 1 4) 14 (den 2027 2 15) = true := by decide +kernel

/-- Výklad: prodloužení „o dobu nezbytně nutnou“ nemá strop, i úkon provedený téměř o deset let
později je při prodloužení o 3650 dnů včas. -/
theorem vyklad_dozadani_bez_stropu :
    vcasDozadani (den 2027 1 4) 3650 (den 2036 12 1) = true := by decide +kernel

/-- Happy: úkon, který příslušný orgán nemůže provést vůbec, lze dožádat. -/
theorem happy_dozadat_nemozny_ukon : dozadatLze false true = true := by decide +kernel

/-- Failing: úkon, který orgán snadno provede sám, dožádat nelze. -/
theorem failing_dozadat_bez_duvodu : dozadatLze false false = false := by decide +kernel

/-- Výklad: podřízený orgán dostane protiprávní dožádání a nadřízený souhlas nedal. Když
souhlas platí na každé odmítnutí, odmítnout nesmí. -/
theorem vyklad_odmitnuti_souhlas_na_vse :
    odmitnoutLze .naVsechnaOdmitnuti .podrizeny .rozporSPredpisy false = false := by decide +kernel

/-- Výklad: když souhlas platí jen na důvody věty druhé, protiprávní dožádání odmítne i bez souhlasu. -/
theorem vyklad_odmitnuti_souhlas_jen_druha_veta :
    odmitnoutLze .jenNaDruhouVetu .podrizeny .rozporSPredpisy false = true := by decide +kernel

/-- Výklad: obě čtení téhož textu dávají v téže situaci opačný výsledek. -/
theorem vyklad_odmitnuti_rozdil :
    odmitnoutLze .naVsechnaOdmitnuti .podrizeny .rozporSPredpisy false ≠
    odmitnoutLze .jenNaDruhouVetu .podrizeny .rozporSPredpisy false := by decide +kernel

/-- Happy: jiný orgán smí se souhlasem nadřízeného odmítnout pro neúměrné náklady. -/
theorem happy_odmitnuti_jiny_organ_naklady :
    odmitnoutLze .jenNaDruhouVetu .jiny .neumerneNaklady true = true := by decide +kernel

/-- Failing: podřízený orgán nesmí odmítnout pro neúměrné náklady ani se souhlasem. -/
theorem failing_odmitnuti_podrizeny_naklady :
    odmitnoutLze .jenNaDruhouVetu .podrizeny .neumerneNaklady true = false := by decide +kernel

/-- Happy: úřední osoba se zájmem na výsledku je vyloučena. -/
theorem happy_vyloucena_pro_zajem : vyloucena .uredniOsoba true false = true := by decide +kernel

/-- Happy: úřední osoba, která rozhodovala na jiném stupni, je vyloučena. -/
theorem happy_vyloucena_jiny_stupen : vyloucena .uredniOsoba false true = true := by decide +kernel

/-- Failing: vedoucí ústředního úřadu se zájmem na výsledku vyloučen není. -/
theorem failing_ministr_se_zajmem_nevyloucen :
    vyloucena .vedouciUstrednihoUradu true true = false := by decide +kernel

/-- Failing: námitku podjatosti proti vedoucímu ústředního úřadu nelze uplatnit ani hned. -/
theorem failing_namitka_proti_ministrovi :
    namitkaPrihledne .vedouciUstrednihoUradu (some (den 2027 3 10)) (den 2027 3 10) 5 = false := by
  decide +kernel

/-- Happy: účastník se o důvodu dozvěděl 10. 3. 2027 a námitku podal 12. 3. -/
theorem happy_namitka_vcas :
    namitkaPrihledne .uredniOsoba (some (den 2027 3 10)) (den 2027 3 12) 5 = true := by decide +kernel

/-- Failing: námitka podaná až 1. 4. 2027 se při pětidenním „zbytečném odkladu“ nepřihlédne. -/
theorem failing_namitka_pozde :
    namitkaPrihledne .uredniOsoba (some (den 2027 3 10)) (den 2027 4 1) 5 = false := by decide +kernel

/-- Happy: před posouzením smí osoba provést úkon, který nesnese odkladu. -/
theorem happy_neodkladny_ukon : smiUkon false false true = true := by decide +kernel

/-- Failing: před posouzením nesmí osoba provést úkon, který odklad snese. -/
theorem failing_odkladny_ukon : smiUkon false false false = false := by decide +kernel

/-- Happy: není-li jiná úřední osoba, spis jde nadřízenému orgánu. -/
theorem happy_spis_nadrizenemu : spisNadrizenemu false = true := by decide +kernel

/-- Happy: přítomnému účastníkovi lze sdělení učinit ústně. -/
theorem happy_ustne_pritomnemu : smiUstne true false = true := by decide +kernel

/-- Failing: trvá-li účastník na písemné formě, ústně to nejde. -/
theorem failing_ustne_trva_na_pisemne : smiUstne true true = false := by decide +kernel

/-- Happy: souhlas dotčené osoby zprošťuje mlčenlivosti. -/
theorem happy_zprosteni_souhlasem : zprostenMlcenlivosti false true = true := by decide +kernel

/-- Happy: účastník smí jednat slovensky. -/
theorem happy_slovenstina : jazykPripusten false .slovensky = true := by decide +kernel

/-- Failing: cizí jazyk bez tlumočníka připuštěn není. -/
theorem failing_cizi_jazyk : jazykPripusten false .cizi = false := by decide +kernel

/-- Failing: cizojazyčná listina bez prohlášení úřadu potřebuje ověřený překlad. -/
theorem failing_preklad_nutny : prekladNutny true false = true := by decide +kernel

/-- Happy: tlumočení pro občana z národnostní menšiny platí správní orgán. -/
theorem happy_mensina_plati_organ : nakladyTlumocnika true true = .spravniOrgan := by decide +kernel

/-- Failing: cizinec v řízení, které proti němu zahájil úřad, si tlumočníka platí sám. -/
theorem failing_cizinec_z_moci_uredni_plati :
    nakladyTlumocnika true false = .ucastnik := by decide +kernel

/-- Happy: neslyšícímu ustanovuje tlumočníka správní orgán. -/
theorem happy_neslysici_ustanovuje_organ : ustanovujeOrgan true false = true := by decide +kernel

end Pravo.Spravni.Kus02
