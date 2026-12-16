import Pravo.Spravni.Kroky

-- Zákon 151/2025 Sb. o dávce státní sociální pomoci, § 83 až 88: forma a vydání rozhodnutí,
-- doručování přes informační systém dávky, spis, odvolání a přestupky jiných osob.
-- Každá definice v jmenném prostoru Kroky odpovídá jednomu step.. v popisu FlowBizSpec.

namespace Pravo.DavkaPomoci.Kus18b
open Pravo.Spravni

/-- Z čeho orgán státní sociální pomoci vychází, když rozhoduje (§ 84). -/
inductive Podklady where
  /-- Jen podklady, které předložili účastníci řízení. -/
  | odUcastniku
  /-- Jen údaje vedené v informačním systému dávky. -/
  | zeSystemu
  /-- Situace podle § 51 odst. 4. -/
  | par51odst4
  /-- Cokoli jiného, co vyžaduje další úkony. -/
  | jine
deriving DecidableEq, Repr

/-- Druh rozhodnutí podle toho, jak s ním zachází § 84, § 85 odst. 2 a § 87. -/
inductive DruhRozhodnuti where
  | zamitnuti
  | odejmuti
  | nulova
  | preplatek
  | prominuti
  | zatez
  | zvlastniPrijemce
  | primaUhrada
  | priznani
  | zvyseni
  | snizeni
  /-- Jiné rozhodnutí nebo usnesení, například o zastavení řízení nebo rozhodnutí o odvolání. -/
  | ostatni
deriving DecidableEq, Repr

/-- Písemnost, kterou orgán doručuje. -/
inductive Pisemnost where
  /-- Výzva ke splnění povinnosti v průběhu řízení. -/
  | vyzva
  /-- Stejnopis písemného vyhotovení rozhodnutí. -/
  | rozhodnuti (druh : DruhRozhodnuti)
  /-- Jiná písemnost. -/
  | jina
deriving DecidableEq, Repr

/-- Cesta, kterou písemnost k adresátovi jde. -/
inductive Kanal where
  | datovaSchranka
  | systemDavky
  | posta
  /-- Zákon doručení nepředepisuje. -/
  | nedoruceno
deriving DecidableEq, Repr

/-- Kdo se může dopustit přestupku podle § 88. -/
inductive Osoba where
  | zadatel
  | prijemce
  | clenDomacnosti
  | jina
deriving DecidableEq, Repr

namespace Kroky

/-- § 83: rozhodnutí vydané elektronicky informačním systémem dávky nemusí mít podpis úřední
osoby, ale pak musí mít kvalifikovanou elektronickou pečeť s kvalifikovaným časovým razítkem.
Mimo informační systém zůstává podpis úřední osoby. -/
def platnaFormaRozhodnuti (zeSystemu podpis pecet : Bool) : Bool :=
  if zeSystemu && !podpis then pecet else podpis

/-- § 84: prvním úkonem v řízení může být rozhodnutí ve věci, když vychází jen z podkladů
účastníků, z údajů informačního systému nebo jde o § 51 odst. 4. Vždy jím může být rozhodnutí
o zvláštním příjemci nebo o přímé úhradě nákladů na bydlení. -/
def muzeBytPrvnimUkonem (druh : DruhRozhodnuti) (podklady : Podklady) : Bool :=
  match druh with
  | .zvlastniPrijemce | .primaUhrada => true
  | .ostatni => false
  | _ => podklady != .jine

/-- § 85 odst. 2: písemnosti, které orgán doručuje poštou adresátovi, který vyloučil
informační systém dávky a nemá datovou schránku. -/
def postou : Pisemnost → Bool
  | .vyzva => true
  | .rozhodnuti d =>
    match d with
    | .zamitnuti | .odejmuti | .nulova | .preplatek | .prominuti | .zatez
    | .zvlastniPrijemce | .primaUhrada => true
    | _ => false
  | .jina => false

/-- § 85 odst. 1 a 2: kudy písemnost jde. Kdo má datovou schránku, tomu se doručuje do ní,
ostatním přes informační systém dávky, pokud ho nevyloučili, jinak poštou jen vyjmenované
písemnosti. -/
def kanal (maDS vyloucil : Bool) (p : Pisemnost) : Kanal :=
  if maDS then .datovaSchranka
  else if !vyloucil then .systemDavky
  else if postou p then .posta
  else .nedoruceno

/-- § 85 odst. 3: písemnost v informačním systému je doručena přihlášením adresáta, nejpozději
posledním dnem desetidenní lhůty od vložení. Den odeslání informační zprávy (`_zprava`) zákon
pro doručení nebere v úvahu. Zda se desetidenní lhůta posouvá na pracovní den, text
nerozhoduje, proto je to parametr `posun`. -/
def denDoruceniIS (posun : Bool) (vlozeno : Nat) (_zprava : Option Nat)
    (prihlaseni : Option Nat) : Nat :=
  let f := Kroky.fikce posun vlozeno
  match prihlaseni with
  | some p => if vlozeno ≤ p && p ≤ f then p else f
  | none => f

