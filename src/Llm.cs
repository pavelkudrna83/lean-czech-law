using System.Diagnostics;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace PravoLean;

/// <summary>
/// Dotaz na jazykový model pro převod. U nás jde přes ClaudePool (proměnná CLAUDEPOOL), u dobrovolníka
/// přes jeho Claude Code (PRAVO_LLM=claude), tedy `claude -p` bez nástrojů a bez jeho nastavení.
/// Sezení se drží podle jména, takže oprava po bráně pokračuje ve stejném rozhovoru.
/// </summary>
public static class Llm
{
    /// <summary>Stav a text odpovědi. Sezení je id rozhovoru v ClaudePoolu, podle něj se pozná, že mezitím začal nový.</summary>
    public sealed record Odpoved(int Status, string Text, string? Sezeni = null);

    public static bool PresClaudeCode => Environment.GetEnvironmentVariable("PRAVO_LLM") == "claude";

    static readonly Dictionary<string, Guid> Sezeni = [];

    public static List<string> ClaudeArgumenty(Guid sezeni, bool pokracovani, string model) =>
    [
        "-p", "--output-format", "json", "--model", model, "--tools", "", "--strict-mcp-config", "--setting-sources", "",
        pokracovani ? "--resume" : "--session-id", sezeni.ToString(),
    ];

    public static Odpoved ZClaudeJson(string stdout)
    {
        try
        {
            var n = JsonNode.Parse(stdout);
            var text = n?["result"]?.GetValue<string>() ?? "";
            return n?["is_error"]?.GetValue<bool>() == true || n?["type"]?.GetValue<string>() != "result"
                ? new Odpoved(500, text) : new Odpoved(200, text);
        }
        catch (JsonException) { return new Odpoved(500, stdout); }
    }

    /// <summary>S PRAVO_BEZ_NASTROJU=1 odpovídá worker ClaudePoolu jedním voláním jen ze zadání, bez nástrojů a bez MCP.</summary>
    public static bool BezNastroju => Environment.GetEnvironmentVariable("PRAVO_BEZ_NASTROJU") == "1";

    /// <summary>Tělo dotazu na ClaudePool. Pracovní složka (PRAVO_CWD) určuje, čí CLAUDE.md worker načte, dočasná (PRAVO_TMP) kam píše dočasné soubory.</summary>
    public static JsonObject TeloDotazu(string jmeno, string prompt, string model, bool bezNastroju, string? cwd, string? tmp = null)
    {
        var o = new JsonObject { ["name"] = jmeno, ["prompt"] = prompt, ["model"] = model };
        if (bezNastroju) o["noTools"] = true;
        if (!string.IsNullOrEmpty(cwd)) o["cwd"] = cwd;
        if (!string.IsNullOrEmpty(tmp)) o["tempDir"] = tmp;
        return o;
    }

    /// <summary>Stav odpovědi, když spojení s ClaudePoolem spadlo a mezitím znovu naběhl. Rozhovor je pryč, dotaz se posílá od začátku.</summary>
    public const int Obnoveno = 503;

    /// <summary>Jestli chyba znamená spadlé spojení (restart ClaudePoolu při nasazení), ne vypršení času.</summary>
    public static bool JeVypadek(Exception e) => e.GetBaseException() is System.Net.Sockets.SocketException or HttpRequestException or IOException;

    /// <summary>Jestli odpověď s chybou říká, že proces modelu skončil uprostřed práce.</summary>
    public static bool JeUkonceny(string telo) => telo.Contains("Process stdout closed", StringComparison.Ordinal);

    /// <summary>Stav odpovědi, když proces modelu skončil uprostřed práce, ale ClaudePool sám běží dál.</summary>
    public const int Preruseno = 502;

    /// <summary>Jak dlouho se mezi dotazy na ClaudePool čeká. Vypínající se ClaudePool ještě několik sekund odpovídá.</summary>
    public static TimeSpan Rozestup { get; set; } = TimeSpan.FromSeconds(15);

