using System.Globalization;
using System.Text.Json.Nodes;

namespace PravoLean;

/// <summary>Vypíše text jednoho předpisu ve znění účinném k danému dni po ustanoveních, jako podklad pro formalizaci.</summary>
public static class Text
{
    /// <summary>Řádek výstupu: kotva ustanovení, tabulátor, text bez značek a zalomení.</summary>
    public static string Radek(string kotva, string text) =>
        kotva + "\t" + string.Join(' ', text.Split((char[])['\n', '\r', '\t'], StringSplitOptions.RemoveEmptyEntries)).Trim();

    /// <summary>Kotva řádku: u paragrafů a článků tvar e-Sbírky, u dokumentů bez nich (nález) cesta pod normou, například cast_1-bod_3. Text nad prvním členěním je „uvod".</summary>
    public static string Kotva(string iri)
    {
        if (Pravidla.Kotva(iri) is { } k) return k;
        var i = iri.IndexOf("/dokument/", StringComparison.Ordinal);
        if (i < 0) return iri;
        var casti = iri[(i + "/dokument/".Length)..].Split('/').Skip(1).Where(c => c.Length > 0 && !c.StartsWith("frag_")).ToArray();
        return casti.Length == 0 ? "uvod" : string.Join("-", casti);
    }

    /// <summary>Uzly, které patří do textu předpisu: norma, a když norma nemá paragrafy ani články (smlouva vyhlášená sdělením, Listina), články z příloh.</summary>
    public static List<string> Uzly(IEnumerable<string> iri)
    {
        var vse = iri.ToList();
        var norma = vse.Where(x => x.Contains("/dokument/norma/")).ToList();
        if (norma.Any(x => Pravidla.Kotva(x) is not null)) return norma;
        return [.. norma, .. vse.Where(x => x.Contains("/dokument/prilohy/") && Pravidla.Kotva(x) is not null)];
    }

    public static int Spust(string data, string citace, DateOnly den, string vystup)
    {
        long? dokument = UcinnaZneni(data, new HashSet<string> { citace }, den).TryGetValue(citace, out var ucinne) ? ucinne : null;
        if (dokument is not { } doc) { Console.Error.WriteLine($"Znění {citace} k {den} nenalezeno."); return 1; }

        var hledane = "\"znění-dokument-id\" : " + doc.ToString(CultureInfo.InvariantCulture);
        var uzly = new List<(string Hex, string Kotva, long Fragment)>();
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "003PravniAktZneniFragment.json.gz"), "struktura",
                     r => r.StartsWith("  " + hledane, StringComparison.Ordinal)))
        {
            if (p.Long("znění-dokument-id") != doc) continue;
            var iri = p.Str("iri")!;
            if (!iri.Contains("/dokument/norma/") && !iri.Contains("/dokument/prilohy/")) continue;
            if (p.Long("fragment-id", odsazeni: 4) is not { } fid) continue;
            uzly.Add((p.Str("znění-fragment-hierarchie-hex") ?? "", iri, fid));
        }
        var vybrane = Uzly(uzly.Select(u => u.Kotva)).ToHashSet();
        uzly = [.. uzly.Where(u => vybrane.Contains(u.Kotva)).Select(u => (u.Hex, Kotva(u.Kotva), u.Fragment))];
        var potrebne = uzly.Select(u => u.Fragment).ToHashSet();
        var texty = new Dictionary<long, string>();
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "004PravniAktFragment.json.gz"), "texty"))
            if (p.Long("fragment-id") is { } f && potrebne.Contains(f))
                texty[f] = Zpracovani.BezZnacek(p.Str("fragment-text"));

        Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(vystup))!);
        File.WriteAllLines(vystup, uzly.OrderBy(u => u.Hex, StringComparer.Ordinal)
            .Where(u => texty.TryGetValue(u.Fragment, out var t) && t.Length > 0)
            .Select(u => Radek(u.Kotva, texty[u.Fragment])));
        DnesniZneni.Zapis(vystup, citace, doc, Den(den));
        Console.WriteLine($"{citace}: {uzly.Count} uzlů, zapsáno do {vystup}");
        return 0;
    }

    static string Den(DateOnly den) => den.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);

    /// <summary>Znění každého z předpisů účinné k danému dni, podle stejného pravidla jako denní kontrola.</summary>
    static Dictionary<string, long> UcinnaZneni(string data, IReadOnlySet<string> citace, DateOnly den) =>
        Ucinna(data, citace, den).ToDictionary(u => u.Key, u => u.Value.Dokument);

    /// <summary>Adresa dnes účinného znění předpisů v e-Sbírce, například /sb/2012/89/2026-01-01.</summary>
    public static Dictionary<string, string> UcinnaZneniAktu(string data, IReadOnlySet<string> citace, DateOnly den) =>
        Ucinna(data, citace, den).ToDictionary(u => u.Key, u => u.Value.Adresa);

    static Dictionary<string, (long Dokument, string Adresa)> Ucinna(string data, IReadOnlySet<string> citace, DateOnly den)
    {
        var adresy = new Dictionary<long, string>();
        var zneni = new Dictionary<string, List<Zneni>>();
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "001PravniAktZneni.json.gz"), "znění",
                     r => Zakony.HodnotaRadku(r, "akt-citace") is { } c && citace.Contains(c)))
        {
            if (p.Str("akt-citace") is not { } c || !citace.Contains(c) || p.Long("znění-dokument-id") is not { } doc) continue;
            adresy[doc] = (p.Str("iri") ?? "").Replace("esel-esb:eli/cz", "");
            (zneni.TryGetValue(c, out var l) ? l : zneni[c] = []).Add(new Zneni(doc, Zpracovani.Datum(p.Str("znění-datum-účinnosti-od")),
                Zpracovani.Datum(p.Str("znění-datum-účinnosti-do")), p.Str("znění-nikdy-nebyl-účinný") == "true", p.Str("cis-esb-stav-vyhlášení-aktu-položka") ?? ""));
        }
        return zneni.Select(z => (z.Key, Z: Pravidla.AktualniZneni(z.Value, den))).Where(x => x.Z is not null).ToDictionary(x => x.Key, x => (x.Z!.DokumentId, adresy[x.Z.DokumentId]));
    }

    /// <summary>platnost &lt;data&gt; &lt;složka formalizace&gt; &lt;den&gt;: zapíše, které znění převedených předpisů je dnes účinné.</summary>
    public static int Platnost(string data, string koren, DateOnly den)
    {
        var citace = Zarazeni.PrevedenePredpisy(koren).ToHashSet();
        var ucinna = UcinnaZneni(data, citace, den);
        File.WriteAllText(Path.Combine(koren, DnesniZneni.SouborPlatnosti), new JsonObject
        {
            ["den"] = Den(den),
            ["predpisy"] = new JsonObject(ucinna.OrderBy(u => u.Key, StringComparer.Ordinal).Select(u => KeyValuePair.Create(u.Key, (JsonNode?)u.Value))),
        }.ToJsonString());
        Console.WriteLine($"Platnost: účinné znění má {ucinna.Count} z {citace.Count} převedených předpisů");
        return 0;
    }
}
