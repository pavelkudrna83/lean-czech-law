import Pravo.Spravni.Kroky

-- Pravidla § 14 až 16 zákona 151/2025 Sb. o pracovní aktivitě, osobním rozsahu a nároku
-- jednočlenné domácnosti. Každá definice v jmenném prostoru Kroky odpovídá jednomu step..
-- v popisu kus05.flowbiz.

namespace Pravo.DavkaPomoci.Kus05
open Pravo.Spravni

/-- Na jakém základě osoba pečuje o dítě podle § 14 odst. 1 písm. c). -/
inductive Pestoun where
  /-- Osoba s nárokem na odměnu pěstouna. -/
  | odmenaPestouna
  /-- Nezprostředkovaná pěstounská péče o nezletilé nezaopatřené dítě. -/
  | nezprostredkovana
  /-- Dítě svěřené do péče podle § 953 občanského zákoníku. -/
  | svereni953
deriving DecidableEq, Repr

/-- Proč byl člen domácnosti vyřazen z evidence uchazečů o zaměstnání. -/
inductive DuvodVyrazeni where
  /-- Nesplnil oznamovací povinnost nebo povinnost doložit skutečnosti. -/
  | oznamovaciPovinnost
  /-- Nedodržel režim dočasné neschopnosti uchazeče. -/
  | rezimNeschopnosti
  /-- Jiný důvod, na který výjimka v § 14 odst. 2 písm. b) nemíří. -/
  | jiny
deriving DecidableEq, Repr

/-- Pobytový status osoby podle § 15. -/
inductive Status where
  | trvalyPobyt
  | prominutyTrvalyPobyt
  | doplnkovaOchrana
  | rodinnyObcanaCR
  | rodinnyCizinceSTrvalym
  /-- Písmeno e), parametr říká, zda je osoba zaměstnaná, OSVČ nebo si postavení ponechává. -/
  | podlePredpisuEU (vydelecnePostaveni : Bool)
  /-- Písmeno f), parametr říká, zda je hlášena k pobytu déle než 3 měsíce. -/
  | obcanEU (nad3Mesice : Bool)
  | rodinnyEU
  | nezletilyVNahradniPeci
  | rezidentEU
  | mezinarodniSmlouva
  /-- Cizinec podle § 15 odst. 4 písm. a) až f). -/
  | jenBonus
  | jiny
deriving DecidableEq, Repr

namespace Kroky

/-- § 14 odst. 1 písm. a): pracovní vztah alespoň 30 hodin měsíčně. Zda se hodiny z více
vztahů sčítají, text nerozhoduje, proto je to parametr `secist`. -/
def pracovniVztahAktivni (hodiny : List Nat) (secist : Bool) : Bool :=
  if secist then decide (30 ≤ hodiny.foldl (· + ·) 0) else hodiny.any (fun h => decide (30 ≤ h))

/-- § 14 odst. 1 písm. c): podmínka nároku na příspěvek na úhradu potřeb dítěte je splněna,
když příspěvek náleží nebo nenáleží jen kvůli souběhu s důchodem nebo soudním výživným. -/
def narokNaPrispevekSplnen (nalezi soubeh : Bool) : Bool := nalezi || soubeh

/-- § 14 odst. 1 písm. c): měsíc, za který příspěvek „poprvé“ náležel. Zda se počítá první
dítě vůbec, nebo každé dítě zvlášť, text nerozhoduje, proto je to parametr `kazdeDite`. -/
def zacatekPodleDeti (prvniMesiceDeti : List Nat) (aktualniDite : Nat) (kazdeDite : Bool) : Nat :=
  if kazdeDite then aktualniDite else prvniMesiceDeti.foldl min aktualniDite

/-- § 14 odst. 1 písm. c): začátek dvou let, když příspěvek nikdy nenáležel jen kvůli souběhu.
Podle jednoho čtení lhůta nezačne vůbec, podle druhého začne prvním měsícem souběhu. -/
def zacatekDvouLet (prvniPrispevek prvniSoubeh : Option Nat) (fikceZahajuje : Bool) : Option Nat :=
  match prvniPrispevek with
  | some p => some p
  | none => if fikceZahajuje then prvniSoubeh else none

/-- § 14 odst. 1 písm. c): den `d` leží v době nejdéle 2 let od prvního dne měsíce `zacatek`.
Když lhůta nezačala, žádný strop se neuplatní. -/
def vLhuteDvouLet (zacatek : Option Nat) (d : Nat) : Bool :=
  match zacatek with
  | none => true
  | some z => decide (z ≤ d) && decide (d < pridejMesice z 24)

