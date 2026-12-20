using System.Text;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace PravoLean;

/// <summary>
/// Hledá v textu předpisu věty, které zužují nebo vypínají pravidlo (výjimky, fikce, přednost jiného zákona), a hlídá,
/// že každou z nich převod zpracoval. Výjimka je v Leanu záznam s kotvou a doslovnou citací, v popisu řádek se značkou
/// vyjimka... Věta, která výjimkou není, má v popisu komentář se značkou bezvyjimky.., citací a důvodem.
/// </summary>
public static partial class Vyjimky
{
    /// <summary>Věta předpisu, kterou nesmí převod ani nález přejít mlčením.</summary>
    /// <param name="Cela">Věta i s návětím a písmeny, která k ní patří. Bez nich z ní nejde poznat, koho se týká.</param>
    public sealed record Misto(string Kotva, string Veta, string Druh, string Cela);

    public const string Vyjimka = "výjimka", JinyZakon = "jiný zákon", BezPopisu = "nezpracované ustanovení";

    [GeneratedRegex(@"neplatí|nevztahuj[eí]|nepoužij[eí]|neuplatn(?:í|uj[eí])|výjimk|vyjma|kromě|ledaže|nejde-li|nejedná-li|hledí se|se hledí|dovolávat|nepřísluší|považuj[eí]|nemusí|nevyžaduj[eí]|není povin|nelze\b[^.;]{0,60}\bpoužít|vyňat|jako by|jako kdyby|má se za to", RegexOptions.IgnoreCase)]
    private static partial Regex VyjimkaRe();

    [GeneratedRegex(@"nestanoví-li|nevyplývá-li|(?:pokud|jestliže)\b[^.;]{0,80}\b(?:nestanoví|nevyplývá)|stanoví-li[^.;]{0,60}\bjinak|stanoví(?:\s+\S+){0,4}\s+jinak", RegexOptions.IgnoreCase)]
    private static partial Regex JinyZakonRe();

    [GeneratedRegex(@"(?<=[.;])\s+(?=\(?[A-ZÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ])")]
    private static partial Regex HraniceVetRe();

    [GeneratedRegex(@"\s+")]
    private static partial Regex MezeryRe();

    public static string Norma(string s) => MezeryRe().Replace(s, " ").Trim();

    /// <summary>Věty ustanovení. Zkratky typu odst. 1 a písm. c) větu nedělí, protože po nich nenásleduje velké písmeno.</summary>
    public static IEnumerable<string> Vety(string text) => HraniceVetRe().Split(Norma(text)).Where(v => v.Length > 0);

    /// <summary>Věty s výjimkou nebo s předností jiného zákona v řádcích textu (kotva, tabulátor, text).</summary>
    public static List<Misto> Mista(IEnumerable<string> radky)
    {
        var r = radky.Select(x => x.Split('\t', 2)).Where(p => p.Length == 2).Select(p => (Kotva: p[0], Text: Norma(p[1]))).ToList();
        return
        [
            .. r.SelectMany(p => Vety(p.Text).Select(v => (p.Kotva, Veta: v, Druh: VyjimkaRe().IsMatch(v) ? Vyjimka : JinyZakonRe().IsMatch(v) ? JinyZakon : ""))
                .Where(m => m.Druh.Length > 0).Select(m => new Misto(m.Kotva, m.Veta, m.Druh, Cela(r, p, m.Veta)))),
        ];
    }

    static bool Uzavrena(string veta) => veta.TrimEnd().EndsWith('.');

    /// <summary>Doplní větu o neukončené návětí nadřazených ustanovení a o písmena a body, které na ni navazují.</summary>
    static string Cela(IReadOnlyList<(string Kotva, string Text)> radky, (string Kotva, string Text) radek, string veta)
    {
        var navesti = radky.Where(x => radek.Kotva.StartsWith(x.Kotva + "-", StringComparison.Ordinal)).Select(x => Vety(x.Text).LastOrDefault() ?? "")
            .Where(v => v.Length > 0 && !Uzavrena(v) && v[0] != '§');
        var pismena = Uzavrena(veta) || !radek.Text.EndsWith(veta, StringComparison.Ordinal) ? [] : radky.Where(x => x.Kotva.StartsWith(radek.Kotva + "-", StringComparison.Ordinal)).Select(x => x.Text);
        return string.Join(" ", [.. navesti, veta, .. pismena]);
    }

    [GeneratedRegex(@"\bustanoveni\s*:=\s*""([^""]+)""\s*,?\s*citace\s*:=\s*""((?:[^""\\]|\\.)*)""")]
    private static partial Regex LeanVyjimkaRe();

