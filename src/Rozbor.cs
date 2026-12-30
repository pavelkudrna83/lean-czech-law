// Rozbor nálezů jazykovým modelem přes ClaudePool (http://127.0.0.1:8765, běží jen na laptopu): verdikt (skutečná chyba,
// záměrný odkaz, přechodný stav, nejisté), závažnost, komu chyba vadí a modelový příklad dopadu na člověka. Model dostane
// úryvek, cíl a doklady ze Sbírky (krok doklady), nic nedohledává sám. Výsledky se ukládají do cache podle otisku nálezu,
// takže se znovu ptá jen na nové nebo změněné nálezy. Na serveru se cache jen přenáší (--bez-llm), protože ClaudePool
// odtud dosažitelný není.
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace PravoLean;

public static class Rozbor
{
    static readonly HashSet<string> Verdikty = ["skutecna_chyba", "zamerny_odkaz", "prechodny_stav", "nejiste"];
    static readonly HashSet<string> Zavaznosti = ["vysoka", "stredni", "nizka"];
    const int Davka = 8;

    /// <summary>Jde nález k rozboru modelem? Kategorie, které se nezveřejňují (souhrn.cs), se modelu neposílají.</summary>
    public static bool KRozboru(JsonNode n) => n["kategorie"]?.GetValue<string>() != "odkaz_na_neexistujici_ustanoveni";