    /// <summary>
    /// Počká, až ClaudePool po restartu zase odpovídá. Vrací, jestli do limitu naběhl a jestli byl mezitím dole.
    /// První dotaz jde až po <see cref="Rozestup"/>, aby za nový nepovažoval ten, který se teprve vypíná.
    /// </summary>
    static (bool Bezi, bool BylDole) PockejNaPool(HttpClient http, string url, TimeSpan limit)
    {
        Console.WriteLine($"[{DateTime.Now:HH:mm:ss}] ClaudePool spadl nebo se restartuje, čekám na něj");
        var dole = false;
        for (var konec = DateTime.Now + limit; DateTime.Now < konec;)
        {
            Thread.Sleep(Rozestup);
            try { if (http.GetAsync(url + "/alive").Result.IsSuccessStatusCode) return (true, dole); } catch (AggregateException) { }
            dole = true;
        }
        return (false, dole);
    }

    /// <summary>
    /// Kolik přerušení už jeden dotaz přežil. Výpadek ClaudePoolu nic neříká o dotazu, takže se po něm opakuje skoro
    /// bez omezení. Když proces modelu končí při běžícím ClaudePoolu, může za to i dotaz sám a stačí tři opakování.
    /// </summary>
    public sealed class Preruseni
    {
        int _vypadku, _ukonceni;

        /// <summary>Jestli se má dotaz s tímto stavem poslat znovu od začátku.</summary>
        public bool Zopakovat(int status) => status switch
        {
            Obnoveno => ++_vypadku <= 20,
            Preruseno => ++_ukonceni <= 3,
            _ => false,
        };
    }

    /// <summary>Pošle dotaz a vrátí stav (200 v pořádku, 504 vypršel čas, 503 obnoveno po výpadku, 502 proces modelu skončil, jinak chyba) a text odpovědi.</summary>
    public static Odpoved Zeptej(HttpClient http, string url, string jmeno, string prompt, string model, bool bezNastroju = false)
    {
        if (!PresClaudeCode)
        {
            HttpResponseMessage odp;
            try { odp = http.PostAsync(url + "/query", new StringContent(TeloDotazu(jmeno, prompt, model, bezNastroju || BezNastroju, Environment.GetEnvironmentVariable("PRAVO_CWD"), Misto.Tmp).ToJsonString(), Encoding.UTF8, "application/json")).Result; }
            catch (AggregateException e) when (JeVypadek(e) && PockejNaPool(http, url, TimeSpan.FromMinutes(30)).Bezi) { return new Odpoved(Obnoveno, "ClaudePool se restartoval"); }
            var telo = odp.Content.ReadAsStringAsync().Result;
            // Při vypínání ClaudePoolu skončí rozdělaný dotaz chybou 500, i když spojení ještě drží.
            if ((int)odp.StatusCode == 500 && JeUkonceny(telo))
                return new Odpoved(PockejNaPool(http, url, TimeSpan.FromMinutes(30)) switch { (false, _) => 500, (_, true) => Obnoveno, _ => Preruseno }, telo);
            if (!odp.IsSuccessStatusCode) return new Odpoved((int)odp.StatusCode, telo);
            var n = JsonNode.Parse(telo);
            return new Odpoved(200, n?["result"]?.GetValue<string>() ?? "", n?["sessionId"]?.GetValue<string>());
        }
        var pokracovani = Sezeni.TryGetValue(jmeno, out var id);
        if (!pokracovani) Sezeni[jmeno] = id = Guid.NewGuid();
        var start = new ProcessStartInfo(Environment.GetEnvironmentVariable("CLAUDE") ?? "claude")
        {
            RedirectStandardInput = true, RedirectStandardOutput = true, RedirectStandardError = true, UseShellExecute = false,
        };
        foreach (var a in ClaudeArgumenty(id, pokracovani, model)) start.ArgumentList.Add(a);
        using var p = Process.Start(start)!;
        p.StandardInput.Write(prompt);
        p.StandardInput.Close();
        var vystup = p.StandardOutput.ReadToEndAsync();
        if (!p.WaitForExit(TimeSpan.FromMinutes(20))) { p.Kill(true); return new Odpoved(504, "Claude Code nestihl odpovědět"); }
        return ZClaudeJson(vystup.Result);
    }

    /// <summary>Ukončí sezení. U ClaudePoolu uvolní jeho proces, u Claude Code jen zapomene sezení.</summary>
    public static void Konec(HttpClient http, string url, string jmeno)
    {
        if (PresClaudeCode) { Sezeni.Remove(jmeno); return; }
        try { http.PostAsync(url + "/stop", new StringContent(new JsonObject { ["name"] = jmeno }.ToJsonString(), Encoding.UTF8, "application/json")).Wait(); } catch { }
    }
}
