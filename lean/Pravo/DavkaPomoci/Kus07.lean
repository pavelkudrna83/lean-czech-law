import Pravo.Spravni.Kroky

-- Zákon 151/2025 Sb. o dávce státní sociální pomoci, § 21 až 23: posuzování bytu, jiný prostor
-- k bydlení a náklady na bydlení. Každá definice v Kroky odpovídá jednomu step.. v popisu.
-- Částky v korunách ve scénářích jsou smyšlené, slouží jen k ukázce výpočtu.

namespace Pravo.DavkaPomoci.Kus07
open Pravo.Spravni

/-- Který požadavek § 20 je sporný. -/
inductive Pozadavek where
  /-- § 20 písm. i), stavebně technický požadavek. -/
  | pismI
  /-- § 20 písm. j), hygienický požadavek. -/
  | pismJ
  /-- Kterýkoli jiný požadavek § 20. -/
  | jiny
deriving DecidableEq, Repr

/-- Kdo posuzuje splnění požadavku. -/
inductive Posuzovatel where
  | uradPrace
  | stavebniUrad
  | ochranaZdravi
deriving DecidableEq, Repr

/-- Postavení člověka vůči dávce. -/
inductive Role where
  | zadatel
  | prijemce
deriving DecidableEq, Repr

/-- Koho Úřad práce informuje o vadném bytu. -/
inductive Adresat where
  | prijemce
  | vlastnik
  | socialniPrace
  | ospod
deriving DecidableEq, Repr

/-- Druh jiného prostoru k bydlení podle § 22 odst. 1. -/
inductive Prostor where
  | ubytovaciZarizeni
  | socialniSluzba
  | zarizeniProDeti
  | rekreacniStavba
  | jinyNezObytny
deriving DecidableEq, Repr

namespace Kroky

/-- § 21 odst. 1 věta první: šetření na místě, když má Úřad práce pochybnost při vyhodnocování
nároku nebo v průběhu výplaty. -/
def setreniNaMiste (vyhodnocovani vyplata pochybnost : Bool) : Bool :=
  (vyhodnocovani || vyplata) && pochybnost

/-- § 21 odst. 1 věty druhá a třetí: písm. i) posuzuje stavební úřad, písm. j) orgán ochrany
veřejného zdraví, ostatní Úřad práce sám. -/
def kdoPosuzuje : Pozadavek → Posuzovatel
  | .pismI => .stavebniUrad
  | .pismJ => .ochranaZdravi
  | .jiny => .uradPrace

/-- § 21 odst. 2: lhůtu k nápravě dostane jen příjemce dávky, a to když byt nesplňuje požadavek
a náprava je možná. -/
def stanovitLhutu (role : Role) (nesplnuje moznaNaprava : Bool) : Bool :=
  role == .prijemce && nesplnuje && moznaNaprava

/-- § 21 odst. 2 a 3: konec lhůty k nápravě. Text neříká, zda lhůta běží od jejího stanovení,
nebo od informování příjemce, proto je to parametr `odInformovani`. -/
def konecNapravy (stanoveni informovani dny : Nat) (odInformovani : Bool) : Nat :=
  Pravo.Spravni.Kroky.konecDny (if odInformovani then informovani else stanoveni) dny

/-- Kolik dní příjemci po informování skutečně zbývá. -/
def zbyvaDni (informovani konec : Nat) : Nat := konec - informovani

/-- § 21 odst. 2 a 3 písm. a): následky nese příjemce, když náprava nepřišla do konce lhůty,
bez ohledu na to, kdo ji mohl zjednat. -/
def ohrozenPrijemce (konecLhuty : Nat) (naprava : Option Nat) : Bool :=
  match naprava with
  | some d => konecLhuty < d
  | none => true

/-- § 21 odst. 3: koho Úřad práce informuje, orgán sociálně-právní ochrany dětí jen při
nezletilém dítěti v domácnosti. -/
def adresati (dite : Bool) : List Adresat :=
  [.prijemce, .vlastnik, .socialniPrace] ++ (if dite then [.ospod] else [])

/-- § 22 odst. 2: pobyt delší než dva měsíce. -/
def delsiNezDvaMesice (od do_ : Nat) : Bool := pridejMesice od 2 < do_

/-- § 22 odst. 2: ubytovací zařízení se schváleným provozním řádem a s ubytováním delším než
dva měsíce. Text neříká, zda se délka měří u zařízení, nebo u žadatele, proto `vykladOsoba`.
Okno šesti měsíců je zjednodušeno na jeden souvislý pobyt. -/
def ubytovaciZarizeni (vykladOsoba provozniRad zarizeniDlouhodobe : Bool)
    (prichod zadost : Nat) : Bool :=
  provozniRad &&
    (if vykladOsoba then delsiNezDvaMesice prichod zadost else zarizeniDlouhodobe)

