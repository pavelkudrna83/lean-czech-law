// Doklady k nálezům: kde přesně Sbírka ruší cíl odkazu, jestli má zrušený předpis nástupce, co o předpisu s nálezem
// říká předpis, který cíl ruší, jestli text projednávaného tisku sahá na vadné místo, a jak dlouho je odkaz rozbitý.
// Všechno se čte z dumpů e-Sbírky a z textů sněmovních tisků, nic se neodhaduje. Co se dohledat nepodařilo, má stav
// „nedohledano“, aby bylo v reportu vidět, kde doklad chybí.
//
// Připomínková řízení (ODok, e-Legislativa) se automaticky nedohledávají: oba portály automatické dotazy odmítají a API
// e-Legislativy vyžaduje registraci. Nález proto nese stav „neovereno“ s odkazem, kde hledat ručně.
using System.IO.Compression;
using System.Text;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;
using System.Xml.Linq;

namespace PravoLean;

public static partial class Doklady
{
    // ---- Čisté funkce (testy v tests/Testy.cs) ----

    [GeneratedRegex(@"^(?:Zrušuj[eí]\s+se\s*:?|[^„“]{0,160}\bzrušuj(?:í|e)\b[^„“]{0,160}:)\s*$", RegexOptions.IgnoreCase)]
    private static partial Regex ZacatekRe();

    /// <summary>Otevírá fragment zrušovací seznam („Zrušují se:“, „Tímto výnosem se zrušují:“, „Zrušují se …, zejména:“)?</summary>
    public static bool ZacatekZrusovacihoSeznamu(string? text) => text is not null && ZacatekRe().IsMatch(text.Trim())
        && !text.Contains('§') && !text.Contains("slov", StringComparison.OrdinalIgnoreCase) && !text.Contains("položky", StringComparison.OrdinalIgnoreCase);

    [GeneratedRegex(@"^(?:\(\d+\)\s*)?T(?:oto|ento|ato)\s+(?:nařízení|zákon|vyhláška|opatření|zákonné\s+opatření|usnesení)\s+pozbývá\s+platnosti")]
    private static partial Regex SamZanikaRe();

    /// <summary>Předpis s časově omezenou platností („Toto nařízení pozbývá platnosti uplynutím dne …“).</summary>
    public static bool SamZanika(string? text) => text is not null && SamZanikaRe().IsMatch(text.Trim());

    const string DruhPredpisu = @"(?:Ústavní\s+zákon|Zákonné\s+opatření|Zákon|Vyhláška|Nařízení\s+vlády|Nařízení|Sdělení|Usnesení|Opatření|Dekret|Výnos)";

    [GeneratedRegex(@"^\d+\.\s*(?<zbytek>.+)$", RegexOptions.Singleline)]
    private static partial Regex PolozkaRe();

    [GeneratedRegex(@"^" + DruhPredpisu + @"\b[^„“]{0,120}?\bč\.\s*(?<c>\d+/\d{4})\s*Sb\.", RegexOptions.IgnoreCase)]
    private static partial Regex CelyPredpisRe();

    [GeneratedRegex(@"\bč\.\s*(?<c>\d+/\d{4})\s*Sb\.")]
    private static partial Regex CitaceRe();

    /// <summary>Položka zrušovacího seznamu („10. Vyhláška č. 146/2024 Sb., …“): citace a jestli se ruší celý předpis,
    /// nebo jen jeho část („2. Část šestá zákona č. …“). Null, když fragment položkou není.</summary>
    public static (string, bool)? PolozkaSeznamu(string? text)
    {
        if (text is null || PolozkaRe().Match(text.Trim()) is not { Success: true } m) return null;
        var zbytek = m.Groups["zbytek"].Value;
        if (CelyPredpisRe().Match(zbytek) is { Success: true } cely) return (cely.Groups["c"].Value + " Sb.", true);
        return CitaceRe().Match(zbytek) is { Success: true } c ? (c.Groups["c"].Value + " Sb.", false) : null;
    }

    [GeneratedRegex(@"^(?:\d+\.\s*)?Zrušuje\s+se\s+(?:ústavní\s+zákon|zákonné\s+opatření|zákon|vyhláška|nařízení\s+vlády|nařízení|sdělení|usnesení|opatření|dekret|výnos)\b[^„“]{0,120}?\bč\.\s*(?<c>\d+/\d{4})\s*Sb\.")]
    private static partial Regex ZrusujeSeRe();

    [GeneratedRegex(@"^(?:\d+\.\s*)?" + DruhPredpisu + @"\b[^„“]{0,120}?\bč\.\s*(?<c>\d+/\d{4})\s*Sb\.[^„“]*\bse\s+zrušuje\.?$")]
    private static partial Regex SeZrusujeRe();

    /// <summary>Věta, která ruší celý předpis („Zrušuje se zákon č. …“, „Vyhláška č. … se zrušuje.“).</summary>
    public static (string, bool)? ZrusujeVeVete(string? text)
    {
        if (text is null) return null;
        var t = text.Trim();
        var m = ZrusujeSeRe().Match(t);
        if (!m.Success) m = SeZrusujeRe().Match(t);
        return m.Success ? (m.Groups["c"].Value + " Sb.", true) : null;
    }

