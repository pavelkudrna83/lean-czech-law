using System.Text.RegularExpressions;

namespace PravoLean;

/// <summary>
/// Kontrola popisu předpisu ve FlowBizSpec (github.com/pavelkudrna83/flowbizspec): syntaxe podle
/// oddílu 6 specifikace, odkazy ustanoveni.. na kotvy skutečného znění a soulad step.. s definicemi v Lean.
/// </summary>
public static partial class Flowbiz
{
    [GeneratedRegex(@"(?<![\p{L}\p{N}.\-])([a-z][a-z0-9]*(?:[.\-][a-z0-9]+)*)\.\.([a-z0-9]+(?:[.\-]?[a-zA-Z0-9]+)*)(?![\p{L}\p{N}])")]
    private static partial Regex TagRe();

    static readonly string[] Klicova =
    [
        "STARTS WHEN", "ELSE IF", "FOR EACH", "IN PARALLEL", "WAIT UNTIL", "ON TIMEOUT", "ON FAILURE", "RUN FLOW",
        "FLOW", "IF", "ELSE", "WHILE", "REPEAT", "UNTIL", "BRANCH", "WAIT", "TRY", "FINISH", "FAIL",
    ];

    [GeneratedRegex(@"^[A-Z]{2,}(?=\s|$)")]
    private static partial Regex VelkeSlovoRe();

    /// <summary>Značky klíč..hodnota v řádku. Hodnota kroku smí mít velká písmena jména definice v Lean.</summary>
    public static IEnumerable<(string Klic, string Hodnota)> Tagy(string radek) =>
        TagRe().Matches(radek).Select(m => (m.Groups[1].Value, m.Groups[2].Value));

    /// <summary>Kotva e-Sbírky (par_40-odst_1-pism_c) jako hodnota značky (par40-odst1-pismc).</summary>
    public static string Ustanoveni(string kotva) => kotva.Replace("_", "");

    static string? KlicoveSlovo(string obsah) =>
        Klicova.FirstOrDefault(k => obsah == k || obsah.StartsWith(k + " ", StringComparison.Ordinal));

    [GeneratedRegex(@"^(?:private\s+|protected\s+)?def\s+([A-Za-z_][A-Za-z0-9_]*)", RegexOptions.Multiline)]
    private static partial Regex DefRe();

    /// <summary>Jména definic v jmenném prostoru Kroky souboru Lean, tedy kroky, na které smí odkazovat step...</summary>
    public static List<string> LeanKroky(string lean)
    {
        var zacatek = lean.IndexOf("namespace Kroky", StringComparison.Ordinal);
        var konec = lean.IndexOf("end Kroky", StringComparison.Ordinal);
        if (zacatek < 0 || konec < zacatek) return [];
        return [.. DefRe().Matches(lean[zacatek..konec]).Select(m => m.Groups[1].Value)];
    }

    /// <summary>Příkaz flowbiz: popis, text předpisu z příkazu text a soubor s kroky v Lean.</summary>
    public static int Spust(string popis, string text, string lean)
    {
        var kotvy = File.ReadLines(text).Select(r => r.Split('\t')[0]).ToHashSet();
        var chyby = Kontrola(File.ReadAllText(popis), kotvy, LeanKroky(File.ReadAllText(lean)));
        foreach (var c in chyby) Console.WriteLine($"{Path.GetFileName(popis)}:{c}");
        Console.WriteLine(chyby.Count == 0 ? "Popis sedí na text předpisu i na Lean." : $"Chyb: {chyby.Count}");
        return chyby.Count == 0 ? 0 : 1;
    }

    static readonly HashSet<string> BezUstanoveni = ["FINISH", "ELSE", "ON TIMEOUT", "ON FAILURE", "TRY", "IN PARALLEL"];

    public static List<string> Kontrola(string popis, ISet<string> kotvy, IEnumerable<string> leanKroky)
    {
        var chyby = new List<string>();
        var platne = kotvy.Select(Ustanoveni).ToHashSet();
        var lean = leanKroky.ToHashSet();
        var pouzite = new HashSet<string>();
        var bloky = new List<(int Uroven, string Slovo, string? Ustanoveni)>();
        var posledni = new Dictionary<int, string?>();
        var radky = popis.Replace("\r", "").Split('\n');
        for (var i = 0; i < radky.Length; i++)
        {
            var r = radky[i];
            var c = i + 1;
            if (r.Trim().Length == 0) continue;
            var odsazeni = r[..(r.Length - r.TrimStart().Length)];
            if (odsazeni.Contains('\t')) { chyby.Add($"{c}: odsazení tabulátorem"); continue; }
            if (odsazeni.Length % 2 != 0) { chyby.Add($"{c}: odsazení není násobek dvou mezer"); continue; }
            var obsah = r.Trim();
            if (obsah.StartsWith("//")) continue;
            var uroven = odsazeni.Length / 2;

            while (bloky.Count > 0 && bloky[^1].Uroven >= uroven) bloky.RemoveAt(bloky.Count - 1);
            foreach (var k in posledni.Keys.Where(k => k > uroven).ToList()) posledni.Remove(k);

            var slovo = KlicoveSlovo(obsah);
            if (slovo is null && VelkeSlovoRe().Match(obsah) is { Success: true } m)
                chyby.Add($"{c}: neznámé klíčové slovo {m.Value}");

            posledni.TryGetValue(uroven, out var predchozi);
            var chybi = slovo switch
            {
                "ELSE" or "ELSE IF" when predchozi is not ("IF" or "ELSE IF") => "IF",
                "ON TIMEOUT" when predchozi is not "WAIT UNTIL" => "WAIT UNTIL",
                "ON FAILURE" when predchozi is not "TRY" => "TRY",
                "UNTIL" when predchozi is not "REPEAT" => "REPEAT",
                _ => null,
            };
            if (chybi is not null) chyby.Add($"{c}: {slovo} bez {chybi}");
            if (slovo == "BRANCH" && !bloky.Any(b => b.Slovo == "IN PARALLEL")) chyby.Add($"{c}: BRANCH mimo IN PARALLEL");
            posledni[uroven] = slovo;

            string? vlastni = null;
            foreach (var (klic, hodnota) in Tagy(obsah))
            {
                if (klic == "ustanoveni")
                {
                    vlastni = hodnota;
                    if (!platne.Contains(hodnota)) chyby.Add($"{c}: ustanoveni..{hodnota} v předpisu není");
                }
                else if (klic == "step")
                {
                    pouzite.Add(hodnota);
                    if (!lean.Contains(hodnota)) chyby.Add($"{c}: step..{hodnota} není definováno v Lean");
                }
            }
            var zdedene = vlastni ?? bloky.Select(b => b.Ustanoveni).LastOrDefault(u => u is not null);
            if (zdedene is null && (slovo is null || !BezUstanoveni.Contains(slovo)))
                chyby.Add($"{c}: řádek bez ustanoveni.. (ani zděděného)");
            if (slovo is not null && slovo is not ("FINISH" or "FAIL")) bloky.Add((uroven, slovo, zdedene));
        }
        foreach (var k in lean.Where(k => !pouzite.Contains(k)).Order(StringComparer.Ordinal))
            chyby.Add($"v Lean chybí popis kroku {k}");
        return chyby;
    }
}
