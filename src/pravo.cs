#!/usr/bin/env dotnet
#:property TargetFramework=net10.0
#:property Nullable=enable
#:property ImplicitUsings=enable
#:property PublishAot=false
#:property RollForward=Major
#:include Pravidla.cs
#:include Skupiny.cs
#:include Brana.cs
#:include Zdroj.cs
#:include Citace.cs
#:include Puvod.cs
#:include Lean.cs
#:include Dosie.cs
#:include Zpracovani.cs
#:include Overeni.cs
#:include Snemovna.cs
#:include Rozdil.cs
#:include Davky.cs
#:include Doklady.cs
#:include Rozbor.cs
#:include Text.cs
#:include DnesniZneni.cs
#:include Citat.cs
#:include Flowbiz.cs
#:include Vyjimky.cs
#:include Formalizace.cs
#:include Prubeh.cs
#:include Live.cs
#:include Zakony.cs
#:include Zarazeni.cs
#:include Pouziti.cs
#:include Slovnik.cs
#:include Kostra.cs
#:include Rozpor.cs
#:include Llm.cs
#:include Rozhovor.cs
#:include Brzda.cs
#:include Misto.cs
#:include Fronta.cs
#:include Predpisy.cs
#:include Delegovani.cs
#:include Embeddingy.cs
#:include ../tests/Testy.cs

// Kontrola konzistence českého práva z otevřených dat e-Sbírky.
//   dotnet run src/pravo.cs -- test                 testy čistých funkcí
//   dotnet run src/pravo.cs -- kontrola [data] [vystup] [YYYY-MM-DD]
//   dotnet run src/pravo.cs -- overeni <stary-beh.json> <overeni.json> <nalezy.json> [id ukázek starého běhu…]
//   dotnet run src/pravo.cs -- snemovna <složka tisků psp.cz> <nalezy.json>
//   dotnet run src/pravo.cs -- rozdil <předchozí nalezy.json> <nový nalezy.json> <rozdil.json>
//   dotnet run src/pravo.cs -- davky <davky.json> <rozdil.json> <formalizace/predpisy.json> <den>   denní dávka změn pro stránku změn
//   dotnet run src/pravo.cs -- doklady <data> <YYYY-MM-DD> <složka textů tisků> <nalezy.json>…
//   dotnet run src/pravo.cs -- lean <nalezy.json> <osnovy.json> [složka lean]
//   dotnet run src/pravo.cs -- zdroj <data> <YYYY-MM-DD> <nalezy.json>…
//       Porovná hotové nálezy přímo s dumpy e-Sbírky, nález s vadou se nezveřejní.
//   dotnet run src/pravo.cs -- rozbor <cache.json> [--bez-llm] [--max N] <nalezy.json>…
//   dotnet run src/pravo.cs -- text <data> "500/2004 Sb." <YYYY-MM-DD> <vystup.tsv>
//   dotnet run src/pravo.cs -- zakony <data> <zakony.json>
//   dotnet run src/pravo.cs -- zarazeni <data> <prevodnik.json> <nalezy.json>…   obor, ministerstvo a výbor předpisů s nálezem
//   dotnet run src/pravo.cs -- pouziti <predpisy.json> <YYYY-MM-DD> <nalezy.json>…   dá se předpis použít na nový případ?
//   dotnet run src/pravo.cs -- citace <data> <den> <nalezy.json>   ověří doslovnou citaci a přímý odkaz každého nálezu
//   dotnet run src/pravo.cs -- platnost <data> <složka formalizace> <den>   které znění převedených předpisů je dnes účinné
//   dotnet run src/pravo.cs -- fronta <data> <zakony.json> <složka formalizace> <kolik>   doplní zákony k převodu
//   dotnet run src/pravo.cs -- obarvi <složka předpisu> [--znovu]   značky slovníku do FlowBizSpec přes ClaudePool
//   dotnet run src/pravo.cs -- index [známé dvojice.tsv]          kandidáti na konflikt z obarvení
//   dotnet run src/pravo.cs -- kostra-porovnej <složka A> <složka B> [slovník]   shoda větné kostry dvou převodů
//   dotnet run src/pravo.cs -- kostra-dvojice <výstup.tsv> <složka zákona>…   věty různých zákonů o téže situaci
//   dotnet run src/pravo.cs -- rozpor <zadání.json> <výstup.json>   srovnání dvou převedených kusů v Leanu
using PravoLean;

