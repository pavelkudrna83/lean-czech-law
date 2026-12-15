import Pravo.Spravni.Kroky

-- Kus 04 správního řádu (500/2004 Sb.): doručování fyzickým osobám (§ 20), právnickým osobám
-- (§ 21), do ciziny (§ 22) a uložení písemnosti (§ 23). Každá definice v jmenném prostoru Kroky
-- odpovídá jednomu step.. v popisu kus04.flowbiz. Dny jsou pořadová čísla z Kalendar.lean.

namespace Pravo.Spravni.Kus04
open Pravo.Spravni

/-- Kam se fyzické osobě doručuje podle § 20 odst. 1. -/
inductive MistoFO where
  | adresaProDorucovani
  | trvalyPobyt
  | mistoPodnikani
  | elektronickaAdresa
  /-- Kdekoli jinde, kde doručovatel adresáta zastihne. -/
  | jinde
deriving DecidableEq, Repr

/-- Způsob předání písemnosti fyzické osobě podle § 20 odst. 2 až 4. -/
inductive ZpusobFO where
  | adresatovi
  /-- Jiné vhodné fyzické osobě, která souhlasí, že písemnost adresátovi předá. -/
  | nahradniOsobe (souhlas : Bool)
  /-- Vložení do domovní schránky nebo na jiné vhodné místo. -/
  | schranka
deriving DecidableEq, Repr

/-- Komu byla písemnost fyzické osobě skutečně předána a kdy. -/
inductive PrevzetiFO where
  | adresat (den : Nat)
  /-- Náhradní osoba písemnost převzala v den `prevzala` a adresátovi ji dala v den `predala`. -/
  | nahradniOsoba (prevzala predala : Nat)
deriving DecidableEq, Repr

/-- Kam se právnické osobě doručuje podle § 21 odst. 1. -/
inductive MistoPO where
  | adresaProDorucovani
  | sidlo
  | slozka
  | slozkaVCR
  | elektronickaAdresa
  /-- Doručení do ciziny podle § 22. -/
  | cizina
deriving DecidableEq, Repr

/-- Způsob předání písemnosti právnické osobě podle § 21 odst. 2, 4 a 5. -/
inductive ZpusobPO where
  /-- Orgán nebo osoba podle § 30, nebo osoba pověřená přijímat písemnosti. -/
  | opravnenaOsoba
  | razitkem
  | nahradniOsobe (souhlas : Bool)
  | schranka
deriving DecidableEq, Repr

/-- Výsledek doručování do ciziny podle § 22. -/
inductive VysledekCizina where
  | doruceno
  | opatrovnik
deriving DecidableEq, Repr

/-- Kdo písemnost doručuje. -/
inductive Dorucovatel where
  | spravniOrgan
  | obecniUrad
  | posta
  | policie
deriving DecidableEq, Repr

/-- Kde může být písemnost uložena podle § 23 odst. 3. -/
inductive MistoUlozeni where
  | uOrganu
  | obecniUrad
  | posta
deriving DecidableEq, Repr

namespace Kroky

/-- § 20 odst. 1: fyzické osobě se doručuje na adresu pro doručování, trvalý pobyt, ve věcech
podnikání do místa podnikání, přes datovou síť na elektronickou adresu a kdekoli, kde je
zastižena. -/
def mistoFO (m : MistoFO) (vecPodnikani presSit zastizena : Bool) : Bool :=
  match m with
  | .adresaProDorucovani => true
  | .trvalyPobyt => true
  | .mistoPodnikani => vecPodnikani
  | .elektronickaAdresa => presSit
  | .jinde => zastizena

/-- § 20 odst. 2: zmocněnec převezme písemnost do vlastních rukou jen na písemnou plnou moc
s úředně ověřeným podpisem, ověření není třeba u plné moci udělené před doručujícím orgánem. -/
def zmocnenecFO (pisemnaPlnaMoc overenyPodpis predOrganem : Bool) : Bool :=
  pisemnaPlnaMoc && (overenyPodpis || predOrganem)

/-- § 20 odst. 3 a 4: přípustný způsob předání. Odstavec 4 spojuje podmínky slovem „nebo“,
souběžný § 21 odst. 5 slovem „a“. Parametr `odst4JakoA` volí výklad. -/
def zpusobFO (vlastniRuce potvrzeni odst4JakoA : Bool) : ZpusobFO → Bool
  | .adresatovi => true
  | .nahradniOsobe s =>
      let odst4 := if odst4JakoA then !vlastniRuce && !potvrzeni else !vlastniRuce || !potvrzeni
      s && ((!vlastniRuce && potvrzeni) || odst4)
  | .schranka =>
      if odst4JakoA then !vlastniRuce && !potvrzeni else !vlastniRuce || !potvrzeni

/-- § 20 odst. 3: při předání náhradní osobě je písemnost doručena jejím převzetím, den, kdy ji
náhradní osoba adresátovi skutečně dá, text nezohledňuje. -/
def denDoruceniFO : PrevzetiFO → Nat
  | .adresat d => d
  | .nahradniOsoba p _ => p

