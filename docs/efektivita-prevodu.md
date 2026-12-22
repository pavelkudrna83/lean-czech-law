---
created: 2026-12-21
status: ceka-na-pokus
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
