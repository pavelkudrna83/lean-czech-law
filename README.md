# Kontrola konzistence českého práva

Strojová kontrola účinných předpisů Sbírky zákonů nad otevřenými daty e-Sbírky a Poslanecké sněmovny. Hledá chyby, které se dají poznat a ověřit bez výkladu práva: odkazy na zrušené předpisy nebo na předpisy, jejichž zrušení už je schválené, prováděcí předpisy, které se opírají o zrušený zákon, překlepy a nemožná data. Neposuzuje, jestli je právo dobré, jen jestli je vnitřně konzistentní.

Výsledky se každý den zveřejňují na stránce [Kontrola českého práva](https://personix.org/failing-state/law) v sekci [Selhávající stát](https://personix.org/failing-state) webu Personix.

## Jak to funguje

- Data jsou denní exporty e-Sbírky (Ministerstvo vnitra) a soubor sněmovních tisků psp.cz. Obojí je volně ke stažení bez registrace.
- Odkazy mezi předpisy kontrola v textu nehledá sama. Bere propojení, která připravila e-Sbírka, a zjišťuje, kam vedou.
- Místa, kde zákonodárce odkazuje na zrušený předpis schválně (přechodná ustanovení, novelizační body, „ve znění účinném do“), se vyřazují.
- U každého nálezu se dohledá, jestli ho už neopravuje návrh ve Sněmovně nebo pozdější novela.
- Každý nález o zrušeném předpisu nebo chybějícím ustanovení dostane formální důkaz v [Lean 4](https://lean-lang.org). Lean ověří, že tvrzení nálezu plyne z dat e-Sbírky. Nedokazuje, že jde o chybu, a ne o záměr.
- U odkazu na zrušené nebo přečíslované ustanovení se dohledá novela, která odkaz rozbila.
- Celý běh nad zhruba 15 000 předpisy trvá několik minut na notebooku.

Podrobný popis pravidel, vyřazování a měření spolehlivosti je v [docs/metoda.md](docs/metoda.md).

## Spuštění

Potřebuje .NET SDK 10 nebo novější. Důkazy potřebují Lean 4 přes [elan](https://github.com/leanprover/elan), verze je v `lean/lean-toolchain`. Skripty jsou jednosouborové programy `dotnet run`.

```bash
dotnet run src/pravo.cs -- test        # testy
./beh.sh                               # výchozí vzorek (zákony a ústavní zákony)
./beh-vse.sh                           # všechny předpisy Sbírky zákonů
dotnet run src/pravo.cs -- lean vystup/nalezy.json vystup/osnovy.json lean
(cd lean && lake build)                # důkazy nálezů v Lean 4
```

Dumpy e-Sbírky se ukládají do `data/`, výsledky do `vystup/` (`nalezy.json`, HTML přehled a souhrn).

## Struktura

| Cesta | Obsah |
|---|---|
| `src/` | kontrola, pravidla, propojení se Sněmovnou, doklady, přehled a souhrn |
| `tests/` | testy pravidel a výstupů |
| `lean/` | knihovna důkazů v Lean 4 (`Pravo/Zaklad.lean`, audit axiomů), generované věty jdou do `lean/Pravo/Gen/` |
| `docs/` | metoda, schéma nálezů, výsledky běhu nad všemi předpisy |
| `overeni/` | ručně ověřené vzorky nálezů |
| `server/`, `n8n/` | denní běh na serveru a jeho hlídání |

## Licence

Kód je pod licencí MIT, viz [LICENSE](LICENSE). Data e-Sbírky a Poslanecké sněmovny jsou otevřená data jejich vydavatelů.
