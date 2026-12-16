import Pravo.Spravni.Kroky

-- Zákon 151/2025 Sb., § 45 až 51: příjemce dávky, výplata, přímá úhrada bydlení, doplatek,
-- odejmutí a povinnosti domácnosti. Každá definice v jmenném prostoru Kroky odpovídá jednomu
-- step.. v popisu. Dny jsou pořadová čísla z kalendáře, měsíce pořadová čísla `rok * 12 + měsíc - 1`.

namespace Pravo.DavkaPomoci.Kus12
open Pravo.Spravni

/-- Pořadové číslo kalendářního měsíce. -/
def mesic (r m : Nat) : Nat := r * 12 + (m - 1)

/-- Poslední den kalendářního měsíce s pořadovým číslem `mi`. -/
def posledniDen (mi : Nat) : Nat :=
  let r := mi / 12
  let m := mi % 12 + 1
  den r m (dnuVMesici r m)

/-- Kalendářní měsíc, do kterého padne den `n`. -/
def mesicDne (n : Nat) : Nat := let x := zCisla n; mesic x.r x.m

/-- Den o `k` let dříve, 29. 2. se v nepřestupném roce mění na 28. 2. -/
def minusRoky (n k : Nat) : Nat :=
  let x := zCisla n
  let r := x.r - k
  (Datum.mk r x.m (min x.d (dnuVMesici r x.m))).cislo

/-- Jak počítat „dvanáctý kalendářní měsíc od měsíce“ v § 46 odst. 1. -/
inductive Pocitani where
  /-- Výchozí měsíc je první z dvanácti. -/
  | vcetne
  /-- Počítá se až od měsíce následujícího po výchozím. -/
  | bezVychoziho
deriving DecidableEq, Repr

/-- K čemu se v § 46 odst. 3 vztahuje „od kalendářního měsíce následujícího“. -/
inductive MesicZmeny where
  /-- Měsíc, ve kterém se dávka vyplácí. -/
  | vyplaty
  /-- Měsíc, za který dávka náleží (vyplácí se o měsíc později). -/
  | naroku
deriving DecidableEq, Repr

/-- Od kterého dne se v § 48 počítají tři roky nazpět. -/
inductive Pocatek where
  | zjisteni
  | zadost
deriving DecidableEq, Repr

/-- Co se stane s dávkou podle § 51 odst. 3. -/
inductive Dolozeni where
  | vPoradku
  | zastaveno
  | zaniklo
deriving DecidableEq, Repr

namespace Kroky

/-- § 45 odst. 2: zvláštního příjemce lze ustanovit, když by výplata nesplnila účel, poškodila
členy domácnosti nebo ji příjemce nemůže přijímat, a jen se souhlasem ustanovené osoby. -/
def lzeUstanovitZvlastniho (neucel poskozeni nemuzePrijimat souhlas : Bool) : Bool :=
  (neucel || poskozeni || nemuzePrijimat) && souhlas

/-- § 46 odst. 1 věta první: dávka za měsíc se vyplácí v měsíci bezprostředně následujícím. -/
def mesicVyplaty (mesicNaroku : Nat) : Nat := mesicNaroku + 1

/-- § 46 odst. 1 věta druhá: částky pod 300 Kč se sčítají a vyplatí se v měsíci po tom, kdy
součet dosáhne 300 Kč, nejpozději v dvanáctém měsíci od prvního měsíce pod 300 Kč. `castky`
jsou částky za měsíce od měsíce `prvni`. -/
def vyplataMalych (p : Pocitani) (prvni : Nat) (castky : List Nat) : Nat :=
  let strop := match p with
    | .vcetne => prvni + 11
    | .bezVychoziho => prvni + 12
  let rec go : List Nat → Nat → Nat → Option Nat
    | [], _, _ => none
    | c :: cs, k, s => if 300 ≤ s + c then some k else go cs (k + 1) (s + c)
  match go castky 0 0 with
  | some k => min (mesicVyplaty (prvni + k)) strop
  | none => strop

/-- § 46 odst. 3: po žádosti o změnu účtu jde výplata provedená v měsíci `vyplata` na nový účet
od měsíce následujícího po žádosti. Text neříká, zda jde o měsíc výplaty, nebo o měsíc,
za který dávka náleží, proto je to parametr. -/
def naNovyUcet (v : MesicZmeny) (mesicZadosti vyplata : Nat) : Bool :=
  match v with
  | .vyplaty => mesicZadosti + 1 ≤ vyplata
  | .naroku => mesicZadosti + 1 ≤ vyplata - 1

/-- § 47 odst. 1: přímá úhrada nákladů na bydlení nejvýše do výše dávky. -/
def primaUhrada (davka naklady : Nat) : Nat := min davka naklady

