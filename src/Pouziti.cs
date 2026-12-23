// Třídění nálezů podle toho, jestli se předpis s nálezem dá ještě použít na nový případ. Odkaz na zrušený předpis je chyba
// tam, kde se podle textu postupuje dnes. Předpis, do kterého už nikdo nový vstoupit nemůže, se použije nejvýš při kontrole
// starých případů, a pro ty platí tehdejší znění odkazovaného předpisu. Skupiny:
//   minulost  podle textu nebo názvu se už na nový případ použít nedá, nález se nepočítá mezi chyby a ukazuje se zvlášť
//   nejiste   z textu to nejde poznat, nález zůstává mezi chybami a je to u něj napsané
// Posouzené předpisy jsou v pouziti/predpisy.json i s doslovným dokladem a zněním, ke kterému posouzení platí.
// Skupinu minulost zpřesňují fakta z e-Sbírky (kdo na předpis věcně odkazuje a jestli ho stát novelizuje) a verdikt modelu
// o tom, co z předpisu ještě běží (pouziti/zavazky.json). Výsledek je pole zruseni:
//   bez-dopadu  nikdo na předpis věcně neodkazuje a nic z něj neběží
//   po-uprave   na předpis věcně odkazují platné předpisy, zrušit jde až po jejich úpravě
//   dobehne     něco z něj ještě běží (stavby, záznamy, vracení podpor), zrušit jde až potom
//   neovereno   závazky zatím nikdo neposoudil
// Novela po skončení lhůty nebo vyhlášená budoucí novela předpis ze skupiny minulost vyřadí mezi nejisté.
using System.Globalization;
using System.Text.Encodings.Web;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace PravoLean;

/// <summary>Posouzený předpis: doklad je doslovný text ustanovení ve znění účinném od <see cref="Zneni"/>. <see cref="Konec"/> je den,
/// od kterého předpis nejde použít na nový případ (podle dokladu). Novela účinná po něm předpis ze skupiny minulost vyřadí.</summary>
public sealed record PosouzenyPredpis(string Predpis, string Zneni, string Skupina, string Ustanoveni, string Kotva, string Text, string Vysvetleni, string[]? DalsiZneni = null, string? Konec = null)
{
    /// <summary>Další znění, ve kterých se ustanovení s dokladem ani nálezy nezměnily.</summary>
    public bool PlatiPro(string eli) => (DalsiZneni ?? []).Prepend(Zneni).Any(z => eli.EndsWith("/" + z, StringComparison.Ordinal));
}

/// <summary>Fakta z e-Sbírky o předpisu ze skupiny minulost: kdo na něj věcně odkazuje (citace předpisů), samostatné novely
/// účinné po skončení lhůty a vyhlášená, ještě neúčinná novela.</summary>
public sealed record FaktaPredpisu(string Predpis, string[] Odkazujici, string[] NovelyPoKonci, string? BudouciNovela);

/// <summary>Verdikt jazykového modelu nad celým textem předpisu: nejzazší datum, do kterého z něj něco běží (null = nic), a co to je.</summary>
public sealed record Zavazky(string Predpis, string Zneni, string? Do, string Co, string Model, string Datum);

public static class Pouziti
{
    public const string Minulost = "minulost", Nejiste = "nejiste";

    /// <summary>Na použití předpisu záleží jen u odkazů a zmocnění. Překlep nebo zdvojené číslo je chyba v textu vždycky.</summary>
    static readonly HashSet<string> Kategorie =
        ["odkaz_na_zruseny_predpis", "odkaz_na_zruseny_paragraf", "rozbije_se_brzy", "zmocneni_ze_zruseneho_predpisu"];

    public static Dictionary<string, PosouzenyPredpis> Nacti(string json)
    {
        var predpisy = JsonSerializer.Deserialize<List<PosouzenyPredpis>>(json, new JsonSerializerOptions(JsonSerializerDefaults.Web)) ?? [];
        foreach (var p in predpisy)
        {
            if (p.Skupina is not (Minulost or Nejiste)) throw new InvalidDataException($"{p.Predpis}: neznámá skupina {p.Skupina}.");
            if (new[] { p.Zneni, p.Ustanoveni, p.Kotva, p.Text, p.Vysvetleni }.Any(string.IsNullOrWhiteSpace)) throw new InvalidDataException($"{p.Predpis}: chybí doklad.");
        }
        return predpisy.ToDictionary(p => p.Predpis);
    }

