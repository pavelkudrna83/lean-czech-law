import Pravo.Spravni.Kroky

-- Zákon 151/2025 Sb. o dávce státní sociální pomoci, § 1 až 3: rozhodné skutečnosti a rozhodná
-- období. Kalendářní měsíc je pořadové číslo rok * 12 + (měsíc - 1), dny jsou pořadová čísla
-- z kalendáře Pravo.Spravni. Každá definice v Kroky odpovídá jednomu step.. v popisu kusu.

namespace Pravo.DavkaPomoci.Kus01
open Pravo.Spravni

/-- Období po sobě jdoucích kalendářních měsíců: první měsíc a počet měsíců. -/
structure Obdobi where
  zacatek : Nat
  delka : Nat
deriving DecidableEq, Repr

/-- Čí právní titul k bydlení rozhoduje, když má každý člen domácnosti jiný. -/
inductive VykladTitulu where
  /-- Rozhoduje nejnovější titul kteréhokoli člena. -/
  | nejnovejsi
  /-- Rozhoduje nejstarší titul, tedy titul, kterým domácnost bydlí nejdéle. -/
  | nejstarsi
deriving DecidableEq, Repr

/-- Na které předchozí rozhodné období navazuje první období pro trvání nároku. -/
inductive Navaznost where
  | naPrijem
  | naNaklady
deriving DecidableEq, Repr

/-- Kalendářní měsíc dne jako pořadové číslo. -/
def mesic (n : Nat) : Nat :=
  let x := zCisla n
  x.r * 12 + (x.m - 1)

/-- První den kalendářního měsíce s daným pořadovým číslem. -/
def prvniDen (mi : Nat) : Nat := den (mi / 12) (mi % 12 + 1) 1

/-- Součet čísel v seznamu. -/
def soucet (xs : List Nat) : Nat := xs.foldl (· + ·) 0

namespace Kroky

/-- § 2 odst. 3 a 4: měsíční náklady nebo příjem domácnosti je součet za její členy. -/
def zaDomacnost (clenove : List Nat) : Nat := soucet clenove

/-- § 2 odst. 3 a 4: průměr měsíčních částek domácnosti v rozhodném období. Zaokrouhlení
kus neupravuje, celočíselné dělení je zjednodušení. -/
def prumerZaObdobi (mesicne : Nat → Nat) (o : Obdobi) : Nat :=
  soucet ((List.range o.delka).map (fun i => mesicne (o.zacatek + i))) / o.delka

/-- § 3 odst. 1: ostatní rozhodné skutečnosti pro vznik nároku se posuzují v měsíci žádosti. -/
def obdobiSkutecnosti (podani : Nat) : Obdobi := ⟨mesic podani, 1⟩

/-- § 3 odst. 2: rozhodný příjem pro vznik nároku se posuzuje za tři měsíce před měsícem žádosti. -/
def obdobiPrijmuVznik (podani : Nat) : Obdobi := ⟨mesic podani - 3, 3⟩

/-- § 3 odst. 3 písm. b): titul vznikl později než tři měsíce před prvním dnem měsíce žádosti. -/
def titulPozdeji (podani titul : Nat) : Bool := prvniDen (mesic podani - 3) < titul

/-- § 3 odst. 3 písm. b): titul členů domácnosti. Text neříká, čí titul rozhoduje, když se
liší, proto je výklad parametr. -/
def titulDomacnosti (v : VykladTitulu) : List Nat → Nat
  | [] => 0
  | t :: ts => match v with
    | .nejnovejsi => ts.foldl max t
    | .nejstarsi => ts.foldl min t

/-- § 3 odst. 3: náklady na bydlení pro vznik nároku za tři předchozí měsíce, u nového titulu
jen za měsíc žádosti. -/
def obdobiNakladuVznik (podani titul : Nat) : Obdobi :=
  if titulPozdeji podani titul then ⟨mesic podani, 1⟩ else ⟨mesic podani - 3, 3⟩

/-- § 3 odst. 4: další rozhodné období jsou tři měsíce po posledním měsíci předchozího období. -/
def nasledujici (o : Obdobi) : Obdobi := ⟨o.zacatek + o.delka, 3⟩

/-- § 3 odst. 4: první období pro trvání nároku. Text předpokládá, že předchozí období je
tříměsíční, a neříká, na které navázat, když náklady měly jen jeden měsíc. -/
def prvniObdobiTrvani (n : Navaznost) (podani titul : Nat) : Obdobi :=
  match n with
  | .naPrijem => nasledujici (obdobiPrijmuVznik podani)
  | .naNaklady => nasledujici (obdobiNakladuVznik podani titul)

/-- § 2 odst. 4 a § 3 odst. 2: rozhodný příjem pro vznik nároku. -/
def rozhodnyPrijemVznik (prijmy : Nat → Nat) (podani : Nat) : Nat :=
  prumerZaObdobi prijmy (obdobiPrijmuVznik podani)

/-- § 2 odst. 3 a § 3 odst. 3: rozhodné náklady na bydlení pro vznik nároku. -/
def rozhodneNakladyVznik (naklady : Nat → Nat) (podani titul : Nat) : Nat :=
  prumerZaObdobi naklady (obdobiNakladuVznik podani titul)

