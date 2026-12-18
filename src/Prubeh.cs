using System.Net;
using System.Text;
using System.Text.Json.Nodes;

namespace PravoLean;

/// <summary>Stránka s průběhem formalizace: plán prací a stav kusů. Obnovuje se sama každou minutu.</summary>
public static class Prubeh
{
    public sealed record Radek(string Kus, string Paragrafy, string Stav, int Nalezu, string Chyba);

    static string E(string? s) => (s ?? "").Replace("&", "&amp;").Replace("<", "&lt;").Replace(">", "&gt;").Replace("\"", "&quot;");

    static string Znacka(string stav) => stav switch
    {
        "hotovo" or "prijato" => "<span class=\"z ok\">hotovo</span>",
        "probiha" or "bezi" => "<span class=\"z run\">běží</span>",
        "chyby" => "<span class=\"z err\">nepřijato</span>",
        "castecne" => "<span class=\"z part\">částečně</span>",
        "nelze" => "<span class=\"z na\">netýká se</span>",
        _ => "<span class=\"z wait\">čeká</span>",
    };

    public static string Html(JsonNode plan, IReadOnlyList<Radek> kusy, string prave, DateTime cas, JsonNode? vrstvy = null)
    {
        var prijato = kusy.Count(k => k.Stav == "prijato");
        var nalezu = kusy.Sum(k => k.Nalezu);
        var sb = new StringBuilder();
        sb.Append($$"""
            <!DOCTYPE html><html lang="cs"><head><meta charset="utf-8">
            <meta http-equiv="refresh" content="60">
            <title>Průběh: {{E(plan["nazev"]?.ToString())}}</title>
            <style>
            :root{color-scheme: dark}
            body{font:15px/1.5 -apple-system,system-ui,sans-serif;max-width:900px;margin:24px auto;padding:0 16px;background:#16181c;color:#e3e3e3}
            h2{font-size:17px;margin-top:28px;color:#fff}.ted{background:#1f2a3a;border-left:4px solid #4a90e2;padding:8px 12px;border-radius:4px}
            ol ol{list-style:none;padding-left:18px;font-size:14px;color:#bbb}
            h1{font-size:22px;margin:0 0 4px}.muted{color:#8a8f98;font-size:13px}
            ol{padding-left:22px}li{margin:4px 0}
            table{border-collapse:collapse;width:100%;font-size:14px}td,th{border-bottom:1px solid #2c3036;padding:5px 6px;text-align:left;vertical-align:top}
            .z{display:inline-block;padding:1px 8px;border-radius:10px;font-size:12px;color:#fff}
            .ok{background:#2e7d32}.run{background:#1e6fd9}.err{background:#c62828}.wait{background:#4a4f57}.part{background:#b7791f}.na{background:transparent;color:#777;border:1px solid #444}
            .bar{height:10px;background:#2c3036;border-radius:5px;overflow:hidden;margin:8px 0}.bar div{height:100%;background:#43a047}
            th.skupina{padding-top:16px;color:#fff;font-size:15px;border-bottom:1px solid #555}
            .chyba{color:#ef6b6b;font-size:12px}
            </style></head><body>
            <h1>{{E(plan["nazev"]?.ToString())}}</h1>
            <div class="muted">Aktualizováno {{cas.Day}}. {{cas.Month}}. {{cas.Year}} {{cas:HH:mm}}, stránka se obnoví každou minutu.</div>
            <p class="ted"><b>Claude teď:</b> {{E(plan["ted"]?.ToString() ?? "")}}</p>
            <p><b>Formalizace:</b> {{E(prave)}}</p>
            <h2>Plán</h2><ol>
            """);
        foreach (var k in plan["kroky"] as JsonArray ?? [])
        {
            sb.Append($"<li>{Znacka(k?["stav"]?.ToString() ?? "")} {E(k?["text"]?.ToString())}");
            if (k?["faze"] is JsonArray faze && faze.Count > 0)
            {
                sb.Append("<ol>");
                foreach (var f in faze) sb.Append($"<li>{Znacka(f?["stav"]?.ToString() ?? "")} {E(f?["text"]?.ToString())}</li>");
                sb.Append("</ol>");
            }
            sb.Append("</li>");
        }
        if (vrstvy?["skupiny"] is JsonArray skupiny && skupiny.Count > 0)
        {
            sb.Append($"</ol><h2>Vrstvy práva</h2><p class=\"muted\">{E(vrstvy["popis"]?.ToString())}</p>");
            sb.Append("<table><tr><th>Vrstva</th><th>Pro koho je závazná</th><th>Kontrola</th><th>Formalizace</th><th>Konflikty</th></tr>");
            foreach (var s in skupiny)
            {
                sb.Append($"<tr><th colspan=\"5\" class=\"skupina\">{E(s?["nazev"]?.ToString())}</th></tr>");
                foreach (var v in s?["vrstvy"] as JsonArray ?? [])
                    sb.Append($"<tr><td><b>{E(v?["nazev"]?.ToString())}</b><div class=\"muted\">{E(v?["popis"]?.ToString())}</div></td><td>{E(v?["zavaznost"]?.ToString())}</td><td>{Znacka(v?["kontrola"]?.ToString() ?? "")}</td><td>{Znacka(v?["formalizace"]?.ToString() ?? "")}</td><td>{Znacka(v?["konflikty"]?.ToString() ?? "")}</td></tr>");
            }
            sb.Append("</table><ol style=\"display:none\">");
        }
        sb.Append($"</ol><h2>Kusy správního řádu</h2><div>Přijato {prijato} / {kusy.Count}, nálezů celkem {nalezu}</div>");
        sb.Append($"<div class=\"bar\"><div style=\"width:{(kusy.Count == 0 ? 0 : prijato * 100 / kusy.Count)}%\"></div></div>");
        sb.Append("<table><tr><th>Kus</th><th>Paragrafy</th><th>Stav</th><th>Nálezů</th></tr>");
        foreach (var k in kusy)
            sb.Append($"<tr><td>{E(k.Kus)}</td><td>{E(k.Paragrafy)}</td><td>{Znacka(k.Stav)}{(k.Chyba.Length > 0 ? $"<div class=\"chyba\">{E(k.Chyba)}</div>" : "")}</td><td>{k.Nalezu}</td></tr>");
        sb.Append("</table></body></html>\n");
        return sb.ToString();
    }

    /// <summary>Čitelný seznam kotev kusu: "uvod", "par_1", "cl_10", "cast_2" → "úvod, § 1, čl. 10, část 2".
    /// Uvnitř jedné kotvy jsou mezery nezlomitelné, takže se řádek láme jen mezi kotvami.</summary>
    public static string Paragrafy(IEnumerable<string> kotvy) => string.Join(", ", kotvy.Select(k => (k switch
    {
        "uvod" => "úvod",
        _ when k.StartsWith("cast_") => "část " + k[5..],
        _ => Pravidla.Ustanoveni(k),
    }).Replace(' ', '\u00a0')));

    /// <summary>Zapíše stránku do složky formalizace podle plánu a souborů kusů.</summary>
    public static void Zapis(string slozkaPredpisu, IReadOnlyList<Formalizace.Kus> kusy, string prave)
    {
        var koren = Path.GetDirectoryName(Path.GetFullPath(slozkaPredpisu).TrimEnd('/'))!;
        var planSoubor = Path.Combine(koren, "plan.json");
        var plan = File.Exists(planSoubor) ? JsonNode.Parse(File.ReadAllText(planSoubor))! : new JsonObject { ["nazev"] = "Formalizace", ["kroky"] = new JsonArray() };
        var radky = new List<Radek>();
        for (var i = 0; i < kusy.Count; i++)
        {
            var c = (i + 1).ToString("00");
            var pars = Paragrafy(kusy[i].Paragrafy);
            var json = Path.Combine(slozkaPredpisu, "kusy", $"kus{c}.json");
            var chyby = Path.Combine(slozkaPredpisu, "kusy", $"kus{c}.chyby.txt");
            int Nalezu(string f) => (JsonNode.Parse(File.ReadAllText(f))?["nalezy"] as JsonArray)?.Count ?? 0;
            var pulA = Path.Combine(slozkaPredpisu, "kusy", $"kus{c}a.json");
            var pulB = Path.Combine(slozkaPredpisu, "kusy", $"kus{c}b.json");
            if (File.Exists(json))
                radky.Add(new(c, pars, "prijato", Nalezu(json), ""));
            else if (File.Exists(pulA) && File.Exists(pulB))
                radky.Add(new(c, pars, "prijato", Nalezu(pulA) + Nalezu(pulB), ""));
            else if (prave.Contains($"kus {c}/"))
                radky.Add(new(c, pars, "bezi", 0, ""));
            else if (File.Exists(chyby))
                radky.Add(new(c, pars, "chyby", 0, File.ReadLines(chyby).FirstOrDefault() ?? ""));
            else radky.Add(new(c, pars, "ceka", 0, ""));
        }
        var vrstvySoubor = Path.Combine(koren, "vrstvy.json");
        var vrstvy = File.Exists(vrstvySoubor) ? JsonNode.Parse(File.ReadAllText(vrstvySoubor)) : null;
        File.WriteAllText(Path.Combine(koren, "prubeh.html"), Html(plan, radky, prave, DateTime.Now, vrstvy));
        // Počty jsou i ve složce předpisu, souběžné převody víc předpisů si je tam nepřepisují (server/formalizace.sh).
        var souhrn = new JsonObject
        {
            ["celkem"] = radky.Count,
            ["prijato"] = radky.Count(r => r.Stav == "prijato"),
            ["neprijato"] = new JsonArray([.. radky.Where(r => r.Stav == "chyby").Select(r => (JsonNode)r.Kus)]),
            ["nalezu"] = radky.Sum(r => r.Nalezu),
            ["prave"] = prave,
            ["cas"] = DateTime.Now.ToString("s"),
        }.ToJsonString();
        File.WriteAllText(Path.Combine(koren, "prubeh.json"), souhrn);
        File.WriteAllText(Path.Combine(slozkaPredpisu, "prubeh.json"), souhrn);
        Live.Zapis(koren, slozkaPredpisu, radky, prave);
    }
}
