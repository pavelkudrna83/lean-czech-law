// Kontrola hotových nálezů přímo proti dumpům e-Sbírky. Nepoužívá mezivýsledky kontroly ani jazykový model: znovu najde znění, ze kterého
// nález cituje, a ověří, že dnes platí, že citovaný text i číslo cíle v něm stojí a že datum zrušení cíle souhlasí s metadaty.
// Nález s vadou se nezveřejní (src/Skupiny.cs).
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace PravoLean;

public static partial class Zdroj
{
    /// <summary>Co o jednom nálezu říkají surová data.</summary>
    public record Data((DateOnly? Od, DateOnly? Do)? Zneni, DateOnly? ZruseniZdroje, DateOnly? ZruseniCile, IReadOnlyList<string> Texty);

    static string S(JsonNode? n) => n is JsonValue v && v.TryGetValue<string>(out var s) ? s : "";

    static string Cisty(string s) => Regex.Replace(s, @"\s+", " ").Trim();

    static List<string> Kmeny(string s) => Regex.Matches(s.ToLowerInvariant(), @"\p{L}{4,}").Select(m => m.Value[..Math.Min(5, m.Value.Length)]).Distinct().ToList();

    /// <summary>Cituje předpis cíl jen názvem („podle zákona o jednotném environmentálním stanovisku“)? Citace musí stát v textu
    /// a nejméně 60 % jejích slov musí být v názvu cíle.</summary>
    static bool CitujeNazvem(List<string> texty, string citace, string nazev)
    {
        var slova = Kmeny(citace);
        if (slova.Count < 2 || !texty.Any(t => t.Contains(Cisty(citace), StringComparison.Ordinal))) return false;
        return slova.Intersect(Kmeny(nazev)).Count() >= 0.6 * slova.Count;
    }

    /// <summary>Nesoulady nálezu se surovými daty. Prázdný seznam znamená, že nález se zdrojem souhlasí.</summary>
    public static List<string> Vady(JsonNode n, Data d, DateOnly den)
    {
        var vady = new List<string>();
        if (d.Zneni is not { } z) vady.Add("znění předpisu v datech není");
        else if (z.Od > den || z.Do < den) vady.Add("znění předpisu dnes neplatí");
        if (d.ZruseniZdroje <= den) vady.Add("předpis s nálezem je zrušený");

        var texty = d.Texty.Select(Cisty).ToList();
        var uryvek = Cisty(S(n["zdroj"]?["text"]));
        uryvek = Regex.Replace(uryvek, @"^… | …$", "");
        if (uryvek.Length > 0 && !texty.Any(t => t.Contains(uryvek, StringComparison.Ordinal))) vady.Add("citovaný text ve znění není");

        if (S(n["cil"]?["citace"]) is { Length: > 0 } cil && S(n["kategorie"]) is not "duplicitni_ustanoveni")
        {
            var cislo = new Regex(@"(?<![\d/])" + Regex.Escape(cil.Replace(" Sb.", "")) + @"(?!\d)");
            if (!texty.Any(cislo.IsMatch) && !CitujeNazvem(texty, S(n["citace_v_textu"]), S(n["cil"]?["nazev"]))) vady.Add($"číslo {cil} v textu předpisu není");
            if (DateOnly.TryParse(S(n["zruseno"]?["kdy"]), out var kdy) && S(n["cil"]?["kotva"]).Length == 0 && d.ZruseniCile != kdy)
                vady.Add($"datum zrušení {cil} nesouhlasí s metadaty");
        }
        return vady;
    }

