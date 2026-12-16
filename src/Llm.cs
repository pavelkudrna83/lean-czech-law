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
    public sealed record Odpoved(int Status, string Text);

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

    /// <summary>Pošle dotaz a vrátí stav (200 v pořádku, 504 vypršel čas, jinak chyba) a text odpovědi.</summary>
    public static Odpoved Zeptej(HttpClient http, string url, string jmeno, string prompt, string model)
    {
        if (!PresClaudeCode)
        {
            var odp = http.PostAsync(url + "/query", new StringContent(new JsonObject { ["name"] = jmeno, ["prompt"] = prompt, ["model"] = model }.ToJsonString(), Encoding.UTF8, "application/json")).Result;
            var telo = odp.Content.ReadAsStringAsync().Result;
            if (!odp.IsSuccessStatusCode) return new Odpoved((int)odp.StatusCode, telo);
            return new Odpoved(200, JsonNode.Parse(telo)?["result"]?.GetValue<string>() ?? "");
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
