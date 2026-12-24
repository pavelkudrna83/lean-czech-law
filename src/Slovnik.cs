using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace PravoLean;

/// <summary>
/// Omezený společný slovník pojmů pro obarvení ustanovení (docs/index-ustanoveni.md). Každá osa (kdo, ukon, predmet,
/// modalita) je strom atomů zapsaný jako mapa atom → nadřazený atom (null u kořene). Hledá se na zvolené hloubce stromu.
/// </summary>
public sealed class Slovnik
{
    public static readonly string[] Osy = ["kdo", "ukon", "predmet", "modalita"];

    readonly Dictionary<string, Dictionary<string, string?>> osy;

    /// <summary>Vysvětlení atomů, které by šly pochopit různě (osa → atom → věta). Je jen v zadání, otisk nemění.</summary>
    readonly Dictionary<string, Dictionary<string, string>> popisy;

    Slovnik(Dictionary<string, Dictionary<string, string?>> osy, Dictionary<string, Dictionary<string, string>> popisy) => (this.osy, this.popisy) = (osy, popisy);

    public static Slovnik Z(JsonNode json)
    {
        var osy = new Dictionary<string, Dictionary<string, string?>>();
        foreach (var (osa, atomy) in json["osy"]!.AsObject())
            osy[osa] = atomy!.AsObject().ToDictionary(a => a.Key, a => a.Value?.GetValue<string>());
        var popisy = (json["popisy"] as JsonObject ?? []).ToDictionary(o => o.Key, o => o.Value!.AsObject().ToDictionary(a => a.Key, a => a.Value!.GetValue<string>()));
        return new Slovnik(osy, popisy);
    }

    public static Slovnik Nacti(string soubor) => Z(JsonNode.Parse(File.ReadAllText(soubor))!);

    public bool Zna(string osa, string atom) => osy.TryGetValue(osa, out var a) && a.ContainsKey(atom);

    /// <summary>Cesta od kořene k atomu. Neznámý atom je sám sobě kořenem.</summary>
    public List<string> Cesta(string osa, string atom)
    {
        var cesta = new List<string> { atom };
        if (!osy.TryGetValue(osa, out var a)) return cesta;
        var videno = new HashSet<string> { atom };
        while (a.TryGetValue(cesta[0], out var nad) && nad is not null && videno.Add(nad)) cesta.Insert(0, nad);
        return cesta;
    }

    public int Hloubka(string osa, string atom) => Cesta(osa, atom).Count - 1;

    /// <summary>Předek atomu na dané hloubce. Mělčí atom zůstává sám sebou.</summary>
    public string Na(string osa, string atom, int hloubka)
    {
        var c = Cesta(osa, atom);
        return c[Math.Min(hloubka, c.Count - 1)];
    }

    /// <summary>Značky os slovníku v řádku FlowBizSpec, jejichž atom slovník nezná.</summary>
    public List<string> Nezname(string radek) =>
        Flowbiz.Tagy(radek).Where(t => Osy.Contains(t.Klic) && !Zna(t.Klic, t.Hodnota)).Select(t => $"{t.Klic}..{t.Hodnota}").ToList();

    public string Json() => new JsonObject
    {
        ["osy"] = new JsonObject(osy.OrderBy(o => o.Key, StringComparer.Ordinal).Select(o => KeyValuePair.Create<string, JsonNode?>(o.Key,
            new JsonObject(o.Value.OrderBy(a => a.Key, StringComparer.Ordinal).Select(a => KeyValuePair.Create<string, JsonNode?>(a.Key, a.Value is null ? null : JsonValue.Create(a.Value)))))))
    }.ToJsonString();

    /// <summary>Otisk obsahu slovníku. Obarvení nese otisk slovníku, ze kterého vzniklo.</summary>
    public string Otisk => Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(Json())))[..12].ToLowerInvariant();

    public IEnumerable<string> Atomy(string osa) => osy.TryGetValue(osa, out var a) ? a.Keys : [];

    public int MaxHloubka => osy.SelectMany(o => o.Value.Keys.Select(a => Hloubka(o.Key, a))).DefaultIfEmpty(0).Max();

    /// <summary>Slovník pro prompt: osa jako nadpis a pod ní atomy se svým nadřazeným atomem.</summary>
    public string VPromptu()
    {
        var sb = new StringBuilder();
        foreach (var (osa, atomy) in osy)
        {
            sb.Append("## ").Append(osa).Append('\n');
            foreach (var (atom, nad) in atomy) sb.Append("- ").Append(atom).Append(nad is null ? "" : $" (pod {nad})").Append(popisy.GetValueOrDefault(osa)?.GetValueOrDefault(atom) is { } p ? ": " + p : "").Append('\n');
        }
        return sb.ToString();
    }
}

