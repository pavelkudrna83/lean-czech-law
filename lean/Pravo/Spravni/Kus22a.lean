import Pravo.Spravni.Kroky

-- Změny příslušnosti podle § 131 a § 132 správního řádu (500/2004 Sb.). Každá definice
-- v jmenném prostoru Kroky odpovídá jednomu step.. v popisu kusu. Paragraf nic nepočítá ve
-- dnech, pravidla jsou rozhodovací funkce nad Bool a vlastními typy.

namespace Pravo.Spravni.Kus22a
open Pravo.Spravni

/-- Kdo dává podnět nebo žádá o změnu příslušnosti. -/
inductive Iniciator where
  /-- Správní orgán, který je ve věci příslušný. -/
  | prislusny
  /-- Jiný podřízený orgán, který by mohl být pověřen. -/
  | pouzitelny
  /-- Účastník řízení. -/
  | ucastnik
deriving DecidableEq, Repr

/-- Druh změny příslušnosti podle § 131. -/
inductive Zmena where
  /-- Odst. 1: převzetí věci nadřízeným orgánem. -/
  | prevzeti
  /-- Odst. 2 písm. a): pověření kvůli většímu dopadu v jiném obvodu. -/
  | povereniVliv
  /-- Odst. 2 písm. b): pověření kvůli spojení řízení. -/
  | povereniSpojeni
  /-- Odst. 4: pověření, protože jsou vyloučeny všechny úřední osoby. -/
  | povereniVylouceni
  /-- Odst. 5: postoupení z důvodu vhodnosti. -/
  | postoupeni
deriving DecidableEq, Repr

/-- Druh řízení podle toho, jak začalo. -/
inductive Rizeni where
  | zadost
  | zMociUredni
deriving DecidableEq, Repr

/-- Dvě čtení slova „žadatel“ ve výjimce ze souhlasu v § 131 odst. 5. -/
inductive VykladZadatel where
  /-- Výjimka platí jen pro žadatele, tedy jen v řízení o žádosti. -/
  | jenZadatel
  /-- Výjimka platí pro účastníka i v řízení z moci úřední. -/
  | kazdyUcastnik
deriving DecidableEq, Repr

/-- Podřízený orgán, který přichází v úvahu pro pověření podle § 131 odst. 4. -/
structure Kandidat where
  id : Nat
  vObvoduNadrizeneho : Bool
  sousedi : Bool
  vecnePrislusny : Bool
deriving DecidableEq, Repr

/-- Výsledek posouzení podle § 131 odst. 4. -/
inductive Povereni where
  /-- Orgán je způsobilý, pověření není potřeba. -/
  | netreba
  /-- Pověřen je orgán s daným číslem. -/
  | urad (id : Nat)
  /-- Žádný orgán nesplňuje všechny podmínky odstavce. -/
  | nikdo
deriving DecidableEq, Repr

/-- Kdo dokončí řízení podle § 132. -/
inductive Dokonci where
  | puvodni
  | novy
deriving DecidableEq, Repr

namespace Kroky

/-- § 131 odst. 1 a 3: nadřízený smí věc převzít jen na podnět příslušného orgánu nebo na
požádání účastníka, jen z důvodů písm. a) až c) a ne v samostatné působnosti samosprávy. -/
def muzePrevzit (samosprava : Bool) (kdo : Iniciator) (obtizne velkyPocet viceObvodu : Bool) : Bool :=
  let podnet := match kdo with
    | .prislusny => true
    | .ucastnik => true
    | .pouzitelny => false
  !samosprava && podnet && (obtizne || velkyPocet || viceObvodu)

/-- § 131 odst. 2 a 3: pověření jiného podřízeného orgánu na podnět orgánu, který by mohl být
pověřen, nebo na požádání účastníka, z důvodu písm. a) nebo b), ne v samostatné působnosti. -/
def muzePoverit (samosprava : Bool) (kdo : Iniciator) (vetsiVliv spojeni : Bool) : Bool :=
  let podnet := match kdo with
    | .pouzitelny => true
    | .ucastnik => true
    | .prislusny => false
  !samosprava && podnet && (vetsiVliv || spojeni)

/-- § 131 odst. 4: když jsou vyloučeny všechny úřední osoby, nadřízený pověří věcně příslušný
podřízený orgán ve svém obvodu, jehož obvod sousedí s obvodem nezpůsobilého orgánu. -/
def povereniPriVylouceni (vsichniVylouceni : Bool) (kandidati : List Kandidat) : Povereni :=
  if !vsichniVylouceni then .netreba
  else
    match kandidati.find? (fun k => k.vObvoduNadrizeneho && k.sousedi && k.vecnePrislusny) with
    | some k => .urad k.id
    | none => .nikdo

/-- § 131 odst. 5: postoupení z důvodu vhodnosti potřebuje předchozí souhlas cílového orgánu,
pokud žadatel nemá v jeho obvodu pobyt nebo sídlo. V řízení o žádosti jen na požádání nebo se
souhlasem žadatele. -/
def postoupeniPripustne (v : VykladZadatel) (r : Rizeni) (souhlasCile bydliVCili souhlasZadatele : Bool) : Bool :=
  let souhlasNetreba := match r, v with
    | .zadost, _ => bydliVCili
    | .zMociUredni, .jenZadatel => false
    | .zMociUredni, .kazdyUcastnik => bydliVCili
  let zadatelOk := match r with
    | .zadost => souhlasZadatele
    | .zMociUredni => true
  (souhlasCile || souhlasNetreba) && zadatelOk

