import Pravo.Spravni.Kroky

-- Kus 14 správního řádu (500/2004 Sb.): ochrana proti nečinnosti a odvolání
-- (§ 80 až § 82, § 85 až § 87). Každá definice v Kroky odpovídá jednomu step.. v popisu kus14.flowbiz.

namespace Pravo.Spravni.Kus14
open Pravo.Spravni
open Pravo.Spravni.Kroky (konecDny)

/-- Opatření proti nečinnosti podle § 80 odst. 4. -/
inductive Opatreni where
  /-- Písm. a): příkaz nečinnému orgánu. -/
  | prikaz
  /-- Písm. b): nadřízený věc převezme. -/
  | prevzeti
  /-- Písm. c): pověření jiného orgánu. -/
  | povereni
  /-- Písm. d): prodloužení lhůty. -/
  | prodlouzeni
deriving DecidableEq, Repr

/-- V jakém rozsahu odvolání rozhodnutí napadá (§ 82 odst. 1 a 2). -/
inductive Rozsah where
  | celeRozhodnuti
  | jenNekteryVyrok
  | jenVedlejsiUstanoveni
  | jenOduvodneni
deriving DecidableEq, Repr

/-- Dvojí čtení podmínky „pro účastníky výhodnější“ v § 80 odst. 4 písm. d). -/
inductive VykladVyhodnosti where
  /-- Výhodné musí být pro každého účastníka. -/
  | proVsechny
  /-- Stačí, že je výhodné pro některého účastníka. -/
  | proNekoho
deriving DecidableEq, Repr

/-- Dvojí čtení slov „spolu s odvoláním“ v § 82 odst. 4 větě druhé. -/
inductive VykladSpolu where
  /-- Úkon musí být ve stejném podání jako odvolání. -/
  | stejnePodani
  /-- Stačí úkon učinit do konce lhůty k odvolání. -/
  | doKonceLhuty
deriving DecidableEq, Repr

/-- Dvojí čtení výhrady „ledaže s tím všichni … vyslovili souhlas“ v § 87. -/
inductive VykladSouhlasu where
  /-- Souhlas nahrazuje jen podmínku, že nevznikne újma. -/
  | jenUjma
  /-- Souhlas nahrazuje obě podmínky, i plné vyhovění odvolání. -/
  | obePodminky
deriving DecidableEq, Repr

namespace Kroky

/-- § 80 odst. 1: nečinnost nastane, když orgán do konce zákonné lhůty nevydal rozhodnutí.
Délku zákonné lhůty kus neurčuje, proto je jejím posledním dnem parametr `konecLhuty`. -/
def necinnostRozhodnuti (konecLhuty : Nat) (vydano : Option Nat) (dnes : Nat) : Bool :=
  match vydano with
  | some v => konecLhuty < v && konecLhuty < dnes
  | none => konecLhuty < dnes

/-- § 80 odst. 2: nečinnost nastane, když orgán nezahájí řízení z moci úřední do třiceti dnů
ode dne, kdy se dozvěděl o skutečnostech, které zahájení odůvodňují. -/
def necinnostZahajeni (dozvedel : Nat) (zahajeno : Option Nat) (dnes : Nat) : Bool :=
  let konec := konecDny dozvedel 30
  match zahajeno with
  | some z => konec < z && konec < dnes
  | none => konec < dnes

/-- § 80 odst. 3 věta druhá: účastník smí žádat o opatření proti nečinnosti až po uplynutí
lhůty pro vydání rozhodnutí. -/
def muzeZadatUcastnik (konecLhuty podani : Nat) : Bool :=
  konecLhuty < podani

/-- § 80 odst. 5: převzetí a pověření nelze použít vůči samosprávě v samostatné působnosti. -/
def lzeOpatreni (o : Opatreni) (samostatnaPusobnost : Bool) : Bool :=
  !(samostatnaPusobnost && (o == .prevzeti || o == .povereni))

/-- § 80 odst. 4 písm. d): prodloužení lhůty, lze-li čekat rozhodnutí v prodloužené lhůtě
a je-li to pro účastníky výhodnější. `vyhodne` říká pro každého účastníka, zda mu prodloužení
prospívá. Jak se podmínka čte při více účastnících, určuje `vyklad`. -/
def lzeProdlouzit (vyklad : VykladVyhodnosti) (predpoklad : Bool) (vyhodne : List Bool) : Bool :=
  predpoklad &&
    match vyklad with
    | .proVsechny => vyhodne.all id
    | .proNekoho => vyhodne.any id

/-- § 81 odst. 1 až 3: odvolat se lze, pokud to zákon nevylučuje, účastník se práva po
oznámení nevzdal a odvolání už jednou nevzal zpět. -/
def maPravoOdvolani (zakonVylucuje vzdalSe vzalZpet : Bool) : Bool :=
  !zakonVylucuje && !vzdalSe && !vzalZpet

