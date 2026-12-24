---
created: 2026-12-21
status: zmereno-ceka-na-rozhodnuti
tags: [pravo-lean, formalizace, claudepool, limit]
obdobi_mereni: 2026-12-18 az 2026-12-20
zdroj: server ~/claudepool/data/claude-cost.jsonl, ~/.claude-pool/claude-pool2026*.log, přepisy sezení ~/.claude/projects/-Users-server-claudepool-workspace
---

# Efektivita převodu: kde se bere limit a co ušetří

Převod brzdí jen limit předplatného. Měřil jsem posledních sedm dní na serveru: 434 kusů převodu (13 předpisů),
135 dávek kontroly. Ceny jsou v dolarech podle ceníku API a slouží jako měřítko podílu na limitu.

## Co jsem změřil

- **Skutečná spotřeba je 351 $, ne 408 $.** Log nákladů zapisuje u každého kola průběžný součet celého sezení. Součet
  řádků proto druhé pokusy počítá dvakrát. Kontrola nálezů stojí 17 $, tedy 5 %.
- **Model si při převodu sám staví a zkouší Lean.** Worker ClaudePoolu běží jako plný Claude Code s nástroji
  (`--permission-mode auto`). U 415 ze 434 kusů model sám spouštěl příkazy: 1 175 spuštění Lean, 1 103 výpisů souborů.
  Prostředí si pokaždé znovu skládá v `/tmp` z kalendáře a vzorů ze zadání. Jeden kus má mediánem 8 volání API
  místo jednoho a kontext roste z 31 tisíc na 54 tisíc tokenů.
- **Rozpad ceny kusu:** výstup modelu 58 %, zápis do cache 27 %, čtení z cache 15 %. Z výstupu je asi 4 tisíce tokenů
  Lean, který model napíše do souboru a pak ještě jednou do odpovědi. Zhruba polovina výstupu je skryté přemýšlení
  (odhad z poměru viditelných znaků a tokenů, 48 až 65 %).
- **Opakované pokusy po bráně dělají jen 6 %.** Druhé kolo potřebovalo 64 kusů ze 434, třetí ani jeden.
- **Do každého převodu se míchá cizí zadání.** Pracovní složka ClaudePoolu má `CLAUDE.md` pro popisování rodinných
  fotek (10 kB, asi 3 tisíce tokenů). Claude Code ho načte do každého volání. Stojí to asi 3 % a navíc model dostává
  pokyn „vrať jen pole JSON“, který si odporuje s naším zadáním.
- **Na serveru běží starší zadání.** Kód z worktree má navíc oddíl o výjimkách a delší vzory. Po nasazení bude kus
  dražší. Kolik, ukáže první týden.

## Velikost kusu nešetří

Malé kusy vypadají draze (1,03 $ na tisíc znaků proti 0,18 $ u kusů nad 4 000 znaků). Velké kusy ale stejně řídnou:
model napíše zhruba stejně pravidel a scénářů, ať dostane text jakkoli dlouhý.

| Velikost kusu (znaky) | Kusů | Pravidel na 1 000 znaků | Nálezů na 1 000 znaků | Cena za pravidlo |
|---|---|---|---|---|
| do 1 000 | 105 | 6,5 | 2,1 | 0,11 $ |
| 1 000 až 2 100 | 164 | 4,5 | 1,6 | 0,11 $ |
| 2 100 až 4 000 | 86 | 3,3 | 1,1 | 0,11 $ |
| nad 4 000 | 79 | 1,9 | 0,6 | 0,09 $ |

Větší kus by tedy ušetřil jen tím, že převede méně. Současný strop 2 000 znaků nechávám.

## Páky

