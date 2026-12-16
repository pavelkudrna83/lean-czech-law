---
title: Index ustanovení a delegování práce dobrovolníkům
created: 2026-12-16
status: draft
tags: [pravo-lean, navrh, index, konflikty, dobrovolnici]
navazuje_na: "session Vektorový strom slov (1. 11. 2026), slovníkové atomy a dvoustupňové hledání"
---

# Index ustanovení a delegování práce dobrovolníkům

Návrh k debatě, zatím nic z toho není implementované. Implementace až po schválení.

Druhá fáze projektu hledá konflikty a nekonzistence mezi ustanoveními napříč zákony. Porovnat každé ustanovení s každým nejde. Ustanovení je zhruba 200 000 (hrubý odhad z 56 mil. znaků po asi 300 znacích), takže dvojic by byly desítky miliard. Tenhle návrh popisuje index, který vybere jen kandidáty, a model práce, který jde rozdělit mezi dobrovolníky tak, aby výsledek nešel podvrhnout.

## 1. Princip: slovníkové atomy a dvoustupňové hledání

Navazuje na debatu z 1. 11. Ustanovení i zkoumaná situace se rozloží na atomy ze stejného omezeného slovníku. První stupeň vrátí širší množinu kandidátů, ze které nesmí nic podstatného uniknout. Druhý stupeň je zpřesní. Nejdřív úplnost, pak přesnost.

Dvě ustanovení jsou v konfliktu, když mluví o **téže situaci** a dávají **jiný výsledek**. Atomy se proto nedělí jen podle tématu, ale do os:

| Osa | Příklady atomů |
|---|---|
| kdo | správní orgán, účastník, zaměstnavatel |
| úkon | doručit, podat odvolání, vydat rozhodnutí |
| předmět | písemnost, rozhodnutí, dávka |
| čas | lhůta, den, účinnost |
| modalita | musí, smí, nesmí |

Kandidáti na konflikt jsou ustanovení, která sdílejí kdo, úkon a předmět. Každé ustanovení má jen pár takových kombinací, takže porovnání neroste s druhou mocninou.

## 2. Slovník

- **Strom, ne plochý seznam.** Každá věta se obarví co nejjemněji (například „doručení fikcí“), ale hledá se o úroveň či dvě výš („doručení“). Hloubka hledání je knoflík, který se nastaví bez přebarvování.
- **Osy se násobí.** I padesát atomů na ose dává ve třech osách 125 000 přihrádek. Malý slovník na ose se dá označovat konzistentně a přitom jemně třídí.
- **Univerzální primitiva nestačí.** Zhruba 65 sémantických primitiv je na právo moc hrubých, protože „někdo“, „dělat“ a „muset“ obsahuje skoro každé ustanovení. Očekávaná velikost je stovky až nízké tisíce právních atomů.
- **Slovník je společný slovník pojmů v Lean.** Je to tentýž krok, který je v plánu konfliktů jako „Sjednotit společné pojmy a lhůty v Lean 4“. Na konci ho projde a doladí člověk přesně pro právní účel.

## 3. Obarvení se odvozuje z převodu

Obarvení není samostatný průchod modelem nad textem. Spočítá se z převodu do FlowBizSpec a Lean, takže zdroj pravdy je jeden a obarvení s převodem nemůže být v rozporu.

- Převod ke každé větě ve FlowBizSpec připíše tagy ze slovníku. Dnes píše `actor..` a `ustanoveni..`, nově přibudou třeba `ukon..dorucit` a `predmet..pisemnost`. Vlastní tagy specifikace FlowBizSpec dovoluje.
- Modalitu a lhůty už převod nese ve struktuře (`IF`, `FAIL`, `WAIT … AT MOST 10 days`).
- Obarvení je pak deterministický výpočet za sekundy. Po změně slovníku se jen přepočítá a model nemusí znovu číst zákony.
- Kdokoli si obarvení může přepočítat a porovnat. Pro delegování je to klíčové.

