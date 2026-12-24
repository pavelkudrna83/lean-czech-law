using System.Text.Json;
using System.Text.Json.Nodes;

namespace PravoLean;

/// <summary>
/// Rozhovor s modelem o jednom kusu: zadání a po něm pokyny k opravě ve stejném sezení. ClaudePool sezení zavře, když je
/// několik minut bez práce, třeba při čekání na kvótu nebo na překlad Lean. Nové sezení nezná nic, proto dostane pokyn
/// vždy se zadáním a s posledním převodem.
/// </summary>
public sealed class Rozhovor(HttpClient http, string url, string jmeno, string zadani, string model, Action? pockej = null, bool bezNastroju = false)
{
    readonly Llm.Preruseni _preruseni = new();
    string? _sezeni;
    string? _posledniPrevod;

    /// <summary>Pošle zadání (bez pokynu) nebo pokyn k opravě a vrátí odpověď. Přerušený dotaz zopakuje.</summary>
    public Llm.Odpoved Zeptej(string? pokyn = null)
    {
        while (true)
        {
            pockej?.Invoke();
            var navazuje = pokyn is not null && Zije();
            if (pokyn is not null && !navazuje) Console.WriteLine($"[{DateTime.Now:HH:mm:ss}] sezení mezitím skončilo, pokyn jde s celým zadáním");
            var odp = Llm.Zeptej(http, url, jmeno, navazuje ? pokyn! : Cely(pokyn), model, bezNastroju);
            if (_preruseni.Zopakovat(odp.Status)) { _sezeni = null; continue; }
            if (odp.Status != 200) return odp;
            // Sezení mohlo skončit i mezi kontrolou a dotazem, pak pokyn dostalo nové, které zadání nezná.
            if (navazuje && odp.Sezeni != _sezeni) { _sezeni = null; continue; }
            _sezeni = odp.Sezeni;
            if (Formalizace.ParseOdpoved(odp.Text) is not null) _posledniPrevod = odp.Text;
            return odp;
        }
    }

    string Cely(string? pokyn) => pokyn is null || _posledniPrevod is null ? zadani
        : $"{zadani}\n\nNa toto zadání jsi už odpověděl tímto převodem:\n{_posledniPrevod}\n\n{pokyn}";

    /// <summary>Jestli sezení, které zná zadání, pořád běží. Claude Code dobrovolníka rozhovor obnoví sám.</summary>
    bool Zije()
    {
        if (Llm.PresClaudeCode) return true;
        if (_sezeni is null) return false;
        try
        {
            var zive = JsonNode.Parse(http.GetStringAsync(url + "/sessions").Result)?["live"] as JsonArray;
            return zive?.Any(s => s?["name"]?.GetValue<string>() == jmeno && s["sessionId"]?.GetValue<string>() == _sezeni) == true;
        }
        catch (Exception e) when (e is AggregateException or JsonException) { return false; }
    }
}
