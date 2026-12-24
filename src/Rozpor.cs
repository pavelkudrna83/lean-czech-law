using System.Diagnostics;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace PravoLean;

/// <summary>
/// Srovnání dvou převedených ustanovení v Leanu. Model napíše most: společný popis případu a převod do vstupů obou zákonů.
/// Pravidla sám neopisuje, volá hotové funkce obou kusů. Věta v mostu pak na konkrétním případu ukáže, že oba zákony vedou
/// k různému, nebo ke stejnému výsledku. Rozpor nakonec proti textu zákonů posoudí druhý dotaz, který most nezná.
/// </summary>
public static partial class Rozpor
{
    /// <summary>Jedna strana srovnání: citace zákona, jméno modulu, kód Lean, text kusu a paragrafy, o které jde.</summary>
    public sealed record Strana(string Citace, string Modul, string Lean, IReadOnlyList<string> Text, string Kotva);

    public sealed record Most(string Verdikt, string Popis, string Lean, string Chybi);

    public static readonly string[] Verdikty = ["rozpor", "soulad", "nesouvisi", "nejde_zapsat"];

    static string PromptStrana(string jmeno, Strana s) => $"""
        ZÁKON {jmeno}: {s.Citace}, jde hlavně o {s.Kotva}. Modul {s.Modul}.
        Text (kotva, tabulátor, text):
        {string.Join("\n", s.Text)}

        Převod do Lean:
        {s.Lean}
        """;

    public static string Prompt(string modul, Strana a, Strana b) => $$"""
        Máš dva převedené české předpisy. Zjisti, jestli existuje případ, na který míří pravidla obou a ve kterém vedou k jinému
        výsledku (jiná lhůta, jeden dovoluje a druhý zakazuje, jiná částka, jiný příslušný orgán). Dokaž to v Lean 4.

        Verdikt je jeden z těchto:
        - "rozpor": existuje společný případ s různým výsledkem. Patří sem i dvojice obecný a zvláštní zákon, napiš to do popisu.
        - "soulad": pravidla řeší stejný případ a vedou ke stejnému výsledku, nebo se doplňují.
        - "nesouvisi": pravidla nemají společný případ.
        - "nejde_zapsat": společný případ v textu je, ale převody do Lean ho nedovolí porovnat. Do pole chybi napiš přesně, co v nich chybí.

        U verdiktu rozpor a soulad napiš soubor Lean:
          import {{a.Modul}}
          import {{b.Modul}}
          namespace {{modul}}
          -- structure Pripad: společný popis případu slovy, kterým rozumí obě strany
          -- def doA, def doB: převod případu na vstupy pravidel zákona A a zákona B
          -- inductive nebo jiný společný typ výsledku, když mají strany různé typy
          -- theorem rozpor_… nebo soulad_…: konkrétní případ a výsledek obou stran, důkaz `by decide +kernel`
          end {{modul}}
        Pravidla zákonů neopisuj. Věta musí volat funkce {{a.Modul}}.Kroky.… i {{b.Modul}}.Kroky.…. Když má pravidlo tvar Pravidlo,
        tvrď i dopada = true. Nepoužívej sorry, axiom ani native_decide. Rozpor nehledej za každou cenu, raději soulad než vymyšlený rozpor.

        {{PromptStrana("A", a)}}

        {{PromptStrana("B", b)}}

        Odpověz jen objektem JSON: {"verdikt": "rozpor|soulad|nesouvisi|nejde_zapsat", "popis": "<dvě až čtyři věty pro laika s konkrétním případem>",
        "lean": "<celý soubor nebo prázdné>", "chybi": "<co v převodech chybí nebo prázdné>"}
        """;

