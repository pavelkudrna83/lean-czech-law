import Pravo.Spravni.Kroky

-- Zákon 151/2025 Sb. o dávce státní sociální pomoci, § 78 až 82: společný zástupce a příjemce
-- dávky, zjišťování údajů, účastníci řízení, stavění lhůty pro rozhodnutí a vyjádření k podkladům.
-- Každá definice v jmenném prostoru Kroky odpovídá jednomu step.. v popisu kusu.

namespace Pravo.DavkaPomoci.Kus18a
open Pravo.Spravni

/-- Žádost o přiznání dávky: kdo ji podal, kterého dne a v kolik minut od půlnoci. -/
structure Zadost where
  clen : Nat
  den : Nat
  minuta : Nat
deriving DecidableEq, Repr

/-- Nejmenší číslo v seznamu. -/
def nejmensi : List Nat → Option Nat
  | [] => none
  | x :: xs => some (xs.foldl min x)

/-- Pořadí žádosti. Text neříká, zda se „první“ posuzuje po dnech, nebo i podle času podání,
proto je to parametr `podleCasu`. -/
def poradi (podleCasu : Bool) (z : Zadost) : Nat :=
  if podleCasu then z.den * 1440 + z.minuta else z.den

/-- Druh řízení podle § 80. -/
inductive Rizeni where
  | oDavce
  | zvlastniPrijemce
  | primaUhrada
  | regres
deriving DecidableEq, Repr

/-- Osoba, u které se posuzuje, zda je účastníkem řízení. -/
inductive Osoba where
  | clenDomacnosti
  /-- Osoba, která má být ustanovena zvláštním příjemcem. -/
  | budouciZvlastniPrijemce
  /-- Osoba, které má být dávka vyplácena podle § 47. -/
  | prijemcePrimeUhrady
  /-- Osoba, která na výzvu nepředložila údaje nebo předložila nesprávné, a dávka byla proto vyšší. -/
  | puvodcePreplatku
  | jina
deriving DecidableEq, Repr

/-- Odkud pochází podklad pro rozhodnutí. -/
inductive Zdroj where
  /-- Podklad předložil některý z účastníků řízení. -/
  | odUcastnika
  /-- Údaj vedený v informačním systému dávky. -/
  | zInformacnihoSystemu
  /-- Podklad, který si úřad opatřil jinak, třeba od jiného orgánu nebo svědka. -/
  | odJinud
deriving DecidableEq, Repr

namespace Kroky

/-- § 78 odst. 1: společným zástupcem je člen domácnosti, který první podal žádost. Podají-li
dva členové ve stejném pořadí, první není nikdo a výsledek je `none`. -/
def spolecnyZastupce (podleCasu : Bool) (zadosti : List Zadost) : Option Nat :=
  match nejmensi (zadosti.map (poradi podleCasu)) with
  | none => none
  | some m =>
    match zadosti.filter (fun z => poradi podleCasu z == m) with
    | [z] => some z.clen
    | _ => none

/-- § 78 odst. 1 a 2: určí-li Úřad práce v zájmu členů domácnosti společného zástupce, platí
jeho určení, jinak ten, kdo podal žádost první. -/
def urceniZastupce (podleCasu : Bool) (urcilUrad : Option Nat) (zadosti : List Zadost) : Option Nat :=
  match urcilUrad with
  | some c => some c
  | none => spolecnyZastupce podleCasu zadosti

/-- § 78 odst. 3: příjemcem dávky je společný zástupce. -/
def prijemceDavky (zastupce : Option Nat) : Option Nat := zastupce

/-- § 79 odst. 1: údaje týkající se jen konkrétního člena smí Úřad práce zjišťovat nejdříve den
po doložení jeho souhlasu s pokračováním řízení. Určení členů domácnosti tak omezeno není. -/
def muzeOverovat (urceniClenu : Bool) (souhlasDolozen : Option Nat) (dnes : Nat) : Bool :=
  urceniClenu ||
    match souhlasDolozen with
    | some s => s < dnes
    | none => false

/-- § 79 odst. 2: výzva vydaná elektronicky v informačním systému dávky nemusí mít podpis
úřední osoby ani razítko, ale pak musí mít kvalifikovanou pečeť s časovým razítkem. -/
def platnaElektronickaVyzva (zInformacnihoSystemu podpisARazitko pecetSRazitkem : Bool) : Bool :=
  podpisARazitko || (zInformacnihoSystemu && pecetSRazitkem)