    static string Normalizuj(string? s) => Regex.Replace((s ?? "").ToLowerInvariant(), @"\s+", " ").Trim().TrimEnd('.', ',', ' ');

    /// <summary>Stejný název (bez ohledu na velikost písmen a mezery): nový předpis se stejným předmětem.</summary>
    public static bool StejnyNazev(string? a, string? b) => Normalizuj(a) is { Length: > 0 } na && na == Normalizuj(b);

    static HashSet<string> Kmeny(string? s) =>
        Regex.Matches(Normalizuj(s), @"\p{L}{4,}").Select(m => m.Value.Length > 5 ? m.Value[..5] : m.Value).ToHashSet();

    /// <summary>Podobný název podle společných slov (prvních pět písmen slova, aby se nepletly pády). Hranice 0,6.</summary>
    public static bool PodobnyNazev(string? a, string? b)
    {
        var ka = Kmeny(a); var kb = Kmeny(b);
        if (ka.Count == 0 || kb.Count == 0) return false;
        return (double)ka.Intersect(kb).Count() / ka.Union(kb).Count() >= 0.6;
    }

    /// <summary>Říkají si záznamy metadat jednoho předpisu o datu zrušení různé věci?
    /// Starší záznam bez data zrušení rozpor není, kontrola se řídí nejnovějším záznamem.</summary>
    public static bool RozporMetadat(IEnumerable<DateOnly?> zruseni) => zruseni.OfType<DateOnly>().Distinct().Count() > 1;

    [GeneratedRegex(@"(?:do\s+nabytí\s+účinnosti\b.{0,200}?\b(?:postupuje|posuzuje|použij(?:e|í)|řídí|platí)\b.{0,80}?\bpodle|se\s+postupuje\s+podle|postupuje\s+se\s+podle|zůstáv(?:á|ají)\s+v\s+(?:platnosti|účinnosti)|se\s+považuj(?:e|í)\s+za\s+prováděcí|se\s+použij(?:e|í)\s+(?:i\s+)?nadále|použij(?:e|í)\s+se\s+(?:i\s+)?nadále)", RegexOptions.IgnoreCase)]
    private static partial Regex ZachovavaRe();

    /// <summary>Říká přechodné ustanovení, že se podle starého předpisu dál postupuje („do nabytí účinnosti … se postupuje
    /// podle nařízení vlády č. …“, „zůstává v platnosti“, „se považuje za prováděcí předpis“)?</summary>
    public static bool PrechodneZachovava(string? text) => text is not null && ZachovavaRe().IsMatch(text);

    [GeneratedRegex(@"\b(?:přede\s+dnem|dosavadní\w*|zahájen\w*|dokonč\w*|použij\w*|nepoužij\w*|použil\w*|považuj\w*|řídí|postupuj\w*|zůstáv\w*|platí|ve\s+znění\s+účinném|zřízen\w*)\b", RegexOptions.IgnoreCase)]
    private static partial Regex PrechodRe();

    [GeneratedRegex(@"\b(?:podle|řídí|použij\w*|platí|postupuj\w*)\b[^.;]{0,120}?\bdosavadní\w*\s+(?:právní\w*\s+)?(?:předpis|zákon|úprav|vyhláš|nařízení)", RegexOptions.IgnoreCase)]
    private static partial Regex DosavadniRe();

    /// <summary>Jak ustanovení rušícího předpisu upravuje přechod ze zrušeného předpisu: výslovně ho cituje („dokončí se podle vyhlášky
    /// č. 140/2021 Sb.“), nebo mluví o dosavadních předpisech. Null, když přechod neupravuje (zrušovací věta, novelizační bod).</summary>
    public static string? ZpusobPrechodu(string? text, string citaceCile)
    {
        if (text is null || ZrusujeVeVete(text) is not null || PolozkaSeznamu(text) is not null && !PrechodRe().IsMatch(text)) return null;
        if (Regex.IsMatch(text, @"\b(?:slov[ao]|text|číslo|odkaz)\b[^„]{0,40}„.{0,400}(?:nahrazuj|zrušuj|vkládaj)", RegexOptions.Singleline)) return null;
        if (ZminkaVTextu(text, citaceCile) is not null) return PrechodRe().IsMatch(text) ? "cituje_zruseny_predpis" : null;
        return DosavadniRe().IsMatch(text) ? "dosavadni_predpisy" : null;
    }

    static string D(DateOnly d) => $"{d.Day}. {d.Month}. {d.Year}";

    /// <summary>Lidský popis období, kdy odkaz míří na zrušený předpis, a jestli je vidět jeho konec.</summary>
    public static string PopisMezery(DateOnly den, DateOnly od, DateOnly? doKdy, string reseni)
    {
        var budouci = od > den;
        if (reseni == "opraveno" && doKdy is { } k)
        {
            if (k <= od) return $"Vyhlášená oprava platí od {D(k)}, dřív než se odkaz rozbije ({D(od)}). Mezera nevznikne.";
            return budouci
                ? $"Od {D(od)} do {D(k)} bude odkaz mířit na zrušený předpis, pak platí vyhlášená oprava."
                : $"Odkaz míří na zrušený předpis od {D(od)} do {D(k)}, pak platí vyhlášená oprava.";
        }
        var zacatek = budouci ? $"Od {D(od)} bude odkaz mířit na zrušený předpis." : $"Odkaz míří na zrušený předpis od {D(od)}.";
        var konec = reseni switch
        {
            "tisk" => "Sněmovna projednává návrh, který předpis mění, termín opravy není jistý.",
            "trva" => "Vyhlášená novela předpisu chybu přehlédla, konec není v dohledu.",
            "opraveno" => "Předpis s chybou se vyhlášeně ruší nebo mění, přesné datum opravy není známé.",
            _ => "Opravu nikdo nevyhlásil ani nenavrhl, takže konec není v dohledu.",
        };
        return zacatek + " " + konec;
    }

