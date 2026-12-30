---
title: Denní běh kontroly na serveru mac-mini
created: 2026-12-13
status: draft
tags: [pravo-lean, server, n8n]
---

# Denní běh kontroly na serveru

Kontrola běží každý den na serveru mac-mini. Laptop hlásí iMessagem jen změny a selhání, protože server zprávy posílat neumí.

## Jak to jde za sebou

1. **Serverové n8n**, flow `Pravo.DenniKontrola` ([n8n/Pravo.DenniKontrola.json](../n8n/Pravo.DenniKontrola.json)), každý den v 7.30 spustí `sudo -u server -H /Users/server/pravo-lean/kod/server/denne.sh`. Dumpy e-Sbírky vycházejí kolem šesté ráno.
2. **[server/denne.sh](../server/denne.sh)**
   - stáhne dumpy 001, 003, 004, 006 a 008 a `tisky.zip`, jen když jsou novější než místní kopie,
   - spustí testy, kontrolu výchozího a rozšířeného vzorku, přenesení ručního ověření, krok Sněmovna, přehled a souhrn,
   - porovná nálezy s posledním úspěšným během (`pravo.cs -- rozdil`),
   - zapíše `stav.json` a řádek do `udalosti.jsonl`.
3. **Doklady a rozbor.** Denní běh po kroku Sněmovna spustí `doklady` (zrušovací ustanovení, nástupci, přechodná ustanovení, texty tisků a období bez řešení, texty tisků se ukládají do `data/psp/texty/`) a přenese rozbor z `rucni/rozbor.json`, který nahrává laptop.
4. **Laptopové n8n**, flow `Pravo.Rozbor` ([n8n/Pravo.Rozbor.json](../n8n/Pravo.Rozbor.json)), každou hodinu ve 40. minutě spustí [server/rozbor.sh](../server/rozbor.sh). Když hlídač stáhl nové výstupy, pošle nové a změněné nálezy přes ClaudePool, přegeneruje přehled a souhrn ve `vystup-server/` a cache nahraje na server. Selhání hlásí iMessagem nejvýš jednou za den, log je v `~/Library/Logs/pravo-lean-rozbor.log`.
5. **Laptopové n8n**, flow `Pravo.Hlidac` ([n8n/Pravo.Hlidac.json](../n8n/Pravo.Hlidac.json)), se každou hodinu zeptá [server/hlidac.sh](../server/hlidac.sh). Ten přečte stav přes SSH, stáhne poslední výstupy do `vystup-server/` a rozhodne, jestli poslat iMessage.

## Kdy přijde zpráva

| Situace | Zpráva |
|---|---|
| Přibyly nebo zmizely nálezy | jednou za běh, počty a až tři ukázky |
| První běh na serveru | jednou |
| Běh selhal | jednou za běh, krok a poslední řádky chyby |
| Poslední úspěch je starší než 26 hodin | jednou za den |
| Server je nedostupný | nic, to hlídá `TrayApp.ServerReachability` |

Zpráva odchází, až když se laptop probudí. Klíč odeslané zprávy si hlídač pamatuje v `~/.local/state/pravo-lean/hlidac.json`, a to až po úspěšném odeslání.

## Nález v čase

Čísla nálezů (`N0001`) se mezi běhy mění. Rozdíl proto pozná nález podle klíče:

- kategorie, předpis a ustanovení zdroje, předpis a ustanovení cíle a citace v textu,
- u textových nálezů a u nálezů v přílohách (zdroj bez kotvy) navíc úryvek textu.

## Denní dávky pro stránku změn

Před sestavením souhrnu příkaz `citace` bez jazykového modelu ověří každý nález: odkaz vede do dnes účinného znění, ustanovení v něm je a citovaný text v něm doslova stojí ([src/Citat.cs](../src/Citat.cs)). Co nesedí, zapíše do `citace_chyby` a souhrn to na web nepustí ani nezapočítá. Krok je povinný, při selhání zůstanou na webu včerejší data. Správnost výkladu nehodnotí. Převody do logiky musí navíc vzniknout z dnes účinného znění ([src/DnesniZneni.cs](../src/DnesniZneni.cs), příkaz `platnost`), jinak na web nejdou. Od 30. 12. 2026 jsou stažené všechny (`PRAVO_FORMALIZACE` v `server/denne.sh`).