/-- § 80: kdo je účastníkem řízení podle druhu řízení. Členové domácnosti jsou účastníky
řízení o dávce, o zvláštním příjemci i o přímé úhradě, v řízení o regresní náhradě jen ten,
kdo způsobil vyšší výplatu. -/
def ucastnik : Rizeni → Osoba → Bool
  | .regres, .puvodcePreplatku => true
  | .regres, _ => false
  | _, .clenDomacnosti => true
  | .zvlastniPrijemce, .budouciZvlastniPrijemce => true
  | .primaUhrada, .prijemcePrimeUhrady => true
  | _, _ => false

/-- § 81: stavění končí dnem splnění výzvy, a nesplní-li ji účastník, posledním dnem lhůty
k jejímu splnění. -/
def konecVyzvy (splneni : Option Nat) (konecLhutyKeSplneni : Nat) : Nat :=
  match splneni with
  | some s => min s konecLhutyKeSplneni
  | none => konecLhutyKeSplneni

/-- § 81: lhůta pro vydání rozhodnutí neběží ode dne odeslání výzvy do dne, kdy stavění
končí, oba dny včetně. -/
def stojiDny (odeslani konec : Nat) : Nat := konec + 1 - odeslani

/-- § 81: konec lhůty pro vydání rozhodnutí prodloužený o dny stavění. Délku lhůty kus
neurčuje, je to parametr `lhuta`. Výzvy jsou dvojice (den odeslání, den konce stavění) a
předpokládá se, že se nepřekrývají. -/
def konecRozhodnuti (zahajeni lhuta : Nat) (vyzvy : List (Nat × Nat)) : Nat :=
  Pravo.Spravni.Kroky.konecDny zahajeni (lhuta + (vyzvy.map (fun p => stojiDny p.1 p.2)).foldl (· + ·) 0)

/-- § 81: rozhodnutí je vydáno včas, když nepřekročí lhůtu prodlouženou o stavění. -/
def vcasRozhodnuti (zahajeni lhuta : Nat) (vyzvy : List (Nat × Nat)) (vydani : Nat) : Bool :=
  vydani ≤ konecRozhodnuti zahajeni lhuta vyzvy

/-- § 82: možnost vyjádřit se k podkladům úřad dát nemusí, pochází-li všechny podklady od
účastníků nebo z informačního systému dávky, anebo jde-li o situaci podle § 51 odst. 4. -/
def musiDatVyjadreni (podklady : List Zdroj) (situace51odst4 : Bool) : Bool :=
  !(situace51odst4 ||
    podklady.all (fun z => z == .odUcastnika || z == .zInformacnihoSystemu))

end Kroky

open Kroky Pravo.Spravni.Kroky

/-- Happy: Jana podala žádost 1. 12. 2026, Petr až 3. 12., společnou zástupkyní je Jana při
obou výkladech. -/
theorem happy_zastupce_prvni_zadatel :
    spolecnyZastupce false [⟨1, den 2026 12 1, 600⟩, ⟨2, den 2026 12 3, 480⟩] = some 1 ∧
    spolecnyZastupce true [⟨1, den 2026 12 1, 600⟩, ⟨2, den 2026 12 3, 480⟩] = some 1 := by
  decide +kernel

/-- Výklad: Jana podala žádost 1. 12. 2026 v 10:00 na pobočce, Petr týž den v 8:00 elektronicky.
Podle času je zástupcem Petr, podle dnů nikdo, a kdo dostane peníze, záleží na výkladu. -/
theorem vyklad_zastupce_stejny_den :
    spolecnyZastupce true [⟨1, den 2026 12 1, 600⟩, ⟨2, den 2026 12 1, 480⟩] = some 2 ∧
    spolecnyZastupce false [⟨1, den 2026 12 1, 600⟩, ⟨2, den 2026 12 1, 480⟩] = none := by
  decide +kernel

/-- Happy: Úřad práce v zájmu domácnosti určí zástupcem Janu, dávka jde jí, i když první
žádal Petr. -/
theorem happy_urad_urcil_zastupce :
    prijemceDavky (urceniZastupce false (some 1)
      [⟨2, den 2026 12 1, 480⟩, ⟨1, den 2026 12 3, 600⟩]) = some 1 := by decide +kernel

/-- Failing: žádosti stejného dne a úřad nikoho neurčil, při počítání po dnech nemá dávka
příjemce. -/
theorem failing_zadny_prijemce_stejny_den :
    prijemceDavky (urceniZastupce false none
      [⟨1, den 2026 12 1, 600⟩, ⟨2, den 2026 12 1, 480⟩]) = none := by decide +kernel

