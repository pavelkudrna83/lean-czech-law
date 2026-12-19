using System.Globalization;
using System.Net.Http.Json;
using System.Numerics;
using System.Text.Json.Nodes;

namespace PravoLean;

/// <summary>
/// Pojistka k indexu ustanovení (docs/index-ustanoveni.md): texty všech paragrafů platných předpisů převede
/// lokální embeddingový model (Ollama, bge-m3 na GPU herního PC) na vektory a hrubou silou najde významově
/// blízké dvojice z různých předpisů. Chytá kolize, které síto podle slovníku nevidí, protože předpis ještě
/// nemá převod nebo ho popisuje jinými slovy.
/// </summary>
public static class Embeddingy
{
    static readonly HashSet<string> Druhy = ["ZAKON", "ZAKONUST", "VYHLASKA", "NARIZVLA"];
    static readonly HashSet<string> NavicUstavni = ["2/1993 Sb."];

    /// <summary>Řádky textu (kotva, text) seskupené po paragrafech či článcích v původním pořadí, text zkrácený na maxZnaku.</summary>
    public static List<(string Paragraf, string Text)> Seskup(IEnumerable<(string Kotva, string Text)> radky, int maxZnaku)
    {
        var vysledek = new List<(string Paragraf, List<string> Casti)>();
        foreach (var (kotva, text) in radky)
        {
            var par = kotva.Split('-')[0];
            if (vysledek.Count == 0 || vysledek[^1].Paragraf != par) vysledek.Add((par, []));
            vysledek[^1].Casti.Add(text);
        }
        return [.. vysledek.Select(x => { var t = string.Join(' ', x.Casti); return (x.Paragraf, t.Length > maxZnaku ? t[..maxZnaku] : t); })];
    }

    /// <summary>Znormované vektory z odpovědi Ollamy /api/embed.</summary>
    public static float[][] ZOllamy(string json) =>
        [.. JsonNode.Parse(json)!["embeddings"]!.AsArray().Select(e => Normuj([.. e!.AsArray().Select(c => c!.GetValue<float>())]))];

    static float[] Normuj(float[] v)
    {
        var n = MathF.Sqrt(Dot(v, v));
        if (n > 0) for (var i = 0; i < v.Length; i++) v[i] /= n;
        return v;
    }

    /// <summary>Skalární součin přes SIMD registry.</summary>
    public static float Dot(float[] a, float[] b)
    {
        var s = Vector<float>.Zero;
        var i = 0;
        for (; i <= a.Length - Vector<float>.Count; i += Vector<float>.Count) s += new Vector<float>(a, i) * new Vector<float>(b, i);
        var vysledek = Vector.Sum(s);
        for (; i < a.Length; i++) vysledek += a[i] * b[i];
        return vysledek;
    }

    /// <summary>Paragraf e-Sbírky (par_24) ve tvaru, kterým ho značí převody a index (par24).</summary>
    public static string KratkyParagraf(string paragraf) => paragraf.Replace("_", "");

    /// <summary>
    /// Pro každý vektor nejvýš k nejbližších z jiného předpisu se skalárním součinem aspoň prah. Vektory musí být
    /// znormované. Vrátí neuspořádané dvojice (A &lt; B) bez opakování, seřazené podle A a B.
    /// </summary>
    public static List<(int A, int B, float S)> Blizke(float[][] v, int[] predpis, int k, float prah)
    {
        var dvojice = new System.Collections.Concurrent.ConcurrentDictionary<(int, int), float>();
        Parallel.For(0, v.Length, i =>
        {
            var nej = new List<(int J, float S)>(k + 1);
            for (var j = 0; j < v.Length; j++)
            {
                if (predpis[j] == predpis[i]) continue;
                var s = Dot(v[i], v[j]);
                if (s < prah || (nej.Count == k && s <= nej[^1].S)) continue;
                var kam = nej.FindIndex(x => x.S < s);
                nej.Insert(kam < 0 ? nej.Count : kam, (j, s));
                if (nej.Count > k) nej.RemoveAt(k);
            }
            foreach (var (j, s) in nej) dvojice[(Math.Min(i, j), Math.Max(i, j))] = s;
        });
        return [.. dvojice.Select(kv => (kv.Key.Item1, kv.Key.Item2, kv.Value)).OrderBy(d => d.Item1).ThenBy(d => d.Item2)];
    }