end Kroky

open Kroky

/-- Happy: žádost 3. 5. 2027, ostatní skutečnosti se posuzují v květnu 2027. -/
theorem happy_skutecnosti_v_mesici_zadosti :
    obdobiSkutecnosti (den 2027 5 3) = ⟨mesic (den 2027 5 1), 1⟩ := by decide +kernel

/-- Happy: žádost 3. 5. 2027, příjem se bere za únor až duben 2027. -/
theorem happy_prijem_tri_mesice_pred_zadosti :
    obdobiPrijmuVznik (den 2027 5 3) = ⟨mesic (den 2027 2 1), 3⟩ := by decide +kernel

/-- Happy: příjmy členů 12 000 a 8 000 dávají měsíční příjem domácnosti 20 000. -/
theorem happy_prijem_domacnosti_soucet :
    zaDomacnost [12000, 8000] = 20000 := by decide +kernel

/-- Happy: příjem 20 000, 25 000 a 30 000 za únor až duben dává rozhodný příjem 25 000. -/
theorem happy_rozhodny_prijem_prumer :
    rozhodnyPrijemVznik
      (fun mi => if mi = mesic (den 2027 2 1) then 20000
        else if mi = mesic (den 2027 3 1) then 25000
        else if mi = mesic (den 2027 4 1) then 30000 else 0)
      (den 2027 5 3) = 25000 := by decide +kernel

/-- Happy: nájem od 1. 2. 2027 trvá celé tři měsíce před žádostí, náklady se průměrují za únor až duben. -/
theorem happy_naklady_stejny_titul :
    obdobiNakladuVznik (den 2027 5 3) (den 2027 2 1) = ⟨mesic (den 2027 2 1), 3⟩ := by decide +kernel

/-- Failing: nájem od 2. 2. 2027 vznikl později, náklady se berou jen za květen. -/
theorem failing_naklady_novy_titul :
    obdobiNakladuVznik (den 2027 5 3) (den 2027 2 2) = ⟨mesic (den 2027 5 1), 1⟩ := by decide +kernel

/-- Failing: nájem 9 000 za únor až duben, ale žádost v květnu s novým nájmem 15 000 z 20. 4.
se počítá jen z května. -/
theorem failing_naklady_jen_mesic_zadosti :
    rozhodneNakladyVznik (fun mi => if mi < mesic (den 2027 5 1) then 9000 else 15000)
      (den 2027 5 3) (den 2027 4 20) = 15000 := by decide +kernel

/-- Failing (sviňárna): člověk přijde 30. 4. 2027 o práci, v květnu nemá žádný příjem, ale pro
vznik nároku se počítá 30 000 z února až dubna. Nulový příjem se poprvé projeví až v období
květen až červenec. -/
theorem failing_prijem_pred_ztratou_prace :
    rozhodnyPrijemVznik (fun mi => if mi < mesic (den 2027 5 1) then 30000 else 0)
      (den 2027 5 3) = 30000 ∧
    prvniObdobiTrvani .naPrijem (den 2027 5 3) (den 2015 1 1) = ⟨mesic (den 2027 5 1), 3⟩ ∧
    prumerZaObdobi (fun mi => if mi < mesic (den 2027 5 1) then 30000 else 0)
      ⟨mesic (den 2027 5 1), 3⟩ = 0 := by decide +kernel

/-- Výklad: manžel má nájem od roku 2015, manželka se do nájmu přidala 1. 4. 2027. Podle
nejnovějšího titulu se náklady berou jen za květen, podle nejstaršího za únor až duben. -/
theorem vyklad_titul_clenu_domacnosti :
    obdobiNakladuVznik (den 2027 5 3)
      (titulDomacnosti .nejnovejsi [den 2015 1 1, den 2027 4 1]) = ⟨mesic (den 2027 5 1), 1⟩ ∧
    obdobiNakladuVznik (den 2027 5 3)
      (titulDomacnosti .nejstarsi [den 2015 1 1, den 2027 4 1]) = ⟨mesic (den 2027 2 1), 3⟩ := by
  decide +kernel

/-- Výklad: nájem od 1. 4. 2027, žádost 3. 5. 2027. Navazuje-li první období trvání na příjem,
začíná v květnu, navazuje-li na jednoměsíční období nákladů, začíná až v červnu. -/
theorem vyklad_navaznost_trvani :
    prvniObdobiTrvani .naPrijem (den 2027 5 3) (den 2027 4 1) = ⟨mesic (den 2027 5 1), 3⟩ ∧
    prvniObdobiTrvani .naNaklady (den 2027 5 3) (den 2027 4 1) = ⟨mesic (den 2027 6 1), 3⟩ := by
  decide +kernel

/-- Happy: u starého nájmu obě navázání dají stejné období květen až červenec. -/
theorem happy_navaznost_shodna_pri_starem_titulu :
    prvniObdobiTrvani .naPrijem (den 2027 5 3) (den 2015 1 1) =
      prvniObdobiTrvani .naNaklady (den 2027 5 3) (den 2015 1 1) := by decide +kernel

end Pravo.DavkaPomoci.Kus01
