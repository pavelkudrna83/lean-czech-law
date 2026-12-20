-- Pravidlo předpisu jako data: na koho míří, které výjimky má a co říká. Výjimka je součást pravidla
-- a nese citaci ze zákona, takže jde programem porovnat s textem předpisu.

namespace Pravo

/-- Výjimka z pravidla: kotva ustanovení, doslovná citace a podmínka, kdy se výjimka použije. -/
structure Vyjimka (Situace : Type) where
  ustanoveni : String
  citace : String
  plati : Situace → Bool

/-- Pravidlo s okruhem situací, na které míří, se všemi výjimkami a s následkem. -/
structure Pravidlo (Situace Nasledek : Type) where
  ustanoveni : String
  plati : Situace → Bool
  vyjimky : List (Vyjimka Situace)
  nasledek : Situace → Nasledek

variable {S N : Type}

/-- Některá výjimka pravidla se na situaci použije. -/
def Pravidlo.vyjmuto (p : Pravidlo S N) (s : S) : Bool := p.vyjimky.any (·.plati s)

/-- Pravidlo na situaci dopadá: míří na ni a žádná výjimka ji nevyjímá. -/
def Pravidlo.dopada (p : Pravidlo S N) (s : S) : Bool := p.plati s && !p.vyjmuto s

/-- Následek pravidla. Když pravidlo na situaci nedopadá, žádný následek nemá. -/
def Pravidlo.pouzij (p : Pravidlo S N) (s : S) : Option N := if p.dopada s then some (p.nasledek s) else none

/-- Koho vyjímá kterákoli výjimka, na toho pravidlo nikdy nedopadá. -/
theorem Pravidlo.vyjimka_vyluci (p : Pravidlo S N) (s : S) (v : Vyjimka S) (h : v ∈ p.vyjimky) (hs : v.plati s = true) :
    p.dopada s = false := by
  have : p.vyjmuto s = true := List.any_eq_true.mpr ⟨v, h, hs⟩
  simp [Pravidlo.dopada, this]

end Pravo