| Páka | Změřená úspora | Dopad na kvalitu | Co to stojí |
|---|---|---|---|
| 1. Worker bez nástrojů (jedno volání na kus, kontrolu dělá jen naše brána) | 35 až 40 % na pravidlo (krátká sezení se 4 a méně voláními proti delším, při stejné velikosti kusu) | **Riziko.** Krátká sezení mají o 15 až 25 % méně pravidel a nálezů na znak. Nevím, jestli kvůli nástrojům, nebo protože šlo o snazší text. Rozhodne pokus | nový parametr v ClaudePoolu (`--tools ""`), malá změna v `Llm.cs` |
| 2. Čistá pracovní složka místo složky s fotkovým `CLAUDE.md` | asi 3 % | lepší, zmizí protichůdný pokyn | jen `cwd` v dotazu, ClaudePool to už umí |
| 3. Méně přemýšlení (nižší effort) | strop asi 30 % (přemýšlení je zhruba polovina výstupu) | neznámý, rozhodne pokus | parametr v ClaudePoolu |
| 4. Sonnet na kus, opus až když Sonnet neprojde bránou | token Sonnetu je o 40 % levnější, celkem odhadem 25 až 35 % | neznámý, rozhodne pokus | proměnná `FORMALIZACE_MODEL` už je, eskalace je pár řádků |
| 5. Stálé části zadání napřed (cache) | asi 3 % dnes, asi 5 % po páce 1 | žádný, obsah zadání stejný | přeskládat `Prompt` |
| 6. Celé chybové hlášky z `lake build` (dnes jen řádky se slovem error) | strop 6 %, reálně 2 až 3 % | žádný | pár řádků v `Brana` |
| 7. Větší kusy | žádná, viz tabulka výše | horší, méně pravidel a nálezů | zamítnuto |
| 8. Předzpracování programem (lhůty, odkazy, definice) a vzory z hotových předpisů | neměřeno, malý potenciál, Lean musí model napsat stejně | | odloženo |

Páky 2, 5 a 6 jsou bez rizika a dají dohromady asi 8 až 10 %. Velké úspory jsou v pákách 1, 3 a 4 a ty se bez pokusu
pouštět nesmí.

## Co to udělá s odhadem

Limit je jediné hrdlo, takže tempo roste převráceně k ceně kusu.

| Varianta | Cena kusu | Tempo | Zbylé zákony |
|---|---|---|---|
| dnes | 100 % | asi 19 předpisů týdně | asi 1,5 roku |
| páky 2, 5, 6 | asi 91 % | asi 21 týdně | asi 16 měsíců |
| a páka 1, pokud projde kvalitou | asi 55 % | asi 34 týdně | asi 10 měsíců |
| a páky 3 a 4, pokud projdou | asi 30 až 40 % | 48 až 63 týdně | 5 až 7 měsíců |

Spodní řádky platí, jen když pokus potvrdí kvalitu.

## Pokus na kvalitu (po 24. 12. 19:00)

Týdenní okno je teď na 81 %, takže s modelem nic nezkouším. Po obnovení:

- **Referenční kusy** (náhodně se seedem 42, tři předpisy po třech velikostech): 435-2004 kusy 22ab, 17ab, 10,
  250-2016 kusy 02bb, 08ab, 10bb, 155-1995 kusy 13ab, 05ab, 12aaa. Dohromady asi 9 $ jedna varianta, tedy asi 2,5 %
  týdenního okna.
- Každá varianta převede stejné kusy do vlastní složky přes `formalizuj --kusy`. Porovnání proti dnešnímu převodu:
  `porovnej-odevzdavky` (pokrytí, lhůty, větvení IF, FAIL, WAIT) a počty pravidel, scénářů a nálezů, které potvrdí
  kontrola.
- **Práh:** dva poctivé běhy se 16. 12. shodly v pokrytí v 93 ze 94 paragrafů a v lhůtách v 87 z 94. Varianta musí
  být v tomto šumu a nesmí mít méně potvrzených nálezů. Jinak neprojde.
- Pořadí: nejdřív páka 1 (sama), pak k ní 3, nakonec 4. Každou měřím zvlášť, aby bylo vidět, co co dělá.
- Páky 2, 5 a 6 čekají, až pokus doběhne (rozhodnutí 21. 12.).

### Připraveno 21. 12. (necommitnuto, nenasazeno)

- **ClaudePool** (`Assistant/ClaudePool`): dotaz `/query` přijímá `noTools: true`. Worker pak běží s `--tools ""`
  a `--strict-mcp-config`. Živý worker s jiným nastavením se vymění. Testy `RegistryNoToolsTests`
  a `ClaudeWorkerArgumentsTests`.
