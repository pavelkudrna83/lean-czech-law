// Zařadí předpisy s nálezem podle oboru, ministerstva a výboru Sněmovny pro filtry na webu.
//   dotnet run src/pravo.cs -- zarazeni <data> <prevodnik.json> <nalezy.json>…
// Obor je z věcného rejstříku e-Sbírky, ministerstvo ze schvalovatele předpisu, výbor z tisku ve Sněmovně. Co zdroj neříká,
// doplní převodník (zarazeni/prevodnik.json) a výsledek nese značku, že je jen orientační.
using System.IO.Compression;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace PravoLean;

public static class Zarazeni
{
    public sealed record Obor(string Klic, string Nazev, string Vybor, string Ministerstvo);
    public sealed record Ministerstvo(string Klic, string Nazev, string? Obor, string[] Vzory);
    public sealed record Vybor(string Klic, string Nazev, int[] Organy);
    public sealed record Rucne(string[]? Obory = null, string[]? Ministerstva = null);

    /// <summary><c>Rejstrik</c> překládá pojem rejstříku na obor. <c>RejstrikSlabe</c> jsou obecné pojmy (daně, správní orgány), které
    /// má skoro každý předpis, proto rozhodují jen tam, kde nic určitějšího není. <c>Predpisy</c> jsou ruční rozhodnutí.</summary>
    public sealed record Prevodnik(Obor[] Obory, Ministerstvo[] Ministerstva, Vybor[] Vybory,
        Dictionary<string, string> Rejstrik, Dictionary<string, string> RejstrikSlabe, Dictionary<string, Rucne> Predpisy);

    /// <summary>Zařazení předpisu. Příznak <c>…Orientacni</c> znamená, že údaj je z převodníku, ne z úředního zdroje.</summary>
    public sealed record Vysledek(IReadOnlyList<string> Obory, bool OboryOrientacni, IReadOnlyList<string> Ministerstva, bool MinisterstvaOrientacni,
        IReadOnlyList<string> Vybory, bool VyboryOrientacni);

    static readonly JsonSerializerOptions Cteni = new() { PropertyNamingPolicy = JsonNamingPolicy.SnakeCaseLower };
    static readonly JsonSerializerOptions Zapis = new() { WriteIndented = true, Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping };

    /// <summary>Načte převodník a ověří, že každý odkaz míří na existující klíč. Překlep v tabulce zastaví běh hned.</summary>
    public static Prevodnik Nacti(string json)
    {
        var p = JsonSerializer.Deserialize<Prevodnik>(json, Cteni)!;
        var obory = p.Obory.Select(o => o.Klic).ToHashSet();
        var ministerstva = p.Ministerstva.Select(m => m.Klic).ToHashSet();
        var vybory = p.Vybory.Select(v => v.Klic).ToHashSet();
        var chyby = p.Obory.Where(o => !vybory.Contains(o.Vybor)).Select(o => $"obor {o.Klic}: výbor {o.Vybor}")
            .Concat(p.Obory.Where(o => !ministerstva.Contains(o.Ministerstvo)).Select(o => $"obor {o.Klic}: ministerstvo {o.Ministerstvo}"))
            .Concat(p.Ministerstva.Where(m => m.Obor is not null && !obory.Contains(m.Obor)).Select(m => $"ministerstvo {m.Klic}: obor {m.Obor}"))
            .Concat(p.Rejstrik.Concat(p.RejstrikSlabe).Where(r => !obory.Contains(r.Value)).Select(r => $"rejstřík {r.Key}: obor {r.Value}"))
            .Concat(p.Predpisy.SelectMany(x => (x.Value.Obory ?? []).Where(o => !obory.Contains(o)).Select(o => $"předpis {x.Key}: obor {o}")))
            .Concat(p.Predpisy.SelectMany(x => (x.Value.Ministerstva ?? []).Where(m => !ministerstva.Contains(m)).Select(m => $"předpis {x.Key}: ministerstvo {m}")))
            .ToList();
        return chyby.Count == 0 ? p : throw new InvalidDataException("Převodník odkazuje na neznámý klíč: " + string.Join(", ", chyby));
    }

    /// <summary>Dnešní ministerstvo nebo úřad podle názvu schvalovatele, i historického. Vláda a Parlament nejsou gestor, vrací null.</summary>
    public static string? MinisterstvoPodleNazvu(string schvalovatel, Prevodnik p) =>
        p.Ministerstva.FirstOrDefault(m => m.Vzory.Any(v => schvalovatel.Contains(v, StringComparison.OrdinalIgnoreCase)))?.Klic;