    /// <summary>Rok, pro který je předpis podle svého názvu vydaný („… pro rok 2021“). Bez roku nebo s víc roky null. <c>Cely</c> je
    /// pravda, když název rokem končí. Jinak předpis může upravovat i něco dalšího, co rokem omezené není.</summary>
    public static (int Rok, bool Cely)? RokZNazvu(string nazev)
    {
        var roky = Regex.Matches(nazev, @"\bpro rok (\d{4})\b(?! až| a \d)").Select(m => int.Parse(m.Groups[1].Value, CultureInfo.InvariantCulture)).Distinct().ToList();
        return roky.Count == 1 ? (roky[0], Regex.IsMatch(nazev, @"\bpro rok \d{4}\W*$")) : null;
    }

    /// <summary>Zařazení nálezu, nebo null, když nic nebrání použití předpisu na nový případ.</summary>
    public static JsonObject? Zarad(JsonNode n, IReadOnlyDictionary<string, PosouzenyPredpis> posouzene, DateOnly den)
    {
        if (!Kategorie.Contains(S(n["kategorie"])) || n["zdroj"] is not { } zdroj) return null;
        var adresa = S(zdroj["url"]).Split('#')[0];
        if (posouzene.GetValueOrDefault(S(zdroj["citace"])) is { } p)
            return p.PlatiPro(S(zdroj["eli"]))
                ? Zapis(p.Skupina, p.Ustanoveni, p.Text, $"{adresa}#{p.Kotva}", p.Vysvetleni, "text")
                : Zapis(Nejiste, "", "", adresa, "Předpis se od posledního posouzení změnil. Jestli se dá použít na nový případ, je potřeba ověřit znovu.", "zmena");
        if (RokZNazvu(S(zdroj["nazev"])) is { } r && r.Rok < den.Year)
            return !r.Cely ? Zapis(Nejiste, "", "", adresa, $"Název předpisu mluví o roce {r.Rok}, ale i o něčem dalším. Jestli se dá použít na nový případ, zatím nikdo neověřil.", "nazev") :
                 Zapis(Minulost, "název předpisu", $"pro rok {r.Rok}", adresa, $"Předpis byl podle svého názvu vydaný jen pro rok {r.Rok}.", "nazev");
        // Model vidí jen úryvek, proto jeho podezření nález z chyb nevyřadí, jen ho označí jako nejisté.
        if (S(n["rozbor"]?["pouziti"]) is Minulost or Nejiste)
            return Zapis(Nejiste, "", "", adresa, S(n["rozbor"]?["pouziti_duvod"]) is { Length: > 0 } duvod ? duvod : "Z úryvku nejde poznat, jestli se ustanovení ještě použije na nový případ.", "model");
        return null;
    }

    public static JsonObject Zapis(string skupina, string ustanoveni, string text, string url, string vysvetleni, string podle) => new()
    {
        ["skupina"] = skupina, ["ustanoveni"] = ustanoveni, ["text"] = text, ["url"] = url, ["vysvetleni"] = vysvetleni, ["podle"] = podle,
    };

    /// <summary>Zpřesní zařazení do skupiny minulost podle faktů z e-Sbírky a verdiktu o závazcích. Jiné skupiny vrací beze změny.</summary>
    public static JsonObject Zpresni(JsonObject z, string predpis, IReadOnlyDictionary<string, FaktaPredpisu> fakta, IReadOnlyDictionary<string, Zavazky> zavazky, DateOnly den)
    {
        if (S(z["skupina"]) != Minulost) return z;
        var f = fakta.GetValueOrDefault(predpis);
        if (f is not null && (f.BudouciNovela is not null || f.NovelyPoKonci.Length > 0))
        {
            var co = f.BudouciNovela is { } b ? $"vyšla novela {b}, která teprve nabude účinnosti" : $"po skončení lhůty ho změnila novela {string.Join(", ", f.NovelyPoKonci)}";
            return Zapis(Nejiste, "", "", S(z["url"]), $"Stát předpis dál mění, {co}. Za mrtvý ho tedy nepovažuje a jestli se dá použít na nový případ, je potřeba ověřit znovu.", "novela");
        }
        var v = (JsonObject)z.DeepClone();
        if (zavazky.GetValueOrDefault(predpis) is not { } zv) { v["zruseni"] = "neovereno"; return v; }
        if (zv.Do is { } doDne && DateOnly.Parse(doDne, CultureInfo.InvariantCulture) >= den)
        {
            v["zruseni"] = "dobehne";
            v["zavazky"] = new JsonObject { ["do"] = doDne, ["co"] = zv.Co, ["model"] = zv.Model, ["datum"] = zv.Datum };
            v["vysvetleni"] = $"{S(z["vysvetleni"])} Něco z něj ale ještě běží: {zv.Co} Nejpozději do {DateOnly.Parse(doDne, CultureInfo.InvariantCulture):d. M. yyyy}. Posouzení udělal jazykový model nad celým textem předpisu.".Trim();
        }
        else if (f is { Odkazujici.Length: > 0 })
        {
            v["zruseni"] = "po-uprave";
            v["odkazujici"] = new JsonArray([.. f.Odkazujici.Select(c => (JsonNode)c)]);
        }
        else v["zruseni"] = "bez-dopadu";
        return v;
    }