Po rozdílu vzorku `vystup-vse` (ten jde na web) složí příkaz `davky` dávku dne do `davky.json` v adresáři úlohy. Dávka nese počet nových a zmizelých nálezů, počet předpisů převedených ten den do logiky (podle `formalizace_do` v `formalizace/predpisy.json`, proto se převod doplní i zpětně) a krátký popis. Den beze změny se nezapíše, druhý běh téhož dne dávku přepíše. Generátor souhrnu je předá webu v `pravo-souhrn.json` (proměnná `PRAVO_DAVKY`) a stránka změn je zařadí mezi ruční položky, za den jedna položka. Krok je nepovinný, jeho selhání běh nezastaví.

## Na serveru

| Cesta | Co tam je |
|---|---|
| `/Users/server/pravo-lean/kod/` | kopie repa, nahrává ji `server/nasad.sh` |
| `/Users/server/pravo-lean/data/` | dumpy a `psp/tisky/` |
| `/Users/server/pravo-lean/rucni/` | `overeni.json` a `nalezy-beh4.json` pro přenesení ručního ověření |
| `/Users/server/pravo-lean/behy/<datum>/` | výstupy úspěšných běhů za posledních 14 dní |
| `/Users/server/pravo-lean/posledni` | odkaz na poslední úspěšný běh |
| `/Users/server/pravo-lean/stav.json` | health check, čte ho hlídač |
| `/Users/server/pravo-lean/udalosti.jsonl` | jeden řádek za běh |
| `~/Library/Logs/pravo-lean.log` | log, drží posledních 20 000 řádků |

Běh píše nejdřív do `behy/.rozpracovany` a do `behy/<datum>` ho přesune až po úspěchu. Selhání tak nepoškodí výsledek, se kterým se příště porovnává. Zámek `.zamek` brání dvěma souběžným během.

Krok `zakony` sestaví `vystup-vse/zakony.json`: platné zákony bez novel s oblastmi práva podle věcného rejstříku e-Sbírky (soubory `030CzechVOCKoncept`, `032CzechVOCTermin` a `034CzechVOCVazbaHierarchie`). Oblast je kořen rejstříku, podoblast jeho první úroveň. Souhrn pro web k zákonům doplní počet zveřejněných nálezů a živá stránka `/failing-state/law/live` z nich staví seznam s filtrem.

Krok `velikosti` doplní ke každému zákonu počet ustanovení a znaků účinného znění (soubory `001`, `003` a `004`). Znaky se počítají stejně jako v `text.tsv` formalizace. Živá stránka z nich a ze změřeného tempa převodu (`mereni` předpisu v `pravo-live.json` z `formalizace_od` a `formalizace_do` v `formalizace/predpisy.json`, zapisuje je `formalizuj` a `zverejni`) odhaduje, kolik strojového času zbývá. Zákon bez zjištěné velikosti se počítá průměrem.

## Výsledky v repu

Po předání webu se `nalezy.json`, `pravo-souhrn.json` a `rozdil.json` z běhu nad všemi předpisy uloží do větve `vysledky` veřejného repa. Klon leží v `/Users/server/pravo-lean/vysledky-git` mimo kód, commit vznikne jen při změně, autor je „pravo-lean bot“ a push jde bez `--force`. Selhání běh neshodí, jen se zapíše do logu. Do větve `vysledky` se z laptopu nepushuje.

Krok potřebuje deploy klíč s právem zápisu jen pro tohle repo v `~server/.ssh/pravo_vysledky` (proměnná `VYSLEDKY_KLIC`). Dokud chybí, krok se přeskočí. Čísla nálezů jsou otisk obsahu nálezu (`N` a osm šestnáctkových číslic), takže v historii zůstává stejné číslo, dokud chyba trvá.

Důkazy v Lean 4 se ověřují v kroku `lean-overeni` přes `~server/.elan/bin/lake`. Elan a toolchain podle `lean/lean-toolchain` instaluje `nasad.sh`, denní běh na síti nezávisí.

## .NET

Na serveru se používá jen `/Users/server/dotnet11`. Skripty cílí na `net10.0` s `RollForward=Major`, takže na laptopu běží s .NET 10 a na serveru s runtime 11.

`denne.sh` nastavuje `NUGET_SCRATCH=$HOME/.nuget/scratch`. Když na serveru jednou spustí `dotnet` root (15. 12. 2026
večer), založí `/tmp/NuGetScratch` patřící rootovi a uživatel `server` pak ve sdílené složce nezíská zámek. Běh
16. 12. ráno kvůli tomu spadl v kroku testy.

## Nasazení

```bash
server/nasad.sh --spustit
```

