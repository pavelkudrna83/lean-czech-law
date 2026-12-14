# Kontrola konzistence českého práva

Strojová kontrola účinných předpisů Sbírky zákonů nad otevřenými daty e-Sbírky a Poslanecké sněmovny. Hledá chyby, které se dají poznat a ověřit bez výkladu práva: odkazy na zrušené předpisy nebo na předpisy, jejichž zrušení už je schválené, prováděcí předpisy, které se opírají o zrušený zákon, překlepy a nemožná data. Neposuzuje, jestli je právo dobré, jen jestli je vnitřně konzistentní.

Výsledky se každý den zveřejňují na stránce [Kontrola českého práva](https://personix.org/failing-state/law) v sekci [Selhávající stát](https://personix.org/failing-state) webu Personix.

## Jak to funguje

- Data jsou denní exporty e-Sbírky (Ministerstvo vnitra) a soubor sněmovních tisků psp.cz. Obojí je volně ke stažení bez registrace.
- Odkazy mezi předpisy kontrola v textu nehledá sama. Bere propojení, která připravila e-Sbírka, a zjišťuje, kam vedou.
- Místa, kde zákonodárce odkazuje na zrušený předpis schválně (přechodná ustanovení, novelizační body, „ve znění účinném do“), se vyřazují.
- U každého nálezu se dohledá, jestli ho už neopravuje návrh ve Sněmovně nebo pozdější novela.
- Celý běh nad zhruba 15 000 předpisy trvá několik minut na notebooku.

Podrobný popis pravidel, vyřazování a měření spolehlivosti je v [docs/metoda.md](docs/metoda.md).

## Spuštění

Potřebuje .NET SDK 10 nebo novější. Skripty jsou jednosouborové programy `dotnet run`.

```bash
dotnet run src/pravo.cs -- test        # testy
./beh.sh                               # výchozí vzorek (zákony a ústavní zákony)
./beh-vse.sh                           # všechny předpisy Sbírky zákonů
```

Dumpy e-Sbírky se ukládají do `data/`, výsledky do `vystup/` (`nalezy.json`, HTML přehled a souhrn).

## Struktura

| Cesta | Obsah |
|---|---|
| `src/` | kontrola, pravidla, propojení se Sněmovnou, doklady, přehled a souhrn |
| `tests/` | testy pravidel a výstupů |
| `docs/` | metoda, schéma nálezů, výsledky běhu nad všemi předpisy |
| `overeni/` | ručně ověřené vzorky nálezů |
| `server/`, `n8n/` | denní běh na serveru a jeho hlídání |

## Licence

Kód je pod licencí MIT, viz [LICENSE](LICENSE). Data e-Sbírky a Poslanecké sněmovny jsou otevřená data jejich vydavatelů.