    /// <summary>Rozpoznání odkazů a novel v datech e-Sbírky pro zpřesnění skupiny minulost.</summary>
    public static class Odkaz
    {
        /// <summary>Odkaz z normy předpisu, který sám není novelou. Poznámky pod čarou a spotřebované novely se nepočítají.</summary>
        public static bool Vecny(string zdrojIri, string? zdrojNazev) =>
            zdrojIri.Contains("/dokument/norma/", StringComparison.Ordinal) && !Pravidla.JeNovela(zdrojNazev);

        /// <summary>Novela, která mění jen tento předpis. Hromadné novely („některá nařízení“, „související“) jen přepisují odkazy
        /// a nová úprava „… a o změně nařízení č. X“ starý předpis obvykle jen dobíhá.</summary>
        public static bool SamostatnaNovela(string nazev, string citace)
        {
            var cislo = citace.Replace(" Sb.", "", StringComparison.Ordinal);
            return Regex.IsMatch(nazev, @"^\S+(\s+vlády)?,\s+kterým\s+se\s+mění\s+(zákon|nařízení vlády|vyhláška)\s+č\.\s*" + Regex.Escape(cislo) + @"\s+Sb\.")
                && !Regex.IsMatch(nazev, @"některá|některé|některých|související");
        }
    }

