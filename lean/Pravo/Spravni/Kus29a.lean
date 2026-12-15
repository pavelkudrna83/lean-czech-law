import Pravo.Spravni.Kroky

-- Přezkum, změna, výpověď a zrušení veřejnoprávní smlouvy (§ 165 až 167 správního řádu).
-- Každá definice v jmenném prostoru Kroky odpovídá jednomu step.. v popisu kus29a.flowbiz.

namespace Pravo.Spravni.Kus29a
open Pravo.Spravni

/-- Druh veřejnoprávní smlouvy podle paragrafu, podle kterého byla uzavřena. -/
inductive Druh where
  | p160
  | p161
  | p162
deriving DecidableEq, Repr

/-- Kdo přezkoumává soulad smlouvy s právními předpisy. -/
inductive Prezkoumava where
  /-- Správní orgán oprávněný řešit spor z veřejnoprávní smlouvy podle § 169 odst. 1. -/
  | sporovyOrgan
  /-- Správní orgán nadřízený orgánu, jehož souhlasu je třeba k uzavření smlouvy. -/
  | nadrizenySouhlasnemu
deriving DecidableEq, Repr

/-- Kdo se může stát účastníkem přezkumu smlouvy. -/
inductive Osoba where
  | smluvniStrana
  | souhlasnyOrgan
  | jina
deriving DecidableEq, Repr

/-- Důvod návrhu na zrušení smlouvy podle § 167 odst. 1 a jeho podmínky. -/
inductive Duvod where
  | dohodnuto (veSmlouve : Bool)
  | zmenaPomeru (podstatna nelzeSpravedlivePozadovat : Bool)
  | rozporSPredpisy
  | verejnyZajem
  | skryteSkutecnosti (bezZavineni prokazalZeByNeuzavrel : Bool)
deriving DecidableEq, Repr

/-- Jak ostatní smluvní strana reagovala na návrh na zrušení smlouvy. -/
inductive Odpoved where
  /-- Písemný souhlas došel navrhovateli v daný den. -/
  | souhlas (den : Nat)
  | nesouhlas
  /-- Strana nereagovala. -/
  | mlci
deriving DecidableEq, Repr

namespace Kroky

/-- § 165 odst. 1 a 7: soulad smlouvy s právními předpisy lze přezkoumat z moci úřední kdykoli
po jejím uzavření, správní orgán není vázán lhůtami § 96 odst. 1 a § 97 odst. 2. -/
def prezkumZMociUredni (uzavreni zahajeni : Nat) : Bool := uzavreni ≤ zahajeni

/-- § 165 odst. 1: strana, která není správním orgánem, může dát podnět k přezkumu do třiceti
dnů ode dne, kdy se o důvodu přezkumu dozvěděla. -/
def podnetStrany (jeSpravniOrgan : Bool) (dozvedela podani : Nat) : Bool :=
  !jeSpravniOrgan && podani ≤ Pravo.Spravni.Kroky.konecDny dozvedela 30

/-- § 165 odst. 2 a 3: zruší se jen ustanovení v rozporu s předpisy, ledaže je nelze oddělit
od ostatních, pak se zruší celá smlouva. Bez rozporu se neruší nic. -/
def rozsahZruseni (vadna vsechna : List Nat) (oddelitelna : Bool) : List Nat :=
  if vadna.isEmpty then [] else if oddelitelna then vadna else vsechna

/-- § 165 odst. 5: kdo je příslušný k přezkumu podle druhu smlouvy. -/
def prislusnyKPrezkumu : Druh → Prezkoumava
  | .p160 => .sporovyOrgan
  | .p161 => .sporovyOrgan
  | .p162 => .nadrizenySouhlasnemu

/-- § 165 odst. 6: účastníky přezkumu jsou smluvní strany a u smluv podle § 162 též orgán,
jehož souhlasu bylo třeba k uzavření. -/
def jeUcastnikPrezkumu (d : Druh) : Osoba → Bool
  | .smluvniStrana => true
  | .souhlasnyOrgan => d == .p162
  | .jina => false

