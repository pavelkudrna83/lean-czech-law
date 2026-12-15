import Pravo.Spravni.Kroky

-- Exekuce vyklizením a odebráním movité věci podle § 121 až 125 správního řádu (500/2004 Sb.).
-- Každá definice v jmenném prostoru Kroky odpovídá jednomu step.. v popisu vyklizeni.flowbiz.

namespace Pravo.Spravni.Kus20
open Pravo.Spravni
open Pravo.Spravni.Kroky (konecMesice denDoruceni)

/-- Kdo je vlastníkem movitých věcí odstraněných při vyklizení. -/
inductive Vlastnik where
  | povinny
  | stat
  | uzemniCelek
deriving DecidableEq, Repr

/-- V jakém stavu jsou movité věci odstraněné při vyklizení. -/
inductive StavVeci where
  /-- Věci jsou u schovatele a povinný si je může vyzvednout. -/
  | uschovane
  /-- Schovatel odmítl věci převzít. -/
  | schovatelOdmitl
  /-- Věci se nepodařilo prodat. -/
  | neprodane
deriving DecidableEq, Repr

/-- Jak se povinnému doručí exekuční příkaz k odebrání movité věci. -/
inductive DoruceniPrikazu where
  /-- Oprávněná úřední osoba jej předá při odebírání. -/
  | priOdebrani
  /-- Povinný nebyl přítomen, příkaz dostane spolu s protokolem. -/
  | sProtokolem
deriving DecidableEq, Repr

/-- Komu se doručuje exekuční příkaz k odebrání movité věci. -/
inductive Adresat where
  | povinny
  | spravceEvidence
deriving DecidableEq, Repr

namespace Kroky

/-- § 121 odst. 1: povinný musí být o vyklizení vyrozuměn nejméně pět dnů předem. Text neříká,
zda se pět dnů počítá od odeslání vyrozumění, nebo od jeho doručení. Proto je to parametr
`odDoruceni`, doručení se počítá podle § 24 odst. 1 bez posunu na pracovní den. -/
def vcasVyrozumeniVyklizeni (odDoruceni : Bool) (odeslano : Nat) (dor : Doruceni)
    (vyklizeni : Nat) : Bool :=
  let v := if odDoruceni then denDoruceni false dor else odeslano
  v + 5 ≤ vyklizeni

/-- § 121 odst. 2: exekuční příkaz lze doručit až při provedení exekuce, jen když objekt
bezprostředně ohrožuje život nebo zdraví a jinak to z časové tísně nejde. -/
def prikazPriProvedeni (ohrozeni casovaTisen : Bool) : Bool := ohrozeni && casovaTisen

/-- § 122 odst. 1 až 3: vyklizení není přípustné, když by vážně ohrozilo zdraví vyklízené osoby,
a odloží se, když není prokázána potřebná bytová náhrada. Objekt, který bezprostředně ohrožuje
život nebo zdraví, se vyklidí vždy. Zda toto „vždy“ přebije i ochranu zdraví podle odst. 1,
text neříká, proto je to parametr `prednostOhrozeni`. -/
def pripustneVyklizeni (prednostOhrozeni zdraviOhrozeno nahradaChybi objektOhrozuje : Bool) :
    Bool :=
  let zaklad := !nahradaChybi && !zdraviOhrozeno
  if objektOhrozuje then
    if prednostOhrozeni then true else !zdraviOhrozeno
  else zaklad

/-- § 124 odst. 2: nevyzvednuté věci lze prodat až po šesti měsících ode dne uschování. -/
def muzeProdat (uschovano dnes : Nat) : Bool := konecMesice uschovano 6 < dnes

/-- § 124 odst. 1 a 2: kolik dní zbývá povinnému na vyzvednutí věcí ode dne, kdy se o úschově
dozvěděl. Šestiměsíční lhůta běží od uschování, ne od vyrozumění. -/
def dnyNaVyzvednuti (uschovano vyrozumen : Nat) : Nat := konecMesice uschovano 6 - vyrozumen

