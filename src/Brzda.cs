using System.Text.Json.Nodes;

namespace PravoLean;

/// <summary>
/// Brzda kvóty Claude pro práci přes ClaudePool. Před každým dotazem se podívá na GET /limits (okno pěti hodin a týdenní
/// okno, jak je naposledy hlásilo CLI) a když je okno nad prahem, počká na jeho obnovení. Přes den (7 až 23 h) smí
/// pětihodinové okno do 80 %, v noci do 95 %, týdenní vždy do 80 %. Limit, který ClaudePool nezná
/// nebo neodpovídá, převod zastaví. Po restartu ho ClaudePool zná až po prvním dotazu, proto mu brzda jeden malý pošle.
/// PRAVO_BRZDA=0 brzdu vypne. Prahy jdou přepsat proměnnými BRZDA_DEN, BRZDA_NOC a BRZDA_TYDEN (podíl 0 až 1).
/// </summary>
public static class Brzda
{
    public sealed record Verdikt(bool Cekat, DateTimeOffset Do, string Duvod, bool Neznamy = false);

    /// <summary>Po jaké době se neznámý limit zkouší zjistit znovu.</summary>
    static readonly TimeSpan ZnovuNeznamy = TimeSpan.FromMinutes(5);

    static double Prah(string promenna, double vychozi) =>
        double.TryParse(Environment.GetEnvironmentVariable(promenna), System.Globalization.CultureInfo.InvariantCulture, out var p) ? p : vychozi;

    public static double PrahDen => Prah("BRZDA_DEN", 0.80);
    public static double PrahNoc => Prah("BRZDA_NOC", 0.95);
    public static double PrahTyden => Prah("BRZDA_TYDEN", 0.80);

    /// <summary>Den je od 7 do 23 hodin místního času, tehdy kvótu potřebuje Pavel.</summary>
    public static bool JeDen(DateTimeOffset ted) => ted.Hour is >= 7 and < 23;

    /// <summary>Rozhodne z odpovědi /limits, jestli čekat a do kdy. Okno, jehož obnovení už proběhlo, nebrzdí, chybějící údaje ano.</summary>
    public static Verdikt Posud(JsonNode? limity, DateTimeOffset ted, double prahDen, double prahNoc, double prahTyden)
    {
        var prah5h = JeDen(ted) ? prahDen : prahNoc;
        var okna = limity?["fiveHour"] is JsonObject || limity?["sevenDay"] is JsonObject;
        var souhrn = !okna && limity?["utilization"]?.GetValue<double>() > 0;
        if (limity?["hasData"]?.GetValue<bool>() != true || !(okna || souhrn))
            return new Verdikt(true, ted + ZnovuNeznamy, "ClaudePool nehlásí stav limitu Claude", Neznamy: true);
        Verdikt? nejdele = null;
        void Okno(string jmeno, double prah, string popis)
        {
            if (limity[jmeno] is JsonObject o) Udaj(o, prah, popis);
        }
        void Udaj(JsonNode o, double prah, string popis)
        {
            var vyuziti = o["utilization"]?.GetValue<double>() ?? 0;
            var obnova = DateTimeOffset.FromUnixTimeSeconds(o["resetsAt"]?.GetValue<long>() ?? 0);
            if (vyuziti < prah || obnova <= ted) return;
            if (nejdele is null || obnova > nejdele.Do)
                nejdele = new Verdikt(true, obnova, $"{popis} {Math.Round(vyuziti * 100)} %, práh {Math.Round(prah * 100)} %");
        }
        Okno("fiveHour", prah5h, "okno 5 h");
        Okno("sevenDay", prahTyden, "týdenní okno");
        if (souhrn) Udaj(limity, Math.Min(prah5h, prahTyden), "limit Claude");
        return nejdele ?? new Verdikt(false, ted, "");
    }

