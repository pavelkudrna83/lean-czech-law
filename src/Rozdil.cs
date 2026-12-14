// Porovná nálezy dvou běhů a vypíše nové a zmizelé nálezy. Pro denní běh na serveru, který hlásí jen změny.
// Čísla nálezů (N0001…) se mezi běhy mění, proto se nález pozná podle klíče z místa ve zdroji a cíle odkazu.
using System.Text.Json;
using System.Text.Json.Nodes;

namespace PravoLean;

public static class Rozdil
{
    /// Klíč nálezu: kategorie, předpis a ustanovení zdroje, předpis a ustanovení cíle.
    /// Textové nálezy (bez cíle) a nálezy v přílohách (zdroj bez kotvy) se rozlišují i úryvkem,
    /// protože jich na jednom místě může být víc.
    public static string Klic(JsonNode n)
    {
        string? S(JsonNode? x, string k) => x?[k]?.GetValue<string>();
        var zdroj = n["zdroj"];
        var cil = n["cil"];
        var casti = new List<string?> { S(n, "kategorie"), S(zdroj, "citace"), S(zdroj, "kotva") };
        if (cil is not null) casti.AddRange([S(cil, "citace"), S(cil, "kotva"), S(n, "citace_v_textu")]);
        if (cil is null || S(zdroj, "kotva") is null) casti.Add(S(zdroj, "text"));
        return string.Join("|", casti.Select(c => c ?? ""));
    }

    public static (List<JsonNode> Nove, List<JsonNode> Zmizele) Porovnej(IEnumerable<JsonNode> stare, IEnumerable<JsonNode> nove)
    {
        var stareKlice = stare.Select(Klic).ToHashSet();
        var noveKlice = nove.Select(Klic).ToHashSet();
        return (nove.Where(n => !stareKlice.Contains(Klic(n))).ToList(),
                stare.Where(n => !noveKlice.Contains(Klic(n))).ToList());
    }

    /// rozdil <předchozí nalezy.json> <nový nalezy.json> <výstup rozdil.json>
    /// Když předchozí běh chybí, je to první běh: rozdíl se nepočítá a výstup to říká polem "prvni_beh".
    public static int Spust(string staryBeh, string novyBeh, string vystup)
    {
        var novy = JsonNode.Parse(File.ReadAllText(novyBeh))!;
        var noveNalezy = novy["nalezy"]!.AsArray().Select(n => n!).ToList();
        var vysledek = new JsonObject
        {
            ["datum_stavu"] = novy["datum_stavu"]?.DeepClone(),
            ["pocet"] = noveNalezy.Count,
        };
        if (!File.Exists(staryBeh))
        {
            vysledek["prvni_beh"] = true;
            vysledek["nove"] = new JsonArray();
            vysledek["zmizele"] = new JsonArray();
            Console.WriteLine($"Rozdíl: první běh, {noveNalezy.Count} nálezů, není s čím porovnat");
        }
        else
        {
            var stary = JsonNode.Parse(File.ReadAllText(staryBeh))!;
            var stareNalezy = stary["nalezy"]!.AsArray().Select(n => n!).ToList();
            var (nove, zmizele) = Porovnej(stareNalezy, noveNalezy);
            vysledek["predchozi_datum_stavu"] = stary["datum_stavu"]?.DeepClone();
            vysledek["predchozi_pocet"] = stareNalezy.Count;
            vysledek["nove"] = new JsonArray(nove.Select(Shrnuti).ToArray());
            vysledek["zmizele"] = new JsonArray(zmizele.Select(Shrnuti).ToArray());
            Console.WriteLine($"Rozdíl: {stareNalezy.Count} → {noveNalezy.Count} nálezů, nových {nove.Count}, zmizelých {zmizele.Count}");
        }
        File.WriteAllText(vystup, vysledek.ToJsonString(new JsonSerializerOptions { WriteIndented = true, Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
        return 0;
    }

    static JsonNode Shrnuti(JsonNode n) => new JsonObject
    {
        ["klic"] = Klic(n),
        ["kategorie"] = n["kategorie"]?.DeepClone(),
        ["zdroj"] = n["zdroj"]?["citace"]?.DeepClone(),
        ["ustanoveni"] = n["zdroj"]?["ustanoveni"]?.DeepClone(),
        ["cil"] = n["cil"]?["citace"]?.DeepClone(),
        ["popis"] = n["popis"]?.DeepClone(),
        ["url"] = n["zdroj"]?["url"]?.DeepClone(),
    };
}