/-- § 166 odst. 1: změna obsahu jen písemnou dohodou všech stran, a pokud byl k uzavření třeba
souhlas správního orgánu nebo třetí osoby, i s tímto souhlasem. -/
def zmenaPlatna (pisemna vsechnyStrany trebaSouhlas souhlasDan : Bool) : Bool :=
  pisemna && vsechnyStrany && (!trebaSouhlas || souhlasDan)

/-- § 166 odst. 2: výpověď jen písemně, jen byla-li ve smlouvě dohodnuta a byla-li dohodnuta
výpovědní lhůta. -/
def vypovedPlatna (pisemna dohodnuta lhutaDohodnuta : Bool) : Bool :=
  pisemna && dohodnuta && lhutaDohodnuta

/-- § 167 odst. 1: písemný návrh na zrušení smlouvy je přípustný jen z některého z pěti důvodů
a při splnění jejich podmínek. -/
def navrhPripustny (pisemny : Bool) : Duvod → Bool
  | .dohodnuto ve => pisemny && ve
  | .zmenaPomeru p n => pisemny && p && n
  | .rozporSPredpisy => pisemny
  | .verejnyZajem => pisemny
  | .skryteSkutecnosti z p => pisemny && z && p

/-- § 167 odst. 2: den, kdy navrhovateli došel poslední písemný souhlas, pokud souhlasily všechny ostatní strany. -/
def posledniSouhlas : List Odpoved → Option Nat
  | [] => none
  | [.souhlas d] => some d
  | .souhlas d :: xs =>
    match posledniSouhlas xs with
    | some e => some (max d e)
    | none => none
  | _ :: _ => none

/-- § 167 odst. 2: smlouva zaniká dnem, kdy navrhovateli došel písemný souhlas poslední ze stran.
Byl-li k uzavření třeba souhlas správního orgánu, je třeba i ke zrušení. Kdy smlouva zaniká,
když souhlas orgánu přijde později, text neříká, proto je to parametr `podleOrganu`. -/
def zanikDohodou (podleOrganu : Bool) (odpovedi : List Odpoved) (trebaOrgan : Bool)
    (souhlasOrganu : Option Nat) : Option Nat :=
  match posledniSouhlas odpovedi with
  | none => none
  | some p =>
    if !trebaOrgan then some p
    else match souhlasOrganu with
      | none => none
      | some o => if podleOrganu then some (max p o) else some p

/-- § 167 odst. 3: o zrušení může na žádost navrhovatele rozhodnout správní orgán, pokud některá
ze stran se zrušením nesouhlasí. -/
def lzeZadatOrgan (odpovedi : List Odpoved) : Bool :=
  odpovedi.any fun
    | .nesouhlas => true
    | _ => false

end Kroky

open Kroky

/-- Happy: strana se o důvodu dozvěděla v úterý 1. 12. 2026, podnět ve čtvrtek 31. 12. je třicátý den. -/
theorem happy_podnet_tricaty_den :
    podnetStrany false (den 2026 12 1) (den 2026 12 31) = true := by decide +kernel

/-- Failing: podnět podaný v pondělí 4. 1. 2027 je po lhůtě. -/
theorem failing_podnet_po_lhute :
    podnetStrany false (den 2026 12 1) (den 2027 1 4) = false := by decide +kernel

/-- Sviňárna: soukromá strana s podnětem po třiceti dnech neuspěje, úřad smí smlouvu z moci
úřední přezkoumat i deset let po uzavření. -/
theorem svinarna_lhuta_jen_pro_cloveka :
    podnetStrany false (den 2026 12 1) (den 2027 1 4) = false ∧
    prezkumZMociUredni (den 2026 6 1) (den 2036 6 2) = true := by decide +kernel

