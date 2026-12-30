using System.Diagnostics;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace PravoLean;

/// <summary>
/// Formalizace předpisu po kusech přes ClaudePool: z textu kusu vznikne popis ve FlowBizSpec, modul Lean
/// s pravidly a scénáři a seznam nálezů (lemplovina, sviňárna, netáhlovina). Kus se přijme, jen když projde
/// kontrola popisu, build Leanu a audit zakázaných konstrukcí. Jinak dostane model chyby zpátky k opravě.
/// </summary>
public static partial class Formalizace
{
    public sealed record Kus(List<string> Paragrafy, List<string> Radky);
    public sealed record Vystup(string Flowbiz, string Lean, List<JsonObject> Nalezy, List<string> OdkazyEu);

    /// <summary>Předpis k formalizaci podle záznamu ve formalizace/predpisy.json: citace, název, jméno modulu Lean a ručně hotové paragrafy.</summary>
    public sealed record PredpisFormalizace(string Slozka, string Citace, string Nazev, string Modul, IReadOnlySet<string> RucneHotove);

    public static PredpisFormalizace Nastaveni(JsonNode meta) => new(
        meta["slozka"]!.GetValue<string>(), meta["predpis"]!.GetValue<string>(), meta["nazev"]!.GetValue<string>(),
        meta["modul"]?.GetValue<string>() ?? "Spravni",
        (meta["rucne_hotove"] as JsonArray ?? []).Select(x => x!.GetValue<string>()).ToHashSet());

    /// <summary>Nastavení předpisu ze složky formalizace/&lt;složka&gt; a jejího záznamu ve formalizace/predpisy.json.</summary>
    public static PredpisFormalizace NastaveniSlozky(string slozka)
    {
        var jmeno = Path.GetFileName(Path.GetFullPath(slozka).TrimEnd('/'));
        var soubor = Path.Combine(Path.GetDirectoryName(Path.GetFullPath(slozka).TrimEnd('/'))!, "predpisy.json");
        var meta = (JsonNode.Parse(File.ReadAllText(soubor)) as JsonArray)?.FirstOrDefault(m => m?["slozka"]?.GetValue<string>() == jmeno)
            ?? throw new InvalidOperationException($"Předpis {jmeno} není ve {soubor}.");
        return Nastaveni(meta);
    }

    public static readonly HashSet<string> Typy = ["lemplovina", "svinarna", "netahlovina"];

    [GeneratedRegex(@"^(par_[0-9]+[a-z]*)")]
    private static partial Regex ParagrafRe();

    public static string Paragraf(string kotva) => ParagrafRe().Match(kotva) is { Success: true } m ? m.Groups[1].Value : kotva.Split('-')[0];

    /// <summary>Rozdělí řádky textu (kotva, tabulátor, text) na kusy celých paragrafů do zhruba daného počtu znaků.
    /// Dokument bez paragrafů (mezinárodní smlouva, nález) se dělí stejně po článcích, částech a bodech.</summary>
    public static List<Kus> Kusy(IEnumerable<string> radky, int maxZnaku, IReadOnlySet<string> hotove)
    {
        var seznam = radky.ToList();
        var maParagrafy = seznam.Any(r => Paragraf(r.Split('\t')[0]).StartsWith("par_"));
        var podleParagrafu = new List<(string Par, List<string> Radky)>();
        foreach (var r in seznam)
        {
            var par = Paragraf(r.Split('\t')[0]);
            if (maParagrafy ? !par.StartsWith("par_") : par.Contains("esel-esb:")) continue;
            if (podleParagrafu.Count == 0 || podleParagrafu[^1].Par != par) podleParagrafu.Add((par, []));
            podleParagrafu[^1].Radky.Add(r);
        }
        var kusy = new List<Kus>();
        Kus? aktualni = null;
        var znaku = 0;
        foreach (var (par, rs) in podleParagrafu.Where(p => !hotove.Contains(p.Par)))
        {
            var delka = rs.Sum(r => r.Length);
            if (aktualni is null || (znaku + delka > maxZnaku && aktualni.Paragrafy.Count > 0))
            {
                aktualni = new Kus([], []);
                kusy.Add(aktualni);
                znaku = 0;
            }
            if (!aktualni.Paragrafy.Contains(par)) aktualni.Paragrafy.Add(par);
            aktualni.Radky.AddRange(rs);
            znaku += delka;
        }
        return kusy;
    }

