import Pravo.Spravni.Kroky

-- § 36 až 39 správního řádu (500/2004 Sb.): návrhy účastníků, podání, nahlížení do spisu a
-- lhůty určené správním orgánem. Každá definice v Kroky odpovídá jednomu step.. v popisu.

namespace Pravo.Spravni.Kus07
open Pravo.Spravni

/-- Postavení účastníka vzhledem k právu vyjádřit se k podkladům. -/
inductive Postaveni where
  /-- Žadatel, jehož žádosti se v plném rozsahu vyhovuje. -/
  | zadatelPlneVyhoveno
  /-- Účastník, který se práva vyjádřit se vzdal. -/
  | vzdalSe
  /-- Kterýkoli jiný účastník. -/
  | ostatni
deriving DecidableEq

/-- Způsob, jakým je podání učiněno. -/
inductive Zpusob where
  | pisemne
  | ustneDoProtokolu
  | elektronickyZaruceny
  /-- Jiný technický prostředek a den, kdy podatel podání potvrdil, pokud vůbec. -/
  | jinyProstredek (potvrzeno : Option Nat)
deriving DecidableEq

/-- Kdo chce nahlížet do spisu. -/
inductive Zadatel where
  | ucastnik
  | zastupce
  /-- Jiná osoba: zda prokázala právní zájem nebo vážný důvod a zda nahlížení nikoho nepoškodí. -/
  | jina (duvod : Bool) (bezPoruseni : Bool)
deriving DecidableEq

/-- Část spisu. -/
inductive CastSpisu where
  | bezna
  /-- Utajované skutečnosti nebo mlčenlivost: zda se jí prokazuje a zda proběhlo poučení s protokolem. -/
  | chranena (dukaz : Bool) (poucen : Bool)
deriving DecidableEq

namespace Kroky

/-- § 36 odst. 1: návrhy lze činit nejpozději v den vydání rozhodnutí, a pokud správní orgán
usnesením určil konečný den, nejpozději v tento den. Zda je to lhůta podle § 39, kterou lze
prodloužit, text nerozhoduje, proto je to parametr `vyklad39`. -/
def navrhVcas (vyklad39 : Bool) (vydani : Nat) (uzaverka prodlouzeno : Option Nat)
    (podani : Nat) : Bool :=
  let hranice := match uzaverka, prodlouzeno with
    | none, _ => vydani
    | some u, some p => if vyklad39 then max u p else u
    | some u, none => u
  decide (podani ≤ hranice) && decide (podani ≤ vydani)

/-- § 36 odst. 3: možnost vyjádřit se k podkladům musí dostat každý účastník kromě žadatele,
jemuž se plně vyhovuje, a toho, kdo se práva vzdal. -/
def musiDatMoznostVyjadrit : Postaveni → Bool
  | .zadatelPlneVyhoveno => false
  | .vzdalSe => false
  | .ostatni => true

/-- § 37 odst. 4 a 6: den, kdy je podání učiněno. Podání jiným technickým prostředkem platí,
jen když je do pěti dnů potvrzeno, lhůta se počítá podle § 40. -/
def denPodani (doslo : Nat) : Zpusob → Option Nat
  | .jinyProstredek (some p) =>
    if decide (doslo ≤ p) && decide (p ≤ Pravo.Spravni.Kroky.konecDny doslo 5) then some doslo
    else none
  | .jinyProstredek none => none
  | _ => some doslo

/-- § 38 odst. 1, 2 a 6: kdo smí nahlížet do které části spisu. -/
def smiNahlizet : Zadatel → CastSpisu → Bool
  | .jina duvod bezPoruseni, .bezna => duvod && bezPoruseni
  | .jina _ _, .chranena _ _ => false
  | _, .bezna => true
  | _, .chranena dukaz poucen => dukaz && poucen

/-- § 38 odst. 4 a 6: výpisy a kopie jen z části, do níž smí nahlížet, a nikdy z chráněné části. -/
def smiPoriditKopie (o : Zadatel) (c : CastSpisu) : Bool :=
  match c with
  | .bezna => smiNahlizet o c
  | .chranena _ _ => false

/-- § 39 odst. 1 a 2: úkon je včas, je-li proveden do konce určené lhůty, případně lhůty
prodloužené usnesením. Prodloužení lhůtu nikdy nezkrátí. -/
def vcasUkon (konec : Nat) (prodlouzeno : Option Nat) (provedeno : Nat) : Bool :=
  match prodlouzeno with
  | some k => decide (provedeno ≤ max konec k)
  | none => decide (provedeno ≤ konec)

end Kroky

/-- Happy: bez usnesení o konečném dni je návrh den před vydáním rozhodnutí včas. -/
theorem happy_navrh_pred_vydanim :
    Kroky.navrhVcas false (den 2027 2 20) none none (den 2027 2 19) = true := by decide +kernel

/-- Failing: návrh po vydání rozhodnutí už nejde. -/
theorem failing_navrh_po_vydani :
    Kroky.navrhVcas false (den 2027 2 20) none none (den 2027 2 22) = false := by decide +kernel

/-- Failing: konečný den pro návrhy byl 1. 2. 2027, návrh 5. 2. bez prodloužení je pozdě. -/
theorem failing_navrh_po_uzaverce :
    Kroky.navrhVcas true (den 2027 2 20) (some (den 2027 2 1)) none (den 2027 2 5) = false := by
  decide +kernel

