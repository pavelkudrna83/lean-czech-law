---
title: Větná kostra a srovnání zákonů v Leanu
created: 2026-12-24
status: zapnuto v převodech na serveru od 24. 12. 2026
souvisi: "docs/index-ustanoveni.md, docs/efektivita-prevodu.md"
---

# Větná kostra a srovnání zákonů v Leanu

Cíl je, aby se různé zákony po převodu daly porovnat programem. Každá věta popisu nese kdo, modalitu, úkon a předmět ze
společného slovníku (`formalizace/slovnik-kostra.json`) a podle potřeby komu, způsob a čas. Pravidla jsou v `Kostra.VZadani`,
hlídá je brána (`Kostra.Kontrola`). Zapíná se `PRAVO_KOSTRA=1`, bez ní převod kostru nepíše. Na serveru ji zapíná `server/formalizace-server.sh`, vypne ji
`PRAVO_KOSTRA=0` v `/Users/server/pravo-lean/nastaveni.env`. Platí pro převody spuštěné po změně, běžící doběhnou bez ní. Kusy bez kostry
se poznají podle prázdného pole `kostra` v `kusNN.json`. Každý kus nese verzi pravidel
(`kostra.pravidla`) a návrhy na doplnění slovníku (`kostra.navrhy`).

## Zkouška 24. 12. 2026

Převod Sonnetem s revizí Opusem, každý kus dvakrát nezávisle. Slovník vznikl z převodů 46 předpisů, kusy ze zkoušky v podkladu nebyly.
První kolo: 40 kusů (24 náhodných, 16 cílených). Po něm se pravidla a slovník upravily podle neshod. Druhé kolo: 24 jiných
náhodných kusů, které při ladění nikdo neviděl. Vzorky jsou různé, rozdíl mezi koly je proto jen orientační.

| Shoda dvou převodů | 1. kolo | 2. kolo |
|---|---|---|
| vět v převodu A / B | 737 / 747 | 346 / 357 |
| věta má protějšek | 92 % | 94 % |
| celé jádro stejné | 72 % | 77 % |
| jádro stejné na kořeni slovníku | 76 % | 82 % |
| kdo | 94 % | 98 % |
| modalita | 98 % | 99 % |
| úkon | 89 % | 93 % |
| předmět | 87 % | 87 % |
| komu | 73 % | 69 % |
| čas | 79 % | 97 % (z 36) |

Osy se počítají jen u spárovaných vět.

Správnost proti dnešním pravidlům na stejných 24 kusech druhého kola (bez kostry / s kostrou A / s kostrou B):
výtky revize 44 / 42 / 39, nálezy 66 / 64 / 63, pravidla v Leanu 251 / 241 / 239, příklady 304 / 296 / 290.
V prvním kole ubylo pravidel v Leanu víc (258 / 187 / 206), proto zadání nově říká, že kostra Lean nenahrazuje.

## Srovnání dvou zákonů

`kostra-dvojice` najde věty různých zákonů o téže situaci. `rozpor` nechá model napsat most: společný popis případu a převod
do vstupů obou zákonů. Věta v mostu volá hotové funkce obou převodů a dokazuje výsledek na konkrétním případu. Rozpor pak proti
textu posoudí samostatný dotaz.

- **Vložené rozpory.** Dvanáct smyšlených zákonů, v každém jeden rozpor se skutečným. Když program dvojici dostal, dokázal rozpor
  ve 12 z 12 případů a samostatný posudek ho potvrdil. Model přitom dostal přímo oba paragrafy, o které šlo.
- **Hledání dvojic podle kostry** našlo v prvním kole 4 ze 6 vložených rozporů. Zbylé dva našlo po úpravě pravidel. Na šesti nových
  našlo 4. Uniká, když každý zákon popíše věc jinak (jeden „způsobilost vzniká“, druhý „může požádat“) nebo se liší předmět
  (pohledávka proti penězům).
- **Osm skutečných dvojic spojených odkazem** (převody Opusem bez kostry): 5× soulad, 1× rozdíl, který zákon sám řeší předností
  (§ 90 odst. 6 správního řádu a § 88 odst. 4 a 8 zákona 582/1991 Sb.), 2× nešlo srovnat.
- **Osm skutečných dvojic z čela seznamu** druhého kola: model všechny označil za nesouvisející. Kostra sama tedy dává
  hodně planých kandidátů (139 dvojic s rozdílem ze 483 vět, z toho 112 mezi skutečnými zákony) a před ostrým během potřebuje síto.

## Co z toho plyne

- Společné typy v Leanu nejsou podmínka. Most propojí i převody, které vznikly nezávisle a bez kostry.
- Srovnání brání chybějící pravidlo, ne jiný tvar. § 61 zákona 175/2025 Sb. jen odkazuje na jiný zákon a převod z něj neudělal
  v Leanu nic. Odkaz na pravidlo jiného zákona by měl převod zapisovat strojově čitelně.
- Hledání dvojic má spojit kostru, odkazy z e-Sbírky a blízkost textu (`blizke`), protože každé najde jiné dvojice.
- K prověření: § 83 odst. 3 zákona 582/1991 Sb. odkazuje na § 16 odst. 7 zákona 155/1995 Sb., náš text § 16 končí odstavcem 6.
  Může jít o chybu v zákoně, o jiné znění v čase nebo o chybu v datech.
