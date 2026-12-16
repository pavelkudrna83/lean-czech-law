import Pravo.Spravni.Kroky

-- Zákon 151/2025 Sb. o dávce státní sociální pomoci, § 52 až § 56: pracovní neschopnost
-- pro účely dávky a veřejná služba. Každá definice v jmenném prostoru Kroky odpovídá jednomu
-- step.. v popisu kus13.flowbiz. Dny jsou pořadová čísla z Pravo.Spravni.Kalendar.

namespace Pravo.DavkaPomoci.Kus13
open Pravo.Spravni

/-- Od kterého dne se počítá 380 dní podle § 54 odst. 2. Text to neříká. -/
inductive Pocatek380 where
  /-- Od vzniku pracovní neschopnosti uvedeného v potvrzení. -/
  | vznikNeschopnosti
  /-- Od doložení pracovní neschopnosti Úřadu práce. -/
  | dolozeniUradu
deriving DecidableEq, Repr

/-- Komu se doručuje stejnopis záznamu o porušení povinnosti. -/
inductive Adresat where
  | clenDomacnosti
  | poskytovatelZdravotnichSluzeb
deriving DecidableEq, Repr

/-- Kdo uzavírá pojistnou smlouvu pro osobu vykonávající veřejnou službu. -/
inductive Pojistitel where
  | uradPrace
deriving DecidableEq, Repr

namespace Kroky

/-- § 52 odst. 1: potvrzení o pracovní neschopnosti pro účely dávky dostane na žádost člen
domácnosti, který není uchazečem o zaměstnání a pro nemoc nebo úraz nemůže vykonávat pracovní
aktivitu. -/
def narokNaPotvrzeniPN (uchazec neschopen zadost : Bool) : Bool :=
  !uchazec && neschopen && zadost

/-- § 52 odst. 2: potvrzení obsahuje místo pobytu, rozsah a dobu vycházek a údaje o vzniku
a trvání pracovní neschopnosti. -/
def uplnePotvrzeni (mistoPobytu vychazky vznikATrvani : Bool) : Bool :=
  mistoPobytu && vychazky && vznikATrvani

/-- § 52 odst. 4: potvrzení o ošetření nebo vyšetření dostane na žádost jen ten, komu bylo
vydáno potvrzení o pracovní neschopnosti a kdo byl u poskytovatele ošetřen nebo vyšetřen. -/
def narokNaPotvrzeniOsetreni (maPotvrzeniPN osetren zadost : Bool) : Bool :=
  maPotvrzeniPN && osetren && zadost

/-- § 53 odst. 1: na výzvu Úřadu práce se člen domácnosti musí podrobit vyšetření u určeného
poskytovatele. -/
def musiNaVysetreni (vyzvaUradu : Bool) : Bool := vyzvaUradu

/-- Pomocná funkce: `k`-tý pracovní den po dni `n`, den `n` se nepočítá. -/
def pridejPracovni (n k : Nat) : Nat := go (k * 10 + 10) n k
where
  go : Nat → Nat → Nat → Nat
    | 0, n, _ => n
    | _, n, 0 => n
    | f + 1, n, k + 1 => if pracovni (n + 1) then go f (n + 1) k else go f (n + 1) (k + 1)

/-- § 53 odst. 2: poslední den, kdy lze potvrzení odeslat. Zda se den vydání počítá jako
první ze tří pracovních dnů, text nerozhoduje, proto je to parametr `vcetneDneVydani`. -/
def konecOdeslani (vcetneDneVydani : Bool) (vydani : Nat) : Nat :=
  if vcetneDneVydani && pracovni vydani then pridejPracovni vydani 2 else pridejPracovni vydani 3

/-- § 53 odst. 2: potvrzení je odesláno včas, když odešlo nejdřív v den vydání a nejpozději
poslední den lhůty. -/
def vcasOdeslani (vcetneDneVydani : Bool) (vydani odeslani : Nat) : Bool :=
  vydani ≤ odeslani && odeslani ≤ konecOdeslani vcetneDneVydani vydani

/-- § 53 odst. 3: člen domácnosti dodržuje režim, když je v místě pobytu z potvrzení, nebo
je mimo něj v rámci povolených vycházek. -/
def dodrzujeRezim (vMistePobytu vRamciVychazek : Bool) : Bool :=
  vMistePobytu || vRamciVychazek