/-- § 22 odst. 3 a 4: rekreační stavba nebo jiný než obytný prostor musí splnit všechna čtyři
písmena. -/
def splnujePozadavky (uzamykatelny obytnaMistnost technicke vodaZachod : Bool) : Bool :=
  uzamykatelny && obytnaMistnost && technicke && vodaZachod

/-- § 22 odst. 5: rekreační stavbu a jiný než obytný prostor posuzuje stavební úřad. -/
def posuzovatelProstoru : Prostor → Option Posuzovatel
  | .rekreacniStavba => some .stavebniUrad
  | .jinyNezObytny => some .stavebniUrad
  | _ => none

/-- § 22 odst. 6: podnět k sociální práci jen u jiného než obytného prostoru a ubytovacího
zařízení. -/
def podnetSocialniPrace : Prostor → Bool
  | .jinyNezObytny => true
  | .ubytovaciZarizeni => true
  | _ => false

/-- § 23 odst. 1 a 3 písm. a) a b): energie. Příjem nad 1,43násobkem životního minima dává
energetický paušál, pod ním skutečné náklady do 1,2násobku paušálu. Příjem rovný 1,43násobku
splňuje text obou písmen, proto `rovnostJakoB`. -/
def energie (rovnostJakoB : Bool) (prijmy zm pausal skutecne : Nat) : Nat :=
  let p := prijmy * 100
  let h := zm * 143
  let b := min skutecne (pausal * 12 / 10)
  if h < p then pausal
  else if p < h then b
  else if rovnostJakoB then b else pausal

/-- § 23 odst. 1: vlastní byt, družstvo, služebnost: vlastnický paušál a energie. -/
def nakladyVlastni (vlastnickyPausal energie : Nat) : Nat := vlastnickyPausal + energie

/-- § 23 odst. 3: jiný titul: uhrazené nájemné nebo cena ubytování nejvýš do normativního
nájemného a energie. -/
def nakladyNajem (uhrazeno normativ energie : Nat) : Nat := min uhrazeno normativ + energie

/-- § 23 odst. 5: podíl domácnosti na nákladech celého bytu podle počtu osob. -/
def podil (clenu celkem naklady : Nat) : Nat := naklady * clenu / celkem

/-- § 23 odst. 4 a 5: nájemné celého sdíleného bytu omezené normativem a rozdělené podle osob.
Text neříká, podle kolika osob se normativ pro celý byt určí, proto ho dostává jako `normativ`. -/
def sdileneNajemne (normativ najem clenu celkem : Nat) : Nat :=
  podil clenu celkem (min najem normativ)

end Kroky

open Kroky

/-- Happy: pochybnost v průběhu výplaty vede k šetření na místě. -/
theorem happy_setreni_pri_pochybnosti :
    setreniNaMiste false true true = true := by decide +kernel

/-- Happy: stavebně technický požadavek posuzuje stavební úřad. -/
theorem happy_pism_i_stavebni_urad :
    kdoPosuzuje .pismI = .stavebniUrad := by decide +kernel

/-- Happy: příjemce s opravitelnou vadou bytu dostane lhůtu k nápravě. -/
theorem happy_prijemce_dostane_lhutu :
    stanovitLhutu .prijemce true true = true := by decide +kernel

/-- Failing: žadatel, u kterého se vada zjistí už při vyhodnocování nároku, lhůtu nedostane. -/
theorem failing_zadatel_bez_lhuty :
    stanovitLhutu .zadatel true true = false := by decide +kernel

/-- Výklad: lhůta 30 dnů stanovená 1. 12. 2026 a běžící od stanovení končí 31. 12. 2026.
Úřad informoval až 21. 12., příjemci zbývá deset dnů. -/
theorem vyklad_naprava_od_stanoveni :
    zbyvaDni (den 2026 12 21) (konecNapravy (den 2026 12 1) (den 2026 12 21) 30 false) = 10 := by
  decide +kernel

/-- Výklad: tatáž lhůta běžící od informování končí 20. 1. 2027, příjemci zbývá třicet dnů. -/
theorem vyklad_naprava_od_informovani :
    zbyvaDni (den 2026 12 21) (konecNapravy (den 2026 12 1) (den 2026 12 21) 30 true) = 30 := by
  decide +kernel

/-- Happy: náprava 20. 12. 2026 v lhůtě do 31. 12. příjemce neohrozí. -/
theorem happy_naprava_vcas :
    ohrozenPrijemce (den 2026 12 31) (some (den 2026 12 20)) = false := by decide +kernel

