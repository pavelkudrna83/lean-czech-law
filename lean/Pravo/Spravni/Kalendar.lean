-- Kalendář pro počítání lhůt: datum jako pořadové číslo dne, den v týdnu a české svátky
-- podle zákona 245/2000 Sb. (odkaz pod čarou 25 v § 40 odst. 1 písm. c) správního řádu).

namespace Pravo.Spravni

structure Datum where
  r : Nat
  m : Nat
  d : Nat
deriving DecidableEq, Repr

def prestupny (r : Nat) : Bool := (r % 4 == 0 && r % 100 != 0) || r % 400 == 0

def dnuVMesici (r m : Nat) : Nat :=
  match m with
  | 2 => if prestupny r then 29 else 28
  | 4 | 6 | 9 | 11 => 30
  | _ => 31

/-- Pořadové číslo dne, den 0 je 1. 3. roku 0 gregoriánského kalendáře. -/
def Datum.cislo (x : Datum) : Nat :=
  let y := if x.m ≤ 2 then x.r - 1 else x.r
  let era := y / 400
  let yoe := y - era * 400
  let mp := (x.m + 9) % 12
  let doy := (153 * mp + 2) / 5 + x.d - 1
  era * 146097 + yoe * 365 + yoe / 4 - yoe / 100 + doy

/-- Datum z pořadového čísla dne. -/
def zCisla (z : Nat) : Datum :=
  let era := z / 146097
  let doe := z - era * 146097
  let yoe := (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
  let doy := doe - (365 * yoe + yoe / 4 - yoe / 100)
  let mp := (5 * doy + 2) / 153
  let d := doy - (153 * mp + 2) / 5 + 1
  let m := if mp < 10 then mp + 3 else mp - 9
  ⟨(yoe + era * 400) + (if m ≤ 2 then 1 else 0), m, d⟩

/-- Zkratka pro zápis data ve scénářích. -/
def den (r m d : Nat) : Nat := (Datum.mk r m d).cislo

/-- Den v týdnu, 0 je pondělí. Den 0 (1. 3. roku 0) byla středa. -/
def denTydne (n : Nat) : Nat := (n + 2) % 7

/-- Velikonoční neděle (anonymní gregoriánský algoritmus). -/
def velikonoce (y : Nat) : Datum :=
  let a := y % 19
  let b := y / 100
  let c := y % 100
  let d := b / 4
  let e := b % 4
  let f := (b + 8) / 25
  let g := (b - f + 1) / 3
  let h := (19 * a + b - d - g + 15) % 30
  let i := c / 4
  let k := c % 4
  let l := (32 + 2 * e + 2 * i - h - k) % 7
  let m := (a + 11 * h + 22 * l) / 451
  let t := h + l - 7 * m + 114
  ⟨y, t / 31, t % 31 + 1⟩

def pevneSvatky : List (Nat × Nat) :=
  [(1, 1), (5, 1), (5, 8), (7, 5), (7, 6), (9, 28), (10, 28), (11, 17), (12, 24), (12, 25), (12, 26)]

/-- Svátek podle zákona 245/2000 Sb.: pevná data, Velký pátek a Velikonoční pondělí. -/
def svatek (n : Nat) : Bool :=
  let x := zCisla n
  let v := (velikonoce x.r).cislo
  pevneSvatky.contains (x.m, x.d) || n + 2 == v || n == v + 1

def pracovni (n : Nat) : Bool := denTydne n < 5 && !svatek n

/-- Nejbližší pracovní den počínaje dnem `n`. Deset dní stačí, nejdelší řada volných dnů v roce má pět. -/
def dalsiPracovni (n : Nat) : Nat := go 10 n
where
  go : Nat → Nat → Nat
    | 0, n => n
    | k + 1, n => if pracovni n then n else go k (n + 1)

/-- Den, ve kterém lhůta skončí, když ji zákon neposune na pracovní den. -/
def pridejMesice (n k : Nat) : Nat :=
  let x := zCisla n
  let t := x.m - 1 + k
  let r := x.r + t / 12
  let m := t % 12 + 1
  (Datum.mk r m (min x.d (dnuVMesici r m))).cislo

/-- Posun na pracovní den lhůtu nikdy nezkrátí. -/
theorem dalsiPracovni_ge (n : Nat) : n ≤ dalsiPracovni n := by
  unfold dalsiPracovni
  suffices h : ∀ k n, n ≤ dalsiPracovni.go k n from h 10 n
  intro k
  induction k with
  | zero => intro n; simp [dalsiPracovni.go]
  | succ k ih =>
    intro n
    simp only [dalsiPracovni.go]
    split
    · exact Nat.le_refl n
    · exact Nat.le_trans (Nat.le_succ n) (ih (n + 1))

-- Kontrola kalendáře na známých datech.
example : denTydne (den 2026 12 15) = 1 := by decide +kernel
example : velikonoce 2027 = ⟨2027, 3, 28⟩ := by decide +kernel
example : svatek (den 2027 3 26) = true := by decide +kernel
example : svatek (den 2027 3 29) = true := by decide +kernel
example : svatek (den 2026 12 24) = true := by decide +kernel
example : zCisla (den 2028 2 29) = ⟨2028, 2, 29⟩ := by decide +kernel
example : dalsiPracovni (den 2026 12 24) = den 2026 12 28 := by decide +kernel

end Pravo.Spravni
