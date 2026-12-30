---
title: Metoda strojové kontroly českého práva
created: 2026-12-13
status: draft
tags: [pravo-lean, metoda]
---

# Metoda strojové kontroly českého práva

Kontrola hledá v účinných předpisech Sbírky zákonů chyby, které se dají poznat strojově a ověřit bez výkladu práva: odkazy na předpisy, které už neplatí nebo brzy platit přestanou, a překlepy. Neposuzuje, jestli je právo dobré, jen jestli je vnitřně konzistentní.

## Zdroj dat

- **Otevřená data e-Sbírky** (Ministerstvo vnitra), denní exporty v gzip JSON, bez registrace. Použité soubory:
  - `001` znění předpisů a jejich účinnost,
  - `003` struktura znění (paragrafy, odstavce, body),
  - `004` texty fragmentů a jejich typ,
  - `006` metadata (druh, datum zrušení, územní platnost),
  - `008` odkazy mezi předpisy, které e-Sbírka už propojila na konkrétní předpis a ustanovení.
- **Otevřená data Poslanecké sněmovny**, soubor `tisky.zip` se sněmovními tisky a stavem jejich projednávání.

Odkazy tedy nehledáme v textu sami. Bereme propojení, která připravila e-Sbírka, a kontrolujeme, kam vedou. Díky tomu kontrola nepotřebuje jazykový model a celý běh trvá zhruba tři minuty na notebooku.

## Rozsah

Předpisy účinné ke dni kontroly, s územní platností pro Českou republiku. Kontrola má tři vzorky:

| Vzorek | Druhy předpisů | Spuštění |
|---|---|---|
| výchozí | zákony a ústavní zákony včetně Listiny | `./beh.sh` |
| rozšířený | navíc vyhlášky a nařízení vlády | `PRAVO_DRUHY=ZAKON,ZAKONUST,VYHLASKA,NARIZVLA` |
| všechny předpisy | všech 31 druhů ve Sbírce zákonů (zhruba 15 000 předpisů) | `./beh-vse.sh` |

Vynechávají se:

- čisté novely (předpis, který jen mění jiný předpis, nemá vlastní obsah, který by mohl zastarat), včetně starších názvů s vydavatelem („Vyhláška federálního ministerstva dopravy o změně vyhlášky …“),
- jednorázové předpisy (státní rozpočet, státní závěrečný účet, roční program statistických zjišťování, roční úprava náhrady za ztrátu na výdělku),
- předpisy s územní platností jen pro Slovensko z doby federace.

Odkazové kategorie se počítají jen v předpisech, které se novelizují a mají držet krok s platným právem (zákony, ústavní zákony, vyhlášky, nařízení vlády, nařízení, vládní vyhlášky a zákonná opatření, k tomu Listina). Nálezy Ústavního soudu, úplná znění, sdělení, oznámení, usnesení, rozhodnutí a opatření jsou texty k době vydání a odkaz na tehdy platné právo je v nich správně. Překlepy a nemožná data se hledají ve všech druzích kromě opravy chyby, která chybný text cituje schválně.

## Co se hledá

| Kategorie | Pravidlo |
|---|---|
| Odkaz se brzy rozbije | Odkaz míří na předpis, jehož zrušení je už schválené a nastane do dvou let |
| Překlep | Zdvojené funkční slovo nebo přídavné jméno („podle podle“, „humánního humánního“) |
| Nemožné datum | Datum, které v kalendáři neexistuje |
| Odkaz na zrušený předpis | Odkaz míří na předpis, který už neplatí. Spolehlivé hlavně u vyhlášek a nařízení, viz Měření spolehlivosti |
| Prováděcí předpis bez zákona | Úvodní věta předpisu („Ministerstvo stanoví podle § … zákona č. …:“) se opírá o zákon, který je zrušený nebo se brzy zruší, a předpis sám zrušený není |
| Dvě ustanovení se stejným číslem | Předpis obsahuje dva paragrafy se stejným označením (e-Sbírka je značí `par_21:2`). Vyřazuje se dvojí znění téhož paragrafu, které nechala v datech konsolidace |