    /// <summary>Citace předpisu Sbírky zákonů z IRI aktu nebo fragmentu (eli/cz/sb/2004/500/… je 500/2004 Sb.).</summary>
    public static string? CitaceZIri(string iri)
    {
        var i = iri.IndexOf("eli/cz/sb/", StringComparison.Ordinal);
        if (i < 0) return null;
        var c = iri[(i + "eli/cz/sb/".Length)..].Split('/');
        return c.Length >= 2 ? $"{c[1]}/{c[0]} Sb." : null;
    }

    /// <summary>Kolik dvojic z odkazů je mezi nalezenými (bez ohledu na pořadí) a z kolika.</summary>
    public static (int Nalezeno, int Celkem) Zachyt(IEnumerable<(string, string)> nalezene, IReadOnlyCollection<(string A, string B)> odkazy)
    {
        var mnozina = nalezene.SelectMany(d => new[] { d, (d.Item2, d.Item1) }).ToHashSet();
        return (odkazy.Count(o => mnozina.Contains((o.A, o.B))), odkazy.Count);
    }

    /// <summary>odkazy &lt;data&gt; &lt;ustanovení.tsv&gt; &lt;výstup.tsv&gt;: dvojice paragrafů různých předpisů, mezi nimiž vede
    /// odkaz e-Sbírky na konkrétní ustanovení (JINEUSTAN), a oba paragrafy jsou v ustanovení.tsv.</summary>
    public static int Odkazy(string[] args)
    {
        var (data, tsv, vystup) = (args[0], args[1], args[2]);
        var zname = Nacti(tsv).Select(r => $"{r.Citace} {KratkyParagraf(r.Paragraf)}").ToHashSet();
        var dvojice = new HashSet<(string, string)>();
        foreach (var radky in Zpracovani.PolozkyRadky(Path.Combine(data, "008PravniAktOdkaz.json.gz"), "odkazy", r => r.Contains("\"JINEUSTAN\"")))
        {
            var o = JsonNode.Parse(radky)!;
            if (o["znění-fragment-zdroj"]?["iri"]?.GetValue<string>() is not { } zdroj || CitaceZIri(zdroj) is not { } cz || Pravidla.Kotva(zdroj) is not { } kz) continue;
            var a = $"{cz} {KratkyParagraf(kz.Split('-')[0])}";
            if (!zname.Contains(a)) continue;
            foreach (var cil in o["znění-fragment-cíl"]?.AsArray() ?? [])
            {
                if (cil?["iri"]?.GetValue<string>() is not { } ci || CitaceZIri(ci) is not { } cc || cc == cz || Pravidla.Kotva(ci) is not { } kc) continue;
                var b = $"{cc} {KratkyParagraf(kc.Split('-')[0])}";
                if (zname.Contains(b)) dvojice.Add(string.CompareOrdinal(a, b) < 0 ? (a, b) : (b, a));
            }
        }
        File.WriteAllLines(vystup, dvojice.Order().Select(d => $"{d.Item1}\t{d.Item2}"));
        Console.WriteLine($"Dvojic paragrafů spojených odkazem: {dvojice.Count:N0}, zapsáno do {vystup}");
        return 0;
    }

    /// <summary>zachyt &lt;blízké.tsv&gt; &lt;odkazy.tsv&gt;: kolik dvojic spojených odkazem model našel, celkem a podle prahu.</summary>
    public static int ZachytOdkazu(string[] args)
    {
        var odkazy = File.ReadLines(args[1]).Select(r => r.Split('\t')).Select(p => (p[0], p[1])).ToList();
        var blizke = File.ReadLines(args[0]).Select(r => r.Split('\t'))
            .Select(p => (S: float.Parse(p[0], CultureInfo.InvariantCulture), A: $"{p[1]} {p[2]}", B: $"{p[3]} {p[4]}")).ToList();
        foreach (var prah in new[] { 0f, 0.7f, 0.8f, 0.9f })
        {
            var vybrane = blizke.Where(b => b.S >= prah).ToList();
            var (n, c) = Zachyt(vybrane.Select(b => (b.A, b.B)), odkazy);
            Console.WriteLine($"práh {prah:0.0}: dvojic {vybrane.Count:N0}, z nich s odkazem {n:N0}, záchyt {n:N0}/{c:N0} = {100.0 * n / Math.Max(c, 1):0.0} %");
        }
        return 0;
    }