/-- § 131 odst. 7 věta první a druhá: veřejná vyhláška je povinná jen u převzetí a u pověření
podle odst. 2 písm. a), jinak podle uvážení orgánu. -/
def vyhlaskaPovinna : Zmena → Bool
  | .prevzeti => true
  | .povereniVliv => true
  | _ => false

/-- § 131 odst. 7 věta první: účastníci se o změně povinně vyrozumí jen u převzetí a u pověření
podle odst. 2 písm. a). -/
def vyrozumeniUcastnikuPovinne : Zmena → Bool
  | .prevzeti => true
  | .povereniVliv => true
  | _ => false

/-- § 131 odst. 7 věta třetí: když ke změně nedojde, vyrozumí se ten, kdo dal podnět nebo
požádal, ale jen u podnětů podle odst. 1 nebo 2. -/
def vyrozumeniOOdmitnuti : Zmena → Bool
  | .prevzeti => true
  | .povereniVliv => true
  | .povereniSpojeni => true
  | _ => false

/-- § 132: když se v průběhu řízení změní okolnosti rozhodné pro místní nebo věcnou příslušnost
co do stupně, řízení dokončí původní orgán, pokud zákon nestanoví jinak. -/
def kdoDokonci (zakonJinak : Bool) : Dokonci :=
  if zakonJinak then .novy else .puvodni

end Kroky

open Kroky

/-- Happy: účastník požádá o převzetí řízení s velkým počtem účastníků, nadřízený věc převzít smí. -/
theorem happy_prevzeti_velky_pocet :
    muzePrevzit false .ucastnik false true false = true := by decide +kernel

/-- Failing: v samostatné působnosti obce nadřízený věc nepřevezme ani při velkém počtu účastníků. -/
theorem failing_prevzeti_samosprava :
    muzePrevzit true .ucastnik false true false = false := by decide +kernel

/-- Failing: bez některého z důvodů písm. a) až c) převzetí nejde. -/
theorem failing_prevzeti_bez_duvodu :
    muzePrevzit false .prislusny false false false = false := by decide +kernel

/-- Happy: orgán, který vede související řízení, dá podnět ke spojení a může být pověřen. -/
theorem happy_povereni_spojeni :
    muzePoverit false .pouzitelny false true = true := by decide +kernel

/-- Failing: sám příslušný orgán podnět k pověření jiného orgánu podle odst. 2 dát nemůže. -/
theorem failing_povereni_podnet_prislusneho :
    muzePoverit false .prislusny false true = false := by decide +kernel

/-- Happy: všechny úřední osoby jsou vyloučené, sousední orgán v obvodu kraje je pověřen. -/
theorem happy_vylouceni_soused :
    povereniPriVylouceni true
      [⟨1, true, false, true⟩, ⟨2, true, true, true⟩] = .urad 2 := by decide +kernel

/-- Failing: jediný sousední orgán leží v obvodu jiného nadřízeného, odstavec 4 nikoho neurčí. -/
theorem failing_vylouceni_zadny_soused_v_obvodu :
    povereniPriVylouceni true
      [⟨1, true, false, true⟩, ⟨2, false, true, true⟩] = .nikdo := by decide +kernel

/-- Happy: žadatel požádá o postoupení úřadu v místě svého bydliště, souhlas cílového úřadu netřeba. -/
theorem happy_postoupeni_zadost_bydliste :
    postoupeniPripustne .jenZadatel .zadost false true true = true := by decide +kernel

/-- Failing: v řízení o žádosti nelze věc postoupit bez souhlasu žadatele. -/
theorem failing_postoupeni_bez_souhlasu_zadatele :
    postoupeniPripustne .jenZadatel .zadost true true false = false := by decide +kernel

/-- Výklad: řízení z moci úřední, účastník bydlí v obvodu cílového úřadu, ten nesouhlasil.
Podle toho, jak se čte slovo „žadatel“, je postoupení nepřípustné, nebo přípustné. -/
theorem vyklad_postoupeni_zadatel_dvoji_cteni :
    postoupeniPripustne .jenZadatel .zMociUredni false true true = false ∧
    postoupeniPripustne .kazdyUcastnik .zMociUredni false true true = true := by decide +kernel

/-- Failing: při postoupení podle odst. 5 nemusí být účastník o změně úřadu vůbec vyrozuměn
a nemusí být vydána ani veřejná vyhláška. -/
theorem failing_postoupeni_bez_vyrozumeni :
    vyrozumeniUcastnikuPovinne .postoupeni = false ∧ vyhlaskaPovinna .postoupeni = false ∧
    vyrozumeniUcastnikuPovinne .povereniVylouceni = false := by decide +kernel

/-- Failing: žadatel, který o postoupení požádal a neuspěl, nemá podle odst. 7 nárok na vyrozumění. -/
theorem failing_postoupeni_odmitnuti_bez_odpovedi :
    vyrozumeniOOdmitnuti .postoupeni = false ∧ vyrozumeniOOdmitnuti .povereniVliv = true := by decide +kernel

/-- Happy: změní se bydliště účastníka během řízení, řízení dokončí původní úřad. -/
theorem happy_dokonci_puvodni : kdoDokonci false = .puvodni := by decide +kernel

end Pravo.Spravni.Kus22a