Kategorie „odkaz na neexistující ustanovení“ se počítá, ale nezveřejňuje se. Kontrola čte citace přímo z textu („§ 34 odst. 5“, „podle písmene c)“, „§ 5 zákona č. 1/2000 Sb.“) a hledá citované ustanovení v osnově účinného znění cílového předpisu. Stav měření je v oddílu Měření spolehlivosti.

## Kdo chybu způsobil

U odkazu na ustanovení, které v cíli chybí, se v konsolidačních vazbách e-Sbírky dohledá novela, která ho zrušila nebo přečíslovala. Nejvíc váží zrušení nebo přečíslování samotného ustanovení či jeho nadřazeného uzlu, pak vložení nebo zrušení sousedního ustanovení (posunuté číslování) a nakonec změna nadřazeného uzlu. Ze stejné úrovně platí nejhlubší a nejpozdější změna účinná nejpozději v den kontroly.

## Důkaz v Lean 4

Ke každému nálezu, který stojí na osnově předpisu nebo na seznamu zrušených předpisů, vznikne věta v Lean 4 a jádro Lean ji ověří. Osnova předpisu je vyvážený vyhledávací strom kódů kotev, seznam zrušených předpisů také. Obecné věty v `lean/Pravo/Zaklad.lean` dokazují, že hledání v seřazeném stromu je správné. Věta o nálezu pak tvrdí například „§ 5 odst. 4 v osnově účinného znění předpisu 1/2000 Sb. není“ nebo „předpis 1/1990 Sb. je v seznamu zrušených předpisů“. Důkazy používají jen `decide +kernel`, žádné `sorry` ani `native_decide`, a příkaz `#jen_standardni_axiomy` v `lean/Pravo/Audit.lean` odmítne každou větu, která by se opírala o jiný axiom než standardní tři.

Lean dokazuje, že tvrzení plyne z dat e-Sbírky, jak je kontrola přečetla. Nedokazuje, že data jsou správná, že kontrola přečetla citaci v textu dobře, ani že jde o chybu, a ne o záměr. To zůstává na pravidlech a na měření spolehlivosti.

```bash
dotnet run src/pravo.cs -- lean vystup/nalezy.json vystup/osnovy.json lean
cd lean && lake build
```

## Jak se odlišuje chyba od záměru

Většina odkazů na zrušené předpisy je v pořádku, protože je tam zákonodárce dal schválně. Vyřazují se:

- místa, která podle typu fragmentu v e-Sbírce jsou novelizační body, přechodná, zrušovací nebo účinnostní ustanovení,
- místa, jejichž text nebo text nadřazeného bodu a jeho úvodní věty obsahuje znaky záměru („dosavadní“, „zrušuje se“, „ve znění účinném do“, „byl zrušen“, „Přechodná ustanovení“ a podobně),
- citace v řetězu „ve znění zákona č. …“,
- odkazy jen názvem, kde text číslo předpisu necituje a propojení je dílem e-Sbírky,
- odkazy v předpisech starších než rok 1990, které pocházejí z doby vzniku textu,
- odkazy na předpisy, které samy jsou novelou (historický výčet změn),
- číslo, které je součástí názvu jiného předpisu („zákon č. 56/2001 Sb., … a o změně zákona č. 168/1999 Sb.“),
- odkazy na předpis, který byl zrušený už v den účinnosti zdroje nebo dřív (rehabilitace a restituce odkazují na zákony z 50. let vědomě),
- předměty zřízené podle starého zákona („území vyhlášená podle § 8 zákona č. 40/1956 Sb. jsou nadále chráněna“) a nadpisy novelizačních částí („Změna a doplnění zákona č. …“).

U odkazu, který se brzy rozbije, se vyřazuje zdroj, který zanikne nejpozději se svým cílem (prováděcí vyhláška se ruší spolu se zákonem). U prováděcího předpisu bez zákona se vyřazuje úvodní věta, která cituje ústavní zákon jako tehdejší základ pravomoci, a předpisy, které jen prohlašují předmět ochrany (chráněné území, léčivý zdroj, ochranné pásmo), protože ten trvá podle přechodných ustanovení nového zákona.

U nemožného data se nehlásí den nad 31. Vzniká z tabulky převedené do textu bez mezer, kde „Praha 8“ a „9. prosince“ dají „89. prosince“.

Metadata e-Sbírky mají u zhruba 500 předpisů víc záznamů. Platí ten s nejvyšším `metadata-id`, jinak by starší záznam bez data zrušení vydával zrušený předpis za účinný.

