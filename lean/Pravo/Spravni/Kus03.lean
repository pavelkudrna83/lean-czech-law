import Pravo.Spravni.Kroky

-- Kus 03 správního řádu (500/2004 Sb.): spis (§ 17), protokol (§ 18) a společná ustanovení
-- o doručování (§ 19). Každá definice v jmenném prostoru Kroky odpovídá jednomu step.. v popisu
-- kus03.flowbiz. Dny jsou pořadová čísla z Kalendar.lean.

namespace Pravo.Spravni.Kus03
open Pravo.Spravni

/-- Úkony, o kterých § 18 odst. 1 mluví. -/
inductive Ukon where
  | ustniJednani
  | ustniPodani
  | vyslechSvedka
  | vyslechZnalce
  | dukazListinou
  | ohledani
  | jinyUkon
deriving DecidableEq, Repr

/-- Druh opravy protokolu podle § 18 odst. 5 a 6. -/
inductive Oprava where
  /-- Zřejmá nesprávnost, typicky chyba v psaní nebo v počtech. -/
  | zrejma
  /-- Jakákoli jiná oprava. -/
  | jina
deriving DecidableEq, Repr

/-- Písemnosti, které § 19 odst. 4 jmenuje. -/
inductive Pisemnost where
  | podle59
  | podle72odst1
  | zvlastniZakon
  | jina
deriving DecidableEq, Repr

/-- Co úřad udělá po pokusu o doručení na elektronickou adresu podle § 19 odst. 9. -/
inductive PostupEl where
  | doruceno
  | dalsiPokus
  | jinakNezElektronicky
deriving DecidableEq, Repr

namespace Kroky

/-- § 17 odst. 2: dožádaný spis jde poštou jen službou, která stvrdí podání i dodání zásilky. -/
def sluzbaProDozadanySpis (stvrzeniPodani stvrzeniDodani : Bool) : Bool :=
  stvrzeniPodani && stvrzeniDodani

/-- § 17 odst. 4: úřad, který nevykonává spisovou službu, předá spis po právní moci rozhodnutí. -/
def predatSpis (vykonavaSpisovouSluzbu pravniMoc : Bool) : Bool :=
  !vykonavaSpisovouSluzbu && pravniMoc

/-- § 18 odst. 1: protokol se sepisuje vždy o ústním jednání, o podání, výslechu, listině a
ohledání jen mimo ústní jednání a o jiném úkonu, když při něm dojde ke styku s účastníky. -/
def sepsatProtokol (u : Ukon) (mimoJednani stykSUcastniky : Bool) : Bool :=
  match u with
  | .ustniJednani => true
  | .jinyUkon => stykSUcastniky
  | _ => mimoJednani

/-- § 18 odst. 5 a 6: o opravě zřejmé nesprávnosti s právním významem se účastníci vyrozumí.
O jiné opravě se rozhodne usnesením, které se pouze poznamená do spisu, vyrozumění text nežádá. -/
def vyrozumetOOprave (o : Oprava) (pravniVyznam : Bool) : Bool :=
  match o with
  | .zrejma => pravniVyznam
  | .jina => false

/-- § 19 odst. 4 a 5: do vlastních rukou se doručují písemnosti podle § 59, § 72 odst. 1 a
zvláštního zákona, jiné jen na pokyn úřední osoby nebo když hrozí vydání protistraně. -/
def doVlastnichRukou (p : Pisemnost) (narizeno hroziProtistrana : Bool) : Bool :=
  match p with
  | .jina => narizeno || hroziProtistrana
  | _ => true

/-- § 19 odst. 5: písemnost vydaná účastníkovi s protichůdným zájmem je doručena, jen když
adresát převzetí uzná nebo je z jeho postupu zjevné, že ji dostal. -/
def doruceniProtistranePlati (uznal zjevne : Bool) : Bool :=
  uznal || zjevne

/-- § 19 odst. 6: když je doklad o doručení pro řízení třeba a chybí, doručuje se znovu, ledaže
je doručení z postupu účastníka zjevné a lze pokračovat i bez dokladu. -/
def opakovatDoruceni (dokladTreba dokladJe zjevne lzeBezDokladu : Bool) : Bool :=
  dokladTreba && !dokladJe && !(zjevne && lzeBezDokladu)