/-- § 82 odst. 1: odvolání jen proti odůvodnění je nepřípustné. -/
def pripustnyRozsah (r : Rozsah) : Bool :=
  r != .jenOduvodneni

/-- § 82 odst. 2 věta druhá: když odvolání rozsah neuvádí, napadá celé rozhodnutí. -/
def napadenyRozsah (uvedeno : Option Rozsah) : Rozsah :=
  uvedeno.getD .celeRozhodnuti

/-- § 82 odst. 3: zbytek výroku nabývá právní moci, když odvolání míří jen na jeho část,
napadená část netvoří nedílný celek se zbytkem, nikomu nevznikne újma a povaha věci to dovolí. -/
def zbytekNabyvaPravniMoci (r : Rozsah) (nedilnyCelek ujma povahaDovoli : Bool) : Bool :=
  (r == .jenNekteryVyrok || r == .jenVedlejsiUstanoveni) && !nedilnyCelek && !ujma && povahaDovoli

/-- § 82 odst. 4 věta první a § 86 odst. 3: k novým skutečnostem a důkazům se přihlédne, jen
když je účastník nemohl uplatnit dříve. -/
def prihlednoutKNovemu (mohlDrive : Bool) : Bool :=
  !mohlDrive

/-- § 82 odst. 4 věta druhá: úkon, který účastník nesměl učinit v prvním stupni, musí učinit
spolu s odvoláním. Co znamená „spolu“, určuje `vyklad`. -/
def ukonSpoluSOdvolanim (vyklad : VykladSpolu) (odvolani ukon konecLhuty : Nat) : Bool :=
  match vyklad with
  | .stejnePodani => ukon == odvolani
  | .doKonceLhuty => ukon ≤ konecLhuty

/-- § 85 odst. 1: včas podané a přípustné odvolání má odkladný účinek, ledaže zákon stanoví
jinak nebo byl odkladný účinek vyloučen. -/
def odkladnyUcinek (vcas pripustne zakonJinak vylouceno : Bool) : Bool :=
  vcas && pripustne && !zakonJinak && !vylouceno

/-- § 85 odst. 2: odkladný účinek lze vyloučit pro naléhavý veřejný zájem, hrozbu vážné újmy
účastníkovi, nebo na žádost účastníka, když tím nevznikne újma jiným a není to proti veřejnému
zájmu. -/
def lzeVyloucitOdkladny (verejnyZajem hroziUjma zadost ujmaJinym protiVerejnemuZajmu : Bool) : Bool :=
  verejnyZajem || hroziUjma || (zadost && !ujmaJinym && !protiVerejnemuZajmu)

/-- § 86 odst. 2: stejnopis odvolání se rozesílá k vyjádření, jen když odvolání nebylo
opožděné ani nepřípustné. Lhůta k vyjádření nesmí být kratší než pět dnů. -/
def vyzvaKVyjadreni (opozdene nepripustne : Bool) (lhutaDny : Nat) : Bool :=
  !opozdene && !nepripustne && 5 ≤ lhutaDny

/-- § 87: orgán prvního stupně smí své rozhodnutí sám zrušit nebo změnit, když plně vyhoví
odvolání a nikomu nevznikne újma, ledaže všichni dotčení souhlasí. Na co se výhrada souhlasu
vztahuje, určuje `vyklad`. -/
def autoremedura (vyklad : VykladSouhlasu) (plneVyhovi ujma souhlasVsech : Bool) : Bool :=
  match vyklad with
  | .jenUjma => plneVyhovi && (!ujma || souhlasVsech)
  | .obePodminky => (plneVyhovi && !ujma) || souhlasVsech

end Kroky

open Kroky

/-- Happy: orgán se dozvěděl 10. 11. 2026, řízení zahájil 10. 12., tedy třicátý den, nečinnost nenastala. -/
theorem happy_zahajeni_tricaty_den :
    necinnostZahajeni (den 2026 11 10) (some (den 2026 12 10)) (den 2026 12 15) = false := by decide +kernel

/-- Failing: když řízení do 15. 12. nezahájil, je nečinný a nadřízený musí zasáhnout. -/
theorem failing_zahajeni_po_lhute :
    necinnostZahajeni (den 2026 11 10) none (den 2026 12 15) = true := by decide +kernel

/-- Happy: lhůta pro rozhodnutí skončila 30. 11. 2026, rozhodnutí přišlo 27. 11., nečinnost není. -/
theorem happy_rozhodnuti_vcas :
    necinnostRozhodnuti (den 2026 11 30) (some (den 2026 11 27)) (den 2026 12 15) = false := by decide +kernel