U překlepů se ignoruje zdvojené podstatné jméno, které bývá správně („náklady náklady, které…“), zvratné „se se“ a tabulky převedené do textu bez mezer mezi buňkami.

Každé pravidlo vzniklo z konkrétního falešného nálezu a má test v `tests/Testy.cs`.

## Výjimky a čas

Značka `ustanoveni..` v popisu říká jen to, že řádek odkazuje na existující ustanovení. Neříká, že popis pokryl všechno.
Proto program sám hledá v textu předpisu věty s výjimkou (`nevztahuje se`, `s výjimkou`, `to neplatí` a podobně) a odstavce,
ke kterým popis nic neříká. Každá věta s výjimkou musí mít v popisu jednu ze značek:

- `vyjimka..<ustanovení>` u řádku, který výjimku popisuje,
- `// bezvyjimky..<ustanovení> „doslovná citace“ důvod`, když věta výjimkou ve skutečnosti není,
- `// vynechano..<ustanovení> důvod` u odstavce, který se nepřevádí.

Bez toho brána nově převáděný kus nepřijme. V Leanu má pravidlo s výjimkami tvar `Pravidlo` (`lean/Pravo/Pravidlo.lean`) a
scénář nálezu musí dokázat, že pravidlo na člověka z příkladu dopadá, tedy že na něj nemíří žádná z výjimek.

Nálezy se kontrolují ve dvou kolech a sporné ještě ve třetím. První rozhodne, jestli je nález skutečný. Druhé dostane potvrzené nálezy s očíslovanými
větami, které je mohou zužovat, a ke každé se musí vyjádřit. Zúžení se připíše k popisu nálezu větou „Neplatí pro…“.
Když některá věta nález vyvrací, je to jen námitka. Rozhodne o ní třetí kolo: silnější model dostane nález a text dotčených
paragrafů, o námitce neví a má říct, jestli následek nastane, a opsat větu zákona, o kterou se opírá. Nález se zamítne, jen když
se obě posouzení shodnou a opsaná věta v textu opravdu je. Nález bez úplného vyjádření na web nejde. Verdikt prvního kola se ve druhém znovu neposuzuje, protože
opakovaný dotaz na totéž dává u hraničních nálezů různé odpovědi.

Čas má vlastní typy (`lean/Pravo/Cas.lean`): `Lhuta` běží ode dne události a končí podle § 40 správního řádu, `KalendarniRok`,
`KalendarniMesic` a `KalendarniCtvrtleti` jsou období od prvního do posledního dne. Zaměnit jedno za druhé překladač nedovolí.
Příklady s přestupným rokem, koncem měsíce a svátky jsou v `lean/Pravo/CasTesty.lean`.

Seznam výjimek a nepokrytých odstavců předpisu vypíše `pravo.cs -- vyjimky <text.tsv> <složka>`.

## Skupiny nálezů

Hlavní číslo jsou jen chyby, které ve Sbírce trvají dnes a jdou opravit novelou. Ostatní nálezy mají vlastní seznam a vlastní počet (`src/Skupiny.cs`):

| Skupina | Co v ní je |
|---|---|
| `zamerne` | Platný předpis posílá čtenáře do zrušeného předpisu a podle posudku to dělá schválně. Ruční ověření má přednost před posudkem modelu. Nejasnost to je i tak. Občan má znát zákony, které platí dnes, a zrušené ho zajímat nemusí. |
| `brzy` | Odkazovaný předpis dnes platí, ale jeho zrušení je už schválené. Chybou se odkaz stane až dnem zrušení. |
| `mimo_novelu` | Překlepy ve sděleních o mezinárodních smlouvách a v oznámeních úřadů. Nenovelizují se, opravit je může jen sdělení o opravě chyby. |

Jedna věta obvykle dá víc odkazů, na celý předpis i na jeho paragraf. Když posudek označí za záměrný aspoň jeden z nich, patří do skupiny `zamerne` celé místo (stejné ustanovení a stejný odkazovaný předpis). Verdikt „záměrný odkaz“ se nepoužije u překlepů, protože překlep odkazem není. Posudek modelu žádný nález nevyřadí. Vyřadí ho jen data ze Sbírky: ustanovení, které starý předpis výslovně zachovává, oprava účinná nejpozději dnem zrušení cíle, nebo nesoulad s dumpy e-Sbírky. Nález bez platného posudku čeká a do seznamů se nedostane.