/// <summary>Jedna situace z ustanovení: kdo dělá jaký úkon s jakým předmětem, s jakou modalitou a lhůtou.</summary>
public sealed record Situace(string Predpis, string Ustanoveni, string Kdo, string Ukon, string Predmet, string? Modalita, string? Lhuta);

/// <summary>Výsledek hledání kandidátů: dvojice ve stejné skupině indexu a dvojice, které prošly sítem.</summary>
public sealed record Kandidati(List<(Situace A, Situace B)> VeSkupine, List<(Situace A, Situace B)> PoSitu)
{
    public int VeSkupinach => VeSkupine.Count;
}

/// <summary>
/// Deterministické obarvení ustanovení z popisu ve FlowBizSpec a hledání kandidátů na konflikt.
/// Situaci tvoří každý řádek se značkou ukon..; ustanoveni.., actor.. a kdo.. se dědí z nadřazených bloků.
/// </summary>
public static partial class Obarveni
{
    [GeneratedRegex(@"\bAT MOST (\d+) (days?|months?|years?|hours?|weeks?)\b")]
    private static partial Regex LhutaRe();

    static readonly string[] ZnackySlovniku = ["kdo", "ukon", "predmet", "modalita"];

    public static List<Situace> Situace(string predpis, string popis)
    {
        var vysledek = new List<Situace>();
        var bloky = new List<(int Uroven, string? Ust, string? Kdo)>();
        foreach (var radek in popis.Split('\n'))
        {
            var obsah = radek.Trim();
            if (obsah.Length == 0 || obsah.StartsWith("//", StringComparison.Ordinal)) continue;
            var uroven = radek.Length - radek.TrimStart().Length;
            while (bloky.Count > 0 && bloky[^1].Uroven >= uroven) bloky.RemoveAt(bloky.Count - 1);

            var tagy = Flowbiz.Tagy(obsah).GroupBy(t => t.Klic).ToDictionary(g => g.Key, g => g.First().Hodnota);
            var ust = tagy.GetValueOrDefault("ustanoveni") ?? bloky.Select(b => b.Ust).LastOrDefault(u => u is not null);
            var kdo = tagy.GetValueOrDefault("kdo") ?? tagy.GetValueOrDefault("actor") ?? bloky.Select(b => b.Kdo).LastOrDefault(k => k is not null);
            bloky.Add((uroven, ust, kdo));

            if (!tagy.TryGetValue("ukon", out var ukon)) continue;
            var lhuta = LhutaRe().Match(obsah) is { Success: true } m ? $"{m.Groups[1].Value} {m.Groups[2].Value}" : null;
            vysledek.Add(new Situace(predpis, ust ?? "", kdo ?? "", ukon, tagy.GetValueOrDefault("predmet") ?? "", tagy.GetValueOrDefault("modalita"), lhuta));
        }
        return vysledek;
    }

    /// <summary>Paragraf z hodnoty značky ustanovení (par24-odst1-pisma → par24).</summary>
    public static string Paragraf(string ustanoveni) => ustanoveni.Split('-')[0];

    /// <summary>
    /// Dvojice situací se stejným kdo, úkonem a předmětem na dané hloubce slovníku. Dvojice uvnitř jednoho paragrafu
    /// téhož předpisu se nepočítají. Síto pustí dál jen dvojice, které se liší modalitou nebo lhůtou (obě strany ji mají).
    /// </summary>
    public static Kandidati Kandidati(IEnumerable<Situace> situace, Slovnik slovnik, int hloubka)
    {
        var veSkupine = new List<(Situace, Situace)>();
        var poSitu = new List<(Situace, Situace)>();
        var skupiny = situace.GroupBy(s => (slovnik.Na("kdo", s.Kdo, hloubka), slovnik.Na("ukon", s.Ukon, hloubka), slovnik.Na("predmet", s.Predmet, hloubka)));
        foreach (var g in skupiny)
        {
            var clenove = g.ToList();
            for (var i = 0; i < clenove.Count; i++)
                for (var j = i + 1; j < clenove.Count; j++)
                {
                    var (a, b) = (clenove[i], clenove[j]);
                    if (a.Predpis == b.Predpis && Paragraf(a.Ustanoveni) == Paragraf(b.Ustanoveni)) continue;
                    veSkupine.Add((a, b));
                    if (Lisi(a.Modalita, b.Modalita) || Lisi(a.Lhuta, b.Lhuta)) poSitu.Add((a, b));
                }
        }
        return new Kandidati(veSkupine, poSitu);
    }

