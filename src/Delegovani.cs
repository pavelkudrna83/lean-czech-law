using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace PravoLean;

/// <summary>
/// Delegování převodu dobrovolníkům (docs/index-ustanoveni.md, kapitola 6): zadání úkolu s otisky vstupu,
/// kontrola odevzdávky, která je stejná u dobrovolníka i u nás, a porovnání faktů dvou nezávislých převodů.
/// Kontrola odevzdávku jen čte. Lean z ní se builduje zvlášť v kontejneru bez sítě (server/prijem.sh).
/// </summary>
public static partial class Delegovani
{
    static readonly JsonSerializerOptions Zapis = new() { WriteIndented = true, Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping };

    /// <summary>Otisk vstupu kusu: SHA-256 jeho řádků (kotva, tabulátor, text). Dokazuje, že dobrovolník převáděl skutečný text e-Sbírky.</summary>
    public static string Otisk(Formalizace.Kus kus) =>
        Convert.ToHexStringLower(SHA256.HashData(Encoding.UTF8.GetBytes(string.Join("\n", kus.Radky))))[..16];

    [GeneratedRegex(@"(#eval|#exit|#print|run_cmd|run_tac|run_elab|\bmacro\b|\bmacro_rules\b|\bsyntax\b|\belab\b|\belab_rules\b|\binitialize\b|\bbuiltin_initialize\b|\bIO\b|@\[\s*extern|@\[\s*implemented_by|set_option)")]
    private static partial Regex NebezpecneRe();

    [GeneratedRegex(@"^\s*import\s+(\S+)", RegexOptions.Multiline)]
    private static partial Regex ImportRe();

    /// <summary>
    /// Statický filtr Leanu od cizího člověka: konstrukce, které při buildu spouštějí kód nebo mění prostředí,
    /// a importy mimo náš základ. Doplňuje Formalizace.Audit (sorry, axiom a podobně).
    /// </summary>
    public static List<string> StatickyFiltr(string lean)
    {
        var bez = Regex.Replace(lean, @"/-.*?-/", "", RegexOptions.Singleline);
        bez = Regex.Replace(bez, @"--[^\n]*", "");
        var chyby = NebezpecneRe().Matches(bez).Select(m => "zakázaná konstrukce " + m.Value.Trim()).Distinct().ToList();
        chyby.AddRange(ImportRe().Matches(bez).Select(m => m.Groups[1].Value)
            .Where(i => !i.StartsWith("Pravo.Spravni.", StringComparison.Ordinal) && i is not ("Pravo.Spravni" or "Pravo.Cas" or "Pravo.Pravidlo"))
            .Select(i => "nepovolený import " + i));
        chyby.AddRange(Formalizace.Audit(lean).Select(z => "zakázaná konstrukce " + z));
        return chyby;
    }

    /// <summary>Paragrafy kusu (nebo články, části a body), které popis vůbec nezmiňuje v ustanoveni..</summary>
    public static List<string> Nepokryte(Formalizace.Kus kus, string flowbiz)
    {
        var zminene = flowbiz.Split('\n').SelectMany(r => Flowbiz.Tagy(r)).Where(t => t.Klic == "ustanoveni")
            .Select(t => t.Hodnota.Split('-')[0]).ToHashSet();
        return [.. kus.Paragrafy.Where(p => !zminene.Contains(Flowbiz.Ustanoveni(p)))];
    }

    public sealed record Fakta(SortedSet<string> Lhuty, SortedSet<string> Akteri, int Podminek, int Selhani, int Cekani);

    [GeneratedRegex(@"AT MOST\s+(\d+)\s+(\w+)")]
    private static partial Regex LhutaRe();

