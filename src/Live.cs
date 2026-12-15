// Veřejný stav práce pro živou stránku webu (/failing-state/law/live): soubor formalizace/pravo-live.json.
// Obsahuje jen stavy kroků a čísla. Texty nálezů, chyby z běhu, cesty ani jména nástrojů do něj nejdou.
using System.Text.Json.Nodes;

namespace PravoLean;

public static class Live
{
    /// <summary>Jeden kus předpisu pro tabulku kusů. Stav je hotovo, probiha nebo ceka.</summary>
    public sealed record KusLive(string Kus, string Paragrafy, string Stav, int Pravidel, int Scenaru, int Nalezu, int Potvrzeno);

    /// <summary>Stav kusu z průběhu formalizace převedený na veřejný. Kus s chybami se zkusí znovu, proto čeká.</summary>
    public static string StavKusu(string stav) => stav switch
    {
        "prijato" => "hotovo",
        "bezi" => "probiha",
        _ => "ceka",
    };

    static JsonObject Krok(string text, string stav, string? detail = null)
    {
        var k = new JsonObject { ["text"] = text, ["stav"] = stav };
        if (detail is not null) k["detail"] = detail;
        return k;
    }

    static string Souhrnny(IEnumerable<string> stavy)
    {
        var s = stavy.ToList();
        if (s.All(x => x == "hotovo")) return "hotovo";
        if (s.All(x => x == "ceka")) return "ceka";
        return "probiha";
    }

    /// <summary>
    /// Předpis s kroky práce a tabulkou kusů. Pilot (ručně formalizovaná ustanovení) se počítá do čísel a má vlastní krok,
    /// mezi kusy není. Ruční revize a zveřejnění jsou ruční stavy z formalizace/predpisy.json.
    /// </summary>
    public static JsonObject Predpis(JsonNode meta, IReadOnlyList<KusLive> kusy, KusLive? pilot, int ustanoveni, int zkontrolovano)
    {
        var vse = pilot is null ? kusy : [pilot, .. kusy];
        int nalezu = vse.Sum(k => k.Nalezu), potvrzeno = vse.Sum(k => k.Potvrzeno);
        var hotovych = kusy.Count(k => k.Stav == "hotovo");
        var prepis = hotovych == kusy.Count && kusy.Count > 0 ? "hotovo" : hotovych > 0 || kusy.Any(k => k.Stav == "probiha") ? "probiha" : "ceka";
        var kontrola = zkontrolovano == 0 ? "ceka" : zkontrolovano >= nalezu && prepis == "hotovo" ? "hotovo" : "probiha";
        string M(string pole, string vychozi) => meta[pole]?.GetValue<string>() ?? vychozi;

        var kroky = new JsonArray { Krok("Text předpisu z e-Sbírky", "hotovo", $"{ustanoveni} ustanovení, znění k {Datum(M("zneni_k", ""))}") };
        if (pilot is not null)
            kroky.Add(Krok($"Pilot ručně a s revizí: {pilot.Paragrafy}", "hotovo", $"{pilot.Pravidel} pravidel, {pilot.Scenaru} příběhů"));
        kroky.Add(Krok("Přepis po kusech do FlowBizSpec a Lean 4", prepis, $"{hotovych} z {kusy.Count} kusů"));
        kroky.Add(Krok("Brána: popis sedí na zákon, Lean se postaví, žádné sorry ani axiomy", prepis));
        kroky.Add(Krok("Kontrola nálezů druhým modelem", kontrola, kontrola == "ceka" ? null : $"potvrzeno {potvrzeno} z {zkontrolovano}"));
        kroky.Add(Krok("Ruční revize nálezů", M("revize", "ceka"), meta["revize_detail"]?.GetValue<string>()));
        kroky.Add(Krok("Zveřejnění na webu", M("zverejneni", "ceka"), meta["zverejneni_detail"]?.GetValue<string>()));

        var predpis = M("predpis", "");
        return new JsonObject
        {
            ["predpis"] = predpis,
            ["nazev"] = M("nazev", predpis),
            ["url"] = predpis.Split(' ')[0].Split('/') is [var c, var r] ? $"https://e-sbirka.gov.cz/sb/{r}/{c}" : "https://e-sbirka.gov.cz",
            ["stav"] = Souhrnny(kroky.Select(k => k!["stav"]!.GetValue<string>())),
            ["pravidel"] = vse.Sum(k => k.Pravidel),
            ["scenaru"] = vse.Sum(k => k.Scenaru),
            ["nalezu"] = nalezu,
            ["potvrzeno"] = potvrzeno,
            ["kroky"] = kroky,
            ["kusy"] = new JsonArray([.. kusy.Select(k => (JsonNode)new JsonObject
            {
                ["kus"] = k.Kus, ["paragrafy"] = k.Paragrafy, ["stav"] = k.Stav, ["pravidel"] = k.Pravidel,
                ["scenaru"] = k.Scenaru, ["nalezu"] = k.Nalezu, ["potvrzeno"] = k.Potvrzeno,
            })]),
        };
    }

