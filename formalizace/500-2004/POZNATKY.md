---
title: Pilot formalizace správního řádu, první kus
predpis: 500/2004 Sb.
zneni_k: 2026-12-15
created: 2026-12-15
status: pilot
---

# Pilot formalizace správního řádu, první kus

První kus pokrývá doručení (§ 24), počítání lhůt (§ 40) a odvolací lhůty (§ 83 a § 84).

| Soubor | Co v něm je |
|---|---|
| `text.tsv` | Znění k 15. 12. 2026 po ustanoveních (`pravo.cs text`) |
| `odvolani.flowbiz` | Popis ve FlowBizSpec se značkami `ustanoveni..` a `step..` |
| `lean/Pravo/Spravni/Kalendar.lean` | Datum, den v týdnu, svátky podle 245/2000 Sb. včetně Velikonoc |
| `lean/Pravo/Spravni/Kroky.lean` | Pravidla, jedna definice na jeden `step..` |
| `lean/Pravo/Spravni/Scenare.lean` | 11 scénářů na skutečných datech, všechny ověřené |

Kontrola popisu: `dotnet run src/pravo.cs -- flowbiz formalizace/500-2004/odvolani.flowbiz formalizace/500-2004/text.tsv lean/Pravo/Spravni/Kroky.lean`

## Co se povedlo

- Pravidla lhůt jdou vyjádřit přesně a Lean je ověří na konkrétních datech, včetně Vánoc a 29. února.
- Obecná věta, že posun na pracovní den lhůtu nikdy nezkrátí, je dokázaná pro všechna data.
- Kontrola hlídá, že každý řádek popisu odkazuje na existující ustanovení a každý krok má pravidlo v Leanu.

## Kde to hapruje

1. **Text zákona někde nerozhoduje.** Nevyzvednutá písemnost je doručena posledním dnem desetidenní lhůty (§ 24 odst. 1). Zákon neříká, jestli se i tato lhůta posouvá ze soboty na pondělí podle § 40 odst. 1 písm. c). Lean ukazuje, že na tom závisí výsledek: odvolání podané 5. 1. 2027 je podle jednoho výkladu včas a podle druhého pozdě (`vyklad_fikce_v_sobotu`). Taková místa rozhoduje až judikatura, takže je to přirozený vstup pro vrstvu s rozsudky. Pravidlo má zatím výklad jako parametr.
2. **FlowBizSpec neumí dvojitou lhůtu.** § 83 odst. 2 a § 84 odst. 1 mají vzorec „do 15 (30) dnů od X, nejpozději však do 90 dnů (1 roku) od Y“. `AT MOST` zná jen jedno číslo a nezná začátek lhůty. V popisu je proto jen hrubé číslo a přesnost drží až Lean. Návrh do specifikace: `AT MOST 15 days FROM <událost>` a `AT LATEST <lhůta> FROM <událost>`.
3. **Scénáře nemají ve FlowBizSpec svůj zápis.** Teď jsou jen jako věty v Leanu. Pro automatický běh a pro review potřebujeme scénář zapsat vedle popisu (vstupy, očekávaný výsledek, odkaz na krok). Nabízí se navázat na skill scenario-review.
4. **„Pokud zvláštní zákon nestanoví jinak“** (§ 83 odst. 1). Správní řád je obecný předpis a jiné zákony mají vlastní lhůty. To je přesně háček pro vrstvu konfliktů mezi předpisy, v izolovaném zákoně to modelovat nejde.
5. **„V pochybnostech“** (§ 40 odst. 1 písm. a), § 40 odst. 2) není výpočet, ale pravidlo o důkazním břemenu. Lean ho umí jen jako výchozí hodnotu, když údaj chybí. Potřebuje vlastní značku v popisu.
6. **Svátky se v čase mění.** Velký pátek je svátkem až od roku 2016. Pro současné lhůty to nevadí, pro staré rozsudky ano. Kalendář musí dostat seznam svátků podle roku.
7. **Zatím vynechané:** lhůty v hodinách, podání u nepříslušného orgánu (§ 40 odst. 1 písm. d) za středníkem), prominutí zmeškání (§ 24 odst. 2 a § 41).

## Typy nálezů

Revize 15. 12. 2026 rozlišila tři typy. Názvy jsou Pavlovy, odborný popis je v závorce.

- **Lemplovina** (nejasnost). Text jde číst dvojím způsobem a výsledek se liší (fikce doručení v sobotu). Vyjasní ji judikatura, nález pak říká, že bez znalosti rozsudků to člověk nepozná, a hlídá, jestli soudy rozhodují jednotně.
- **Sviňárna** (legální, ale v neprospěch člověka). Pravidlo je jasné a legální, ale dopadá v neprospěch člověka tak, že to ukazuje na chybu nebo nekonzistenci zákona. Hledáme je cíleně.
- **Netáhlovina** (mezera). Situace, kterou předpis neupravuje vůbec.

Sviňárny v prvním kuse:

1. **Pozdní oprava poučení** (`failing_opravne_usneseni_pozde`). Úřad opraví chybné poučení 85. den a odvolatel má místo 15 dnů jen 5, protože lhůta končí nejpozději 90. den (§ 83 odst. 2). Úřad tak vlastní chybou a pozdní opravou zkracuje lhůtu člověka.
2. **Roční strop u neoznámeného rozhodnutí** (`failing_rocni_strop_vedlejsiho_ucastnika`). Vedlejší účastník, který se o rozhodnutí, které mu úřad neoznámil, dozví krátce před uplynutím roku, má místo 30 dnů jen pár dní a zmeškání nelze prominout (§ 84 odst. 1). V příkladu je to 9 dnů. Pro hlavní účastníky a pro toho, kdo se s rozhodnutím prokazatelně seznámil, strop neplatí.

## Co z toho plyne pro automatizaci

Tenhle kus jsem psal sám, abychom viděli, co notace a Lean potřebují. Další kusy má psát LLM přes ClaudePool a kontrola `flowbiz` plus build Leanu budou brána, přes kterou neprojde nic s neexistujícím ustanovením nebo bez pravidla. Hlídat se bude hlavně věcná správnost pravidel, kterou stroj neověří. Na ni je potřeba kontrolní vzorek s druhým modelem, stejně jako u dnešních nálezů.