- **pravo-lean** (`src/Llm.cs`): `PRAVO_BEZ_NASTROJU=1` pošle `noTools`, `PRAVO_CWD` pošle pracovní složku workeru.
  Bez proměnných je dotaz stejný jako dřív.
- Pokus s pákou 1: `PRAVO_BEZ_NASTROJU=1 PRAVO_CWD=<prázdná složka> formalizuj <text.tsv> <kopie složky> --kusy …`
  Prázdná složka zajistí, že se nenačte fotkové `CLAUDE.md`. Na serveru musí běžet nový ClaudePool.
- Testy ClaudePoolu volejte s `--filter "Category!=RealClaude"`. Bez filtru dva testy volají skutečného Clauda
  a berou z limitu.

## Co potřebuju od Pavla

1. Souhlas s nasazením nového ClaudePoolu na server (restart poolu, běžící převody se po něm samy navážou).
2. Souhlas s pokusem po 24. 12. 19:00 v rozsahu asi 10 % týdenního okna.

## Srovnání Sonnetu a Opusu (páka 4, změřeno 23. 12. 2026)

18 kusů z devíti zákonů (424 až 5 340 znaků, náhodně se seedem 42), stejné zadání i brána jako v ostrém provozu. Každý
kus má tři převody: ostrý Opus, nový Opus a Sonnet. Druhý Opus ukazuje, nakolik se liší dva běhy téhož modelu.

| | Opus ostrý | Opus podruhé | Sonnet |
|---|---|---|---|
| Prošlo bránou napoprvé | 16 z 18 | 16 z 18 | 11 z 18 |
| Prošlo celkem | 18 | 18 | 18 |
| Kol celkem | 20 | 20 | 26 |
| Pravidel na kus / na 1 000 znaků | 7,6 / 3,6 | 7,9 / 3,7 | 7,0 / 3,3 |
| Scénářů celkem | 173 | 183 | 150 |
| Nálezů na kus / na 1 000 znaků | 1,7 / 0,80 | 1,8 / 0,83 | 1,9 / 0,88 |
| Nálezů potvrzených slepým posudkem | 29 z 31 | 29 z 32 | 29 z 34 |
| Nálezů shodných s ostrým Opusem | | 22 z 32 | 15 z 34 |
| Vážné věcné chyby | 3 | 2 | 4 |
| Drobné věcné chyby | 6 | 9 | 22 |
| Cena na kus | 0,80 $ | 0,69 $ | 0,31 $ |

- **Cena:** Sonnet je o 55 % levnější než Opus ze stejného dne a o 61 % levnější než ostrý převod. Dolary jsou měřítko,
  skutečný podíl na limitu předplatného u jednotlivých modelů log neukazuje.
- **Brána rozdíl v kvalitě nevidí.** Sonnetu pustila všech 18 kusů, i ty s chybami. „Opus, když neprojde“ by se tu
  nespustil ani jednou, takže by to v praxi znamenalo převod jen Sonnetem.
- **Vážné chyby Sonnetu** (ověřené proti textu): 359/1999 § 49 odst. 5 bez slova „pravomocně“, 455/1991 § 46 odst. 1
  písm. b) vždy chce doklad zástupce, 592/1992 § 21b má v popisu 31 dnů místo 25. dne měsíce a 15 dnů místo 15 pracovních.
  Často je Lean správně a chyba je jen v popisu, takže si obě části odporují.
- **Opus si při převodu čte zdrojáky brány** (`Vyjimky.cs`, `Flowbiz.cs`), v pokusu u 8 z 18 kusů, Sonnet ani jednou.
  Hotové řešení stejného kusu nečetl nikdo.
- **Omezení:** 18 kusů je málo na rozdíl ve vážných chybách (4 proti 2 a 3). Posudek psal naslepo Opus, který může
  mít blíž k vlastnímu stylu. Rozdíl v drobných chybách je ale příliš velký na náhodu.
- Posudky byly opravdu slepé: soudce nástroje sice měl (nový ClaudePool s `noTools` na serveru ještě není), ale v žádném
  z 18 posudků je nepoužil.
- Pokus stál asi 25 $ (převody 17,9, kontrola nálezů 2,9, posudky 4,5). Data jsou na serveru v `~/pravo-lean/pokus-modely`.