    public static Most? Parse(string odpoved)
    {
        var (od, konec) = (odpoved.IndexOf('{'), odpoved.LastIndexOf('}'));
        if (od < 0 || konec <= od) return null;
        try
        {
            var n = JsonNode.Parse(odpoved[od..(konec + 1)]);
            var verdikt = n?["verdikt"]?.ToString() ?? "";
            return Verdikty.Contains(verdikt) ? new Most(verdikt, n?["popis"]?.ToString() ?? "", n?["lean"]?.ToString() ?? "", n?["chybi"]?.ToString() ?? "") : null;
        }
        catch (JsonException) { return null; }
    }

    [GeneratedRegex(@"theorem\s+\w+(.*?):=\s*by", RegexOptions.Singleline)]
    private static partial Regex VetaRe();

    /// <summary>Chyby mostu před překladem: chybějící kód, zakázaná konstrukce, a tvrzení, které nesahá na pravidla obou zákonů.</summary>
    public static List<string> Kontrola(Most m, Strana a, Strana b)
    {
        if (m.Verdikt == "nejde_zapsat") return m.Chybi.Trim().Length < 15 ? ["pole chybi neříká, co v převodech chybí"] : [];
        if (m.Verdikt == "nesouvisi") return [];
        var chyby = Formalizace.Audit(m.Lean).Select(z => "Lean: zakázaná konstrukce " + z).ToList();
        foreach (var s in new[] { a, b })
            if (!m.Lean.Contains("import " + s.Modul)) chyby.Add($"Lean: chybí import {s.Modul}");
            else if (!Regex.IsMatch(m.Lean, Regex.Escape(s.Modul) + @"\.Kroky\b|open[^\n]*" + Regex.Escape(s.Modul))) chyby.Add($"Lean: nevolá pravidla {s.Modul}.Kroky");
        if (!VetaRe().IsMatch(m.Lean)) chyby.Add("Lean: chybí věta s konkrétním případem");
        return chyby;
    }

    public static string PromptPosudku(Strana a, Strana b, string popis) => $$"""
        Posuď, jestli mezi dvěma ustanoveními českého práva je skutečný rozpor. Vycházej jen z textu níže.
        Tvrzení: {{popis}}

        - "skutecny": tvrzení odpovídá textu obou předpisů, oba míří na stejný případ a výsledek se liší.
        - "vyresen_prednosti": výsledek se liší, ale je zřejmé, který předpis má přednost (zvláštní před obecným, výslovný odkaz).
        - "neni": případ není společný, nebo tvrzení text neříká.

        {{a.Citace}}:
        {{string.Join("\n", a.Text)}}

        {{b.Citace}}:
        {{string.Join("\n", b.Text)}}

        Odpověz jen objektem JSON: {"posudek": "skutecny|vyresen_prednosti|neni", "duvod": "<jedna až dvě věty>"}
        """;