/-- § 47 odst. 3: přímá úhrada trvá, dokud domácnosti hrozí ztráta bydlení. -/
def trvaPrimaUhrada (hroziZtrata : Bool) : Bool := hroziZtrata

/-- § 48: doplatek se přizná od dne, od kterého dávka náležela, nejvýše 3 roky nazpět ode dne
zjištění Úřadem práce nebo ode dne podání žádosti. -/
def doplatekOd (p : Pocatek) (naleziOd zjisteno zadost : Nat) : Nat :=
  let rozhodny := match p with
    | .zjisteni => zjisteno
    | .zadost => zadost
  max naleziOd (minusRoky rozhodny 3)

/-- § 49: přeplacená dávka se odejme nebo sníží od měsíce po měsíci, za který byla vyplacena. -/
def odejmutiOd (posledniVyplaceny : Nat) : Nat := posledniVyplaceny + 1

/-- § 51 odst. 1: změnu je třeba ohlásit do 8 dnů ode dne, kdy k ní došlo. -/
def vcasOhlaseni (zmena ohlaseni : Nat) : Bool := ohlaseni ≤ Pravo.Spravni.Kroky.konecDny zmena 8

/-- § 51 odst. 2 a 3: doložit do konce prvního měsíce po skončení rozhodného období, jinak se
výplata zastaví, a do konce třetího měsíce, jinak nárok zaniká. Zda se konec měsíce posouvá
na pracovní den, text neříká, proto je to parametr `posun`. -/
def nasledekDolozeni (posun : Bool) (posledniMesicObdobi : Nat) (dolozeno : Option Nat) : Dolozeni :=
  let f := fun t => if posun then dalsiPracovni t else t
  let t1 := f (posledniDen (posledniMesicObdobi + 1))
  let t3 := f (posledniDen (posledniMesicObdobi + 3))
  match dolozeno with
  | some d => if d ≤ t1 then .vPoradku else if d ≤ t3 then .zastaveno else .zaniklo
  | none => .zaniklo

/-- § 51 odst. 4: výzvě vyhovět do 8 dnů od doručení, pokud orgán neurčil delší lhůtu. -/
def lhutaVyzvy (doruceni : Nat) (urcena : Option Nat) : Nat :=
  match urcena with
  | some k => Pravo.Spravni.Kroky.konecDny doruceni (max k 8)
  | none => Pravo.Spravni.Kroky.konecDny doruceni 8

/-- § 51 odst. 4 a 5: Úřad práce zamítne, odejme nebo sníží dávku, když povinnost nebyla
splněna v lhůtě a člen domácnosti byl na tento následek ve výzvě upozorněn. -/
def sankce (upozornen : Bool) (splneno : Option Nat) (lhuta : Nat) : Bool :=
  upozornen && match splneno with
    | some d => lhuta < d
    | none => true

end Kroky

open Kroky

/-- Happy: zvláštní příjemce, když by dávka nesloužila účelu a obec s ustanovením souhlasí. -/
theorem happy_zvlastni_prijemce_se_souhlasem :
    lzeUstanovitZvlastniho true false false true = true := by decide +kernel

/-- Failing: bez souhlasu ustanovené osoby zvláštního příjemce ustanovit nelze. -/
theorem failing_zvlastni_prijemce_bez_souhlasu :
    lzeUstanovitZvlastniho true true false false = false := by decide +kernel

/-- Happy: dávka za leden 2027 se vyplatí v únoru 2027. -/
theorem happy_vyplata_v_nasledujicim_mesici :
    mesicVyplaty (mesic 2027 1) = mesic 2027 2 := by decide +kernel

/-- Happy: 100 Kč měsíčně od ledna 2027, součet dosáhne 300 Kč v březnu, vyplatí se v dubnu. -/
theorem happy_male_castky_soucet :
    vyplataMalych .vcetne (mesic 2027 1) [100, 100, 100, 100] = mesic 2027 4 := by decide +kernel

/-- Výklad: 20 Kč měsíčně od ledna 2027 nikdy 300 Kč za rok nedá. Podle jednoho čtení se vyplatí
v prosinci 2027, podle druhého až v lednu 2028. -/
theorem vyklad_dvanacty_mesic :
    vyplataMalych .vcetne (mesic 2027 1) (List.replicate 14 20) = mesic 2027 12 ∧
    vyplataMalych .bezVychoziho (mesic 2027 1) (List.replicate 14 20) = mesic 2028 1 := by
  decide +kernel

/-- Výklad: žádost o nový účet podaná v lednu 2027. Výplata v únoru 2027 (za leden) jde podle
jednoho čtení už na nový účet, podle druhého ještě na starý, třeba zrušený. -/
theorem vyklad_zmena_uctu_unor :
    naNovyUcet .vyplaty (mesic 2027 1) (mesic 2027 2) = true ∧
    naNovyUcet .naroku (mesic 2027 1) (mesic 2027 2) = false := by decide +kernel