    static string Doba(DateOnly od, DateOnly den)
    {
        var mesice = (den.Year - od.Year) * 12 + den.Month - od.Month - (den.Day < od.Day ? 1 : 0);
        var roky = mesice / 12;
        return roky switch
        {
            0 => mesice switch { <= 0 => "méně než měsíc", 1 => "měsíc", < 5 => $"{mesice} měsíce", _ => $"{mesice} měsíců" },
            1 => "rok",
            < 5 => $"{roky} roky",
            _ => $"{roky} let",
        };
    }

    /// <summary>Proč je nález závažný: spojuje, jak dlouho nesoulad trvá, s tím, jestli je řešení na cestě.
    /// Druhá hodnota je true, když se oprava ve Sbírce ani ve Sněmovně nechystá.</summary>
    public static (string Text, bool NikdoNeresi) DuvodZavaznosti(DateOnly den, DateOnly zruseno, string reseni, DateOnly? novelaOd,
        IReadOnlyList<string> tiskyStav, bool prechodne, string? nastupce, string? prevod = null)
    {
        if (prechodne) return ("Nejde o chybu. Zákon, který cíl zrušil, starý předpis výslovně zachovává do vydání náhrady.", false);
        var budouci = zruseno > den;
        var zacatek = budouci ? $"Od {D(zruseno)} bude odkaz mířit na zrušený předpis." : $"Odkaz míří na zrušený předpis už {Doba(zruseno, den)}.";
        if (prevod is not null) return (zacatek + $" Předpis {prevod} ale určuje, jak odkaz na zrušený předpis číst, takže nesoulad je vyřešený.", false);
        if (reseni == "opraveno") return (zacatek + " Oprava už vyšla ve Sbírce.", false);
        if (tiskyStav.Any(t => t.StartsWith("zminuje_ustanoveni"))) return (zacatek + " Sněmovna projednává návrh, který vadné místo mění.", false);
        var proc = reseni switch
        {
            "trva" => novelaOd is { } k ? $" Novela účinná od {D(k)} chybu přehlédla." : " Novela, která už vyšla, chybu přehlédla.",
            "tisk" => " Sněmovna sice projednává návrh, který předpis mění, ale vadné místo v něm není.",
            _ => " Ve Sbírce ani ve Sněmovně se oprava nechystá.",
        };
        var nahrada = nastupce is null ? "" : $" Ve Sbírce je možná náhrada zrušeného předpisu ({nastupce}), odkaz na ni ale nevede.";
        return (zacatek + proc + nahrada + (budouci ? " Nesoulad tedy nastane a nikdo ho neřeší." : " Nesoulad tedy trvá a nikdo ho neřeší."), true);
    }

    static string Uryvek(string text, int i, int delka)
    {
        var od = Math.Max(0, i - 160);
        var kon = Math.Min(text.Length, i + delka + 200);
        return (od > 0 ? "… " : "") + Regex.Replace(text[od..kon], @"\s+", " ").Trim() + (kon < text.Length ? " …" : "");
    }

    [GeneratedRegex(@"rozumí\s+se\s+(?:tím\s+)?(?:i\s+)?odkaz|\bodkaz\w*\b.{0,250}?\b(?:se\s+rozumí|rozumí\s+se|se\s+považuj\w*\s+za\s+odkaz|považuj\w*\s+se\s+za\s+odkaz|se\s+čte\s+jako)|\bkde\s+se\s+v\b.{0,200}?\b(?:hovoří|mluví)\s+o\b.{0,250}?\brozumí\s+se\s+tím", RegexOptions.IgnoreCase | RegexOptions.Singleline)]
    private static partial Regex PrevodRe();

    /// <summary>Převodní ustanovení: věta, která říká, jak číst odkaz na jiný předpis
    /// („odkazem na … se rozumí odkaz na …“, „odkazy na … se považují za odkazy na …“, „kde se … hovoří o …, rozumí se tím …“).</summary>
    public static bool PrevodniVeta(string? text) => text is not null && PrevodRe().IsMatch(text);

    /// <summary>Úryvek převodní věty, která se týká cíle odkazu podle citace nebo názvu, jinak null.</summary>
    public static string? PrevodCile(string text, string citaceCile, string? nazevCile)
    {
        if (!PrevodniVeta(text)) return null;
        if (ZminkaVTextu(text, citaceCile) is { } u) return u;
        if (nazevCile is { Length: >= 15 } && text.IndexOf(nazevCile, StringComparison.OrdinalIgnoreCase) is var i and >= 0)
            return Uryvek(text, i, nazevCile.Length);
        return null;
    }

