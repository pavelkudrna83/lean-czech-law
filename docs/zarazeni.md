---
title: Zařazení předpisů pro filtry na webu
created: 2026-12-19
status: active
tags: [pravo-lean, web, filtry]
---

# Zařazení předpisů pro filtry na webu

Stránka kontroly práva filtruje nálezy podle oboru, ministerstva, výboru, závažnosti a fáze legislativního
procesu. Zařazení počítá příkaz `zarazeni` (`src/Zarazeni.cs`), fázi krok `snemovna` (`src/Snemovna.cs`).
Do `pravo-souhrn.json` je přenese `src/souhrn.cs`.

```bash
dotnet run src/pravo.cs -- zarazeni <složka dat> zarazeni/prevodnik.json <nalezy.json>
```

## Odkud se údaj bere

| Údaj | Přímý zdroj | Když chybí | Orientační |
|---|---|---|---|
| Obor | věcný rejstřík e-Sbírky | výchozí obor ministerstva | když rozhodl převodník |
| Ministerstvo | schvalovatel předpisu v e-Sbírce (vyhlášky) | odvodí se z oboru | u odvozených |
| Výbor | výbor u projednávaného tisku ve Sněmovně | odvodí se z oboru | u odvozených |

Ruční rozhodnutí pro jednotlivé předpisy jsou v převodníku v poli `predpisy` a mají přednost. Pojmy
`rejstrik_slabe` rozhodují jen tehdy, když žádný silnější pojem obor neurčil.

## Zákony převedené do logiky

Zařazují se i předpisy, které mají `formalizace/<složka>/zverejnit.json`, i když v nich denní kontrola žádnou chybu
nenašla. Web je potřebuje pro filtry na stránce Zákony v logice. Složku jde změnit proměnnou `PRAVO_FORMALIZACE`.
U nově převedeného zákona zkontroluj výsledek a špatné zařazení oprav v převodníku v poli `predpisy`, protože věcný
rejstřík u obecných zákonů často míří vedle (správní řád mu vycházel jako telefony a internet).

## Fáze

| Hodnota | Význam |
|---|---|
| `nikdo` | ve Sbírce ani ve Sněmovně se nic nechystá |
| `trva` | předpis se měnil, chyba v něm zůstala |
| `ceka` | tisk je před prvním čtením nebo v něm |
| `ted` | tisk prošel prvním čtením, je ve výborech nebo ve druhém čtení a jde k němu podat pozměňovací návrh |
| `po` | tisk je po druhém čtení |
| `opraveno` | oprava vyšla ve Sbírce |

Když předpis mění víc tisků, platí fáze, ve které jde s opravou něco udělat nejdřív.

## Když zařazení selže

Stažení číselníku 020 a příkaz `zarazeni` jsou v `server/denne.sh` nepovinné kroky. Bez nich se nálezy zveřejní dál,
web jen ukáže méně záložek. Důvod je v logu a v poli `varovani` ve `stav.json`, odkud ho ohlásí hlídač na laptopu.
Testy používají vlastní kopii převodníku (`tests/fixtures/prevodnik.json`), ostrý převodník ověří `tests/test-zarazeni.sh`.

## Na co si dát pozor

- Číselník schvalovatelů (dump 020) je běžné JSON, řádková čtečka ostatních dumpů z něj nepřečte nic.
- V `hist_vybory.unl` je klíčem do `hist.unl` sloupec 3, ne sloupec 0.
- Orgány výborů mají v každém volebním období nová id. Po volbách je potřeba doplnit je do `vybory`
  v převodníku, jinak se výbor jen odvodí z oboru a příkaz vypíše upozornění.
- Klíče číselníků jsou součástí adres na webu a klíčů v měření návštěv. Přejmenování rozbije sdílené odkazy.