    /// <summary>Text stavu pro průběh a živou stránku.</summary>
    public static string Text(Verdikt v) => v.Neznamy ? $"čeká, {v.Duvod}" :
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
            Console.WriteLine($"[{DateTime.Now:HH:mm:ss}] brzda: /limits neodpovídá ({e.GetType().Name}), čekám");
            return null;
        }
    }

    /// <summary>Pošle nejmenší možný dotaz, protože limit se ClaudePool dozví jen z odpovědi Claude. Neúspěch nevadí, limit zůstane neznámý.</summary>
    static void Zeptej(HttpClient http, string url)
    {
        var jmeno = $"pravo-brzda-{Environment.ProcessId}";
        Console.WriteLine($"[{DateTime.Now:HH:mm:ss}] brzda: ClaudePool limit nezná, ptám se malým dotazem");
        try
        {
            using var cts = new CancellationTokenSource(TimeSpan.FromMinutes(2));
            var telo = Llm.TeloDotazu(jmeno, "Odpověz jen: ok", "haiku", bezNastroju: true, cwd: null, Misto.Tmp).ToJsonString();
            using var odp = http.PostAsync(url + "/query", new StringContent(telo, System.Text.Encoding.UTF8, "application/json"), cts.Token).Result;
        }
        catch (AggregateException e) { Console.WriteLine($"[{DateTime.Now:HH:mm:ss}] brzda: dotaz na limit selhal ({e.GetBaseException().GetType().Name})"); }
        Llm.Konec(http, url, jmeno);
    }

    /// <summary>
    /// Počká, dokud chybí místo na disku (<see cref="Misto"/>) nebo je kvóta nad prahem či neznámá. Na kvótu se ptá každých pět minut, protože okna mohou hlásit i jiné dotazy do ClaudePoolu.
    /// Když má kvóta místo, ustoupí ještě přihlášené vývojové úloze (<see cref="Prednost"/>).
    /// Stav hlásí přes <paramref name="stav"/> při každé změně textu. Vrací, jestli se čekalo.
    /// </summary>
    public static bool Pockej(HttpClient http, string url, Action<string>? stav = null, TimeSpan? rozestup = null)
    {
        if (Environment.GetEnvironmentVariable("PRAVO_BRZDA") == "0" || Llm.PresClaudeCode) return false;
        var cekalo = false;
        string? posledni = null;
        while (true)
        {
            if (Misto.Chybi() is { } chybi)
            {
                cekalo = true;
                var duvod = $"čeká na místo na disku ({chybi})";
                if (duvod != posledni)
                {
                    Console.WriteLine($"[{DateTime.Now:HH:mm:ss}] brzda: {duvod}");
                    stav?.Invoke(duvod);
                    posledni = duvod;
                }
                Thread.Sleep(rozestup ?? TimeSpan.FromMinutes(1));
                continue;
            }
            var limity = Limity(http, url);
            var v = Posud(limity, DateTimeOffset.Now, PrahDen, PrahNoc, PrahTyden);
            if (v.Neznamy && limity is not null)
            {
                Zeptej(http, url);
                v = Posud(Limity(http, url), DateTimeOffset.Now, PrahDen, PrahNoc, PrahTyden);
            }
            DateTimeOffset? ustupujeDo = null;
            if (Prednost.Vyvoj)
            {
                // Úloha čekající na kvótu přednost nedrží, aby po obnovení nezdržovala ostatní déle, než pracuje.
                if (v.Cekat) Prednost.Odhlas(Prednost.Slozka); else Prednost.Prihlas(Prednost.Slozka);
            }
            else if (!v.Cekat) ustupujeDo = Prednost.Do(Prednost.Slozka, DateTimeOffset.Now);
            if (!v.Cekat && ustupujeDo is null) return cekalo;
            cekalo = true;
            var text = ustupujeDo is { } konec ? $"ustupuje vývojové úloze, nejdéle do {konec.ToLocalTime():HH:mm}" : Text(v);
            if (text != posledni)
            {
                Console.WriteLine($"[{DateTime.Now:HH:mm:ss}] brzda: {text}");
                stav?.Invoke(text);
                posledni = text;
            }
            if (ustupujeDo is not null) { Thread.Sleep(rozestup ?? TimeSpan.FromSeconds(30)); continue; }
            if (v.Neznamy) { Thread.Sleep(rozestup ?? ZnovuNeznamy); continue; }
            var zbyva = v.Do - DateTimeOffset.Now + TimeSpan.FromMinutes(1);
            Thread.Sleep(zbyva < TimeSpan.FromMinutes(5) ? (zbyva > TimeSpan.Zero ? zbyva : TimeSpan.FromSeconds(30)) : TimeSpan.FromMinutes(5));
        }
    }
}

/// <summary>
/// Přednost vývojových úloh před ostrými převody. Úloha spuštěná s PRAVO_PREDNOST=1 se při prvním dotazu přihlásí souborem
/// se svým PID a ostatní převody před dalším dotazem počkají, dokud běží, nejdéle dvě hodiny. Rozdělaný dotaz se nepřerušuje.
/// Kvótu přednost nezvyšuje, prahy brzdy platí pro všechny. Soubory jsou v BRZDA_PREDNOST, výchozí ~/.local/state/pravo-lean/prednost.
/// </summary>
public static class Prednost
{
    public static readonly TimeSpan Nejdele = TimeSpan.FromHours(2);

    public static bool Vyvoj => Environment.GetEnvironmentVariable("PRAVO_PREDNOST") == "1";

    public static string Slozka => Environment.GetEnvironmentVariable("BRZDA_PREDNOST") is { Length: > 0 } s ? s
        : Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), ".local", "state", "pravo-lean", "prednost");

    static string Soubor(string slozka) => Path.Combine(slozka, Environment.ProcessId.ToString());

    /// <summary>Přihlásí tento proces. Opakované přihlášení čas nemění, aby dvě hodiny běžely od začátku.</summary>
    public static void Prihlas(string slozka)
    {
        Directory.CreateDirectory(slozka);
        if (!File.Exists(Soubor(slozka))) File.WriteAllText(Soubor(slozka), "");
    }

    public static void Odhlas(string slozka)
    {
        if (File.Exists(Soubor(slozka))) File.Delete(Soubor(slozka));
    }

    /// <summary>Do kdy nejdéle se ustupuje živé vývojové úloze, null když žádná není.</summary>
    public static DateTimeOffset? Do(string slozka, DateTimeOffset ted)
    {
        if (!Directory.Exists(slozka)) return null;
        DateTimeOffset? nejdele = null;
        foreach (var soubor in Directory.GetFiles(slozka))
        {
            if (!int.TryParse(Path.GetFileName(soubor), out var pid) || !Bezi(pid)) continue;
            var konec = new DateTimeOffset(File.GetLastWriteTimeUtc(soubor), TimeSpan.Zero) + Nejdele;
            if (konec > ted && (nejdele is null || konec > nejdele)) nejdele = konec;
        }
        return nejdele;
    }

    static bool Bezi(int pid)
    {
        try { using var p = System.Diagnostics.Process.GetProcessById(pid); return !p.HasExited; }
        catch (ArgumentException) { return false; }
        catch (InvalidOperationException) { return false; }
    }
}