    static readonly HashSet<string> ZnameVerdikty = ["situace", "formalni", "nesouvisi"];

    /// <summary>Verdikty Opusu z odpovědi: JSON pole {id, verdikt} v textu nebo v bloku kódu, neznámé verdikty vynechá.</summary>
    public static SortedDictionary<int, string> Verdikty(string odpoved)
    {
        var (od, doKonce) = (odpoved.IndexOf('['), odpoved.LastIndexOf(']'));
        var vysledek = new SortedDictionary<int, string>();
        if (od < 0 || doKonce < od) return vysledek;
        foreach (var v in JsonNode.Parse(odpoved[od..(doKonce + 1)])!.AsArray())
            if (v?["id"]?.GetValue<int>() is { } id && v["verdikt"]?.GetValue<string>() is { } verdikt && ZnameVerdikty.Contains(verdikt))
                vysledek[id] = verdikt;
        return vysledek;
    }

    /// <summary>Náhodný vzorek n prvků, stejný pro stejné semínko.</summary>
    public static List<T> Vzorek<T>(IReadOnlyList<T> seznam, int n, int seminko) =>
        [.. seznam.Select((x, i) => (x, k: new Random(seminko + i * 7919).Next())).OrderBy(p => p.k).Take(n).Select(p => p.x)];

    const string PromptPosudku = """
        Posuzuješ dvojice ustanovení dvou různých českých předpisů, které vybral automatický vyhledávač podobnosti.
        U každé dvojice rozhodni jedním slovem:
        - "situace": obě ustanovení upravují stejnou věcnou situaci nebo povinnost (stejný úkon, stejné osoby nebo stejný předmět), takže by si mohla odporovat nebo se doplňovat
        - "formalni": podobají se jen formou (účinnost, zrušovací ustanovení, zmocnění k vydání předpisu, přechodná ustanovení, obecné definice bez společné věci)
        - "nesouvisi": věcně spolu nesouvisí
        Odpověz jen JSON polem [{"id": číslo, "verdikt": "situace"|"formalni"|"nesouvisi"}] pro všechny dvojice.

        """;