Zkopíruje kód a ruční ověření, ověří runtime .NET 11, nástroje a volné místo, spustí testy, nasadí oba flowy a pustí jeden běh. Po úpravě pravidel stačí `server/nasad.sh --jen-kod`. Pracovní složku a flowy serverové formalizace nasadí `server/nasad.sh --formalizace`.

## Testy

```bash
dotnet run src/pravo.cs -- test
```

```bash
tests/test-hlidac.sh && tests/test-formalizace-hlidac.sh && tests/test-formalizace-server.sh && tests/test-lake-kontejner.sh && tests/test-live.sh
```

Celý běh se dá vyzkoušet i na laptopu, s adresářem úlohy v dočasné složce:

```bash
ULOHA=/tmp/pravo-uloha DOTNET=~/.dotnet/dotnet LOG=/tmp/pravo-uloha/log server/denne.sh
```

V `kod/` musí ležet kopie repa a v `data/` dumpy (`BEZ_STAHOVANI=1` přeskočí stahování).

## Formalizace předpisů (server)

Formalizace přepisuje předpis po kusech do FlowBizSpec a Lean 4 a hledá sviňárny, lemploviny a netáhloviny.
Od 18. 12. 2026 běží na serveru mac-mini, aby nestála, když laptop spí. Jazykové modely volá přes serverový
ClaudePool, který jede na stejném účtu, takže limit je s laptopem společný.

- Pracovní složka je kopie repa v `/Users/server/pravo-lean/formalizace-prace`, oddělená od `kod/` denního běhu,
  protože nasazení kódu z laptopu `kod/` zrcadlí (převedené předpisy a jejich moduly jen doplňuje, nemaže je). Kopii z laptopu obnoví
  `server/nasad.sh --formalizace`. Novější soubor vyhrává a nic se nemaže. Kód a nové předpisy v `predpisy.json`
  tedy jdou z laptopu, přijaté kusy a `formalizace_do` vznikají na serveru.
- Serverové n8n flow `Pravo.FormalizaceServer` ([n8n/Pravo.FormalizaceServer.json](../n8n/Pravo.FormalizaceServer.json))
  každých deset minut spustí `server/formalizace-server.sh` přes `sudo -u server -H`. Ten nastaví prostředí serveru
  (.NET 11, cesty bez brew, `NUGET_SCRATCH`) a pro každý nedokončený předpis zavolá `server/formalizace.sh` (souběžně nejvýš `FORMALIZACE_SOUBEH`,
  výchozí 3). Ten převod předpisu rozjede na pozadí, když neběží a zbývají nepřijaté kusy. Počty čte z
  `formalizace/<předpis>/prubeh.json`, takže si souběžné převody nepřekážejí. Druhá větev flow každé dvě minuty zapíše živý stav do dat webu
  (`formalizace-server.sh live`, místní kopie místo SSH).
- Převádí Sonnet. Převod, který projde bránou, jednou přečte Opus proti zákonu a jeho výtky Sonnet opraví (`Preved`
  v `src/Formalizace.cs`). Bez vyjádření revize nebo s neopravenou výtkou se kus nepřijme a opakuje se jako každý jiný.
  Model převodu a výtky jsou u kusu v `kusy/kusNN.json` (`model`, `revize`).
- Modely se přepínají bez změny kódu souborem `/Users/server/pravo-lean/nastaveni.env`, který nasazení nepřepisuje.
  `FORMALIZACE_MODEL=opus` vrátí samotný Opus bez revize, `REVIZE_MODEL=0` revizi vypne. Platí pro předpisy spuštěné
  po změně, běžící doběhnou s původním nastavením. `PRAVO_KOSTRA=0` vypne větnou kostru ([kostra.md](kostra.md)). Kontrolu nálezů řídí `KONTROLA_MODEL` a `KONTROLA_MODEL_DRUHY`.
- ClaudePool zavře sezení, které je pět minut bez práce, tedy i při čekání na kvótu. `src/Rozhovor.cs` to pozná podle
  `GET /sessions` a id sezení v odpovědi a pokyn k opravě pak pošle znovu se zadáním a posledním převodem.
- Fronta se doplňuje sama. Když čeká méně předpisů, než kolik jich smí běžet, příkaz `fronta` (`src/Fronta.cs`) vezme
  další zákon podle `formalizace/fronta.json`, po vyčerpání pořadí zbylé platné zákony od nejkratšího ze `zakony.json`
  denního běhu, vytáhne jeho text a zapíše ho do `predpisy.json`. Zákony, které jen něco ruší nebo platily pro jeden rok,
  vynechává. Nepřijaté kusy se opakují po hodině, po pěti opakováních se předpis odloží (`odlozeno`), nahlásí a jeho
  místo dostane další zákon. Odložený předpis vrátí do fronty smazání pole `odlozeno` a stavu
  `~/.local/state/pravo-lean/formalizace-<předpis>.json`.