/-- Happy: oddělitelné vadné ustanovení číslo 3 se zruší samo. -/
theorem happy_zruseni_jen_vadneho :
    rozsahZruseni [3] [1, 2, 3, 4] true = [3] := by decide +kernel

/-- Failing: neoddělitelné vadné ustanovení strhne celou smlouvu. -/
theorem failing_zruseni_cele_smlouvy :
    rozsahZruseni [3] [1, 2, 3, 4] false = [1, 2, 3, 4] := by decide +kernel

/-- Happy: u smlouvy podle § 162 je účastníkem i orgán, který dával souhlas, a přezkoumává nadřízený. -/
theorem happy_ucastnik_souhlasny_organ :
    jeUcastnikPrezkumu .p162 .souhlasnyOrgan = true ∧
    prislusnyKPrezkumu .p162 = .nadrizenySouhlasnemu := by decide +kernel

/-- Failing: u smlouvy podle § 160 orgán, který dával souhlas, účastníkem přezkumu není. -/
theorem failing_ucastnik_160 :
    jeUcastnikPrezkumu .p160 .souhlasnyOrgan = false := by decide +kernel

/-- Failing: změna bez potřebného souhlasu správního orgánu neplatí. -/
theorem failing_zmena_bez_souhlasu :
    zmenaPlatna true true true false = false := by decide +kernel

/-- Failing: výpověď bez dohodnuté výpovědní lhůty nejde. -/
theorem failing_vypoved_bez_lhuty :
    vypovedPlatna true true false = false := by decide +kernel

/-- Happy: strana, která bez zavinění nevěděla o skryté skutečnosti a prokáže, že by smlouvu
neuzavřela, může navrhnout zrušení. -/
theorem happy_navrh_skryte_skutecnosti :
    navrhPripustny true (.skryteSkutecnosti true true) = true := by decide +kernel

/-- Failing: bez prokázání, že by smlouvu neuzavřela, návrh neprojde. -/
theorem failing_navrh_neprokazal :
    navrhPripustny true (.skryteSkutecnosti true false) = false := by decide +kernel

/-- Happy: dvě ostatní strany souhlasí 10. a 14. 12. 2026, smlouva zaniká 14. 12. -/
theorem happy_zanik_souhlasem :
    zanikDohodou false [.souhlas (den 2026 12 10), .souhlas (den 2026 12 14)] false none
      = some (den 2026 12 14) := by decide +kernel

/-- Failing: bez souhlasu potřebného správního orgánu smlouva nezanikne. -/
theorem failing_zanik_bez_organu :
    zanikDohodou false [.souhlas (den 2026 12 10)] true none = none := by decide +kernel

/-- Výklad: strana souhlasí 10. 12. 2026, správní orgán až 20. 1. 2027. Podle doslovného
znění smlouva zanikla už 10. 12., podle druhého čtení až 20. 1. -/
theorem vyklad_den_zaniku_se_souhlasem_organu :
    zanikDohodou false [.souhlas (den 2026 12 10)] true (some (den 2027 1 20))
      = some (den 2026 12 10) ∧
    zanikDohodou true [.souhlas (den 2026 12 10)] true (some (den 2027 1 20))
      = some (den 2027 1 20) := by decide +kernel

/-- Happy: druhá strana nesouhlasí, navrhovatel může žádat správní orgán. -/
theorem happy_nesouhlas_k_organu :
    lzeZadatOrgan [.nesouhlas] = true := by decide +kernel

/-- Netahlovina: druhá strana mlčí, smlouva nezanikla a cesta ke správnímu orgánu podle
doslovného znění otevřená není. -/
theorem vyklad_mlceni_bez_vychodiska :
    zanikDohodou false [.mlci] false none = none ∧
    lzeZadatOrgan [.mlci] = false := by decide +kernel

end Pravo.Spravni.Kus29a