Prováděcí předpis, který se v úvodní větě opírá i o platný zákon, není bez zákona. Nález zůstává, ale popis jmenuje platný zákon a mluví jen o části předpisu (`zmocneni_i_podle`). Novely za „ve znění“ se za další zákon nepočítají.

Propojení v datech e-Sbírky někdy míří na jiný paragraf nebo odstavec, než jaký stojí v textu. U zrušených předpisů se proto číslo srovná s textem, rozsahy a čísla psaná slovem se nechávají.

## Cesta nálezu k ověření

1. **Kontrola** najde kandidáta v dumpech e-Sbírky.
2. **Doklady** (`src/Doklady.cs`) dohledají zrušovací ustanovení, nástupce a přechodná ustanovení. Hledají se zmínky o předpisu s nálezem i o zrušeném cíli a ustanovení o dosavadních předpisech.
3. **Posudek** (`src/Rozbor.cs`) píše jazykový model jen z dokladů.
4. **Brána** (`src/Brana.cs`) porovná posudek s doklady. Neprojde posudek, který popírá existující doklad, tvrdí nedoložený přechodný stav nebo uvádí předpis či datum mimo podklady. Model dostane výtky a zkusí to znovu, nejvýš třikrát.
5. **Zdroj** (`src/Zdroj.cs`) porovná nález znovu přímo s dumpy: platnost znění, citovaný text, číslo cíle a datum zrušení.

Když se doklady změní, jde nález k modelu znovu. Do té doby platí starší posudek, pokud novým dokladům neodporuje. Nově nalezené přechodné ustanovení o cíli vyžádá nový posudek, jen když ho ten dosavadní popírá.

## Je oprava na cestě

Ke každému nálezu se zjišťuje:

1. **Sbírka.** Jestli předpis má už vyhlášené, ale ještě neúčinné znění. Když v něm chybný odkaz nebo překlep chybí, chyba je už opravená a čeká na účinnost. Když v něm zůstává, nová novela ji přehlédla. Pozor, když novela přečísluje ustanovení, může to vypadat jako oprava.
2. **Sněmovna.** Jestli Poslanecká sněmovna v aktuálním volebním období projednává návrh zákona, jehož úplný název cituje číslo předpisu s chybou. Shoda říká jen, že se předpis mění, ne že se opraví právě tahle chyba. Vyhlášky a nařízení vlády mění vláda a ministerstva a jejich rozpracované návrhy v otevřených datech nejsou.

## Měření spolehlivosti

Náhodný vzorek nálezů (seed 42) se ručně posoudí podle úryvku textu, cíle odkazu a data zrušení. Každý nález dostane verdikt správně, záměrně, chyba dat, nebo nejisté. Po každé úpravě pravidel se verdikty přenesou na nový běh a spolehlivost se počítá jen na nálezech, které zůstaly.

Stav k 11. 12. 2026 (výchozí vzorek zákonů):

| Kategorie | Ručně ověřeno | Skutečná chyba |
|---|---|---|
| Odkaz se brzy rozbije | 4 | 4 |
| Překlep | 4 | 4 |
| Odkaz na zrušený předpis | 13 | 0 |

Stav k 13. 12. 2026 (všechny předpisy, verdikty v `overeni/overeni-vse-2026-12-13.json`):

Návrhový vzorek (30 odkazů na zrušený předpis, seed 42, a všechny dvojice zdroj → cíl u nových kategorií) posloužil k úpravě pravidel. Před úpravou bylo skutečnou chybou 13 z 30 odkazů na zrušený předpis. Na nálezech, které po úpravě zůstaly, je to 13 z 16, ale to je odhad příliš příznivý, protože pravidla vznikla právě z tohoto vzorku.

Poctivý odhad dává kontrolní vzorek 20 dosud neviděných nálezů (seed 7), posouzený až po úpravě pravidel:

| Kategorie | Kontrolní vzorek | Skutečná chyba | Záměrné | Nejisté |
|---|---|---|---|---|
| Odkaz na zrušený předpis, celkem | 20 | 11 | 8 | 1 |
| z toho vyhlášky a nařízení vlády | 10 | 9 | 0 | 1 |
| z toho zákony | 10 | 2 | 8 | 0 |

