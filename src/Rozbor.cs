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

    static JsonObject ProModel(JsonNode n) => new()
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
        ["doklady"] = n["doklady"] is JsonObject d ? new JsonObject(d.Where(kv => kv.Key != "pripominkove_rizeni").Select(kv => KeyValuePair.Create(kv.Key, kv.Value?.DeepClone()))) : null,
    };

    static string Prompt(IEnumerable<JsonNode> davka) => $$"""
        Jsi pečlivý právník. Posuzuješ nálezy strojové kontroly české Sbírky zákonů. U každého nálezu máš úryvek předpisu,
        cíl odkazu, datum zrušení cíle a doklady ze Sbírky (kde přesně se cíl ruší, nástupce, přechodná ustanovení, texty
        sněmovních tisků). Nic nedohledávej a nic si nevymýšlej, opírej se jen o data níže.

        Ke každému nálezu vrať:
        - "verdikt": "skutecna_chyba" (odkaz nebo zmocnění opravdu míří na neplatné právo a mělo by se opravit),
          "zamerny_odkaz" (odkaz na staré právo je záměrný, například přechodné ustanovení nebo historický odkaz),
          "prechodny_stav" (doklady ukazují, že zákon výslovně nechává starý předpis použitelný do vydání náhrady),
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

        var chybi = nalezy.Where(n => KRozboru(n) && cache[Otisk(n)] is null).DistinctBy(Otisk).Take(max).ToList();
        Console.WriteLine($"Nálezů: {nalezy.Count}, v cache: {nalezy.Count(n => cache[Otisk(n)] is not null)}, k rozboru: {(bezLlm ? 0 : chybi.Count)}");

        if (!bezLlm && chybi.Count > 0)
        {
            using var http = new HttpClient { Timeout = TimeSpan.FromMinutes(10) };
            var url = Environment.GetEnvironmentVariable("CLAUDEPOOL") ?? "http://127.0.0.1:8765";
            var model = Environment.GetEnvironmentVariable("ROZBOR_MODEL") ?? "sonnet";
            var jmeno = "pravo-lean-rozbor";
            var hotovo = 0;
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
                        cache[Otisk(n)] = o;
                        hotovo++;
                    }
                }
                catch (Exception e) { Console.WriteLine($"  dávka selhala: {e.GetBaseException().Message}"); }
                finally
                {
                    // Každá dávka začíná s čistým kontextem.
                    try { http.PostAsync(url + "/stop", new StringContent(new JsonObject { ["name"] = jmeno }.ToJsonString(), Encoding.UTF8, "application/json")).Wait(); } catch { }
                }
                File.WriteAllText(cacheSoubor, cache.ToJsonString(Zapis));
                Console.WriteLine($"  rozebráno {hotovo} / {chybi.Count}");
            }
        }

        foreach (var (soubor, doc) in dokumenty)
        {
            int s = 0, bez = 0;
            foreach (var n in doc["nalezy"]!.AsArray().Select(x => x!))
            {
                if (cache[Otisk(n)] is JsonObject o) { n["rozbor"] = o.DeepClone(); s++; }
                else { n.AsObject().Remove("rozbor"); bez++; }
            }
            doc["rozbor_stav"] = new JsonObject { ["s_rozborem"] = s, ["bez_rozboru"] = bez };
            File.WriteAllText(soubor, doc.ToJsonString(Zapis));
            Console.WriteLine($"{soubor}: s rozborem {s}, bez rozboru {bez}");
        }
        return 0;
    }
}
