// Ke každému nálezu doplní návrhy zákonů, které Poslanecká sněmovna právě projednává a které mění předpis s nálezem.
// Zdroj: otevřená data sněmovních tisků (https://www.psp.cz/eknih/cdrom/opendata/tisky.zip), soubory .unl v cp1250.
// Projednávaný = vládní návrh nebo návrh zákona z aktuálního volebního období, jehož stav není KONEC ani Sbírka zákonů.
// Shoda je podle čísla předpisu v úplném názvu tisku, takže říká jen „mění se tento předpis“, ne „opraví se tato chyba“.
using System.Globalization;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace PravoLean;

public static class Snemovna
{
    record Tisk(long Id, int Druh, int Stav, int Cislo, long Obdobi, string Nazev, string UplnyNazev, DateOnly? Predlozeno);

    static IEnumerable<string[]> Unl(string soubor)
    {
        Encoding.RegisterProvider(CodePagesEncodingProvider.Instance);
        foreach (var r in File.ReadLines(soubor, Encoding.GetEncoding(1250))) yield return r.Split('|');
    }

    /// <summary>Aktuální volební období je to, ve kterém byl předložen nejnovější tisk. Data z budoucnosti
    /// (v datech je například „31.03.3021“) se nepočítají.</summary>
    public static long AktualniObdobi(IEnumerable<(long Obdobi, DateOnly? Predlozeno)> tisky, DateOnly dnes) =>
        tisky.Where(t => t.Predlozeno is { } p && p <= dnes).MaxBy(t => t.Predlozeno)!.Obdobi;

    /// <summary>Pořadí volebního období v adresách psp.cz (období 174 od roku 2025 je 10).</summary>
    public static int CisloObdobiProAdresu(long obdobi) => (int)(obdobi - 164);

    /// <summary>Kdo nález řeší: vyhlášená novela ho opravuje (opraveno), Sněmovna projednává návrh, který předpis mění (tisk),
    /// vyhlášená novela ho přehlédla (trva), nebo se neděje nic (nikdo).</summary>
    public static string Reseni(string? opravaVeSbirce, bool maTisk) =>
        opravaVeSbirce is "opraveno" or "zrusi_se" ? "opraveno" : maTisk ? "tisk" : opravaVeSbirce == "trva" ? "trva" : "nikdo";

    /// <summary>Fáze projednávání z pohledu poslance: <c>ceka</c> před druhým čtením, <c>ted</c> ve druhém čtení, kdy jde podat
    /// pozměňovací návrh, <c>po</c> po něm. Garanční výbor (54, 55) jedná o už podaných pozměňovacích návrzích, patří tedy za druhé čtení.
    /// Neznámý stav se počítá jako <c>ceka</c>.</summary>
    public static string Faze(int typStavu) => typStavu switch
    {
        2 or 3 or 4 or 72 => "ted",
        5 or 8 or 12 or 13 or 14 or 21 or 54 or 55 or 63 or 64 or 73 or 74 or 75 or 76 => "po",
        _ => "ceka",
    };

    /// <summary>Z více tisků rozhoduje ten, u kterého jde ještě něco udělat: druhé čtení, pak návrh, který na něj čeká.</summary>
    public static string? NejdulezitejsiFaze(IEnumerable<string?> faze)
    {
        var vse = faze.ToList();
        return new[] { "ted", "ceka", "po" }.FirstOrDefault(vse.Contains);
    }

    /// <summary>Fáze nálezu pro filtr na webu: u nálezu s návrhem ve Sněmovně fáze návrhu, jinak přímo stav řešení.</summary>
    public static string FazeNalezu(string reseni, IEnumerable<string?> fazeTisku) =>
        reseni == "tisk" ? NejdulezitejsiFaze(fazeTisku) ?? "ceka" : reseni;

    /// <summary>Garanční výbor každého tisku (id orgánu): přikázaný má přednost před jen doporučeným, novější před starším.
    /// Sloupce hist_vybory: 1 orgán, 2 druh (1 doporučený, 2 přikázaný garanční, 3 další výbor), 3 řádek historie. Sloupce hist: 0 řádek, 1 tisk.</summary>
    public static Dictionary<long, int> GarancniVybory(IEnumerable<string[]> hist, IEnumerable<string[]> histVybory)
    {
        var tiskPodleRadku = new Dictionary<long, long>();
        foreach (var r in hist) if (r.Length > 1 && long.TryParse(r[0], out var id) && long.TryParse(r[1], out var tisk)) tiskPodleRadku[id] = tisk;
        var nejlepsi = new Dictionary<long, (int Druh, long Radek, int Organ)>();
        foreach (var r in histVybory)
        {
            if (r.Length < 4 || !int.TryParse(r[1], out var organ) || !int.TryParse(r[2], out var druh) || druh is not (1 or 2)
                || !long.TryParse(r[3], out var radek) || !tiskPodleRadku.TryGetValue(radek, out var tisk)) continue;
            if (!nejlepsi.TryGetValue(tisk, out var n) || (druh, radek).CompareTo((n.Druh, n.Radek)) > 0) nejlepsi[tisk] = (druh, radek, organ);
        }
        return nejlepsi.ToDictionary(n => n.Key, n => n.Value.Organ);
    }