var prikaz = args.Length > 0 ? args[0] : "test";
return prikaz switch
{
    "test" => Testy.Spust(),
    "kontrola" => Zpracovani.Spust(
        args.Length > 1 ? args[1] : "data",
        args.Length > 2 ? args[2] : "vystup",
        args.Length > 3 ? DateOnly.Parse(args[3]) : DateOnly.FromDateTime(DateTime.Today)),
    "overeni" => Overeni.Spust(args[1], args[2], args[3], args[4..]),
    "snemovna" => Snemovna.Spust(args[1], args[2]),
    "rozdil" => Rozdil.Spust(args[1], args[2], args[3]),
    "davky" => Davky.Spust(args[1], args[2], args[3], args[4]),
    "doklady" => Doklady.Spust(args[1], DateOnly.Parse(args[2]), args[3], args[4..]),
    "rozbor" => Rozbor.Spust(args[1..]),
    "zdroj" => Zdroj.Spust(args[1], DateOnly.Parse(args[2]), args[3..]),
    "dosie" => Dosie.Spust(args[1], args[2], args[3], args[4..]),
    "text" => Text.Spust(args[1], args[2], DateOnly.Parse(args[3]), args[4]),
    "citace" => Citat.Spust(args[1], DateOnly.Parse(args[2]), args[3]),
    "platnost" => Text.Platnost(args[1], args[2], DateOnly.Parse(args[3])),
    "fronta" => Fronta.Spust(args[1], args[2], args[3], int.Parse(args[4])),
    "prubeh" => Formalizace.JenPrubeh(args[1], args[2]),
    "zverejni" => Formalizace.Zverejni(args[1], args[2], args[3]),
    "formalizuj" => Formalizace.Spust(args[1..]),
    "vyjimky" => Vyjimky.Prehled(args[1], args[2]),
    "flowbiz" => Flowbiz.Spust(args[1], args[2], args[3]),
    "lean" => Lean.Spust(args[1], args[2], args.Length > 3 ? args[3] : "lean"),
    "zakony" => Zakony.Spust(args[1], args[2]),
    "zarazeni" => Zarazeni.Spust(args[1], args[2], args[3..]),
    "pouziti" => Pouziti.Spust(args[1], DateOnly.Parse(args[2]), args[3..]),
    "pouziti-fakta" => Pouziti.Fakta(args[1..]),
    "pouziti-zavazky" => Pouziti.ZavazkyPrikaz(args[1..]),
    "velikosti" => Zakony.Velikosti(args[1], args[2]),
    "obarvi" => Obarveni.Obarvi(args[1..]),
    "index" => Obarveni.Index(args[1..]),
    "kostra-porovnej" => Kostra.PorovnejPrikaz(args[1..]),
    "rozpor" => Rozpor.Spust(args[1..]),
    "kostra-dvojice" => Kostra.DvojicePrikaz(args[1..]),
    "ukol" => Delegovani.Ukol(args[1..]),
    "kontrola-odevzdavky" => Delegovani.Kontrola(args[1..]),
    "porovnej-odevzdavky" => Delegovani.PorovnejOdevzdavky(args[1..]),
    "ustanoveni" => Embeddingy.Ustanoveni(args[1..]),
    "embeduj" => Embeddingy.Embeduj(args[1..]),
    "blizke" => Embeddingy.BlizkeDvojice(args[1..]),
    "odkazy" => Embeddingy.Odkazy(args[1..]),
    "zachyt" => Embeddingy.ZachytOdkazu(args[1..]),
    "posud" => Embeddingy.Posud(args[1..]),
    "porovnej-obarveni" => Obarveni.PorovnejObarveniPrikaz(args[1..]),
    _ => Chyba(),
};

static int Chyba() { Console.Error.WriteLine("Použití: pravo.cs test | kontrola [data] [vystup] [datum]"); return 2; }