    /// <summary>Úryvek textu kolem citace předpisu („146/2024 Sb.“), null když tam není.</summary>
    public static string? ZminkaVTextu(string text, string citace)
    {
        var cislo = citace.Replace(" Sb.", "").Trim();
        var m = Regex.Match(text, @"(?<![\d/])" + Regex.Escape(cislo) + @"\s*Sb\.");
        return m.Success ? Uryvek(text, m.Index, m.Length) : null;
    }

    /// <summary>Úryvek textu, kde se zmiňuje ustanovení („§ 22 odst. 4 písm. c)“). Všechny části musí jít za sebou.</summary>
    public static string? ZminkaUstanoveni(string text, string ustanoveni)
    {
        var casti = Regex.Matches(ustanoveni, @"(§|čl\.|odst\.|písm\.|bod)\s*([\dIVXLCa-z]+)\)?");
        if (casti.Count == 0) return null;
        var vzor = string.Join(@"\s+", casti.Select(c =>
        {
            var hodnota = Regex.Escape(c.Groups[2].Value);
            return c.Groups[1].Value == "písm."
                ? @"písm\.\s*" + hodnota + @"\)"
                : Regex.Escape(c.Groups[1].Value) + @"\s*" + hodnota + @"(?![\da-z])";
        }));
        var m = Regex.Match(text, vzor);
        return m.Success ? Uryvek(text, m.Index, m.Length) : null;
    }

    /// <summary>Text dokumentu DOCX: odstavce na řádky, běhy uvnitř odstavce slepené.</summary>
    public static string TextDocx(byte[] docx)
    {
        using var zip = new ZipArchive(new MemoryStream(docx), ZipArchiveMode.Read);
        var e = zip.GetEntry("word/document.xml") ?? throw new InvalidDataException("DOCX bez word/document.xml");
        using var s = e.Open();
        var xml = XDocument.Load(s);
        return string.Join("\n", xml.Descendants().Where(x => x.Name.LocalName == "p")
            .Select(p => string.Concat(p.Descendants().Where(x => x.Name.LocalName == "t").Select(t => t.Value)))
            .Where(r => r.Length > 0));
    }

    // ---- Průchod daty ----

    record AktInfo(string Iri, string Citace, string NazevCitace, string Nazev, string Druh, DateOnly? UcinnostOd, DateOnly? Zruseni);
    record Zrusovaci(long Fid, string Citace, bool Cely, string Text, bool Sam = false);
    record Misto(string Akt, string Url, string? Kotva);

    static string? S(JsonNode? n, string k) => n?[k] is JsonValue v && v.TryGetValue<string>(out var s) ? s : null;

