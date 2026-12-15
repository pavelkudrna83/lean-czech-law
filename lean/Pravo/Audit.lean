-- Kontrola axiomů: věta smí záviset jen na standardních axiomech Lean (propext, Classical.choice, Quot.sound).
-- Nesmí obsahovat sorry (sorryAx) ani výpočet mimo jádro (Lean.ofReduceBool z native_decide).
import Lean

open Lean Elab Command

elab "#jen_standardni_axiomy " ids:ident* : command => do
  for id in ids do
    let n ← liftCoreM <| realizeGlobalConstNoOverloadWithInfo id
    let axiomy ← Lean.collectAxioms n
    for a in axiomy do
      unless a == ``propext || a == ``Classical.choice || a == ``Quot.sound do
        throwError m!"Věta {n} závisí na nepovoleném axiomu {a}"
