// Třídění nálezů podle toho, jestli se předpis s nálezem dá ještě použít na nový případ. Odkaz na zrušený předpis je chyba
// tam, kde se podle textu postupuje dnes. Předpis, do kterého už nikdo nový vstoupit nemůže, se použije nejvýš při kontrole
// starých případů, a pro ty platí tehdejší znění odkazovaného předpisu. Skupiny:
//   minulost  podle textu nebo názvu se už na nový případ použít nedá, nález se nepočítá mezi chyby a ukazuje se zvlášť
//   nejiste   z textu to nejde poznat, nález zůstává mezi chybami a je to u něj napsané
// Posouzené předpisy jsou v pouziti/predpisy.json i s doslovným dokladem a zněním, ke kterému posouzení platí.
using System.Globalization;
using System.Text.Encodings.Web;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace PravoLean;

/// <summary>Posouzený předpis: doklad je doslovný text ustanovení ve znění účinném od <see cref="Zneni"/>.</summary>
public sealed record PosouzenyPredpis(string Predpis, string Zneni, string Skupina, string Ustanoveni, string Kotva, string Text, string Vysvetleni, string[]? DalsiZneni = null)
{
    /// <summary>Další znění, ve kterých se ustanovení s dokladem ani nálezy nezměnily.</summary>
    public bool PlatiPro(string eli) => (DalsiZneni ?? []).Prepend(Zneni).Any(z => eli.EndsWith("/" + z, StringComparison.Ordinal));
}

public static class Pouziti
{
    public const string Minulost = "minulost", Nejiste = "nejiste";

    /// <summary>Na použití předpisu záleží jen u odkazů a zmocnění. Překlep nebo zdvojené číslo je chyba v textu vždycky.</summary>
    static readonly HashSet<string> Kategorie =
        ["odkaz_na_zruseny_predpis", "odkaz_na_zruseny_paragraf", "rozbije_se_brzy", "zmocneni_ze_zruseneho_predpisu"];

    public static Dictionary<string, PosouzenyPredpis> Nacti(string json)
    {
        var predpisy = JsonSerializer.Deserialize<List<PosouzenyPredpis>>(json, new JsonSerializerOptions(JsonSerializerDefaults.Web)) ?? [];
        foreach (var p in predpisy)
        {
            if (p.Skupina is not (Minulost or Nejiste)) throw new InvalidDataException($"{p.Predpis}: neznámá skupina {p.Skupina}.");
            if (new[] { p.Zneni, p.Ustanoveni, p.Kotva, p.Text, p.Vysvetleni }.Any(string.IsNullOrWhiteSpace)) throw new InvalidDataException($"{p.Predpis}: chybí doklad.");
        }
        return predpisy.ToDictionary(p => p.Predpis);
    }

    /// <summary>Rok, pro který je předpis podle svého názvu vydaný („… pro rok 2021“). Bez roku nebo s víc roky null. <c>Cely</c> je
    /// pravda, když název rokem končí. Jinak předpis může upravovat i něco dalšího, co rokem omezené není.</summary>
    public static (int Rok, bool Cely)? RokZNazvu(string nazev)
    {
        var roky = Regex.Matches(nazev, @"\bpro rok (\d{4})\b(?! až| a \d)").Select(m => int.Parse(m.Groups[1].Value, CultureInfo.InvariantCulture)).Distinct().ToList();
        return roky.Count == 1 ? (roky[0], Regex.IsMatch(nazev, @"\bpro rok \d{4}\W*$")) : null;
    }

    /// <summary>Zařazení nálezu, nebo null, když nic nebrání použití předpisu na nový případ.</summary>
    public static JsonObject? Zarad(JsonNode n, IReadOnlyDictionary<string, PosouzenyPredpis> posouzene, DateOnly den)
    {
        if (!Kategorie.Contains(S(n["kategorie"])) || n["zdroj"] is not { } zdroj) return null;
        var adresa = S(zdroj["url"]).Split('#')[0];
        if (posouzene.GetValueOrDefault(S(zdroj["citace"])) is { } p)
            return p.PlatiPro(S(zdroj["eli"]))
                ? Zapis(p.Skupina, p.Ustanoveni, p.Text, $"{adresa}#{p.Kotva}", p.Vysvetleni, "text")
                : Zapis(Nejiste, "", "", adresa, "Předpis se od posledního posouzení změnil. Jestli se dá použít na nový případ, je potřeba ověřit znovu.", "zmena");
        if (RokZNazvu(S(zdroj["nazev"])) is { } r && r.Rok < den.Year)
            return !r.Cely ? Zapis(Nejiste, "", "", adresa, $"Název předpisu mluví o roce {r.Rok}, ale i o něčem dalším. Jestli se dá použít na nový případ, zatím nikdo neověřil.", "nazev") :
                 Zapis(Minulost, "název předpisu", $"pro rok {r.Rok}", adresa, $"Předpis byl podle svého názvu vydaný jen pro rok {r.Rok}.", "nazev");
        // Model vidí jen úryvek, proto jeho podezření nález z chyb nevyřadí, jen ho označí jako nejisté.
        if (S(n["rozbor"]?["pouziti"]) is Minulost or Nejiste)
            return Zapis(Nejiste, "", "", adresa, S(n["rozbor"]?["pouziti_duvod"]) is { Length: > 0 } duvod ? duvod : "Z úryvku nejde poznat, jestli se ustanovení ještě použije na nový případ.", "model");
        return null;
    }

    static JsonObject Zapis(string skupina, string ustanoveni, string text, string url, string vysvetleni, string podle) => new()
    {
        ["skupina"] = skupina, ["ustanoveni"] = ustanoveni, ["text"] = text, ["url"] = url, ["vysvetleni"] = vysvetleni, ["podle"] = podle,
    };

    /// pouziti <predpisy.json> <YYYY-MM-DD> <nalezy.json>…
    public static int Spust(string predpisy, DateOnly den, string[] soubory)
    {
        var posouzene = Nacti(File.ReadAllText(predpisy));
        foreach (var soubor in soubory)
        {
            var doc = JsonNode.Parse(File.ReadAllText(soubor))!;
            int minulost = 0, nejiste = 0;
            var zmenene = new SortedSet<string>(StringComparer.Ordinal);
            foreach (var n in doc["nalezy"]!.AsArray().Select(x => x!))
            {
                n.AsObject().Remove("pouziti");
                if (Zarad(n, posouzene, den) is not { } z) continue;
                n["pouziti"] = z;
                if (S(z["skupina"]) == Minulost) minulost++; else nejiste++;
                if (S(z["podle"]) == "zmena") zmenene.Add(S(n["zdroj"]!["citace"]));
            }
            doc["pouziti_stav"] = new JsonObject { ["minulost"] = minulost, ["nejiste"] = nejiste, ["znovu_posoudit"] = new JsonArray([.. zmenene.Select(c => (JsonNode)c)]) };
            File.WriteAllText(soubor, doc.ToJsonString(new JsonSerializerOptions { WriteIndented = true, Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
            Console.WriteLine($"Použití předpisů: jen minulost {minulost}, nejisté {nejiste} → {soubor}");
            if (zmenene.Count > 0) Console.WriteLine($"POZOR: znovu posoudit, předpis se změnil: {string.Join(", ", zmenene)}");
        }
        return 0;
    }

    static string S(JsonNode? n) => n is JsonValue v && v.TryGetValue<string>(out var s) ? s : "";
}