    static List<string> OboryZRejstriku(IEnumerable<IReadOnlyList<string>> cesty, Dictionary<string, string> tabulka) =>
        [.. cesty.Select(c => c.Reverse().Select(n => tabulka.GetValueOrDefault(n)).FirstOrDefault(o => o is not null)).OfType<string>().Distinct()];

    /// <param name="cesty">Cesty pojmů předpisu v rejstříku od kořene.</param>
    /// <param name="organyTisku">Garanční výbory návrhů, které předpis právě mění (id orgánu Sněmovny).</param>
    public static Vysledek Zarad(string citace, IReadOnlyList<IReadOnlyList<string>> cesty, IEnumerable<string> schvalovatele, IEnumerable<int> organyTisku, Prevodnik p)
    {
        var rucne = p.Predpisy.GetValueOrDefault(citace);
        var ministerstva = schvalovatele.Select(s => MinisterstvoPodleNazvu(s, p)).OfType<string>().Distinct().ToList();
        var ministerstvaZeSbirky = ministerstva.Count > 0;
        if (!ministerstvaZeSbirky && rucne?.Ministerstva is { } rm) ministerstva = [.. rm];

        var obory = rucne?.Obory?.ToList() ?? OboryZRejstriku(cesty, p.Rejstrik);
        if (rucne?.Obory is null)
            obory = [.. ministerstva.Select(m => p.Ministerstva.First(x => x.Klic == m).Obor).OfType<string>().Concat(obory).Distinct()];
        if (obory.Count == 0) obory = OboryZRejstriku(cesty, p.RejstrikSlabe);

        if (ministerstva.Count == 0) ministerstva = [.. obory.Select(o => p.Obory.First(x => x.Klic == o).Ministerstvo).Distinct()];

        var vybory = organyTisku.Select(o => p.Vybory.FirstOrDefault(v => v.Organy.Contains(o))?.Klic).OfType<string>().Distinct().ToList();
        var vyborZTisku = vybory.Count > 0;
        if (!vyborZTisku) vybory = [.. obory.Select(o => p.Obory.First(x => x.Klic == o).Vybor).Distinct()];
        return new(obory, rucne?.Obory is not null, ministerstva, !ministerstvaZeSbirky, vybory, !vyborZTisku);
    }

    /// <summary>Číselník schvalovatelů e-Sbírky: iri → název. Na rozdíl od velkých sad je to běžné JSON bez pevného řádkování.</summary>
    public static Dictionary<string, string> Schvalovatele(Stream json)
    {
        var vysledek = new Dictionary<string, string>();
        foreach (var s in JsonNode.Parse(json)!["položky"]!.AsArray())
            if (s?["iri"]?.GetValue<string>() is { } iri && s["název"]?["cs"]?.GetValue<string>() is { } nazev) vysledek[iri] = nazev;
        return vysledek.Count > 0 ? vysledek : throw new InvalidDataException("Číselník schvalovatelů je prázdný.");
    }

