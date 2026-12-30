// Denní dávky změn pro stránku změn na webu: za každý den nejvýš jedna dávka s krátkým popisem.
// Nálezy dne bere z rozdílu proti předchozímu běhu a ukládá je do historie, protože starší běhy se mažou.
// Převod do logiky odvozuje při každém běhu znovu z formalizace/predpisy.json (čas formalizace_do),
// takže se doplní i zpětně. Den bez nových či zmizelých nálezů a bez převedeného předpisu se nezapíše.
using System.Text.Json;
using System.Text.Json.Nodes;

namespace PravoLean;

public static class Davky
{
    /// Kolik převedených předpisů se u dávky vypíše jménem.
    const int Jmenem = 2;

    /// Složí historii dávek: dávku dne <paramref name="den"/> sestaví z rozdílu (druhý běh téhož dne ji přepíše),
    /// u ostatních dnů nechá uložené počty nálezů a převod všech dnů spočítá znovu z předpisů. Nejnovější den je první.
    public static JsonArray Sloz(JsonArray historie, string den, JsonNode? rozdil, JsonArray predpisy)
    {
        var nalezy = new Dictionary<string, (int Nove, int Zmizele)>(StringComparer.Ordinal);
        foreach (var d in historie)
        {
            var k = d?["den"]?.GetValue<string>();
            if (k is null || k == den) continue;
            nalezy[k] = (d!["nove"]?.GetValue<int>() ?? 0, d["zmizele"]?.GetValue<int>() ?? 0);
        }
        if (rozdil is not null && rozdil["prvni_beh"]?.GetValue<bool>() != true)
            nalezy[den] = (rozdil["nove"]?.AsArray().Count ?? 0, rozdil["zmizele"]?.AsArray().Count ?? 0);

        var prevedene = predpisy
            .Select(p => (Konec: p?["formalizace_do"]?.GetValue<string>(), Predpis: p?["predpis"]?.GetValue<string>() ?? "", Nazev: p?["nazev"]?.GetValue<string>() ?? ""))
            .Where(p => p.Konec is { Length: >= 10 })
            .OrderBy(p => p.Konec, StringComparer.Ordinal)
            .GroupBy(p => p.Konec![..10])
            // Jménem se vypíšou předpisy s nejkratším názvem, bývají to známé kodexy (Insolvenční zákon), ne dlouhé jednorázové zákony.
            .ToDictionary(g => g.Key, g => g.Select(p => (p.Predpis, p.Nazev)).OrderBy(p => p.Nazev.Length).ToList());

        var vysledek = new JsonArray();
        foreach (var k in nalezy.Keys.Union(prevedene.Keys).OrderByDescending(k => k, StringComparer.Ordinal))
        {
            var (nove, zmizele) = nalezy.GetValueOrDefault(k);
            var prev = prevedene.GetValueOrDefault(k) ?? [];
            if (nove == 0 && zmizele == 0 && prev.Count == 0) continue;
            vysledek.Add(new JsonObject
            {
                ["den"] = k,
                ["nove"] = nove,
                ["zmizele"] = zmizele,
                ["prevedeno"] = prev.Count,
                ["prevedene"] = new JsonArray(prev.Take(Jmenem).Select(p => (JsonNode)new JsonObject { ["predpis"] = p.Predpis, ["nazev"] = p.Nazev }).ToArray()),
                ["popis"] = Popis(nove, zmizele, prev),
            });
        }
        return vysledek;
    }

    /// Krátký popis dávky v češtině, nejdřív nálezy, potom převod.
    public static string Popis(int nove, int zmizele, List<(string Predpis, string Nazev)> prevedene)
    {
        var vety = new List<string>();
        var casti = new List<string>();
        if (nove > 0) casti.Add($"Kontrola našla {nove} {Tvar(nove, "nový nález", "nové nálezy", "nových nálezů")}");
        if (zmizele > 0)
        {
            var zm = $"{zmizele} {Tvar(zmizele, "nález zmizel", "nálezy zmizely", "nálezů zmizelo")}";
            casti.Add(casti.Count == 0 ? $"Z kontroly {Tvar(zmizele, "zmizel", "zmizely", "zmizelo")} {zmizele} {Tvar(zmizele, "nález", "nálezy", "nálezů")}" : zm);
        }
        if (casti.Count > 0) vety.Add(string.Join(" a ", casti) + ".");

        if (prevedene.Count > 0)
        {
            string Jmeno((string Predpis, string Nazev) p) => $"{Maly(p.Nazev.TrimEnd('.', ' '))} ({p.Predpis})";
            var n = prevedene.Count;
            vety.Add(n switch
            {
                1 => $"Do logiky přibyl {Jmeno(prevedene[0])}.",
                <= Jmenem => $"Do logiky přibyly {n} předpisy: {string.Join(", ", prevedene.SkipLast(1).Select(Jmeno))} a {Jmeno(prevedene[^1])}.",
                _ => $"Do logiky {Tvar(n, "přibyl", "přibyly", "přibylo")} {n} {Tvar(n, "předpis", "předpisy", "předpisů")}, mezi nimi {string.Join(", ", prevedene.Take(Jmenem - 1).Select(Jmeno))} a {Jmeno(prevedene[Jmenem - 1])}.",
            });
        }
        return string.Join(" ", vety);
    }

    static string Tvar(int n, string jeden, string dva, string pet) => n == 1 ? jeden : n is >= 2 and <= 4 ? dva : pet;

    /// Druh předpisu na začátku názvu (Zákon o…, Vyhláška…) uprostřed věty malým písmenem, vlastní názvy (Správní řád) beze změny.
    static string Maly(string nazev) =>
        new[] { "Zákon ", "Ústavní zákon ", "Vyhláška ", "Nařízení ", "Sdělení ", "Opatření ", "Usnesení " }.Any(z => nazev.StartsWith(z, StringComparison.Ordinal))
            ? char.ToLowerInvariant(nazev[0]) + nazev[1..]
            : nazev;

    /// davky <historie davky.json> <rozdil.json> <formalizace/predpisy.json> <den yyyy-MM-dd>
    /// Chybějící historie nebo rozdíl znamená prázdný začátek. Zápis přes dočasný soubor.
    public static int Spust(string historiePath, string rozdilPath, string predpisyPath, string den)
    {
        var historie = File.Exists(historiePath) ? JsonNode.Parse(File.ReadAllText(historiePath))!.AsArray() : [];
        var rozdil = File.Exists(rozdilPath) ? JsonNode.Parse(File.ReadAllText(rozdilPath)) : null;
        var predpisy = File.Exists(predpisyPath) ? JsonNode.Parse(File.ReadAllText(predpisyPath))!.AsArray() : [];
        var vysledek = Sloz(historie, den, rozdil, predpisy);
        var tmp = historiePath + ".tmp";
        File.WriteAllText(tmp, vysledek.ToJsonString(new JsonSerializerOptions { WriteIndented = true, Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
        File.Move(tmp, historiePath, overwrite: true);
        Console.WriteLine($"Dávky: {vysledek.Count} dnů se změnou, dnes {vysledek.FirstOrDefault(d => d?["den"]?.GetValue<string>() == den)?["popis"]?.GetValue<string>() ?? "beze změny"}");
        return 0;
    }
}