/-- § 54 odst. 1: když Úřad práce zjistí porušení povinnosti, doručí stejnopis záznamu členu
domácnosti a jeho poskytovateli zdravotních služeb. -/
def adresatiZaznamu (poruseni : Bool) : List Adresat :=
  if poruseni then [.clenDomacnosti, .poskytovatelZdravotnichSluzeb] else []

/-- § 54 odst. 2: Úřad práce smí nařídit kontrolní vyšetření až po uplynutí 380 kalendářních
dní. Od čeho se dny počítají, text neříká, proto je to parametr `pocatek`. -/
def muzeOveritTrvani (pocatek : Pocatek380) (vznik dolozeni dnes : Nat) : Bool :=
  let start := match pocatek with
    | .vznikNeschopnosti => vznik
    | .dolozeniUradu => dolozeni
  start + 380 < dnes

/-- § 55 odst. 1: kdo může vykonávat veřejnou službu. -/
def muzeVykonavatVS (problemySeZamestnanim uchazec podpora zranitelna narokSeSlozkou : Bool) : Bool :=
  problemySeZamestnanim && ((uchazec && !podpora) || (!zranitelna && narokSeSlozkou))

/-- § 55 odst. 3: za výkon veřejné služby nenáleží odměna. -/
def odmenaZaVS (_hodin : Nat) : Nat := 0

/-- § 56 odst. 1: smlouva o výkonu veřejné služby je písemná a obsahuje identifikaci člena
domácnosti, místo, předmět a dobu výkonu. -/
def uplnaSmlouva (pisemna identifikace misto predmet doba : Bool) : Bool :=
  pisemna && identifikace && misto && predmet && doba

/-- § 56 odst. 3 a odst. 4 písm. d): pojištění uzavře Úřad práce, pokud se s obcí nebo další
osobou nedohodne jinak. Pro případ dohody jinak zákon nikoho neurčuje. -/
def kdoPojisti (dohodaJinak : Bool) : Option Pojistitel :=
  if dohodaJinak then none else some .uradPrace

/-- § 56 odst. 6: příspěvek na ochranné pomůcky ve výši nákladů, nejvýše 1 000 Kč. -/
def prispevek (naklady : Nat) : Nat := min naklady 1000

/-- § 56 odst. 6: příspěvek na jednu osobu za několik smluv. Zda je strop 1 000 Kč na osobu
jednou, nebo za každou smlouvu, text nerozhoduje, proto je to parametr `jednouNaOsobu`. -/
def prispevekNaOsobu (jednouNaOsobu : Bool) (naklady : List Nat) : Nat :=
  if jednouNaOsobu then prispevek (naklady.foldl (· + ·) 0)
  else (naklady.map prispevek).foldl (· + ·) 0

end Kroky

open Kroky

/-- Happy: člen domácnosti, který není uchazečem, je nemocný a požádá, potvrzení dostane. -/
theorem happy_potvrzeni_na_zadost :
    narokNaPotvrzeniPN false true true = true := by decide +kernel

/-- Failing: uchazeč o zaměstnání potvrzení pro účely dávky nedostane. -/
theorem failing_potvrzeni_uchazec :
    narokNaPotvrzeniPN true true true = false := by decide +kernel

/-- Failing: bez potvrzení o pracovní neschopnosti nevznikne nárok na potvrzení o ošetření. -/
theorem failing_osetreni_bez_potvrzeni_PN :
    narokNaPotvrzeniOsetreni false true true = false := by decide +kernel

/-- Happy: potvrzení vydané v pondělí 7. 12. 2026 a odeslané ve středu 9. 12. je včas při
obou výkladech. -/
theorem happy_odeslani_ve_stredu :
    vcasOdeslani false (den 2026 12 7) (den 2026 12 9) = true ∧
    vcasOdeslani true (den 2026 12 7) (den 2026 12 9) = true := by decide +kernel

/-- Failing: potvrzení vydané v pondělí 7. 12. 2026 a odeslané v pátek 11. 12. je pozdě při
obou výkladech. -/
theorem failing_odeslani_v_patek :
    vcasOdeslani false (den 2026 12 7) (den 2026 12 11) = false ∧
    vcasOdeslani true (den 2026 12 7) (den 2026 12 11) = false := by decide +kernel

