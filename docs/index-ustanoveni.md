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

**Záchranná síť.** Co převod vynechá, v obarvení chybí. Proto vedle indexu atomů poběží lokální vícejazyčný embeddingový model nad původním textem (bez API, na GPU herního PC, viz „Záchranná síť v praxi“ níže). Doplní kandidáty, kteří nesdílí atomy, ale znějí podobně. Zavede se, až měření ukáže, že bez něj index propouští.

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

## Stav k 16. 12. 2026

Rozjeté jsou kroky 1 a 2 z pořadí práce.

- **Slovník** `formalizace/slovnik.json` má čtyři osy (kdo, ukon, predmet, modalita). První ruční návrh vznikl ze Správního řádu a 151/2025 Sb. Po prvním obarvení přibyly atomy, které model navrhl aspoň třikrát (lhůta, zapsat do spisu, sepsat protokol, smlouva a další). Otisk je teď `3f01bea97ed0`.
- **Obarvení** `pravo.cs -- obarvi <složka>` posílá kusy FlowBizSpec přes ClaudePool. Model smí jen přidat značky `ukon..`, `predmet..`, `modalita..` a `kdo..`. Kontrola `JenPridaneZnacky` odmítne každou jinou změnu textu. Výstup je ve `formalizace/obarveni/<složka>/` a původní kusy zůstávají beze změny. Atomy, které slovník nezná, se zapisují do `obarveni.json` jako návrhy na doplnění slovníku.
- **Index** `pravo.cs -- index [známé dvojice.tsv]` počítá po hloubkách slovníku dvojice ve skupinách, po sítu a záchyt známých dvojic a zapisuje `formalizace/obarveni/index.json`.
- **První měření** (Správní řád a 151/2025 Sb., 61 kusů, 1 734 situací, 262 paragrafů). Všech dvojic situací je zhruba 1,5 milionu. Na hloubce 2 jich po sítu zbývá 3 103, z toho 173 napříč předpisy, tedy 12 na paragraf. To je pod N·log N. Kandidáti napříč předpisy jsou zatím hlavně „žadatel smí podat žádost“ proti „nesmí“, tedy situace bez podmínky. Přesnost doladí až druhá fáze.
- **Známé dvojice** `formalizace/obarveni/zname-odkazy.tsv` jsou odkazy mezi paragrafy předpisů vzorku z e-Sbírky. Jsou jen čtyři a všechny vedou do 359/2025 Sb. nebo 175/2025 Sb., takže záchyt se dá měřit až po jejich převodu. Silnější sada vznikne z potvrzených nálezů napříč zákony.
- **Převod** `server/formalizace.sh` nově bere první předpis s `formalizovat: true` bez `formalizace_do`, takže fronta v `predpisy.json` jde postupně. Po kontrole nálezů každý nový předpis rovnou obarví a přepočítá index. Test je `tests/test-formalizace-vyber.sh`.
- **Text dokumentů bez paragrafů.** `pravo.cs -- text` bere u dokumentu, jehož norma nemá paragrafy ani články, články z přílohy (smlouva vyhlášená sdělením, Listina). Nález dostane kotvy podle částí a bodů (`cast_7-bod_3`) a text před nimi je `uvod`.

### Vzorek napříč vrstvami

| Vrstva | Dokument | Stav |
|---|---|---|
| Ústavní pořádek ČR | Listina 2/1993 Sb., 44 článků | ve frontě |
| Ostatní mezinárodní smlouvy | 10/2023 Sb. m. s., smlouva s Mongolskem o sociálním zabezpečení, 30 článků | ve frontě |
| Zákony | 500/2004 Sb., 151/2025 Sb., 175/2025 Sb. | dva převedené a obarvené, třetí ve frontě |
| Nařízení vlády | 53/2023 Sb. o včelařství | ve frontě |
| Vyhlášky | 359/2025 Sb., 520/2005 Sb. (náklady řízení podle § 79 správního řádu), 189/2013 Sb. (kácení dřevin) | ve frontě |
| Nálezy Ústavního soudu | 14/2026 Sb. (Pl. ÚS 38/24) | ve frontě |
| NSS, Nejvyšší soud, ESLP, SDEU | | data nemáme, e-Sbírka je nenese |
| Nařízení a směrnice EU | | data z EUR-Lexu nemáme |
| Předpisy krajů a obcí | | v e-Sbírce nejsou |
| Technické normy | | ČSN jsou placené |

Dělení na kusy po článcích, částech a bodech je v `Formalizace.Kusy` a zadání pro model to u dokumentu bez paragrafů říká (u smlouvy práva a povinnosti stran, u rozhodnutí výrok a pravidlo, které soud dovodil).

### Zkouška delegování

- `pravo.cs -- ukol` zadá úkol s otiskem vstupu každého kusu a verzí slovníku. `kontrola-odevzdavky` je jeden příkaz, stejný u dobrovolníka i u nás (otisky, pokrytí paragrafů, popis, statický filtr Leanu). `porovnej-odevzdavky` porovná fakta dvou převodů po paragrafech.
- Převod umí místo ClaudePoolu volat Claude Code dobrovolníka (`PRAVO_LLM=claude`, `claude -p` bez nástrojů) a vzít jen vybrané kusy (`--kusy`).
- `server/dobrovolnik.sh` je práce dobrovolníka, `server/prijem.sh` příjem u nás s buildem v kontejneru bez sítě. Herní PC hraje dobrovolníka přes `server/dobrovolnik-pc.sh`, postup v `docs/herni-pc.md`.
- Na vlastním převodu ověřeno: poctivá odevzdávka projde, lež v Leanu, `sorry`, `#eval`, vynechaný paragraf, cizí klíč a podstrčený soubor neprojdou.
- Ostrý běh 16. 12. na herním PC: kusy 1 až 16 správního řádu ve čtyřech úkolech, tři souběžně. Všechny prošly příjmem
  (Lean v kontejneru, audit axiomů). Pokrytí sedí 93 z 94 paragrafů, lhůty 87 z 94. Jediný rozdíl v pokrytí (§ 93) je
  chyba srovnávače, oba převody ho mají jen jako komentář, jednou odsazený a jednou ne.