    /// zdroj <data> <YYYY-MM-DD> <nalezy.json>…
    public static int Spust(string data, DateOnly den, string[] soubory)
    {
        var dokumenty = soubory.Select(f => (Soubor: f, Doc: JsonNode.Parse(File.ReadAllText(f))!)).ToList();
        var nalezy = dokumenty.SelectMany(d => d.Doc["nalezy"]!.AsArray()).Select(n => n!).Where(Rozbor.KRozboru).ToList();
        var zneniNalezu = nalezy.Select(n => S(n["zdroj"]?["eli"])).ToHashSet();
        Console.WriteLine($"Nálezů ke kontrole proti zdroji: {nalezy.Count:N0}, znění: {zneniNalezu.Count:N0}");

        var platnost = new Dictionary<string, (DateOnly?, DateOnly?)>();
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "001PravniAktZneni.json.gz"), "znění"))
            if (Eli(p.Str("iri")) is { } e && zneniNalezu.Contains(e))
                platnost[e] = (Zpracovani.Datum(p.Str("znění-datum-účinnosti-od")), Zpracovani.Datum(p.Str("znění-datum-účinnosti-do")));

        var zruseni = new Dictionary<string, (long Id, DateOnly? Kdy)>();
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "006PravniAktMetadata.json.gz"), "metadata"))
            if (p.Str("metadata-citace") is { } c && (p.Long("metadata-id") ?? 0) is var id && (!zruseni.TryGetValue(c, out var s) || id > s.Id))
                zruseni[c] = (id, Zpracovani.Datum(p.Str("metadata-datum-zrušení")));

        var fragmenty = new Dictionary<long, List<string>>();
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "003PravniAktZneniFragment.json.gz"), "fragmenty znění",
                     r => r.StartsWith("  \"iri\" : ", StringComparison.Ordinal) && EliZneni(r) is { } e && zneniNalezu.Contains(e)))
        {
            if (p.Long("fragment-id", odsazeni: 4) is not { } fid || EliZneni(p.Str("iri") ?? "") is not { } e) continue;
            (fragmenty.TryGetValue(fid, out var l) ? l : fragmenty[fid] = []).Add(e);
        }
        var texty = zneniNalezu.ToDictionary(e => e, _ => new List<string>());
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "004PravniAktFragment.json.gz"), "texty fragmentů"))
            if (p.Long("fragment-id") is { } fid && fragmenty.TryGetValue(fid, out var kde) && p.Str("fragment-text") is { } t)
                foreach (var e in kde) texty[e].Add(Zpracovani.BezZnacek(t));

        var spatne = 0;
        foreach (var n in nalezy)
        {
            var e = S(n["zdroj"]?["eli"]);
            var vady = Vady(n, new Data(platnost.TryGetValue(e, out var pl) ? pl : null, zruseni.GetValueOrDefault(S(n["zdroj"]?["citace"])).Kdy,
                zruseni.GetValueOrDefault(S(n["cil"]?["citace"])).Kdy, texty[e]), den);
            n["zdroj_overen"] = new JsonObject { ["datum"] = den.ToString("yyyy-MM-dd"), ["vady"] = new JsonArray(vady.Select(v => (JsonNode)v).ToArray()) };
            if (vady.Count == 0) continue;
            spatne++;
            Console.WriteLine($"  NESEDÍ {S(n["id"])} {S(n["kategorie"])} {S(n["zdroj"]?["citace"])} {S(n["zdroj"]?["ustanoveni"])} → {S(n["cil"]?["citace"])}: {string.Join(", ", vady)}");
        }
        foreach (var (soubor, doc) in dokumenty)
        {
            var vlastni = doc["nalezy"]!.AsArray().Where(n => n!["zdroj_overen"] is not null).ToList();
            doc["zdroj_stav"] = new JsonObject
            {
                ["datum"] = den.ToString("yyyy-MM-dd"), ["zkontrolovano"] = vlastni.Count,
                ["nesedi"] = vlastni.Count(n => n!["zdroj_overen"]!["vady"]!.AsArray().Count > 0),
            };
            File.WriteAllText(soubor, doc.ToJsonString(new JsonSerializerOptions { WriteIndented = true, Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
        }
        Console.WriteLine($"Kontrola proti zdroji: {nalezy.Count} nálezů, nesedí {spatne}");
        return 0;
    }

    [GeneratedRegex(@"eli/cz/[a-z]+/\d+/n?\d+/\d{4}-\d\d-\d\d")]
    private static partial Regex EliRe();

    static string? EliZneni(string s) => EliRe().Match(s) is { Success: true } m ? "/" + m.Value : null;
    static string? Eli(string? iri) => iri is null ? null : EliZneni(iri);
}