/-- Výklad: konečný den pro návrhy 1. 2. 2027, usnesení ho posune na 8. 2., návrh přijde 5. 2.
Čte-li se konečný den jako lhůta podle § 39, návrh je včas. Čte-li se jako samostatný institut
bez možnosti prodloužení, je pozdě. -/
theorem vyklad_uzaverka_navrhu_prodlouzeni :
    Kroky.navrhVcas true (den 2027 2 20) (some (den 2027 2 1)) (some (den 2027 2 8)) (den 2027 2 5) = true ∧
    Kroky.navrhVcas false (den 2027 2 20) (some (den 2027 2 1)) (some (den 2027 2 8)) (den 2027 2 5) = false := by
  decide +kernel

/-- Happy: běžný účastník musí dostat možnost vyjádřit se k podkladům. -/
theorem happy_vyjadreni_k_podkladum :
    Kroky.musiDatMoznostVyjadrit .ostatni = true := by decide +kernel

/-- Failing: žadatel, jemuž se plně vyhovuje, tuto možnost dostat nemusí. -/
theorem failing_vyjadreni_plne_vyhoveno :
    Kroky.musiDatMoznostVyjadrit .zadatelPlneVyhoveno = false := by decide +kernel

/-- Happy: e-mail v pátek 8. 1. 2027, potvrzení ve středu 13. 1. je pátý den, podání platí od 8. 1. -/
theorem happy_podani_potvrzeno_paty_den :
    Kroky.denPodani (den 2027 1 8) (.jinyProstredek (some (den 2027 1 13))) = some (den 2027 1 8) := by
  decide +kernel

/-- Failing: potvrzení ve čtvrtek 14. 1. je šestý den, podání neplatí. -/
theorem failing_podani_potvrzeno_sesty_den :
    Kroky.denPodani (den 2027 1 8) (.jinyProstredek (some (den 2027 1 14))) = none := by
  decide +kernel

/-- Happy: e-mail v pondělí 4. 1. 2027, pátý den je sobota, potvrzení v pondělí 11. 1. stačí. -/
theorem happy_podani_potvrzeni_posun_ze_soboty :
    Kroky.denPodani (den 2027 1 4) (.jinyProstredek (some (den 2027 1 11))) = some (den 2027 1 4) := by
  decide +kernel

/-- Happy: písemné podání je učiněno dnem, kdy došlo. -/
theorem happy_podani_pisemne :
    Kroky.denPodani (den 2027 1 4) .pisemne = some (den 2027 1 4) := by decide +kernel

/-- Happy: účastník nahlíží do běžné části spisu. -/
theorem happy_ucastnik_nahlizi :
    Kroky.smiNahlizet .ucastnik .bezna = true := by decide +kernel

/-- Failing: jiná osoba bez právního zájmu nebo vážného důvodu nahlížet nesmí. -/
theorem failing_jina_osoba_bez_duvodu :
    Kroky.smiNahlizet (.jina false true) .bezna = false := by decide +kernel

/-- Happy: zástupce po poučení nahlédne do chráněné části, kterou se prokazuje, ale kopii nedostane. -/
theorem happy_chraneny_dukaz_po_pouceni :
    Kroky.smiNahlizet .zastupce (.chranena true true) = true ∧
    Kroky.smiPoriditKopie .zastupce (.chranena true true) = false := by decide +kernel

/-- Happy: lhůta deset dnů od pondělí 4. 1. 2027 končí ve čtvrtek 14. 1., úkon ten den je včas. -/
theorem happy_ukon_posledni_den :
    Kroky.vcasUkon (Pravo.Spravni.Kroky.konecDny (den 2027 1 4) 10) none (den 2027 1 14) = true := by
  decide +kernel

/-- Happy: lhůta prodloužená do 25. 1. 2027, úkon 21. 1. je včas. -/
theorem happy_ukon_v_prodlouzene_lhute :
    Kroky.vcasUkon (Pravo.Spravni.Kroky.konecDny (den 2027 1 4) 10) (some (den 2027 1 25)) (den 2027 1 21) = true := by
  decide +kernel

/-- Failing: bez prodloužení je úkon v pátek 15. 1. 2027 opožděný. -/
theorem failing_ukon_po_lhute :
    Kroky.vcasUkon (Pravo.Spravni.Kroky.konecDny (den 2027 1 4) 10) none (den 2027 1 15) = false := by
  decide +kernel

/-- Failing: lhůta deset dnů od pondělí 4. 1. 2027 končí ve čtvrtek 14. 1. Účastník požádá
o prodloužení v úterý 12. 1., úřad žádost zamítne až ve středu 20. 1. Úkon provedený hned
následující den je opožděný, protože žádost běh lhůty nezastavila. -/
theorem failing_prodlouzeni_zamitnuto_po_konci :
    den 2027 1 12 < Pravo.Spravni.Kroky.konecDny (den 2027 1 4) 10 ∧
    Pravo.Spravni.Kroky.konecDny (den 2027 1 4) 10 < den 2027 1 20 ∧
    Kroky.vcasUkon (Pravo.Spravni.Kroky.konecDny (den 2027 1 4) 10) none (den 2027 1 21) = false := by
  decide +kernel

end Pravo.Spravni.Kus07