    /// <summary>Výjimky zapsané v Leanu: kotva a citace.</summary>
    public static List<(string Kotva, string Citace)> ZLeanu(string lean) =>
        [.. LeanVyjimkaRe().Matches(lean).Select(m => (m.Groups[1].Value, Norma(m.Groups[2].Value.Replace("\\\"", "\"").Replace("\\\\", "\\"))))];

    [GeneratedRegex(@"^theorem\s+(vyjimka_\w+)", RegexOptions.Multiline)]
    private static partial Regex VetaVyjimkyRe();

    [GeneratedRegex(@"[„""“]([^“”""]+)[“”""]\s*(.*)$")]
    private static partial Regex CitaceSDuvodemRe();

    [GeneratedRegex(@"\.r\s*\*\s*12|\.r\s*[+\-]\s*\d|[*+]\s*36[56]\b")]
    private static partial Regex VlastniCasRe();

    static bool Pokryva(string citace, string veta) =>
        citace.Contains(veta, StringComparison.Ordinal) || (veta.Contains(citace, StringComparison.Ordinal) && (VyjimkaRe().IsMatch(citace) || JinyZakonRe().IsMatch(citace)));

    /// <summary>Kotvy z popisu podle značky, včetně značek v komentářích.</summary>
    static IEnumerable<(string Hodnota, string Radek)> Znacky(string popis, string klic) =>
        popis.Split('\n').SelectMany(r => Flowbiz.Tagy(r).Where(t => t.Klic == klic).Select(t => (t.Hodnota, r.Trim())));

    [GeneratedRegex(@"^[a-z]+_[0-9a-z]+-odst_[0-9a-z]+")]
    private static partial Regex OdstavecRe();

    [GeneratedRegex(@"^(?:par|cl)_[0-9a-z]+")]
    private static partial Regex ParagrafRe();

    /// <summary>Ustanovení na úrovni odstavce (nebo celý paragraf bez odstavců).</summary>
    public static string Odstavec(string kotva) => OdstavecRe().Match(kotva) is { Success: true } m ? m.Value : Formalizace.Paragraf(kotva);

    /// <summary>
    /// Odstavce textu a paragrafy bez odstavců, které popis nemá v žádné značce: nikdo je nepřevedl ani nevysvětlil.
    /// Paragraf bez odstavců se počítá, jen když má vedle nadpisu i větu nebo písmena. Zrušený paragraf obsah nemá.
    /// </summary>
    public static List<string> Nezpracovane(IEnumerable<string> radky, string popis)
    {
        var znacky = new[] { "ustanoveni", "vyjimka", "bezvyjimky", "vynechano" }
            .SelectMany(k => Znacky(popis, k)).Select(z => z.Hodnota).ToHashSet();
        var casti = radky.Select(r => r.Split('\t', 2)).Where(p => p.Length == 2).Select(p => (Kotva: p[0], Text: p[1].Trim())).ToList();
        var sOdstavci = casti.Where(p => OdstavecRe().IsMatch(p.Kotva)).Select(p => Formalizace.Paragraf(p.Kotva)).ToHashSet();
        return
        [
            .. casti.Where(p => OdstavecRe().IsMatch(p.Kotva) || (ParagrafRe().IsMatch(p.Kotva) && !sOdstavci.Contains(Formalizace.Paragraf(p.Kotva))
                    && (p.Kotva.Contains('-') || Uzavrena(p.Text)) && !p.Text.Contains("zrušen", StringComparison.OrdinalIgnoreCase)))
                .Select(p => Odstavec(p.Kotva)).Distinct()
                .Where(o => Flowbiz.Ustanoveni(o) is var u && !znacky.Any(z => z == u || z.StartsWith(u + "-", StringComparison.Ordinal))),
        ];
    }