Dva záměrné nálezy kontrolního vzorku (nadpisy „Změna a doplnění zákona“) vyřadilo pravidlo přidané po něm, takže na zbylých je to 11 z 18.

| Kategorie (návrhový vzorek, po dvojicích) | Ověřeno | Skutečná chyba | Nejisté |
|---|---|---|---|
| Prováděcí předpis bez zákona, po úpravě pravidel | 13 | 8 | 5 |
| Odkaz se brzy rozbije, mimo zákony | 4 | 4 | 0 |

Stav k 15. 12. 2026 pro odkaz na neexistující ustanovení (všechny předpisy). Návrhový vzorek 30 nálezů posoudil nezávislý hodnotitel: 8 skutečných chyb, 16 chyb čtení citace, 4 chyby dat a 2 nejisté. Podle něj se upravilo čtení citací (zkratky zákonů, zákon jmenovaný dál ve větě, písmena psaná slovem, odkazy na body přílohy, slepené tabulky, ustanovení slité v textu nadřazeného odstavce) a nálezů ubylo z 976 na 395. Kontrolní vzorek 30 dosud neviděných nálezů po úpravě:

| Kategorie | Kontrolní vzorek | Skutečná chyba | Chyba čtení | Chyba dat | Záměrné | Nejisté |
|---|---|---|---|---|---|---|
| Odkaz na neexistující ustanovení | 30 | 6 | 10 | 4 | 1 | 9 |

Verdikty kontrolního vzorku jsou v `overeni/neexistujici-kontrolni-2026-12-15.json` k nálezům v `overeni/nalezy-vse-2026-12-15.json`. Všech 9 nejistých má v datech prázdný celý cílový paragraf, takže nejde poznat, jestli byl zrušený, nebo jen chybí v datech. Kategorie proto zůstává mimo web. Duplicitní paragrafy jsou v běhu nad všemi předpisy tři a všechny jsou skutečné (dva § 2 ve vyhlášce 10/2012 Sb., dva § 5 ve vyhlášce 49/2011 Sb. a dva § 165 ve vyhlášce 55/2011 Sb.).

## Dá se předpis ještě použít na nový případ

Odkaz na zrušený předpis je chyba tam, kde se podle textu postupuje dnes. Předpis, do kterého už nikdo nový vstoupit nemůže, se použije nejvýš při kontrole starých případů. Krok `pouziti` proto každý nález o odkazu nebo zmocnění zařadí:

| Skupina | Kdy | Co se stane |
|---|---|---|
| chyba | nic nebrání použití na nový případ | zůstává v seznamu a v počtech |
| `minulost` | lhůta pro žádosti podle textu skončila, nebo název předpisu končí „pro rok RRRR“ a ten rok uplynul | nepočítá se mezi chyby, web ho ukazuje zvlášť i s dokladem |
| `nejiste` | předpis se týká dávné doby, ale konečné datum v textu není, nebo je rok jen částí složeného názvu | zůstává mezi chybami se štítkem |

Posouzené předpisy jsou v `pouziti/predpisy.json`. U každého je ustanovení, doslovný text a datum znění, ke kterému posouzení platí. Když předpis dostane nové znění, posouzení přestane platit, nález se vrátí mezi chyby jako nejistý a denní běh na to upozorní. U dalších ověřených znění se datum doplní do `dalsiZneni`. Jazykový model při rozboru hlásí podezření na použití jen pro minulost, ale kvůli němu se nález z chyb nevyřadí, jen se označí jako nejistý. Verdikt „záměrný odkaz“ nález z hlavního čísla přesune do vlastní skupiny a „přechodný stav“ ho vyřadí (viz Skupiny nálezů). Překlepy, zdvojená čísla a neexistující data se netřídí, protože jsou chybou v textu vždycky.

Skupinu „jen pro minulost“ dál zpřesňují tři kontroly (od 23. 12. 2026). Krok `pouziti-fakta` je spočítá z e-Sbírky při každém denním běhu, verdikt o závazcích je uložený v `pouziti/zavazky.json`.