/-- Happy: souhlas doložen 1. 12. 2026, od 2. 12. smí úřad ověřovat údaje člena. -/
theorem happy_overovani_den_po_souhlasu :
    muzeOverovat false (some (den 2026 12 1)) (den 2026 12 2) = true := by decide +kernel

/-- Failing: v den doložení souhlasu ověřovat ještě nesmí. -/
theorem failing_overovani_v_den_souhlasu :
    muzeOverovat false (some (den 2026 12 1)) (den 2026 12 1) = false := by decide +kernel

/-- Happy: výzva z informačního systému bez podpisu, ale s pečetí a časovým razítkem, platí. -/
theorem happy_vyzva_s_peceti :
    platnaElektronickaVyzva true false true = true := by decide +kernel

/-- Failing: výzva bez podpisu i bez pečeti neplatí. -/
theorem failing_vyzva_bez_peceti :
    platnaElektronickaVyzva true false false = false := by decide +kernel

/-- Happy: pronajímatel, kterému má jít přímá úhrada, je účastníkem řízení o přímé úhradě. -/
theorem happy_pronajimatel_ucastnik :
    ucastnik .primaUhrada .prijemcePrimeUhrady = true := by decide +kernel

/-- Failing: v řízení o dávce samotné pronajímatel účastníkem není. -/
theorem failing_pronajimatel_v_rizeni_o_davce :
    ucastnik .oDavce .prijemcePrimeUhrady = false := by decide +kernel

/-- Happy: řízení zahájeno 16. 11. 2026, třicetidenní lhůta bez výzvy končí ve středu 16. 12. -/
theorem happy_rozhodnuti_v_lhute :
    vcasRozhodnuti (den 2026 11 16) 30 [] (den 2026 12 16) = true := by decide +kernel

/-- Failing: rozhodnutí vydané 17. 12. bez výzvy je po lhůtě. -/
theorem failing_rozhodnuti_po_lhute :
    vcasRozhodnuti (den 2026 11 16) 30 [] (den 2026 12 17) = false := by decide +kernel

/-- Failing: výzva odeslána v úterý 1. 12. 2026, uložena na poště 2. 12. a nevyzvednuta, takže
doručena až 12. 12. Člověk má na splnění osm dní, tedy do pondělí 21. 12. Lhůta úřadu přitom
stojí 21 dní, z toho jedenáct dní, kdy výzva ležela na cestě a člověk o ní nevěděl. Kdyby se
stavěla od doručení, stála by jen deset dní. -/
theorem failing_stavi_se_i_doba_na_poste :
    let dor := denDoruceni false (.ulozeno (den 2026 12 2) none)
    let konec := konecVyzvy none (konecDny dor 8)
    dor = den 2026 12 12 ∧ konec = den 2026 12 21 ∧
    stojiDny (den 2026 12 1) konec = 21 ∧ stojiDny dor konec = 10 := by decide +kernel

/-- Happy: se stavěním od 1. 12. do 21. 12. končí lhůta pro rozhodnutí ve středu 6. 1. 2027
místo 16. 12. 2026, rozhodnutí vydané ten den je včas. -/
theorem happy_rozhodnuti_po_vyzve :
    vcasRozhodnuti (den 2026 11 16) 30 [(den 2026 12 1, den 2026 12 21)] (den 2027 1 6) = true ∧
    konecRozhodnuti (den 2026 11 16) 30 [(den 2026 12 1, den 2026 12 21)] = den 2027 1 6 := by
  decide +kernel

/-- Happy: část podkladů si úřad opatřil jinde, musí dát účastníkovi možnost vyjádřit se. -/
theorem happy_vyjadreni_k_cizim_podkladum :
    musiDatVyjadreni [.odUcastnika, .odJinud] false = true := by decide +kernel

/-- Failing: rozhodnutí stojí jen na údaji z informačního systému, který člověk nedodal a
nikdy neviděl, a úřad mu přesto nemusí dát možnost se k němu vyjádřit. Totéž platí pro
podklad, který předložil jiný člen domácnosti. -/
theorem failing_bez_vyjadreni_k_udajum_systemu :
    musiDatVyjadreni [.zInformacnihoSystemu] false = false ∧
    musiDatVyjadreni [.odUcastnika] false = false := by decide +kernel

end Pravo.DavkaPomoci.Kus18a