    static string Datum(string iso) => DateOnly.TryParse(iso, out var d) ? $"{d.Day}. {d.Month}. {d.Year}" : iso;

    /// <summary>Co právě běží, čitelně. Ruční přegenerování stránky není práce, vrací null.</summary>
    public static string? Prave(string prave, string nazevPredpisu)
    {
        const string prefix = "formalizuje se kus ";
        if (!prave.StartsWith(prefix, StringComparison.Ordinal)) return null;
        var zbytek = prave[prefix.Length..];
        var dvojtecka = zbytek.IndexOf(": ", StringComparison.Ordinal);
        return dvojtecka < 0
            ? $"{nazevPredpisu}, přepis do Lean 4: kus {zbytek}"
            : $"{nazevPredpisu}, přepis do Lean 4: kus {zbytek[..dvojtecka]} ({zbytek[(dvojtecka + 2)..]})";
    }

    /// <summary>
    /// Celý veřejný stav: akce napříč právem, vrstvy práva s předpisy v práci a souhrnná čísla. Předpis patří do vrstvy
    /// podle pomocného pole <c>vrstva</c>, které se ven nepíše. Když nic neběží, „právě“ je první rozdělaný krok.
    /// </summary>
    public static JsonObject Sestav(JsonNode? napric, JsonNode? vrstvy, IReadOnlyList<JsonObject> predpisy, string? prave, DateTimeOffset cas)
    {
        var podleVrstvy = predpisy.ToLookup(p => p["vrstva"]?.GetValue<string>() ?? "");
        var skupiny = new JsonArray();
        foreach (var g in vrstvy?["skupiny"]?.AsArray() ?? [])
        {
            var vs = new JsonArray();
            foreach (var v in g!["vrstvy"]!.AsArray())
            {
                var kopie = v!.DeepClone().AsObject();
                kopie["predpisy"] = new JsonArray([.. podleVrstvy[v["nazev"]!.GetValue<string>()].Select(BezVrstvy)]);
                vs.Add(kopie);
            }
            skupiny.Add(new JsonObject { ["nazev"] = g["nazev"]!.DeepClone(), ["vrstvy"] = vs });
        }

        if (prave is null)
        {
            var rozdelany = predpisy.SelectMany(p => p["kroky"]!.AsArray().Select(k => (p, k: k!)))
                .OrderBy(x => x.k["stav"]!.GetValue<string>() == "probiha" ? 0 : 1)
                .FirstOrDefault(x => x.k["stav"]!.GetValue<string>() != "hotovo");
            if (rozdelany.p is not null) prave = $"{rozdelany.p["nazev"]}: {rozdelany.k["text"]}";
        }

        int Soucet(string pole) => predpisy.Sum(p => p[pole]!.GetValue<int>());
        return new JsonObject
        {
            ["cas"] = cas.ToString("yyyy-MM-dd'T'HH:mm:sszzz"),
            ["prave"] = prave,
            ["cisla"] = new JsonObject
            {
                ["predpisu"] = predpisy.Count(p => p["kusy"]!.AsArray().Any(k => k!["stav"]!.GetValue<string>() == "hotovo")),
                ["pravidel"] = Soucet("pravidel"),
                ["scenaru"] = Soucet("scenaru"),
                ["nalezu"] = Soucet("nalezu"),
                ["potvrzeno"] = Soucet("potvrzeno"),
            },
            ["napric"] = napric?.DeepClone() ?? new JsonArray(),
            ["skupiny"] = skupiny,
        };
    }

    static JsonNode BezVrstvy(JsonObject p)
    {
        var kopie = p.DeepClone().AsObject();
        kopie.Remove("vrstva");
        return kopie;
    }