    /// <summary>
    /// rozpor &lt;zadání.json&gt; &lt;výstup.json&gt;: srovná dvojici převedených kusů. Spouští se ve složce, kde lean/ obsahuje oba moduly.
    /// Zadání: {"id", "a": {"citace", "modul", "text", "kotva", "paragrafy"}, "b": {…}}, text je soubor TSV předpisu.
    /// </summary>
    public static int Spust(string[] args)
    {
        var z = JsonNode.Parse(File.ReadAllText(args[0]))!;
        Strana Nacti(JsonNode s)
        {
            var modul = s["modul"]!.ToString();
            var paragrafy = s["paragrafy"]!.AsArray().Select(p => p!.ToString()).ToHashSet();
            return new Strana(s["citace"]!.ToString(), modul, File.ReadAllText(Path.Combine("lean", modul.Replace('.', '/') + ".lean")),
                [.. File.ReadLines(s["text"]!.ToString()).Where(r => paragrafy.Contains(Formalizace.Paragraf(r.Split('\t')[0])))], s["kotva"]!.ToString());
        }
        var (a, b) = (Nacti(z["a"]!), Nacti(z["b"]!));
        var id = z["id"]!.ToString();
        var modul = "Pravo.Mosty.M" + Regex.Replace(id, "[^A-Za-z0-9]", "");
        var url = Environment.GetEnvironmentVariable("CLAUDEPOOL") ?? "http://127.0.0.1:8765";
        var lake = Environment.GetEnvironmentVariable("LAKE") ?? "/opt/homebrew/bin/lake";
        var model = Environment.GetEnvironmentVariable("ROZPOR_MODEL") is { Length: > 0 } m ? m : "opus";
        using var http = new HttpClient { Timeout = TimeSpan.FromMinutes(20) };
        void Pockej() => Brzda.Pockej(http, url);
        Most? most = null;
        List<string> chyby = [];
        var pokusu = 0;
        var jmeno = "pravo-rozpor-" + id;
        try
        {
            var rozhovor = new Rozhovor(http, url, jmeno, Prompt(modul, a, b), model, Pockej, bezNastroju: true);
            string? pokyn = null;
            for (pokusu = 1; pokusu <= 4; pokusu++)
            {
                var odp = rozhovor.Zeptej(pokyn);
                if (odp.Status != 200) { chyby = [$"model {odp.Status}"]; break; }
                most = Parse(odp.Text);
                chyby = most is null ? ["odpověď není objekt JSON s platným verdiktem"] : Kontrola(most, a, b);
                if (chyby.Count == 0 && most!.Verdikt is "rozpor" or "soulad") chyby = Preloz(lake, modul, most!.Lean);
                Console.WriteLine($"  pokus {pokusu}: {most?.Verdikt} {(chyby.Count == 0 ? "přijato" : chyby[0].Split('\n').Last())}");
                if (chyby.Count == 0) break;
                pokyn = "Výstup neprošel. Oprav chyby a pošli znovu celý objekt JSON. Verdikt smíš změnit:\n" + string.Join("\n", chyby);
            }
        }
        finally { Llm.Konec(http, url, jmeno); }
        var o = new JsonObject
        {
            ["id"] = id, ["prijato"] = chyby.Count == 0, ["pokusu"] = pokusu, ["model"] = model, ["verdikt"] = most?.Verdikt, ["popis"] = most?.Popis,
            ["chybi"] = most?.Chybi, ["chyby"] = new JsonArray([.. chyby.Select(c => (JsonNode)c)]), ["lean"] = most?.Lean,
        };
        if (chyby.Count == 0 && most!.Verdikt == "rozpor")
            try
            {
                var odp = new Rozhovor(http, url, jmeno + "-posudek", PromptPosudku(a, b, most.Popis), "opus", Pockej, bezNastroju: true).Zeptej();
                var (od, konec) = (odp.Text.IndexOf('{'), odp.Text.LastIndexOf('}'));
                if (odp.Status == 200 && od >= 0 && konec > od) o["posudek"] = JsonNode.Parse(odp.Text[od..(konec + 1)]);
            }
            catch (JsonException) { }
            finally { Llm.Konec(http, url, jmeno + "-posudek"); }
        File.WriteAllText(args[1], o.ToJsonString(new JsonSerializerOptions { WriteIndented = true, Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
        Console.WriteLine($"{id}: {(chyby.Count == 0 ? most!.Verdikt : "nepřijato")} {o["posudek"]?["posudek"]}");
        return chyby.Count == 0 ? 0 : 1;
    }

    static List<string> Preloz(string lake, string modul, string lean)
    {
        var soubor = Path.Combine("lean", modul.Replace('.', '/') + ".lean");
        Directory.CreateDirectory(Path.GetDirectoryName(soubor)!);
        File.WriteAllText(soubor, lean);
        using var p = Process.Start(new ProcessStartInfo(lake, "build " + modul) { WorkingDirectory = "lean", RedirectStandardOutput = true, RedirectStandardError = true })!;
        var (v, e) = (p.StandardOutput.ReadToEndAsync(), p.StandardError.ReadToEndAsync());
        p.WaitForExit();
        return p.ExitCode == 0 ? [] : ["Lean build:\n" + string.Join("\n", (v.Result + e.Result).Split('\n').Where(r => r.Contains("error")).Take(25))];
    }
}
