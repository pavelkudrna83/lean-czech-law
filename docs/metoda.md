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

Předpisy účinné ke dni kontroly, s územní platností pro Českou republiku. Výchozí vzorek tvoří zákony a ústavní zákony včetně Listiny, rozšířený vzorek přidává vyhlášky a nařízení vlády. Vynechávají se:

- čisté novely (předpis, který jen mění jiný předpis, nemá vlastní obsah, který by mohl zastarat),
- jednorázové zákony (státní rozpočet, státní závěrečný účet),
- předpisy s územní platností jen pro Slovensko z doby federace.

## Co se hledá

| Kategorie | Pravidlo |
|---|---|
| Odkaz se brzy rozbije | Odkaz míří na předpis, jehož zrušení je už schválené a nastane do dvou let |
| Překlep | Zdvojené funkční slovo nebo přídavné jméno („podle podle“, „humánního humánního“) |
| Nemožné datum | Datum, které v kalendáři neexistuje |
| Odkaz na zrušený předpis | Odkaz míří na předpis, který už neplatí. Zatím jen kandidáti, viz Omezení |

Kategorie „odkaz na neexistující ustanovení“ se počítá, ale nezveřejňuje se. Při ručním ověření byla skutečnou chybou jen 1 z 30, zbytek byly chyby převodu dat (přílohy, mezinárodní smlouvy, číslování bodů).

## Jak se odlišuje chyba od záměru

Většina odkazů na zrušené předpisy je v pořádku, protože je tam zákonodárce dal schválně. Vyřazují se:

- místa, která podle typu fragmentu v e-Sbírce jsou novelizační body, přechodná, zrušovací nebo účinnostní ustanovení,
- místa, jejichž text nebo text nadřazeného bodu a jeho úvodní věty obsahuje znaky záměru („dosavadní“, „zrušuje se“, „ve znění účinném do“, „byl zrušen“, „Přechodná ustanovení“ a podobně),
- citace v řetězu „ve znění zákona č. …“,
- odkazy jen názvem, kde text číslo předpisu necituje a propojení je dílem e-Sbírky,
- odkazy v předpisech starších než rok 1990, které pocházejí z doby vzniku textu,
- odkazy na předpisy, které samy jsou novelou (historický výčet změn).

U překlepů se ignoruje zdvojené podstatné jméno, které bývá správně („náklady náklady, které…“), zvratné „se se“ a tabulky převedené do textu bez mezer mezi buňkami.

Každé pravidlo vzniklo z konkrétního falešného nálezu a má test v `tests/Testy.cs`.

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

Rozšířený vzorek s vyhláškami a nařízeními ručně ověřený zatím není.

## Omezení

- Kategorie „odkaz na zrušený předpis“ je zatím převážně šum. Zbylé případy jsou hlavně záměrné odkazy v přechodných ustanoveních, která e-Sbírka neoznačila typem fragmentu.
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

Formát výstupu popisuje [nalezy-schema.md](nalezy-schema.md).