    static bool Lisi(string? a, string? b) => a is not null && b is not null && a != b;

    /// <summary>Řádek bez značek slovníku a bez koncových mezer.</summary>
    static string BezZnacek(string radek)
    {
        var r = radek;
        foreach (var (klic, hodnota) in Flowbiz.Tagy(radek).Where(t => ZnackySlovniku.Contains(t.Klic)))
            r = Regex.Replace(r, @"\s*" + Regex.Escape($"{klic}..{hodnota}") + @"(?![\p{L}\p{N}])", "");
        return r.TrimEnd();
    }

    /// <summary>Popis, do kterého obarvení doplňuje značky. Kus s větnou kostrou je už má, ale z jiného slovníku (slovnik-kostra.json),
    /// proto se před obarvením vynechají a index zůstává v jednom slovníku.</summary>
    public static string Podklad(string popis) => string.Join('\n', popis.TrimEnd('\n').Split('\n').Select(BezZnacek));

    /// <summary>Ověří, že obarvený popis se od původního liší jen přidanými značkami slovníku.</summary>
    /// <summary>Řádky popisu s pořadovým číslem od jedné, pro řádkový formát obarvení.</summary>
    public static string Ocislovane(string popis) =>
        string.Join('\n', popis.TrimEnd('\n').Split('\n').Select((r, i) => $"{i + 1}: {r}"));

    [GeneratedRegex(@"\b(?:kdo|ukon|predmet|modalita)\.\.[a-z0-9-]+")]
    private static partial Regex ZnackaSlovnikuRe();

    /// <summary>
    /// Řádkový formát obarvení: model vrátí JSON {"číslo řádku": "značky"} a program značky připíše na konec řádků.
    /// Bere jen značky os slovníku a existující řádky, takže text popisu změnit nejde. Bez JSON v odpovědi vrátí null.
    /// </summary>
    public static string? PouzijZnacky(string popis, string odpoved)
    {
        var (od, doKonce) = (odpoved.IndexOf('{'), odpoved.LastIndexOf('}'));
        if (od < 0 || doKonce < od) return null;
        JsonObject znacky;
        try { znacky = JsonNode.Parse(odpoved[od..(doKonce + 1)])!.AsObject(); } catch (JsonException) { return null; }
        var radky = popis.TrimEnd('\n').Split('\n');
        foreach (var (klic, hodnota) in znacky)
            if (int.TryParse(klic, out var n) && n >= 1 && n <= radky.Length && hodnota?.GetValueKind() == JsonValueKind.String)
            {
                var pridat = string.Join(' ', ZnackaSlovnikuRe().Matches(hodnota.GetValue<string>()).Select(m => m.Value));
                if (pridat.Length > 0) radky[n - 1] = radky[n - 1].TrimEnd() + " " + pridat;
            }
        return string.Join('\n', radky);
    }

    public sealed record ShodaOsy(string Osa, int Presne, int Koren, int Jine, int JenA, int JenB);