/-- § 14 odst. 1 písm. c): pracovní aktivita pěstouna. Zda podmínka příspěvku a dvouletý
strop platí i pro osobu s odměnou pěstouna, text nerozhoduje, proto je to parametr `iProOdmenu`. -/
def pestounAktivni (s : Pestoun) (narok : Bool) (zacatek : Option Nat) (iProOdmenu : Bool) (d : Nat) : Bool :=
  match s with
  | .odmenaPestouna => if iProOdmenu then narok && vLhuteDvouLet zacatek d else true
  | .nezprostredkovana => narok && vLhuteDvouLet zacatek d
  | .svereni953 => narok && vLhuteDvouLet zacatek d

/-- § 14 odst. 2: uchazeč o zaměstnání a nemocný se považují za pracovně aktivní, nemocný ale
ne, pokud byl vyřazen z evidence pro vyjmenované důvody nebo neplní povinnost podle § 53
odst. 3. Zda výjimka platí pro vyřazení kdykoli dříve, nebo jen během současné nemoci,
text nerozhoduje, proto je to parametr `jenBehemNemoci`. -/
def povazujeSeZaAktivniho (uchazec neschopen porusuje53 : Bool)
    (vyrazeni : Option (DuvodVyrazeni × Nat)) (zacatekNemoci : Nat) (jenBehemNemoci : Bool) : Bool :=
  let vyjimka : Bool :=
    match vyrazeni with
    | none => false
    | some (.jiny, _) => false
    | some (_, dv) => if jenBehemNemoci then decide (zacatekNemoci ≤ dv) else true
  uchazec || (neschopen && !porusuje53 && !vyjimka)

/-- § 15 odst. 3: bydliště má osoba, u které je dána aspoň jedna z vazeb na Českou republiku. -/
def maBydliste (zdrzujeSe vydelek rodina skola jineVazby : Bool) : Bool :=
  zdrzujeSe || vydelek || rodina || skola || jineVazby

/-- § 15 odst. 1, 2 a 4: osobní rozsah. Písmeno e) nepotřebuje bydliště, osoby podle
odstavce 4 mají nárok jen na dávku, jejíž součástí je pouze bonus na dítě. -/
def narokOsobniRozsah (s : Status) (bydliste jenBonusNaDite : Bool) : Bool :=
  match s with
  | .podlePredpisuEU v => v
  | .obcanEU nad3 => nad3 && bydliste
  | .jenBonus => bydliste && jenBonusNaDite
  | .jiny => false
  | _ => bydliste

/-- § 16: člen jednočlenné domácnosti, který není zranitelnou osobou, má nárok jen tehdy,
je-li pracovně aktivní. -/
def narokJednoclenne (pocetClenu : Nat) (zranitelna aktivni : Bool) : Bool :=
  pocetClenu != 1 || zranitelna || aktivni

end Kroky

open Kroky

/-- Happy: dohoda na 30 hodin měsíčně stačí k pracovní aktivitě. -/
theorem happy_vztah_30_hodin : pracovniVztahAktivni [30] false = true := by decide +kernel

/-- Failing: 29 hodin v jediném vztahu nestačí. -/
theorem failing_vztah_29_hodin : pracovniVztahAktivni [29] true = false := by decide +kernel

/-- Výklad: dvě dohody po 20 hodinách. Bez sčítání osoba aktivní není, se sčítáním je. -/
theorem vyklad_dve_dohody_po_20_hodinach :
    (pracovniVztahAktivni [20, 20] false, pracovniVztahAktivni [20, 20] true) = (false, true) := by
  decide +kernel

/-- Happy: dítě svěřené podle § 953 od ledna 2025, 15. 12. 2026 je osoba ještě aktivní. -/
theorem happy_sverene_dite_v_lhute :
    pestounAktivni .svereni953 (narokNaPrispevekSplnen true false) (some (den 2025 1 1)) false
      (den 2026 12 15) = true := by decide +kernel

/-- Happy: 31. 12. 2026 je poslední den dvou let od 1. 1. 2025. -/
theorem happy_sverene_dite_posledni_den :
    pestounAktivni .svereni953 true (some (den 2025 1 1)) false (den 2026 12 31) = true := by
  decide +kernel

/-- Failing: 1. 1. 2027 už dva roky uplynuly a osoba pracovně aktivní není. -/
theorem failing_sverene_dite_po_dvou_letech :
    pestounAktivni .svereni953 true (some (den 2025 1 1)) false (den 2027 1 1) = false := by
  decide +kernel