/-- § 19 odst. 8 věta první: písemnost z odstavce 4 doručená na žádost jiným způsobem je
doručena třetím dnem ode dne odeslání. Zda se tento třetí den posouvá z víkendu nebo svátku
podle § 40 odst. 1 písm. c), text nerozhoduje, proto je to parametr `posun`. -/
def denDoruceniJinymZpusobem (posun : Bool) (odeslano : Nat) : Nat :=
  if posun then Pravo.Spravni.Kroky.konecDny odeslano 3 else odeslano + 3

/-- § 19 odst. 8 věta třetí: adresát musí převzetí na elektronickou adresu potvrdit nejpozději
následující pracovní den po odeslání. -/
def lhutaPotvrzeni (odeslano : Nat) : Nat :=
  dalsiPracovni (odeslano + 1)

/-- § 19 odst. 8 věta druhá a třetí: den doručení na elektronickou adresu. Potvrzení včas
doručuje dnem potvrzení. Text neříká, co znamená potvrzení po lhůtě, které přijde dřív než
náhradní doručení. Výklad `pozdniPlati` ho bere jako doručení, opačný výklad čeká na
náhradní doručení `nahradni`. -/
def denDoruceniEl (pozdniPlati : Bool) (odeslano : Nat) (potvrzeno : Option Nat)
    (nahradni : Nat) : Nat :=
  match potvrzeno with
  | some p =>
    if p ≤ lhutaPotvrzeni odeslano then p
    else if pozdniPlati then min p nahradni
    else nahradni
  | none => nahradni

/-- § 19 odst. 9: datová zpráva vrácená jako nedoručitelná vede k jednomu dalšímu pokusu,
po jeho neúspěchu se doručuje, jako by adresát o elektronickou adresu nežádal. -/
def postupPoNedorucitelne (cisloPokusu : Nat) (vratilaSe : Bool) : PostupEl :=
  if !vratilaSe then .doruceno
  else if cisloPokusu ≤ 1 then .dalsiPokus
  else .jinakNezElektronicky

end Kroky

/-- Happy: § 17 odst. 2, dožádaný spis poslaný doporučeně s dodejkou splňuje požadavek. -/
theorem happy_dozadany_spis_s_dodejkou :
    Kroky.sluzbaProDozadanySpis true true = true := by decide +kernel

/-- Failing: § 17 odst. 2, obyčejné psaní bez stvrzení dodání nestačí. -/
theorem failing_dozadany_spis_obycejne :
    Kroky.sluzbaProDozadanySpis true false = false := by decide +kernel

/-- Happy: § 17 odst. 4, obecní úřad bez spisové služby předá spis po právní moci. -/
theorem happy_predani_spisu_po_pravni_moci :
    Kroky.predatSpis false true = true := by decide +kernel

/-- Failing: § 17 odst. 4, před právní mocí se spis nepředává. -/
theorem failing_predani_spisu_pred_pravni_moci :
    Kroky.predatSpis false false = false := by decide +kernel

/-- Happy: § 18 odst. 1, o výslechu svědka mimo ústní jednání se sepisuje protokol. -/
theorem happy_protokol_vyslech_mimo_jednani :
    Kroky.sepsatProtokol .vyslechSvedka true false = true := by decide +kernel

/-- Failing: § 18 odst. 1, jiný úkon bez styku s účastníky protokol nevyžaduje. -/
theorem failing_protokol_jiny_ukon_bez_styku :
    Kroky.sepsatProtokol .jinyUkon true false = false := by decide +kernel

/-- Sviňárna: § 18 odst. 5 a 6, o opravě překlepu s právním významem se účastník dozví, o
věcné opravě protokolu s právním významem ne, usnesení se jen poznamená do spisu. -/
theorem svinarna_jina_oprava_bez_vyrozumeni :
    Kroky.vyrozumetOOprave .zrejma true = true ∧
    Kroky.vyrozumetOOprave .jina true = false := by decide +kernel

/-- Happy: § 19 odst. 4, rozhodnutí podle § 72 odst. 1 jde vždy do vlastních rukou. -/
theorem happy_rozhodnuti_do_vlastnich_rukou :
    Kroky.doVlastnichRukou .podle72odst1 false false = true := by decide +kernel

/-- Happy: § 19 odst. 5, písemnost převzatá protistranou platí, když ji adresát uzná. -/
theorem happy_protistrana_adresat_uznal :
    Kroky.doruceniProtistranePlati true false = true := by decide +kernel

/-- Failing: § 19 odst. 5, bez uznání a bez zjevného postupu adresáta doručeno není. -/
theorem failing_protistrana_neuznano :
    Kroky.doruceniProtistranePlati false false = false := by decide +kernel

