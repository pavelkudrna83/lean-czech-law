---
title: Plán rozšíření kontroly práva
created: 2026-12-13
status: draft
tags: [pravo-lean, plan]
---

# Plán rozšíření kontroly práva

Co dnes kontrola umí, popisuje [metoda.md](metoda.md). Tady je, o co ji chceme rozšířit, v pořadí, v jakém to dává smysl dělat.

## 1. Nové druhy dokladů: jiné cesty z „slepé uličky“

Dnes se nález vyřadí jen tehdy, když zákon, který cíl ruší, starý předpis výslovně zachovává („zůstává v platnosti“, „použije se nadále“). Možný nástupce se v nálezu jen ukáže. Slepou uličku ale může odstranit i něco jiného:

- **Převodní ustanovení.** Nějaký předpis řekne „odkazem na předpis X se rozumí odkaz na předpis Y“ a tím opraví všechny staré odkazy najednou. Hledat v celé Sbírce větu „rozumí se“ nebo „považuje se za odkaz“ s číslem zrušeného předpisu. Když se najde, nález patří mezi vyřešené. Zkouška na výtazích (122/2016 Sb. → 176/2008 Sb.) 13. 12. převodní ustanovení nenašla, nález platí. Převodních vět je v celé Sbírce jen 53, většinou v mezinárodních smlouvách. Kontrola je od 14. 12. hotová pro všechny nálezy v kroku doklady (pole `doklady.prevod_odkazu`). Ze 235 převodních vět v celé Sbírce zmiňuje citaci předpisu jen 16 a žádná nevyřešila žádný z 383 nálezů.
- **Přímo použitelné nařízení EU.** Věc věcně upraví, ale český odkaz neopraví (výtahy a nařízení EU 2023/1230). Nález zůstává, jen s nižší závažností a s vysvětlením, co platí místo zrušeného předpisu.
- **Obecné ustanovení ve vadném předpisu** („ve znění pozdějších předpisů“). Na zrušený předpis nepomáhá, jen ho rozpoznat a nález nevyřazovat.

## 2. Rozsah: další předpisy

- **Státní předpisy jsou hotové.** Kontrola prochází všech 31 druhů Sbírky zákonů, celkem 15 082 předpisů, tedy i vyhlášky ministerstev a úřadů a nařízení vlády.
- **Obecní a krajské vyhlášky.** Vycházejí ve zvláštní Sbírce právních předpisů územních samosprávných celků (sbirkapp.gov.cz, spravuje Digitální a informační agentura). Jsou jich desítky tisíc a hromadně jako otevřená data stáhnout nejdou. Postup:
  1. zjistit, jestli sbirkapp.gov.cz umožňuje strojový přístup, a stáhnout vzorek vyhlášek několika obcí,
  2. pustit na ně kontrolu odkazů na zrušené zákony (typicky starý zákon o odpadech 185/2001 Sb.),
  3. podle výsledku vzorku rozšiřovat postupně po krajích.
  Odkazy tu e-Sbírka nepropojuje, takže je bude potřeba hledat v textu.

- **Veřejné nálezy a případy ombudsmana.** Databáze stanovisek ESO (eso.ochrance.cz) obsahuje vybrané a anonymizované zprávy o šetření, závěrečná stanoviska, sankce, zprávy z návštěv zařízení a výzkumné zprávy. Umí hledat podle předpisu, export nebo otevřená data jsme nenašli. Co z ní chceme:
  1. přiřadit případy k předpisům s nálezem a ukázat, kde už chyba někomu ublížila,
  2. vytáhnout doporučení změnit nebo zrušit předpis (§ 22 zákona 349/1999 Sb.) a sledovat, jestli se splnila,
  3. porovnat případy s nálezy formalizace (skulina v zákoně proti skutečnému sporu).
  Web ochrance.cz v robots.txt zakazuje roboty umělé inteligence, proto se databáze hromadně nestahuje. Prvním krokem je požádat Kancelář veřejného ochránce práv o data nebo o souhlas. Žádost posílá Pavel.

## 3. Ověření před zveřejněním

- Ručně projít 28 nálezů s vysokou závažností a 22 nejistých. Rozbor dělal jazykový model, ne právník.
- **Návrhy v připomínkovém řízení** se dnes ověřit nedají. ODok i e-Legislativa automatické dotazy blokují a API vyžaduje registraci, kterou musí podat Pavel.
- Výstupy `vystup/` a `vystup-sirsi/` zatím doklady nemají. Doplní je první serverový běh.

## 4. Provoz

- Denní běh na serveru mac-mini s hlídačem. Připravený v `server/denne.sh`, čeká na Pavlovo schválení nasazení.

## 5. Zveřejnění

- Stránka pod `personix.org/failing-state/`, který bude rozcestníkem sekce o tom, kde stát porušuje vlastní pravidla. Kontrola práva jako první mikrostránka, třeba `personix.org/failing-state/pravo/`, anglicky `/en/failing-state/law/`.
- Název mikrostránky se vybírá. Návrh je „Sbírka bez údržby“ s podtitulem „Zákony, které odkazují do prázdna“.
- Jestli stránku servírovat přímo ze serveru, nebo přes CI/CD personix-webu, rozhodne konzultace s ag-principal.
- Na stránce výslovně uvést, že rozbor dělal jazykový model a každý nález jde ověřit kliknutím do e-Sbírky.
- Repo pravo-lean zůstává zatím soukromé.

## 6. Komu to oznámit

- **Úřady:** odbor legislativy ministerstva vnitra (spravuje e-Sbírku), oddělení dozoru nad normotvorbou obcí ministerstva vnitra (k obecním vyhláškám), Legislativní rada vlády, konkrétní ministerstva k jejich předpisům (například ministerstvo průmyslu a obchodu k výtahům).
- **Spojenci:** Hlídač státu, Rekonstrukce státu.
- **Média:** datové redakce a právnická média, s jedním silným konkrétním příběhem.
- Seznam adresátů na X je v rozhovoru z 13. 12.

## 7. Drobnosti v reportu

- Označení ustanovení se v nadpisech ukazuje surově („pril 1“ místo „příloha 1“).
- Rozbalený nález říká podobnou věc třikrát („Proč to vadí“, „Proč je to závažné“, „Dopad v čase“). Sloučit do jednoho důvodu.