    /// <summary>
    /// Porovná dvě obarvení téhož kusu po řádcích a osách slovníku. Presne je stejný atom, Koren stejný předek na hloubce 0
    /// (včetně přesných), Jine různý kořen, JenA a JenB značka jen v jednom obarvení. Kusy s jiným počtem řádků se neporovnávají.
    /// </summary>
    public static List<ShodaOsy> PorovnejObarveni(string a, string b, Slovnik slovnik)
    {
        var (ra, rb) = (a.TrimEnd('\n').Split('\n'), b.TrimEnd('\n').Split('\n'));
        var pocty = Slovnik.Osy.ToDictionary(o => o, _ => new int[5]);
        if (ra.Length == rb.Length)
            for (var i = 0; i < ra.Length; i++)
            {
                var (ta, tb) = (Flowbiz.Tagy(ra[i].Trim()).GroupBy(t => t.Klic).ToDictionary(g => g.Key, g => g.First().Hodnota),
                                Flowbiz.Tagy(rb[i].Trim()).GroupBy(t => t.Klic).ToDictionary(g => g.Key, g => g.First().Hodnota));
                foreach (var osa in Slovnik.Osy)
                {
                    var (va, vb) = (ta.GetValueOrDefault(osa), tb.GetValueOrDefault(osa));
                    var p = pocty[osa];
                    if (va is null && vb is null) continue;
                    if (vb is null) p[3]++;
                    else if (va is null) p[4]++;
                    else if (va == vb) { p[0]++; p[1]++; }
                    else if (slovnik.Na(osa, va, 0) == slovnik.Na(osa, vb, 0)) p[1]++;
                    else p[2]++;
                }
            }
        return [.. Slovnik.Osy.Select(o => new ShodaOsy(o, pocty[o][0], pocty[o][1], pocty[o][2], pocty[o][3], pocty[o][4]))];
    }

    /// <summary>porovnej-obarveni &lt;složka&gt; &lt;adresář A&gt; &lt;adresář B&gt;: shoda dvou obarvení téhož předpisu po osách slovníku.</summary>
    public static int PorovnejObarveniPrikaz(string[] args)
    {
        var (slozka, a, b) = (args[0], args[1], args[2]);
        var slovnik = Slovnik.Nacti("formalizace/slovnik.json");
        var soucet = Slovnik.Osy.ToDictionary(o => o, o => new ShodaOsy(o, 0, 0, 0, 0, 0));
        var (kusu, nesrovnano) = (0, 0);
        foreach (var fa in Directory.GetFiles(Path.Combine(a, slozka), "*.flowbiz").Order(StringComparer.Ordinal))
        {
            var fb = Path.Combine(b, slozka, Path.GetFileName(fa));
            if (!File.Exists(fb)) continue;
            var (ta, tb) = (File.ReadAllText(fa), File.ReadAllText(fb));
            if (ta.TrimEnd('\n').Split('\n').Length != tb.TrimEnd('\n').Split('\n').Length) { nesrovnano++; continue; }
            kusu++;
            foreach (var s in PorovnejObarveni(ta, tb, slovnik))
            {
                var c = soucet[s.Osa];
                soucet[s.Osa] = new ShodaOsy(s.Osa, c.Presne + s.Presne, c.Koren + s.Koren, c.Jine + s.Jine, c.JenA + s.JenA, c.JenB + s.JenB);
            }
        }
        Console.WriteLine($"{slozka}: porovnáno kusů {kusu}, nesrovnatelných {nesrovnano}");
        foreach (var s in soucet.Values)
        {
            var oba = s.Koren + s.Jine;
            Console.WriteLine($"  {s.Osa,-9} značek v A {oba + s.JenA}, v B {oba + s.JenB}, u obou {oba}: přesně {100.0 * s.Presne / Math.Max(oba, 1):0} %, kořen {100.0 * s.Koren / Math.Max(oba, 1):0} %, jen A {s.JenA}, jen B {s.JenB}");
        }
        return 0;
    }

    public static bool JenPridaneZnacky(string puvodni, string obarveny)
    {
        var a = puvodni.TrimEnd('\n').Split('\n').Select(r => r.TrimEnd()).ToList();
        var b = obarveny.TrimEnd('\n').Split('\n').Select(BezZnacek).ToList();
        return a.SequenceEqual(b);
    }

    [GeneratedRegex(@"```[a-z]*\n(.*?)\n```", RegexOptions.Singleline)]
    private static partial Regex BlokRe();

    /// <summary>Obarvený popis z bloku kódu v odpovědi modelu.</summary>
    public static string? ZOdpovedi(string odpoved) => BlokRe().Match(odpoved) is { Success: true } m ? m.Groups[1].Value : null;

    /// <summary>Známá dvojice z kotev e-Sbírky jako paragrafy ve tvaru hodnot značky ustanoveni..</summary>
    public static (string, string) ZnamaDvojice(string kotvaA, string kotvaB) =>
        (Paragraf(Flowbiz.Ustanoveni(kotvaA)), Paragraf(Flowbiz.Ustanoveni(kotvaB)));

    static readonly System.Text.Json.JsonSerializerOptions Zapis = new() { WriteIndented = true, Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping };

