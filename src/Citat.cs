using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace PravoLean;

/// <summary>
/// Ověření citace programem, bez jazykového modelu: citovaný text musí doslova stát v uvedeném ustanovení dnes účinného znění
/// v e-Sbírce a odkaz musí vést přímo na ně. Neříká, jestli je výklad nálezu správný.
/// </summary>
public static partial class Citat
{
    /// <summary>Kratší citace by seděla skoro kdekoli.</summary>
    const int NejmenePismen = 15;

    public sealed record Zdroj(string Zneni, string? Kotva);

    /// <summary>Uzel e-Sbírky: kotva a jeho text.</summary>
    public sealed record Uzel(string? Kotva, string Text);

    [GeneratedRegex(@"^https://e-sbirka\.gov\.cz(/[a-z0-9]+/\d{4}/n?\d+/\d{4}-\d{2}-\d{2})(?:#(\S+))?$")]
    private static partial Regex OdkazRe();

    [GeneratedRegex(@"\s+|[\u200B\u00AD\uFEFF]")]
    private static partial Regex MezeryRe();

    [GeneratedRegex(@"^\d+/\d{4}")]
    private static partial Regex CisloRe();

    /// <summary>Rozebere přímý odkaz do e-Sbírky na znění a kotvu. Odkaz bez data znění nebo mimo e-Sbírku je null.</summary>
    public static Zdroj? Odkaz(string? url) => url is not null && OdkazRe().Match(url) is { Success: true } m
        ? new(m.Groups[1].Value, m.Groups[2].Success ? m.Groups[2].Value : null) : null;

    static string Bez(string s) => MezeryRe().Replace(s, "");

    /// <summary>Stojí citace v textu doslova? Mezery se neporovnávají a výpustka smí být jen na začátku a na konci.</summary>
    public static bool Obsahuje(string text, string? citace)
    {
        var c = Bez((citace ?? "").Trim().Trim('…'));
        return c.Length > 0 && (c.Length >= NejmenePismen || c == Bez(text)) && Bez(text).Contains(c, StringComparison.Ordinal);
    }

    /// <summary>Je v textu číslo předpisu, například 100/1988? Delší číslo (2100/1988) se nepočítá.</summary>
    public static bool UvadiPredpis(string text, string citace) =>
        CisloRe().Match(citace) is { Success: true } m && Regex.IsMatch(text, @"(?<!\d)" + Regex.Escape(m.Value) + @"(?!\d)");

    /// <summary>
    /// Co na citaci nálezu nesedí. Prázdný seznam znamená, že odkaz vede do dnes účinného znění, ustanovení v něm je a citovaný text v něm
    /// doslova stojí. Nález bez textu (dvakrát stejné označení ustanovení) potřebuje aspoň existující ustanovení.
    /// </summary>
    public static List<string> Chyby(string? url, string? citace, string? ucinneZneni, IReadOnlyList<Uzel> uzly)
    {
        if (Odkaz(url) is not { } o) return ["odkaz nevede přímo do konkrétního znění v e-Sbírce"];
        if (ucinneZneni != o.Zneni) return [$"odkaz vede na znění {o.Zneni}, dnes účinné je {ucinneZneni ?? "žádné"}"];
        IReadOnlyList<Uzel> mista = o.Kotva is null ? uzly : [.. uzly.Where(u => u.Kotva == o.Kotva)];
        if (mista.Count == 0) return [$"ustanovení {o.Kotva} v dnešním znění není"];
        if (string.IsNullOrWhiteSpace(citace)) return o.Kotva is null ? ["nález nemá citaci ani ustanovení"] : [];
        return mista.Any(u => Obsahuje(u.Text, citace)) ? [] : ["citovaný text v uvedeném ustanovení doslova není"];
    }

    /// <summary>
    /// Chyby citací nálezu z převodu do logiky. Každé ustanovení nálezu musí mít citaci a ta musí doslova stát v řádku textu předpisu
    /// se stejnou kotvou. Řádky jsou „kotva, tabulátor, text“.
    /// </summary>
    public static List<string> ChybyNalezu(JsonNode nalez, IEnumerable<string> radky)
    {
        var text = radky.Select(r => r.Split('\t', 2)).Where(p => p.Length == 2).ToLookup(p => p[0], p => p[1]);
        var citace = (nalez["citace"] as JsonArray ?? []).OfType<JsonObject>().Select(c => (Kotva: Str(c["kotva"]), Text: Str(c["text"]))).ToList();
        if (citace.Count == 0) return ["nález nemá žádnou citaci"];
        var chyby = (nalez["ustanoveni"] as JsonArray ?? []).Select(Str).Where(u => citace.All(c => c.Kotva != u)).Select(u => $"chybí doslovná citace ustanovení {u}").ToList();
        chyby.AddRange(citace.Where(c => !text[c.Kotva].Any(t => Obsahuje(t, c.Text))).Select(c => $"citace v ustanovení {c.Kotva} doslova není: „{c.Text}“"));
        return chyby;
    }