/-- § 124 odst. 3: povinnému se vyplatí výtěžek po srážce nákladů úschovy, hotových výdajů
a paušálu 2 000 Kč. -/
def zbytekVytezku (vytezek uschovne vydaje : Nat) : Nat := vytezek - (uschovne + vydaje + 2000)

/-- § 124 odst. 3: nedoručitelný zbytek výtěžku propadne, když se povinný nepřihlásí do tří let
od prodeje. -/
def vytezekPropadl (prodej dnes : Nat) : Bool := konecMesice prodej 36 < dnes

/-- § 124 odst. 4: komu věci patří. Při odmítnutí schovatelem text výslovně dává věci územnímu
celku, který exekuci provádí. U neprodaných věcí tuto výjimku neuvádí, proto je to parametr
`neprodaneUzemnimuCelku`. -/
def vlastnikVeci (neprodaneUzemnimuCelku provadiUzemniCelek : Bool) : StavVeci → Vlastnik
  | .uschovane => .povinny
  | .schovatelOdmitl => if provadiUzemniCelek then .uzemniCelek else .stat
  | .neprodane =>
    if provadiUzemniCelek && neprodaneUzemnimuCelku then .uzemniCelek else .stat

/-- § 125 odst. 2: příkaz se doručí při odebírání, a není-li povinný přítomen, spolu
s protokolem. -/
def doruceniPrikazuOdebrani (povinnyPritomen : Bool) : DoruceniPrikazu :=
  if povinnyPritomen then .priOdebrani else .sProtokolem

/-- § 125 odst. 2: věc vedená v zákonné evidenci, příkaz dostane i ten, kdo evidenci vede. -/
def adresatiPrikazuOdebrani (vEvidenci : Bool) : List Adresat :=
  if vEvidenci then [.povinny, .spravceEvidence] else [.povinny]

end Kroky

open Kroky

/-- Happy: povinný převzal vyrozumění v úterý 1. 12. 2026, vyklízí se v pondělí 7. 12. -/
theorem happy_vyrozumeni_pet_dnu_predem :
    vcasVyrozumeniVyklizeni true (den 2026 12 1) (.prevzal (den 2026 12 1)) (den 2026 12 7)
      = true := by decide +kernel

/-- Failing: vyrozumění převzaté ve čtvrtek 3. 12. na vyklizení 7. 12. nestačí. -/
theorem failing_vyrozumeni_ctyri_dny_predem :
    vcasVyrozumeniVyklizeni true (den 2026 12 3) (.prevzal (den 2026 12 3)) (den 2026 12 7)
      = false := by decide +kernel

/-- Výklad: vyrozumění uložené na poště 1. 12. 2026 a nevyzvednuté. Počítá-li se od odeslání,
úřad lhůtu splnil. Počítá-li se od doručení, je doručeno až fikcí 11. 12., tedy po vyklizení. -/
theorem vyklad_vyrozumeni_odeslani_nebo_doruceni :
    vcasVyrozumeniVyklizeni false (den 2026 12 1) (.ulozeno (den 2026 12 1) none) (den 2026 12 7)
      = true ∧
    vcasVyrozumeniVyklizeni true (den 2026 12 1) (.ulozeno (den 2026 12 1) none) (den 2026 12 7)
      = false := by decide +kernel

/-- Happy: v časové tísni u ohroženého objektu lze příkaz doručit až při provedení. -/
theorem happy_prikaz_az_pri_provedeni : prikazPriProvedeni true true = true := by decide +kernel

/-- Failing: bez časové tísně musí být příkaz doručen předem. -/
theorem failing_prikaz_bez_casove_tisne : prikazPriProvedeni true false = false := by
  decide +kernel

/-- Happy: nikdo není zdravotně ohrožen a bytová náhrada není potřeba, vyklízí se. -/
theorem happy_vyklizeni_pripustne :
    pripustneVyklizeni false false false false = true := by decide +kernel

/-- Failing: chybí prokázaná bytová náhrada, exekuce se odloží. -/
theorem failing_vyklizeni_bez_bytove_nahrady :
    pripustneVyklizeni false false true false = false := by decide +kernel