    static string Citace(string slozka) =>
        JsonNode.Parse(File.ReadAllText("formalizace/predpisy.json"))!.AsArray().OfType<JsonObject>()
            .FirstOrDefault(p => p["slozka"]?.GetValue<string>() == slozka)?["predpis"]?.GetValue<string>() ?? slozka;

    static string Prompt(Slovnik slovnik, string popis, bool radky = false) => radky ? PromptRadky(slovnik, popis) : $"""
        Doplň do popisu zákona ve FlowBizSpec značky z omezeného slovníku pojmů. Slouží k vyhledání ustanovení, která
        mluví o téže situaci (kdo dělá jaký úkon s jakým předmětem).

        Pravidla:
        - Na konec každého řádku, který popisuje úkon, povinnost nebo oprávnění, přidej značku ukon..<atom> a podle
          smyslu predmet..<atom> a modalita..<atom> (musi, smi, nesmi).
        - Když actor.. na řádku nebo v nadřazeném bloku není atom osy kdo, přidej kdo..<atom> se správným atomem.
        - Používej nejjemnější atom, který přesně sedí. Když žádný nesedí, napiš nový atom malými písmeny bez diakritiky
          s pomlčkami a ponech ho, zapíše se jako návrh do slovníku.
        - Nic jiného neměň. Žádný text, odsazení, pořadí řádků ani jiné značky. Nepřidávej ani nemaž řádky.
        - Odpověz jen celým popisem v jednom bloku ```flowbiz.

        Slovník:
        {slovnik.VPromptu()}
        Popis:
        ```flowbiz
        {popis}
        ```
        """;

    static string PromptRadky(Slovnik slovnik, string popis) => $$"""
        Přiřaď řádkům popisu zákona ve FlowBizSpec značky z omezeného slovníku pojmů. Slouží k vyhledání ustanovení, která
        mluví o téže situaci (kdo dělá jaký úkon s jakým předmětem).

        Pravidla:
        - Ke každému řádku, který popisuje úkon, povinnost nebo oprávnění, dej značku ukon..<atom> a podle smyslu
          predmet..<atom> a modalita..<atom> (musi, smi, nesmi).
        - Když actor.. na řádku nebo v nadřazeném bloku není atom osy kdo, přidej kdo..<atom> se správným atomem.
        - Používej nejjemnější atom, který přesně sedí. Když žádný nesedí, napiš nový atom malými písmeny bez diakritiky
          s pomlčkami.
        - Řádky, které nic nepopisují (komentáře, nadpisy), vynech.
        - Odpověz jen JSON objektem, klíč je číslo řádku a hodnota značky oddělené mezerou, například
          {"3": "ukon..dorucit predmet..pisemnost modalita..musi"}.

        Slovník:
        {{slovnik.VPromptu()}}
        Popis s čísly řádků:
        {{Ocislovane(popis)}}
        """;