/-- Failing: bez rozhodnutí k 1. 12. je orgán nečinný. -/
theorem failing_rozhodnuti_nevydano :
    necinnostRozhodnuti (den 2026 11 30) none (den 2026 12 1) = true := by decide +kernel

/-- Failing: účastník žádá o opatření proti nečinnosti poslední den lhůty, je to předčasné. -/
theorem failing_zadost_predcasne :
    muzeZadatUcastnik (den 2026 11 30) (den 2026 11 30) = false := by decide +kernel

/-- Happy: den po uplynutí lhůty už žádat může. -/
theorem happy_zadost_po_lhute :
    muzeZadatUcastnik (den 2026 11 30) (den 2026 12 1) = true := by decide +kernel

/-- Failing: obci v samostatné působnosti nadřízený věc převzít nesmí. -/
theorem failing_prevzeti_samosprava :
    lzeOpatreni .prevzeti true = false := by decide +kernel

/-- Happy: příkaz k nápravě lze dát i obci v samostatné působnosti. -/
theorem happy_prikaz_samosprava :
    lzeOpatreni .prikaz true = true := by decide +kernel

/-- Výklad: žadateli prodloužení lhůty prospívá, sousedovi škodí. Podle jednoho čtení lhůtu
prodloužit lze, podle druhého ne. -/
theorem vyklad_prodlouzeni_dva_ucastnici :
    lzeProdlouzit .proNekoho true [true, false] = true ∧
    lzeProdlouzit .proVsechny true [true, false] = false := by decide +kernel

/-- Failing: odvolání vzaté zpět nejde podat znovu. -/
theorem failing_odvolani_po_zpetvzeti :
    maPravoOdvolani false false true = false := by decide +kernel

/-- Failing: odvolání jen proti odůvodnění je nepřípustné, a proto nemá odkladný účinek. -/
theorem failing_odvolani_jen_oduvodneni :
    odkladnyUcinek true (pripustnyRozsah .jenOduvodneni) false false = false := by decide +kernel

/-- Happy: odvolání bez uvedeného rozsahu napadá celé rozhodnutí a má odkladný účinek. -/
theorem happy_odvolani_bez_rozsahu :
    napadenyRozsah none = .celeRozhodnuti ∧
    odkladnyUcinek true (pripustnyRozsah (napadenyRozsah none)) false false = true := by decide +kernel

/-- Happy: odvolání míří jen na samostatný vedlejší výrok, zbytek nabývá právní moci. -/
theorem happy_castecna_pravni_moc :
    zbytekNabyvaPravniMoci .jenVedlejsiUstanoveni false false true = true := by decide +kernel

/-- Výklad: úřad účastníkovi v prvním stupni nedovolil navrhnout důkaz. Oznámeno 1. 12. 2026,
odvolání podal 3. 12., důkaz navrhl 10. 12., lhůta k odvolání běží do 16. 12. Podle jednoho
čtení je to pozdě, podle druhého včas. -/
theorem vyklad_ukon_po_odvolani :
    ukonSpoluSOdvolanim .stejnePodani (den 2026 12 3) (den 2026 12 10) (konecDny (den 2026 12 1) 15) = false ∧
    ukonSpoluSOdvolanim .doKonceLhuty (den 2026 12 3) (den 2026 12 10) (konecDny (den 2026 12 1) 15) = true := by decide +kernel

/-- Happy: na žádost účastníka lze odkladný účinek vyloučit, když nikomu neuškodí. -/
theorem happy_vylouceni_na_zadost :
    lzeVyloucitOdkladny false false true false false = true := by decide +kernel

/-- Failing: žádost účastníka nestačí, když by vyloučení poškodilo jiného účastníka. -/
theorem failing_vylouceni_ujma_jinym :
    lzeVyloucitOdkladny false false true true false = false := by decide +kernel

/-- Failing: lhůta čtyři dny k vyjádření k odvolání je kratší, než zákon dovoluje. -/
theorem failing_vyjadreni_ctyri_dny :
    vyzvaKVyjadreni false false 4 = false := by decide +kernel

/-- Happy: plné vyhovění odvolání bez újmy komukoli, úřad smí rozhodnutí sám změnit. -/
theorem happy_autoremedura :
    autoremedura .jenUjma true false false = true := by decide +kernel

/-- Výklad: úřad odvolání vyhoví jen zčásti a všichni dotčení souhlasí. Podle jednoho čtení
smí rozhodnutí sám změnit, podle druhého musí věc poslat odvolacímu orgánu. -/
theorem vyklad_autoremedura_castecne_se_souhlasem :
    autoremedura .obePodminky false false true = true ∧
    autoremedura .jenUjma false false true = false := by decide +kernel

end Pravo.Spravni.Kus14