- Server nesmí stát, dokud fronta není prázdná. Ve frontě je vždy o jeden zákon víc, než kolik jich smí běžet, po
  dokončení se další spustí hned a předpis čekající na opakování místo nezabírá. Jediná záměrná pauza je brzda kvóty
  (`src/Brzda.cs`). Když tři hodiny nepřibude žádný kus a na kvótu se nečeká, přijde hlášení na telefon.
- Stav limitu Claude zná ClaudePool až z první odpovědi po svém startu (`GET /limits`, `hasData`). Když ho nezná, brzda pošle
  jeden malý dotaz na model haiku a nové kusy pustí, až limit zjistí. Do té doby zkouší dotaz každých pět minut a v průběhu je
  „čeká, ClaudePool nehlásí stav limitu Claude“. Na rozdíl od čekání na kvótu to po třech hodinách ohlásí hlídání stání.
- Vývojové úlohy mají přednost. Příkaz spuštěný na serveru s `PRAVO_PREDNOST=1` se přihlásí v
  `~/.local/state/pravo-lean/prednost/` a ostré převody před dalším dotazem počkají, dokud běží, nejdéle dvě hodiny
  (`Prednost` v `src/Brzda.cs`). Rozdělaný dotaz se dokončí. Kvóta je pro server i laptop společná, proto ostré
  převody končí na 80 % pětihodinového okna a vývojové úlohy se pouštějí s `BRZDA_DEN=0.90 BRZDA_NOC=0.90
  BRZDA_TYDEN=0.95`. Práh ostrých převodů jde změnit v `nastaveni.env` stejnými proměnnými.
- Výjimky hlídá program (`src/Vyjimky.cs`, podrobnosti v [metoda.md](metoda.md)). Hotové předpisy převedené dřív projde
  `formalizace-server.sh` jeden po druhém na pozadí režimem `formalizace.sh vyjimky`. Posoudí se jen potvrzené nálezy, které
  mají v okolí výjimku a nemají k ní vyjádření, a výsledek se předá dennímu běhu. Hotovo značí `vyjimky: 1` ve stavu předpisu
  `~/.local/state/pravo-lean/formalizace-<předpis>.json`, smazáním pole se kontrola zopakuje.
  Neposouzené nálezy se zkusí znovu za hodinu, po pátém pokusu se stav nastaví na `"odlozeno"`, přijde hlášení a na řadu jde
  další předpis. Už zveřejněný nález z webu nezmizí, dokud ho kontrola výslovně nezamítne.
- Kus se přijme, jen když projde branou (kontrola popisu proti textu zákona, build Leanu, zákaz `sorry` a axiomů).
  Lean od modelu se překládá v kontejneru OrbStacku bez sítě, bez roota, jen pro čtení a s omezenou pamětí
  (`server/lake-kontejner.sh` místo `lake`, image ze `server/kontejner/`, jeden kus asi deset sekund). Model se
  volá mimo kontejner, do kontejneru jde jen hotový soubor. OrbStack skript zapne, když neběží, a vypne ho, když
  je fronta hotová. Kus nad 2 000 znaků se ještě před dotazem rozpůlí na `NNa` a `NNb` (podle potřeby dál, třeba
  `NNab`), menší až na timeout ClaudePoolu. Jediný paragraf se nedělí. Kus přerušený restartem ClaudePoolu se po
  jeho naběhnutí pošle hned znovu a do počtu opakování se nepočítá.
- Po posledním kusu skript pustí `zverejni` (kontrola nálezů druhým modelem do `zverejnit.json`), přijaté kusy
  a moduly zkopíruje do `kod/` a předpis obarví. Denní běh pak nálezy předá webu v `pravo-souhrn.json`.
- Dočasné soubory modelu mají vlastní prostor s pevnou velikostí 20 GB (`server/prostor.sh`): diskový obraz
  `/Volumes/photos/.pravo-prostor/pravo.sparsebundle` připojený do `/Users/server/pravo-lean/prostor`. Na systémovém
  disku je jen kód a rozdělané kusy. Skript obraz při každém běhu připojí, uklidí složky starší než den a vrátí cestu,
  kterou převod v `PRAVO_TMP` posílá ClaudePoolu jako `tempDir`. Když v prostoru zbývají méně než 2 GB, na systémovém
  disku méně než 10 GB nebo obraz není připojený, nic nového se nespustí, běžící převody před dalším dotazem počkají
  (`src/Misto.cs`) a přijde hlášení. Po restartu
  serveru obraz připojí `server-ctl.sh` nebo nejpozději do hodiny laptopový hlídač, protože serverové n8n nemá
  v macOS přístup k externím diskům. Jeden soubor od modelu smí mít nejvýš 2 GB (`MaxFileSizeMb` v ClaudePoolu).