    /// <summary>
    /// Obarví kusy předpisu přes ClaudePool: model jen přidá značky slovníku, cokoli jiného se odmítne.
    /// Výstup je ve formalizace/obarveni/&lt;složka&gt;/, původní kusy zůstávají beze změny.
    ///   obarvi &lt;složka předpisu&gt; [--znovu] [--max N]
    /// </summary>
    public static int Obarvi(string[] args)
    {
        var slozka = args[0];
        var znovu = args.Contains("--znovu");
        var max = Array.IndexOf(args, "--max") is var i and >= 0 ? int.Parse(args[i + 1]) : int.MaxValue;
        var slovnik = Slovnik.Nacti("formalizace/slovnik.json");
        var vystup = Path.Combine(Environment.GetEnvironmentVariable("OBARVENI_VYSTUP") ?? "formalizace/obarveni", slozka);
        // Lokální model ke srovnání kvality: OBARVENI_OLLAMA=http://127.0.0.1:11434 a OBARVENI_MODEL=<model Ollamy>.
        var ollama = Environment.GetEnvironmentVariable("OBARVENI_OLLAMA");
        // OBARVENI_FORMAT=radky: model vrátí jen značky k číslům řádků, text popisu přepisovat nemusí.
        var radky = Environment.GetEnvironmentVariable("OBARVENI_FORMAT") == "radky";
        Directory.CreateDirectory(vystup);
        var metaSoubor = Path.Combine(vystup, "obarveni.json");
        var meta = File.Exists(metaSoubor) ? JsonNode.Parse(File.ReadAllText(metaSoubor))!.AsObject() : new JsonObject();
        var url = Environment.GetEnvironmentVariable("CLAUDEPOOL") ?? "http://127.0.0.1:8765";
        var model = Environment.GetEnvironmentVariable("OBARVENI_MODEL") ?? "sonnet";
        using var http = new HttpClient { Timeout = TimeSpan.FromMinutes(10) };
        var kusy = Directory.GetFiles(Path.Combine("formalizace", slozka, "kusy"), "*.flowbiz").OrderBy(f => f, StringComparer.Ordinal)
            .Where(f => znovu || !File.Exists(Path.Combine(vystup, Path.GetFileName(f)))).Take(max).ToList();
        var chyb = 0;
        foreach (var kus in kusy)
        {
            var jmeno = Path.GetFileName(kus);
            var cil = Path.Combine(vystup, jmeno);
            if (!znovu && File.Exists(cil)) continue;
            var puvodni = Podklad(File.ReadAllText(kus));
            string? obarveny = null;
            for (var pokus = 1; pokus <= 2 && obarveny is null; pokus++)
            {
                try
                {
                    var dotaz = ollama is null
                        ? new JsonObject { ["name"] = "pravo-lean-obarveni", ["prompt"] = Prompt(slovnik, puvodni, radky), ["model"] = model }
                        : new JsonObject { ["model"] = model, ["stream"] = false, ["think"] = false, ["options"] = new JsonObject { ["num_ctx"] = 32768, ["temperature"] = 0, ["num_predict"] = 4096 },
                            ["messages"] = new JsonArray(new JsonObject { ["role"] = "user", ["content"] = Prompt(slovnik, puvodni, radky) }) };
                    if (ollama is null) Brzda.Pockej(http, url);
                    var odp = http.PostAsync(ollama is null ? url + "/query" : ollama + "/api/chat", new StringContent(dotaz.ToJsonString(), Encoding.UTF8, "application/json")).Result;
                    var telo = odp.Content.ReadAsStringAsync().Result;
                    if (!odp.IsSuccessStatusCode) { Console.WriteLine($"  {jmeno} pokus {pokus}: {(ollama is null ? "ClaudePool" : "Ollama")} {(int)odp.StatusCode}"); continue; }
                    var uzel = JsonNode.Parse(telo);
                    var text = (ollama is null ? uzel?["result"] : uzel?["message"]?["content"])?.GetValue<string>() ?? "";
                    var navrh = radky ? PouzijZnacky(puvodni, text) : ZOdpovedi(text);
                    if (navrh is null) Console.WriteLine($"  {jmeno} pokus {pokus}: odpověď bez bloku kódu");
                    else if (!JenPridaneZnacky(puvodni, navrh)) Console.WriteLine($"  {jmeno} pokus {pokus}: model změnil text, odmítnuto");
                    else obarveny = navrh;
                }
                catch (Exception e) { Console.WriteLine($"  {jmeno} pokus {pokus}: {e.GetBaseException().Message}"); }
            }
            if (obarveny is null) { chyb++; continue; }
            File.WriteAllText(cil, obarveny + "\n");
            var nezname = obarveny.Split('\n').SelectMany(slovnik.Nezname).Distinct().Order(StringComparer.Ordinal).ToList();
            meta[jmeno] = new JsonObject
            {
                ["slovnik"] = slovnik.Otisk, ["model"] = model, ["datum"] = DateTime.Now.ToString("yyyy-MM-dd"),
                ["situaci"] = Situace(slozka, obarveny).Count, ["nezname"] = new JsonArray(nezname.Select(n => (JsonNode)n!).ToArray()),
            };
            File.WriteAllText(metaSoubor, meta.ToJsonString(Zapis) + "\n");
            Console.WriteLine($"  {jmeno}: {meta[jmeno]!["situaci"]} situací, neznámých atomů {nezname.Count}");
        }
        Console.WriteLine($"Obarveno {kusy.Count - chyb} z {kusy.Count} kusů, slovník {slovnik.Otisk}.");
        return chyb == 0 ? 0 : 1;
    }

