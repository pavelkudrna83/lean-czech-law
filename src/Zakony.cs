// Seznam platných zákonů bez novel s oblastmi práva podle věcného rejstříku e-Sbírky (CzechVOC) pro web.
// Oblast je kořen rejstříku (Správní právo, Finance…), podoblast jeho první úroveň (Správní řízení, Daně…).
//   dotnet run src/pravo.cs -- zakony <data> <zakony.json>
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace PravoLean;

public static partial class Zakony
{
    public sealed record OblastPrava(string Oblast, string Podoblast);
    public sealed record Zakon(string Citace, string Nazev, IReadOnlyList<OblastPrava> Oblasti);

    /// <summary>Věcný rejstřík e-Sbírky: preferovaný název každého pojmu a jeho nadřazené pojmy.</summary>
    public static (Dictionary<string, string> Nazvy, Dictionary<string, IReadOnlyList<string>> Rodice) Rejstrik(string data)
    {
        var terminy = new Dictionary<string, string>();
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "032CzechVOCTermin.json.gz"), "termíny rejstříku"))
            if (p.Str("termín-je-preferovaný") == "true" && p.Str("iri") is { } iri && p.Str("termín-název") is { } nazev) terminy[iri] = nazev;

        var nazvy = new Dictionary<string, string>();
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "030CzechVOCKoncept.json.gz"), "pojmy rejstříku"))
        {
            var j = p.Json();
            var iri = j["iri"]?.GetValue<string>();
            var nazev = j["cvs-termín"]?.AsArray().Select(t => t?["iri"]?.GetValue<string>()).Select(t => t is null ? null : terminy.GetValueOrDefault(t)).FirstOrDefault(t => t is not null);
            if (iri is not null && nazev is not null) nazvy[iri] = nazev;
        }

        var rodice = new Dictionary<string, List<string>>();
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "034CzechVOCVazbaHierarchie.json.gz"), "hierarchie rejstříku"))
        {
            var j = p.Json();
            if (j["vazba-hierarchie-potomek"]?["iri"]?.GetValue<string>() is { } potomek && j["vazba-hierarchie-předek"]?["iri"]?.GetValue<string>() is { } predek)
                (rodice.TryGetValue(potomek, out var l) ? l : rodice[potomek] = []).Add(predek);
        }
        return (nazvy, rodice.ToDictionary(k => k.Key, k => (IReadOnlyList<string>)k.Value));
    }

    public static int Spust(string data, string vystup)
    {
        var (nazvy, rodice) = Rejstrik(data);

        var metadata = Zpracovani.Polozky(Path.Combine(data, "006PravniAktMetadata.json.gz"), "metadata zákonů",
            r => r.Contains("\"ZAKON\"", StringComparison.Ordinal)).Select(p => p.Json());
        var zakony = Sestav(metadata, nazvy, rodice);

        var json = new JsonArray([.. zakony.Select(z => (JsonNode)new JsonObject
        {
            ["citace"] = z.Citace,
            ["nazev"] = z.Nazev,
            ["oblasti"] = new JsonArray([.. z.Oblasti.Select(o => (JsonNode)new JsonObject { ["oblast"] = o.Oblast, ["podoblast"] = o.Podoblast })]),
        })]);
        Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(vystup))!);
        File.WriteAllText(vystup, json.ToJsonString(new JsonSerializerOptions { WriteIndented = true, Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
        Console.WriteLine($"Zákonů {zakony.Count}, bez zařazení {zakony.Count(z => z.Oblasti.Count == 0)}, pojmů rejstříku {nazvy.Count} → {vystup}");
        return 0;
    }


    /// <summary>Délka textu ustanovení bez zdvojených mezer a zalomení, stejně jako ji píše text.tsv.</summary>
    public static int Delka(string text) => string.Join(' ', text.Split((char[])[' ', '\n', '\r', '\t'], StringSplitOptions.RemoveEmptyEntries)).Length;

    /// <summary>Velikost zákona: počet ustanovení s textem a jejich znaky.</summary>
    public static (int Ustanoveni, long Znaku) Velikost(IEnumerable<long> fragmenty, IReadOnlyDictionary<long, string> texty)
    {
        int ustanoveni = 0;
        long znaku = 0;
        foreach (var f in fragmenty)
        {
            if (!texty.TryGetValue(f, out var t)) continue;
            var d = Delka(t);
            if (d == 0) continue;
            ustanoveni++;
            znaku += d;
        }
        return (ustanoveni, znaku);
    }

    /// <summary>Dokument znění účinného k danému dni. Budoucí ani zrušená znění se nepočítají.</summary>
    public static long? UcinneZneni(IEnumerable<(long Dokument, DateOnly Od, DateOnly? Do)> zneni, DateOnly den) =>
        zneni.Where(z => z.Od <= den && (z.Do is null || z.Do >= den)).OrderByDescending(z => z.Od).Select(z => (long?)z.Dokument).FirstOrDefault();

    /// <summary>Hodnota pole nejvyšší úrovně položky dumpu z jednoho řádku, bez uvozovek. Jiné pole nebo vnořené pole vrací null.</summary>
    public static string? HodnotaRadku(string radek, string klic)
    {
        var zacatek = "  \"" + klic + "\" : ";
        if (!radek.StartsWith(zacatek, StringComparison.Ordinal)) return null;
        return radek[zacatek.Length..].TrimEnd(',').Trim('"');
    }

    /// <summary>
    /// velikosti &lt;data&gt; &lt;zakony.json&gt;: ke každému zákonu doplní počet ustanovení a znaků účinného znění.
    /// Podle velikosti se odhaduje, kolik času zabere převést zbylé zákony do logiky.
    /// </summary>
    public static int Velikosti(string data, string zakonySoubor)
    {
        var zakony = JsonNode.Parse(File.ReadAllText(zakonySoubor))!.AsArray();
        var citace = zakony.Select(z => z!["citace"]!.GetValue<string>()).ToHashSet();
        var den = DateOnly.FromDateTime(DateTime.Today);

        var zneni = new Dictionary<string, List<(long, DateOnly, DateOnly?)>>();
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "001PravniAktZneni.json.gz"), "znění zákonů",
                     r => HodnotaRadku(r, "akt-citace") is { } c && citace.Contains(c)))
            if (p.Str("akt-citace") is { } c && p.Long("znění-dokument-id") is { } d && Zpracovani.Datum(p.Str("znění-datum-účinnosti-od")) is { } od)
                (zneni.TryGetValue(c, out var l) ? l : zneni[c] = []).Add((d, od, Zpracovani.Datum(p.Str("znění-datum-účinnosti-do"))));
        var dokumenty = zneni.Select(z => (citace: z.Key, dokument: UcinneZneni(z.Value, den)))
            .Where(x => x.dokument is not null).ToDictionary(x => x.dokument!.Value, x => x.citace);

        var fragmenty = new Dictionary<long, List<long>>();
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "003PravniAktZneniFragment.json.gz"), "struktura zákonů",
                     r => HodnotaRadku(r, "znění-dokument-id") is { } d && long.TryParse(d, out var id) && dokumenty.ContainsKey(id)))
        {
            if (p.Long("znění-dokument-id") is not { } d || !(p.Str("iri") ?? "").Contains("/dokument/norma/")) continue;
            if (p.Long("fragment-id", odsazeni: 4) is { } f) (fragmenty.TryGetValue(d, out var l) ? l : fragmenty[d] = []).Add(f);
        }
        var potrebne = fragmenty.Values.SelectMany(f => f).ToHashSet();
        var texty = new Dictionary<long, string>();
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "004PravniAktFragment.json.gz"), "texty zákonů",
                     r => HodnotaRadku(r, "fragment-id") is { } f && long.TryParse(f, out var id) && potrebne.Contains(id)))
            if (p.Long("fragment-id") is { } f) texty[f] = Zpracovani.BezZnacek(p.Str("fragment-text"));

        var velikosti = fragmenty.ToDictionary(f => dokumenty[f.Key], f => Velikost(f.Value, texty));
        foreach (var z in zakony.OfType<JsonObject>())
            if (velikosti.TryGetValue(z["citace"]!.GetValue<string>(), out var v))
            {
                z["ustanoveni"] = v.Ustanoveni;
                z["znaku"] = v.Znaku;
            }
        File.WriteAllText(zakonySoubor, zakony.ToJsonString(new JsonSerializerOptions { WriteIndented = true, Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
        Console.WriteLine($"Velikost zjištěna u {velikosti.Count} z {zakony.Count} zákonů, celkem {velikosti.Values.Sum(v => v.Znaku):N0} znaků → {zakonySoubor}");
        return 0;
    }
    /// <summary>Platné zákony bez novel. Ze záznamů metadat jednoho aktu platí ten s nejvyšším metadata-id.</summary>
    public static List<Zakon> Sestav(IEnumerable<JsonNode> metadata, IReadOnlyDictionary<string, string> nazvy, IReadOnlyDictionary<string, IReadOnlyList<string>> rodice)
    {
        var posledni = new Dictionary<string, JsonNode>();
        foreach (var m in metadata)
        {
            var iri = m["akt-iri"]?.GetValue<string>();
            if (iri is null) continue;
            if (!posledni.TryGetValue(iri, out var drivejsi) || Id(m) > Id(drivejsi)) posledni[iri] = m;
        }
        return [.. posledni.Values
            .Where(m => Str(m, "cis-esb-podtyp-právní-akt-položka") == "ZAKON" && Str(m, "metadata-datum-zrušení") is null && Str(m, "metadata-datum-platnosti-do") is null)
            .Where(m => !JeNovela(Str(m, "metadata-název") ?? ""))
            .Select(m => new Zakon(Str(m, "metadata-citace") ?? "", Zobrazeny(Str(m, "metadata-název") ?? "", Str(m, "metadata-název-zkrácený")),
                Oblasti(m["metadata-oblast-úpravy"]?.AsArray().Select(o => o?["iri"]?.GetValue<string>()).OfType<string>() ?? [], nazvy, rodice)))
            .Where(z => z.Citace.Length > 0)
            .OrderBy(z => z.Citace, StringComparer.Ordinal)];

        static long Id(JsonNode m) => m["metadata-id"]?.GetValue<long>() ?? 0;
        static string? Str(JsonNode m, string klic) => m[klic] is JsonValue v && v.TryGetValue<string>(out var s) ? s : null;
    }

    /// <summary>Názvy na cestě od kořene rejstříku k pojmu. Pojem bez názvu se vynechá, kruh v hierarchii cestu ukončí.</summary>
    public static List<string> Cesta(string pojem, IReadOnlyDictionary<string, string> nazvy, IReadOnlyDictionary<string, IReadOnlyList<string>> rodice)
    {
        var cesta = new List<string> { pojem };
        while (cesta.Count < 50 && rodice.TryGetValue(cesta[^1], out var r) && r.Count > 0 && !cesta.Contains(r[0])) cesta.Add(r[0]);
        cesta.Reverse();
        return [.. cesta.Select(c => nazvy.GetValueOrDefault(c)).OfType<string>()];
    }

    /// <summary>Oblast a podoblast každého pojmu: kořen rejstříku a jeho první úroveň na cestě k pojmu.</summary>
    public static List<OblastPrava> Oblasti(IEnumerable<string> pojmy, IReadOnlyDictionary<string, string> nazvy, IReadOnlyDictionary<string, IReadOnlyList<string>> rodice)
    {
        var vysledek = new List<OblastPrava>();
        foreach (var pojem in pojmy)
        {
            var cesta = new List<string> { pojem };
            while (cesta.Count < 50 && rodice.TryGetValue(cesta[^1], out var r) && r.Count > 0 && !cesta.Contains(r[0])) cesta.Add(r[0]);
            cesta.Reverse();
            if (!nazvy.TryGetValue(cesta[0], out var oblast)) continue;
            var podoblast = cesta.Count > 1 && nazvy.TryGetValue(cesta[1], out var p) ? p : oblast;
            var o = new OblastPrava(oblast, podoblast);
            if (!vysledek.Contains(o)) vysledek.Add(o);
        }
        return vysledek;
    }

    /// <summary>Novela nebo změnový zákon, který jen mění jiné zákony. Pro občana v přehledu šum.</summary>
    public static bool JeNovela(string nazev) => NovelaRe().IsMatch(nazev);

    /// <summary>Název pro čtenáře: zkrácený, bez připojených novel a „ve znění“, s velkým písmenem.</summary>
    public static string Zobrazeny(string nazev, string? zkraceny)
    {
        var s = (zkraceny ?? nazev).Trim();
        if (BezSlovaZakonRe().Match(s) is { Success: true } m) s = m.Groups[1].Value;
        s = PripojenaNovelaRe().Replace(s, "");
        s = VeZneniRe().Replace(s, "");
        if (s.Length > 0) s = char.ToUpper(s[0]) + s[1..];
        return s.Length > 150 ? s[..147] + "…" : s;
    }

    [GeneratedRegex(@"(kterým|jímž|kterými) se (mění|doplňuj|zrušuj|ruší)|^Zákon o změně|^Zákon, kterým se|o změnách? (některých )?zákon", RegexOptions.IgnoreCase)]
    private static partial Regex NovelaRe();
    [GeneratedRegex(@"^Zákon\s+(?!o\s)(?!,)(\p{Ll}.*)$")]
    private static partial Regex BezSlovaZakonRe();
    [GeneratedRegex(@",? (a|kterým|jímž) (o změn|se mění|se doplňuj).*$")]
    private static partial Regex PripojenaNovelaRe();
    [GeneratedRegex(@",? ve znění .*$")]
    private static partial Regex VeZneniRe();
}