    /// <summary>Chyby brány převodu: nezpracované odstavce a věty s výjimkou, citace mimo text, výjimky bez ověřeného příkladu a vlastní počítání času.</summary>
    public static List<string> Kontrola(IReadOnlyList<string> radky, string popis, string lean)
    {
        var chyby = new List<string>();
        var text = radky.Select(r => r.Split('\t', 2)).Where(p => p.Length == 2).GroupBy(p => p[0]).ToDictionary(g => g.Key, g => Norma(string.Join(" ", g.Select(p => p[1]))));
        var zLeanu = ZLeanu(lean);
        foreach (var (kotva, citace) in zLeanu)
            if (!text.TryGetValue(kotva, out var t)) chyby.Add($"výjimka v Lean: kotva {kotva} v kusu není");
            else if (!t.Contains(citace, StringComparison.Ordinal)) chyby.Add($"výjimka v Lean: citace „{citace}“ není doslova v {kotva}");
        foreach (var kotva in zLeanu.Select(v => v.Kotva).Distinct())
            if (!Znacky(popis, "vyjimka").Any(z => z.Hodnota == Flowbiz.Ustanoveni(kotva)))
                chyby.Add($"popis nemá řádek se značkou vyjimka..{Flowbiz.Ustanoveni(kotva)}");

        var bez = new List<(string Kotva, string Citace)>();
        foreach (var (hodnota, radek) in Znacky(popis, "bezvyjimky"))
        {
            var m = CitaceSDuvodemRe().Match(radek);
            if (!m.Success || m.Groups[2].Value.Trim().Length < 15) { chyby.Add($"bezvyjimky..{hodnota}: chybí citace v „…“ a za ní důvod"); continue; }
            bez.Add((hodnota, Norma(m.Groups[1].Value)));
        }
        foreach (var m in Mista(radky).Where(m => m.Druh == Vyjimka))
            if (!zLeanu.Any(v => v.Kotva == m.Kotva && Pokryva(v.Citace, m.Veta)) && !bez.Any(b => b.Kotva == Flowbiz.Ustanoveni(m.Kotva) && Pokryva(b.Citace, m.Veta)))
                chyby.Add($"{m.Druh} v {m.Kotva} není zpracovaná: „{m.Veta}“");

        foreach (var (hodnota, radek) in Znacky(popis, "vynechano"))
            if (radek[(radek.IndexOf("vynechano..", StringComparison.Ordinal) + 11 + hodnota.Length)..].Trim().Length < 15) chyby.Add($"vynechano..{hodnota}: chybí důvod");
        chyby.AddRange(Nezpracovane(radky, popis).Select(o => $"odstavec {o} popis vůbec nezmiňuje"));

        var bezKomentaru = Regex.Replace(Regex.Replace(lean, @"/-.*?-/", "", RegexOptions.Singleline), @"--[^\n]*", "");
        if (VetaVyjimkyRe().Count(lean) < zLeanu.Count) chyby.Add($"Lean má {zLeanu.Count} výjimek, ale jen {VetaVyjimkyRe().Count(lean)} vět vyjimka_…, které ukazují člověka, na kterého pravidlo nedopadá");
        foreach (var z in VlastniCasRe().Matches(bezKomentaru).Select(m => m.Value).Distinct())
            chyby.Add($"Lean počítá čas sám („{z}“), použij Pravo.Cas (Lhuta, KalendarniRok, KalendarniMesic, KalendarniCtvrtleti)");
        return chyby;
    }

    /// <summary>Chyby nálezu: vychází z vynechaného ustanovení, nebo jeho příklad neověřuje, že pravidlo s výjimkami na člověka dopadá.</summary>
    public static List<string> KontrolaNalezu(string nazev, IEnumerable<string> ustanoveni, string? scenar, string popis, string lean)
    {
        var chyby = new List<string>();
        var paragrafy = ustanoveni.Select(Formalizace.Paragraf).ToHashSet();
        foreach (var (hodnota, _) in Znacky(popis, "vynechano"))
            if (paragrafy.Any(p => Flowbiz.Ustanoveni(p) == hodnota.Split('-')[0]))
                chyby.Add($"nález „{nazev}“: ustanovení {hodnota} je vynechané, převeď ho, může nález měnit");
        if (string.IsNullOrEmpty(scenar) || !ZLeanu(lean).Any(v => paragrafy.Contains(Formalizace.Paragraf(v.Kotva)))) return chyby;
        var veta = Regex.Match(lean, @"theorem\s+" + Regex.Escape(scenar) + @"\b(.*?):=\s*by", RegexOptions.Singleline);
        if (!veta.Success || !Regex.IsMatch(veta.Groups[1].Value, @"\.dopada\b.*=\s*true", RegexOptions.Singleline))
            chyby.Add($"nález „{nazev}“: věta {scenar} musí tvrdit i <pravidlo>.dopada <člověk> = true, že na něj nedopadá žádná výjimka");
        return chyby;
    }

    [GeneratedRegex(@"§\s*(\d+[a-z]?\b(?:\s*(?:,|až|–|-|a|i|nebo|anebo)\s*§?\s*\d+[a-z]?\b)*)")]
    private static partial Regex OdkazRe();

    [GeneratedRegex(@"(\d+[a-z]?)(?:\s*(?:až|–|-)\s*§?\s*(\d+[a-z]?))?")]
    private static partial Regex CisloNeboRozsahRe();

    static int Cislo(string s) => int.Parse(Regex.Match(s, @"\d+").Value);