- Obraz rozlišuje velikost písmen. Systémový disk ne, a 25. 12. 2026 na něm model při opravě kusu 44b zákona 134/2016
  skládal `T.lean` z `t.lean`, což byl tentýž soubor. Rostl sám do sebe na 38,7 GB, zaplnil disk a zastavil i OrbStack.
  Pozor, `mktemp` v macOS ignoruje `TMPDIR`, proto ho ClaudePool u dotazů s `tempDir` nahrazuje vlastním.
- Hlášení (hotový předpis, selhání nejvýš jednou za den) jdou do `/Users/server/pravo-lean/formalizace-hlaseni.jsonl`.
  Laptopové n8n flow `Pravo.Formalizace` každou hodinu spustí `server/formalizace-hlidac.sh`, který nová hlášení pošle
  iMessagem a stáhne výsledky (`formalizace/` a moduly `lean/Pravo/`) do pracovního stromu repa ke commitu.
- Průběh: `formalizace/prubeh.html` v pracovní složce, log `~/Library/Logs/pravo-lean-formalizace.log` uživatele
  `server`, stav `~/.local/state/pravo-lean/formalizace-<předpis>.json`. Plán prací je v `formalizace/plan.json`,
  vrstvy práva a jejich pokrytí ve `formalizace/vrstvy.json`.
- Na laptopu jde převod pustit ručně stejným `server/formalizace.sh` (bez `PRAVO_KOD` výsledek nasadí přes
  `nasad.sh --jen-kod`). Nikdy ale ne na stejném předpisu jako server.

## Živý stav pro web (server)


Stránka `/failing-state/law/live` ukazuje, na čem se právě pracuje: akce napříč právem, typy právních norem,
předpisy v práci, jejich kroky a kusy. Data jsou v `formalizace/pravo-live.json` a obsahují jen stavy a čísla,
žádné texty nálezů, chyby z běhu ani cesty.

- Soubor píše `src/Live.cs` při každé změně průběhu formalizace (i příkaz `prubeh`). Skládá se z `live-predpis.json`
  každé složky předpisu, z ručních souborů `formalizace/predpisy.json` (vrstva, ruční revize, zveřejnění)
  a `formalizace/napric.json` (akce napříč právem a jejich kroky) a z `formalizace/vrstvy.json`.
- Serverové flow `Pravo.FormalizaceServer` každé dvě minuty spustí `server/live.sh` v místním režimu. Ten soubor
  zkopíruje do dat webu na stagingu i produkci, jen když se změnil. Log `~/Library/Logs/pravo-lean-live.log` uživatele
  `server`. Laptopové flow `Pravo.Live` je vypnuté, jinak by přepisovalo stav ze serveru starým souborem.
- Po ruční změně `predpisy.json` nebo `napric.json` stačí spustit `prubeh` a za dvě minuty je změna na webu.
- Kroky s počtem nesou `hotovo` a `celkem` a web u běžících ukáže procenta. Počítá je přepis kusů, kontrola nálezů
  a ruční revize (`revize_hotovo` v `predpisy.json` z potvrzených nálezů). Krok akce v `napric.json` je dostane, když
  se mu čísla zapíšou ručně.
- Odhad dokončení (`odhad`) je konzervativní. Tempo je přírůstek za posledních sedm dní dělený celou dobou okna
  i s přestávkami a zbývající čas se násobí 1,5. Ukáže se až po aspoň dvou změnách a šesti hodinách měření. Když se
  den nic nezměnilo, krok má `stoji` a odhad chybí. Měření při změně počtu se drží 30 dní v `live-historie.json`
  (ve složce předpisu a pro akce ve `formalizace/`), git je ignoruje.
- Každá akce a každý předpis nese `hotovo` a `celkem` ze svých kroků a celý stav má `postup` ze všech kroků akcí,
  buněk vrstev a kroků předpisů (bez těch, které se netýkají). Běžící akce, předpis i nehotový celek dostanou odhad
  stejně opatrně jako kroky. Web u vrstvy Zákony doplní, kolik zákonů je převedeno do logiky z počtu platných.
