using System.Security.Cryptography;
using System.Text.Json.Nodes;

namespace PravoLean;

/// <summary>Hlídá, že převod předpisu vznikl z textu, který je dnes účinný. Bez toho jeho nálezy na web nesmí.</summary>
public static class DnesniZneni
{
    const string SouborZneni = "zneni.json";
    public const string SouborPlatnosti = "platnost.json";

    /// <summary>Otisk textu předpisu. Nesou ho i převedené kusy a verdikty, aby bylo jasné, ze kterého textu vznikly.</summary>
    public static string Otisk(string soubor) => Convert.ToHexString(SHA256.HashData(File.ReadAllBytes(soubor)));

    /// <summary>Zapíše vedle textu, ze kterého znění e-Sbírky je.</summary>
    public static void Zapis(string text, string citace, long dokument, string den) =>
        File.WriteAllText(Path.Combine(Path.GetDirectoryName(Path.GetFullPath(text))!, SouborZneni),
            new JsonObject { ["predpis"] = citace, ["dokument"] = dokument, ["ke_dni"] = den, ["otisk"] = Otisk(text) }.ToJsonString());

    /// <summary>Znění, ze kterého je text ve složce předpisu. Null, když není zapsané nebo se text od vypsání změnil.</summary>
    public static long? DokumentTextu(string slozka)
    {
        var (zneni, text) = (Path.Combine(slozka, SouborZneni), Path.Combine(slozka, "text.tsv"));
        if (!File.Exists(zneni) || !File.Exists(text)) return null;
        var z = JsonNode.Parse(File.ReadAllText(zneni))!;
        return z["otisk"]?.GetValue<string>() == Otisk(text) ? z["dokument"]?.GetValue<long>() : null;
    }

    /// <summary>Smí převod na web? Jen když platnost je ověřená k témuž dni a převod i text jsou přesně ze znění, které je ten den účinné.</summary>
    public static bool Plati(string koren, string slozka, string citace, string? otiskPrevodu, string den)
    {
        var soubor = Path.Combine(koren, SouborPlatnosti);
        if (!File.Exists(soubor) || DokumentTextu(slozka) is not { } dokument || otiskPrevodu != Otisk(Path.Combine(slozka, "text.tsv"))) return false;
        var platnost = JsonNode.Parse(File.ReadAllText(soubor))!;
        return platnost["den"]?.GetValue<string>() == den && platnost["predpisy"]?[citace]?.GetValue<long>() == dokument;
    }
}