Úprava převodu (`src/Formalizace.cs`, prompt převodu) je samostatný krok po schválení. Hotové zákony (500/2004 Sb., 151/2025 Sb.) dostanou tagy doplňkovým průchodem nad svým FlowBizSpec, ne novým převodem.

**Záchranná síť.** Co převod vynechá, v obarvení chybí. Proto vedle indexu atomů poběží lokální vícejazyčný embeddingový model nad původním textem (bez API, na Macu). Doplní kandidáty, kteří nesdílí atomy, ale znějí podobně. Zavede se, až měření ukáže, že bez něj index propouští.

## 4. Od kandidátů k ověření

1. **Index atomů** vrátí dvojice se stejným kdo, úkonem a předmětem. Odhad je řádově miliony dvojic.
2. **Deterministické síto** pustí dál jen dvojice s jinou modalitou nebo jinou lhůtou. Na model zbydou desítky až stovky tisíc dvojic.
3. **Ověření** modelem a v Lean, kde se nález opírá o formalizaci obou stran. Ověření potřebuje převedené oba zákony, index ne.

Index může řídit i pořadí převodu. Zákony s nejvíc kandidáty na konflikt se převedou dřív, takže druhá fáze dostane práci rychleji.

## 5. Měření: optimum slovníku a únik

Počet atomů ani hloubka hledání se nehádá, měří se.

**Vzorek přes celý rozsah:** ústavní zákony a Listina, velké kodexy i malé zákony, nařízení vlády, vyhlášky, nálezy Ústavního soudu a rozsudky Nejvyššího a Nejvyššího správního soudu. Rozsudky v e-Sbírce nejsou, jejich zdroj a dostupnost otevřených dat je potřeba ověřit. Rozsudek se obarví stejně jako ustanovení, protože i on říká, jaký výsledek má určitá situace.

**Měří se na každé úrovni stromu:**

| Veličina | Jak |
|---|---|
| shoda | dvě nezávislá obarvení (jiný model nebo jiný běh převodu), jak často se shodnou |
| kandidáti | kolik jich v průměru vyjde na jedno ustanovení |
| záchyt | jestli se mezi kandidáty objeví každá známá dvojice (potvrzené nálezy, odkazy mezi ustanoveními z e-Sbírky) |
| únik | náhodný vzorek dvojic **mimo** kandidáty projde model naplno a každý nalezený konflikt je únik indexu |

Hledá se na nejhlubší úrovni, kde je shoda kolem 95 % a záchyt známých dvojic úplný. Při každé změně slovníku se měření zopakuje.

## 6. Delegování dobrovolníkům

### 6.1 Co dobrovolník potřebuje

- Předplatné Claude a Claude Code. Převod dělá jeho Claude Code přímo podle skillu v repu, bez ClaudePoolu a bez n8n.
- Hotové prostředí z repa (devcontainer), které se otevře v GitHub Codespaces nebo ve VS Code a má v sobě .NET i Lean. Lean je tu bez velkých knihoven, takže je prostředí malé.
- Požadovanou úroveň modelu a effortu uvádí zadání. Dokázat, jaký model opravdu použil, nejde (deník běhu je jen jeho prohlášení), proto úroveň hlídá kvalita výsledku.

### 6.2 Přidělování

- **Identita je GitHub účet.** Žádná vlastní registrace, hesla ani osobní údaje. Účet musí mít nějaké stáří a historii, třeba 3 měsíce.
- **Fronta jsou GitHub issues** ve veřejném repu. Generátor z `formalizace/predpisy.json` a osnovy e-Sbírky založí jedno issue na úkol s rozsahem kusů, hashem vstupního textu a verzí slovníku.
- **Úkol trvá zhruba hodinu**, podle tempa Správního řádu je to 15 až 20 kusů.
- Dobrovolník si úkol vezme komentářem `/beru`. GitHub Action mu úkol přiřadí a založí větev s manifestem.
- Na `personix.org/failing-state/law/` bude stránka „Zapoj se“ se seznamem volných úkolů. Jen čte veřejné issues, na serveru nic nového neběží.
- Když do 3 dnů nepřijde odevzdávka, úkol se uvolní.