    /// <summary>
    /// pouziti-fakta &lt;data&gt; &lt;YYYY-MM-DD&gt; &lt;predpisy.json&gt; &lt;výstup.json&gt; &lt;nalezy.json&gt;…
    /// Pro předpisy ze skupiny minulost (posouzené i „pro rok“ z názvu) spočítá z e-Sbírky, kdo na ně věcně odkazuje
    /// a jestli je stát novelizuje. Samostatné novely po skončení lhůty pozná jen s 007PravniAktKonsolidacniVazba.
    /// </summary>
    public static int Fakta(string[] args)
    {
        var (data, den, posouzene, vystup) = (args[0], DateOnly.Parse(args[1], CultureInfo.InvariantCulture), Nacti(File.ReadAllText(args[2])), args[3]);
        var konce = posouzene.Values.Where(p => p.Skupina == Minulost)
            .ToDictionary(p => p.Predpis, p => p.Konec is { } k ? DateOnly.Parse(k, CultureInfo.InvariantCulture) : (DateOnly?)null);
        foreach (var soubor in args[4..])
            foreach (var n in JsonNode.Parse(File.ReadAllText(soubor))!["nalezy"]!.AsArray())
                if (n?["zdroj"] is { } z && RokZNazvu(S(z["nazev"])) is { Cely: true } r && r.Rok < den.Year)
                    konce.TryAdd(S(z["citace"]), new DateOnly(r.Rok + 1, 1, 1));

        // Znění všech aktů: citace, název, aktuální a budoucí znění.
        var citace = new Dictionary<string, string>();
        var nazvy = new Dictionary<string, string>();
        var zneni = new Dictionary<string, List<Zneni>>();
        foreach (var p in Zpracovani.Polozky(Path.Combine(data, "001PravniAktZneni.json.gz"), "znění"))
        {
            if (p.Str("akt-iri") is not { } akt || p.Long("znění-dokument-id") is not { } doc) continue;
            citace[akt] = p.Str("akt-citace") ?? akt;
            nazvy[akt] = p.Str("akt-název-vyhlášený") ?? "";
            (zneni.TryGetValue(akt, out var l) ? l : zneni[akt] = []).Add(new Zneni(doc, Zpracovani.Datum(p.Str("znění-datum-účinnosti-od")),
                Zpracovani.Datum(p.Str("znění-datum-účinnosti-do")), p.Str("znění-nikdy-nebyl-účinný") == "true", p.Str("cis-esb-stav-vyhlášení-aktu-položka") ?? ""));
        }
        var aktPodleCitace = citace.GroupBy(kv => kv.Value).ToDictionary(g => g.Key, g => g.First().Key);
        var kandidati = konce.Keys.Where(aktPodleCitace.ContainsKey).ToDictionary(c => aktPodleCitace[c], c => c);
        var aktualniDoc = new Dictionary<long, string>();
        foreach (var (akt, l) in zneni)
            if (Pravidla.AktualniZneni(l, den) is { } z) aktualniDoc[z.DokumentId] = akt;

        // Věcné odkazy z aktuálního znění jiných předpisů.
        var odkazujici = kandidati.Keys.ToDictionary(a => a, _ => new SortedSet<string>(StringComparer.Ordinal));
        foreach (var radky in Zpracovani.PolozkyRadky(Path.Combine(data, "008PravniAktOdkaz.json.gz"), "odkazy na předpisy jen pro minulost",
                     r => kandidati.Keys.Any(a => r.Contains(a["esel-esb:".Length..] + "/", StringComparison.Ordinal))))
        {
            var o = JsonNode.Parse(radky)!;
            if (o["znění-fragment-zdroj"] is not { } zdroj || zdroj["znění-dokument-id"]?.GetValue<long>() is not { } zd || !aktualniDoc.TryGetValue(zd, out var zdrojAkt)) continue;
            var zdrojIri = S(zdroj["iri"]);
            foreach (var cil in o["znění-fragment-cíl"]?.AsArray() ?? [])
                if (Pravidla.AktIri(S(cil?["iri"])) is { } ca && odkazujici.TryGetValue(ca, out var mn) && ca != zdrojAkt && Odkaz.Vecny(zdrojIri, nazvy.GetValueOrDefault(zdrojAkt)))
                    mn.Add(citace[zdrojAkt]);
        }

        // Novely: samostatné po skončení lhůty (z konsolidačních vazeb, jsou-li) a vyhlášená budoucí znění.
        var novely = kandidati.Keys.ToDictionary(a => a, _ => new List<(DateOnly Od, string Akt)>());
        var vazby = Path.Combine(data, "007PravniAktKonsolidacniVazba.json.gz");
        if (File.Exists(vazby))
            foreach (var radky in Zpracovani.PolozkyRadky(vazby, "novely předpisů jen pro minulost",
                         r => kandidati.Keys.Any(a => r.Contains(a["esel-esb:".Length..] + "/", StringComparison.Ordinal))))
            {
                var v = JsonNode.Parse(radky)!;
                if (Pravidla.AktIri(S(v["znění-fragment-cíl"]?["iri"])) is not { } ca || !novely.TryGetValue(ca, out var l)) continue;
                if (Pravidla.AktIri(S(v["znění-fragment-novela"]?["iri"])) is not { } na || Zpracovani.Datum(S(v["vazba-konsolidační-účinnost-od"])) is not { } od) continue;
                l.Add((od, na));
            }
        else Console.WriteLine("Bez 007PravniAktKonsolidacniVazba nejde poznat samostatné novely po skončení lhůty, počítá se jen s budoucím zněním.");

        var vysledek = new JsonArray();
        foreach (var (akt, c) in kandidati.OrderBy(kv => kv.Value, StringComparer.Ordinal))
        {
            var konec = konce[c];
            var poKonci = novely[akt].Where(n => konec is { } k && n.Od >= k && n.Od <= den && n.Akt != akt && Odkaz.SamostatnaNovela(nazvy.GetValueOrDefault(n.Akt) ?? "", c))
                .Select(n => citace.GetValueOrDefault(n.Akt) ?? n.Akt).Distinct().Order(StringComparer.Ordinal).ToArray();
            string? budouci = null;
            if (Pravidla.PosledniBudouciZneni(zneni.GetValueOrDefault(akt) ?? [], den) is { Od: { } bod })
                budouci = novely[akt].Where(n => n.Od == bod).Select(n => citace.GetValueOrDefault(n.Akt)).FirstOrDefault(x => x is not null)
                    ?? $"znění účinné od {bod:d. M. yyyy}";
            var f = new FaktaPredpisu(c, [.. odkazujici[akt]], poKonci, budouci);
            vysledek.Add(JsonSerializer.SerializeToNode(f, Web)!);
            Console.WriteLine($"{c}: odkazuje {f.Odkazujici.Length} předpisů, novely po lhůtě {f.NovelyPoKonci.Length}, budoucí {f.BudouciNovela ?? "žádná"}");
        }
        File.WriteAllText(vystup, vysledek.ToJsonString(new JsonSerializerOptions { WriteIndented = true, Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
        return 0;
    }

    /// <summary>Verdikt o závazcích z odpovědi modelu: JSON {"do": "YYYY-MM-DD" | "neurcito" | null, "co": "…"}, i v bloku kódu.</summary>
    public static Zavazky? ZavazkyZOdpovedi(string odpoved, string predpis, string zneni, string model, DateOnly den)
    {
        var m = Regex.Match(odpoved, @"\{[^{}]*""co""[^{}]*\}", RegexOptions.Singleline);
        if (!m.Success) return null;
        JsonNode? j;
        try { j = JsonNode.Parse(m.Value); } catch (JsonException) { return null; }
        if (j is null || S(j["co"]) is not { Length: > 0 } co) return null;
        string? doDne = S(j["do"]) switch
        {
            "" => null,
            "neurcito" => "9999-12-31",
            var d when DateOnly.TryParse(d, CultureInfo.InvariantCulture, out var x) => x.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
            _ => "9999-12-31",
        };
        return new Zavazky(predpis, zneni, doDne, co, model, den.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture));
    }

    /// <summary>
    /// pouziti-zavazky &lt;data&gt; &lt;YYYY-MM-DD&gt; &lt;predpisy.json&gt; &lt;fakta.json&gt; [--model sonnet] [--znovu]
    /// Jazykový model přečte celý text každého předpisu ze skupiny minulost a najde, co z něj trvá i po skončení lhůty.
    /// Výsledek doplní do pouziti/zavazky.json vedle predpisy.json. Už posouzené předpisy přeskočí, dokud není --znovu.
    /// </summary>
    public static int ZavazkyPrikaz(string[] args)
    {
        var (data, den, predpisy, faktaSoubor) = (args[0], DateOnly.Parse(args[1], CultureInfo.InvariantCulture), args[2], args[3]);
        var model = Array.IndexOf(args, "--model") is var i and >= 0 && i + 1 < args.Length ? args[i + 1] : "sonnet";
        var znovu = args.Contains("--znovu");
        var soubor = Path.Combine(Path.GetDirectoryName(predpisy) ?? ".", "zavazky.json");
        var posouzene = Nacti(File.ReadAllText(predpisy));
        var hotove = NactiZavazky(soubor);
        var url = Environment.GetEnvironmentVariable("CLAUDEPOOL") ?? "http://127.0.0.1:8765";
        using var http = new HttpClient { Timeout = TimeSpan.FromMinutes(30) };
        foreach (var f in NactiFakta(faktaSoubor).Values.OrderBy(f => f.Predpis, StringComparer.Ordinal))
        {
            if (!znovu && hotove.ContainsKey(f.Predpis)) continue;
            var tsv = Path.Combine(Path.GetTempPath(), $"pravo-zavazky-{f.Predpis.Replace('/', '-').Replace(' ', '-')}.tsv");
            if (Text.Spust(data, f.Predpis, den, tsv) != 0) continue;
            var text = string.Join("\n", File.ReadAllLines(tsv).Select(r => r.Replace('\t', ' ')));
            File.Delete(tsv);
            var p = posouzene.GetValueOrDefault(f.Predpis);
            var prompt = $$"""
                Přečti celý text předpisu {{f.Predpis}}. Na nový případ se podle něj už postupovat nedá{{(p?.Konec is { } k ? $" (od {k})" : "")}}.
                Najdi všechno, co z něj trvá nebo se dá uplatnit i po tomto dni: doba trvání staveb nebo opatření, zákazy převodu,
                povinnost uchovávat záznamy, vracení dotací a podpor, nároky a lhůty k jejich uplatnění, kontroly a sankce.
                Spočítej nejzazší den, do kterého něco z toho může běžet, když všechno začalo v poslední možný den.
                Odpověz jen JSON objektem {"do": "YYYY-MM-DD", "co": "jedna až dvě věty česky, co a podle kterého ustanovení trvá"}.
                Když nic netrvá, dej "do": null. Když něco trvá bez pevného konce (do rozhodnutí úřadu), dej "do": "neurcito".
                Dnešní den je {{den:yyyy-MM-dd}}.

                Text předpisu:
                {{text}}
                """;
            var odp = Llm.Zeptej(http, url, $"pravo-zavazky-{f.Predpis.Replace('/', '-').Replace(' ', '-')}", prompt, model);
            if (odp.Status != 200 || ZavazkyZOdpovedi(odp.Text, f.Predpis, p?.Zneni ?? "", model, den) is not { } z)
            {
                Console.Error.WriteLine($"{f.Predpis}: odpověď modelu se nepodařilo přečíst ({odp.Status}).");
                continue;
            }
            hotove[f.Predpis] = z;
            File.WriteAllText(soubor, JsonSerializer.Serialize(hotove.Values.OrderBy(x => x.Predpis, StringComparer.Ordinal), new JsonSerializerOptions(Web) { WriteIndented = true }) + "\n");
            Console.WriteLine($"{f.Predpis}: do {z.Do ?? "nic"}, {z.Co}");
        }
        return 0;
    }

    static readonly JsonSerializerOptions Web = new(JsonSerializerDefaults.Web) { Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping };

    public static Dictionary<string, FaktaPredpisu> NactiFakta(string? soubor) => soubor is null || !File.Exists(soubor) ? [] :
        (JsonSerializer.Deserialize<List<FaktaPredpisu>>(File.ReadAllText(soubor), Web) ?? []).ToDictionary(f => f.Predpis);

    public static Dictionary<string, Zavazky> NactiZavazky(string? soubor) => soubor is null || !File.Exists(soubor) ? [] :
        (JsonSerializer.Deserialize<List<Zavazky>>(File.ReadAllText(soubor), Web) ?? []).ToDictionary(z => z.Predpis);

    /// pouziti <predpisy.json> <YYYY-MM-DD> <nalezy.json>…
    public static int Spust(string predpisy, DateOnly den, string[] soubory)
    {
        string? Volba(string nazev) { var i = Array.IndexOf(soubory, nazev); return i >= 0 && i + 1 < soubory.Length ? soubory[i + 1] : null; }
        var fakta = NactiFakta(Volba("--fakta"));
        var zavazky = NactiZavazky(Volba("--zavazky") ?? Path.Combine(Path.GetDirectoryName(predpisy) ?? ".", "zavazky.json"));
        soubory = [.. soubory.Where((a, i) => !a.StartsWith("--", StringComparison.Ordinal) && (i == 0 || !soubory[i - 1].StartsWith("--", StringComparison.Ordinal)))];
        var posouzene = Nacti(File.ReadAllText(predpisy));
        foreach (var soubor in soubory)
        {
            var doc = JsonNode.Parse(File.ReadAllText(soubor))!;
            int minulost = 0, nejiste = 0;
            var zmenene = new SortedSet<string>(StringComparer.Ordinal);
            foreach (var n in doc["nalezy"]!.AsArray().Select(x => x!))
            {
                n.AsObject().Remove("pouziti");
                if (Zarad(n, posouzene, den) is not { } z0) continue;
                var z = Zpresni(z0, S(n["zdroj"]?["citace"]), fakta, zavazky, den);
                n["pouziti"] = z;
                if (S(z["skupina"]) == Minulost) minulost++; else nejiste++;
                if (S(z["podle"]) == "zmena") zmenene.Add(S(n["zdroj"]!["citace"]));
            }
            doc["pouziti_stav"] = new JsonObject { ["minulost"] = minulost, ["nejiste"] = nejiste, ["znovu_posoudit"] = new JsonArray([.. zmenene.Select(c => (JsonNode)c)]) };
            File.WriteAllText(soubor, doc.ToJsonString(new JsonSerializerOptions { WriteIndented = true, Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
            Console.WriteLine($"Použití předpisů: jen minulost {minulost}, nejisté {nejiste} → {soubor}");
            if (zmenene.Count > 0) Console.WriteLine($"POZOR: znovu posoudit, předpis se změnil: {string.Join(", ", zmenene)}");
        }
        return 0;
    }

    static string S(JsonNode? n) => n is JsonValue v && v.TryGetValue<string>(out var s) ? s : "";
}
