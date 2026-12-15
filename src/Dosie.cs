// Podklady k ručnímu ověření nálezů: ke každému vybranému nálezu celý text cílového paragrafu (článku)
// v účinném znění, jak ho má e-Sbírka, po fragmentech s kotvami. Hodnotitel z nich pozná, jestli citované
// ustanovení v předpisu opravdu chybí, nebo jen chybí v osnově dat.
//   dotnet run src/pravo.cs -- dosie <data> <nalezy.json> <výstup.json> <id…>
using System.Text.Json;
using System.Text.Json.Nodes;

namespace PravoLean;

public static class Dosie
{
    public static int Spust(string data, string nalezyCesta, string vystup, string[] idcka)
    {
        var nalezy = JsonNode.Parse(File.ReadAllText(nalezyCesta))!["nalezy"]!.AsArray()
            .Select(n => n!.AsObject()).Where(n => idcka.Contains(n["id"]!.GetValue<string>())).ToList();
        // Prefix IRI fragmentů cílového znění a první uzel kotvy (par_34) → nálezy, které ho chtějí.
        var chtene = new Dictionary<(string Prefix, string Uzel), List<JsonObject>>();
        foreach (var n in nalezy)
        {
            var eli = n["cil"]?["eli"]?.GetValue<string>();
            var kotva = n["cil"]?["kotva"]?.GetValue<string>();
            if (eli is null || kotva is null) continue;
            var klic = ("esel-esb:" + eli.TrimStart('/') + "/dokument/", kotva.Split('-')[0]);
            (chtene.TryGetValue(klic, out var l) ? l : chtene[klic] = []).Add(n);
        }
        Console.WriteLine($"Vybráno nálezů: {nalezy.Count}, cílových paragrafů: {chtene.Count}");
        var fragmenty = new Dictionary<long, (string Klic, string Kotva, string Hex)>();
        var klicText = new Dictionary<(string, string), string>();
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "003PravniAktZneniFragment.json.gz"), "struktura cílů"))
        {
            var iri = p.Str("iri");
            if (iri is null) continue;
            foreach (var k in chtene.Keys)
            {
                if (!iri.StartsWith(k.Prefix, StringComparison.Ordinal)) continue;
                var kotva = Pravidla.Kotva(iri);
                if (kotva is null || !Pravidla.PriponyKotvy(iri).Any(x => Pravidla.BezPoradi(x).Split('-')[0] == k.Uzel)) continue;
                if (p.Long("fragment-id", odsazeni: 4) is { } fid)
                    fragmenty[fid] = ($"{k.Prefix}|{k.Uzel}", Pravidla.BezPoradi(kotva), p.Str("znění-fragment-hierarchie-hex") ?? "");
            }
        }
        var texty = new Dictionary<string, List<(string Hex, string Kotva, string Text)>>();
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "004PravniAktFragment.json.gz"), "texty cílů"))
        {
            if (p.Long("fragment-id") is not { } id || !fragmenty.TryGetValue(id, out var f)) continue;
            var t = Zpracovani.BezZnacek(p.Str("fragment-text"));
            if (string.IsNullOrWhiteSpace(t)) continue;
            (texty.TryGetValue(f.Klic, out var l) ? l : texty[f.Klic] = []).Add((f.Hex, f.Kotva, t));
        }
        var vysledek = new JsonArray();
        foreach (var ((prefix, uzel), ns) in chtene)
            foreach (var n in ns)
            {
                var radky = texty.GetValueOrDefault($"{prefix}|{uzel}") ?? [];
                vysledek.Add(new JsonObject
                {
                    ["id"] = n["id"]!.DeepClone(), ["kategorie"] = n["kategorie"]!.DeepClone(), ["popis"] = n["popis"]!.DeepClone(),
                    ["zdroj"] = $"{n["zdroj"]?["citace"]} {n["zdroj"]?["ustanoveni"]}", ["zdroj_text"] = n["zdroj"]?["text"]?.DeepClone(),
                    ["citace_v_textu"] = n["citace_v_textu"]?.DeepClone(),
                    ["cil"] = $"{n["cil"]?["citace"]} {n["cil"]?["ustanoveni"]}", ["cil_url"] = n["cil"]?["url"]?.DeepClone(),
                    ["puvod"] = n["puvod"]?["popis"]?.DeepClone(),
                    ["cilovy_paragraf"] = new JsonArray(radky.OrderBy(r => r.Hex, StringComparer.Ordinal).Select(r => (JsonNode)$"[{r.Kotva}] {r.Text}").ToArray()),
                });
            }
        File.WriteAllText(vystup, vysledek.ToJsonString(new JsonSerializerOptions { WriteIndented = true, Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
        Console.WriteLine($"Dosié: {vysledek.Count} nálezů → {vystup}");
        return 0;
    }
}
