using System.Text.Json.Nodes;

namespace PravoLean;

/// <summary>
/// Brzda kvóty Claude pro práci přes ClaudePool. Před každým dotazem se podívá na GET /limits (okno pěti hodin a týdenní
/// okno, jak je naposledy hlásilo CLI) a když je okno nad prahem, počká na jeho obnovení. Přes den (7 až 23 h) smí
/// pětihodinové okno do 80 %, v noci do 95 %, týdenní vždy do 80 %. Když ClaudePool okna nehlásí nebo neodpovídá,
/// nebrzdí. PRAVO_BRZDA=0 brzdu vypne. Prahy jdou přepsat proměnnými BRZDA_DEN, BRZDA_NOC a BRZDA_TYDEN (podíl 0 až 1).
/// </summary>
public static class Brzda
{
    public sealed record Verdikt(bool Cekat, DateTimeOffset Do, string Duvod);

    static double Prah(string promenna, double vychozi) =>
        double.TryParse(Environment.GetEnvironmentVariable(promenna), System.Globalization.CultureInfo.InvariantCulture, out var p) ? p : vychozi;

    public static double PrahDen => Prah("BRZDA_DEN", 0.80);
    public static double PrahNoc => Prah("BRZDA_NOC", 0.95);
    public static double PrahTyden => Prah("BRZDA_TYDEN", 0.80);

    /// <summary>Den je od 7 do 23 hodin místního času, tehdy kvótu potřebuje Pavel.</summary>
    public static bool JeDen(DateTimeOffset ted) => ted.Hour is >= 7 and < 23;

    /// <summary>Rozhodne z odpovědi /limits, jestli čekat a do kdy. Okno, jehož obnovení už proběhlo, nebrzdí.</summary>
    public static Verdikt Posud(JsonNode? limity, DateTimeOffset ted, double prahDen, double prahNoc, double prahTyden)
    {
        var prah5h = JeDen(ted) ? prahDen : prahNoc;
        Verdikt? nejdele = null;
        void Okno(string jmeno, double prah, string popis)
        {
            if (limity?[jmeno] is not JsonObject o) return;
            var vyuziti = o["utilization"]?.GetValue<double>() ?? 0;
            var obnova = DateTimeOffset.FromUnixTimeSeconds(o["resetsAt"]?.GetValue<long>() ?? 0);
            if (vyuziti < prah || obnova <= ted) return;
            if (nejdele is null || obnova > nejdele.Do)
                nejdele = new Verdikt(true, obnova, $"{popis} {Math.Round(vyuziti * 100)} %, práh {Math.Round(prah * 100)} %");
        }
        Okno("fiveHour", prah5h, "okno 5 h");
        Okno("sevenDay", prahTyden, "týdenní okno");
        return nejdele ?? new Verdikt(false, ted, "");
    }

    /// <summary>Text stavu pro průběh a živou stránku.</summary>
    public static string Text(Verdikt v) =>
        $"čeká na obnovení kvóty Claude do {v.Do.ToLocalTime():d. M. HH:mm} ({v.Duvod})";

    static JsonNode? Limity(HttpClient http, string url)
    {
        try
        {
            using var cts = new CancellationTokenSource(TimeSpan.FromSeconds(10));
            var odp = http.GetAsync(url + "/limits", cts.Token).Result;
            return odp.IsSuccessStatusCode ? JsonNode.Parse(odp.Content.ReadAsStringAsync().Result) : null;
        }
        catch (Exception e)
        {
            Console.WriteLine($"[{DateTime.Now:HH:mm:ss}] brzda: /limits neodpovídá ({e.GetType().Name}), pokračuju bez brzdy");
            return null;
        }
    }

    /// <summary>
    /// Počká, dokud je kvóta nad prahem. Ptá se každých pět minut, protože okna mohou hlásit i jiné dotazy do ClaudePoolu.
    /// Stav hlásí přes <paramref name="stav"/> při každé změně textu. Vrací, jestli se čekalo.
    /// </summary>
    public static bool Pockej(HttpClient http, string url, Action<string>? stav = null)
    {
        if (Environment.GetEnvironmentVariable("PRAVO_BRZDA") == "0" || Llm.PresClaudeCode) return false;
        var cekalo = false;
        string? posledni = null;
        while (true)
        {
            var v = Posud(Limity(http, url), DateTimeOffset.Now, PrahDen, PrahNoc, PrahTyden);
            if (!v.Cekat) return cekalo;
            cekalo = true;
            var text = Text(v);
            if (text != posledni)
            {
                Console.WriteLine($"[{DateTime.Now:HH:mm:ss}] brzda: {text}");
                stav?.Invoke(text);
                posledni = text;
            }
            var zbyva = v.Do - DateTimeOffset.Now + TimeSpan.FromMinutes(1);
            Thread.Sleep(zbyva < TimeSpan.FromMinutes(5) ? (zbyva > TimeSpan.Zero ? zbyva : TimeSpan.FromSeconds(30)) : TimeSpan.FromMinutes(5));
        }
    }
}
