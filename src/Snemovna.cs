// Ke každému nálezu doplní návrhy zákonů, které Poslanecká sněmovna právě projednává a které mění předpis s nálezem.
// Zdroj: otevřená data sněmovních tisků (https://www.psp.cz/eknih/cdrom/opendata/tisky.zip), soubory .unl v cp1250.
// Projednávaný = vládní návrh nebo návrh zákona z aktuálního volebního období, jehož stav není KONEC ani Sbírka zákonů.
// Shoda je podle čísla předpisu v úplném názvu tisku, takže říká jen „mění se tento předpis“, ne „opraví se tato chyba“.
using System.Globalization;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace PravoLean;

public static class Snemovna
{
    record Tisk(long Id, int Druh, int Stav, int Cislo, long Obdobi, string Nazev, string UplnyNazev, DateOnly? Predlozeno);

    static IEnumerable<string[]> Unl(string soubor)
    {
        Encoding.RegisterProvider(CodePagesEncodingProvider.Instance);
        foreach (var r in File.ReadLines(soubor, Encoding.GetEncoding(1250))) yield return r.Split('|');
    }

    public static int Spust(string slozkaTisku, string nalezySoubor)
    {
        var typStavu = Unl(Path.Combine(slozkaTisku, "typ_stavu.unl")).ToDictionary(r => int.Parse(r[0]), r => r[1]);
        var stavNaTyp = Unl(Path.Combine(slozkaTisku, "stavy.unl")).ToDictionary(r => int.Parse(r[0]), r => int.Parse(r[1]));
        var tisky = Unl(Path.Combine(slozkaTisku, "tisky.unl")).Where(r => r.Length > 16).Select(r => new Tisk(
            long.Parse(r[0]), int.Parse(r[1]), int.TryParse(r[2], out var s) ? s : 0, int.TryParse(r[3], out var c) ? c : 0,
            long.TryParse(r[7], out var o) ? o : 0, r[10], r[15],
            DateOnly.TryParseExact(r[11], "dd.MM.yyyy", CultureInfo.InvariantCulture, DateTimeStyles.None, out var d) ? d : null)).ToList();

        // Aktuální volební období je to, ve kterém byl předložen nejnovější tisk.
        var obdobi = tisky.Where(t => t.Predlozeno is not null).MaxBy(t => t.Predlozeno)!.Obdobi;
        var cisloObdobi = 10; // pořadí volebního období PS v adresách psp.cz (2025 = 10)
        int TypStavu(Tisk t) => stavNaTyp.GetValueOrDefault(t.Stav, -1);
        var projednavane = tisky.Where(t => t.Obdobi == obdobi && t.Druh is 1 or 2 && TypStavu(t) is not (6 or 11 or -1)).ToList();

        var podleCitace = new Dictionary<string, List<Tisk>>();
        foreach (var t in projednavane)
            foreach (var cit in Pravidla.CitovanePredpisy(t.UplnyNazev))
                (podleCitace.TryGetValue(cit, out var l) ? l : podleCitace[cit] = []).Add(t);

        var doc = JsonNode.Parse(File.ReadAllText(nalezySoubor))!;
        int sTiskem = 0;
        foreach (var n in doc["nalezy"]!.AsArray())
        {
            var citace = n!["zdroj"]?["citace"]?.GetValue<string>();
            if (citace is null || !podleCitace.TryGetValue(citace, out var l)) { n.AsObject().Remove("snemovna"); continue; }
            sTiskem++;
            n["snemovna"] = new JsonArray(l.Select(t => (JsonNode)new JsonObject
            {
                ["tisk"] = t.Cislo,
                ["nazev"] = t.Nazev,
                ["uplny_nazev"] = t.UplnyNazev,
                ["stav"] = typStavu.GetValueOrDefault(TypStavu(t), ""),
                ["predlozeno"] = t.Predlozeno?.ToString("yyyy-MM-dd"),
                ["vladni"] = t.Druh == 1,
                ["url"] = $"https://www.psp.cz/sqw/historie.sqw?o={cisloObdobi}&t={t.Cislo}",
            }).ToArray());
        }
        doc["snemovna_stav"] = new JsonObject
        {
            ["datum_dat"] = File.GetLastWriteTime(Path.Combine(slozkaTisku, "tisky.unl")).ToString("yyyy-MM-dd"),
            ["projednavanych_navrhu"] = projednavane.Count,
            ["menenych_predpisu"] = podleCitace.Count,
            ["nalezu_s_navrhem"] = sTiskem,
        };
        File.WriteAllText(nalezySoubor, doc.ToJsonString(new JsonSerializerOptions { WriteIndented = true, Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
        Console.WriteLine($"Sněmovna: {projednavane.Count} projednávaných návrhů zákonů mění {podleCitace.Count} předpisů, nálezů v předpisech s návrhem: {sTiskem}");
        return 0;
    }
}