    /// doklady <data> <YYYY-MM-DD> <složka textů tisků> <nalezy.json>…
    /// Doplní ke každému nálezu pole "doklady" a "dopad" a zapíše soubory zpět.
    public static int Spust(string data, DateOnly den, string slozkaTisku, string[] soubory)
    {
        var dokumenty = soubory.Select(f => (Soubor: f, Doc: JsonNode.Parse(File.ReadAllText(f))!)).ToList();
        var nalezy = dokumenty.SelectMany(d => d.Doc["nalezy"]!.AsArray()).Select(n => n!).ToList();
        Console.WriteLine($"Nálezů k doložení: {nalezy.Count:N0} v {soubory.Length} souborech");

        // 1. Metadata: všechny záznamy kvůli rozporům, nejnovější záznam jako platný.
        var zaznamyZruseni = new Dictionary<string, List<DateOnly?>>();
        var akty = new Dictionary<string, AktInfo>();
        var idZaznamu = new Dictionary<string, long?>();
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "006PravniAktMetadata.json.gz"), "metadata"))
        {
            if (p.Str("akt-iri") is not { } iri || !iri.Contains("/sb/")) continue;
            var zr = Zpracovani.Datum(p.Str("metadata-datum-zrušení"));
            (zaznamyZruseni.TryGetValue(iri, out var l) ? l : zaznamyZruseni[iri] = []).Add(zr);
            var id = p.Long("metadata-id");
            if (!Pravidla.NovejsiMetadata(idZaznamu.GetValueOrDefault(iri), id)) continue;
            idZaznamu[iri] = id;
            akty[iri] = new AktInfo(iri, p.Str("metadata-citace") ?? "", p.Str("metadata-název-citace") ?? "", p.Str("metadata-název") ?? "",
                p.Str("cis-esb-druh-aktu-položka") ?? "", Zpracovani.Datum(p.Str("metadata-datum-účinnosti-od")), zr);
        }
        var podleCitace = akty.Values.GroupBy(a => a.Citace).ToDictionary(g => g.Key, g => g.First());
        Console.WriteLine($"Aktů: {akty.Count:N0}");

        var zdroje = nalezy.Select(n => S(n["zdroj"], "citace")).OfType<string>().ToHashSet();
        var cile = nalezy.Where(n => S(n["zruseno"], "kdy") is not null).Select(n => S(n["cil"], "citace")).OfType<string>().ToHashSet();

        // 2. Texty fragmentů: zrušovací seznamy a věty, zmínky o předpisech s nálezem.
        var zrusovaci = new List<Zrusovaci>();
        var zminky = new Dictionary<long, (string Citace, string Text)>();
        var prevody = new List<(long Fid, string Text)>();
        // Ustanovení, která mohou upravovat přechod ze zrušeného cíle. Jestli leží v předpisu, který cíl ruší, ukáže až umístění.
        var prechody = new Dictionary<long, string>();
        var vSeznamu = false;
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "004PravniAktFragment.json.gz"), "texty fragmentů"))
        {
            var surovy = p.Str("fragment-text");
            if (surovy is null) continue;
            var fid = p.Long("fragment-id") ?? 0;
            var text = Zpracovani.BezZnacek(surovy);
            if (ZacatekZrusovacihoSeznamu(text)) { vSeznamu = true; continue; }
            if (vSeznamu)
            {
                if (PolozkaSeznamu(text) is { } pol) { zrusovaci.Add(new Zrusovaci(fid, pol.Item1, pol.Item2, text)); continue; }
                // Položka bez citace ve Sbírce zákonů („12. Výnos … č. 5/1955 Ú. l.“) seznam neukončí.
                if (PolozkaRe().IsMatch(text)) continue;
                vSeznamu = false;
            }
            if (text.Contains("pozbývá", StringComparison.Ordinal) && SamZanika(text)) zrusovaci.Add(new Zrusovaci(fid, "", true, text, Sam: true));
            if (text.Contains("rušuje", StringComparison.Ordinal) && ZrusujeVeVete(text) is { } veta)
                zrusovaci.Add(new Zrusovaci(fid, veta.Item1, true, text));
            if ((text.Contains("odkaz", StringComparison.OrdinalIgnoreCase) || text.Contains("rozumí se tím", StringComparison.OrdinalIgnoreCase)) && PrevodniVeta(text))
                prevody.Add((fid, text));
            if (DosavadniRe().IsMatch(text) || PrechodRe().IsMatch(text) && CitaceRe().Matches(text).Any(m => cile.Contains(m.Groups["c"].Value + " Sb.")))
                prechody.TryAdd(fid, text);
            if (text.Contains("Sb.", StringComparison.Ordinal))
                foreach (Match m in CitaceRe().Matches(text))
                    if (zdroje.Contains(m.Groups["c"].Value + " Sb.")) { zminky.TryAdd(fid, (m.Groups["c"].Value + " Sb.", text)); break; }
        }
        Console.WriteLine($"Položek zrušovacích ustanovení: {zrusovaci.Count:N0}, zmínek o předpisech s nálezem: {zminky.Count:N0}, převodních vět: {prevody.Count:N0}");

        // 3. Kde fragmenty leží: akt, nejstarší znění (původní text) a kotva.
        var chtene = zrusovaci.Select(z => z.Fid).Concat(zminky.Keys).Concat(prevody.Select(x => x.Fid)).Concat(prechody.Keys).ToHashSet();
        var mista = new Dictionary<long, Misto>();
        const string FidRadek = "    \"fragment-id\" : ";
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "003PravniAktZneniFragment.json.gz"), "umístění fragmentů",
                     r => r.StartsWith(FidRadek, StringComparison.Ordinal) && long.TryParse(r.AsSpan(FidRadek.Length).TrimEnd(','), out var f) && chtene.Contains(f)))
        {
            if (p.Long("fragment-id", odsazeni: 4) is not { } fid || p.Str("iri") is not { } iri || Pravidla.AktIri(iri) is not { } akt) continue;
            var url = "https://e-sbirka.gov.cz" + (p.Str("znění-fragment-url") ?? akt.Replace("esel-esb:eli/cz", ""));
            var kotva = Pravidla.Kotva(iri);
            if (kotva is not null && !url.Contains('#')) url += "#" + kotva;
            // Nejstarší znění nese původní text zrušovacího ustanovení.
            if (!mista.TryGetValue(fid, out var stare) || string.CompareOrdinal(url, stare.Url) < 0) mista[fid] = new Misto(akt, url, kotva);
        }
        Console.WriteLine($"Umístěno fragmentů: {mista.Count:N0} z {chtene.Count:N0}");

        // Předpis s časovou platností ruší sám sebe, jeho citaci dá až umístění fragmentu.
        var rusiciPodleCile = zrusovaci.Where(z => mista.ContainsKey(z.Fid))
            .Select(z => (z: z.Sam ? z with { Citace = akty.GetValueOrDefault(mista[z.Fid].Akt)?.Citace ?? "" } : z, Misto: mista[z.Fid]))
            .Where(x => x.z.Sam || !(podleCitace.TryGetValue(x.z.Citace, out var c) && c.Iri == x.Misto.Akt))
            .GroupBy(x => x.z.Citace).ToDictionary(g => g.Key, g => g.DistinctBy(x => (x.Misto.Akt, x.z.Cely)).ToList());
        var zminkyPodleAktu = zminky.Where(kv => mista.ContainsKey(kv.Key))
            .Select(kv => (Misto: mista[kv.Key], kv.Value.Citace, kv.Value.Text))
            .GroupBy(x => (x.Misto.Akt, x.Citace)).ToDictionary(g => g.Key, g => g.ToList());

        var prechodyPodleAktu = prechody.Where(kv => mista.ContainsKey(kv.Key)).Select(kv => (Misto: mista[kv.Key], Text: kv.Value))
            .GroupBy(x => x.Misto.Akt).ToDictionary(g => g.Key, g => g.OrderBy(x => x.Misto.Kotva, StringComparer.Ordinal).ToList());

        // 4. Texty tisků ze Sněmovny (DOCX, uložené jako text, aby se stahovaly jen jednou).
        Directory.CreateDirectory(slozkaTisku);
        using var http = new HttpClient { Timeout = TimeSpan.FromSeconds(60) };
        http.DefaultRequestHeaders.UserAgent.ParseAdd("pravo-lean/1.0");
        Encoding.RegisterProvider(CodePagesEncodingProvider.Instance);
        var textyTisku = new Dictionary<string, string?>();
        string? TextTisku(int obdobi, int tisk)
        {
            var klic = $"{obdobi}-{tisk}";
            if (textyTisku.TryGetValue(klic, out var t)) return t;
            var cache = Path.Combine(slozkaTisku, klic + ".txt");
            if (File.Exists(cache)) return textyTisku[klic] = File.ReadAllText(cache);
            try
            {
                var stranka = Encoding.GetEncoding(1250).GetString(http.GetByteArrayAsync($"https://www.psp.cz/sqw/text/tiskt.sqw?o={obdobi}&ct={tisk}&ct1=0").Result);
                var odkaz = Regex.Match(stranka, @"href=""(/sqw/text/orig2\.sqw\?idd=\d+)""[^>]*title=""Dokument DOCX""");
                if (!odkaz.Success) { Console.WriteLine($"  tisk {klic}: DOCX nenalezen"); return textyTisku[klic] = null; }
                var text = TextDocx(http.GetByteArrayAsync("https://www.psp.cz" + odkaz.Groups[1].Value).Result);
                File.WriteAllText(cache, text);
                return textyTisku[klic] = text;
            }
            catch (Exception e) { Console.WriteLine($"  tisk {klic}: {e.GetBaseException().Message}"); return textyTisku[klic] = null; }
        }

        // 5. Doklady ke každému nálezu.
        var stavy = new SortedDictionary<string, int>();
        void Pocitej(string k) => stavy[k] = stavy.GetValueOrDefault(k) + 1;
        foreach (var n in nalezy)
        {
            var doklady = new JsonObject();
            var cil = S(n["cil"], "citace");
            var zdroj = S(n["zdroj"], "citace");
            var zrusenoKdy = Zpracovani.Datum(S(n["zruseno"], "kdy"));
            Func<IReadOnlyList<string>, (string Text, bool NikdoNeresi)>? duvodPo = null;

            if (cil is not null && zrusenoKdy is not null)
            {
                var cilAkt = podleCitace.GetValueOrDefault(cil);
                var nalezene = rusiciPodleCile.GetValueOrDefault(cil) ?? [];
                var cele = nalezene.Where(x => x.z.Cely).ToList();
                var rusiciAkty = cele.Select(x => x.Misto.Akt).Distinct().ToList();
                doklady["zruseni"] = new JsonArray(nalezene.Take(5).Select(x => (JsonNode)new JsonObject
                {
                    ["predpis"] = akty.GetValueOrDefault(x.Misto.Akt)?.Citace,
                    ["nazev"] = akty.GetValueOrDefault(x.Misto.Akt)?.Nazev,
                    ["ucinnost_predpisu"] = akty.GetValueOrDefault(x.Misto.Akt)?.UcinnostOd?.ToString("yyyy-MM-dd"),
                    ["ustanoveni"] = Pravidla.Ustanoveni(x.Misto.Kotva),
                    ["cely_predpis"] = x.z.Cely,
                    ["casova_platnost"] = x.z.Sam,
                    ["text"] = x.z.Text,
                    ["url"] = x.Misto.Url,
                }).ToArray());
                var zaznamy = cilAkt is null ? [] : zaznamyZruseni.GetValueOrDefault(cilAkt.Iri) ?? [];
                var rozpor = RozporMetadat(zaznamy);
                var stavZruseni = cele.Count > 0 ? "dolozeno" : nalezene.Count > 0 ? "jen_cast" : "nedohledano";
                doklady["zruseni_stav"] = stavZruseni;
                if (rozpor) doklady["rozpor_metadat"] = new JsonArray(zaznamy.Distinct().Select(d => (JsonNode?)d?.ToString("yyyy-MM-dd")).ToArray());
                Pocitej("zruseni_" + stavZruseni);
                if (rozpor) Pocitej("rozpor_metadat");

                // Nástupce: novější předpis se stejným názvem jako zrušený cíl, u zmocnění i s podobným názvem jako předpis s nálezem.
                var nastupci = new List<(AktInfo A, string Shoda)>();
                if (cilAkt is not null)
                    nastupci.AddRange(akty.Values.Where(a => a.Iri != cilAkt.Iri && !Pravidla.JeNovela(a.Nazev) && a.UcinnostOd > cilAkt.UcinnostOd
                            && StejnyNazev(a.NazevCitace, cilAkt.NazevCitace))
                        .Select(a => (a, "stejný název jako zrušený předpis")));
                if (S(n, "kategorie") == "zmocneni_ze_zruseneho_predpisu" && zdroj is not null && podleCitace.GetValueOrDefault(zdroj) is { } zdrojAkt)
                    nastupci.AddRange(akty.Values.Where(a => a.Iri != zdrojAkt.Iri && !Pravidla.JeNovela(a.Nazev) && a.Druh == zdrojAkt.Druh
                            && a.UcinnostOd > zdrojAkt.UcinnostOd && PodobnyNazev(a.NazevCitace, zdrojAkt.NazevCitace))
                        .Select(a => (a, "podobný název jako předpis s nálezem")));
                doklady["nastupce"] = new JsonArray(nastupci.DistinctBy(x => x.A.Iri).OrderByDescending(x => x.A.UcinnostOd).Take(5).Select(x => (JsonNode)new JsonObject
                {
                    ["predpis"] = x.A.Citace, ["nazev"] = x.A.Nazev, ["shoda"] = x.Shoda,
                    ["ucinnost_od"] = x.A.UcinnostOd?.ToString("yyyy-MM-dd"),
                    ["zruseni"] = x.A.Zruseni?.ToString("yyyy-MM-dd"),
                    ["url"] = "https://e-sbirka.gov.cz" + x.A.Iri.Replace("esel-esb:eli/cz", ""),
                }).ToArray());
                Pocitej(nastupci.Count > 0 ? "nastupce_nalezen" : "nastupce_nenalezen");

                // Co o předpisu s nálezem říká předpis, který cíl ruší (přechodná ustanovení, změna odkazu).
                var zm = zdroj is null ? [] : rusiciAkty.SelectMany(r => zminkyPodleAktu.GetValueOrDefault((r, zdroj)) ?? []).ToList();
                doklady["zminky_v_rusicim"] = new JsonArray(zm.Take(5).Select(x => (JsonNode)new JsonObject
                {
                    ["predpis"] = akty.GetValueOrDefault(x.Misto.Akt)?.Citace,
                    ["ustanoveni"] = Pravidla.Ustanoveni(x.Misto.Kotva),
                    ["text"] = x.Text.Length > 600 ? x.Text[..600] + " …" : x.Text,
                    ["url"] = x.Misto.Url,
                }).ToArray());
                if (zm.Count > 0) Pocitej("zminka_v_rusicim");
                // Přechodné ustanovení, které výslovně nechává předpis s nálezem použitelný: nejde o chybu, ale o přechodný stav.
                var prechodne = zm.FirstOrDefault(x => PrechodneZachovava(x.Text));
                if (prechodne.Text is not null)
                {
                    doklady["prechodne_ustanoveni"] = new JsonObject
                    {
                        ["predpis"] = akty.GetValueOrDefault(prechodne.Misto.Akt)?.Citace,
                        ["ustanoveni"] = Pravidla.Ustanoveni(prechodne.Misto.Kotva),
                        ["text"] = prechodne.Text,
                        ["url"] = prechodne.Misto.Url,
                    };
                    Pocitej("prechodne_ustanoveni_zachovava");
                }

                // Přechod ze zrušeného cíle v předpisu, který ho ruší. Nález sám nevyvrací (kryje jen dřívější případy), ale posudek
                // o něm musí vědět. U novely, která ruší víc předpisů naráz, se počítají jen ustanovení, která cíl výslovně citují.
                var prechod = rusiciAkty.SelectMany(r => (prechodyPodleAktu.GetValueOrDefault(r) ?? []).Where(x => x.Misto.Kotva is not null).Select(x => (x.Misto, x.Text, Zpusob: ZpusobPrechodu(x.Text, cil))))
                    .Where(x => x.Zpusob is "cituje_zruseny_predpis" || x.Zpusob is not null && !Pravidla.JeNovela(akty.GetValueOrDefault(x.Misto.Akt)?.Nazev ?? ""))
                    .OrderBy(x => x.Zpusob, StringComparer.Ordinal).ToList();
                // Leží mimo doklady, aby posudek, který jim neodporuje, zůstal v platnosti a model se na něj znovu neptal.
                n.AsObject().Remove("prechodna_ustanoveni_cile");
                if (prechod.Count > 0)
                {
                    n["prechodna_ustanoveni_cile"] = new JsonObject
                    {
                        ["pocet"] = prechod.Count,
                        ["ustanoveni"] = new JsonArray(prechod.Take(5).Select(x => (JsonNode)new JsonObject
                        {
                            ["predpis"] = akty.GetValueOrDefault(x.Misto.Akt)?.Citace,
                            ["ustanoveni"] = Pravidla.Ustanoveni(x.Misto.Kotva),
                            ["zpusob"] = x.Zpusob,
                            ["text"] = x.Text.Length > 600 ? x.Text[..600] + " …" : x.Text,
                            ["url"] = x.Misto.Url,
                        }).ToArray()),
                    };
                    Pocitej("prechodna_ustanoveni_cile");
                }

                var reseni = S(n, "reseni") ?? "nikdo";
                var opravaOd = reseni == "opraveno" ? Zpracovani.Datum(S(n["oprava_ve_sbirce"], "zneni_od")) : null;
                n["dopad"] = new JsonObject
                {
                    ["od"] = zrusenoKdy.Value.ToString("yyyy-MM-dd"),
                    ["do"] = opravaOd?.ToString("yyyy-MM-dd"),
                    ["popis"] = prechodne.Text is not null
                        ? $"Předpis {akty.GetValueOrDefault(prechodne.Misto.Akt)?.Citace}, který cíl zrušil, v {Pravidla.Ustanoveni(prechodne.Misto.Kotva)} výslovně říká, že se podle předpisu dál postupuje, dokud nevyjde náhrada. Nejde o chybu, ale o přechodný stav."
                        : PopisMezery(den, zrusenoKdy.Value, opravaOd, reseni),
                    ["prechodny_stav"] = prechodne.Text is not null,
                };
                // Převodní ustanovení kdekoli ve Sbírce, které říká, jak číst odkaz na zrušený cíl.
                var prevod = prevody.Where(x => mista.ContainsKey(x.Fid))
                    .Select(x => (Misto: mista[x.Fid], Uryvek: PrevodCile(x.Text, cil, cilAkt?.NazevCitace)))
                    .FirstOrDefault(x => x.Uryvek is not null && x.Misto.Akt != cilAkt?.Iri);
                string? prevodPopis = null;
                if (prevod.Uryvek is not null)
                {
                    var pc = akty.GetValueOrDefault(prevod.Misto.Akt)?.Citace;
                    var pu = Pravidla.Ustanoveni(prevod.Misto.Kotva);
                    prevodPopis = pu is null ? pc : $"{pc} v {pu}";
                    doklady["prevod_odkazu"] = new JsonObject { ["predpis"] = pc, ["ustanoveni"] = pu, ["text"] = prevod.Uryvek, ["url"] = prevod.Misto.Url };
                    Pocitej("prevod_odkazu");
                }
                var novelaOd = Zpracovani.Datum(S(n["oprava_ve_sbirce"], "zneni_od"));
                var jePrechodne = prechodne.Text is not null;
                var nahrada = nastupci.Count > 0 ? nastupci.OrderByDescending(x => x.A.UcinnostOd).First().A.Citace : null;
                var od = zrusenoKdy.Value;
                duvodPo = stavyTisku => DuvodZavaznosti(den, od, reseni, novelaOd, stavyTisku, jePrechodne, nahrada, prevodPopis);
                doklady["pripominkove_rizeni"] = new JsonObject
                {
                    ["stav"] = "neovereno",
                    ["duvod"] = "Portály ODok a e-Legislativa odmítají automatické dotazy a API e-Legislativy vyžaduje registraci.",
                    ["kde_hledat"] = "https://odok.gov.cz/portal/veklep/",
                };
            }
            else n.AsObject().Remove("dopad");

            // Tisky: sahá text návrhu na vadné ustanovení a na cíl odkazu?
            if (n["snemovna"] is JsonArray tisky && tisky.Count > 0)
            {
                var ustanoveni = S(n["zdroj"], "ustanoveni");
                doklady["tisky"] = new JsonArray(tisky.Select(t =>
                {
                    var url = S(t, "url") ?? "";
                    var o = int.TryParse(Regex.Match(url, @"[?&]o=(\d+)").Groups[1].Value, out var oo) ? oo : 0;
                    var cislo = t!["tisk"]?.GetValue<int>() ?? 0;
                    var text = TextTisku(o, cislo);
                    var zCil = text is null || cil is null ? null : ZminkaVTextu(text, cil);
                    var zUst = text is null || ustanoveni is null or "celý předpis" ? null : ZminkaUstanoveni(text, ustanoveni);
                    var verdikt = text is null ? "nestazeno" : zCil is not null && zUst is not null ? "zminuje_ustanoveni_i_cil"
                        : zUst is not null ? "zminuje_ustanoveni" : zCil is not null ? "zminuje_cil" : "nezminuje";
                    Pocitej("tisk_" + verdikt);
                    return (JsonNode)new JsonObject
                    {
                        ["tisk"] = cislo, ["stav"] = verdikt,
                        ["uryvek_ustanoveni"] = zUst, ["uryvek_cil"] = zCil,
                        ["url_textu"] = $"https://www.psp.cz/sqw/text/tiskt.sqw?o={o}&ct={cislo}&ct1=0",
                    };
                }).ToArray());
            }

            // Důvod závažnosti potřebuje i stav textů tisků, proto až po nich.
            if (duvodPo is not null && n["dopad"] is JsonObject dopad)
            {
                var stavyTisku = (doklady["tisky"] as JsonArray)?.Select(t => S(t, "stav") ?? "").ToList() ?? [];
                var (duvod, nikdoNeresi) = duvodPo(stavyTisku);
                dopad["duvod"] = duvod;
                dopad["nikdo_neresi"] = nikdoNeresi;
                Pocitej(nikdoNeresi ? "nikdo_neresi" : "resi_se_nebo_neni_chyba");
            }
            if (doklady.Count > 0) n["doklady"] = doklady; else n.AsObject().Remove("doklady");
        }

        foreach (var (soubor, doc) in dokumenty)
        {
            doc["doklady_stav"] = new JsonObject
            {
                ["datum"] = den.ToString("yyyy-MM-dd"),
                ["pocty"] = new JsonObject(stavy.Select(kv => KeyValuePair.Create(kv.Key, (JsonNode?)kv.Value))),
            };
            File.WriteAllText(soubor, doc.ToJsonString(new System.Text.Json.JsonSerializerOptions
            { WriteIndented = true, Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
        }
        Console.WriteLine("Doklady: " + string.Join(", ", stavy.Select(kv => $"{kv.Key} {kv.Value}")));
        return 0;
    }
}