/-- Happy: nájem 9 000 Kč, dávka 6 000 Kč, přímo se uhradí 6 000 Kč. -/
theorem happy_prima_uhrada_do_vyse_davky :
    primaUhrada 6000 9000 = 6000 := by decide +kernel

/-- Happy: chyba od 1. 6. 2025, žádost 2. 3. 2026, doplatí se celé od 1. 6. 2025. -/
theorem happy_doplatek_cely :
    doplatekOd .zadost (den 2025 6 1) (den 2026 5 1) (den 2026 3 2) = den 2025 6 1 := by decide +kernel

/-- Failing: chyba od 1. 1. 2022, žádost 2. 3. 2026, doplatí se jen od 2. 3. 2023. -/
theorem failing_doplatek_starsi_nez_tri_roky :
    doplatekOd .zadost (den 2022 1 1) (den 2026 3 2) (den 2026 3 2) = den 2023 3 2 := by decide +kernel

/-- Výklad: chyba od 1. 1. 2023, žádost 2. 3. 2026, Úřad práce chybu potvrdí až 1. 3. 2027.
Podle žádosti se doplácí od 2. 3. 2023, podle zjištění až od 1. 3. 2024. -/
theorem vyklad_doplatek_zadost_nebo_zjisteni :
    doplatekOd .zadost (den 2023 1 1) (den 2027 3 1) (den 2026 3 2) = den 2023 3 2 ∧
    doplatekOd .zjisteni (den 2023 1 1) (den 2027 3 1) (den 2026 3 2) = den 2024 3 1 := by
  decide +kernel

/-- Happy: přeplatek vyplacený naposledy za březen 2027 se odejme od dubna 2027. -/
theorem happy_odejmuti_od_dalsiho_mesice :
    odejmutiOd (mesic 2027 3) = mesic 2027 4 := by decide +kernel

/-- Happy: změna v pondělí 4. 1. 2027, ohlášení v úterý 12. 1. je osmý den. -/
theorem happy_ohlaseni_osmy_den :
    vcasOhlaseni (den 2027 1 4) (den 2027 1 12) = true := by decide +kernel

/-- Failing: ohlášení ve středu 13. 1. 2027 je pozdě. -/
theorem failing_ohlaseni_devaty_den :
    vcasOhlaseni (den 2027 1 4) (den 2027 1 13) = false := by decide +kernel

/-- Happy: období končí dubnem 2027, doloženo 20. 5. 2027, vše v pořádku. -/
theorem happy_dolozeni_vcas :
    nasledekDolozeni false (mesic 2027 4) (some (den 2027 5 20)) = .vPoradku := by decide +kernel

/-- Failing: doloženo 15. 6. 2027, výplata se zastaví, nárok ještě trvá. -/
theorem failing_dolozeni_zastaveni :
    nasledekDolozeni false (mesic 2027 4) (some (den 2027 6 15)) = .zastaveno := by decide +kernel

/-- Výklad: třetí měsíc končí v sobotu 31. 7. 2027. Doložení v pondělí 2. 8. 2027 nárok zachová,
jen když se konec měsíce posouvá na pracovní den. Jinak nárok zanikl. -/
theorem vyklad_dolozeni_sobota :
    nasledekDolozeni true (mesic 2027 4) (some (den 2027 8 2)) = .zastaveno ∧
    nasledekDolozeni false (mesic 2027 4) (some (den 2027 8 2)) = .zaniklo := by decide +kernel

/-- Happy: výzva doručena v pondělí 1. 2. 2027, doklad 9. 2. je osmý den, sankce nebude. -/
theorem happy_vyzva_osmy_den :
    sankce true (some (den 2027 2 9)) (lhutaVyzvy (den 2027 2 1) none) = false := by decide +kernel

/-- Failing: doklad 10. 2. 2027 po lhůtě a s upozorněním ve výzvě, dávka se zamítne. -/
theorem failing_vyzva_pozde :
    sankce true (some (den 2027 2 10)) (lhutaVyzvy (den 2027 2 1) none) = true := by decide +kernel

/-- Happy: bez upozornění na následek ve výzvě sankce být nesmí. -/
theorem happy_vyzva_bez_upozorneni :
    sankce false none (lhutaVyzvy (den 2027 2 1) none) = false := by decide +kernel

/-- Sviňárna: orgán určí na vyšetření lhůtu do 1. 3. 2027, lékař má první volný termín až
15. 3. 2027. Člověk vyšetření nemohl stihnout, a přesto se dávka zamítne. -/
theorem failing_vysetreni_termin_lekare :
    sankce true (some (den 2027 3 15)) (den 2027 3 1) = true := by decide +kernel

end Pravo.DavkaPomoci.Kus12
