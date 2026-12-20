import Pravo.Cas

-- Ověřené příklady počítání času: přestupný rok, konec měsíce, víkend, svátek a přelom roku.

namespace Pravo.CasTesty

open Pravo.Spravni Pravo.Cas

/-- Lhůta 1 roku od 29. 2. 2028 končí 28. 2. 2029, kalendářní rok téhož dne končí 31. 12. 2028. -/
theorem rok_lhuty_neni_kalendarni_rok :
    (Lhuta.roky 1).konec (den 2028 2 29) = den 2029 2 28 ∧
    (KalendarniRok.zDne (den 2028 2 29)).konec = den 2028 12 31 := by decide +kernel

/-- Rok od obyčejného dne končí dnem stejného označení. -/
theorem rok_od_obycejneho_dne : (Lhuta.roky 1).konec (den 2026 3 10) = den 2027 3 10 := by decide +kernel

/-- Rok do přestupného roku není 365 dnů: od 1. 3. 2027 končí 1. 3. 2028, o den později. -/
theorem rok_pres_unor_prestupneho_roku :
    (Lhuta.roky 1).konecBezPosunu (den 2027 3 1) = den 2028 3 1 ∧
    (Lhuta.dny 365).konecBezPosunu (den 2027 3 1) = den 2028 2 29 := by decide +kernel

/-- Měsíc od 31. 1. končí posledním dnem února. -/
theorem mesic_od_konce_ledna :
    (Lhuta.mesice 1).konecBezPosunu (den 2027 1 31) = den 2027 2 28 ∧
    (Lhuta.mesice 1).konecBezPosunu (den 2028 1 31) = den 2028 2 29 := by decide +kernel

/-- Měsíc přes přelom roku. -/
theorem mesic_pres_silvestr : (Lhuta.mesice 1).konec (den 2026 12 15) = den 2027 1 15 := by decide +kernel

/-- Konec roční lhůty v sobotu 15. 1. 2028 se posouvá na pondělí 17. 1. Bez posunu zůstává sobota. -/
theorem rok_koncici_v_sobotu :
    (Lhuta.roky 1).konec (den 2027 1 15) = den 2028 1 17 ∧
    (Lhuta.roky 1).konecBezPosunu (den 2027 1 15) = den 2028 1 15 := by decide +kernel

/-- Konec lhůty na Štědrý den 2026 (čtvrtek) se posouvá přes svátky a víkend na pondělí 28. 12. -/
theorem lhuta_koncici_o_vanocich : (Lhuta.dny 10).konec (den 2026 12 14) = den 2026 12 28 := by decide +kernel

/-- Týdenní lhůta končí stejným dnem v týdnu. -/
theorem dva_tydny : (Lhuta.tydny 2).konec (den 2026 12 1) = den 2026 12 15 := by decide +kernel

/-- Silvestr a Nový rok patří do různých kalendářních roků, i když je mezi nimi jediný den. -/
theorem prelom_kalendarniho_roku :
    (KalendarniRok.zDne (den 2026 12 31)).obsahuje (den 2027 1 1) = false ∧
    (Lhuta.roky 1).vcas (den 2026 12 31) (den 2027 1 1) = true := by decide +kernel

/-- Patnáct kalendářních let po roce 2027 končí 31. 12. 2042, lhůta patnácti let od 10. 3. 2027 už 10. 3. 2042. -/
theorem patnact_kalendarnich_let :
    ((KalendarniRok.mk 2027).po 15).konec = den 2042 12 31 ∧
    (Lhuta.roky 15).konecBezPosunu (den 2027 3 10) = den 2042 3 10 := by decide +kernel

/-- Tři kalendářní měsíce před lednem 2027 začínají říjnem 2026. -/
theorem mesice_zpet_pres_rok :
    (KalendarniMesic.zDne (den 2027 1 20)).pred 3 = ⟨2026, 10⟩ ∧
    (KalendarniMesic.mk 2026 10).zacatek = den 2026 10 1 ∧
    (KalendarniMesic.mk 2028 2).konec = den 2028 2 29 := by decide +kernel

/-- Čtvrtletí před březnem 2027 je říjen až prosinec 2026. -/
theorem ctvrtleti_zpet :
    ((KalendarniCtvrtleti.zDne (den 2027 3 15)).pred 1).zacatek = den 2026 10 1 ∧
    ((KalendarniCtvrtleti.zDne (den 2027 3 15)).pred 1).konec = den 2026 12 31 := by decide +kernel

/-- Osmnáct let se dokončí v den narozenin, ne den předtím. -/
theorem osmnactiny :
    dokoncenychLet (den 2008 12 20) (den 2026 12 19) = 17 ∧
    dokoncenychLet (den 2008 12 20) (den 2026 12 20) = 18 := by decide +kernel

/-- Posun na pracovní den lhůtu nikdy nezkrátí. Platí pro každou lhůtu a každý den. -/
theorem posun_nezkracuje (l : Lhuta) (udalost : Nat) : l.konecBezPosunu udalost ≤ l.konec udalost :=
  dalsiPracovni_ge _

end Pravo.CasTesty