    /// <summary>Fakta popisu po paragrafech: lhůty, aktéři a počet větvení, selhání a čekání. Ustanovení se dědí z nadřazeného bloku.</summary>
    public static SortedDictionary<string, Fakta> FaktaPopisu(string flowbiz)
    {
        var vysledek = new SortedDictionary<string, Fakta>(StringComparer.Ordinal);
        var bloky = new List<(int Uroven, string? Ust)>();
        foreach (var radek in flowbiz.Split('\n'))
        {
            var obsah = radek.Trim();
            if (obsah.Length == 0 || obsah.StartsWith("//", StringComparison.Ordinal)) continue;
            var uroven = radek.Length - radek.TrimStart().Length;
            while (bloky.Count > 0 && bloky[^1].Uroven >= uroven) bloky.RemoveAt(bloky.Count - 1);
            var tagy = Flowbiz.Tagy(obsah).ToList();
            var ust = tagy.Where(t => t.Klic == "ustanoveni").Select(t => t.Hodnota).FirstOrDefault()
                ?? bloky.Select(b => b.Ust).LastOrDefault(u => u is not null);
            bloky.Add((uroven, ust));
            if (ust is null) continue;
            var par = ust.Split('-')[0];
            if (!vysledek.TryGetValue(par, out var f)) vysledek[par] = f = new Fakta([], [], 0, 0, 0);
            if (LhutaRe().Match(obsah) is { Success: true } m) f.Lhuty.Add($"{m.Groups[1].Value} {m.Groups[2].Value}");
            foreach (var a in tagy.Where(t => t.Klic == "actor").Select(t => t.Hodnota)) f.Akteri.Add(a);
            vysledek[par] = f with
            {
                Podminek = f.Podminek + (obsah.StartsWith("IF ", StringComparison.Ordinal) || obsah.StartsWith("ELSE IF ", StringComparison.Ordinal) ? 1 : 0),
                Selhani = f.Selhani + (obsah == "FAIL" || obsah.StartsWith("FAIL ", StringComparison.Ordinal) ? 1 : 0),
                Cekani = f.Cekani + (obsah.StartsWith("WAIT UNTIL", StringComparison.Ordinal) ? 1 : 0),
            };
        }
        return vysledek;
    }

    public sealed record Shoda(string Paragraf, bool Pokryti, bool Lhuty, bool Akteri, bool Vetveni);

    /// <summary>Porovná fakta dvou převodů po paragrafech, které měly převést oba.</summary>
    public static List<Shoda> Porovnej(IEnumerable<string> paragrafy, IDictionary<string, Fakta> a, IDictionary<string, Fakta> b) =>
    [
        .. paragrafy.Select(Flowbiz.Ustanoveni).Select(p =>
        {
            var fa = a.TryGetValue(p, out var x) ? x : null;
            var fb = b.TryGetValue(p, out var y) ? y : null;
            if (fa is null || fb is null) return new Shoda(p, false, false, false, false);
            return new Shoda(p, true, fa.Lhuty.SetEquals(fb.Lhuty), fa.Akteri.SetEquals(fb.Akteri),
                fa.Podminek == fb.Podminek && fa.Selhani == fb.Selhani && fa.Cekani == fb.Cekani);
        }),
    ];

    static List<Formalizace.Kus> KusyPredpisu(string text, string slozka) =>
        Formalizace.Kusy(File.ReadLines(text), 7000, Formalizace.NastaveniSlozky(slozka).RucneHotove);

