// Fronta převodu zákonů do logiky: doplňuje do formalizace/predpisy.json další zákony, aby server měl pořád co převádět.
// Pořadí určuje formalizace/fronta.json, po něm následují zbylé platné zákony od nejkratšího.
using System.Globalization;
using System.Text.Encodings.Web;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace PravoLean;

public static class Fronta
{
    /// <summary>Zákony, které se do logiky nepřevádějí: jen něco ruší nebo platily pro jeden rok.</summary>
    private static readonly string[] BezPravidel = ["o zrušení", "o státním rozpočtu", "o státním závěrečném účtu", "o státním dluhopisovém programu"];

    static string? S(JsonNode? n) => n?.GetValue<string>();

    /// <summary>Předpis čeká na převod: je vybraný, nemá konec a není odložený kvůli kusům, které opakovaně neprošly.</summary>
    public static bool Ceka(JsonNode p) => p["formalizovat"]?.GetValue<bool>() == true && p["formalizace_do"] is null && p["odlozeno"] is null;

    /// <summary>Další zákony k převodu: nejdřív podle pořadí, potom zbylé od nejkratšího. Zákony bez zjištěné velikosti se vynechají.</summary>
    public static List<(string Citace, string Nazev)> Dalsi(JsonArray predpisy, JsonArray zakony, IEnumerable<string> poradi)
    {
        var zname = predpisy.Select(p => S(p!["predpis"])).ToHashSet();
        var volne = zakony.Select(z => (Citace: S(z!["citace"])!, Nazev: S(z["nazev"]) ?? "", Znaku: z["znaku"]?.GetValue<long>() ?? 0))
            .Where(z => z.Znaku > 0 && !zname.Contains(z.Citace) && !BezPravidel.Any(b => z.Nazev.Contains(b, StringComparison.OrdinalIgnoreCase))).ToList();
        var misto = poradi.Distinct().Select((c, i) => (c, i)).ToDictionary(x => x.c, x => x.i);
        return [.. volne.OrderBy(z => misto.GetValueOrDefault(z.Citace, int.MaxValue)).ThenBy(z => z.Znaku).ThenBy(z => z.Citace, StringComparer.Ordinal)
            .Select(z => (z.Citace, z.Nazev))];
    }

    /// <summary>Číslo a rok předpisu jako jméno složky, například 262-2006.</summary>
    public static string Slozka(string citace) => citace.Split(' ')[0].Replace('/', '-');

    public static JsonObject Zaznam(string citace, string nazev, DateOnly den) => new()
    {
        ["slozka"] = Slozka(citace),
        ["predpis"] = citace,
        ["nazev"] = nazev,
        ["vrstva"] = "Zákony",
        ["zneni_k"] = den.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
        ["modul"] = "Zakon" + Slozka(citace).Replace('-', '_'),
        ["formalizovat"] = true,
        ["revize"] = "ceka",
        ["revize_detail"] = "potvrzené nálezy projde člověk",
        ["zverejneni"] = "ceka",
        ["zverejneni_detail"] = "po kontrole nálezů druhým modelem",
    };

    /// <summary>fronta &lt;data&gt; &lt;zakony.json&gt; &lt;složka formalizace&gt; &lt;kolik&gt;: doplní čekající předpisy do daného počtu i s textem.</summary>
    public static int Spust(string data, string zakonySoubor, string koren, int kolik)
    {
        var soubor = Path.Combine(koren, "predpisy.json");
        var predpisy = JsonNode.Parse(File.ReadAllText(soubor))!.AsArray();
        var poradi = JsonNode.Parse(File.ReadAllText(Path.Combine(koren, "fronta.json")))!["poradi"]!.AsArray().Select(x => S(x)!);
        var den = DateOnly.FromDateTime(DateTime.Today);
        var chybi = kolik - predpisy.Count(p => Ceka(p!));
        if (chybi <= 0) return 0;
        foreach (var (citace, nazev) in Dalsi(predpisy, JsonNode.Parse(File.ReadAllText(zakonySoubor))!.AsArray(), poradi))
        {
            if (chybi == 0) break;
            var text = Path.Combine(koren, Slozka(citace), "text.tsv");
            var kod = Text.Spust(data, citace, den, text);
            var kusu = kod == 0 ? Formalizace.Kusy(File.ReadLines(text), 7000, new HashSet<string>()).Count : 0;
            var zaznam = Zaznam(citace, nazev, den);
            if (kusu == 0)
            {
                // Zákon bez použitelného textu zůstane zapsaný, aby se k němu fronta nevracela, ale nepřevádí se.
                zaznam["formalizovat"] = false;
                zaznam["poznamka"] = "text se nepodařilo rozdělit na kusy";
                if (File.Exists(text)) File.Delete(text);
                if (Directory.Exists(Path.GetDirectoryName(text)) && !Directory.EnumerateFileSystemEntries(Path.GetDirectoryName(text)!).Any()) Directory.Delete(Path.GetDirectoryName(text)!);
            }
            else chybi--;
            predpisy.Add(zaznam);
            // Zápis přes dočasný soubor, aby ho živý stav webu nikdy nečetl napůl hotový.
            File.WriteAllText(soubor + ".tmp", predpisy.ToJsonString(new JsonSerializerOptions { WriteIndented = true, Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping }) + "\n");
            File.Move(soubor + ".tmp", soubor, overwrite: true);
            Console.WriteLine($"Fronta: přidán {citace} {nazev}, kusů {kusu}");
        }
        if (chybi > 0) Console.WriteLine("Fronta: další zákony k převodu nejsou.");
        return 0;
    }
}