1. **Novely.** Když stát předpis změnil samostatnou novelou až po skončení lhůty (`konec` v `pouziti/predpisy.json`, u předpisů „pro rok“ konec roku), nebo už vyhlásil novelu, která teprve nabude účinnosti, předpis ze skupiny vypadne mezi nejisté. Hromadné novely („kterým se mění některá nařízení“) a nové úpravy, které starý předpis jen mění „a o změně nařízení č. X“, se nepočítají, protože obvykle jen přepisují odkazy dobíhajících případů. Samostatné novely pozná krok jen s konsolidačními vazbami (`007PravniAktKonsolidacniVazba`), budoucí znění vždy.
2. **Kdo na předpis věcně odkazuje.** Počítají se odkazy z normy dnes účinného znění jiných předpisů (`008PravniAktOdkaz`). Poznámky pod čarou a odkazy ze spotřebovaných novel se nepočítají. Předpis s věcnými odkazy patří do skupiny „lze zrušit po úpravě navazujících předpisů“.
3. **Co z předpisu ještě běží.** Jazykový model (`pouziti-zavazky`) přečte celý text a najde, co trvá i po skončení lhůty, například trvání staveb, zákazy převodu, uchovávání záznamů nebo vracení podpor. Spočítá nejzazší den. Když je ještě před námi, předpis patří do skupiny „ještě doběhne“ a web u něj píše, že je to verdikt modelu. Předpis bez posouzení je „zatím neprověřený“.

Zbylé předpisy jsou „lze zrušit bez dopadu“. Web je přesto vede jen jako kandidáty na prověření, protože odkazy jen názvem a odkazy z unijního práva v datech e-Sbírky chybí. Vzorem pro testy je dvanáct předpisů ručně ověřených 22. 12. 2026. Zákon 197/2022 Sb. vypadne kvůli vyhlášené novele 215/2026 Sb., nařízení 79/2007 Sb. jde zrušit až po úpravě navazujících nařízení a ostatních deset zůstává bez dopadu.

## Omezení

- Kategorie „odkaz na zrušený předpis“ je spolehlivá u vyhlášek a nařízení vlády, kde jde téměř vždy o odkaz, který po zrušení cíle nikdo neaktualizoval. U zákonů zůstávají hlavně záměrné odkazy v historických zákonech z let 1990 a 1991 (rehabilitace, restituce, jednorázové úpravy) a v dočasných zákonech, které e-Sbírka nijak neoznačuje.
- „Prováděcí předpis bez zákona“ je nejisté tam, kde předpis provádí i jiný zákon, který dál platí. Kontrola zatím nepozná, jestli nový zákon starý prováděcí předpis výslovně ponechal v přechodných ustanoveních.
- Ověření z 13. 12. 2026 dělal jazykový model podle úryvků, cíle a data zrušení, ne člověk s právním vzděláním. Verdikty stojí za kontrolu právníkem, hlavně u nejistých.
- Kontrola věří propojení odkazů v e-Sbírce. Když e-Sbírka odkaz propojí špatně, kontrola chybu e-Sbírky vydá za chybu předpisu, proto se odkazy jen názvem vyřazují.
- Úryvky v nálezech jsou krátké, takže ruční ověření může být nejisté tam, kde rozhoduje širší kontext.

## Jak to spustit

```bash
./beh.sh 2026-12-11
```

Skript spustí testy, kontrolu výchozího vzorku, přenese ruční ověření a vytvoří `vystup/prehled.html` a `vystup/souhrn.html`. Rozšířený vzorek a Sněmovna:

```bash
PRAVO_DRUHY=ZAKON,ZAKONUST,VYHLASKA,NARIZVLA dotnet run src/pravo.cs -- kontrola data vystup-sirsi 2026-12-11
```

```bash
dotnet run src/pravo.cs -- snemovna data/psp/tisky vystup-sirsi/nalezy.json
```

Všechny předpisy včetně přenesení ručního ověření, Sněmovny a HTML výstupů ve `vystup-vse/` (zhruba pět minut):

```bash
./beh-vse.sh 2026-12-11
```

Výsledky běhu z 13. 12. 2026 shrnuje [vysledky-vse-2026-12-13.md](vysledky-vse-2026-12-13.md).

Formát výstupu popisuje [nalezy-schema.md](nalezy-schema.md). Denní běh na serveru a hlášení změn popisuje [server.md](server.md).