/-- Výklad: ve zříceném domě bydlí člověk, kterého by vyklizení vážně ohrozilo. Podle jednoho
čtení § 122 odst. 3 přebije odst. 1 a vyklízí se, podle druhého se vyklízet nesmí. -/
theorem vyklad_zdravi_proti_ohrozenemu_objektu :
    pripustneVyklizeni true true false true = true ∧
    pripustneVyklizeni false true false true = false := by decide +kernel

/-- Happy: věci uschované 4. 1. 2027, šest měsíců končí 4. 7. (neděle, pak dva svátky),
lhůta končí ve středu 7. 7. a od 8. 7. lze prodávat. -/
theorem happy_prodej_po_sesti_mesicich :
    muzeProdat (den 2027 1 4) (den 2027 7 8) = true := by decide +kernel

/-- Failing: poslední den lhůty 7. 7. 2027 ještě prodat nelze. -/
theorem failing_prodej_v_posledni_den :
    muzeProdat (den 2027 1 4) (den 2027 7 7) = false := by decide +kernel

/-- Failing: úřad vyrozuměl povinného o úschově až 28. 6. 2027, na vyzvednutí mu zbývá devět dní
místo šesti měsíců. -/
theorem failing_pozde_vyrozumeny_ma_devet_dni :
    dnyNaVyzvednuti (den 2027 1 4) (den 2027 6 28) = 9 := by decide +kernel

/-- Happy: prodej za 10 000 Kč, úschovné 1 000 Kč, výdaje 500 Kč, povinný dostane 6 500 Kč. -/
theorem happy_zbytek_vytezku : zbytekVytezku 10000 1000 500 = 6500 := by decide +kernel

/-- Failing: prodej za 1 800 Kč spolkne už samotný paušál, povinný nedostane nic. -/
theorem failing_pausal_spolkne_vytezek : zbytekVytezku 1800 0 0 = 0 := by decide +kernel

/-- Happy: tři roky od prodeje 1. 3. 2027 ještě neuplynuly 1. 3. 2030. -/
theorem happy_vytezek_jeste_nepropadl :
    vytezekPropadl (den 2027 3 1) (den 2030 3 1) = false := by decide +kernel

/-- Failing: po třech letech a dni nevyzvednutý zbytek propadne. -/
theorem failing_vytezek_propadl :
    vytezekPropadl (den 2027 3 1) (den 2030 3 4) = true := by decide +kernel

/-- Happy: věci u schovatele patří dál povinnému. -/
theorem happy_veci_v_uschove_patri_povinnemu :
    vlastnikVeci false false .uschovane = .povinny := by decide +kernel

/-- Failing: schovatel odmítl věci převzít a povinný o ně okamžitě přijde ve prospěch státu. -/
theorem failing_schovatel_odmitl_veci_propadnou :
    vlastnikVeci false false .schovatelOdmitl = .stat := by decide +kernel

/-- Výklad: obec vyklízela a věci se nepodařilo prodat. Podle jednoho čtení připadnou obci jako
v druhé větě § 124 odst. 4, podle doslovného čtení první věty státu. -/
theorem vyklad_neprodane_veci_obce_nebo_statu :
    vlastnikVeci true true .neprodane = .uzemniCelek ∧
    vlastnikVeci false true .neprodane = .stat := by decide +kernel

/-- Happy: povinný je při odebírání přítomen a příkaz dostane na místě. -/
theorem happy_prikaz_pri_odebrani :
    doruceniPrikazuOdebrani true = .priOdebrani := by decide +kernel

/-- Failing: povinný chybí, příkaz dostane až s protokolem. -/
theorem failing_prikaz_az_s_protokolem :
    doruceniPrikazuOdebrani false = .sProtokolem := by decide +kernel

/-- Happy: auto vedené v registru, příkaz dostane i správce registru. -/
theorem happy_prikaz_i_spravci_evidence :
    adresatiPrikazuOdebrani true = [.povinny, .spravceEvidence] := by decide +kernel

end Pravo.Spravni.Kus20
