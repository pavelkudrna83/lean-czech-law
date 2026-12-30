---
title: Formát souboru nálezů
created: 2026-12-11
status: draft
tags: [pravo-lean, schema]
---

# Formát `vystup/nalezy.json`

Výstup kontrol a vstup pro Lean generátor i HTML přehled.

```json
{
  "vygenerovano": "2026-12-11T08:00:00",
  "datum_stavu": "2026-12-11",
  "zdroj_dat": "https://opendata.eselpoint.gov.cz/datove-sady-esbirka/",
  "pokryti": {
    "predpisu_v_ucinnosti": 0,
    "zkontrolovano_predpisu": 0,
    "zkontrolovano_odkazu": 0
  },
  "souhrn": { "<kategorie>": 0 },
  "nalezy": [
    {
      "id": "N0001",
      "kategorie": "odkaz_na_zruseny_predpis",
      "stupen": "jisty",
      "zdroj": {
        "citace": "151/2015 Sb.",
        "nazev": "Zákon …",
        "druh": "ZAKON",
        "eli": "/eli/cz/sb/2015/151/2024-01-01",
        "kotva": "par_17_odst_3",
        "ustanoveni": "§ 17 odst. 3",
        "text": "… úryvek věty s odkazem …",
        "url": "https://www.e-sbirka.cz/eli/cz/sb/2015/151/2024-01-01#par_17"
      },
      "cil": {
        "citace": "196/2003 Sb.",
        "nazev": "Zákon …",
        "eli": "/eli/cz/sb/2003/196",
        "kotva": "par_39",
        "ustanoveni": "§ 39",
        "url": "https://www.e-sbirka.cz/eli/cz/sb/2003/196"
      },
      "zruseno": { "kdy": "2018-04-24", "cim": "110/2019 Sb." },
      "roky_rozbito": 6.6,
      "popis": "Odkaz míří na předpis zrušený k 24. 4. 2018.",
      "oprava_ve_sbirce": { "stav": "trva", "zneni_od": "2027-01-01", "eli": "…" },
      "snemovna": [ { "tisk": 375, "nazev": "…", "stav": "1. čtení", "vladni": true, "url": "…" } ],
      "reseni": "tisk",
      "lean_teorem": "n0001"
    }
  ]
}
```

## Proč odkaz není nález

`vylouceno` počítá vyřazené odkazy podle důvodu. `vylouceno_priklady` k důvodům z kontroly odkazů přidává jeden ukázkový odkaz (`zdroj` a `cil` ve stejném tvaru jako u nálezu a `v_predpisu`, kolik odkazů s tím důvodem má vybraný předpis). Příklad se bere z předpisu, kde je takových odkazů nejvíc. Přednost má konkrétní ustanovení, jehož text cituje číslo cíle (u odkazů jen názvem stačí ustanovení), a potom zákon před ostatními předpisy. Generátor souhrnu z nich dá ke každému kroku trychtýře na webu nejvýš dva příklady.

## Je oprava na cestě

`oprava_ve_sbirce.stav` doplňuje kontrola podle Sbírky:

| Stav | Význam |
|---|---|
| `zrusi_se` | předpis s chybou se ke dni `zneni_od` vyhlášeně ruší |
| `opraveno` | vyhlášené, ještě neúčinné znění chybu už nemá |
| `trva` | vyhlášené znění chybu ponechává |
| `bez_novely` | předpis žádnou vyhlášenou změnu nemá |

`snemovna` a `reseni` doplňuje příkaz `snemovna` podle tisků z aktuálního volebního období. `reseni` je jedno z `opraveno` (stav `opraveno` nebo `zrusi_se`), `tisk` (Sněmovna projednává návrh, který předpis mění), `trva` a `nikdo`. Součty jsou v `snemovna_stav.reseni` a `snemovna_stav.reseni_podle_kategorie`.

## Kategorie