/-- Failing: vadu může opravit jen vlastník a udělá to až 15. 1. 2027. Lhůta skončila
31. 12. 2026 a následky nese příjemce. -/
theorem failing_vlastnik_opravi_pozde_prijemce_nese :
    ohrozenPrijemce (den 2026 12 31) (some (den 2027 1 15)) = true := by decide +kernel

/-- Happy: s nezletilým dítětem se informuje i orgán sociálně-právní ochrany dětí. -/
theorem happy_adresati_s_ditetem :
    adresati true = [.prijemce, .vlastnik, .socialniPrace, .ospod] := by decide +kernel

/-- Failing: bez dítěte se orgán sociálně-právní ochrany dětí neinformuje. -/
theorem failing_adresati_bez_ditete :
    (adresati false).contains .ospod = false := by decide +kernel

/-- Výklad: ubytovna se schváleným provozním řádem ubytovává dlouhodobě. Žadatel přišel
1. 11. 2026, o dávku žádá 15. 12. 2026. Měří-li se délka u zařízení, jde o ubytovací zařízení. -/
theorem vyklad_ubytovna_podle_zarizeni :
    ubytovaciZarizeni false true true (den 2026 11 1) (den 2026 12 15) = true := by decide +kernel

/-- Výklad: měří-li se délka u žadatele, tatáž ubytovna ubytovacím zařízením není. -/
theorem vyklad_ubytovna_podle_osoby :
    ubytovaciZarizeni true true true (den 2026 11 1) (den 2026 12 15) = false := by decide +kernel

/-- Happy: chata se vším potřebným splňuje požadavky. -/
theorem happy_chata_splnuje :
    splnujePozadavky true true true true = true := by decide +kernel

/-- Failing: bez provozuschopného záchodu nebo vody chata nevyhoví. -/
theorem failing_chata_bez_vody :
    splnujePozadavky true true true false = false := by decide +kernel

/-- Happy: jiný než obytný prostor posuzuje stavební úřad a jde podnět k sociální práci. -/
theorem happy_nebytovy_prostor :
    posuzovatelProstoru .jinyNezObytny = some .stavebniUrad ∧
      podnetSocialniPrace .jinyNezObytny = true := by decide +kernel

/-- Happy: příjem 12 000 Kč pod hranicí 14 300 Kč, skutečné energie 5 000 Kč, paušál
3 000 Kč: uzná se 3 600 Kč. -/
theorem happy_energie_pod_hranici :
    energie false 12000 10000 3000 5000 = 3600 := by decide +kernel

/-- Happy: příjem 20 000 Kč nad hranicí dává paušál 3 000 Kč. -/
theorem happy_energie_nad_hranici :
    energie false 20000 10000 3000 5000 = 3000 := by decide +kernel

/-- Výklad: příjem přesně 14 300 Kč čtený podle písm. a) dává paušál 3 000 Kč. -/
theorem vyklad_hranice_podle_pism_a :
    energie false 14300 10000 3000 5000 = 3000 := by decide +kernel

/-- Výklad: tentýž příjem čtený podle písm. b) dává 3 600 Kč. -/
theorem vyklad_hranice_podle_pism_b :
    energie true 14300 10000 3000 5000 = 3600 := by decide +kernel

/-- Happy: nájem 12 000 Kč pod normativem 13 000 Kč se uzná celý i s energiemi. -/
theorem happy_najem_pod_normativem :
    nakladyNajem 12000 13000 3000 = 15000 := by decide +kernel

/-- Failing: nájem 18 000 Kč nad normativem 13 000 Kč se uzná jen do normativu. -/
theorem failing_najem_nad_normativem :
    nakladyNajem 18000 13000 3000 = 16000 := by decide +kernel

/-- Happy: vlastník bytu dostane vlastnický paušál a energie. -/
theorem happy_vlastni_byt :
    nakladyVlastni 4000 3000 = 7000 := by decide +kernel

/-- Výklad: byt za 20 000 Kč, jednočlenná domácnost ze čtyř osob. Normativ podle domácnosti
žadatele (8 000 Kč) dává podíl 2 000 Kč. -/
theorem vyklad_sdileny_byt_normativ_domacnosti :
    sdileneNajemne 8000 20000 1 4 = 2000 := by decide +kernel

/-- Výklad: normativ podle všech čtyř osob v bytě (15 000 Kč) dává podíl 3 750 Kč. -/
theorem vyklad_sdileny_byt_normativ_vsech :
    sdileneNajemne 15000 20000 1 4 = 3750 := by decide +kernel

end Pravo.DavkaPomoci.Kus07