    /// <summary>ukol &lt;text.tsv&gt; &lt;složka&gt; &lt;od&gt; &lt;do&gt; &lt;výstup.json&gt;: zadání úkolu na kusy od–do s otisky vstupu a verzí slovníku.</summary>
    public static int Ukol(string[] args)
    {
        var (text, slozka, od, doKusu, vystup) = (args[0], args[1], int.Parse(args[2]), int.Parse(args[3]), args[4]);
        var predpis = Formalizace.NastaveniSlozky(slozka);
        var kusy = KusyPredpisu(text, slozka);
        var ukol = new JsonObject
        {
            ["id"] = $"{predpis.Slozka}-{od:00}-{doKusu:00}",
            ["predpis"] = predpis.Citace,
            ["slozka"] = predpis.Slozka,
            ["zneni_k"] = "2026-12-15",
            ["model"] = "opus",
            ["slovnik"] = Slovnik.Nacti(Path.Combine(Path.GetDirectoryName(Path.GetFullPath(slozka))!, "slovnik.json")).Otisk,
            ["kusy"] = new JsonObject([.. Enumerable.Range(od, doKusu - od + 1).Where(i => i <= kusy.Count)
                .Select(i => KeyValuePair.Create(i.ToString("00"), (JsonNode?)new JsonObject
                {
                    ["otisk"] = Otisk(kusy[i - 1]),
                    ["paragrafy"] = new JsonArray([.. kusy[i - 1].Paragrafy.Select(p => (JsonNode)p)]),
                }))]),
        };
        Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(vystup))!);
        File.WriteAllText(vystup, ukol.ToJsonString(Zapis));
        Console.WriteLine($"Úkol {ukol["id"]}: {((JsonObject)ukol["kusy"]!).Count} kusů, zapsán do {vystup}");
        return 0;
    }

    /// <summary>
    /// kontrola-odevzdavky &lt;úkol.json&gt; &lt;text.tsv&gt; &lt;adresář odevzdávky&gt;: zkontroluje odevzdávku bez spouštění čehokoli z ní.
    /// Adresář má kusy/kusNN.flowbiz a lean/KusNN.lean (kus rozpůlený na NNa a NNb, i opakovaně, je v pořádku). Vrátí 1, když něco neprojde.
    /// </summary>
    public static int Kontrola(string[] args)
    {
        var (ukolSoubor, text, adresar) = (args[0], args[1], args[2]);
        var ukol = JsonNode.Parse(File.ReadAllText(ukolSoubor))!;
        var slozka = Path.Combine(Path.GetDirectoryName(Path.GetFullPath(text))!);
        var kusy = KusyPredpisu(text, slozka);
        var chyby = new List<string>();
        foreach (var (cislo, zadani) in ((JsonObject)ukol["kusy"]!).Select(p => (p.Key, p.Value!)))
        {
            var kus = kusy[int.Parse(cislo) - 1];
            if (Otisk(kus) != zadani["otisk"]!.GetValue<string>()) { chyby.Add($"kus {cislo}: vstup neodpovídá e-Sbírce"); continue; }
            bool MaPopis(string c) => File.Exists(Path.Combine(adresar, "kusy", $"kus{c}.flowbiz"));
            var casti = Formalizace.Casti(cislo, MaPopis);
            if (!Formalizace.Prijaty(cislo, MaPopis)) { chyby.Add($"kus {cislo}: chybí popis"); continue; }
            var popis = string.Join("\n", casti.Select(c => File.ReadAllText(Path.Combine(adresar, "kusy", $"kus{c}.flowbiz"))));
            var kotvy = kus.Radky.Select(r => r.Split('\t')[0]).ToHashSet();
            foreach (var c in casti)
            {
                var leanSoubor = Path.Combine(adresar, "lean", $"Kus{c}.lean");
                if (!File.Exists(leanSoubor)) { chyby.Add($"kus {c}: chybí Lean"); continue; }
                var lean = File.ReadAllText(leanSoubor);
                chyby.AddRange(StatickyFiltr(lean).Select(z => $"kus {c} Lean: {z}"));
                chyby.AddRange(Flowbiz.Kontrola(File.ReadAllText(Path.Combine(adresar, "kusy", $"kus{c}.flowbiz")), kotvy, Flowbiz.LeanKroky(lean))
                    .Select(z => $"kus {c} popis: {z}"));
            }
            chyby.AddRange(Nepokryte(kus, popis).Select(p => $"kus {cislo}: {p} není v popisu"));
        }
        foreach (var c in chyby) Console.WriteLine("  ✗ " + c);
        Console.WriteLine(chyby.Count == 0 ? "Odevzdávka prošla kontrolou." : $"Odevzdávka neprošla: {chyby.Count} chyb.");
        return chyby.Count == 0 ? 0 : 1;
    }

    /// <summary>porovnej-odevzdavky &lt;úkol.json&gt; &lt;adresář A&gt; &lt;adresář B&gt;: shoda faktů dvou převodů po paragrafech.</summary>
    public static int PorovnejOdevzdavky(string[] args)
    {
        var ukol = JsonNode.Parse(File.ReadAllText(args[0]))!;
        static SortedDictionary<string, Fakta> Nacti(string adresar) =>
            FaktaPopisu(string.Join("\n", Directory.GetFiles(Path.Combine(adresar, "kusy"), "kus*.flowbiz").Order().Select(File.ReadAllText)));
        var (a, b) = (Nacti(args[1]), Nacti(args[2]));
        var paragrafy = ((JsonObject)ukol["kusy"]!).SelectMany(p => ((JsonArray)p.Value!["paragrafy"]!).Select(x => x!.GetValue<string>())).ToList();
        var shody = Porovnej(paragrafy, a, b);
        foreach (var s in shody.Where(s => !(s.Pokryti && s.Lhuty && s.Akteri && s.Vetveni)))
            Console.WriteLine($"  {s.Paragraf}: " + string.Join(", ", new[] { (s.Pokryti, "pokrytí"), (s.Lhuty, "lhůty"), (s.Akteri, "aktéři"), (s.Vetveni, "větvení") }.Where(x => !x.Item1).Select(x => x.Item2)));
        int Pocet(Func<Shoda, bool> f) => shody.Count(f);
        Console.WriteLine($"Paragrafů {shody.Count}: pokrytí {Pocet(s => s.Pokryti)}, lhůty {Pocet(s => s.Lhuty)}, aktéři {Pocet(s => s.Akteri)}, větvení {Pocet(s => s.Vetveni)}");
        return 0;
    }
}