    /// <summary>Věta jmenuje paragraf (i ve výčtu § 10, 12 a 14 nebo v rozsahu § 10 až 16). Odkazy do jiných zákonů se tím nerozliší, rozhodne až kontrola.</summary>
    public static bool Zminuje(string veta, string paragraf)
    {
        var p = paragraf.Replace("par_", "");
        return OdkazRe().Matches(veta).SelectMany(o => CisloNeboRozsahRe().Matches(o.Groups[1].Value)).Any(m => m.Groups[1].Value == p ||
            (m.Groups[2].Success && char.IsDigit(p[0]) && Cislo(m.Groups[1].Value) <= Cislo(p) && Cislo(p) <= Cislo(m.Groups[2].Value)));
    }

    /// <summary>
    /// Místa, která může nález přehlédnout: výjimky v paragrafech, které cituje, výjimky jinde v předpisu, které na ně odkazují,
    /// přednost jiného zákona v citovaném odstavci a odstavce citovaných paragrafů, které převod vůbec nezmiňuje.
    /// </summary>
    public static List<Misto> MistaNalezu(IReadOnlyCollection<string> ustanoveni, IReadOnlyList<string> radky, IReadOnlyList<Misto> mista, string popis)
    {
        var paragrafy = ustanoveni.Select(Formalizace.Paragraf).ToHashSet();
        var odstavce = ustanoveni.Select(Odstavec).ToHashSet();
        var vysledek = mista.Where(m => m.Druh == Vyjimka
            ? paragrafy.Contains(Formalizace.Paragraf(m.Kotva)) || paragrafy.Any(p => p.StartsWith("par_", StringComparison.Ordinal) && Zminuje(m.Cela, p))
            : odstavce.Contains(Odstavec(m.Kotva))).ToList();
        var nezpracovane = Nezpracovane(radky.Where(r => paragrafy.Contains(Formalizace.Paragraf(r.Split('\t')[0]))), popis).ToHashSet();
        vysledek.AddRange(radky.Select(r => r.Split('\t', 2)).Where(p => p.Length == 2 && nezpracovane.Contains(Odstavec(p[0])))
            .Where(p => !vysledek.Any(m => m.Kotva == p[0])).Select(p => new Misto(p[0], Norma(p[1]), BezPopisu, Norma(p[1]))));
        return vysledek;
    }

    /// <summary>Otisk míst, ke kterým se kontrola nálezu vyjádřila. Když se text nebo popis změní, nález se posoudí znovu.</summary>
    public static string Otisk(IEnumerable<Misto> mista) => string.Join("\n", mista.Select(m => $"{m.Kotva}\t{m.Cela}")) is { Length: > 0 } s
        ? Convert.ToHexStringLower(System.Security.Cryptography.SHA256.HashData(Encoding.UTF8.GetBytes(s)))[..16] : "";

    /// <summary>vyjimky &lt;text.tsv&gt; &lt;složka&gt;: přehled, co převod předpisu nezpracoval. Nic nemění.</summary>
    public static int Prehled(string textSoubor, string slozka)
    {
        var radky = File.ReadAllLines(textSoubor);
        var popis = Popis(slozka);
        var mista = Mista(radky);
        var nezpracovane = Nezpracovane(radky, popis);
        Console.WriteLine($"Vět s výjimkou {mista.Count(m => m.Druh == Vyjimka)}, s předností jiného zákona {mista.Count(m => m.Druh == JinyZakon)}, odstavců bez popisu {nezpracovane.Count}");
        var kontrola = Path.Combine(slozka, "kontrola.json") is var k && File.Exists(k) ? JsonNode.Parse(File.ReadAllText(k))!.AsObject() : [];
        var nalezy = Directory.GetFiles(Path.Combine(slozka, "kusy"), "kus*.json").SelectMany(f => (JsonNode.Parse(File.ReadAllText(f))!["nalezy"] as JsonArray ?? []).Select(n => n!))
            .Select(n => (Id: Formalizace.IdNalezu(n), Mista: MistaNalezu([.. (n["ustanoveni"] as JsonArray ?? []).Select(u => u?.ToString() ?? "")], radky, mista, popis))).DistinctBy(n => n.Id).ToList();
        Console.WriteLine($"Nálezů {nalezy.Count}, s výjimkou v okolí {nalezy.Count(n => n.Mista.Count > 0)}, na kontrolu výjimek čeká {nalezy.Count(n => !Formalizace.VerdiktPlati(kontrola[n.Id], n.Mista))}");
        foreach (var m in mista.Where(m => m.Druh == Vyjimka)) Console.WriteLine($"  {m.Kotva}: {m.Veta}");
        foreach (var o in nezpracovane) Console.WriteLine($"  bez popisu: {o}");
        return 0;
    }

    /// <summary>Všechny popisy předpisu dohromady: kusy i ručně psané soubory ve složce.</summary>
    public static string Popis(string slozka) => string.Join("\n", Directory.GetFiles(slozka, "*.flowbiz", SearchOption.AllDirectories).Order(StringComparer.Ordinal).Select(File.ReadAllText));
}
