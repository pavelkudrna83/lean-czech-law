// Přenese verdikty ručního ověření (vystup/overeni.json, posuzovaly se nálezy staršího běhu)
// na nálezy nového běhu, spočítá přesnost na tom, co v novém běhu zůstalo, a označí ukázkové nálezy.
// Nálezy se párují podle místa ve zdroji, kategorie a cíle, protože id se mezi běhy mění.
using System.Text.Json;
using System.Text.Json.Nodes;

namespace PravoLean;

public static class Overeni
{
    static string Klic(JsonNode n) =>
        string.Join("|", n["kategorie"], n["zdroj"]?["eli"], n["zdroj"]?["kotva"], n["cil"]?["citace"], n["cil"]?["kotva"], n["popis"], n["zdroj"]?["text"]);

    public static int Spust(string staryBeh, string overeniSoubor, string nalezySoubor, string[] ukazkoveId)
    {
        var stare = JsonNode.Parse(File.ReadAllText(staryBeh))!["nalezy"]!.AsArray().ToDictionary(n => n!["id"]!.GetValue<string>(), n => Klic(n!));
        var overeni = JsonNode.Parse(File.ReadAllText(overeniSoubor))!;
        var verdikty = new Dictionary<string, JsonObject>();
        foreach (var v in overeni["verdikty"]!.AsArray())
            if (stare.TryGetValue(v!["id"]!.GetValue<string>(), out var k))
                verdikty[k] = new JsonObject { ["verdikt"] = v["verdikt"]!.GetValue<string>(), ["duvod"] = v["duvod"]?.GetValue<string>() };
        var ukazkoveKlice = ukazkoveId.Select(id => stare.GetValueOrDefault(id)).Where(k => k is not null).ToList();

        var doc = JsonNode.Parse(File.ReadAllText(nalezySoubor))!;
        var presnost = new Dictionary<string, Dictionary<string, int>>();
        // Opakované spuštění nad stejným souborem začíná od čistého stavu.
        foreach (var n in doc["nalezy"]!.AsArray())
        {
            var o = n!.AsObject();
            o.Remove("overeni"); o.Remove("ukazka"); o.Remove("ukazka_poradi");
            o["stupen"] = "pravdepodobny";
        }
        var pocetKlicu = doc["nalezy"]!.AsArray().GroupBy(n => Klic(n!)).Count(g => g.Count() > 1);
        if (pocetKlicu > 0) Console.WriteLine($"  pozor: {pocetKlicu} klíčů se v novém běhu opakuje");

        foreach (var n in doc["nalezy"]!.AsArray())
        {
            var k = Klic(n!);
            if (verdikty.TryGetValue(k, out var v))
            {
                n!["overeni"] = v.DeepClone();
                var kat = n["kategorie"]!.GetValue<string>();
                var p = presnost.TryGetValue(kat, out var x) ? x : presnost[kat] = new() { ["zkontrolovano"] = 0, ["spravne"] = 0, ["zamerne"] = 0, ["chyba_dat"] = 0, ["nejiste"] = 0 };
                p["zkontrolovano"]++;
                p[v["verdikt"]!.GetValue<string>()] = p.GetValueOrDefault(v["verdikt"]!.GetValue<string>()) + 1;
                if (v["verdikt"]!.GetValue<string>() == "spravne") n["stupen"] = "overeny";
            }
            var poradi = ukazkoveKlice.IndexOf(k);
            if (poradi >= 0) { n!["ukazka"] = true; n["ukazka_poradi"] = poradi; }
        }
        var pr = new JsonObject();
        foreach (var (kat, p) in presnost) pr[kat] = new JsonObject(p.Select(x => KeyValuePair.Create(x.Key, (JsonNode?)x.Value)));
        doc["presnost"] = pr;
        doc["presnost_pred_upravou_pravidel"] = overeni["presnost"]!.DeepClone();
        doc["presnost_metoda"] = "Náhodný vzorek nálezů staršího běhu (seed 42) posouzený ručně podle úryvku textu. U nálezů, které po úpravě pravidel zůstaly, se počítá podíl skutečných chyb.";

        // Ukázky v pořadí, v jakém byly vybrány.
        var pole = doc["nalezy"]!.AsArray();
        var serazene = pole.Select(n => n!.DeepClone()).OrderBy(n => n["ukazka_poradi"]?.GetValue<int>() ?? int.MaxValue).ToList();
        var ukazky = serazene.Where(n => n["ukazka"] is not null).ToList();
        foreach (var n in pole) if (n!["ukazka"] is not null) { n.AsObject().Remove("ukazka"); n.AsObject().Remove("ukazka_poradi"); }
        foreach (var u in ukazky)
        {
            var id = u["id"]!.GetValue<string>();
            var cil = pole.First(n => n!["id"]!.GetValue<string>() == id)!.AsObject();
            cil["ukazka"] = true;
        }

        File.WriteAllText(nalezySoubor, doc.ToJsonString(new JsonSerializerOptions { WriteIndented = true, Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
        Console.WriteLine($"Ověřeno {verdikty.Count} nálezů staršího běhu, v novém běhu z nich zůstalo {presnost.Values.Sum(p => p["zkontrolovano"])}, ukázek {ukazky.Count}.");
        foreach (var (kat, p) in presnost) Console.WriteLine($"  {kat}: {p["spravne"]} správně z {p["zkontrolovano"]} (záměrné {p["zamerne"]}, chyba dat {p["chyba_dat"]}, nejisté {p["nejiste"]})");
        return 0;
    }
}