/-- Výklad: potvrzení vydané ve středu 23. 12. 2026 a odeslané ve středu 30. 12. Když se den
vydání nepočítá, lhůta končí 30. 12. a je to včas. Když se počítá, končí 29. 12. a je to pozdě. -/
theorem vyklad_odeslani_den_vydani :
    konecOdeslani false (den 2026 12 23) = den 2026 12 30 ∧
    konecOdeslani true (den 2026 12 23) = den 2026 12 29 ∧
    vcasOdeslani false (den 2026 12 23) (den 2026 12 30) = true ∧
    vcasOdeslani true (den 2026 12 23) (den 2026 12 30) = false := by decide +kernel

/-- Happy: kdo je mimo místo pobytu v rámci povolené vycházky, povinnost neporušuje. -/
theorem happy_rezim_vychazka :
    dodrzujeRezim false true = true := by decide +kernel

/-- Failing: kdo je mimo místo pobytu mimo povolené vycházky, povinnost porušuje a záznam jde
jemu i lékaři. -/
theorem failing_rezim_poruseni :
    dodrzujeRezim false false = false ∧
    adresatiZaznamu true = [.clenDomacnosti, .poskytovatelZdravotnichSluzeb] := by decide +kernel

/-- Happy: neschopnost vznikla 5. 1. 2026 a byla doložena 2. 2. 2026. Dne 1. 3. 2027 může úřad
nařídit kontrolní vyšetření při obou výkladech. -/
theorem happy_overeni_po_380_dnech :
    muzeOveritTrvani .vznikNeschopnosti (den 2026 1 5) (den 2026 2 2) (den 2027 3 1) = true ∧
    muzeOveritTrvani .dolozeniUradu (den 2026 1 5) (den 2026 2 2) (den 2027 3 1) = true := by
  decide +kernel

/-- Failing: dne 1. 12. 2026 ještě 380 dní neuplynulo při žádném výkladu. -/
theorem failing_overeni_predcasne :
    muzeOveritTrvani .vznikNeschopnosti (den 2026 1 5) (den 2026 2 2) (den 2026 12 1) = false ∧
    muzeOveritTrvani .dolozeniUradu (den 2026 1 5) (den 2026 2 2) (den 2026 12 1) = false := by
  decide +kernel

/-- Výklad: neschopnost vznikla 5. 1. 2026 a úřadu byla doložena 2. 2. 2026. Dne 25. 1. 2027
smí úřad člověka poslat na kontrolu, počítá-li se od vzniku, ale nesmí, počítá-li se od doložení. -/
theorem vyklad_380_dni_od_ceho :
    muzeOveritTrvani .vznikNeschopnosti (den 2026 1 5) (den 2026 2 2) (den 2027 1 25) = true ∧
    muzeOveritTrvani .dolozeniUradu (den 2026 1 5) (den 2026 2 2) (den 2027 1 25) = false := by
  decide +kernel

/-- Happy: uchazeč bez podpory v nezaměstnanosti, který má problém najít práci, může vykonávat
veřejnou službu a za čtyřicet hodin nedostane nic. -/
theorem happy_vs_uchazec_bez_podpory :
    muzeVykonavatVS true true false false false = true ∧ odmenaZaVS 40 = 0 := by decide +kernel

/-- Failing: zranitelná osoba, která není uchazečem, veřejnou službu vykonávat nemůže. -/
theorem failing_vs_zranitelna :
    muzeVykonavatVS true false false true true = false := by decide +kernel

/-- Failing: smlouva bez určení doby výkonu není úplná. -/
theorem failing_smlouva_bez_doby :
    uplnaSmlouva true true true true false = false := by decide +kernel

/-- Výklad: když se úřad s obcí dohodne jinak, zákon neurčí nikoho, kdo člověka pojistí. -/
theorem vyklad_pojisteni_po_dohode :
    kdoPojisti false = some .uradPrace ∧ kdoPojisti true = none := by decide +kernel

/-- Happy: náklady 800 Kč úřad uhradí celé, z 1 500 Kč jen 1 000 Kč. -/
theorem happy_prispevek_strop :
    prispevek 800 = 800 ∧ prispevek 1500 = 1000 := by decide +kernel

/-- Výklad: tentýž člověk má dvě smlouvy po 900 Kč nákladů. Strop jednou na osobu dá
organizátorovi 1 000 Kč, strop za každou smlouvu 1 800 Kč. -/
theorem vyklad_prispevek_dve_smlouvy :
    prispevekNaOsobu true [900, 900] = 1000 ∧
    prispevekNaOsobu false [900, 900] = 1800 := by decide +kernel

end Pravo.DavkaPomoci.Kus13