**Závěr:** „Sonnet nejdřív, Opus když neprojde bránou“ nezavádět. Lepší je varianta s revizí, změřená níže.

## Sonnet převádí, Opus kontroluje (změřeno 23. 12. 2026)

Stejných 18 kusů. Sonnet převede kus až po přijetí bránou, Opus ho jednou přečte proti zákonu a vrátí výtky, Sonnet je
opraví a výsledek jde znovu branou. Slepý posudek pak porovnal tři verze každého kusu.

| | Opus sám | Sonnet před revizí | Sonnet po revizi |
|---|---|---|---|
| Vážné věcné chyby | 5 | 13 | 0 |
| Drobné věcné chyby | 13 | 17 | 9 |
| Podstatné věci, které chybí | 1 | 6 | 2 |
| Kusů bez jediné chyby | 7 | 4 | 11 |
| Nálezů, které obstály | 30 z 32 | 36 z 41 | 36 z 41 |
| Cena na kus | 0,69 $ | | 0,51 $ |

- **Cena:** 0,39 $ Sonnet s opravami (17 kusů, u jednoho záznam chybí) a 0,12 $ kontrola Opusem. To je o 26 % méně než Opus
  ze stejného dne (0,69 $) a o 36 % méně než ostrý převod (0,80 $).
- **Revize:** výtky dostalo 11 kusů z 18, celkem 29 výtek. Všechny opravené kusy prošly bránou hned napoprvé. Nálezy zůstaly.
- **Ověřeno proti textu:** 359/1999 § 49 odst. 5 má „pravomocně“ v Lean i v popisu, 592/1992 § 21b má 25. den měsíce
  a 15 pracovních dnů.
- **Omezení:** reviduje i soudí Opus, takže co přehlédne jednou, může přehlédnout i podruhé. „0 vážných“ proto neznamená
  bez chyb. Soudce kolísá: u stejných převodů Opusu našel poprvé 2 vážné chyby, podruhé 5. Část rozdílu proti samotnému
  Opusu dělá revize jako taková, Opus s revizí se neměřil a stál by asi 0,80 $.
- **Opakované kusy:** 150/2002 kus 07a (souběh tří převodů nad jedním souborem průběhu) a 120/2001 kus 08aab (ztráta
  kontextu, viz níže) napoprvé selhaly kvůli pokusu a běžely znovu.
- Pokus stál asi 13,50 $, z toho posudky 4,40 $.

**Doporučení:** zavést. Vychází levněji a podle posudku přesněji než Opus sám.

### Ztráta kontextu při čekání na kvótu

ClaudePool zavírá sezení, které je pár minut bez práce (v logu 6 minut). Když kus čeká na brzdu mezi pokusy, další dotaz
dostane nové sezení, které nezná zadání ani svůj převod. V ostrém provozu se to stalo u 9 kusů. Všechny jsou nakonec přijaté,
většinou proto, že si model zadání dohledal nástroji ve starých záznamech, 372/2011 kus 06a až při opakování. S `noTools` by to nešlo vůbec.
Oprava: po čekání poslat celé zadání, poslední převod a výtky znovu (`src/Rozhovor.cs`).

### Ověření hotového kódu na skutečných kusech (23. 12. 2026 v noci)

Pět kusů mimo ostrou složku, na serveru: 589/1992 02a, 372/2011 06a, 592/1992 10a, 359/1999 11a a 150/2002 07a.

- **Přijato je všech pět.** Revize měla výtky u tří (1, 4 a 4) a opravy prošly bránou napoprvé. Porovnané se zákonem sedí:
  „pravomocně“, měsíční lhůta, dvacátý pátý den měsíce a 15 pracovních dnů.
- **Zaniklé sezení:** u 359/1999 bylo sezení po prvním převodu zavřeno. Pokyn šel znovu s celým zadáním a oprava prošla.
- **Přednost vývoje:** obyčejný převod spuštěný vedle vývojové úlohy čekal a rozjel se dvě sekundy po jejím konci.
- **Souběh nad `pravo-live.json`:** 372/2011 napoprvé spadl, protože dva převody zapisovaly živý stav přes stejný dočasný
  soubor (`Live.Zapis`). V ostrém logu je stejná chyba dvakrát. Opravené to není.
