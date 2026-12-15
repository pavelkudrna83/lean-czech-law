using System.Globalization;

namespace PravoLean;

/// <summary>Vypíše text jednoho předpisu ve znění účinném k danému dni po ustanoveních, jako podklad pro formalizaci.</summary>
public static class Text
{
    /// <summary>Řádek výstupu: kotva ustanovení, tabulátor, text bez značek a zalomení.</summary>
    public static string Radek(string kotva, string text) =>
        kotva + "\t" + string.Join(' ', text.Split((char[])['\n', '\r', '\t'], StringSplitOptions.RemoveEmptyEntries)).Trim();

    public static int Spust(string data, string citace, DateOnly den, string vystup)
    {
        long? dokument = null;
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "001PravniAktZneni.json.gz"), "znění",
                     r => r.Contains("\"akt-citace\" : \"" + citace + "\"")))
        {
            if (p.Str("akt-citace") != citace) continue;
            var od = Zpracovani.Datum(p.Str("znění-datum-účinnosti-od"));
            var doKdy = Zpracovani.Datum(p.Str("znění-datum-účinnosti-do"));
            if (od is { } o && o <= den && (doKdy is null || doKdy >= den)) dokument = p.Long("znění-dokument-id");
        }
        if (dokument is not { } doc) { Console.Error.WriteLine($"Znění {citace} k {den} nenalezeno."); return 1; }

        var hledane = "\"znění-dokument-id\" : " + doc.ToString(CultureInfo.InvariantCulture);
        var uzly = new List<(string Hex, string Kotva, long Fragment)>();
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "003PravniAktZneniFragment.json.gz"), "struktura",
                     r => r.StartsWith("  " + hledane, StringComparison.Ordinal)))
        {
            if (p.Long("znění-dokument-id") != doc) continue;
            var iri = p.Str("iri")!;
            if (!iri.Contains("/dokument/norma/")) continue;
            if (p.Long("fragment-id", odsazeni: 4) is not { } fid) continue;
            uzly.Add((p.Str("znění-fragment-hierarchie-hex") ?? "", Pravidla.Kotva(iri) ?? iri, fid));
        }
        var potrebne = uzly.Select(u => u.Fragment).ToHashSet();
        var texty = new Dictionary<long, string>();
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "004PravniAktFragment.json.gz"), "texty"))
            if (p.Long("fragment-id") is { } f && potrebne.Contains(f))
                texty[f] = Zpracovani.BezZnacek(p.Str("fragment-text"));

        Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(vystup))!);
        File.WriteAllLines(vystup, uzly.OrderBy(u => u.Hex, StringComparer.Ordinal)
            .Where(u => texty.TryGetValue(u.Fragment, out var t) && t.Length > 0)
            .Select(u => Radek(u.Kotva, texty[u.Fragment])));
        Console.WriteLine($"{citace}: {uzly.Count} uzlů, zapsáno do {vystup}");
        return 0;
    }
}
