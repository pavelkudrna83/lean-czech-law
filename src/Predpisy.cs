// Seznam předpisů k převodu (formalizace/predpisy.json) upravuje víc procesů najednou: souběžné převody zapisují časy,
// kontrola nálezů na pozadí čas dokončení a fronta přidává další zákony. Každá úprava proto běží pod zámkem a nad čerstvě
// načteným souborem, aby žádný zápis nepřepsal cizí změnu.
using System.Text.Encodings.Web;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace PravoLean;

public static class Predpisy
{
    static readonly JsonSerializerOptions Zapis = new() { WriteIndented = true, Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping };

    /// <summary>
    /// Pod výhradním zámkem (soubor predpisy.json.zamek) načte seznam ve složce <paramref name="koren"/>, provede úpravu a
    /// zapíše ho přes dočasný soubor, takže ho živý stav webu nikdy nečte napůl hotový. Bez souboru nedělá nic.
    /// Zámek drží operační systém a uvolní se i při pádu procesu.
    /// </summary>
    public static void Uprav(string koren, Action<JsonArray> uprava)
    {
        var soubor = Path.Combine(koren, "predpisy.json");
        using var zamek = Zamkni(soubor + ".zamek");
        if (!File.Exists(soubor) || JsonNode.Parse(File.ReadAllText(soubor)) is not JsonArray predpisy) return;
        var puvodni = File.ReadAllText(soubor);
        uprava(predpisy);
        var novy = predpisy.ToJsonString(Zapis) + "\n";
        if (novy == puvodni) return;
        var docasny = $"{soubor}.{Environment.ProcessId}.{Environment.CurrentManagedThreadId}.novy";
        File.WriteAllText(docasny, novy);
        File.Move(docasny, soubor, overwrite: true);
    }

    static FileStream Zamkni(string cesta)
    {
        for (var pokus = 0; ; pokus++)
        {
            try { return new FileStream(cesta, FileMode.OpenOrCreate, FileAccess.ReadWrite, FileShare.None); }
            catch (IOException) when (pokus < 600) { Thread.Sleep(50 + Random.Shared.Next(50)); }
        }
    }
}