/-- § 87 odst. 1 věta první: konec třicetidenní odvolací lhůty u písemnosti doručené přes
informační systém dávky. -/
def konecOdvolaniIS (posun : Bool) (vlozeno : Nat) (prihlaseni : Option Nat) : Nat :=
  Kroky.konecDny (denDoruceniIS posun vlozeno none prihlaseni) 30

/-- § 87 odst. 1 věta třetí: kdo vyloučil informační systém dávky, tomu u přiznání, zvýšení
a snížení dávky běží odvolací lhůta už od vložení rozhodnutí do spisu. -/
def konecOdvolaniVyloucen (vlozeno : Nat) : Nat :=
  Kroky.konecDny vlozeno 30

/-- § 87 odst. 1 a § 85: den, od kterého běží odvolací lhůta. U přiznání, zvýšení a snížení
dávky adresáta, který vyloučil informační systém, je to vložení do spisu, jinak doručení.
Když zákon doručení nepředepisuje a nejde o tato rozhodnutí, výsledek je `none`. -/
def pocatekOdvolani (maDS vyloucil : Bool) (p : Pisemnost) (vlozeno : Nat)
    (doruceni : Option Nat) : Option Nat :=
  match p with
  | .rozhodnuti .priznani | .rozhodnuti .zvyseni | .rozhodnuti .snizeni =>
    if !maDS && vyloucil then some vlozeno else doruceni
  | _ =>
    if kanal maDS vyloucil p == .nedoruceno then none else doruceni

/-- § 87 odst. 2: proti rozhodnutí o prominutí podmínky trvalého pobytu se nelze odvolat. -/
def odvolatelne : DruhRozhodnuti → Bool
  | .prominuti => false
  | _ => true

/-- § 87 odst. 2: zda zákaz odvolání platí i pro rozhodnutí, kterým orgán prominutí odmítl.
Při širokém výkladu (`siroky`) ano, při úzkém jen pro rozhodnutí, kterým prominul. -/
def odvolatelneProminuti (siroky vyhoveno : Bool) : Bool :=
  if vyhoveno then false else !siroky

/-- § 86 odst. 2: u ústního asistovaného podání na poště musí spis obsahovat, který
zaměstnanec pošty podání zadal. -/
def zaznamUplny (asistovane : Bool) (zamestnanec : Option Nat) : Bool :=
  !asistovane || zamestnanec.isSome

/-- § 88 odst. 1: přestupek spáchá jen osoba mimo žadatele, příjemce a členy jejich
domácnosti, když nesdělí rozhodné údaje nebo nedoručí potvrzení včas předepsaným způsobem. -/
def prestupek88 (o : Osoba) (sdelilUdaje potvrzeniVcasSpravne : Bool) : Bool :=
  o == .jina && (!sdelilUdaje || !potvrzeniVcasSpravne)

/-- § 88 odst. 2: pokuta nejvýše 100 000 Kč. -/
def pokutaPripustna (castka : Nat) : Bool := castka ≤ 100000

end Kroky

open Kroky

/-- Happy: rozhodnutí ze systému bez podpisu, ale s pečetí, má platnou formu. -/
theorem happy_rozhodnuti_s_peceti :
    platnaFormaRozhodnuti true false true = true := by decide +kernel

/-- Failing: rozhodnutí ze systému bez podpisu i bez pečeti formu nemá. -/
theorem failing_rozhodnuti_bez_pecete :
    platnaFormaRozhodnuti true false false = false := by decide +kernel

/-- Happy: přiznání dávky jen z údajů v systému smí být prvním úkonem. -/
theorem happy_prvni_ukon_ze_systemu :
    muzeBytPrvnimUkonem .priznani .zeSystemu = true := by decide +kernel

/-- Failing: když je potřeba další dokazování, rozhodnutí ve věci prvním úkonem být nesmí. -/
theorem failing_prvni_ukon_jine_podklady :
    muzeBytPrvnimUkonem .priznani .jine = false := by decide +kernel

/-- Happy: zamítnutí žádosti jde adresátovi, který vyloučil systém, poštou. -/
theorem happy_zamitnuti_postou :
    kanal false true (.rozhodnuti .zamitnuti) = .posta := by decide +kernel

/-- Failing: snížení dávky se adresátovi, který vyloučil systém, nedoručuje vůbec. -/
theorem failing_snizeni_nedoruceno :
    kanal false true (.rozhodnuti .snizeni) = .nedoruceno := by decide +kernel