/-- Failing: § 19 odst. 6, chybí dodejka a doručení není zjevné, doručuje se znovu. -/
theorem failing_bez_dokladu_znovu :
    Kroky.opakovatDoruceni true false false true = true := by decide +kernel

/-- Happy: § 19 odst. 8, odesláno v pondělí 7. 12. 2026, doručeno ve čtvrtek 10. 12.
Patnáctý den je svátek 25. 12., odvolání v pondělí 28. 12. je včas. -/
theorem happy_treti_den_odvolani_po_svatcich :
    Kroky.denDoruceniJinymZpusobem false (den 2026 12 7) = den 2026 12 10 ∧
    Pravo.Spravni.Kroky.vcasOdvolani (den 2026 12 7)
      (Kroky.denDoruceniJinymZpusobem false (den 2026 12 7)) (den 2026 12 28) = true := by
  decide +kernel

/-- Výklad: § 19 odst. 8, odesláno ve středu 9. 12. 2026, třetí den je sobota 12. 12. Bez
posunu lhůta k odvolání končí 28. 12. a odvolání 29. 12. je pozdě. S posunem na pondělí
14. 12. končí 29. 12. a je včas. -/
theorem vyklad_treti_den_v_sobotu :
    Pravo.Spravni.Kroky.vcasOdvolani (den 2026 12 9)
      (Kroky.denDoruceniJinymZpusobem false (den 2026 12 9)) (den 2026 12 29) = false ∧
    Pravo.Spravni.Kroky.vcasOdvolani (den 2026 12 9)
      (Kroky.denDoruceniJinymZpusobem true (den 2026 12 9)) (den 2026 12 29) = true := by
  decide +kernel

/-- Sviňárna: § 19 odst. 8, odesláno v pondělí 7. 12. 2026, pošta dopis doručí až v pátek
18. 12. Doručeno je ale už 10. 12., odvolání 4. 1. 2027 je pozdě, přestože od skutečného
převzetí by bylo včas. -/
theorem svinarna_pomala_posta_zkrati_lhutu :
    Pravo.Spravni.Kroky.vcasOdvolani (den 2026 12 7)
      (Kroky.denDoruceniJinymZpusobem true (den 2026 12 7)) (den 2027 1 4) = false ∧
    Pravo.Spravni.Kroky.vcasOdvolani (den 2026 12 7) (den 2026 12 18) (den 2027 1 4) = true := by
  decide +kernel

/-- Happy: § 19 odst. 8, e-mail odeslán v pátek 4. 12. 2026, adresát potvrdí v pondělí 7. 12.,
což je následující pracovní den, doručeno je 7. 12. -/
theorem happy_el_potvrzeno_v_pondeli :
    Kroky.lhutaPotvrzeni (den 2026 12 4) = den 2026 12 7 ∧
    Kroky.denDoruceniEl false (den 2026 12 4) (some (den 2026 12 7)) (den 2026 12 21)
      = den 2026 12 7 := by decide +kernel

/-- Výklad: § 19 odst. 8, adresát potvrdí až v úterý 8. 12., úřad pak doručí náhradně
21. 12. Podle jednoho čtení je doručeno 8. 12. a odvolání 5. 1. 2027 je pozdě, podle
druhého 21. 12. a stejné odvolání je včas. -/
theorem vyklad_pozdni_potvrzeni_el :
    Pravo.Spravni.Kroky.vcasOdvolani (den 2026 12 4)
      (Kroky.denDoruceniEl true (den 2026 12 4) (some (den 2026 12 8)) (den 2026 12 21))
      (den 2027 1 5) = false ∧
    Pravo.Spravni.Kroky.vcasOdvolani (den 2026 12 4)
      (Kroky.denDoruceniEl false (den 2026 12 4) (some (den 2026 12 8)) (den 2026 12 21))
      (den 2027 1 5) = true := by decide +kernel

/-- Happy: § 19 odst. 9, první vrácená datová zpráva vede k dalšímu pokusu. -/
theorem happy_el_prvni_vraceni_dalsi_pokus :
    Kroky.postupPoNedorucitelne 1 true = .dalsiPokus := by decide +kernel

/-- Failing: § 19 odst. 9, i druhý pokus se vrátil, elektronická cesta končí. -/
theorem failing_el_druhe_vraceni :
    Kroky.postupPoNedorucitelne 2 true = .jinakNezElektronicky := by decide +kernel

end Pravo.Spravni.Kus03