    public static int Spust(string slozkaTisku, string nalezySoubor)
    {
        var typStavu = Unl(Path.Combine(slozkaTisku, "typ_stavu.unl")).ToDictionary(r => int.Parse(r[0]), r => r[1]);
        var stavNaTyp = Unl(Path.Combine(slozkaTisku, "stavy.unl")).ToDictionary(r => int.Parse(r[0]), r => int.Parse(r[1]));
        var tisky = Unl(Path.Combine(slozkaTisku, "tisky.unl")).Where(r => r.Length > 16).Select(r => new Tisk(
            long.Parse(r[0]), int.Parse(r[1]), int.TryParse(r[2], out var s) ? s : 0, int.TryParse(r[3], out var c) ? c : 0,
            long.TryParse(r[7], out var o) ? o : 0, r[10], r[15],
            DateOnly.TryParseExact(r[11], "dd.MM.yyyy", CultureInfo.InvariantCulture, DateTimeStyles.None, out var d) ? d : null)).ToList();

        var obdobi = AktualniObdobi(tisky.Select(t => (t.Obdobi, t.Predlozeno)), DateOnly.FromDateTime(DateTime.Today));
        var cisloObdobi = CisloObdobiProAdresu(obdobi);
        int TypStavu(Tisk t) => stavNaTyp.GetValueOrDefault(t.Stav, -1);
        var projednavane = tisky.Where(t => t.Obdobi == obdobi && t.Druh is 1 or 2 && TypStavu(t) is not (6 or 11 or -1)).ToList();

        var podleCitace = new Dictionary<string, List<Tisk>>();
        foreach (var t in projednavane)
            foreach (var cit in Pravidla.CitovanePredpisy(t.UplnyNazev))
                (podleCitace.TryGetValue(cit, out var l) ? l : podleCitace[cit] = []).Add(t);

        // Bez souborů historie (starší rozbalená data) se jen neuvede výbor.
        var histVybory = Path.Combine(slozkaTisku, "hist_vybory.unl");
        var vybory = File.Exists(histVybory) ? GarancniVybory(Unl(Path.Combine(slozkaTisku, "hist.unl")), Unl(histVybory)) : [];

        var doc = JsonNode.Parse(File.ReadAllText(nalezySoubor))!;
        int sTiskem = 0;
        var podleKategorie = new SortedDictionary<string, Dictionary<string, int>>();
        foreach (var n in doc["nalezy"]!.AsArray())
        {
            var citace = n!["zdroj"]?["citace"]?.GetValue<string>();
            var maTisk = citace is not null && podleCitace.ContainsKey(citace);
            var reseni = Reseni(n["oprava_ve_sbirce"]?["stav"]?.GetValue<string>(), maTisk);
            n["reseni"] = reseni;
            n["faze"] = FazeNalezu(reseni, maTisk ? podleCitace[citace!].Select(t => Faze(TypStavu(t))) : []);
            var kat = n["kategorie"]?.GetValue<string>() ?? "";
            var rk = podleKategorie.TryGetValue(kat, out var x) ? x : podleKategorie[kat] = new() { ["opraveno"] = 0, ["tisk"] = 0, ["trva"] = 0, ["nikdo"] = 0 };
            rk[reseni]++;
            if (!maTisk) { n.AsObject().Remove("snemovna"); continue; }
            var l = podleCitace[citace!];
            sTiskem++;
            n["snemovna"] = new JsonArray(l.Select(t => (JsonNode)new JsonObject
            {
                ["tisk"] = t.Cislo,
                ["nazev"] = t.Nazev,
                ["uplny_nazev"] = t.UplnyNazev,
                ["stav"] = typStavu.GetValueOrDefault(TypStavu(t), ""),
                ["faze"] = Faze(TypStavu(t)),
                ["vybor_organ"] = vybory.TryGetValue(t.Id, out var organ) ? organ : null,
                ["predlozeno"] = t.Predlozeno?.ToString("yyyy-MM-dd"),
                ["vladni"] = t.Druh == 1,
                ["url"] = $"https://www.psp.cz/sqw/historie.sqw?o={cisloObdobi}&t={t.Cislo}",
            }).ToArray());
        }
        doc["snemovna_stav"] = new JsonObject
        {
            ["datum_dat"] = File.GetLastWriteTime(Path.Combine(slozkaTisku, "tisky.unl")).ToString("yyyy-MM-dd"),
            ["projednavanych_navrhu"] = projednavane.Count,
            ["menenych_predpisu"] = podleCitace.Count,
            ["nalezu_s_navrhem"] = sTiskem,
            ["volebni_obdobi"] = cisloObdobi,
            ["reseni"] = new JsonObject(new[] { "opraveno", "tisk", "trva", "nikdo" }.Select(k => KeyValuePair.Create(k, (JsonNode?)podleKategorie.Values.Sum(v => v[k])))),
            ["reseni_podle_kategorie"] = new JsonObject(podleKategorie.Select(kv => KeyValuePair.Create(kv.Key, (JsonNode?)new JsonObject(kv.Value.Select(v => KeyValuePair.Create(v.Key, (JsonNode?)v.Value)))))),
        };
        File.WriteAllText(nalezySoubor, doc.ToJsonString(new JsonSerializerOptions { WriteIndented = true, Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
        Console.WriteLine($"Sněmovna ({cisloObdobi}. volební období): {projednavane.Count} projednávaných návrhů zákonů mění {podleCitace.Count} předpisů, nálezů v předpisech s návrhem: {sTiskem}");
        Console.WriteLine($"Řešení nálezů: opraveno ve Sbírce {podleKategorie.Values.Sum(v => v["opraveno"])}, tisk ve Sněmovně {podleKategorie.Values.Sum(v => v["tisk"])}, novela chybu přehlédla {podleKategorie.Values.Sum(v => v["trva"])}, nikdo {podleKategorie.Values.Sum(v => v["nikdo"])}");
        return 0;
    }
}