/-- Happy: vloženo ve středu 6. 1. 2027, přihlášení v pátek 8. 1. je dnem doručení
a odvolací lhůta končí v pondělí 8. 2. (třicátý den je neděle). -/
theorem happy_prihlaseni_doruceni :
    denDoruceniIS false (den 2027 1 6) (some (den 2027 1 6)) (some (den 2027 1 8)) = den 2027 1 8
    ∧ konecOdvolaniIS false (den 2027 1 6) (some (den 2027 1 8)) = den 2027 2 8 := by decide +kernel

/-- Výklad: vloženo 6. 1. 2027, desátý den je sobota 16. 1. Bez posunu je doručeno v sobotu
a odvolání v úterý 16. 2. je opožděné, s posunem je doručeno v pondělí 18. 1. a stejné
odvolání je včas. -/
theorem vyklad_fikce_posun_na_pracovni_den :
    konecOdvolaniIS false (den 2027 1 6) none = den 2027 2 15
    ∧ konecOdvolaniIS true (den 2027 1 6) none = den 2027 2 17
    ∧ den 2027 2 16 > konecOdvolaniIS false (den 2027 1 6) none
    ∧ den 2027 2 16 ≤ konecOdvolaniIS true (den 2027 1 6) none := by decide +kernel

/-- Failing: zpráva o vložení nebyla vůbec odeslána, a přesto je písemnost desátým dnem
doručena stejně, jako kdyby zpráva přišla v den vložení. -/
theorem failing_fikce_bez_zpravy :
    denDoruceniIS false (den 2027 1 6) none none = den 2027 1 16
    ∧ denDoruceniIS false (den 2027 1 6) none none
      = denDoruceniIS false (den 2027 1 6) (some (den 2027 1 6)) none := by decide +kernel

/-- Failing: rozhodnutí o snížení dávky vložené 6. 1. 2027. Kdo používá systém a nepřihlásí se,
může se odvolat do 15. 2. Kdo systém vyloučil, tomu lhůta končí už v pátek 5. 2., takže
odvolání 10. 2. má opožděné, přestože mu rozhodnutí poštou vůbec nepřišlo. -/
theorem failing_vylouceny_kratsi_lhuta :
    pocatekOdvolani false true (.rozhodnuti .snizeni) (den 2027 1 6) none = some (den 2027 1 6)
    ∧ konecOdvolaniVyloucen (den 2027 1 6) = den 2027 2 5
    ∧ konecOdvolaniIS false (den 2027 1 6) none = den 2027 2 15
    ∧ den 2027 2 10 > konecOdvolaniVyloucen (den 2027 1 6)
    ∧ den 2027 2 10 ≤ konecOdvolaniIS false (den 2027 1 6) none := by decide +kernel

/-- Výklad: usnesení nebo jiné rozhodnutí mimo výčet adresátovi, který vyloučil systém, nikdo
nedoručí a § 87 pro ně počátek odvolací lhůty neurčuje. -/
theorem vyklad_ostatni_bez_pocatku_lhuty :
    kanal false true (.rozhodnuti .ostatni) = .nedoruceno
    ∧ pocatekOdvolani false true (.rozhodnuti .ostatni) (den 2027 1 6) none = none := by decide +kernel

/-- Failing: proti prominutí podmínky trvalého pobytu odvolání není. -/
theorem failing_prominuti_bez_odvolani :
    odvolatelne .prominuti = false ∧ odvolatelne .zamitnuti = true := by decide +kernel

/-- Výklad: proti odmítnutí prominutí se při širokém výkladu odvolat nelze, při úzkém ano. -/
theorem vyklad_odmitnuti_prominuti :
    odvolatelneProminuti true false = false
    ∧ odvolatelneProminuti false false = true := by decide +kernel

/-- Happy: asistované podání se zaznamenaným zaměstnancem pošty je ve spisu úplné. -/
theorem happy_asistovane_podani_zaznam :
    zaznamUplny true (some 4711) = true := by decide +kernel

/-- Failing: asistované podání bez záznamu zaměstnance je ve spisu neúplné. -/
theorem failing_asistovane_podani_bez_zaznamu :
    zaznamUplny true none = false := by decide +kernel

/-- Failing: zaměstnavatel, který včas nedoručil potvrzení, se dopustil přestupku
a pokuta 80 000 Kč je přípustná, 150 000 Kč ne. -/
theorem failing_prestupek_jine_osoby :
    prestupek88 .jina true false = true
    ∧ pokutaPripustna 80000 = true
    ∧ pokutaPripustna 150000 = false := by decide +kernel

/-- Happy: žadatel o dávku přestupek podle § 88 spáchat nemůže. -/
theorem happy_zadatel_neni_pachatel :
    prestupek88 .zadatel false false = false := by decide +kernel

end Pravo.DavkaPomoci.Kus18b