/-- § 21 odst. 1: právnické osobě na adresu pro doručování, sídla nebo složky, jíž se řízení
týká, zahraniční na adresu složky v ČR, týká-li se její činnosti, jinak do ciziny podle § 22. -/
def mistoPO (m : MistoPO) (zahranicni tykaSeSlozky presSit : Bool) : Bool :=
  match m with
  | .adresaProDorucovani => true
  | .sidlo => !zahranicni
  | .slozka => !zahranicni && tykaSeSlozky
  | .slozkaVCR => zahranicni && tykaSeSlozky
  | .elektronickaAdresa => presSit
  | .cizina => zahranicni && !tykaSeSlozky

/-- § 21 odst. 2, 4 a 5: do vlastních rukou jen oprávněné osobě, jinak i razítkem adresáta
nebo náhradní osobě se souhlasem, do schránky jen bez vlastních rukou a bez potvrzení. -/
def zpusobPO (vlastniRuce potvrzeni : Bool) : ZpusobPO → Bool
  | .opravnenaOsoba => true
  | .razitkem => !vlastniRuce
  | .nahradniOsobe s => !vlastniRuce && s
  | .schranka => !vlastniRuce && !potvrzeni

/-- § 21 odst. 3: nepřítomnost nikoho v sídle není důvodem k prominutí zmeškání úkonu. -/
def duvodProPromineniPO (nikdoNaSidle : Bool) : Bool := !nikdoNaSidle

/-- § 22: do ciziny se doručuje poštou nebo pověřeným orgánem, když to nevyjde, úřad ustanoví
opatrovníka. -/
def postupCizina (podariloSe : Bool) : VysledekCizina :=
  if podariloSe then .doruceno else .opatrovnik

/-- § 23 odst. 1 a 2: písemnost se uloží, když nebyl zastižen nikdo, komu by šla doručit, a
nešlo ani jinak přípustně doručit. -/
def ulozit (zastizen jinyZpusob : Bool) : Bool := !zastizen && !jinyZpusob

/-- § 23 odst. 3: uložit lze vždy u orgánu, který písemnost vyhotovil, u obecního úřadu nebo
pošty jen tehdy, když doručují oni. -/
def pripustneUlozeni (kdo : Dorucovatel) (kde : MistoUlozeni) : Bool :=
  match kde with
  | .uOrganu => true
  | .obecniUrad => kdo == .obecniUrad
  | .posta => kdo == .posta

/-- § 23 odst. 4: po uplynutí patnácti dnů se nevyzvednutá písemnost vrací úřadu. Text lhůtu
počítá od chvíle, odkdy si lze písemnost vyzvednout. -/
def denVraceni (pripraveno : Nat) : Nat := pripraveno + 15

/-- § 23 odst. 4: adresát si písemnost vyzvedl ve lhůtě, ke které ho výzva vyzvala. -/
def vyzvednutoVcas (pripraveno vyzvednuto : Nat) : Bool :=
  pripraveno ≤ vyzvednuto && vyzvednuto ≤ denVraceni pripraveno

end Kroky

/-- Happy: § 20 odst. 1, ve věci podnikání lze fyzické osobě doručit do místa podnikání. -/
theorem happy_fo_misto_podnikani :
    Kroky.mistoFO .mistoPodnikani true false false = true := by decide +kernel

/-- Failing: § 20 odst. 1, mimo věci podnikání se do místa podnikání nedoručuje. -/
theorem failing_fo_misto_podnikani_mimo_podnikani :
    Kroky.mistoFO .mistoPodnikani false false false = false := by decide +kernel

/-- Happy: § 20 odst. 2, plná moc udělená přímo před doručujícím orgánem ověření nepotřebuje. -/
theorem happy_zmocnenec_plna_moc_pred_organem :
    Kroky.zmocnenecFO true false true = true := by decide +kernel

/-- Failing: § 20 odst. 2, písemná plná moc bez ověřeného podpisu nestačí. -/
theorem failing_zmocnenec_bez_overeni :
    Kroky.zmocnenecFO true false false = false := by decide +kernel

/-- Failing: § 20 odst. 3, rozhodnutí do vlastních rukou nejde předat sousedovi. -/
theorem failing_vlastni_ruce_sousedovi :
    Kroky.zpusobFO true true true (.nahradniOsobe true) = false := by decide +kernel

/-- Výklad: § 20 odst. 4 říká „nebo“, § 21 odst. 5 „a“. Písemnost s potvrzením převzetí, která
nejde do vlastních rukou, smí podle doslovného čtení skončit ve schránce, podle čtení s „a“ ne.
Právnické osobě ji do schránky vložit nelze. -/
theorem vyklad_schranka_nebo_a :
    Kroky.zpusobFO false true false .schranka = true ∧
    Kroky.zpusobFO false true true .schranka = false ∧
    Kroky.zpusobPO false true .schranka = false := by decide +kernel

/-- Happy: § 20 odst. 3 a 4, obyčejnou písemnost bez potvrzení lze vložit do schránky při obou
čteních. -/
theorem happy_obycejna_do_schranky :
    Kroky.zpusobFO false false false .schranka = true ∧
    Kroky.zpusobFO false false true .schranka = true := by decide +kernel