    /// <summary>
    /// Kotva každého uzlu podle adres e-Sbírky. Uzel bez vlastní adresy (úvodní věta, volný odstavec) patří k nejbližšímu nadřazenému
    /// ustanovení. Null znamená text mimo ustanovení, na který vede jen odkaz na celý předpis.
    /// </summary>
    public static Dictionary<string, string?> Kotvy(IEnumerable<(string Iri, string? Url)> uzly)
    {
        var url = uzly.GroupBy(u => u.Iri).ToDictionary(g => g.Key, g => g.First().Url);
        string? Najdi(string iri)
        {
            for (var i = iri; i.Length > 0; i = i[..Math.Max(0, i.LastIndexOf('/'))])
                if (url.GetValueOrDefault(i)?.Split('#', 2) is [_, var kotva]) return kotva;
            return null;
        }
        return url.Keys.ToDictionary(i => i, Najdi);
    }

    static string Str(JsonNode? n) => n is JsonValue v && v.TryGetValue<string>(out var s) ? s : "";

    /// <summary>
    /// citace &lt;data&gt; &lt;YYYY-MM-DD&gt; &lt;nalezy.json&gt;: ke každému nálezu zapíše citace_chyby (prázdné = citace sedí)
    /// a cil_v_textu (stojí v citovaném ustanovení číslo předpisu, na který nález míří). Nález s chybou souhrn na web nepustí.
    /// </summary>
    public static int Spust(string data, DateOnly den, string soubor)
    {
        var doc = JsonNode.Parse(File.ReadAllText(soubor))!;
        var nalezy = doc["nalezy"]!.AsArray().Select(n => n!).ToList();
        var ucinna = Text.UcinnaZneniAktu(data, nalezy.Select(n => Str(n["zdroj"]?["citace"])).ToHashSet(), den);
        var zneni = nalezy.Select(n => Odkaz(Str(n["zdroj"]?["url"]))?.Zneni).OfType<string>().ToHashSet();

        const string pole = "  \"iri\" : \"esel-esb:eli/cz";
        const string id = "  \"fragment-id\" : ";
        // Adresa znění je v iri před částí /dokument.
        static string ZneniIri(string iri) => iri.IndexOf("/dokument", StringComparison.Ordinal) is > 0 and var i ? iri[..i] : iri;
        var radky = new List<(string Iri, string? Url, long Fragment)>();
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "003PravniAktZneniFragment.json.gz"), "struktura",
                     r => r.StartsWith(pole, StringComparison.Ordinal) && zneni.Contains(ZneniIri(r[pole.Length..]))))
            if (p.Str("iri") is { } iri && p.Long("fragment-id", 4) is { } f) radky.Add((iri.Replace("esel-esb:eli/cz", ""), p.Str("znění-fragment-url"), f));
        var kotvy = Kotvy(radky.Select(r => (r.Iri, r.Url)));
        var uzly = radky.Select(r => (Kde: new Zdroj(ZneniIri(r.Iri), kotvy[r.Iri]), r.Fragment)).ToList();

        var potrebne = uzly.Select(u => u.Fragment).ToHashSet();
        var texty = new Dictionary<long, string>();
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "004PravniAktFragment.json.gz"), "texty",
                     r => r.StartsWith(id, StringComparison.Ordinal) && long.TryParse(r[id.Length..].TrimEnd(',', ' '), out var f) && potrebne.Contains(f)))
            if (p.Long("fragment-id") is { } f) texty[f] = Zpracovani.BezZnacek(p.Str("fragment-text"));

        var podleZneni = uzly.ToLookup(u => u.Kde.Zneni, u => new Uzel(u.Kde.Kotva, texty.GetValueOrDefault(u.Fragment, "")));
        var spatne = 0;
        foreach (var n in nalezy)
        {
            var url = Str(n["zdroj"]?["url"]);
            var zdroj = Odkaz(url);
            List<Uzel> misto = zdroj is null ? [] : [.. podleZneni[zdroj.Zneni]];
            var chyby = Chyby(url, Str(n["zdroj"]?["text"]), ucinna.GetValueOrDefault(Str(n["zdroj"]?["citace"])), misto);
            n["citace_chyby"] = new JsonArray([.. chyby.Select(c => (JsonNode)c)]);
            if (Str(n["cil"]?["citace"]) is { Length: > 0 } cil) n["cil_v_textu"] = misto.Any(u => (zdroj!.Kotva is null || u.Kotva == zdroj.Kotva) && UvadiPredpis(u.Text, cil));
            if (chyby.Count > 0) { spatne++; Console.WriteLine($"  {Str(n["id"])} {url}: {string.Join(", ", chyby)}"); }
        }
        File.WriteAllText(soubor, doc.ToJsonString(new JsonSerializerOptions { WriteIndented = true, Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
        Console.WriteLine($"Citace: ověřeno {nalezy.Count}, nesedí {spatne}, číslo cíle přímo v textu má {nalezy.Count(n => n["cil_v_textu"]?.GetValue<bool>() == true)}");
        return 0;
    }
}