    /// <summary>Otisk nálezu: klíč nálezu, stav řešení, doklady a popis dopadu. Změna kteréhokoli vyžádá nový rozbor.</summary>
    public static string Otisk(JsonNode n)
    {
        var obsah = Rozdil.Klic(n) + "|" + n["reseni"]?.ToJsonString() + "|" + n["doklady"]?.ToJsonString() + "|" + n["dopad"]?["popis"]?.ToJsonString();
        return Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(obsah)))[..16];
    }

    /// <summary>Z odpovědi modelu vytáhne pole JSON a nechá jen položky s platným verdiktem a závažností.</summary>
    public static Dictionary<string, JsonObject> ParseOdpoved(string odpoved)
    {
        var vysledek = new Dictionary<string, JsonObject>();
        var m = Regex.Match(odpoved, @"\[\s*\{.*\}\s*\]", RegexOptions.Singleline);
        if (!m.Success) return vysledek;
        JsonArray? pole;
        try { pole = JsonNode.Parse(m.Value) as JsonArray; } catch (JsonException) { return vysledek; }
        foreach (var x in pole ?? [])
        {
            if (x is not JsonObject o || o["id"]?.GetValue<string>() is not { } id) continue;
            if (o["verdikt"]?.GetValue<string>() is not { } v || !Verdikty.Contains(v)) continue;
            if (o["zavaznost"]?.GetValue<string>() is not { } z || !Zavaznosti.Contains(z)) continue;
            vysledek[id] = (JsonObject)o.DeepClone();
        }
        return vysledek;
    }

    /// <summary>Klíč nálezu bez dokladů. Podle něj se dohledá starší posudek téhož nálezu, když se doklady změnily.</summary>
    static string OtiskKlice(JsonNode n) => Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(Rozdil.Klic(n))))[..16];

    static bool Zamitnuty(JsonNode? o) => o?["zamitnuto"] is not null;

    /// <summary>Posudek k nálezu, který prošel branou (src/Brana.cs), nebo null. Když k současným dokladům posudek ještě není, použije
    /// se starší posudek téhož nálezu, pokud současným dokladům neodporuje.</summary>
    public static JsonObject? PlatnyPosudek(JsonNode n, JsonObject cache)
    {
        if (cache[Otisk(n)] is JsonObject o) return !Zamitnuty(o) && Brana.Vady(ProModel(n), o).Count == 0 ? o : null;
        var klic = OtiskKlice(n);
        return cache.Select(kv => kv.Value).OfType<JsonObject>()
            .Where(x => x["klic"]?.GetValue<string>() == klic && !Zamitnuty(x) && Brana.Vady(ProModel(n), x).Count == 0)
            .OrderByDescending(x => x["datum"]?.GetValue<string>(), StringComparer.Ordinal).FirstOrDefault();
    }

    /// <summary>Potřebuje nález dotaz na model? Ano, když posudek k současným dokladům chybí nebo neprojde branou. Posudek zamítnutý
    /// po všech pokusech se znovu neposílá, dokud se doklady nezmění.</summary>
    public static bool Chybi(JsonNode n, JsonObject cache) =>
        KRozboru(n) && (cache[Otisk(n)] is not JsonObject o || !Zamitnuty(o) && Brana.Vady(ProModel(n), o).Count > 0);

    static JsonObject ProModel(JsonNode n)
    {
        var o = Podklady(n);
        if (n["prechodna_ustanoveni_cile"] is { } p) ((o["doklady"] ??= new JsonObject()) as JsonObject)!["prechodna_ustanoveni_cile"] = p.DeepClone();
        return o;
    }

    static JsonObject Podklady(JsonNode n) => new()
    {
        ["id"] = n["id"]?.DeepClone(),
        ["kategorie"] = n["kategorie"]?.DeepClone(),
        ["zdroj"] = new JsonObject
        {
            ["citace"] = n["zdroj"]?["citace"]?.DeepClone(), ["nazev"] = n["zdroj"]?["nazev"]?.DeepClone(),
            ["ustanoveni"] = n["zdroj"]?["ustanoveni"]?.DeepClone(), ["text"] = n["zdroj"]?["text"]?.DeepClone(),
        },
        ["cil"] = n["cil"] is null ? null : new JsonObject { ["citace"] = n["cil"]!["citace"]?.DeepClone(), ["nazev"] = n["cil"]!["nazev"]?.DeepClone(), ["ustanoveni"] = n["cil"]!["ustanoveni"]?.DeepClone() },
        ["zruseno"] = n["zruseno"]?.DeepClone(),
        ["popis"] = n["popis"]?.DeepClone(),
        ["reseni"] = n["reseni"]?.DeepClone(),
        ["dopad"] = n["dopad"]?["popis"]?.DeepClone(),
        ["vady_predchoziho_posudku"] = n["vady_posudku"]?.DeepClone(),
        ["doklady"] = n["doklady"] is JsonObject d ? new JsonObject(d.Where(kv => kv.Key != "pripominkove_rizeni").Select(kv => KeyValuePair.Create(kv.Key, kv.Value?.DeepClone()))) : null,
    };

    static string Prompt(IEnumerable<JsonNode> davka) => $$"""
        Jsi pečlivý právník. Posuzuješ nálezy strojové kontroly české Sbírky zákonů. U každého nálezu máš úryvek předpisu,
        cíl odkazu, datum zrušení cíle a doklady ze Sbírky (kde přesně se cíl ruší, nástupce, přechodná ustanovení, texty
        sněmovních tisků). Nic nedohledávej a nic si nevymýšlej, opírej se jen o data níže.

        "prechodna_ustanoveni_cile" jsou ustanovení předpisu, který cíl zrušil, o přechodu ze starého práva na nové. Obvykle kryjí
        jen případy zahájené před zrušením. Pro nové případy pak odkaz dál míří na neplatné právo a je to "skutecna_chyba".
        Když tam nějaké je, zmiň ho ve zdůvodnění a napiš, čeho se týká. Nikdy nepiš, že přechodné ustanovení nebo nástupce
        chybí, když je v dokladech. Uváděj jen předpisy a data, které jsou v datech níže. Program to po tobě kontroluje.
        Má-li nález "vady_predchoziho_posudku", předchozí odpověď kontrolou neprošla. Tyto vady odstraň.

        Ke každému nálezu vrať:
        - "verdikt": "skutecna_chyba" (odkaz nebo zmocnění opravdu míří na neplatné právo a mělo by se opravit),
          "zamerny_odkaz" (odkaz na staré právo je záměrný, například přechodné ustanovení nebo historický odkaz),
          "prechodny_stav" (jen když doklady obsahují "prechodne_ustanoveni", které předpis s nálezem výslovně zachovává do vydání náhrady),
          "nejiste" (z dat se to rozhodnout nedá).
        - "zavaznost": "vysoka" (může ovlivnit práva, peníze nebo povinnosti lidí), "stredni" (komplikuje výklad úřadům a soudům),
          "nizka" (kosmetická chyba bez praktického dopadu).
        - "zduvodneni": jedna až dvě věty, o který doklad se opíráš.
        - "komu_vadi": kdo na chybu může narazit (například žadatel o dávku, úřad práce, stavebník), krátce.
        - "modelovy_priklad": dvě až tři věty, začni slovy „Modelový příklad:“. Vymyšlená, ale realistická situace člověka
          nebo firmy, kde by chyba způsobila potíž. Když chyba prakticky nevadí, napiš to a vysvětli proč.
        - "pouziti": dá se ustanovení použít na nový případ, který vznikne dnes? "novy_pripad" (ano), "minulost" (podle úryvku
          nebo názvu jen na uzavřené období, například lhůta pro žádosti skončila), "nejiste" (z úryvku to nejde poznat).
          Že je předpis starý, samo nestačí.
        - "pouziti_duvod": jedna věta, proč. U "novy_pripad" prázdný text.

        Nenavrhuj, jak chybu opravit. Report uvádí jen to, co je doložené.
        Piš srozumitelnou češtinou pro laika, bez středníků. Odpověz jen polem JSON, bez dalšího textu:
        [{"id": "...", "verdikt": "...", "zavaznost": "...", "zduvodneni": "...", "komu_vadi": "...", "modelovy_priklad": "...", "pouziti": "...", "pouziti_duvod": "..."}]

        Nálezy:
        {{new JsonArray(davka.Select(n => (JsonNode)ProModel(n)).ToArray()).ToJsonString(new JsonSerializerOptions { Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping })}}
        """;

    static readonly JsonSerializerOptions Zapis = new() { WriteIndented = true, Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping };

    /// <summary>Uloží do cache jen posudky, které vznikly v tomto běhu. Ostatní převezme ze souboru, protože běh může na kvótu čekat
    /// hodiny a jiný běh mezitím zapíše novější.</summary>
    public static void Uloz(string soubor, JsonObject cache, IEnumerable<string> zmenene)
    {
        var moje = zmenene.ToHashSet();
        if (File.Exists(soubor))
            foreach (var (k, v) in JsonNode.Parse(File.ReadAllText(soubor))!.AsObject())
                if (!moje.Contains(k)) cache[k] = v?.DeepClone();
        var docasny = $"{soubor}.{Environment.ProcessId}.tmp";
        File.WriteAllText(docasny, cache.ToJsonString(Zapis));
        File.Move(docasny, soubor, overwrite: true);
    }

    /// rozbor <cache.json> [--bez-llm] [--max N] <nalezy.json>…
    public static int Spust(string[] args)
    {
        var bezLlm = args.Contains("--bez-llm");
        var maxI = Array.IndexOf(args, "--max");
        var max = maxI >= 0 ? int.Parse(args[maxI + 1]) : int.MaxValue;
        var pozicni = args.Where((a, i) => !a.StartsWith("--") && (maxI < 0 || i != maxI + 1)).ToList();
        var cacheSoubor = pozicni[0];
        var soubory = pozicni.Skip(1).ToList();

        var cache = File.Exists(cacheSoubor) ? JsonNode.Parse(File.ReadAllText(cacheSoubor))!.AsObject() : new JsonObject();
        var dokumenty = soubory.Select(f => (Soubor: f, Doc: JsonNode.Parse(File.ReadAllText(f))!)).ToList();
        var nalezy = dokumenty.SelectMany(d => d.Doc["nalezy"]!.AsArray()).Select(n => n!).ToList();

        var chybi = nalezy.Where(n => KRozboru(n) && Chybi(n, cache)).DistinctBy(Otisk).Take(max).ToList();
        Console.WriteLine($"Nálezů: {nalezy.Count}, v cache: {nalezy.Count(n => cache[Otisk(n)] is not null)}, k rozboru: {(bezLlm ? 0 : chybi.Count)}");

        var zmenene = new HashSet<string>();
        if (!bezLlm && chybi.Count > 0)
        {
            using var http = new HttpClient { Timeout = TimeSpan.FromMinutes(10) };
            var url = Environment.GetEnvironmentVariable("CLAUDEPOOL") ?? "http://127.0.0.1:8765";
            var model = Environment.GetEnvironmentVariable("ROZBOR_MODEL") ?? "sonnet";
            var jmeno = "pravo-lean-rozbor";
            var hotovo = 0;
            const int Pokusu = 3;
            for (var pokus = 1; pokus <= Pokusu && chybi.Count > 0; pokus++)
            {
            var neprosly = new List<JsonNode>();
            foreach (var davka in chybi.Chunk(Davka))
            {
                var podleId = davka.ToDictionary(n => n["id"]!.GetValue<string>());
                try
                {
                    Brzda.Pockej(http, url);
                    var odp = http.PostAsync(url + "/query", new StringContent(new JsonObject { ["name"] = jmeno, ["prompt"] = Prompt(davka), ["model"] = model }.ToJsonString(), Encoding.UTF8, "application/json")).Result;
                    var telo = odp.Content.ReadAsStringAsync().Result;
                    if (!odp.IsSuccessStatusCode) { Console.WriteLine($"  ClaudePool {(int)odp.StatusCode}: {telo[..Math.Min(200, telo.Length)]}"); continue; }
                    var vysledek = JsonNode.Parse(telo)?["result"]?.GetValue<string>() ?? "";
                    var rozebrane = ParseOdpoved(vysledek);
                    if (rozebrane.Count < davka.Length)
                        Console.WriteLine($"  dávka: rozebráno {rozebrane.Count} z {davka.Length}, začátek odpovědi: {vysledek[..Math.Min(300, vysledek.Length)].ReplaceLineEndings(" ")}");
                    foreach (var (id, o) in rozebrane)
                    {
                        if (!podleId.TryGetValue(id, out var n)) continue;
                        o.Remove("id");
                        o["model"] = model;
                        o["datum"] = DateTime.Now.ToString("yyyy-MM-dd");
                        o["klic"] = OtiskKlice(n);
                        var vady = Brana.Vady(ProModel(n), o);
                        if (vady.Count > 0)
                        {
                            Console.WriteLine($"  {id} neprošel branou (pokus {pokus}): {string.Join(", ", vady)}");
                            var duvody = new JsonArray(vady.Select(v => (JsonNode)v).ToArray());
                            if (pokus < Pokusu) { n["vady_posudku"] = duvody; neprosly.Add(n); continue; }
                            cache[Otisk(n)] = new JsonObject { ["verdikt"] = "nejiste", ["zavaznost"] = "nizka", ["zamitnuto"] = duvody, ["model"] = model, ["datum"] = o["datum"]!.DeepClone(), ["klic"] = o["klic"]!.DeepClone() };
                            zmenene.Add(Otisk(n));
                            hotovo++;
                            continue;
                        }
                        cache[Otisk(n)] = o;
                        zmenene.Add(Otisk(n));
                        hotovo++;
                    }
                }
                catch (Exception e) { Console.WriteLine($"  dávka selhala: {e.GetBaseException().Message}"); }
                finally
                {
                    // Každá dávka začíná s čistým kontextem.
                    try { http.PostAsync(url + "/stop", new StringContent(new JsonObject { ["name"] = jmeno }.ToJsonString(), Encoding.UTF8, "application/json")).Wait(); } catch { }
                }
                Uloz(cacheSoubor, cache, zmenene);
                Console.WriteLine($"  rozebráno {hotovo}, čeká na opakování {neprosly.Count}");
            }
            chybi = neprosly;
            }
            foreach (var n in nalezy) n.AsObject().Remove("vady_posudku");
        }

        // Klíč nálezu k posudkům, které ho ještě nemají, aby se starší posudek našel i po změně dokladů.
        if (!bezLlm)
        {
            foreach (var n in nalezy) if (cache[Otisk(n)] is JsonObject o && o["klic"] is null) { o["klic"] = OtiskKlice(n); zmenene.Add(Otisk(n)); }
            Uloz(cacheSoubor, cache, zmenene);
        }

        foreach (var (soubor, doc) in dokumenty)
        {
            int s = 0, bez = 0;
            foreach (var n in doc["nalezy"]!.AsArray().Select(x => x!))
            {
                if (PlatnyPosudek(n, cache) is { } o) { var r = (JsonObject)o.DeepClone(); r.Remove("klic"); n["rozbor"] = r; s++; }
                else { n.AsObject().Remove("rozbor"); if (KRozboru(n)) bez++; }
            }
            doc["rozbor_stav"] = new JsonObject { ["s_rozborem"] = s, ["bez_rozboru"] = bez };
            File.WriteAllText(soubor, doc.ToJsonString(Zapis));
            Console.WriteLine($"{soubor}: s rozborem {s}, bez rozboru {bez}");
        }
        return 0;
    }
}