    /// <summary>posud &lt;ustanovení.tsv&gt; &lt;výstup.tsv&gt; &lt;blízké.tsv&gt;… [--n N] [--prah P]: z každého souboru blízkých dvojic
    /// náhodný vzorek N dvojic nad prahem. Opus přes ClaudePool je posoudí naslepo a promíchané po dvaceti. Vypíše podíl verdiktů za soubor.</summary>
    public static int Posud(string[] args)
    {
        var n = int.Parse(Volba(args, "--n", "40"), CultureInfo.InvariantCulture);
        var prah = float.Parse(Volba(args, "--prah", "0"), CultureInfo.InvariantCulture);
        var soubory = args.Skip(2).TakeWhile(a => !a.StartsWith("--")).ToList();
        var texty = Nacti(args[0]).GroupBy(r => $"{r.Citace} {KratkyParagraf(r.Paragraf)}").ToDictionary(g => g.Key, g => g.First().Text);
        var dvojice = soubory.SelectMany(s => Vzorek(File.ReadLines(s).Select(r => r.Split('\t'))
                .Where(p => float.Parse(p[0], CultureInfo.InvariantCulture) >= prah).ToList(), n, 42)
                .Select(p => (Soubor: Path.GetFileNameWithoutExtension(s), S: p[0], A: $"{p[1]} {p[2]}", B: $"{p[3]} {p[4]}")))
            .ToList();
        dvojice = Vzorek(dvojice, dvojice.Count, 1);
        var url = Environment.GetEnvironmentVariable("CLAUDEPOOL") ?? "http://127.0.0.1:8765";
        using var http = new HttpClient { Timeout = TimeSpan.FromMinutes(20) };
        var verdikty = new Dictionary<int, string>();
        for (var i = 0; i < dvojice.Count; i += 20)
        {
            var dotaz = new System.Text.StringBuilder(PromptPosudku);
            for (var j = i; j < Math.Min(i + 20, dvojice.Count); j++)
            {
                string T(string k) => texty.TryGetValue(k, out var t) ? (t.Length > 1500 ? t[..1500] + " …" : t) : "(text chybí)";
                dotaz.Append($"\n### Dvojice {j}\nA) {dvojice[j].A}: {T(dvojice[j].A)}\nB) {dvojice[j].B}: {T(dvojice[j].B)}\n");
            }
            var jmeno = $"pravo-posudek-{i}";
            Brzda.Pockej(http, url);
            var odp = Llm.Zeptej(http, url, jmeno, dotaz.ToString(), "opus");
            for (var preruseni = new Llm.Preruseni(); preruseni.Zopakovat(odp.Status);) odp = Llm.Zeptej(http, url, jmeno, dotaz.ToString(), "opus");
            Llm.Konec(http, url, jmeno);
            if (odp.Status != 200) { Console.Error.WriteLine($"ClaudePool {odp.Status}: {odp.Text}"); return 1; }
            foreach (var (id, v) in Verdikty(odp.Text)) verdikty[id] = v;
            Console.WriteLine($"posouzeno {Math.Min(i + 20, dvojice.Count)}/{dvojice.Count}");
        }
        File.WriteAllLines(args[1], dvojice.Select((d, i) => $"{d.Soubor}\t{d.S}\t{d.A}\t{d.B}\t{verdikty.GetValueOrDefault(i, "?")}"));
        foreach (var g in dvojice.Select((d, i) => (d.Soubor, V: verdikty.GetValueOrDefault(i, "?"))).GroupBy(x => x.Soubor))
            Console.WriteLine($"{g.Key}: " + string.Join(", ", new[] { "situace", "formalni", "nesouvisi", "?" }
                .Select(v => $"{v} {g.Count(x => x.V == v)}")) + $" z {g.Count()}");
        return 0;
    }