### 6.3 Překryv

Každé ustanovení dělají dva lidé nezávisle. Tři lidé tam, kde je chyba drahá: ústavní zákony, ustanovení po neshodě a práce nových dobrovolníků.

Úkoly se překrývají posunutým oknem:

```
úkol A: kusy  1–16
úkol B: kusy  9–24
úkol C: kusy 17–32
```

Každý dobrovolník se tak porovná se dvěma různými lidmi. Kus je jednou na začátku a jednou na konci úkolu, takže se ukáže i závislost výsledku na tom, co model četl předtím. Kdo dělá který překryv, losujeme my, a partnera se dobrovolník nedozví.

Práce dobrovolníků se tím zdvojnásobí. Náš kontrolní vzorek běží navíc z našeho ClaudePoolu.

### 6.4 Odevzdání

Veřejné je zadání, nástroje, slovník a výsledky **po review**. Rozpracované odevzdávky veřejné nejsou, aby nešly opsat a abychom nezveřejňovali nezkontrolovanou práci.

- Příkaz u dobrovolníka nejdřív spustí stejné kontroly, jaké poběží u nás, takže většinu chyb chytí sám.
- Výsledek zašifruje naším veřejným klíčem a pošle do zvláštního repa pro příjem. Přečíst ho umíme jen my. Na serveru nepřibude žádná veřejná služba a doklad o odevzdání dává GitHub.
- Soukromý klíč zapíše Pavel do `~/n8n/secrets/`. Agent ho nikdy nevidí a do kontejneru nikdy nejde.

### 6.5 Kontroly u nás

Zpracování příjmu poběží jako flow v lokálním n8n na MacBooku (třeba `Pravo.Prijem`), protože tam je ClaudePool. Na server jde až přijatý výsledek, stejnou cestou jako dnes (`server/nasad.sh --jen-kod`).

Lean od cizího člověka při buildu spouští kód (makra, taktiky). Proto:

1. statický filtr odmítne zakázané konstrukce (`#eval`, `run_cmd`, vlastní makra, IO),
2. `lake build` a audit axiomů poběží v kontejneru v OrbStacku bez sítě, bez roota, s odevzdávkou jen pro čtení a s limitem paměti. Po běhu se OrbStack vypne,
3. nic z odevzdávky se nespouští mimo kontejner, ostatní kroky ji jen čtou jako data.

| Kontrola | Jak | Dá se podvrhnout? |
|---|---|---|
| vstup je skutečný zákon | hash textu proti e-Sbírce | ne |
| Lean je platný | `lake build`, `#jen_standardni_axiomy`, žádné `sorry` | ne |
| nic nevynechal | každé ustanovení z osnovy e-Sbírky má `ustanoveni..` | ne |
| obarvení sedí | přepočítáme ho z jeho FlowBizSpec | ne |
| převod je věrný | porovnání s partnerem a náhodný kontrolní vzorek z našeho ClaudePoolu | jen s rizikem, že ho chytí |
| nálezy nejsou nafouknuté | kontrola druhým modelem jako dnes (`kontrola.json`) | ne, zamítnuté se počítají proti němu |
| nic nezamlčel | partner v překryvu a pasti | jen s rizikem, že ho chytí |

### 6.6 Porovnání výsledků

Dva poctivé běhy nenapíšou stejný text, proto se porovnávají fakta u každého ustanovení:

| Fakt | Shoda |
|---|---|
| pokrytí | obě odevzdávky ustanovení obsahují |
| lhůty | stejné číslo a jednotka |
| aktéři | stejná množina |
| modalita a větvení | stejný počet a druh `IF`, `FAIL`, `WAIT` |
| atomy ze slovníku | překryv nad prahem |

