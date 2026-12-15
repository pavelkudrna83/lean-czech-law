-- Jádro důkazů kontroly českého práva v čistém Lean 4 (bez Mathlib). Osnova předpisu je seřazený
-- vyhledávací strom kódů kotev. Obecné věty níže zaručují, že výsledek hledání odpovídá obsahu stromu.

namespace Pravo

/-- Osnova předpisu jako vyhledávací strom kódů kotev. -/
inductive Strom where
  | prazdny : Strom
  | uzel : Strom → Nat → Strom → Strom

def Strom.obsahuje : Strom → Nat → Bool
  | .prazdny, _ => false
  | .uzel l k r, x => if Nat.blt x k then l.obsahuje x else if Nat.blt k x then r.obsahuje x else true

def Strom.prvky : Strom → List Nat
  | .prazdny => []
  | .uzel l k r => l.prvky ++ k :: r.prvky

/-- Strom je seřazený a všechny jeho prvky leží ostře mezi `lo` a `hi`. -/
def Strom.serazeny : Strom → Nat → Nat → Bool
  | .prazdny, _, _ => true
  | .uzel l k r, lo, hi => Nat.blt lo k && Nat.blt k hi && l.serazeny lo k && r.serazeny k hi

theorem Strom.meze : ∀ (t : Strom) (lo hi : Nat), t.serazeny lo hi = true → ∀ y ∈ t.prvky, lo < y ∧ y < hi
  | .prazdny, _, _, _, y, hy => by simp [Strom.prvky] at hy
  | .uzel l k r, lo, hi, h, y, hy => by
    simp only [Strom.serazeny, Bool.and_eq_true, Nat.blt_eq] at h
    obtain ⟨⟨⟨h1, h2⟩, hl⟩, hr⟩ := h
    simp only [Strom.prvky, List.mem_append, List.mem_cons] at hy
    rcases hy with hy | hy | hy
    · have := Strom.meze l lo k hl y hy; omega
    · omega
    · have := Strom.meze r k hi hr y hy; omega

/-- Když hledání v seřazeném stromu kód nenajde, kód ve stromu není. -/
theorem Strom.nenalezeno : ∀ (t : Strom) (lo hi x : Nat), t.serazeny lo hi = true → t.obsahuje x = false → x ∉ t.prvky
  | .prazdny, _, _, _, _, _ => by simp [Strom.prvky]
  | .uzel l k r, lo, hi, x, h, hx => by
    have h' := h
    simp only [Strom.serazeny, Bool.and_eq_true, Nat.blt_eq] at h'
    obtain ⟨⟨⟨_, _⟩, hl⟩, hr⟩ := h'
    simp only [Strom.prvky, List.mem_append, List.mem_cons]
    intro hm
    simp only [Strom.obsahuje] at hx
    by_cases a : Nat.blt x k = true
    · simp only [a, ite_true] at hx
      rcases hm with hm | hm | hm
      · exact Strom.nenalezeno l lo k x hl hx hm
      · simp [Nat.blt_eq] at a; omega
      · have := Strom.meze r k hi hr x hm; simp [Nat.blt_eq] at a; omega
    · by_cases b : Nat.blt k x = true
      · simp only [a, b, ite_true, ite_false, Bool.false_eq_true] at hx
        rcases hm with hm | hm | hm
        · have := Strom.meze l lo k hl x hm; simp [Nat.blt_eq] at b; omega
        · simp [Nat.blt_eq] at b; omega
        · exact Strom.nenalezeno r k hi x hr hx hm
      · simp only [a, b, ite_false, Bool.false_eq_true] at hx
        exact absurd hx (by simp)

/-- Když hledání kód najde, kód ve stromu je (platí i pro neseřazený strom). -/
theorem Strom.nalezeno : ∀ (t : Strom) (x : Nat), t.obsahuje x = true → x ∈ t.prvky
  | .prazdny, _, h => by simp [Strom.obsahuje] at h
  | .uzel l k r, x, h => by
    simp only [Strom.prvky, List.mem_append, List.mem_cons]
    simp only [Strom.obsahuje] at h
    by_cases a : Nat.blt x k = true
    · simp only [a, ite_true] at h; exact Or.inl (Strom.nalezeno l x h)
    · by_cases b : Nat.blt k x = true
      · simp only [a, b, ite_true, ite_false, Bool.false_eq_true] at h; exact Or.inr (Or.inr (Strom.nalezeno r x h))
      · simp [Nat.blt_eq] at a b; exact Or.inr (Or.inl (by omega))

/-- Kód kotvy: bajty UTF-8 jako číslo o základu 256 s vedoucí jedničkou (prosté zobrazení řetězců na čísla). -/
def kod (s : String) : Nat := s.toUTF8.foldl (fun a b => a * 256 + b.toNat) 1

end Pravo
