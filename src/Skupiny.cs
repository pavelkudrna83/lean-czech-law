// Rozdělení nálezů do skupin, které se v souhrnu počítají zvlášť. Hlavní číslo jsou jen dnešní chyby, které opraví novela.
using System.Text.Json.Nodes;

namespace PravoLean;

public static class Skupiny
{
    /// <summary>Chyba, která ve Sbírce trvá dnes.</summary>
    public const string Dnes = "dnes";
    /// <summary>Oprava nebo zrušení předpisu s chybou už vyšly ve Sbírce.</summary>
    public const string Opraveno = "opraveno";
    /// <summary>Odkazovaný předpis dnes platí, ale jeho zrušení je schválené.</summary>
    public const string Brzy = "brzy";
    /// <summary>Platný předpis posílá čtenáře do zrušeného předpisu záměrně.</summary>
    public const string Zamerne = "zamerne";
    /// <summary>Překlep v dokumentu, který se nenovelizuje (sdělení, oznámení).</summary>
    public const string MimoNovelu = "mimo_novelu";
    /// <summary>Podle posudku chyba nevzniká (přechodný stav), v seznamech není.</summary>
    public const string Vyrazeno = "vyrazeno";

    static string S(JsonNode? n) => n is JsonValue v && v.TryGetValue<string>(out var s) ? s : "";

    static bool OdkazNaZrusene(JsonNode n) => S(n["kategorie"]) is "odkaz_na_zruseny_predpis" or "odkaz_na_zruseny_paragraf";

    static bool TextovaChyba(JsonNode n) => S(n["kategorie"]) is "zdvojene_slovo" or "nemozne_datum";

    static bool PosouzenoJakoZamer(JsonNode n) => S(n["overeni"]?["verdikt"]) == "zamerne" || S(n["rozbor"]?["verdikt"]) == "zamerny_odkaz";

    /// <summary>Místo odkazu: ustanovení zdroje a předpis, na který míří. V příloze bez kotvy rozlišuje místa text.</summary>
    public static string Misto(JsonNode n)
    {
        var kotva = S(n["zdroj"]?["kotva"]);
        return string.Join("|", S(n["zdroj"]?["citace"]), kotva.Length > 0 ? kotva : S(n["zdroj"]?["text"]), S(n["cil"]?["citace"]));
    }

    /// <summary>Místa, kde aspoň jeden odkaz na zrušený předpis posudek označil za záměrný. Jedna věta obvykle dá odkaz na celý předpis
    /// i na jeho paragraf, a oba patří do stejné skupiny.</summary>
    public static HashSet<string> ZamernaMista(IEnumerable<JsonNode> nalezy) =>
        nalezy.Where(n => OdkazNaZrusene(n) && PosouzenoJakoZamer(n)).Select(Misto).ToHashSet();

    /// <summary>Skupina nálezu ke dni kontroly.</summary>
    public static string Urci(JsonNode n, string reseni, DateOnly den, HashSet<string> zamernaMista)
    {
        var prechodny = n["dopad"]?["prechodny_stav"]?.GetValue<bool>() == true || S(n["rozbor"]?["verdikt"]) == "prechodny_stav";
        if (TextovaChyba(n))
            return reseni == "opraveno" ? Opraveno : Pravidla.MeniSeNovelami(S(n["zdroj"]?["druh"])) ? Dnes : MimoNovelu;
        if (OdkazNaZrusene(n))
            return prechodny ? Vyrazeno : reseni == "opraveno" ? Opraveno : zamernaMista.Contains(Misto(n)) ? Zamerne : Dnes;
        if (prechodny || PosouzenoJakoZamer(n)) return Vyrazeno;
        if (reseni == "opraveno") return Opraveno;
        return DateOnly.TryParse(S(n["zruseno"]?["kdy"]), out var kdy) && kdy > den ? Brzy : Dnes;
    }
}