    /// <summary>
    /// Index nad obarvenými předpisy: po hloubkách slovníku počty dvojic ve skupinách, po sítu a záchyt známých dvojic
    /// (tab-separated: předpis, kotva, předpis, kotva, třeba odkazy mezi ustanoveními z e-Sbírky).
    ///   index [známé dvojice.tsv]
    /// </summary>
    public static int Index(string[] args)
    {
        var slovnik = Slovnik.Nacti("formalizace/slovnik.json");
        var situace = new List<Situace>();
        var predpisu = 0;
        foreach (var dir in Directory.GetDirectories("formalizace/obarveni").Order(StringComparer.Ordinal))
        {
            var citace = Citace(Path.GetFileName(dir));
            var pred = situace.Count;
            foreach (var f in Directory.GetFiles(dir, "*.flowbiz").Order(StringComparer.Ordinal)) situace.AddRange(Situace(citace, File.ReadAllText(f)));
            if (situace.Count > pred) predpisu++;
        }
        var zname = args.Length > 0 && File.Exists(args[0])
            ? File.ReadAllLines(args[0]).Select(r => r.Split('\t')).Where(p => p.Length >= 4)
                .Select(p => { var (a, b) = ZnamaDvojice(p[1], p[3]); return ($"{p[0]} {a}", $"{p[2]} {b}"); }).Distinct().ToList()
            : [];
        var ustanoveni = situace.Select(s => (s.Predpis, Paragraf(s.Ustanoveni))).Distinct().Count();
        var nezname = situace.SelectMany(s => new[] { ("kdo", s.Kdo), ("ukon", s.Ukon), ("predmet", s.Predmet) })
            .Where(x => x.Item2 != "" && !slovnik.Zna(x.Item1, x.Item2)).Select(x => $"{x.Item1}..{x.Item2}").Distinct().Count();
        Console.WriteLine($"Předpisů {predpisu}, situací {situace.Count}, paragrafů se situací {ustanoveni}, neznámých atomů {nezname}, slovník {slovnik.Otisk}.");
        var urovne = new JsonArray();
        for (var h = 0; h <= slovnik.MaxHloubka; h++)
        {
            var k = Kandidati(situace, slovnik, h);
            var (nalezeno, celkem) = Zachyt(k.VeSkupine, zname);
            var napric = k.PoSitu.Count(d => d.A.Predpis != d.B.Predpis);
            Console.WriteLine($"  hloubka {h}: ve skupinách {k.VeSkupinach}, po sítu {k.PoSitu.Count} (napříč předpisy {napric}), na paragraf {(ustanoveni == 0 ? 0 : (double)k.PoSitu.Count / ustanoveni):0.0}, záchyt známých {nalezeno}/{celkem}");
            urovne.Add(new JsonObject
            {
                ["hloubka"] = h, ["ve_skupinach"] = k.VeSkupinach, ["po_situ"] = k.PoSitu.Count, ["napric_predpisy"] = napric,
                ["zachyt"] = nalezeno, ["znamych"] = celkem,
                ["kandidati"] = new JsonArray(k.PoSitu.Where(d => d.A.Predpis != d.B.Predpis).Take(500).Select(d => (JsonNode)new JsonObject
                {
                    ["a"] = $"{d.A.Predpis} {d.A.Ustanoveni}", ["b"] = $"{d.B.Predpis} {d.B.Ustanoveni}",
                    ["situace"] = $"{d.A.Kdo}/{d.A.Ukon}/{d.A.Predmet}", ["rozdil"] = $"{d.A.Modalita} {d.A.Lhuta} × {d.B.Modalita} {d.B.Lhuta}".Trim(),
                }).ToArray()),
            });
        }
        File.WriteAllText("formalizace/obarveni/index.json", new JsonObject
        {
            ["slovnik"] = slovnik.Otisk, ["situaci"] = situace.Count, ["paragrafu"] = ustanoveni, ["nezname_atomy"] = nezname, ["urovne"] = urovne,
        }.ToJsonString(Zapis) + "\n");
        return 0;
    }

    /// <summary>Kolik známých dvojic (předpis a paragraf na obou stranách) je mezi kandidáty, a kolik jich je celkem.</summary>
    public static (int Nalezeno, int Celkem) Zachyt(IEnumerable<(Situace A, Situace B)> kandidati, IReadOnlyCollection<(string, string)> zname)
    {
        static string K(Situace s) => $"{s.Predpis} {Paragraf(s.Ustanoveni)}";
        var mnozina = kandidati.SelectMany(d => new[] { (K(d.A), K(d.B)), (K(d.B), K(d.A)) }).ToHashSet();
        return (zname.Count(z => mnozina.Contains(z)), zname.Count);
    }
}
