// Brána mezi jazykovým modelem a ověřeným nálezem. Posudek modelu projde, jen když ho program dokáže porovnat s doklady ze Sbírky:
// nesmí tvrdit přechodný stav, který žádné ustanovení nedokládá, popírat doklad, který existuje, ani uvádět předpis nebo datum,
// které v podkladech nejsou. Posudek, který neprojde, se u nálezu nepoužije a nález jde k modelu znovu (src/Rozbor.cs).
using System.Globalization;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace PravoLean;

public static partial class Brana
{
    static readonly string[] Texty = ["zduvodneni", "komu_vadi", "modelovy_priklad", "pouziti_duvod"];

    [GeneratedRegex(@"(?<![\d/])(\d{1,4}/\d{4})(?!\d)")]
    private static partial Regex CisloRe();

    [GeneratedRegex(@"(?<!\d)(\d{1,2})\.\s*(\d{1,2}|ledna|února|března|dubna|května|června|července|srpna|září|října|listopadu|prosince)\.?\s*(\d{4})(?!\d)")]
    private static partial Regex DatumRe();

    [GeneratedRegex(@"(?<!\d)(\d{4})-(\d{2})-(\d{2})(?!\d)")]
    private static partial Regex IsoRe();

    [GeneratedRegex(@"\b(?:neukazuj\w*|neobsahuj\w*|nenabíz\w*|neříkaj\w*|neuvád\w*|nedoklád\w*|nenaš\w*|neexistuj\w*|nemá|nemaj\w*|není|nejsou|chyb\w+|bez|žádn\w+|ani)\b", RegexOptions.IgnoreCase)]
    private static partial Regex ZaporRe();

    static readonly string[] Mesice = ["ledna", "února", "března", "dubna", "května", "června", "července", "srpna", "září", "října", "listopadu", "prosince"];

    static string S(JsonNode? n) => n is JsonValue v && v.TryGetValue<string>(out var s) ? s : "";

    static HashSet<(int R, int M, int D)> Data(string text)
    {
        var data = DatumRe().Matches(text).Select(m => (int.Parse(m.Groups[3].Value),
            int.TryParse(m.Groups[2].Value, out var c) ? c : Array.IndexOf(Mesice, m.Groups[2].Value) + 1, int.Parse(m.Groups[1].Value))).ToHashSet();
        data.UnionWith(IsoRe().Matches(text).Select(m => (int.Parse(m.Groups[1].Value), int.Parse(m.Groups[2].Value), int.Parse(m.Groups[3].Value))));
        return data;
    }

    /// <summary>Popírá věta, že něco existuje („doklady neukazují žádné přechodné ustanovení“)?</summary>
    static bool Popira(string text, string kmen) =>
        Regex.Split(text, @"(?<=\p{L}{3}[.!?])\s+(?=\p{Lu})").Any(v => v.Contains(kmen, StringComparison.OrdinalIgnoreCase)
            && ZaporRe().Matches(v).Any(z => v.IndexOf(kmen, z.Index, StringComparison.OrdinalIgnoreCase) is var i and >= 0 && i - z.Index <= 90
                && !Regex.IsMatch(v[z.Index..i], @",\s*(?:a|ale|kter\w+)\s")
                || v.LastIndexOf(kmen, z.Index, StringComparison.OrdinalIgnoreCase) is var j and >= 0 && z.Index - j <= 40));

    /// <summary>Důvody, proč posudek neodpovídá dokladům. Prázdný seznam znamená, že posudek prošel.</summary>
    public static List<string> Vady(JsonNode podklady, JsonNode posudek)
    {
        var vady = new List<string>();
        var doklady = podklady["doklady"];
        if (S(posudek["verdikt"]) == "prechodny_stav" && doklady?["prechodne_ustanoveni"] is null)
            vady.Add("verdikt přechodný stav nedokládá žádné ustanovení, které by předpis s nálezem zachovávalo");

        var text = string.Join(" ", Texty.Select(t => S(posudek[t])));
        if ((doklady?["prechodne_ustanoveni"] ?? doklady?["prechodna_ustanoveni_cile"]) is not null && Popira(text, "přechodn"))
            vady.Add("posudek popírá přechodné ustanovení, které je v dokladech");
        if (doklady?["nastupce"] is JsonArray { Count: > 0 } && Popira(text, "nástupc"))
            vady.Add("posudek popírá nástupce, který je v dokladech");

        // Výtky k předchozí odpovědi citují i to, co v podkladech není, proto se do známých údajů nepočítají.
        var bezVytek = podklady.DeepClone();
        if (bezVytek is JsonObject b) b.Remove("vady_predchoziho_posudku");
        var zdroj = bezVytek.ToJsonString(new System.Text.Json.JsonSerializerOptions { Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping });
        var znama = CisloRe().Matches(zdroj).Select(m => m.Value).ToHashSet();
        foreach (var c in CisloRe().Matches(text).Select(m => m.Value).Distinct().Where(c => !znama.Contains(c)))
            vady.Add($"předpis {c} v podkladech není");
        // Modelový příklad je vymyšlená situace a může mít vlastní data, u zdůvodnění musí datum pocházet z podkladů.
        var znamaData = Data(zdroj);
        foreach (var d in Data(S(posudek["zduvodneni"])).Where(d => !znamaData.Contains(d)))
            vady.Add(string.Create(CultureInfo.InvariantCulture, $"datum {d.D}. {d.M}. {d.R} v podkladech není"));
        return vady;
    }
}
