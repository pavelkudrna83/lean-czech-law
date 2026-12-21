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

    static JsonObject Krok(string text, string stav, string? detail = null, int? hotovo = null, int? celkem = null)
    {
        var k = new JsonObject { ["text"] = text, ["stav"] = stav };
        if (detail is not null) k["detail"] = detail;
        if (hotovo is not null && celkem is > 0) { k["hotovo"] = Math.Min(hotovo.Value, celkem.Value); k["celkem"] = celkem; }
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
        kroky.Add(Krok("Přepis po kusech do FlowBizSpec a Lean 4", prepis, $"{hotovych} z {kusy.Count} kusů", hotovych, kusy.Count));
        kroky.Add(Krok("Brána: popis sedí na zákon, Lean se postaví, žádné sorry ani axiomy", prepis));
        kroky.Add(Krok("Kontrola nálezů druhým modelem", kontrola, kontrola == "ceka" ? null : $"potvrzeno {potvrzeno} z {zkontrolovano}", zkontrolovano, nalezu));
        kroky.Add(Krok("Ruční revize nálezů", M("revize", "ceka"), meta["revize_detail"]?.GetValue<string>(), meta["revize_hotovo"]?.GetValue<int>() ?? 0, potvrzeno));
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


    /// <summary>Okno, ze kterého se počítá tempo. Delší okno zahrne i dny bez práce, takže odhad vychází opatrněji.</summary>
    static readonly TimeSpan OknoTempa = TimeSpan.FromDays(7);
    /// <summary>Nejkratší doba měření, od které se odhad ukazuje.</summary>
    static readonly TimeSpan NejmeneMereni = TimeSpan.FromHours(6);
    /// <summary>Po takové době beze změny krok stojí a odhad se neukazuje.</summary>
    static readonly TimeSpan Stoji = TimeSpan.FromHours(24);
    /// <summary>Jak dlouho se drží historie měření.</summary>
    static readonly TimeSpan DrzetHistorii = TimeSpan.FromDays(30);
    /// <summary>Rezerva odhadu: zbývající čas se násobí 1,5.</summary>
    const double Rezerva = 1.5;

    /// <summary>
    /// Konzervativní odhad dokončení kroku z historie měření (čas, hotovo). Tempo je přírůstek za posledních sedm dní
    /// dělený celou dobou okna včetně přestávek, zbytek se násobí rezervou a zaokrouhlí nahoru na celou hodinu.
    /// Odhad chybí, když je měření málo nebo je krátké. Když se den nic nezměnilo, krok stojí.
    /// </summary>
    public static (DateTimeOffset? Odhad, bool Stoji) Odhad(IReadOnlyList<(DateTimeOffset Cas, int Hotovo)> mereni, int hotovo, int celkem, DateTimeOffset ted)
    {
        if (hotovo >= celkem || mereni.Count == 0) return (null, false);
        var serazena = mereni.OrderBy(m => m.Cas).ToList();
        if (serazena.Count >= 2 && ted - serazena[^1].Cas > Stoji) return (null, true);
        var zacatekOkna = ted - OknoTempa;
        var zaklad = serazena.LastOrDefault(m => m.Cas <= zacatekOkna);
        if (zaklad == default) zaklad = serazena[0];
        var vOkne = serazena.Count(m => m.Cas > zaklad.Cas);
        var doba = ted - (zaklad.Cas < zacatekOkna ? zacatekOkna : zaklad.Cas);
        var pribytek = hotovo - zaklad.Hotovo;
        if (vOkne < 2 || doba < NejmeneMereni || pribytek <= 0) return (null, false);
        var zbyva = TimeSpan.FromTicks((long)(doba.Ticks / (double)pribytek * (celkem - hotovo) * Rezerva));
        var odhad = ted + zbyva;
        var celaHodina = new DateTimeOffset(odhad.Year, odhad.Month, odhad.Day, odhad.Hour, 0, 0, odhad.Offset);
        return (celaHodina < odhad ? celaHodina.AddHours(1) : celaHodina, false);
    }

    /// <summary>Zapíše měření kroku do historie, jen když se změnil počet. Starší než 30 dní maže, poslední starší nechá jako základ.</summary>
    public static void Zaznamenej(JsonObject historie, string klic, int hotovo, int celkem, DateTimeOffset ted)
    {
        var seznam = historie[klic] as JsonArray ?? [];
        historie[klic] = seznam;
        var posledni = seznam.Count > 0 ? seznam[^1] : null;
        if (posledni is null || posledni["hotovo"]!.GetValue<int>() != hotovo || posledni["celkem"]!.GetValue<int>() != celkem)
            seznam.Add(new JsonObject { ["cas"] = ted.ToString("yyyy-MM-dd'T'HH:mm:sszzz"), ["hotovo"] = hotovo, ["celkem"] = celkem });
        var stare = seznam.Select((m, i) => (i, cas: DateTimeOffset.Parse(m!["cas"]!.GetValue<string>()))).Where(x => x.cas < ted - DrzetHistorii).ToList();
        for (var i = stare.Count - 2; i >= 0; i--) seznam.RemoveAt(stare[i].i);
    }

    /// <summary>Měření kroku z historie jako dvojice (čas, hotovo).</summary>
    public static List<(DateTimeOffset, int)> Mereni(JsonObject historie, string klic) =>
        [.. (historie[klic] as JsonArray ?? []).Select(m => (DateTimeOffset.Parse(m!["cas"]!.GetValue<string>()), m["hotovo"]!.GetValue<int>()))];

    /// <summary>Ke krokům předpisu s počtem zapíše měření do historie a doplní odhad dokončení nebo značku, že krok stojí.</summary>
    public static void DoplnOdhady(JsonObject predpis, JsonObject historie, DateTimeOffset ted) => DoplnOdhadyKroku(predpis["kroky"]!.AsArray(), historie, ted, "");

    /// <summary>Totéž pro akce napříč právem. Klíč měření je jméno akce a text kroku.</summary>
    public static void DoplnOdhadyAkci(JsonArray akce, JsonObject historie, DateTimeOffset ted)
    {
        foreach (var a in akce.OfType<JsonObject>())
            if (a["kroky"] is JsonArray kroky) DoplnOdhadyKroku(kroky, historie, ted, a["nazev"]!.GetValue<string>() + ": ");
    }

    static void DoplnOdhadyKroku(JsonArray kroky, JsonObject historie, DateTimeOffset ted, string predpona)
    {
        foreach (var k in kroky.OfType<JsonObject>())
        {
            if (k["celkem"] is null || k["hotovo"] is null) continue;
            var klic = predpona + k["text"]!.GetValue<string>();
            int hotovo = k["hotovo"]!.GetValue<int>(), celkem = k["celkem"]!.GetValue<int>();
            Zaznamenej(historie, klic, hotovo, celkem, ted);
            if (k["stav"]!.GetValue<string>() != "probiha") continue;
            var (odhad, stoji) = Odhad(Mereni(historie, klic), hotovo, celkem, ted);
            if (odhad is { } o) k["odhad"] = o.ToString("yyyy-MM-dd'T'HH:mm:sszzz");
            if (stoji) k["stoji"] = true;
        }
    }

    static readonly string[] BunkyVrstvy = ["zjisteni", "kontrola", "formalizace", "konflikty"];

    /// <summary>
    /// Postup na všech úrovních živého stavu: každá akce napříč právem a každý předpis dostane hotovo z celkem svých
    /// kroků. Pole <c>postup</c> říká, kolik platných předpisů je převedených do logiky. Kroky, které se netýkají,
    /// se nepočítají. Běžící akce, předpis i nehotový celek dostanou opatrný odhad dokončení z historie měření.
    /// </summary>
    public static void DoplnPostup(JsonObject live, JsonObject historie, DateTimeOffset ted)
    {
        static (int, int) Pocty(IEnumerable<string> stavy)
        {
            var s = stavy.Where(x => x != "nelze").ToList();
            return (s.Count(x => x == "hotovo"), s.Count);
        }
        static IEnumerable<string> StavyKroku(JsonNode? uzel) =>
            (uzel?["kroky"] as JsonArray ?? []).Select(k => k?["stav"]?.GetValue<string>() ?? "ceka");
        void Mer(JsonObject uzel, string klic, int hotovo, int celkem, bool odhadovat)
        {
            uzel["hotovo"] = hotovo;
            uzel["celkem"] = celkem;
            if (celkem == 0) return;
            Zaznamenej(historie, klic, hotovo, celkem, ted);
            if (!odhadovat) return;
            var (odhad, stoji) = Odhad(Mereni(historie, klic), hotovo, celkem, ted);
            if (odhad is { } o) uzel["odhad"] = o.ToString("yyyy-MM-dd'T'HH:mm:sszzz");
            if (stoji) uzel["stoji"] = true;
        }

        foreach (var a in (live["napric"] as JsonArray ?? []).OfType<JsonObject>())
        {
            var (h, c) = Pocty(StavyKroku(a));
            Mer(a, "akce: " + a["nazev"]!.GetValue<string>(), h, c, a["stav"]?.GetValue<string>() == "probiha");
        }
        // Celkový postup je převod práva do logiky proti všem platným předpisům typů se známým rozsahem, stejně jako
        // procenta u typů norem. Počítá se v tisícinách předpisu, takže rozpracovaný předpis přispívá podílem hotových kusů.
        int predpisu = 0, platnych = 0;
        long tisicin = 0;
        foreach (var v in (live["skupiny"] as JsonArray ?? []).SelectMany(g => g!["vrstvy"]!.AsArray()).OfType<JsonObject>())
        {
            var predpisyVrstvy = (v["predpisy"] as JsonArray ?? []).OfType<JsonObject>().ToList();
            foreach (var p in predpisyVrstvy)
            {
                var (h, c) = Pocty(StavyKroku(p));
                Mer(p, "predpis: " + p["predpis"]!.GetValue<string>(), h, c, p["stav"]?.GetValue<string>() == "probiha");
            }
            if (v["formalizace"]?.GetValue<string>() == "nelze" || v["celkem"]?.GetValue<int>() is not (> 0 and var celkem)) continue;
            var hotovych = predpisyVrstvy.Count(Prevedeny);
            var rozpracovano = predpisyVrstvy.Where(p => !Prevedeny(p)).Sum(p =>
            {
                var kusy = (p["kusy"] as JsonArray ?? []).OfType<JsonObject>().ToList();
                return kusy.Count == 0 ? 0 : 1000L * kusy.Count(k => k["stav"]?.GetValue<string>() == "hotovo") / kusy.Count;
            });
            predpisu += Math.Min(hotovych, celkem); platnych += celkem;
            tisicin += Math.Min(1000L * hotovych + rozpracovano, 1000L * celkem);
        }
        var postup = new JsonObject();
        live["postup"] = postup;
        Mer(postup, "predpisy", (int)tisicin, platnych * 1000, tisicin < platnych * 1000L);
        postup["predpisu"] = predpisu;
        postup["platnych"] = platnych;
    }

    /// <summary>Znaky textu předpisu z řádků text.tsv (text za tabulátorem), stejná míra jako velikost zákonů z e-Sbírky.</summary>
    public static long ZnakuTextu(IEnumerable<string> radky) =>
        radky.Select(r => r.Split('\t', 2)).Where(p => p.Length == 2).Sum(p => (long)Zakony.Delka(p[1]));

    /// <summary>
    /// Změřené tempo formalizace předpisu: jeho znaky a doba od začátku přepisu po konec kontroly nálezů
    /// (formalizace_od a formalizace_do ve formalizace/predpisy.json). Bez obou časů null.
    /// </summary>
    public static JsonObject? MereniFormalizace(JsonNode meta, long znaku)
    {
        if (meta["formalizace_od"]?.GetValue<string>() is not { } od || meta["formalizace_do"]?.GetValue<string>() is not { } doKdy) return null;
        var sekund = (long)(DateTimeOffset.Parse(doKdy) - DateTimeOffset.Parse(od)).TotalSeconds;
        return sekund > 0 && znaku > 0 ? new JsonObject { ["znaku"] = znaku, ["sekund"] = sekund } : null;
    }

    /// <summary>Zapíše čas do záznamu předpisu ve formalizace/predpisy.json. Bez přepsání jen tehdy, když tam ještě není.</summary>
    public static void ZapisCas(JsonArray predpisy, string slozka, string pole, DateTimeOffset cas, bool prepsat)
    {
        if (predpisy.OfType<JsonObject>().FirstOrDefault(p => p["slozka"]?.GetValue<string>() == slozka) is not { } p) return;
        if (!prepsat && p[pole] is not null) return;
        p[pole] = cas.ToString("yyyy-MM-dd'T'HH:mm:sszzz");
    }

    /// <summary>Totéž přímo v souboru formalizace/predpisy.json.</summary>
    public static void ZapisCasDoSouboru(string slozkaPredpisu, string pole, bool prepsat)
    {
        var koren = Path.GetDirectoryName(Path.GetFullPath(slozkaPredpisu).TrimEnd('/'))!;
        var soubor = Path.Combine(koren, "predpisy.json");
        if (!File.Exists(soubor) || JsonNode.Parse(File.ReadAllText(soubor)) is not JsonArray predpisy) return;
        ZapisCas(predpisy, Path.GetFileName(Path.GetFullPath(slozkaPredpisu).TrimEnd('/')), pole, DateTimeOffset.Now, prepsat);
        var novy = predpisy.ToJsonString(new System.Text.Json.JsonSerializerOptions { WriteIndented = true, Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }) + "\n";
        if (novy == File.ReadAllText(soubor)) return;
        File.WriteAllText(soubor + ".novy", novy);
        File.Move(soubor + ".novy", soubor, overwrite: true);
    }
    static string Datum(string iso) => DateOnly.TryParse(iso, out var d) ? $"{d.Day}. {d.Month}. {d.Year}" : iso;

    /// <summary>Co právě běží, čitelně. Ruční přegenerování stránky není práce, vrací null.</summary>
    public static string? Prave(string prave, string nazevPredpisu)
    {
        const string prefix = "formalizuje se kus ";
        if (prave.StartsWith("čeká na obnovení kvóty", StringComparison.Ordinal)) return $"{nazevPredpisu}: {prave}";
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
                var vPraci = podleVrstvy[v["nazev"]!.GetValue<string>()].ToList();
                kopie["predpisy"] = new JsonArray([.. vPraci.Select(BezVrstvy)]);
                // Kolik předpisů tohoto typu je převedených. Z kolika, říká pole celkem ve vrstvy.json, když to víme.
                var hotovo = vPraci.Count(Prevedeny);
                kopie["hotovo"] = hotovo;
                if (hotovo > 0 && kopie["formalizace"]?.GetValue<string>() == "ceka") kopie["formalizace"] = "castecne";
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

    /// <summary>Je předpis celý převedený do logiky? Má kusy a všechny jsou hotové.</summary>
    static bool Prevedeny(JsonObject p) => p["kusy"] is JsonArray { Count: > 0 } kusy && kusy.All(k => k!["stav"]!.GetValue<string>() == "hotovo");

    /// <summary>
    /// Krokům akcí s polem <c>pocet</c> zapíše hotovo a celkem podle klíče, takže se neudržují ručně.
    /// Klíč <c>slovnik</c> je počet zákonů popsaných společným slovníkem pojmů (složky v obarveni/).
    /// </summary>
    public static void DoplnPocty(JsonArray akce, IReadOnlyDictionary<string, (int Hotovo, int Celkem)> pocty)
    {
        foreach (var k in akce.OfType<JsonObject>().SelectMany(a => a["kroky"] as JsonArray ?? []).OfType<JsonObject>())
        {
            if (k["pocet"]?.GetValue<string>() is not { } klic) continue;
            k.Remove("pocet");
            if (pocty.TryGetValue(klic, out var p) && p.Celkem > 0) (k["hotovo"], k["celkem"]) = (p.Hotovo, p.Celkem);
        }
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
            string Zaznam(string c) => Path.Combine(slozkaPredpisu, "kusy", $"kus{c}.json");
            var zaznamy = Formalizace.Casti(r.Kus, c => File.Exists(Zaznam(c))).Select(c => JsonNode.Parse(File.ReadAllText(Zaznam(c)))!).ToList();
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
            pilot = new("00", Prubeh.Paragrafy((z["paragrafy"]?.AsArray() ?? []).Select(p => p!.GetValue<string>())), "hotovo", pr, sc, na, po);
        }
        var ustanoveni = File.Exists(Path.Combine(slozkaPredpisu, "text.tsv")) ? File.ReadLines(Path.Combine(slozkaPredpisu, "text.tsv")).Count() : 0;
        var predpis = Predpis(meta, KusyZeSouboru(slozkaPredpisu, radky, kontrola), pilot, ustanoveni, kontrola?.AsObject().Count ?? 0);
        var textSoubor = Path.Combine(slozkaPredpisu, "text.tsv");
        if (File.Exists(textSoubor) && MereniFormalizace(meta, ZnakuTextu(File.ReadLines(textSoubor))) is { } mereni) predpis["mereni"] = mereni;
        predpis["vrstva"] = meta["vrstva"]?.DeepClone();
        var historieSoubor = Path.Combine(slozkaPredpisu, "live-historie.json");
        var historie = Nacti(historieSoubor) as JsonObject ?? [];
        DoplnOdhady(predpis, historie, DateTimeOffset.Now);
        File.WriteAllText(historieSoubor, historie.ToJsonString());
        predpis["prave"] = Prave(prave, predpis["nazev"]!.GetValue<string>());
        File.WriteAllText(Path.Combine(slozkaPredpisu, "live-predpis.json"), predpis.ToJsonString());

        var predpisy = Directory.GetDirectories(koren)
            .Select(d => Path.Combine(d, "live-predpis.json")).Where(File.Exists)
            .Select(f => JsonNode.Parse(File.ReadAllText(f))!.AsObject()).ToList();
        var bezi = predpisy.Select(p => p["prave"]?.GetValue<string>()).FirstOrDefault(p => p is not null);
        foreach (var p in predpisy) p.Remove("prave");
        var napric = Nacti(Path.Combine(koren, "napric.json")) as JsonArray;
        var historieAkci = Nacti(Path.Combine(koren, "live-historie.json")) as JsonObject ?? [];
        var vrstvy = Nacti(Path.Combine(koren, "vrstvy.json"));
        if (napric is not null)
        {
            const string zakony = "Zákony";
            var platnych = (vrstvy?["skupiny"] as JsonArray ?? []).SelectMany(g => g!["vrstvy"]!.AsArray())
                .FirstOrDefault(v => v?["nazev"]?.GetValue<string>() == zakony)?["celkem"]?.GetValue<int>() ?? 0;
            var slovnik = (Nacti(Path.Combine(koren, "predpisy.json")) as JsonArray ?? []).Count(m => m?["vrstva"]?.GetValue<string>() == zakony
                && m["formalizace_do"] is not null && Directory.Exists(Path.Combine(koren, "obarveni", m["slozka"]!.GetValue<string>())));
            DoplnPocty(napric, new Dictionary<string, (int, int)> { ["slovnik"] = (slovnik, platnych) });
        }
        if (napric is not null) DoplnOdhadyAkci(napric, historieAkci, DateTimeOffset.Now);
        var live = Sestav(napric, vrstvy, predpisy, bezi, DateTimeOffset.Now);
        DoplnPostup(live, historieAkci, DateTimeOffset.Now);
        File.WriteAllText(Path.Combine(koren, "live-historie.json"), historieAkci.ToJsonString());
        var cil = Path.Combine(koren, "pravo-live.json");
        File.WriteAllText(cil + ".tmp", live.ToJsonString(new System.Text.Json.JsonSerializerOptions { WriteIndented = true, Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
        File.Move(cil + ".tmp", cil, overwrite: true);
    }
}
