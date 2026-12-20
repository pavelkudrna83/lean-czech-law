import Pravo.Spravni.Kalendar

-- Společný základ pro čas v předpisech. Lhůta, kalendářní rok a kalendářní měsíc jsou různé typy, takže
-- pravidlo, které čeká lhůtu jednoho roku, kalendářní rok nepřijme a naopak. Dny jsou pořadová čísla z Kalendar.lean.

namespace Pravo.Cas

open Pravo.Spravni

/-- Lhůta nebo doba, která běží od události. „Do 1 roku ode dne“ je `roky 1`, ne kalendářní rok. -/
inductive Lhuta where
  | dny (pocet : Nat)
  | tydny (pocet : Nat)
  | mesice (pocet : Nat)
  | roky (pocet : Nat)
  deriving DecidableEq, Repr

/-- Poslední den lhůty bez posunu na pracovní den. Den události se nepočítá, lhůta v měsících a letech končí
dnem stejného označení, a není-li v měsíci, posledním dnem měsíce. -/
def Lhuta.konecBezPosunu (l : Lhuta) (udalost : Nat) : Nat :=
  match l with
  | .dny n => udalost + n
  | .tydny n => udalost + 7 * n
  | .mesice n => pridejMesice udalost n
  | .roky n => pridejMesice udalost (12 * n)

/-- Poslední den procesní lhůty. Sobota, neděle a svátek se posouvají na nejbližší pracovní den. -/
def Lhuta.konec (l : Lhuta) (udalost : Nat) : Nat := dalsiPracovni (l.konecBezPosunu udalost)

/-- Úkon učiněný v den `den` je v procesní lhůtě od události. -/
def Lhuta.vcas (l : Lhuta) (udalost den : Nat) : Bool := den ≤ l.konec udalost

/-- Kalendářní rok od 1. ledna do 31. prosince. „V kalendářním roce“, „za kalendářní rok“. -/
structure KalendarniRok where
  rok : Nat
  deriving DecidableEq, Repr

namespace KalendarniRok

/-- Kalendářní rok, do kterého den patří. -/
def zDne (n : Nat) : KalendarniRok := ⟨(zCisla n).r⟩
def zacatek (k : KalendarniRok) : Nat := den k.rok 1 1
def konec (k : KalendarniRok) : Nat := den k.rok 12 31
def obsahuje (k : KalendarniRok) (n : Nat) : Bool := k.zacatek ≤ n && n ≤ k.konec
/-- Kalendářní rok o `n` let později. „Po dobu 3 kalendářních let následujících po roce“ končí dnem `(k.po 3).konec`. -/
def po (k : KalendarniRok) (n : Nat) : KalendarniRok := ⟨k.rok + n⟩
/-- Kalendářní rok o `n` let dříve. -/
def pred (k : KalendarniRok) (n : Nat) : KalendarniRok := ⟨k.rok - n⟩

end KalendarniRok

/-- Kalendářní měsíc od prvního do posledního dne. Měsíc je 1 až 12. -/
structure KalendarniMesic where
  rok : Nat
  mesic : Nat
  deriving DecidableEq, Repr

namespace KalendarniMesic

/-- Kalendářní měsíc, do kterého den patří. -/
def zDne (n : Nat) : KalendarniMesic := let d := zCisla n; ⟨d.r, d.m⟩
/-- Pořadí měsíce na časové ose, pro porovnání a rozdíly měsíců. -/
def poradi (k : KalendarniMesic) : Nat := k.rok * 12 + (k.mesic - 1)
def zPoradi (p : Nat) : KalendarniMesic := ⟨p / 12, p % 12 + 1⟩
def po (k : KalendarniMesic) (n : Nat) : KalendarniMesic := zPoradi (k.poradi + n)
def pred (k : KalendarniMesic) (n : Nat) : KalendarniMesic := zPoradi (k.poradi - n)
def zacatek (k : KalendarniMesic) : Nat := den k.rok k.mesic 1
def konec (k : KalendarniMesic) : Nat := den k.rok k.mesic (dnuVMesici k.rok k.mesic)
def obsahuje (k : KalendarniMesic) (n : Nat) : Bool := k.zacatek ≤ n && n ≤ k.konec

end KalendarniMesic

/-- Kalendářní čtvrtletí, 1 až 4. -/
structure KalendarniCtvrtleti where
  rok : Nat
  ctvrtleti : Nat
  deriving DecidableEq, Repr

namespace KalendarniCtvrtleti

def zDne (n : Nat) : KalendarniCtvrtleti := let d := zCisla n; ⟨d.r, (d.m - 1) / 3 + 1⟩
def po (k : KalendarniCtvrtleti) (n : Nat) : KalendarniCtvrtleti :=
  let p := k.rok * 4 + (k.ctvrtleti - 1) + n; ⟨p / 4, p % 4 + 1⟩
def pred (k : KalendarniCtvrtleti) (n : Nat) : KalendarniCtvrtleti :=
  let p := k.rok * 4 + (k.ctvrtleti - 1) - n; ⟨p / 4, p % 4 + 1⟩
def zacatek (k : KalendarniCtvrtleti) : Nat := (KalendarniMesic.mk k.rok (3 * (k.ctvrtleti - 1) + 1)).zacatek
def konec (k : KalendarniCtvrtleti) : Nat := (KalendarniMesic.mk k.rok (3 * k.ctvrtleti)).konec
def obsahuje (k : KalendarniCtvrtleti) (n : Nat) : Bool := k.zacatek ≤ n && n ≤ k.konec

end KalendarniCtvrtleti

/-- Počet dokončených let věku nebo trvání k danému dni. Rok se dokončí v den výročí. -/
def dokoncenychLet (od n : Nat) : Nat :=
  let a := zCisla od
  let b := zCisla n
  if b.m > a.m || (b.m == a.m && b.d ≥ a.d) then b.r - a.r else b.r - a.r - 1

end Pravo.Cas