/-- Happy: výzva s osmidenní lhůtou převzatá adresátem v pátek 18. 12. 2026, úkon v pondělí
21. 12. je včas. -/
theorem happy_vyzva_prevzal_adresat :
    (den 2026 12 21 ≤ Pravo.Spravni.Kroky.konecDny
      (Kroky.denDoruceniFO (.adresat (den 2026 12 18))) 8) = true := by decide +kernel

/-- Sviňárna: § 20 odst. 3, soused převezme výzvu s osmidenní lhůtou v pondělí 7. 12. 2026 a
adresátovi ji dá až 18. 12. Lhůta skončila 15. 12., úkon 21. 12. je pozdě, i když adresát jednal
tři dny po tom, co výzvu dostal do ruky. -/
theorem svinarna_soused_preda_pozde :
    (den 2026 12 21 ≤ Pravo.Spravni.Kroky.konecDny
      (Kroky.denDoruceniFO (.nahradniOsoba (den 2026 12 7) (den 2026 12 18))) 8) = false := by
  decide +kernel

/-- Happy: § 21 odst. 1, zahraniční společnosti se ve věci její české pobočky doručuje na adresu
pobočky. -/
theorem happy_po_zahranicni_slozka :
    Kroky.mistoPO .slozkaVCR true true false = true := by decide +kernel

/-- Failing: § 21 odst. 1, zahraniční společnosti se mimo činnost české pobočky na pobočku
nedoručuje, jde se do ciziny. -/
theorem failing_po_zahranicni_mimo_slozku :
    Kroky.mistoPO .slozkaVCR true false false = false ∧
    Kroky.mistoPO .cizina true false false = true := by decide +kernel

/-- Failing: § 21 odst. 4 a 5, právnické osobě nejde rozhodnutí do vlastních rukou orazítkovat
cizí osobou ani vložit do schránky. -/
theorem failing_po_vlastni_ruce_razitkem :
    Kroky.zpusobPO true true .razitkem = false ∧
    Kroky.zpusobPO true true .schranka = false := by decide +kernel

/-- Failing: § 21 odst. 3, prázdné sídlo není důvodem k prominutí zmeškání. -/
theorem failing_po_prazdne_sidlo :
    Kroky.duvodProPromineniPO true = false := by decide +kernel

/-- Failing: § 22, nepodařené doručení do ciziny vede k opatrovníkovi. -/
theorem failing_cizina_opatrovnik :
    Kroky.postupCizina false = .opatrovnik := by decide +kernel

/-- Happy: § 23 odst. 1 a 3, adresát nezastižen, pošta písemnost uloží u sebe. -/
theorem happy_ulozeni_na_poste :
    Kroky.ulozit false false = true ∧
    Kroky.pripustneUlozeni .posta .posta = true := by decide +kernel

/-- Failing: § 23 odst. 3, když doručuje policie, na poště uložit nelze. -/
theorem failing_ulozeni_policie_na_poste :
    Kroky.pripustneUlozeni .policie .posta = false := by decide +kernel

/-- Happy: § 23 odst. 4 a § 24 odst. 1, uloženo od úterý 1. 12. 2026, vyzvednuto 8. 12.,
odvolání 23. 12. je včas. -/
theorem happy_vyzvednuti_do_deseti_dnu :
    Kroky.vyzvednutoVcas (den 2026 12 1) (den 2026 12 8) = true ∧
    Pravo.Spravni.Kroky.vcasOdvolani (den 2026 11 30)
      (Pravo.Spravni.Kroky.denDoruceni false (.ulozeno (den 2026 12 1) (some (den 2026 12 8))))
      (den 2026 12 23) = true := by decide +kernel

/-- Sviňárna: § 23 odst. 4, výzva dává patnáct dnů, adresát si písemnost vyzvedne 14. 12. 2026,
tedy ve lhůtě. Doručena je ale už 11. 12., lhůta k odvolání končí 28. 12. a odvolání 29. 12.,
patnáctý den od vyzvednutí, je pozdě. Výsledek je stejný při obou výkladech fikce. -/
theorem svinarna_vyzvednuti_ve_lhute_odvolani_pozde :
    Kroky.vyzvednutoVcas (den 2026 12 1) (den 2026 12 14) = true ∧
    Pravo.Spravni.Kroky.vcasOdvolani (den 2026 11 30)
      (Pravo.Spravni.Kroky.denDoruceni false (.ulozeno (den 2026 12 1) (some (den 2026 12 14))))
      (den 2026 12 29) = false ∧
    Pravo.Spravni.Kroky.vcasOdvolani (den 2026 11 30)
      (Pravo.Spravni.Kroky.denDoruceni true (.ulozeno (den 2026 12 1) (some (den 2026 12 14))))
      (den 2026 12 29) = false := by decide +kernel

/-- Failing: § 23 odst. 4, po patnácti dnech je písemnost zpět u úřadu. -/
theorem failing_vyzvednuti_po_lhute :
    Kroky.vyzvednutoVcas (den 2026 12 1) (den 2026 12 17) = false := by decide +kernel

end Pravo.Spravni.Kus04