/-- Failing: příspěvek nenáleží z jiného důvodu než souběhu, podmínka splněna není. -/
theorem failing_bez_prispevku :
    pestounAktivni .nezprostredkovana (narokNaPrispevekSplnen false false) (some (den 2026 1 1))
      false (den 2026 12 15) = false := by decide +kernel

/-- Výklad: pěstoun s odměnou tři roky po prvním příspěvku. Když se strop týká jen dalších
skupin, je aktivní, když všech, není. -/
theorem vyklad_pestoun_s_odmenou_po_dvou_letech :
    (pestounAktivni .odmenaPestouna true (some (den 2023 9 1)) false (den 2026 12 15),
     pestounAktivni .odmenaPestouna true (some (den 2023 9 1)) true (den 2026 12 15)) = (true, false) := by
  decide +kernel

/-- Výklad: první svěřené dítě od března 2023, druhé od září 2026. Počítá-li se „poprvé“
od prvního dítěte, osoba v prosinci 2026 aktivní není, počítá-li se každé dítě zvlášť, je. -/
theorem vyklad_druhe_dite :
    (pestounAktivni .svereni953 true
        (some (zacatekPodleDeti [den 2023 3 1, den 2026 9 1] (den 2026 9 1) false)) false (den 2026 12 15),
     pestounAktivni .svereni953 true
        (some (zacatekPodleDeti [den 2023 3 1, den 2026 9 1] (den 2026 9 1) true)) false (den 2026 12 15))
      = (false, true) := by decide +kernel

/-- Výklad: příspěvek od ledna 2023 nikdy nenáležel kvůli soudnímu výživnému. Když lhůta
bez prvního příspěvku nezačne, je osoba aktivní bez omezení, když začne souběhem, už není. -/
theorem vyklad_prispevek_nikdy_nenalezel :
    (pestounAktivni .svereni953 (narokNaPrispevekSplnen false true)
        (zacatekDvouLet none (some (den 2023 1 1)) false) false (den 2026 12 15),
     pestounAktivni .svereni953 (narokNaPrispevekSplnen false true)
        (zacatekDvouLet none (some (den 2023 1 1)) true) false (den 2026 12 15)) = (true, false) := by
  decide +kernel

/-- Happy: uchazeč o zaměstnání se považuje za pracovně aktivního. -/
theorem happy_uchazec :
    povazujeSeZaAktivniho true false false none 0 true = true := by decide +kernel

/-- Failing: nemocný vyřazený během nemoci za porušení režimu neschopnosti aktivní není. -/
theorem failing_vyrazen_behem_nemoci :
    povazujeSeZaAktivniho false true false (some (.rezimNeschopnosti, den 2026 11 20))
      (den 2026 11 2) true = false := by decide +kernel

/-- Výklad: člověk vyřazený v květnu 2024 za nesplnění oznamovací povinnosti onemocní
v listopadu 2026. Podle čtení „kdykoli“ není aktivní a jako jednočlenná domácnost dávku
nedostane, podle čtení „jen během nemoci“ je aktivní a nárok má. -/
theorem vyklad_vyrazeni_pred_lety :
    (narokJednoclenne 1 false
        (povazujeSeZaAktivniho false true false (some (.oznamovaciPovinnost, den 2024 5 10))
          (den 2026 11 2) false),
     narokJednoclenne 1 false
        (povazujeSeZaAktivniho false true false (some (.oznamovaciPovinnost, den 2024 5 10))
          (den 2026 11 2) true)) = (false, true) := by decide +kernel

/-- Happy: osoba s trvalým pobytem, která zde žije s rodinou, je v osobním rozsahu. -/
theorem happy_trvaly_pobyt :
    narokOsobniRozsah .trvalyPobyt (maBydliste false false true false false) false = true := by
  decide +kernel

/-- Happy: pracující osoba s nárokem z předpisů EU bydliště nepotřebuje. -/
theorem happy_eu_bez_bydliste :
    narokOsobniRozsah (.podlePredpisuEU true) false false = true := by decide +kernel

/-- Failing: držitel zaměstnanecké karty nemá nárok na dávku, která obsahuje víc než bonus na dítě. -/
theorem failing_zamestnanecka_karta_cela_davka :
    narokOsobniRozsah .jenBonus true false = false := by decide +kernel

/-- Failing: jednočlenná domácnost, která není zranitelná ani pracovně aktivní, nárok nemá. -/
theorem failing_jednoclenna_neaktivni : narokJednoclenne 1 false false = false := by decide +kernel

/-- Happy: dvoučlenné domácnosti se § 16 netýká. -/
theorem happy_dvouclenna : narokJednoclenne 2 false false = true := by decide +kernel

end Pravo.DavkaPomoci.Kus05