    public static int Spust(string data, string prevodnikSoubor, string[] nalezySoubory)
    {
        var p = Nacti(File.ReadAllText(prevodnikSoubor));
        var dokumenty = nalezySoubory.Select(s => (Soubor: s, Doc: JsonNode.Parse(File.ReadAllText(s))!)).ToList();
        var prevedene = PrevedenePredpisy(Environment.GetEnvironmentVariable("PRAVO_FORMALIZACE") ?? "formalizace");
        var citace = dokumenty.SelectMany(d => Nalezy(d.Doc)).Select(Citace).OfType<string>().Concat(prevedene).ToHashSet();

        Dictionary<string, string> schvalovatele;
        using (var gz = new GZipStream(File.OpenRead(Path.Combine(data, "020CiselnikSchvalovatel.json.gz")), CompressionMode.Decompress)) schvalovatele = Schvalovatele(gz);
        var (nazvy, rodice) = Zakony.Rejstrik(data);

        var metadata = new Dictionary<string, JsonNode>();
        foreach (var m in Zpracovani.Polozky(Path.Combine(data, "006PravniAktMetadata.json.gz"), "metadata předpisů s nálezem",
                     r => Zakony.HodnotaRadku(r, "akt-citace") is { } c && citace.Contains(c)).Select(x => x.Json()))
        {
            var c = m["akt-citace"]!.GetValue<string>();
            if (!metadata.TryGetValue(c, out var drive) || Id(m) > Id(drive)) metadata[c] = m;
        }

        foreach (var (soubor, doc) in dokumenty)
        {
            var predpisy = new JsonObject();
            var podlePredpisu = Nalezy(doc).Where(n => Citace(n) is not null).ToLookup(n => Citace(n)!);
            foreach (var predpis in podlePredpisu.Select(g => g.Key).Union(prevedene).Order(StringComparer.Ordinal))
            {
                var m = metadata.GetValueOrDefault(predpis);
                var cesty = Iri(m?["metadata-oblast-úpravy"]).Select(i => (IReadOnlyList<string>)Zakony.Cesta(i, nazvy, rodice)).ToList();
                var organy = podlePredpisu[predpis].SelectMany(n => n["snemovna"] as JsonArray ?? []).Select(t => t?["vybor_organ"]?.GetValue<int>()).OfType<int>().Distinct();
                var z = Zarad(predpis, cesty, Iri(m?["cis-esb-schvalovatel"]).Select(i => schvalovatele.GetValueOrDefault(i)).OfType<string>(), organy, p);
                predpisy[predpis] = new JsonObject
                {
                    ["obory"] = Pole(z.Obory), ["oboryOrientacni"] = z.OboryOrientacni,
                    ["ministerstva"] = Pole(z.Ministerstva), ["ministerstvaOrientacni"] = z.MinisterstvaOrientacni,
                    ["vybory"] = Pole(z.Vybory), ["vyboryOrientacni"] = z.VyboryOrientacni,
                };
            }
            doc["zarazeni"] = new JsonObject
            {
                ["obory"] = Ciselnik(p.Obory.Select(o => (o.Klic, o.Nazev))),
                ["ministerstva"] = Ciselnik(p.Ministerstva.Select(o => (o.Klic, o.Nazev))),
                ["vybory"] = Ciselnik(p.Vybory.Select(o => (o.Klic, o.Nazev))),
                ["predpisy"] = predpisy,
            };
            File.WriteAllText(soubor, doc.ToJsonString(Zapis));
            int Pocet(Func<JsonNode, bool> f) => predpisy.Count(x => f(x.Value!));
            Console.WriteLine($"Zařazení {predpisy.Count} předpisů: bez oboru {Pocet(x => x["obory"]!.AsArray().Count == 0)}, ministerstvo z e-Sbírky {Pocet(x => !x["ministerstvaOrientacni"]!.GetValue<bool>())}, výbor z tisku {Pocet(x => !x["vyboryOrientacni"]!.GetValue<bool>())} → {soubor}");
        }
        // Nové volební období přidělí výborům nová id. Neznámé id běh nezastaví, jen se vypíše, aby se převodník doplnil.
        var nezname = dokumenty.SelectMany(d => Nalezy(d.Doc)).SelectMany(n => n["snemovna"] as JsonArray ?? []).Select(t => t?["vybor_organ"]?.GetValue<int>()).OfType<int>()
            .Distinct().Where(o => !p.Vybory.Any(v => v.Organy.Contains(o))).ToList();
        if (nezname.Count > 0) Console.WriteLine($"POZOR: převodník nezná výbory Sněmovny s id {string.Join(", ", nezname)}");
        return 0;
    }

    /// <summary>Citace předpisů převedených do logiky, které mají zveřejněné nálezy (formalizace/&lt;předpis&gt;/zverejnit.json).</summary>
    public static List<string> PrevedenePredpisy(string slozka) =>
        !Directory.Exists(slozka) ? [] :
        [.. Directory.GetDirectories(slozka).Select(d => Path.Combine(d, "zverejnit.json")).Where(File.Exists)
            .Select(s => JsonNode.Parse(File.ReadAllText(s))?["predpis"]?.GetValue<string>()).OfType<string>().Distinct().Order(StringComparer.Ordinal)];

    static IEnumerable<JsonNode> Nalezy(JsonNode doc) => doc["nalezy"]!.AsArray().OfType<JsonNode>();
    static string? Citace(JsonNode n) => n["zdroj"]?["citace"]?.GetValue<string>();
    static long Id(JsonNode m) => m["metadata-id"]?.GetValue<long>() ?? 0;
    static IEnumerable<string> Iri(JsonNode? pole) => (pole as JsonArray ?? []).Select(x => x?["iri"]?.GetValue<string>()).OfType<string>();
    static JsonArray Pole(IEnumerable<string> hodnoty) => new([.. hodnoty.Select(h => (JsonNode)h)]);
    static JsonArray Ciselnik(IEnumerable<(string Klic, string Nazev)> polozky) =>
        new([.. polozky.Select(x => (JsonNode)new JsonObject { ["klic"] = x.Klic, ["nazev"] = x.Nazev })]);
}
