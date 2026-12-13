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
      "lean_teorem": "n0001"
    }
  ]
}
```

## Kategorie

| kód | co znamená |
|---|---|
| `odkaz_na_zruseny_predpis` | účinný předpis odkazuje na předpis, který je celý zrušený |
| `odkaz_na_zruseny_paragraf` | odkaz míří na ustanovení, které je v aktuálním znění cíle zrušené („zrušen") |
| `odkaz_na_neexistujici_ustanoveni` | v aktuálním znění cíle takové ustanovení vůbec není |
| `nemozne_datum` | datum jako 31. dubna nebo 30. února |
| `zdvojene_slovo` | „podle podle", „a a" |
| `rozbije_se_brzy` | cíl odkazu má zrušení naplánované do budoucna |

`stupen` je `jisty` nebo `pravdepodobny`. Pole `zruseno`, `roky_rozbito` a `cil` mohou být `null` (u textových kategorií).