Práh se nehádá. Správní řád převedeme sami dvakrát nezávisle a změříme, jak se liší dva poctivé běhy. Tím se zároveň ukáže, která fakta přirozeně kolísají.

- **Shoda:** ustanovení je přijaté.
- **Neshoda:** udělá ho třetí člověk nebo náš ClaudePool a rozhodne většina.
- **Ani pak shoda:** jde na ruční revizi. Taková ustanovení bývají v zákoně skutečně nejasná, takže jsou rovnou kandidáti na nález typu lemplovina.
- **Nálezy se sčítají.** Nález, který našel jen jeden ze dvou, jde do kontroly druhým modelem. U toho, kdo ho přehlédl, se to započítá jako signál odbyté práce.

### 6.7 Když někdo něco zkazí

- **Do `main` nic nejde samo.** Ustanovení se přijme, jen když projde kontrolami a shodnou se na něm dva nezávislí lidé. Jeden člověk zkazí nanejvýš svoji odevzdávku.
- **Původ u každého faktu.** U přijatého ustanovení se zapíše, kdo ho dělal, z jakého commitu nástrojů a s jakým deklarovaným modelem. Když se o někom později ukáže, že podváděl, vrátí se do fronty všechno, na čem měl hlas.
- **Pasti.** Část úkolů jsou kusy, které už máme převedené a zkontrolované, a vypadají jako běžná práce. Měří přímo kvalitu konkrétního člověka.
- **Skóre důvěry** je u každého účtu neveřejné. Tvoří ho shoda s partnery, výsledky v pastech a ve vzorku a podíl potvrzených i přehlédnutých nálezů. Nový dobrovolník má kontrolní vzorek 100 %, spolehlivý postupně 20 % až 5 %. Pod prahem jde účet do zkušební doby se 100% vzorkem a třetím hlasem, a když se nezlepší, zablokuje se. Poctivá chyba a podvod mají stejné zacházení a nikoho veřejně neoznačujeme.
- **Dva účty jednoho člověka.** Proti tomu působí losování partnerů, stáří účtu a hlídání podezřelé shody. Dva poctiví lidé nenapíšou totožný text, takže shoda i ve formulacích znamená opsání nebo tentýž člověk.
- **Změna slovníku** nikoho nezatíží. Obarvení se přepočítá samo, jen u nové osy vzniknou malé úkoly na doplnění tagů.

## 7. Repa

Veřejnost řeší zavedený vzor. Veřejné repo pod `personix-org` vznikne bez historie a soukromé jádro zůstane zvlášť. Pavel 16. 12. souhlasil se zveřejněním. Repo pro příjem obsahuje jen šifrované odevzdávky.

## 8. Pořadí práce po schválení

1. Slovník: první návrh os a atomů na Správním řádu a 151/2025 Sb., k tomu doplňkový průchod s tagy nad jejich FlowBizSpec.
2. Deterministický výpočet obarvení a index atomů s testy.
3. Druhý nezávislý převod Správního řádu kvůli prahu shody a měření na vzorku přes celý rozsah.
4. Úprava převodu, aby tagy ze slovníku psal rovnou.
5. Kontroly odevzdávky jako jeden příkaz, stejný u dobrovolníka i u nás, a kontejner pro build.
6. Veřejné repo, generátor úkolů, GitHub Actions pro přidělování, šifrování a příjem.
7. Pilot s pár dobrovolníky na 100% vzorku.

## Otevřené otázky

- Zdroj rozsudků Nejvyššího a Nejvyššího správního soudu a jejich otevřená data.
- Jestli klíčenka (`security`) jde číst z procesu na pozadí bez dialogu, jako alternativa k `~/n8n/secrets/`.
- Konkrétní prahy skóre důvěry a podíl pastí.
- Do znalostní báze chybí pravidlo pro spouštění cizího kódu (sandbox, síť, kde běží) a přehled, kde držíme tajemství.