    /// <summary>Vytáhne z odpovědi modelu objekt JSON. Nálezy s neznámým typem zahodí.</summary>
    public static Vystup? ParseOdpoved(string odpoved)
    {
        var a = odpoved.IndexOf('{');
        var b = odpoved.LastIndexOf('}');
        if (a < 0 || b <= a) return null;
        JsonNode? n;
        try { n = JsonNode.Parse(odpoved[a..(b + 1)]); } catch (JsonException) { return null; }
        if (n?["flowbiz"]?.GetValue<string>() is not { } f || n["lean"]?.GetValue<string>() is not { } l) return null;
        var nalezy = (n["nalezy"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .Where(x => x["typ"]?.GetValue<string>() is { } t && Typy.Contains(t))
            .Select(x => (JsonObject)x.DeepClone())
            .ToList();
        var eu = (n["odkazy_eu"] as JsonArray ?? []).Select(x => x?.ToString() ?? "").Where(s => s.Length > 0).ToList();
        return new Vystup(f, l, nalezy, eu);
    }

    [GeneratedRegex(@"\b(sorry|admit|axiom|native_decide|implemented_by|extern|unsafe)\b")]
    private static partial Regex ZakazaneRe();

    /// <summary>Zakázané konstrukce v kódu Lean mimo komentáře.</summary>
    public static List<string> Audit(string lean)
    {
        var bezKomentaru = Regex.Replace(lean, @"/-.*?-/", "", RegexOptions.Singleline);
        bezKomentaru = Regex.Replace(bezKomentaru, @"--[^\n]*", "");
        return [.. ZakazaneRe().Matches(bezKomentaru).Select(m => m.Value).Distinct()];
    }

    [GeneratedRegex(@"/--\s*(.*?)\s*-/\s*theorem\s+([A-Za-z_][A-Za-z0-9_]*)", RegexOptions.Singleline)]
    private static partial Regex DocVetaRe();

    [GeneratedRegex(@"^theorem\s", RegexOptions.Multiline)]
    private static partial Regex VetaRe();

    /// <summary>Doc komentáře vět (scénářů) podle jména věty.</summary>
    public static Dictionary<string, string> DocVety(string lean) =>
        DocVetaRe().Matches(lean).GroupBy(m => m.Groups[2].Value)
            .ToDictionary(g => g.Key, g => Regex.Replace(g.Last().Groups[1].Value, @"\s+", " ").Trim());

    public static int PocetVet(string lean) => VetaRe().Matches(lean).Count;

    /// <summary>Stabilní id nálezu formalizace: F a osm šestnáctkových číslic z typu, názvu a ustanovení.</summary>
    public static string IdNalezu(JsonNode n)
    {
        var klic = $"{n["typ"]}|{n["nazev"]}|{string.Join(",", (n["ustanoveni"] as JsonArray ?? []).Select(x => x?.ToString()))}";
        return "F" + Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(Encoding.UTF8.GetBytes(klic)))[..8];
    }

    static string UrlPredpisu(string citace) => citace.Split(' ')[0].Split('/') is [var c, var r] ? $"https://e-sbirka.gov.cz/sb/{r}/{c}" : "https://e-sbirka.gov.cz";

    /// <summary>Data pro web: jen nálezy s doslovnou citací, které kontrola druhým modelem potvrdila, a čísla o formalizaci.</summary>
    public static JsonObject Zverejnit(IReadOnlyList<JsonNode> kusy, IReadOnlyDictionary<string, JsonObject> verdikty, string citace, string nazev, string zneniK, IReadOnlyList<string> radky)
    {
        var url = UrlPredpisu(citace);
        var vsechny = kusy.SelectMany(k => (k["nalezy"] as JsonArray ?? []).Select(n => (Kus: k, N: n!))).ToList();
        var potvrzene = new JsonArray();
        var bezCitace = 0;
        foreach (var (kus, n) in vsechny)
        {
            var id = IdNalezu(n);
            if (!verdikty.TryGetValue(id, out var v) || v["verdikt"]?.GetValue<string>() != "potvrzeno") continue;
            // Citaci ověřuje program. Potvrzení modelem ji nenahrazuje.
            if (Citat.ChybyNalezu(n, radky).Count > 0) { bezCitace++; continue; }
            var o = new JsonObject
            {
                ["id"] = id,
                ["typ"] = n["typ"]?.GetValue<string>(),
                ["nazev"] = n["nazev"]?.GetValue<string>(),
                ["popis"] = n["popis"]?.GetValue<string>() + (v["omezeni"]?.GetValue<string>() is { Length: > 0 } om ? " " + om : ""),
                ["ustanoveni"] = new JsonArray([.. (n["ustanoveni"] as JsonArray ?? []).Select(x => x?.ToString() ?? "").Select(k =>
                    (JsonNode)new JsonObject { ["kotva"] = k, ["text"] = Pravidla.Ustanoveni(k), ["url"] = url + "#" + k })]),
                ["citace"] = n["citace"]?.DeepClone(),
                ["overeni"] = v["duvod"]?.GetValue<string>(),
            };
            if (n["scenar"]?.GetValue<string>() is { Length: > 0 } s)
                o["lean"] = new JsonObject { ["veta"] = $"{kus["modul"]}.{s}", ["tvrzeni"] = n["scenar_popis"]?.GetValue<string>() ?? "" };
            potvrzene.Add(o);
        }
        return new JsonObject
        {
            ["predpis"] = citace,
            ["nazev"] = nazev,
            ["zneni_k"] = zneniK,
            ["kusu"] = kusy.Count,
            ["paragrafu"] = kusy.Sum(k => (k["paragrafy"] as JsonArray)?.Count ?? 0),
            ["pravidel"] = kusy.Sum(k => k["pravidel"]?.GetValue<int>() ?? 0),
            ["scenaru"] = kusy.Sum(k => k["scenaru"]?.GetValue<int>() ?? 0),
            ["kontrola"] = new JsonObject
            {
                ["celkem"] = vsechny.Count(x => verdikty.ContainsKey(IdNalezu(x.N))),
                ["potvrzeno"] = potvrzene.Count,
                ["bez_citace"] = bezCitace,
            },
            ["nalezy"] = potvrzene,
        };
    }

    public static string PromptKontroly(PredpisFormalizace predpis, IEnumerable<(string Id, JsonNode N)> nalezy, IReadOnlyDictionary<string, string> text) => $$"""
        Jsi kontrolor. Jiný model formalizoval {{predpis.Nazev}} ({{predpis.Citace}}) a hlásí problémy tří typů:
        lemplovina (text jde číst dvojím způsobem s jiným výsledkem), svinarna (jasné legální pravidlo, které dopadá na člověka
        nespravedlivě nebo ukazuje na chybu), netahlovina (situace, kterou předpis neupravuje, přestože by měl).
        U každého nálezu rozhodni podle citovaného textu, jestli obstojí. Zamítni nález, který si text vymýšlí, přehání
        nebo přehlíží jiné ustanovení téhož zákona, které věc řeší. Buď přísný.
        Lemplovinu a netáhlovinu zamítni i tehdy, když jde o běžný neurčitý pojem nebo rozumnou úpravu.
        Sviňárna je legální z definice a často záměrná. Nezamítej ji proto, že pravidlo je výslovné, záměrné nebo slouží
        právní jistotě. Zamítni ji, jen když text nedokládá, že člověk přijde o právo, peníze nebo čas kvůli něčemu,
        co sám nezavinil nebo nemohl ovlivnit, nebo když scénář újmu přehání.
        Zamítni i nález, který zaměňuje lhůtu (rok ode dne) a kalendářní období (kalendářní rok, kalendářní měsíc).
        Zvlášť odpověz na "platnost": napiš "pochybnost", když víš nebo tušíš, že citovaný text dnes neplatí nebo se nepoužívá, například
        že ho zrušil Ústavní soud, změnila novela nebo ho soudy vykládají opačně než nález. Důvod napiš do "duvod". Jinak napiš
        "bez_pochybnosti". Pochybný nález se nezveřejní, takže pochybnost nikdy neschovávej jen do důvodu.

        {{string.Join("\n\n", nalezy.Select(x => $"ID {x.Id}\ntyp: {x.N["typ"]}\nnázev: {x.N["nazev"]}\npopis: {x.N["popis"]}\nscénář: {x.N["scenar_popis"]}\ntext:\n" +
            string.Join("\n", (x.N["ustanoveni"] as JsonArray ?? []).Select(k => k?.ToString() ?? "").SelectMany(k => text.Where(t => t.Key == k || t.Key.StartsWith(Paragraf(k) + "-") || t.Key == Paragraf(k)).Select(t => t.Key + ": " + t.Value)).Distinct())))}}

        Odpověz jen polem JSON: [{"id": "...", "verdikt": "potvrzeno|zamitnuto", "platnost": "bez_pochybnosti|pochybnost", "duvod": "jedna až dvě věty česky"}]
        """;

    /// <summary>
    /// Záznam prvního kola. Potvrzený nález s pochybností o platnosti textu dostane verdikt „pochybnost“ a na web nejde. Odpověď, která
    /// se k platnosti nevyjádří, vrátí null a nález se posoudí znovu.
    /// </summary>
    public static JsonObject? PrvniVerdikt(JsonObject v, string model)
    {
        if (v["verdikt"]?.ToString() is not ("potvrzeno" or "zamitnuto") || v["platnost"]?.ToString() is not ("bez_pochybnosti" or "pochybnost")) return null;
        var verdikt = v["verdikt"]!.ToString() == "potvrzeno" && v["platnost"]!.ToString() == "pochybnost" ? "pochybnost" : v["verdikt"]!.ToString();
        return new JsonObject { ["verdikt"] = verdikt, ["platnost"] = v["platnost"]!.ToString(), ["duvod"] = v["duvod"]?.ToString() ?? "", ["model"] = model };
    }

    /// <summary>Text, ze kterého jsou všechny kusy převodu. Null, když se liší nebo ho některý kus nemá zapsaný.</summary>
    public static string? TextKusu(IReadOnlyList<JsonNode> kusy) =>
        kusy.Select(k => k["text_otisk"]?.ToString()).Distinct().ToList() is [{ } jediny] ? jediny : null;

    /// <summary>Platí uložený verdikt pro dnešní text? Potvrzení musí být k témuž textu a s odpovědí na platnost, zamítnutí platí vždy.</summary>
    public static bool VerdiktKTextu(JsonObject zaznam, string otisk) =>
        zaznam["verdikt"]?.ToString() == "zamitnuto" || (zaznam["platnost"] is not null && zaznam["text_otisk"]?.ToString() == otisk);

    /// <summary>Druhé kolo kontroly: potvrzené nálezy a věty zákona, které je mohou zužovat. Verdikt prvního kola se znovu nehodnotí.</summary>
    public static string PromptVyjimek(PredpisFormalizace predpis, IEnumerable<(string Id, JsonNode N)> nalezy, IReadOnlyDictionary<string, List<Vyjimky.Misto>> mista) => $$"""
        Nálezy níže popisují problémy předpisu {{predpis.Nazev}} ({{predpis.Citace}}) a jsou už potvrzené. Jestli jsou závažné nebo dobře
        zařazené, neřeš. Zjisti jen, jestli jejich popis nezamlčuje výjimku. Pod každým nálezem jsou očíslovaná MÍSTA, věty téhož zákona.
        Ke každému místu napiš jedno z:
        - "popsano": popis nálezu už to říká, nebo je nález právě o tom,
        - "nesouvisi": lidí a situace, o kterých popis mluví, se to netýká,
        - "zuzuje": někomu nebo v některé situaci, na kterou popis podle svých slov míří, to problém bere, a popis to neříká,
        - "vyvraci": problém kvůli tomuto místu nenastane nikomu.
        Čti popis doslova jako laik. Když mluví obecně o každém a místo někoho vyjímá, je to "zuzuje", i když příklad sám sedí.
        Obecná poznámka, že jiný zákon může stanovit jinak, je "nesouvisi", pokud nejmenuje konkrétní lidi nebo řízení.
        Je-li některé místo "zuzuje", napiš do "omezeni" jednu nebo dvě věty pro laika, koho nebo kdy se problém netýká. Začni slovem
        „Neplatí“, lidi pojmenuj obyčejnými slovy (například žadatel místo účastník podle § 27 odst. 1) a čísla paragrafů nepiš.
        Je-li některé místo "vyvraci", napiš do "duvod" jednou větou proč.

        {{string.Join("\n\n", nalezy.Select(x => $"ID {x.Id}\nnázev: {x.N["nazev"]}\npopis: {x.N["popis"]}\npříklad: {x.N["scenar_popis"]}\nustanovení: {string.Join(", ", (x.N["ustanoveni"] as JsonArray ?? []).Select(u => Pravidla.Ustanoveni(u?.ToString() ?? "")))}\nMÍSTA:\n" +
            string.Join("\n", mista[x.Id].Select((m, i) => $"{i + 1}. {Pravidla.Ustanoveni(m.Kotva)} ({m.Druh}): {m.Cela}"))))}}

        Odpověz jen polem JSON: [{"id": "...", "mista": [{"misto": 1, "jak": "popsano|nesouvisi|zuzuje|vyvraci"}], "omezeni": "", "duvod": ""}]
        """;

    /// <summary>
    /// Doplní k potvrzenému záznamu výsledek kontroly výjimek, nebo vrátí null, když je odpověď neúplná: musí se vyjádřit ke všem
    /// místům a u zúženého nálezu říct, koho se netýká. Místo, které nález vyvrací, je námitka a rozhodne o ní druhé posouzení
    /// (PoDruhem). Do té doby verdikt zůstává.
    /// </summary>
    public static JsonObject? SVyjimkami(JsonObject zaznam, JsonObject v, IReadOnlyList<Vyjimky.Misto> mista)
    {
        var jak = (v["mista"] as JsonArray ?? []).OfType<JsonObject>().Where(m => m["misto"] is JsonValue c && c.TryGetValue<int>(out _))
            .GroupBy(m => m["misto"]!.GetValue<int>()).ToDictionary(g => g.Key, g => g.Last()["jak"]?.ToString() ?? "");
        if (Enumerable.Range(1, mista.Count).Any(i => jak.GetValueOrDefault(i) is not ("popsano" or "nesouvisi" or "zuzuje" or "vyvraci"))) return null;
        JsonArray Kotvy(string druh) => new([.. Enumerable.Range(1, mista.Count).Where(i => jak[i] == druh).Select(i => mista[i - 1].Kotva).Distinct().Select(k => (JsonNode)k)]);
        var z = (JsonObject)zaznam.DeepClone();
        foreach (var k in new[] { "omezeni", "zuzuje", "vyvraci", "namitka", "podruhe" }) z.Remove(k);
        z["mista_otisk"] = Vyjimky.Otisk(mista);
        var vyvraci = Kotvy("vyvraci");
        if (vyvraci.Count > 0)
        {
            if (v["duvod"]?.ToString().Trim() is not { Length: > 0 } duvod) return null;
            (z["namitka"], z["vyvraci"]) = (duvod, vyvraci);
        }
        if (Kotvy("zuzuje") is { Count: > 0 } zuzuje)
        {
            if (Omezeni(v) is { } o) (z["omezeni"], z["zuzuje"]) = (o, zuzuje);
            else if (vyvraci.Count == 0) return null;
        }
        return z;
    }

    static string? Omezeni(JsonObject v) => v["omezeni"]?.ToString().Trim() is { } o && o.StartsWith("Neplatí", StringComparison.Ordinal) ? o : null;

    /// <summary>Má nález námitku, kterou ještě nikdo neposoudil podruhé?</summary>
    public static bool CekaNaDruhe(JsonNode? zaznam) => zaznam is JsonObject z && z["vyvraci"] is not null && z["podruhe"] is null;

    /// <summary>Zamítnutí výjimkou bez druhého posouzení vrátí mezi potvrzené s námitkou, která na něj čeká.</summary>
    public static JsonObject ObnovNamitku(JsonObject zaznam)
    {
        if (!CekaNaDruhe(zaznam) || zaznam["verdikt"]?.ToString() != "zamitnuto") return zaznam;
        var z = (JsonObject)zaznam.DeepClone();
        (z["verdikt"], z["namitka"], z["duvod"]) = ("potvrzeno", z["duvod"]?.ToString(), "");
        return z;
    }

    /// <summary>
    /// Třetí kolo: nezávislé posouzení nálezu, u kterého druhé kolo našlo námitku. Dotaz námitku ani její důvod neprozradí a chce
    /// doslovnou větu zákona, podle které se příklad řídí.
    /// </summary>
    public static string PromptDruhy(PredpisFormalizace predpis, IEnumerable<(string Id, JsonNode N)> nalezy, Func<string, IEnumerable<string>> texty) => $$"""
        Nálezy níže popisují, co má způsobit {{predpis.Nazev}} ({{predpis.Citace}}). Ke každému je text dotčených paragrafů.
        Zjisti, jestli popsaný následek podle textu opravdu nastane. Postupuj takhle:
        1. Z popisu a příkladu zjisti, o koho jde a co se stalo (například jakým způsobem úřad doručoval).
        2. Najdi větu zákona, která se týká právě tohoto případu. Když odstavec upravuje víc případů, každý má svoje pravidlo.
        3. Podle ní rozhodni a napiš do "nastane":
        - "ano": následek nastane tak, jak ho popis uvádí,
        - "nekdy": nastane, ale ne každému nebo ne vždy, a popis to neříká,
        - "ne": nenastane nikomu, protože zákon říká něco jiného.
        Do "veta" opiš doslova celou větu zákona, o kterou se rozhodnutí opírá. Do "duvod" napiš jednu nebo dvě věty česky.
        Jen u "nekdy" napiš do "omezeni" jednu nebo dvě věty pro laika, koho nebo kdy se problém netýká. Začni slovem „Neplatí“ a čísla
        paragrafů nepiš. Jestli je nález závažný nebo dobře zařazený, neřeš.

        {{string.Join("\n\n", nalezy.Select(x => $"ID {x.Id}\nnázev: {x.N["nazev"]}\npopis: {x.N["popis"]}\npříklad: {x.N["scenar_popis"]}\nustanovení: {string.Join(", ", (x.N["ustanoveni"] as JsonArray ?? []).Select(u => Pravidla.Ustanoveni(u?.ToString() ?? "")))}\nTEXT:\n" + string.Join("\n", texty(x.Id))))}}

        Odpověz jen polem JSON: [{"id": "...", "nastane": "ano|nekdy|ne", "veta": "", "omezeni": "", "duvod": ""}]
        """;

    /// <summary>
    /// Rozhodnutí o námitce. Nález se zamítne, jen když i druhé posouzení řekne, že problém nenastane, a opře se o větu, která v textu
    /// opravdu je. Jinak zůstává, případně zúžený. Neúplná odpověď vrátí null a nález se posoudí znovu.
    /// </summary>
    public static JsonObject? PoDruhem(JsonObject zaznam, JsonObject v, IEnumerable<string> texty)
    {
        static string Rovne(string s) => Regex.Replace(s, @"\s+", " ").Trim().Trim('„', '“', '”', '"', ' ', '.', '…');
        if (v["duvod"]?.ToString().Trim() is not { Length: > 0 } duvod) return null;
        var z = (JsonObject)zaznam.DeepClone();
        switch (v["nastane"]?.ToString())
        {
            case "ano": break;
            case "nekdy":
                if (Omezeni(v) is not { } o) return null;
                z["omezeni"] = o;
                break;
            case "ne":
                if (Rovne(v["veta"]?.ToString() ?? "") is not { Length: >= 20 } veta || !texty.Any(t => Rovne(t).Contains(veta, StringComparison.Ordinal))) return null;
                (z["verdikt"], z["duvod"]) = ("zamitnuto", duvod);
                break;
            default: return null;
        }
        if (z["duvod"]?.ToString() is null or "") z["duvod"] = duvod;
        z["podruhe"] = new JsonObject { ["nastane"] = v["nastane"]!.ToString(), ["veta"] = v["veta"]?.ToString() ?? "", ["duvod"] = duvod };
        return z;
    }

    /// <summary>Platí uložený záznam i pro dnešní seznam míst? Zamítnutý nebo pochybný nález a nález bez míst se na výjimky nekontroluje.</summary>
    public static bool VerdiktPlati(JsonNode? zaznam, IReadOnlyList<Vyjimky.Misto> mista) =>
        zaznam is JsonObject z && !CekaNaDruhe(z) && (mista.Count == 0 || z["verdikt"]?.ToString() != "potvrzeno" || z["mista_otisk"]?.ToString() == Vyjimky.Otisk(mista));

    /// <summary>Jsou přijaté všechny kusy předpisu: kusNN.json, nebo obě půlky kusNNa.json a kusNNb.json.</summary>
    public static bool VsechnyKusyPrijate(string slozka, int pocetKusu) => Enumerable.Range(1, pocetKusu).All(i =>
        Prijaty(i.ToString("00"), c => File.Exists(Path.Combine(slozka, "kusy", $"kus{c}.json"))));

    /// <summary>Kolik znaků textu jde do jednoho dotazu. Nad touto velikostí odpověď často nestihne časový limit.</summary>
    public const int MaxZnakuDotazu = 2000;

    /// <summary>Jestli je kus přijatý celý, nebo má přijaté obě poloviny. Polovina může být dál rozpůlená.</summary>
    public static bool Prijaty(string cislo, Func<string, bool> maZaznam) =>
        maZaznam(cislo) || (cislo.Length < 12 && Prijaty(cislo + "a", maZaznam) && Prijaty(cislo + "b", maZaznam));

    /// <summary>Čísla částí kusu, které mají záznam: celý kus, nebo jeho poloviny v pořadí textu.</summary>
    public static List<string> Casti(string cislo, Func<string, bool> maZaznam) =>
        maZaznam(cislo) ? [cislo] : cislo.Length >= 12 ? [] : [.. Casti(cislo + "a", maZaznam), .. Casti(cislo + "b", maZaznam)];

    /// <summary>Jestli se kus má rozpůlit ještě před dotazem. Jediný paragraf se nedělí.</summary>
    public static bool Rozdelit(Kus kus) => kus.Paragrafy.Count > 1 && kus.Radky.Sum(r => r.Length) > MaxZnakuDotazu;

    /// <summary>Rozpůlí kus podle počtu paragrafů.</summary>
    public static (Kus A, Kus B) Pulky(Kus kus)
    {
        var pul = kus.Paragrafy.Count / 2;
        Kus Cast(List<string> paragrafy) => new(paragrafy, [.. kus.Radky.Where(r => paragrafy.Contains(Paragraf(r.Split('\t')[0])))]);
        return (Cast([.. kus.Paragrafy.Take(pul)]), Cast([.. kus.Paragrafy.Skip(pul)]));
    }

    /// <summary>Jméno sezení v ClaudePoolu: složka předpisu a kus, aby souběžné převody nesdílely sezení. Dva převody
    /// téhož kusu naráz odliší PRAVO_SEZENI.</summary>
    public static string JmenoSezeni(string slozka, string kus) => $"{(Environment.GetEnvironmentVariable("PRAVO_SEZENI") is { Length: > 0 } s ? s : "pravo-formalizace")}-{Path.GetFileName(slozka.TrimEnd('/'))}-{kus}";

    /// <summary>zverejni &lt;text.tsv&gt; &lt;složka&gt; &lt;znění k&gt;: kontrola nálezů druhým modelem a zápis zverejnit.json.</summary>
    public static int Zverejni(string textSoubor, string slozka, string zneniK)
    {
        var predpis = NastaveniSlozky(slozka);
        var url = Environment.GetEnvironmentVariable("CLAUDEPOOL") ?? "http://127.0.0.1:8765";
        var model = Environment.GetEnvironmentVariable("KONTROLA_MODEL") ?? "sonnet";
        // Zamítnutí potvrzuje jiný model než ten, který vznesl námitku. Námitek je málo, proto může být silnější.
        var modelDruhy = Environment.GetEnvironmentVariable("KONTROLA_MODEL_DRUHY") ?? "opus";
        var text = File.ReadLines(textSoubor).Select(r => r.Split('\t', 2)).Where(p => p.Length == 2)
            .GroupBy(p => p[0]).ToDictionary(g => g.Key, g => string.Join(" ", g.Select(p => p[1])));
        var kusy = Directory.GetFiles(Path.Combine(slozka, "kusy"), "kus*.json").Order(StringComparer.Ordinal)
            .Select(f => JsonNode.Parse(File.ReadAllText(f))!).ToList();
        var cacheSoubor = Path.Combine(slozka, "kontrola.json");
        var cache = File.Exists(cacheSoubor) ? JsonNode.Parse(File.ReadAllText(cacheSoubor))!.AsObject() : [];
        foreach (var id in cache.Select(p => p.Key).ToList()) if (cache[id] is JsonObject stary) cache[id] = ObnovNamitku(stary).DeepClone();
        var otisk = DnesniZneni.Otisk(textSoubor);
        foreach (var id in cache.Where(p => p.Value is JsonObject z && !VerdiktKTextu(z, otisk)).Select(p => p.Key).ToList()) cache.Remove(id);
        var radky = File.ReadAllLines(textSoubor);
        var mistaPredpisu = Vyjimky.Mista(radky);
        var popis = Vyjimky.Popis(slozka);
        var vsechny = kusy.SelectMany(k => (k["nalezy"] as JsonArray ?? []).Select(n => (Id: IdNalezu(n!), N: n!))).DistinctBy(x => x.Id).ToList();
        var mista = vsechny.ToDictionary(x => x.Id, x => Vyjimky.MistaNalezu([.. (x.N["ustanoveni"] as JsonArray ?? []).Select(u => u?.ToString() ?? "")], radky, mistaPredpisu, popis));
        using var http = new HttpClient { Timeout = TimeSpan.FromMinutes(10) };

        // Pošle nálezy po dávkách a předá každou odpověď o nálezu dál. Po každé dávce uloží, co už je hotové.
        void Davky(string kolo, string model, List<(string Id, JsonNode N)> nalezy, Func<(string Id, JsonNode N)[], string> zadani, Func<string, JsonObject, JsonObject?> vyhodnot)
        {
            Console.WriteLine($"{kolo}: {nalezy.Count}, model {model}");
            foreach (var davka in nalezy.Chunk(8))
            {
                var jmeno = JmenoSezeni(slozka, "kontrola");
                try
                {
                    Brzda.Pockej(http, url);
                    var dotaz = zadani(davka);
                    var odp = Llm.Zeptej(http, url, jmeno, dotaz, model);
                    for (var preruseni = new Llm.Preruseni(); preruseni.Zopakovat(odp.Status);) odp = Llm.Zeptej(http, url, jmeno, dotaz, model);
                    var vysledek = odp.Text;
                    var a = vysledek.IndexOf('[');
                    var b = vysledek.LastIndexOf(']');
                    if (a < 0 || b <= a) { Console.WriteLine("  odpověď bez pole JSON"); continue; }
                    foreach (var v in JsonNode.Parse(vysledek[a..(b + 1)])!.AsArray().OfType<JsonObject>())
                        if (v["id"]?.GetValue<string>() is { } id && davka.Any(x => x.Id == id))
                        {
                            if (vyhodnot(id, v) is { } zaznam) cache[id] = zaznam;
                            else Console.WriteLine($"  {id}: neúplná odpověď, nález se posoudí znovu");
                        }
                }
                catch (Exception e) { Console.WriteLine($"  dávka selhala: {e.GetBaseException().Message}"); }
                finally { try { http.PostAsync(url + "/stop", new StringContent(new JsonObject { ["name"] = jmeno }.ToJsonString(), Encoding.UTF8, "application/json")).Wait(); } catch { } }
                File.WriteAllText(cacheSoubor, cache.ToJsonString(Zapis));
            }
        }

        Davky("Nálezů ke kontrole", model, [.. vsechny.Where(x => cache[x.Id] is null)], d => PromptKontroly(predpis, d, text), (_, v) =>
        {
            var zaznam = PrvniVerdikt(v, model);
            if (zaznam is not null) zaznam["text_otisk"] = otisk;
            return zaznam;
        });
        Davky("Potvrzených nálezů ke kontrole výjimek", model, [.. vsechny.Where(x => cache[x.Id] is not null && !CekaNaDruhe(cache[x.Id]) && !VerdiktPlati(cache[x.Id], mista[x.Id]))],
            d => PromptVyjimek(predpis, d, mista), (id, v) => SVyjimkami(cache[id]!.AsObject(), v, mista[id]));
        // Celý text paragrafů nálezu i míst, o která se opírá námitka.
        IEnumerable<string> Texty(string id) => (vsechny.First(x => x.Id == id).N["ustanoveni"] as JsonArray ?? []).Concat(cache[id]!["vyvraci"] as JsonArray ?? [])
            .Select(k => Paragraf(k?.ToString() ?? "")).Distinct().SelectMany(p => text.Where(t => Paragraf(t.Key) == p)).Select(t => t.Key + ": " + t.Value);
        Davky("Námitek k druhému posouzení", modelDruhy, [.. vsechny.Where(x => CekaNaDruhe(cache[x.Id]))],
            d => PromptDruhy(predpis, d, Texty), (id, v) => PoDruhem(cache[id]!.AsObject(), v, Texty(id)));
        // Nový nález, ke kterému se kontrola nevyjádřila ve všech místech, na web nejde. Už zveřejněný tam zůstává, dokud ho
        // kontrola výslovně nezamítne nebo nezúží, aby ho nesmazal výpadek modelu.
        var zverejnitSoubor = Path.Combine(slozka, "zverejnit.json");
        var zverejnene = File.Exists(zverejnitSoubor) ? (JsonNode.Parse(File.ReadAllText(zverejnitSoubor))!["nalezy"] as JsonArray ?? []).Select(n => n!["id"]?.ToString()).ToHashSet() : [];
        var verdikty = cache.Where(p => p.Value is JsonObject && (!mista.TryGetValue(p.Key, out var m) || zverejnene.Contains(p.Key) || VerdiktPlati(p.Value, m))).ToDictionary(p => p.Key, p => (JsonObject)p.Value!);
        if (vsechny.Count(x => !VerdiktPlati(cache[x.Id], mista[x.Id])) is > 0 and var ceka) Console.WriteLine($"Na kontrolu výjimek dál čeká nálezů: {ceka}");
        var z = Zverejnit(kusy, verdikty, predpis.Citace, predpis.Nazev, zneniK, radky);
        z["text_otisk"] = TextKusu(kusy);
        File.WriteAllText(zverejnitSoubor, z.ToJsonString(Zapis));
        // Konec formalizace jen po přijetí všech kusů, jinak by fronta přerušený předpis přeskočila.
        if (VsechnyKusyPrijate(slozka, Kusy(File.ReadLines(textSoubor), 7000, NastaveniSlozky(slozka).RucneHotove).Count))
            Live.ZapisCasDoSouboru(slozka, "formalizace_do", prepsat: false);
        Console.WriteLine($"Zkontrolováno {z["kontrola"]!["celkem"]}, potvrzeno {z["kontrola"]!["potvrzeno"]}");
        return 0;
    }

    static readonly JsonSerializerOptions Zapis =new() { WriteIndented = true, Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping };

    const string BezParagrafu = """
        Dokument není členěný na paragrafy. Kotvy jsou články (cl_), části (cast_) a body (bod_), uvod je text před nimi.
        U mezinárodní smlouvy formalizuj práva a povinnosti stran a lhůty. U rozhodnutí soudu formalizuj výrok a pravidlo,
        které soud z vykládaného ustanovení dovodil, jako vyčíslitelnou funkci, a ve scénáři ukaž případ, který rozhodl.

        """;

    public static string Prompt(PredpisFormalizace predpis, string modul, Kus kus, string vzorKalendar, string vzorKroky, string vzorScenare, Slovnik? kostra = null) => $$"""
        Formalizuješ český předpis {{predpis.Citace}} ({{predpis.Nazev}}) do Lean 4 a do popisu ve FlowBizSpec.
        Cílem je najít v textu tři typy problémů:
        - "lemplovina": text jde číst dvojím způsobem a výsledek se liší (nejasnost).
        - "svinarna": pravidlo je jasné a legální, ale dopadá na člověka nespravedlivě nebo ukazuje na chybu či nekonzistenci
          (například úřad svou chybou nebo průtahem zkrátí lhůtu člověka, člověk nese následky, které nemohl ovlivnit).
        - "netahlovina": situace, kterou předpis neupravuje vůbec, přestože by měl (mezera).
        Hlásit jen to, co doložíš textem kusu. Nevymýšlej. Raději žádný nález než slabý. U lemploviny a sviňárny musí být
        scénář v Lean, který problém ukazuje.

        {{(kus.Paragrafy.All(p => p.StartsWith("par_")) ? "" : BezParagrafu)}}TEXT KUSU (kotva, tabulátor, text):
        {{string.Join("\n", kus.Radky)}}

        FLOWBIZSPEC: klíčová slova FLOW, STARTS WHEN, IF, ELSE IF, ELSE, WAIT UNTIL … AT MOST <n> days, ON TIMEOUT, TRY,
        ON FAILURE, RUN FLOW, FINISH, FAIL, FOR EACH, WHILE, IN PARALLEL, BRANCH. Odsazení přesně dvě mezery na úroveň,
        věty česky, každá věta jedna myšlenka. Značky klíč..hodnota: ustanoveni..<kotva bez podtržítek> (např. kotva
        par_40-odst_1-pism_c je ustanoveni..par40-odst1-pismc), step..<jméno definice v Lean>, actor..<role>.
        Každý řádek musí mít ustanoveni.. vlastní nebo zděděné z nadřazeného bloku a smí odkazovat jen na kotvy z textu kusu.
        Každá definice v namespace Kroky musí mít v popisu svůj step.. a každý step.. musí mít definici. Komentář začíná //.
        Velkými písmeny na začátku řádku smí být jen klíčová slova.

        {{(kostra is null ? "" : Kostra.VZadani(kostra))}}

        VÝJIMKY. Nic z textu nesmí zmizet mlčky. Program v textu kusu najde každý odstavec a každou větu s výjimkou
        (neplatí, nevztahuje se, nepoužije se, s výjimkou, ledaže, nejde-li, hledí se, považuje se, nevyžaduje se, jako by a podobně) a výstup vrátí,
        když některá není zpracovaná:
        - výjimka z pravidla: řádek popisu se značkou vyjimka..<kotva> a v Lean záznam Vyjimka s kotvou a doslovnou citací,
        - věta, která výjimkou z žádného pravidla není: komentář // bezvyjimky..<kotva> „doslovná citace věty“ důvod,
        - odstavec, který se převádět nemá: komentář // vynechano..<kotva> důvod. Z paragrafu s vynechaným odstavcem nejde hlásit nález.
        Věty s výjimkou v tomto kusu: {{(Vyjimky.Mista(kus.Radky).Where(m => m.Druh == Vyjimky.Vyjimka).Select(m => $"\n        {m.Kotva}: {m.Veta}").ToList() is { Count: > 0 } mv ? string.Join("", mv) : "žádné")}}

        LEAN 4 (verze 4.37, jen core, žádná Mathlib). Modul se jmenuje {{modul}} a bude v souboru lean/{{modul.Replace('.', '/')}}.lean.
        Struktura:
          import Pravo.Spravni.Kroky
          namespace {{modul}}
          open Pravo.Spravni Pravo.Cas
          namespace Kroky
          -- definice pravidel, každá s doc komentářem /-- § … : co pravidlo říká -/
          end Kroky
          -- scénáře jako theorem happy_… / failing_… / vyklad_… / vyjimka_… s doc komentářem, důkaz vždy `by decide +kernel`
          end {{modul}}
        Pravidla piš jako vyčíslitelné funkce nad Nat, Bool, Option a vlastními inductive typy s deriving DecidableEq.
        Dny jsou pořadová čísla z kalendáře níže (den r m d). Pravidlo, které má v textu výjimku, zapiš jako Pravidlo se seznamem
        vyjimky, ne jako holou funkci. Citace v něm je doslovná věta ze zákona. Ke každé výjimce patří věta vyjimka_…, která ukáže
        člověka, na kterého pravidlo nedopadá (dopada = false). Scénář nálezu k takovému pravidlu musí tvrdit i dopada = true.
        Čas počítej jen přes Pravo.Cas a typ vybírej podle slov zákona: „do 1 roku ode dne“ je Lhuta.roky 1, „v kalendářním roce“
        je KalendarniRok, „kalendářní měsíc“ je KalendarniMesic. Kde text neříká, které z nich platí, ukaž obě čtení (vyklad_…).
        Vlastní převody (rok * 12 + měsíc, + 365) nepiš. Nepoužívej sorry, axiom,
        native_decide ani nic, co nejde rozhodnout. Když paragraf nemá co počítat (definice pojmů, příslušnost), stačí
        jednoduchá rozhodovací funkce (třeba kdo je účastník) nebo jen popis bez kroku. Nejméně jeden happy a jeden failing
        scénář na každý kus, který má nějaký krok.

        KALENDÁŘ (Pravo.Spravni, už existuje):
        {{vzorKalendar}}

        VZOR ze správního řádu, už hotový kus pro § 24, 40, 83, 84 (Pravo.Spravni.Kroky, můžeš jeho funkce volat):
        {{vzorKroky}}

        VZOR SCÉNÁŘŮ:
        {{vzorScenare}}

        Odpověz jen jedním objektem JSON bez dalšího textu:
        {"flowbiz": "<celý popis>", "lean": "<celý soubor Lean>",
         "nalezy": [{"typ": "lemplovina|svinarna|netahlovina", "ustanoveni": ["<kotva s podtržítky>"],
                     "citace": [{"kotva": "<každá kotva z ustanoveni>", "text": "<doslovně opsaná část věty, o kterou se nález opírá, bez vynechávek>"}], "nazev": "<krátký název>",
                     "popis": "<dvě až čtyři věty pro laika, bez právnického žargonu, co je špatně a koho to poškodí>",
                     "scenar": "<jméno theorem v Lean nebo null>"}],
         "odkazy_eu": ["<kotva>: <na jaký předpis EU nebo mezinárodní smlouvu text odkazuje>"]}
        """;

    /// <summary>Ukázka scénářů do zadání: začátek souboru a celá ukázka pravidla s výjimkami.</summary>
    public static string VzorScenaru(string scenare)
    {
        var vyjimky = scenare.IndexOf("/-- Soused, kterému", StringComparison.Ordinal);
        return string.Join("\n", scenare.Split('\n').Take(30)) + (vyjimky < 0 ? "" : "\n…\n" + scenare[vyjimky..]);
    }

    static (int Kod, string Vystup) Spust(string prikaz, string argumenty, string slozka)
    {
        var psi = new ProcessStartInfo(prikaz, argumenty) { WorkingDirectory = slozka, RedirectStandardOutput = true, RedirectStandardError = true };
        using var p = Process.Start(psi)!;
        var o = p.StandardOutput.ReadToEndAsync();
        var e = p.StandardError.ReadToEndAsync();
        p.WaitForExit();
        return (p.ExitCode, o.Result + e.Result);
    }

    /// <summary>Chyby brány: kontrola popisu, audit a build modulu.</summary>
    static List<string> Brana(Vystup v, Kus kus, string modul, string koren, string lake, Slovnik? kostra = null)
    {
        var chyby = new List<string>();
        var kotvy = kus.Radky.Select(r => r.Split('\t')[0]).ToHashSet();
        chyby.AddRange(Flowbiz.Kontrola(v.Flowbiz, kotvy, Flowbiz.LeanKroky(v.Lean)).Select(c => "popis: " + c));
        if (kostra is not null) chyby.AddRange(Kostra.Kontrola(v.Flowbiz, kostra).Select(c => "kostra: " + c));
        chyby.AddRange(Audit(v.Lean).Select(z => "Lean: zakázaná konstrukce " + z));
        chyby.AddRange(Vyjimky.Kontrola(kus.Radky, v.Flowbiz, v.Lean));
        foreach (var n in v.Nalezy)
            chyby.AddRange(Vyjimky.KontrolaNalezu(n["nazev"]?.ToString() ?? "", (n["ustanoveni"] as JsonArray ?? []).Select(x => x?.ToString() ?? ""), n["scenar"]?.GetValue<string>(), v.Flowbiz, v.Lean));
        foreach (var n in v.Nalezy)
            foreach (var u in (n["ustanoveni"] as JsonArray ?? []).Select(x => x?.ToString() ?? ""))
                if (!kotvy.Contains(u)) chyby.Add($"nález „{n["nazev"]}“: kotva {u} v kusu není");
        foreach (var n in v.Nalezy) chyby.AddRange(Citat.ChybyNalezu(n, kus.Radky).Select(c => $"nález „{n["nazev"]}“: {c}"));
        if (chyby.Count > 0) return chyby;
        var soubor = Path.Combine(koren, "lean", modul.Replace('.', '/') + ".lean");
        Directory.CreateDirectory(Path.GetDirectoryName(soubor)!);
        File.WriteAllText(soubor, v.Lean);
        var (kod, vystup) = Spust(lake, "build " + modul, Path.Combine(koren, "lean"));
        if (kod != 0)
            chyby.Add("Lean build:\n" + string.Join("\n", vystup.Split('\n').Where(r => r.Contains("error")).Take(25)));
        else foreach (var n in v.Nalezy)
            if (n["scenar"]?.GetValue<string>() is { Length: > 0 } s && !v.Lean.Contains("theorem " + s))
                chyby.Add($"nález „{n["nazev"]}“: scénář {s} v Lean není");
        return chyby;
    }

    /// <summary>Doplní do záznamu přijatého kusu počty pravidel a scénářů a popisy scénářů, pokud chybí.</summary>
    static void Doplnit(string zaznamSoubor, string leanSoubor)
    {
        if (!File.Exists(leanSoubor)) return;
        var z = JsonNode.Parse(File.ReadAllText(zaznamSoubor))!;
        if (z["pravidel"] is not null) return;
        var lean = File.ReadAllText(leanSoubor);
        var vety = DocVety(lean);
        z["pravidel"] = Flowbiz.LeanKroky(lean).Count;
        z["scenaru"] = PocetVet(lean);
        foreach (var n in (z["nalezy"] as JsonArray ?? []).OfType<JsonObject>())
            if (n["scenar"]?.GetValue<string>() is { Length: > 0 } s && vety.TryGetValue(s, out var p)) n["scenar_popis"] = p;
        File.WriteAllText(zaznamSoubor, z.ToJsonString(Zapis));
    }

    /// <summary>prubeh &lt;text.tsv&gt; &lt;složka&gt;: jen přegeneruje stránku průběhu.</summary>
    public static int JenPrubeh(string text, string slozka)
    {
        Prubeh.Zapis(slozka, Kusy(File.ReadLines(text), 7000, NastaveniSlozky(slozka).RucneHotove), "stránka přegenerována ručně");
        return 0;
    }

    /// <summary>
    /// Model převodu (FORMALIZACE_MODEL, výchozí sonnet) a model, který převod přečte proti zákonu (REVIZE_MODEL, výchozí
    /// opus, 0 revizi vypne). Bez REVIZE_MODEL se převod nereviduje stejným modelem, takže FORMALIZACE_MODEL=opus znamená
    /// samotný Opus. U dobrovolníka se reviduje jen na výslovné přání.
    /// </summary>
    public static (string Prevod, string? Revize) Modely(string? prevod, string? revize, bool dobrovolnik)
    {
        var model = string.IsNullOrEmpty(prevod) ? "sonnet" : prevod;
        if (revize == "0") return (model, null);
        if (!string.IsNullOrEmpty(revize)) return (model, revize);
        return (model, dobrovolnik || model == "opus" ? null : "opus");
    }

    /// <summary>Výsledek převodu kusu. Výtky jsou null, když k revizi nedošlo.</summary>
    public sealed record Prevod(Vystup? Prijaty, List<string> Chyby, List<string>? Vytky, bool Timeout);

    /// <summary>
    /// Převod kusu: model odpovídá, dokud výstup neprojde bránou, nejvýš <paramref name="pokusu"/>krát. Přijatý výstup jednou
    /// přečte revize a její výtky model opraví, na to má stejný počet pokusů. Kus, ke kterému se revize nevyjádřila nebo
    /// jehož oprava neprošla, se nepřijme a zkusí se při dalším běhu znovu.
    /// </summary>
    public static Prevod Preved(Rozhovor rozhovor, int pokusu, Func<Vystup, List<string>> brana, Func<Vystup, List<string>?>? revize)
    {
        List<string> chyby = [];
        List<string>? vytky = null;
        string? pokyn = null;
        for (var pokus = 1; pokus <= pokusu; pokus++)
        {
            var odp = rozhovor.Zeptej(pokyn);
            if (odp.Status != 200)
            {
                Console.WriteLine($"  model {odp.Status}: {odp.Text[..Math.Min(200, odp.Text.Length)]}");
                return new Prevod(null, [$"model {odp.Status}"], vytky, odp.Status == 504);
            }
            var v = ParseOdpoved(odp.Text);
            chyby = v is null ? ["odpověď není objekt JSON s poli flowbiz a lean"] : brana(v);
            Console.WriteLine($"  pokus {pokus}: {(chyby.Count == 0 ? "přijato" : $"{chyby.Count} chyb")}");
            if (chyby.Count == 0)
            {
                if (revize is null || vytky is not null) return new Prevod(v, [], vytky, false);
                vytky = revize(v!);
                if (vytky is null) return new Prevod(null, ["revize převodu neodpověděla"], null, false);
                Console.WriteLine($"  revize: {vytky.Count} výtek");
                if (vytky.Count == 0) return new Prevod(v, [], vytky, false);
                pokyn = PokynRevize(vytky);
                pokus = 0;
                continue;
            }
            foreach (var c in chyby.Take(5)) Console.WriteLine("    " + c.Split('\n')[0]);
            pokyn = "Brána výstup nepřijala. Oprav tyto chyby a pošli znovu celý objekt JSON:\n" + string.Join("\n", chyby)
                + (vytky is null ? "" : "\n\nDál platí výtky, které má převod vyřešit.\n" + PokynRevize(vytky));
        }
        return new Prevod(null, chyby, vytky, false);
    }

    static string PokynRevize(List<string> vytky) =>
        "Kontrolor porovnal tvůj převod s textem zákona a našel tyto chyby. Každou ověř proti textu. Oprávněnou oprav v Lean i v popisu, "
        + "ať si obě části neodporují. Neoprávněnou nech být. Nic jiného neměň. Pošli znovu celý objekt JSON:\n"
        + string.Join("\n", vytky.Select((x, i) => $"{i + 1}. {x}"));

    /// <summary>Výtky z odpovědi revize. Prázdné pole znamená převod bez chyb, null nečitelnou odpověď.</summary>
    public static List<string>? ParseVytky(string odpoved)
    {
        var a = odpoved.IndexOf('[');
        var b = odpoved.LastIndexOf(']');
        if (a < 0 || b <= a) return null;
        try { return [.. (JsonNode.Parse(odpoved[a..(b + 1)]) as JsonArray ?? []).Select(x => x?.ToString() ?? "").Where(x => x.Length > 0)]; }
        catch (JsonException) { return null; }
    }

    /// <summary>Výtky k převodu od jiného modelu. Každý pokus je nové sezení s celým zadáním. Null, když ani třetí odpověď nejde přečíst.</summary>
    static List<string>? Revize(HttpClient http, string url, string jmeno, string zadani, string model, Action pockej)
    {
        for (var pokus = 1; pokus <= 3; pokus++)
        {
            try
            {
                var odp = new Rozhovor(http, url, jmeno, zadani, model, pockej, bezNastroju: true).Zeptej();
                if (odp.Status == 200 && ParseVytky(odp.Text) is { } vytky) return vytky;
                Console.WriteLine($"  revize {odp.Status}: {odp.Text[..Math.Min(200, odp.Text.Length)]}");
            }
            finally { Llm.Konec(http, url, jmeno); }
        }
        return null;
    }

    public static string PromptRevize(Kus kus, Vystup v, Slovnik? kostra = null) => $$"""
        Zkontroluj převod kusu českého zákona do Lean 4 a do popisu FlowBizSpec. Najdi místa, kde převod říká něco jiného než zákon.
        Projdi text větu po větě a u každé ověř v Lean i v popisu: koho se týká, podmínky (i slova jako pravomocně, popřípadě, dále),
        lhůty a jejich jednotky, rozhodné dny, částky, výjimky a jestli jsou výčty vedle sebe, nebo se vylučují. Zkontroluj, že si Lean
        a popis neodporují. Ověř i nálezy: hlas nález, který text nedokládá.
        Lhůtu v pracovních dnech nebo do určitého dne měsíce popis nesmí zapsat jako AT MOST s jiným počtem dnů, má ji říct slovy.
        Styl, délku a zjednodušení, které nemění výsledek, neřeš. Když je převod správně, vrať prázdné pole. Nepoužívej nástroje.
        {{(kostra is null ? "" : "Zkontroluj i značky kdo, modalita, ukon, predmet, komu a cas: jestli říkají totéž co věta zákona. Vytkni jen značku, která mění význam, ne méně přesný atom.")}}

        TEXT ZÁKONA (kotva, tabulátor, text):
        {{string.Join("\n", kus.Radky)}}

        LEAN:
        {{v.Lean}}

        POPIS:
        {{v.Flowbiz}}

        NÁLEZY:
        {{string.Join("\n", v.Nalezy.Select(n => $"[{n["typ"]}] {n["nazev"]}: {n["popis"]}"))}}

        Odpověz jen polem JSON s krátkými pokyny k opravě: ["<kotva>: <co je špatně a co říká zákon>"]
        """;

    /// <summary>formalizuj &lt;text.tsv&gt; &lt;složka výstupu&gt; [--max N] [--kusy 01,02]: projde kusy, které ještě nemají přijatý výstup.
    /// S PRAVO_LLM=claude se ptá Claude Code dobrovolníka místo ClaudePoolu.</summary>
    public static int Spust(string[] args)
    {
        var text = args[0];
        var slozka = args[1];
        string? Volba(string jmeno) => Array.IndexOf(args, jmeno) is var i && i >= 2 && i + 1 < args.Length ? args[i + 1] : null;
        var max = Volba("--max") is { } m ? int.Parse(m) : int.MaxValue;
        var jenKusy = Volba("--kusy")?.Split(',').ToHashSet();
        var koren = Directory.GetCurrentDirectory();
        var lake = Environment.GetEnvironmentVariable("LAKE") ?? "/opt/homebrew/bin/lake";
        var url = Environment.GetEnvironmentVariable("CLAUDEPOOL") ?? "http://127.0.0.1:8765";
        var (model, modelRevize) = Modely(Environment.GetEnvironmentVariable("FORMALIZACE_MODEL"), Environment.GetEnvironmentVariable("REVIZE_MODEL"), Llm.PresClaudeCode);
        const int pokusu = 4;
        Directory.CreateDirectory(Path.Combine(slozka, "kusy"));
        Live.ZapisCasDoSouboru(slozka, "formalizace_od", prepsat: false);
        var predpis = NastaveniSlozky(slozka);
        var otiskTextu = DnesniZneni.Otisk(text);
        var kusy = Kusy(File.ReadLines(text), 7000, predpis.RucneHotove);
        var lean = Path.Combine(koren, "lean", "Pravo", predpis.Modul);
        var vzory = Path.Combine(koren, "lean", "Pravo", "Spravni");
        var vzorKalendar = string.Join("\n", new[] { "Spravni/Kalendar.lean", "Cas.lean", "Pravidlo.lean" }.Select(f => File.ReadAllText(Path.Combine(koren, "lean", "Pravo", f))));
        var vzorKroky = File.ReadAllText(Path.Combine(vzory, "Kroky.lean"));
        var vzorScenare = VzorScenaru(File.ReadAllText(Path.Combine(vzory, "Scenare.lean")));
        var kostra = Kostra.Zapnuta ? Slovnik.Nacti(Path.Combine(koren, "formalizace", "slovnik-kostra.json")) : null;
        using var http = new HttpClient { Timeout = TimeSpan.FromMinutes(20) };
        Console.WriteLine($"Kusů: {kusy.Count}, model {model}, {(modelRevize is null ? "bez revize" : $"revize {modelRevize}")}");
        Prubeh.Zapis(slozka, kusy, "spuštěno, čeká na první kus");

        string Zaznam(string c) => Path.Combine(slozka, "kusy", $"kus{c}.json");
        bool MaZaznam(string c) => File.Exists(Zaznam(c));

        // Zpracuje obě poloviny kusu. Když některá neprojde, zapíše to ke kusu, aby se v dalším běhu zkusila znovu.
        bool ZpracujPulky(Kus kus, string cislo, string popisPoradi)
        {
            var (a, b) = Pulky(kus);
            var okA = Zpracuj(a, cislo + "a", popisPoradi + "a");
            var okB = Zpracuj(b, cislo + "b", popisPoradi + "b");
            var soubor = Path.Combine(slozka, "kusy", $"kus{cislo}.chyby.txt");
            if (okA && okB) File.Delete(soubor);
            else File.WriteAllText(soubor, "nepřijaté části: " + string.Join(", ", new[] { (okA, cislo + "a"), (okB, cislo + "b") }.Where(x => !x.Item1).Select(x => x.Item2)));
            Prubeh.Zapis(slozka, kusy, $"kus {cislo} {(okA && okB ? "přijat" : "nepřijat, pokračuje se dalším")}");
            return okA && okB;
        }

        // Zpracuje kus a vrátí, jestli byl přijat. Velký kus se půlí předem, menší až když ClaudePool nestihne odpovědět.
        bool Zpracuj(Kus kus, string cislo, string popisPoradi)
        {
            if (File.Exists(Zaznam(cislo))) { Doplnit(Zaznam(cislo), Path.Combine(lean, $"Kus{cislo}.lean")); return true; }
            // Kus s některou přijatou částí pokračuje po částech, hotová práce se nepřevádí znovu.
            if (Rozdelit(kus) || (kus.Paragrafy.Count > 1 && Casti(cislo, MaZaznam).Count > 0)) return ZpracujPulky(kus, cislo, popisPoradi);
            var modul = $"Pravo.{predpis.Modul}.Kus{cislo}";
            var jmeno = JmenoSezeni(predpis.Slozka, cislo);
            var paragrafy = Prubeh.Paragrafy(kus.Paragrafy);
            Console.WriteLine($"[{DateTime.Now:HH:mm:ss}] kus {popisPoradi}: {paragrafy}");
            Prubeh.Zapis(slozka, kusy, $"formalizuje se kus {popisPoradi}: {paragrafy}");
            Vystup? prijaty = null;
            List<string> posledniChyby = [];
            List<string>? vytky = null;
            var timeout = false;
            void Pockej()
            {
                if (Brzda.Pockej(http, url, t => Prubeh.Zapis(slozka, kusy, t)))
                    Prubeh.Zapis(slozka, kusy, $"formalizuje se kus {popisPoradi}: {paragrafy}");
            }
            try
            {
                var rozhovor = new Rozhovor(http, url, jmeno, Prompt(predpis, modul, kus, vzorKalendar, vzorKroky, vzorScenare, kostra), model, Pockej);
                (prijaty, posledniChyby, vytky, timeout) = Preved(rozhovor, pokusu, v => Brana(v, kus, modul, koren, lake, kostra),
                    modelRevize is null ? null : v => Revize(http, url, jmeno + "-revize", PromptRevize(kus, v, kostra), modelRevize, Pockej));
            }
            catch (Exception e) { Console.WriteLine($"  selhalo: {e.GetBaseException().Message}"); posledniChyby = [e.GetBaseException().Message]; }
            finally
            {
                Llm.Konec(http, url, jmeno);
            }
            var chybySoubor = Path.Combine(slozka, "kusy", $"kus{cislo}.chyby.txt");
            if (prijaty is null)
            {
                var soubor = Path.Combine(koren, "lean", modul.Replace('.', '/') + ".lean");
                if (File.Exists(soubor)) File.Delete(soubor);
                if (timeout && kus.Paragrafy.Count > 1)
                {
                    Console.WriteLine($"  kus {cislo} nestihl odpověď, dělím ho na {cislo}a a {cislo}b");
                    return ZpracujPulky(kus, cislo, popisPoradi);
                }
                File.WriteAllText(chybySoubor, string.Join("\n", posledniChyby));
                Console.WriteLine($"  kus {cislo} nepřijat, chyby v kus{cislo}.chyby.txt");
                Prubeh.Zapis(slozka, kusy, $"kus {cislo} nepřijat, pokračuje se dalším");
                return false;
            }
            File.WriteAllText(Path.Combine(slozka, "kusy", $"kus{cislo}.flowbiz"), prijaty.Flowbiz);
            var docVety = DocVety(prijaty.Lean);
            foreach (var n in prijaty.Nalezy)
                if (n["scenar"]?.GetValue<string>() is { Length: > 0 } sc && docVety.TryGetValue(sc, out var popisVety)) n["scenar_popis"] = popisVety;
            var zaznam = new JsonObject
            {
                ["kus"] = cislo,
                ["modul"] = modul,
                ["text_otisk"] = otiskTextu,
                ["paragrafy"] = new JsonArray([.. kus.Paragrafy.Select(p => (JsonNode)p)]),
                ["pravidel"] = Flowbiz.LeanKroky(prijaty.Lean).Count,
                ["scenaru"] = PocetVet(prijaty.Lean),
                ["model"] = model,
                ["revize"] = modelRevize is null ? null : new JsonObject { ["model"] = modelRevize, ["vytky"] = new JsonArray([.. (vytky ?? []).Select(x => (JsonNode)x)]) },
                ["kostra"] = kostra is null ? null : new JsonObject { ["pravidla"] = Kostra.Otisk(kostra), ["navrhy"] = new JsonArray([.. Kostra.Navrhy(prijaty.Flowbiz).Select(x => (JsonNode)x)]) },
                ["datum"] = DateTime.Now.ToString("yyyy-MM-dd"),
                ["nalezy"] = new JsonArray([.. prijaty.Nalezy]),
                ["odkazy_eu"] = new JsonArray([.. prijaty.OdkazyEu.Select(s => (JsonNode)s)]),
            };
            File.WriteAllText(Zaznam(cislo), zaznam.ToJsonString(Zapis));
            if (File.Exists(chybySoubor)) File.Delete(chybySoubor);
            Console.WriteLine($"  nálezů: {prijaty.Nalezy.Count}, odkazů na EU a mezinárodní právo: {prijaty.OdkazyEu.Count}");
            Prubeh.Zapis(slozka, kusy, $"kus {cislo} přijat");
            return true;
        }

        var zpracovano = 0;
        for (var i = 0; i < kusy.Count && zpracovano < max; i++)
        {
            var cislo = (i + 1).ToString("00");
            if (jenKusy is not null && !jenKusy.Contains(cislo)) continue;
            if (Prijaty(cislo, MaZaznam))
            {
                foreach (var c in Casti(cislo, MaZaznam)) Doplnit(Zaznam(c), Path.Combine(lean, $"Kus{c}.lean"));
                continue;
            }
            zpracovano++;
            Zpracuj(kusy[i], cislo, $"{cislo}/{kusy.Count}");
        }
        Prubeh.Zapis(slozka, kusy, "běh skončil");
        return 0;
    }
}
