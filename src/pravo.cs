#!/usr/bin/env dotnet
#:property TargetFramework=net10.0
#:property Nullable=enable
#:property ImplicitUsings=enable
#:property PublishAot=false
#:include Pravidla.cs
#:include Zpracovani.cs
#:include Overeni.cs
#:include Snemovna.cs
#:include ../tests/Testy.cs

// Kontrola konzistence českého práva z otevřených dat e-Sbírky.
//   dotnet run src/pravo.cs -- test                 testy čistých funkcí
//   dotnet run src/pravo.cs -- kontrola [data] [vystup] [YYYY-MM-DD]
//   dotnet run src/pravo.cs -- overeni <stary-beh.json> <overeni.json> <nalezy.json> [id ukázek starého běhu…]
//   dotnet run src/pravo.cs -- snemovna <složka tisků psp.cz> <nalezy.json>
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
    _ => Chyba(),
};

static int Chyba() { Console.Error.WriteLine("Použití: pravo.cs test | kontrola [data] [vystup] [datum]"); return 2; }