    /// <summary>Kusy předpisu s čísly z uložených záznamů kusů (celých i rozpůlených) a verdikty kontroly druhým modelem.</summary>
    public static List<KusLive> KusyZeSouboru(string slozkaPredpisu, IReadOnlyList<Prubeh.Radek> radky, JsonNode? kontrola)
    {
        var vysledek = new List<KusLive>();
        foreach (var r in radky)
        {
            var zaznamy = new[] { r.Kus, r.Kus + "a", r.Kus + "b" }
                .Select(c => Path.Combine(slozkaPredpisu, "kusy", $"kus{c}.json"))
                .Where(File.Exists).Select(f => JsonNode.Parse(File.ReadAllText(f))!).ToList();
            var (pravidel, scenaru, nalezu, potvrzeno) = Cisla(zaznamy, kontrola);
            vysledek.Add(new(r.Kus, r.Paragrafy, StavKusu(r.Stav), pravidel, scenaru, nalezu, potvrzeno));
        }
        return vysledek;
    }

    static (int, int, int, int) Cisla(IReadOnlyList<JsonNode> zaznamy, JsonNode? kontrola)
    {
        var nalezy = zaznamy.SelectMany(z => z["nalezy"]?.AsArray() ?? []).Where(n => n is not null).ToList();
        return (zaznamy.Sum(z => z["pravidel"]?.GetValue<int>() ?? 0), zaznamy.Sum(z => z["scenaru"]?.GetValue<int>() ?? 0), nalezy.Count,
            nalezy.Count(n => kontrola?[Formalizace.IdNalezu(n!)]?["verdikt"]?.GetValue<string>() == "potvrzeno"));
    }

    /// <summary>
    /// Zapíše stav jednoho předpisu do <c>&lt;slozka&gt;/live-predpis.json</c> a z předpisů všech složek sestaví
    /// <c>formalizace/pravo-live.json</c>. Předpis bez záznamu ve formalizace/predpisy.json se přeskočí.
    /// </summary>
    public static void Zapis(string koren, string slozkaPredpisu, IReadOnlyList<Prubeh.Radek> radky, string prave)
    {
        JsonNode? Nacti(string soubor) => File.Exists(soubor) ? JsonNode.Parse(File.ReadAllText(soubor)) : null;
        var slozka = Path.GetFileName(Path.GetFullPath(slozkaPredpisu).TrimEnd('/'));
        var meta = (Nacti(Path.Combine(koren, "predpisy.json")) as JsonArray)?.FirstOrDefault(m => m?["slozka"]?.GetValue<string>() == slozka);
        if (meta is null) return;

        var kontrola = Nacti(Path.Combine(slozkaPredpisu, "kontrola.json"));
        var pilotSoubor = Path.Combine(slozkaPredpisu, "kusy", "kus00.json");
        KusLive? pilot = null;
        if (File.Exists(pilotSoubor))
        {
            var z = JsonNode.Parse(File.ReadAllText(pilotSoubor))!;
            var (pr, sc, na, po) = Cisla([z], kontrola);
            pilot = new("00", string.Join(", ", (z["paragrafy"]?.AsArray() ?? []).Select(p => "§ " + p!.GetValue<string>().Replace("par_", ""))), "hotovo", pr, sc, na, po);
        }
        var ustanoveni = File.Exists(Path.Combine(slozkaPredpisu, "text.tsv")) ? File.ReadLines(Path.Combine(slozkaPredpisu, "text.tsv")).Count() : 0;
        var predpis = Predpis(meta, KusyZeSouboru(slozkaPredpisu, radky, kontrola), pilot, ustanoveni, kontrola?.AsObject().Count ?? 0);
        predpis["vrstva"] = meta["vrstva"]?.DeepClone();
        predpis["prave"] = Prave(prave, predpis["nazev"]!.GetValue<string>());
        File.WriteAllText(Path.Combine(slozkaPredpisu, "live-predpis.json"), predpis.ToJsonString());

        var predpisy = Directory.GetDirectories(koren)
            .Select(d => Path.Combine(d, "live-predpis.json")).Where(File.Exists)
            .Select(f => JsonNode.Parse(File.ReadAllText(f))!.AsObject()).ToList();
        var bezi = predpisy.Select(p => p["prave"]?.GetValue<string>()).FirstOrDefault(p => p is not null);
        foreach (var p in predpisy) p.Remove("prave");
        var live = Sestav(Nacti(Path.Combine(koren, "napric.json")), Nacti(Path.Combine(koren, "vrstvy.json")), predpisy, bezi, DateTimeOffset.Now);
        var cil = Path.Combine(koren, "pravo-live.json");
        File.WriteAllText(cil + ".tmp", live.ToJsonString(new System.Text.Json.JsonSerializerOptions { WriteIndented = true, Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
        File.Move(cil + ".tmp", cil, overwrite: true);
    }
}
