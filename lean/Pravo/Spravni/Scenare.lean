import Pravo.Spravni.Kroky

-- Scénáře k odvolani.flowbiz na skutečných datech. Happy scénář dopadne podle zákona dobře,
-- failing scénář ukazuje, kdy lhůta propadne. Každá věta se ověřuje výpočtem v jádru Lean.

namespace Pravo.Spravni.Scenare
open Pravo.Spravni Pravo.Spravni.Kroky

/-- Happy: převzato v úterý 1. 12. 2026, odvolání ve středu 16. 12. je patnáctý den. -/
theorem happy_odvolani_patnacty_den :
    vcasOdvolani (den 2026 11 30) (den 2026 12 1) (den 2026 12 16) = true := by decide +kernel

/-- Failing: o den později je odvolání opožděné. -/
theorem failing_odvolani_sestnacty_den :
    vcasOdvolani (den 2026 11 30) (den 2026 12 1) (den 2026 12 17) = false := by decide +kernel

/-- Happy: patnáctý den je sobota 19. 12., lhůta končí v pondělí 21. 12. -/
theorem happy_odvolani_posun_ze_soboty :
    vcasOdvolani (den 2026 12 1) (den 2026 12 4) (den 2026 12 21) = true := by decide +kernel

/-- Happy: patnáctý den je Štědrý den, po svátcích a víkendu lhůta končí v pondělí 28. 12. -/
theorem happy_odvolani_pres_vanoce :
    vcasOdvolani (den 2026 12 1) (den 2026 12 9) (den 2026 12 28) = true := by decide +kernel

/-- Happy: odvolání podané po vydání, ale před oznámením, je včas. -/
theorem happy_odvolani_pred_oznamenim :
    vcasOdvolani (den 2026 12 1) (den 2026 12 10) (den 2026 12 5) = true := by decide +kernel

/-- Failing: odvolání podané dřív, než bylo rozhodnutí vydáno, nejde. -/
theorem failing_odvolani_pred_vydanim :
    vcasOdvolani (den 2026 12 1) (den 2026 12 10) (den 2026 11 30) = false := by decide +kernel

/-- Happy: nevyzvednutá písemnost připravená v pondělí 30. 11. je doručena ve čtvrtek 10. 12. -/
theorem happy_fikce_vsedni_den :
    denDoruceni false (.ulozeno (den 2026 11 30) none) = den 2026 12 10 := by decide +kernel

/-- Výklad: písemnost připravená 9. 12. by fikcí byla doručena v sobotu 19. 12. Podle toho,
zda se desetidenní lhůta posouvá na pracovní den, je odvolání podané 5. 1. 2027 včas, nebo
pozdě. Text zákona mezi oběma možnostmi nerozhoduje. -/
theorem vyklad_fikce_v_sobotu :
    vcasOdvolani (den 2026 12 1) (denDoruceni false (.ulozeno (den 2026 12 9) none)) (den 2027 1 5) = false ∧
    vcasOdvolani (den 2026 12 1) (denDoruceni true (.ulozeno (den 2026 12 9) none)) (den 2027 1 5) = true := by
  decide +kernel

/-- Happy: vadné poučení bez opravného usnesení, odvolání devadesátý den (pondělí 1. 3. 2027). -/
theorem happy_vadne_pouceni_devadesaty_den :
    vcasOdvolaniVadnePouceni (den 2026 12 1) none (den 2027 3 1) = true := by decide +kernel

/-- Failing: opravné usnesení oznámené osmdesátý pátý den neprodlouží lhůtu přes devadesát dnů. -/
theorem failing_opravne_usneseni_pozde :
    vcasOdvolaniVadnePouceni (den 2026 12 1) (some (den 2027 2 24)) (den 2027 3 5) = false := by decide +kernel

/-- Soused, kterému úřad rozhodnutí neoznámil, rozhodnutí samo neviděl. Ostatním bylo oznámeno 10. 3. 2026. -/
def soused : Neoznameny := ⟨false, den 2027 3 1, none, den 2026 3 10⟩

/-- Failing (sviňárna): rozhodnutí bylo ostatním oznámeno 10. 3. 2026. Soused, kterému ho úřad neoznámil, se o něm dozvěděl
1. 3. 2027. Třicet dnů by měl do 31. 3., rok od oznámení ale končí už 10. 3. 2027, takže odvolání podané 15. 3. je pozdě. -/
theorem failing_rocni_strop_vedlejsiho_ucastnika :
    odvolaniNeoznameneho.dopada soused = true ∧
    odvolaniNeoznameneho.pouzij soused = some (den 2027 3 10) ∧
    vcasOdvolaniPodle84 soused (den 2027 3 15) = false := by decide +kernel

/-- Happy: tentýž soused podá odvolání poslední den roční lhůty. -/
theorem happy_posledni_den_roku : vcasOdvolaniPodle84 soused (den 2027 3 10) = true := by decide +kernel

/-- Výjimka § 84 odst. 1 věta druhá: na žadatele ani jiného hlavního účastníka roční strop nedopadá. -/
theorem vyjimka_hlavni_ucastnik :
    odvolaniNeoznameneho.dopada { soused with hlavniUcastnik := true } = false ∧
    vcasOdvolaniPodle84 { soused with hlavniUcastnik := true } (den 2027 3 15) = true := by decide +kernel

/-- Výjimka § 84 odst. 2: kdo se s rozhodnutím 1. 3. 2027 prokazatelně seznámil, má devadesát dnů jako při chybějícím
poučení, a odvolání 15. 3. je včas. -/
theorem vyjimka_prokazatelne_se_seznamil :
    odvolaniNeoznameneho.dopada { soused with seznamil := some (den 2027 3 1) } = false ∧
    vcasOdvolaniPodle84 { soused with seznamil := some (den 2027 3 1) } (den 2027 3 15) = true := by decide +kernel

end Pravo.Spravni.Scenare