    /// <summary>ustanoveni &lt;data&gt; &lt;den&gt; &lt;výstup.tsv&gt;: citace, paragraf a text všech paragrafů a článků
    /// zákonů, ústavních zákonů, nařízení vlády a vyhlášek účinných k danému dni, bez čistých novel.</summary>
    public static int Ustanoveni(string[] args)
    {
        var (data, den, vystup) = (args[0], DateOnly.Parse(args[1], CultureInfo.InvariantCulture), args[2]);
        var akty = new Dictionary<string, Akt>();
        var metadataId = new Dictionary<string, long?>();
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "006PravniAktMetadata.json.gz"), "metadata"))
        {
            if (p.Str("akt-iri") is not { } iri) continue;
            var id = p.Long("metadata-id");
            if (!Pravidla.NovejsiMetadata(metadataId.GetValueOrDefault(iri), id)) continue;
            metadataId[iri] = id;
            akty[iri] = new Akt(iri, p.Str("metadata-citace") ?? "", p.Str("metadata-název") ?? "", p.Str("cis-esb-druh-aktu-položka") ?? "",
                Zpracovani.Datum(p.Str("metadata-datum-účinnosti-od")), Zpracovani.Datum(p.Str("metadata-datum-zrušení")), null,
                p.Str("cis-esb-územní-platnost-položka") ?? "CR");
        }
        var vybrane = akty.Values.Where(a => a.Iri.Contains("/sb/") && (Druhy.Contains(a.Druh) || NavicUstavni.Contains(a.Citace))
                && a.Uzemi == "CR" && a.UcinnostOd is { } od && od <= den && !(a.Zruseni is { } z && z <= den)
                && !Pravidla.JeNovela(a.Nazev) && !Pravidla.JeJednorazovy(a.Nazev))
            .ToDictionary(a => a.Iri);

        var zneni = new Dictionary<string, List<Zneni>>();
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "001PravniAktZneni.json.gz"), "znění"))
            if (p.Str("akt-iri") is { } akt && vybrane.ContainsKey(akt) && p.Long("znění-dokument-id") is { } doc)
                (zneni.TryGetValue(akt, out var l) ? l : zneni[akt] = []).Add(new Zneni(doc, Zpracovani.Datum(p.Str("znění-datum-účinnosti-od")),
                    Zpracovani.Datum(p.Str("znění-datum-účinnosti-do")), p.Str("znění-nikdy-nebyl-účinný") == "true", p.Str("cis-esb-stav-vyhlášení-aktu-položka") ?? ""));
        var citaceDokumentu = new Dictionary<long, string>();
        foreach (var (akt, l) in zneni)
            if (Pravidla.AktualniZneni(l, den) is { } z) citaceDokumentu[z.DokumentId] = vybrane[akt].Citace;
        Console.WriteLine($"Předpisů: {vybrane.Count:N0}, s účinným zněním: {citaceDokumentu.Count:N0}");

        var uzly = new List<(long Doc, string Hex, string Kotva, long Fragment)>();
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "003PravniAktZneniFragment.json.gz"), "struktura"))
        {
            if (p.Long("znění-dokument-id") is not { } doc || !citaceDokumentu.ContainsKey(doc)) continue;
            var iri = p.Str("iri")!;
            if (!iri.Contains("/dokument/norma/") && !iri.Contains("/dokument/prilohy/")) continue;
            if (p.Long("fragment-id", odsazeni: 4) is not { } fid) continue;
            uzly.Add((doc, p.Str("znění-fragment-hierarchie-hex") ?? "", iri, fid));
        }
        // Jako Text.Uzly: norma, a u předpisu bez paragrafů a článků v normě (Listina) články z příloh.
        uzly = [.. uzly.GroupBy(u => u.Doc)
            .SelectMany(g => { var vzit = Text.Uzly(g.Select(u => u.Kotva)).ToHashSet(); return g.Where(u => vzit.Contains(u.Kotva)); })
            .Where(u => Pravidla.Kotva(u.Kotva) is not null)
            .Select(u => (u.Doc, u.Hex, Pravidla.Kotva(u.Kotva)!, u.Fragment))];
        var potrebne = uzly.Select(u => u.Fragment).ToHashSet();
        var texty = new Dictionary<long, string>();
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "004PravniAktFragment.json.gz"), "texty"))
            if (p.Long("fragment-id") is { } f && potrebne.Contains(f))
                texty[f] = Zpracovani.BezZnacek(p.Str("fragment-text"));

        Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(vystup))!);
        using var w = new StreamWriter(vystup);
        var pocet = 0;
        foreach (var g in uzly.GroupBy(u => u.Doc).OrderBy(g => citaceDokumentu[g.Key], StringComparer.Ordinal))
        {
            var radky = g.OrderBy(u => u.Hex, StringComparer.Ordinal)
                .Where(u => texty.TryGetValue(u.Fragment, out var t) && t.Length > 0)
                .Select(u => (u.Kotva, Text.Radek("", texty[u.Fragment])[1..]));
            foreach (var (par, text) in Seskup(radky, 4000)) { w.WriteLine($"{citaceDokumentu[g.Key]}\t{par}\t{text}"); pocet++; }
        }
        Console.WriteLine($"Paragrafů a článků: {pocet:N0}, zapsáno do {vystup}");
        return 0;
    }

    static List<(string Citace, string Paragraf, string Text)> Nacti(string tsv) =>
        [.. File.ReadLines(tsv).Select(r => r.Split('\t')).Where(c => c.Length >= 3).Select(c => (c[0], c[1], c[2]))];

    static string Volba(string[] args, string jmeno, string vychozi) =>
        Array.IndexOf(args, jmeno) is var i and >= 0 && i + 1 < args.Length ? args[i + 1] : vychozi;

    /// <summary>embeduj &lt;ustanovení.tsv&gt; &lt;vektory.bin&gt; [--url U] [--model M] [--davka N]: vektory přes Ollamu.
    /// Soubor: počet a rozměr (int32), pak vektory float32 v pořadí řádků.</summary>
    public static int Embeduj(string[] args)
    {
        var (vstup, vystup) = (args[0], args[1]);
        var url = Volba(args, "--url", "http://127.0.0.1:11434");
        var model = Volba(args, "--model", "bge-m3");
        var davka = int.Parse(Volba(args, "--davka", "32"), CultureInfo.InvariantCulture);
        var radky = Nacti(vstup);
        using var http = new HttpClient { BaseAddress = new Uri(url), Timeout = TimeSpan.FromMinutes(10) };
        using var w = new BinaryWriter(File.Create(vystup));
        w.Write(radky.Count);
        var hodiny = System.Diagnostics.Stopwatch.StartNew();
        var rozmer = 0;
        for (var i = 0; i < radky.Count; i += davka)
        {
            var vstupy = radky.Skip(i).Take(davka).Select(r => (JsonNode)$"{r.Citace} {r.Paragraf}: {r.Text}").ToArray();
            var odpoved = http.PostAsJsonAsync("/api/embed", new JsonObject { ["model"] = model, ["input"] = new JsonArray(vstupy) }).Result;
            var telo = odpoved.Content.ReadAsStringAsync().Result;
            if (!odpoved.IsSuccessStatusCode) { Console.Error.WriteLine($"Ollama {(int)odpoved.StatusCode}: {telo}"); return 1; }
            var vektory = ZOllamy(telo);
            if (rozmer == 0) { rozmer = vektory[0].Length; w.Write(rozmer); }
            foreach (var v in vektory) foreach (var c in v) w.Write(c);
            if ((i / davka) % 50 == 0 || i + davka >= radky.Count)
                Console.WriteLine($"[{hodiny.Elapsed:hh\\:mm\\:ss}] {Math.Min(i + davka, radky.Count):N0}/{radky.Count:N0}, {Math.Min(i + davka, radky.Count) / hodiny.Elapsed.TotalSeconds:N0} za sekundu");
        }
        return 0;
    }

    static float[][] NactiVektory(string soubor)
    {
        using var r = new BinaryReader(File.OpenRead(soubor));
        var (n, d) = (r.ReadInt32(), r.ReadInt32());
        var v = new float[n][];
        for (var i = 0; i < n; i++) { v[i] = new float[d]; for (var j = 0; j < d; j++) v[i][j] = r.ReadSingle(); }
        return v;
    }

    /// <summary>blizke &lt;ustanovení.tsv&gt; &lt;vektory.bin&gt; &lt;výstup.tsv&gt; [--k K] [--prah P]: blízké dvojice paragrafů z různých předpisů.</summary>
    public static int BlizkeDvojice(string[] args)
    {
        var (tsv, bin, vystup) = (args[0], args[1], args[2]);
        var k = int.Parse(Volba(args, "--k", "5"), CultureInfo.InvariantCulture);
        var prah = float.Parse(Volba(args, "--prah", "0.75"), CultureInfo.InvariantCulture);
        var radky = Nacti(tsv);
        var v = NactiVektory(bin);
        if (v.Length != radky.Count) { Console.Error.WriteLine($"Vektorů {v.Length}, řádků {radky.Count}."); return 1; }
        var cisla = new Dictionary<string, int>();
        var predpis = radky.Select(r => cisla.TryGetValue(r.Citace, out var c) ? c : cisla[r.Citace] = cisla.Count).ToArray();
        var hodiny = System.Diagnostics.Stopwatch.StartNew();
        var dvojice = Blizke(v, predpis, k, prah);
        File.WriteAllLines(vystup, dvojice.OrderByDescending(d => d.S).Select(d =>
            $"{d.S.ToString("0.0000", CultureInfo.InvariantCulture)}\t{radky[d.A].Citace}\t{KratkyParagraf(radky[d.A].Paragraf)}\t{radky[d.B].Citace}\t{KratkyParagraf(radky[d.B].Paragraf)}"));
        Console.WriteLine($"{v.Length:N0} vektorů, {(long)v.Length * (v.Length - 1) / 2:N0} srovnání za {hodiny.Elapsed:mm\\:ss}, dvojic: {dvojice.Count:N0}, zapsáno do {vystup}");
        return 0;
    }
}