- **Aktéři nejsou srovnatelní** (16 z 94): převod pojmenovává aktéry volně (`spravni-organ` proti `urad`). Než se
  delegování pustí naostro, musí převod brát aktéry z osy `kdo` slovníku, jinak srovnání faktů nemá oporu.

### Záchranná síť v praxi

- `pravo.cs -- ustanoveni` vypíše všechny paragrafy a články platných zákonů, ústavních zákonů, nařízení vlády a vyhlášek
  bez čistých novel (16. 12. 2026: 75 676 z 3 056 předpisů). `embeduj` je převede na vektory přes Ollamu, `blizke` hrubou
  silou najde nejbližší paragrafy z jiných předpisů.
- `odkazy` vytáhne z e-Sbírky dvojice paragrafů různých předpisů spojené odkazem na konkrétní ustanovení (9 941). Na nich
  `zachyt` měří, kolik souvisejících dvojic model najde. `posud` dá vzorek nalezených dvojic naslepo posoudit Opusovi
  (stejná situace, jen formální podoba, nesouvisí).
- Embeddingy běží na GPU herního PC (Ollama ve WSL, `docs/herni-pc.md`).
- **Měření 16. 12., bge-m3:** 75 676 vektorů za 22 minut, 2,86 miliardy srovnání na CPU za 11 minut, 294 078 dvojic
  (pět nejbližších sousedů z jiného předpisu, podobnost aspoň 0,6). Záchyt dvojic spojených odkazem 32 % (náhoda by
  dala asi 0,01 %). Opus naslepo, 40 dvojic na pásmo:

  | Podobnost | Stejná situace | Jen formálně | Nesouvisí |
  |---|---|---|---|
  | 0,6–0,7 | 6 | 5 | 29 |
  | 0,7–0,8 | 13 | 6 | 21 |
  | 0,8–0,9 | 16 | 18 | 6 |
  | nad 0,9 | 17 | 23 | 0 |

  Užitečné pásmo začíná u 0,7. Nad 0,9 jsou hlavně sesterské předpisy se stejným textem a formální ustanovení.
  **qwen3-embedding:0.6b** (26 minut, 287 191 dvojic) vychází skoro stejně: záchyt 30,5 %, Opus po pásmech
  5/4/31, 14/5/21, 14/21/5 a 11/28/1 (situace / formálně / nesouvisí). Od podobnosti 0,7 mají modely společných jen
  93 041 dvojic z 218 125 (bge-m3) a 176 424 (qwen). Každý tedy najde jiné kandidáty a sjednocení obou je levnější
  cesta k vyššímu záchytu než větší model.
- **Sonnet je ve stejném formátu stabilní.** Dva nezávislé běhy na náhodném vzorku 20 kusů (seed 42, tři předpisy) se
  shodují v úkonu přesně v 93 % a na kořeni v 94 %, v předmětu 94 / 96 %, v aktérovi 95 / 98 %, v modalitě 97 %. Dřívější
  67 / 79 % v úkonu srovnávalo dva různé formáty výstupu, ne náhodnost modelu. Index na úrovni slovníku tedy obarvením
  Sonnetu ztrácí jen asi 6 % shod.
- **Lokální Gemma 4 12B na obarvení nestačí:** proti Sonnetu na stejných 21 kusech úkon 31 / 40 % (přesně / kořen),
  předmět 41 / 53 %, kdo 16 / 20 %, modalita 88 %. Modalitu zvládá, slovník úkonů a předmětů trefuje zhruba o polovinu
  hůř než Sonnet sám se sebou.
- **Na náhodném vzorku proti Sonnetu** (stejný formát, přesně / kořen): Haiku kdo 87 / 97 %, úkon 52 / 60 %, předmět
  63 / 74 %, modalita 91 %, vynechá asi 15 % řádků. Gemma 4 12B kdo 49 / 55 %, úkon 33 / 40 %, předmět 37 / 50 %, modalita
  83 %, vynechá asi 35 % řádků. Offline model se tedy na obarvení nevyplatí a Haiku jen na aktéry a modalitu. Úkony
  a předměty musí obarvit Sonnet. Řádkový formát obarvení (`OBARVENI_FORMAT=radky`, model vrací jen značky k číslům řádků)
  zůstává, Sonnetu prošel na 61 z 61 kusů bez chyby a text popisu změnit nemůže.

## Otevřené otázky

- Zdroj rozsudků Nejvyššího a Nejvyššího správního soudu a jejich otevřená data. e-Sbírka nese jen nálezy Ústavního soudu.
- Jestli klíčenka (`security`) jde číst z procesu na pozadí bez dialogu, jako alternativa k `~/n8n/secrets/`.
- Konkrétní prahy skóre důvěry a podíl pastí.
- Do znalostní báze chybí pravidlo pro spouštění cizího kódu (sandbox, síť, kde běží) a přehled, kde držíme tajemství.