| kód | co znamená |
|---|---|
| `odkaz_na_zruseny_predpis` | účinný předpis odkazuje na předpis, který je celý zrušený |
| `odkaz_na_zruseny_paragraf` | odkaz míří na ustanovení, které je v aktuálním znění cíle zrušené („zrušen") |
| `odkaz_na_neexistujici_ustanoveni` | v aktuálním znění cíle takové ustanovení vůbec není |
| `nemozne_datum` | datum jako 31. dubna nebo 30. února |
| `zdvojene_slovo` | „podle podle", „a a" |
| `rozbije_se_brzy` | cíl odkazu má zrušení naplánované do budoucna |
| `zmocneni_ze_zruseneho_predpisu` | úvodní věta předpisu („stanoví podle § … zákona č. …:“) se opírá o předpis, který je zrušený nebo má zrušení naplánované, a předpis sám zrušený není |

`stupen` je `jisty` nebo `pravdepodobny`. Pole `zruseno`, `roky_rozbito` a `cil` mohou být `null` (u textových kategorií).

## Doklady, dopad a rozbor

Krok `doklady` (`pravo.cs -- doklady <data> <datum> <složka textů tisků> <nalezy.json>…`) doplní ke každému nálezu se zrušeným cílem:

```json
"doklady": {
  "zruseni": [{ "predpis": "215/2026 Sb.", "ustanoveni": "čl. 84 bod 10", "cely_predpis": true, "casova_platnost": false,
                "text": "10. Vyhláška č. 146/2024 Sb., o požadavcích na výstavbu.", "url": "…", "ucinnost_predpisu": "2027-01-01" }],
  "zruseni_stav": "dolozeno",
  "rozpor_metadat": ["2027-01-01", "2028-01-01"],
  "nastupce": [{ "predpis": "255/2026 Sb.", "nazev": "…", "shoda": "podobný název jako předpis s nálezem", "ucinnost_od": "…", "zruseni": null, "url": "…" }],
  "zminky_v_rusicim": [{ "predpis": "195/2026 Sb.", "ustanoveni": "§ 95 odst. 31", "text": "…", "url": "…" }],
  "prechodne_ustanoveni": { "predpis": "195/2026 Sb.", "ustanoveni": "§ 95 odst. 31", "text": "…", "url": "…" },
  "tisky": [{ "tisk": 49, "stav": "nezminuje", "uryvek_ustanoveni": null, "uryvek_cil": null, "url_textu": "…" }],
  "pripominkove_rizeni": { "stav": "neovereno", "duvod": "…", "kde_hledat": "https://odok.gov.cz/portal/veklep/" }
},
"dopad": { "od": "2027-01-01", "do": null, "popis": "Od 1. 1. 2027 bude odkaz mířit na zrušený předpis. …", "prechodny_stav": false,
           "duvod": "Od 1. 1. 2027 bude odkaz mířit na zrušený předpis. Novela účinná od 1. 9. 2027 chybu ponechala. Nesoulad tedy nastane a nikdo ho neřeší.",
           "nikdo_neresi": true }
```

| Pole | Význam |
|---|---|
| `zruseni_stav` | `dolozeno` (text Sbírky ruší celý cíl), `jen_cast` (text ruší jen část cíle), `nedohledano` (datum zrušení je jen z metadat) |
| `rozpor_metadat` | záznamy metadat cíle uvádějí dvě různá data zrušení |
| `nastupce` | novější předpis se stejným názvem jako zrušený cíl, u prováděcích předpisů bez zákona i s podobným názvem jako předpis s nálezem |
| `zminky_v_rusicim` | místa v předpisu, který cíl ruší, kde se zmiňuje předpis s nálezem |
| `prechodna_ustanoveni_cile` (u nálezu, mimo `doklady`) | jak předpis, který cíl ruší, upravuje přechod ze starého práva: `pocet` a nejvýš pět `ustanoveni` se `zpusob` `cituje_zruseny_predpis` nebo `dosavadni_predpisy`. Nález nevyvrací, protože obvykle kryje jen dřív zahájené případy |
| `prechodne_ustanoveni` | zmínka, která výslovně nechává předpis s nálezem použitelný („se postupuje podle“, „zůstává v platnosti“). Nález pak není chyba, ale přechodný stav (`dopad.prechodny_stav`) |
| `tisky[].stav` | `nezminuje`, `zminuje_cil`, `zminuje_ustanoveni`, `zminuje_ustanoveni_i_cil`, `nestazeno` podle textu návrhu (DOCX z psp.cz) |
| `prevod_odkazu` | převodní ustanovení kdekoli ve Sbírce, které říká, jak číst odkaz na zrušený cíl („odkazem na … se rozumí odkaz na …“, „kde se … mluví o …, rozumí se tím …“). Když existuje, nález není „nikdo neřeší“ |
| `dopad.duvod` | proč je nález závažný, jen z dat: jak dlouho nesoulad trvá a jestli je oprava na cestě (vyhlášená oprava, tisk, který vadné místo mění, přechodné ustanovení) |
| `dopad.nikdo_neresi` | oprava se ve Sbírce ani ve Sněmovně nechystá a nejde o přechodný stav. Návrhy vyhlášek v připomínkovém řízení se neověřují |
| `pripominkove_rizeni` | návrhy vyhlášek a nařízení se automaticky neověřují, ODok i e-Legislativa automatické dotazy odmítají |

Součty jsou v `doklady_stav.pocty`.

Krok `rozbor` (`pravo.cs -- rozbor <cache.json> [--bez-llm] [--max N] <nalezy.json>…`) doplní pole `rozbor` z jazykového modelu přes ClaudePool:
`verdikt` (`skutecna_chyba`, `zamerny_odkaz`, `prechodny_stav`, `nejiste`), `zavaznost` (`vysoka`, `stredni`, `nizka`), `zduvodneni`,
`komu_vadi`, `modelovy_priklad` (vymyšlená situace, začíná „Modelový příklad:“), `model` a `datum`. Cache je klíčovaná otiskem nálezu
(klíč nálezu, řešení, doklady a popis dopadu), takže se model ptá jen na nové a změněné nálezy. Součty jsou v `rozbor_stav`. Posudek musí projít branou (`src/Brana.cs`), zamítnutý má v cache pole `zamitnuto`.

Krok `zdroj` (`pravo.cs -- zdroj <data> <datum> <nalezy.json>…`) doplní `zdroj_overen` (`datum`, `vady`) a součty do `zdroj_stav`. Nález s vadou se nezveřejní.
