// Průchod daty e-Sbírky a sestavení nálezů. Soubory se čtou proudově přímo z .json.gz
// (rozbalené by zabraly desítky GB). Každý soubor je pole "položky" zapsané tak, že
// položka začíná řádkem "{" a končí řádkem "}" nebo "}," v prvním sloupci.
using System.Diagnostics;
using System.IO.Compression;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace PravoLean;

public record Akt(string Iri, string Citace, string Nazev, string Druh, DateOnly? UcinnostOd, DateOnly? Zruseni, string? ZruseniTextem, string Uzemi);

record Odkaz(string ZdrojIri, long ZdrojDoc, string ZdrojAkt, string CilAkt, string? Kotva, string Typ, string CitaceCil);

public static class Zpracovani
{
    static readonly Stopwatch Hodiny = Stopwatch.StartNew();
    static StreamWriter? log;

    static void Log(string zprava)
    {
        var radek = $"[{Hodiny.Elapsed:hh\\:mm\\:ss}] {zprava}";
        Console.WriteLine(radek);
        log?.WriteLine(radek);
        log?.Flush();
    }

    // Druhy předpisů ve vzorku, PRAVO_DRUHY=ZAKON,ZAKONUST,VYHLASKA,NARIZVLA rozšíří kontrolu i na podzákonné předpisy,
    // PRAVO_DRUHY=VSE vezme všechny druhy ve Sbírce zákonů.
    static readonly bool VsechnyDruhy = Environment.GetEnvironmentVariable("PRAVO_DRUHY") == "VSE";
    static readonly HashSet<string> DruhyVzorku = [.. (Environment.GetEnvironmentVariable("PRAVO_DRUHY") ?? "ZAKON,ZAKONUST").Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)];
    static readonly HashSet<string> MimoVzorekAleUstavni = ["2/1993 Sb."]; // Listina základních práv a svobod je usnesení předsednictva ČNR
    static readonly HashSet<string> NovelizacniTypy = ["Bod_novely", "Clanek_novely", "Veta_Novelblok", "Novela", "Block_Novelizacni_blok", "Block_Novelizacni_bod",
        "Block_Prechodne_Ustanoveni", "Block_Prechodne_Ustanoveni_Gen", "Block_Prechodne_Ustanoveni_Nov", "Block_Zrusovaci_Ustanoveni", "Block_Ucinnostni_Ustanoveni", "Poznamka", "PPC"];

    public static int Spust(string data, string vystup, DateOnly den)
    {
        Directory.CreateDirectory(vystup);
        log = new StreamWriter(Path.Combine(vystup, "beh.log"), append: false);
        Log($"Kontrola ke dni {den:yyyy-MM-dd}, data {data}");

        // 1. Metadata aktů
        var akty = new Dictionary<string, Akt>();
        var metadataId = new Dictionary<string, long?>();
        foreach (var p in Polozky(Path.Combine(data, "006PravniAktMetadata.json.gz"), "metadata"))
        {
            var iri = p.Str("akt-iri");
            if (iri is null) continue;
            var idZaznamu = p.Long("metadata-id");
            if (!Pravidla.NovejsiMetadata(metadataId.GetValueOrDefault(iri), idZaznamu)) continue;
            metadataId[iri] = idZaznamu;
            akty[iri] = new Akt(iri, p.Str("metadata-citace") ?? "", p.Str("metadata-název") ?? "", p.Str("cis-esb-druh-aktu-položka") ?? "",
                Datum(p.Str("metadata-datum-účinnosti-od")), Datum(p.Str("metadata-datum-zrušení")), p.Str("metadata-zrušení-textem"),
                p.Str("cis-esb-územní-platnost-položka") ?? "CR");
        }
        Log($"Aktů v metadatech: {akty.Count:N0}");

        // 2. Znění a výběr aktuálního znění každého aktu
        var zneniAktu = new Dictionary<string, List<Zneni>>();
        var eliZneni = new Dictionary<long, string>();
        foreach (var p in Polozky(Path.Combine(data, "001PravniAktZneni.json.gz"), "znění"))
        {
            var akt = p.Str("akt-iri");
            if (akt is null || p.Long("znění-dokument-id") is not { } doc) continue;
            var z = new Zneni(doc, Datum(p.Str("znění-datum-účinnosti-od")), Datum(p.Str("znění-datum-účinnosti-do")),
                p.Str("znění-nikdy-nebyl-účinný") == "true", p.Str("cis-esb-stav-vyhlášení-aktu-položka") ?? "");
            (zneniAktu.TryGetValue(akt, out var l) ? l : zneniAktu[akt] = []).Add(z);
            if (p.Str("znění-eli") is { } eli) eliZneni[doc] = eli;
        }
        var aktualni = new Dictionary<string, long>();
        foreach (var (akt, l) in zneniAktu)
            if (Pravidla.AktualniZneni(l, den) is { } z) aktualni[akt] = z.DokumentId;
        Log($"Aktů se zněním: {zneniAktu.Count:N0}, s účinným zněním k {den:d. M. yyyy}: {aktualni.Count:N0}");

        bool Zrusen(Akt a) => a.Zruseni is { } d && d <= den;
        bool VUcinnosti(Akt a) => !Zrusen(a) && a.UcinnostOd is { } od && od <= den;

        // 3. Vzorek: Ústava, ústavní zákony, Listina a zákony v účinnosti s platností v ČR, bez čistých novel
        var vzorek = akty.Values
            .Where(a => a.Iri.Contains("/sb/") && (VsechnyDruhy || DruhyVzorku.Contains(a.Druh) || MimoVzorekAleUstavni.Contains(a.Citace)))
            .Where(VUcinnosti)
            .ToList();
        var slovenskych = vzorek.Count(a => a.Uzemi != "CR");
        vzorek = vzorek.Where(a => a.Uzemi == "CR").ToList();
        Log($"Vynecháno {slovenskych} předpisů s územní platností jen pro Slovensko");
        var novely = vzorek.Count(a => Pravidla.JeNovela(a.Nazev));
        var jednorazovych = vzorek.Count(a => !Pravidla.JeNovela(a.Nazev) && Pravidla.JeJednorazovy(a.Nazev));
        vzorek = vzorek.Where(a => !Pravidla.JeNovela(a.Nazev) && !Pravidla.JeJednorazovy(a.Nazev) && aktualni.ContainsKey(a.Iri)).ToList();
        Log($"Vynecháno {jednorazovych} jednorázových zákonů (státní rozpočet, závěrečný účet)");
        var docVzorku = vzorek.ToDictionary(a => aktualni[a.Iri], a => a.Iri);
        Log($"Vzorek: {vzorek.Count:N0} předpisů ({vzorek.Count(a => a.Druh == "ZAKONUST")} ústavních), vynecháno {novely:N0} čistých novel");
        Log("Podle druhu: " + string.Join(", ", vzorek.GroupBy(a => a.Druh).OrderByDescending(g => g.Count()).Select(g => $"{g.Key} {g.Count():N0}")));

        // Vyhlášené, ale ještě neúčinné znění: podle něj se pozná, jestli už oprava nálezu vyšla ve Sbírce.
        var budouci = vzorek.Select(a => (a.Iri, Z: Pravidla.PosledniBudouciZneni(zneniAktu[a.Iri], den)))
            .Where(x => x.Z is not null).ToDictionary(x => x.Iri, x => x.Z!);
        var docBudouci = budouci.ToDictionary(kv => kv.Value.DokumentId, kv => kv.Key);
        var budouciOdkazy = new HashSet<(string Akt, string Kotva, string Cil, string? CilKotva)>();
        var budouciTexty = new HashSet<(string Akt, string Kotva, string Co)>();
        var fragmentBudouci = new Dictionary<long, List<(string Akt, string Kotva)>>();
        Log($"Předpisů vzorku s vyhlášeným budoucím zněním: {budouci.Count:N0}");

        // 4. Odkazy z aktuálního znění předpisů ve vzorku na jiné předpisy
        var odkazy = new List<Odkaz>();
        long statickych = 0, vsech = 0;
        foreach (var radky in PolozkyRadky(Path.Combine(data, "008PravniAktOdkaz.json.gz"), "odkazy",
                     r => r.Contains("\"JINEUSTAN\"") || r.Contains("\"JINYPRED\"")))
        {
            var o = JsonNode.Parse(radky)!;
            var zdroj = o["znění-fragment-zdroj"];
            var zdrojDoc = zdroj?["znění-dokument-id"]?.GetValue<long>();
            if (zdrojDoc is { } bd && docBudouci.TryGetValue(bd, out var budAkt))
            {
                var budKotva = Pravidla.Kotva(zdroj!["iri"]!.GetValue<string>()) ?? "";
                var budTyp = o["cis-esb-typ-vazba-odkazu-položka"]?.GetValue<string>() ?? "";
                foreach (var cil in o["znění-fragment-cíl"]?.AsArray() ?? [])
                    if (cil?["iri"]?.GetValue<string>() is { } ci && Pravidla.AktIri(ci) is { } ca)
                        budouciOdkazy.Add((budAkt, budKotva, ca, budTyp == "JINEUSTAN" ? cil?["kotva"]?.GetValue<string>() : null));
                continue;
            }
            if (zdrojDoc is null || !docVzorku.TryGetValue(zdrojDoc.Value, out var zdrojAkt)) continue;
            vsech++;
            if (o["odkaz-je-statický"]?.GetValue<bool>() == true) { statickych++; continue; }
            var typ = o["cis-esb-typ-vazba-odkazu-položka"]?.GetValue<string>() ?? "";
            var citace = o["odkaz-citace-cíl"]?.GetValue<string>() ?? "";
            foreach (var cil in o["znění-fragment-cíl"]?.AsArray() ?? [])
            {
                var cilIri = cil?["iri"]?.GetValue<string>();
                if (cilIri is null || Pravidla.AktIri(cilIri) is not { } cilAkt || cilAkt == zdrojAkt) continue;
                var kotva = typ == "JINEUSTAN" ? cil?["kotva"]?.GetValue<string>() : null;
                odkazy.Add(new Odkaz(zdroj!["iri"]!.GetValue<string>(), zdrojDoc.Value, zdrojAkt, cilAkt, kotva, typ, citace));
            }
        }
        odkazy = odkazy.DistinctBy(o => (o.ZdrojIri, o.CilAkt, o.Kotva)).ToList();
        Log($"Odkazů ze vzorku na jiné předpisy: {vsech:N0}, statických (na konkrétní znění, vynechány): {statickych:N0}, unikátních k posouzení: {odkazy.Count:N0}");

        // 5. Které cíle potřebují rozbor struktury (předpis platí, odkaz míří na ustanovení)
        var chteneKotvy = new HashSet<(long, string)>();
        var docCilu = new HashSet<long>();
        foreach (var o in odkazy)
            if (o.Kotva is not null && akty.TryGetValue(o.CilAkt, out var a) && !Zrusen(a) && aktualni.TryGetValue(o.CilAkt, out var d))
            {
                docCilu.Add(d);
                chteneKotvy.Add((d, o.Kotva));
            }
        Log($"Cílových předpisů s odkazem na ustanovení: {docCilu.Count:N0}, různých cílových ustanovení: {chteneKotvy.Count:N0}");

        // 6. Fragmenty s poznámkou o zrušení
        var zruseniFragmenty = new HashSet<long>();
        foreach (var p in Polozky(Path.Combine(data, "004PravniAktFragment.json.gz"), "fragmenty (zrušení)",
                     r => r.Contains("rušen", StringComparison.OrdinalIgnoreCase)))
            if (Pravidla.JeZruseni(BezZnacek(p.Str("fragment-text"))) && p.Long("fragment-id") is { } id)
                zruseniFragmenty.Add(id);
        Log($"Fragmentů „zrušen“: {zruseniFragmenty.Count:N0}");

        // 7. Struktura aktuálních znění: existující a zrušená ustanovení cílů, fragmenty vzorku
        var existujici = new HashSet<(long, string)>();
        var zrusene = new HashSet<(long, string)>();
        var kotvyTabulka = new List<string?>(); var kotvaIndex = new Dictionary<string, int>();
        var fragmentVzorku = new Dictionary<long, (long Doc, int Kotva)>();
        var zdrojeFragment = odkazy.Select(o => o.ZdrojIri).ToHashSet();
        var fragmentZdroje = new Dictionary<string, long>();
        var iriVzorku = new Dictionary<string, long>();
        var uvodniFragmenty = new Dictionary<string, List<long>>(); // uzel → jeho textové frag_ potomky (úvodní věty jako „Zrušují se:")
        int Kod(string? k) { k ??= ""; if (!kotvaIndex.TryGetValue(k, out var i)) { i = kotvyTabulka.Count; kotvyTabulka.Add(k); kotvaIndex[k] = i; } return i; }
        // Osnova účinných znění všech platných předpisů: kotvy ustanovení (i přípony od vnořeného § nebo čl.) a které z nich jsou zrušené.
        var docOsnovy = akty.Values.Where(a => a.Iri.Contains("/sb/") && !Zrusen(a) && aktualni.ContainsKey(a.Iri)).Select(a => aktualni[a.Iri]).ToHashSet();
        var osnova = new HashSet<(long, int)>();
        var osnovaZrusene = new HashSet<(long, int)>();
        var docSOsnovou = new HashSet<long>();
        var iriPodleFragmentu = new Dictionary<long, string>();
        var duplicity = new List<(long Doc, string Kotva, string Uplna)>();
        foreach (var p in Polozky(Path.Combine(data, "003PravniAktZneniFragment.json.gz"), "struktura znění"))
        {
            if (p.Long("znění-dokument-id") is not { } doc) continue;
            var veVzorku = docVzorku.ContainsKey(doc);
            var cil = docCilu.Contains(doc);
            var budouciDoc = docBudouci.TryGetValue(doc, out var budouciAkt);
            var proOsnovu = docOsnovy.Contains(doc);
            if (!veVzorku && !cil && !budouciDoc && !proOsnovu) continue;
            var iri = p.Str("iri")!;
            var fid = p.Long("fragment-id", odsazeni: 4);
            if (proOsnovu && iri.Contains("/dokument/norma/"))
            {
                var zrus = fid is { } fz && zruseniFragmenty.Contains(fz);
                foreach (var k in Pravidla.PriponyKotvy(iri))
                {
                    var kod = Kod(Pravidla.BezPoradi(k));
                    osnova.Add((doc, kod));
                    if (zrus) osnovaZrusene.Add((doc, kod));
                    docSOsnovou.Add(doc);
                }
            }
            if (veVzorku && Pravidla.DuplicitniUzel(iri) is { } dup && Pravidla.Kotva(iri) is { } uplna && !uplna.Contains('-'))
                duplicity.Add((doc, dup, uplna));
            if (!veVzorku && !cil && !budouciDoc) continue;
            if (budouciDoc && fid is { } fb)
                (fragmentBudouci.TryGetValue(fb, out var lb) ? lb : fragmentBudouci[fb] = []).Add((budouciAkt!, Pravidla.Kotva(iri) ?? ""));
            if (cil)
            {
                var zrusenUzel = fid is { } f && zruseniFragmenty.Contains(f);
                foreach (var k in Pravidla.KandidatniKotvy(iri))
                {
                    if (chteneKotvy.Contains((doc, k))) existujici.Add((doc, k));
                    if (zrusenUzel) zrusene.Add((doc, k));
                }
            }
            if (veVzorku && fid is { } fv)
            {
                fragmentVzorku.TryAdd(fv, (doc, Kod(Pravidla.Kotva(iri))));
                iriPodleFragmentu.TryAdd(fv, iri);
                iriVzorku[iri] = fv;
                var posledni = iri.LastIndexOf('/');
                if (iri.AsSpan(posledni + 1).StartsWith("frag_"))
                {
                    var rodic = iri[..posledni];
                    (uvodniFragmenty.TryGetValue(rodic, out var l) ? l : uvodniFragmenty[rodic] = []).Add(fv);
                }
                if (zdrojeFragment.Contains(iri)) fragmentZdroje[iri] = fv;
            }
        }
        Log($"Fragmentů vzorku: {fragmentVzorku.Count:N0}, nalezená cílová ustanovení: {existujici.Count:N0} z {chteneKotvy.Count:N0}, zrušená ustanovení cílů: {zrusene.Count:N0}");

        // 8. Texty vzorku: textové kontroly, úryvky pro odkazy a kontext nadřazených bodů
        var texty = new Dictionary<long, (string Text, string Typ)>();
        var textoveNalezy = new List<(long Doc, string? Kotva, string Kategorie, string Co, string Text)>();
        var citaceVTextu = new List<(long Fragment, long Doc, string? Kotva, CitaceUst Citace)>();
        var budouciCitace = new HashSet<(string Akt, string Kotva, string Zapis)>();
        var fragmentyParagrafu = new Dictionary<(long Doc, string Par), List<long>>();
        static bool MuzeCitovat(string t) => t.Contains('§') || t.Contains("čl.") || t.Contains("odstav") || t.Contains("písmen");
        foreach (var p in Polozky(Path.Combine(data, "004PravniAktFragment.json.gz"), "texty vzorku"))
        {
            if (p.Long("fragment-id") is not { } id) continue;
            var veVzorku = fragmentVzorku.TryGetValue(id, out var misto);
            var vBudoucim = fragmentBudouci.TryGetValue(id, out var budMista);
            if (!veVzorku && !vBudoucim) continue;
            var text = BezZnacek(p.Str("fragment-text"));
            if (string.IsNullOrWhiteSpace(text)) continue;
            var typ = p.Str("cis-esb-typ-fragmentu-položka") ?? "";
            if (vBudoucim)
                foreach (var d in Pravidla.ZdvojenaSlova(text).Concat(Pravidla.NemoznaData(text)))
                    foreach (var (ba, bk) in budMista!) budouciTexty.Add((ba, bk, d));
            if (vBudoucim && MuzeCitovat(text))
                foreach (var c in Pravidla.CitaceUstanoveni(text))
                    foreach (var (ba, bk) in budMista!) budouciCitace.Add((ba, bk, c.Zapis));
            if (!veVzorku) continue;
            texty[id] = (text, typ);
            if (kotvyTabulka[misto.Kotva] is { } fk && Pravidla.BezPoradi(fk).Split('-').FirstOrDefault(s => s.StartsWith("par_") || s.StartsWith("cl_")) is { } fp)
                (fragmentyParagrafu.TryGetValue((misto.Doc, fp), out var fl) ? fl : fragmentyParagrafu[(misto.Doc, fp)] = []).Add(id);
            if (NovelizacniTypy.Contains(typ)) continue;
            if (MuzeCitovat(text) && Pravidla.MeniSeNovelami(akty[docVzorku[misto.Doc]].Druh))
                foreach (var c in Pravidla.CitaceUstanoveni(text)) citaceVTextu.Add((id, misto.Doc, kotvyTabulka[misto.Kotva], c));
            if (!Pravidla.TextoveKontroly(akty[docVzorku[misto.Doc]].Druh)) continue;
            var stary = RokPredpisu(akty[docVzorku[misto.Doc]]) is < 1990;
            if (!stary) foreach (var d in Pravidla.NemoznaData(text)) textoveNalezy.Add((misto.Doc, kotvyTabulka[misto.Kotva], "nemozne_datum", d, text));
            if (!Pravidla.SlepenaTabulka(text)) foreach (var d in Pravidla.ZdvojenaSlova(text)) textoveNalezy.Add((misto.Doc, kotvyTabulka[misto.Kotva], "zdvojene_slovo", d, text));
        }
        Log($"Textových nálezů: {textoveNalezy.Count:N0}");
        Log($"Citací ustanovení v textu vzorku: {citaceVTextu.Count:N0}");

        // 9. Sestavení nálezů
        var nalezy = new List<JsonObject>();
        var vylouceno = new Dictionary<string, int>();
        void Vyluc(string proc) => vylouceno[proc] = vylouceno.GetValueOrDefault(proc) + 1;
        var priklady = new PrikladyVyrazeni();
        var aktPodleDoc = docVzorku;

        // Stav nálezu v nejvzdálenějším vyhlášeném znění: opraveno, trvá, nebo žádná novela ve Sbírce.
        JsonObject Oprava(Akt akt, Func<bool> trvaVBudoucim)
        {
            var maBudouci = budouci.TryGetValue(akt.Iri, out var bz);
            var stav = Pravidla.StavOpravy(akt.Zruseni, den, maBudouci, maBudouci && trvaVBudoucim());
            if (stav == "zrusi_se") return new JsonObject { ["stav"] = stav, ["zneni_od"] = akt.Zruseni!.Value.ToString("yyyy-MM-dd") };
            if (stav == "bez_novely") return new JsonObject { ["stav"] = stav };
            return new JsonObject { ["stav"] = stav, ["zneni_od"] = bz.Od!.Value.ToString("yyyy-MM-dd"), ["eli"] = eliZneni.GetValueOrDefault(bz.DokumentId) };
        }

        // Kontext zdroje: text a typ fragmentu a až pěti nadřazených uzlů (bod seznamu „Zrušují se:" nese slovo „zrušuje" jen v nadřazeném bodě).
        (bool Novelizacni, bool Zamerny) Kontext(string iri)
        {
            var hranice = iri.IndexOf("/dokument", StringComparison.Ordinal);
            var cesta = iri;
            for (var uroven = 0; uroven < 6 && cesta.Length > hranice + "/dokument".Length; uroven++)
            {
                var fragmenty = new List<long>();
                if (iriVzorku.TryGetValue(cesta, out var f)) fragmenty.Add(f);
                if (uroven > 0 && uvodniFragmenty.TryGetValue(cesta, out var uv)) fragmenty.AddRange(uv);
                foreach (var fr in fragmenty)
                {
                    if (!texty.TryGetValue(fr, out var tt)) continue;
                    if (NovelizacniTypy.Contains(tt.Typ)) return (true, false);
                    if (Pravidla.ZamernyOdkazNaZruseny(tt.Text)) return (false, true);
                }
                cesta = cesta[..cesta.LastIndexOf('/')];
            }
            return (false, false);
        }

        // Úvodní věty nadřazených uzlů („Ustanovení … nabývají účinnosti dnem …:").
        string TextPredku(string iri)
        {
            var sb = new StringBuilder();
            var hranice = iri.IndexOf("/dokument", StringComparison.Ordinal) + "/dokument".Length;
            var cesta = iri.LastIndexOf('/') is var p0 && p0 > hranice ? iri[..p0] : iri;
            for (var uroven = 0; uroven < 5 && cesta.Length > hranice; uroven++)
            {
                if (iriVzorku.TryGetValue(cesta, out var f) && texty.TryGetValue(f, out var t1)) sb.Append(t1.Text).Append(' ');
                if (uvodniFragmenty.TryGetValue(cesta, out var uv)) foreach (var u in uv) if (texty.TryGetValue(u, out var t2)) sb.Append(t2.Text).Append(' ');
                var p = cesta.LastIndexOf('/');
                if (p <= hranice) break;
                cesta = cesta[..p];
            }
            return sb.ToString();
        }

        var aktPodleCitace = akty.Values.Where(a => a.Iri.Contains("/sb/")).GroupBy(a => a.Citace).ToDictionary(g => g.Key, g => g.First());
        foreach (var o in odkazy)
        {
            if (!akty.TryGetValue(o.CilAkt, out var cil)) { Vyluc("cíl není v metadatech"); continue; }
            var zdrojAkt = akty[o.ZdrojAkt];
            var (text, typ) = fragmentZdroje.TryGetValue(o.ZdrojIri, out var fz) && texty.TryGetValue(fz, out var t) ? t : ("", "");
            var dalsiZaklady = new List<string>();
            string? kategorie = null; string popis = ""; double? roky = null;
            // Vyřazení odkazu s ukázkou pro web (trychtýř na stránce kontroly).
            void V(string proc)
            {
                Vyluc(proc);
                priklady.Pridej(proc, zdrojAkt.Citace, zdrojAkt.Druh, () => new JsonObject
                {
                    ["zdroj"] = Misto(zdrojAkt, eliZneni.GetValueOrDefault(o.ZdrojDoc), Pravidla.Kotva(o.ZdrojIri), Uryvek(text, o.CitaceCil)),
                    ["cil"] = Misto(cil, aktualni.TryGetValue(cil.Iri, out var cdp) ? eliZneni.GetValueOrDefault(cdp) : null, o.Kotva, null),
                }, vhodny: Pravidla.Kotva(o.ZdrojIri) is not null && (proc.Contains("jen názvem") || Pravidla.CitujeCislo(text, cil.Citace)));
            }

            if (Zrusen(cil))
            {
                if (string.IsNullOrEmpty(text)) { V("bez textu zdroje"); continue; }
                var (novelizacni, zamerny) = Kontext(o.ZdrojIri);
                if (novelizacni) { V("novelizační, přechodné nebo zrušovací místo (typ fragmentu)"); continue; }
                if (zamerny) { V("záměrný odkaz na dřívější právo (text nebo nadřazený bod)"); continue; }
                if (Pravidla.JeNovela(cil.Nazev)) { V("cíl je novela, citace je historický výčet změn"); continue; }
                if (!Pravidla.CitujeCislo(text, cil.Citace)) { V("odkaz jen názvem, propojení je dílem e-Sbírky a může mířit na starý předpis"); continue; }
                if (RokPredpisu(zdrojAkt) is < 1990) { V("předpis z doby před rokem 1990, odkaz pochází z doby jeho vzniku"); continue; }
                if (Pravidla.ZrusenUzPredUcinnosti(zdrojAkt.UcinnostOd, cil.Zruseni!.Value)) { V("cíl byl zrušený už při účinnosti zdroje, odkaz na staré právo je vědomý"); continue; }
                if (Pravidla.VeZneniRetezce(text, cil.Citace.Split(' ')[0])) { V("citace v řetězu „ve znění zákona č. …“"); continue; }
                if (Pravidla.VNazvuJinehoPredpisu(text, cil.Citace.Split(' ')[0])) { V("číslo je součástí názvu jiného předpisu („… a o změně zákona č. …“)"); continue; }
                if (Pravidla.UstavniZakladPusobnosti(text, cil.Druh)) { V("úvodní věta cituje ústavní zákon jako tehdejší základ působnosti"); continue; }
                roky = Math.Round((den.DayNumber - cil.Zruseni!.Value.DayNumber) / 365.25, 1);
                if (Pravidla.UvodniVeta(text) && Pravidla.DeklaratorniAkt(zdrojAkt.Nazev)) { V("prohlášení chráněného území nebo léčivého zdroje, předmět trvá podle přechodných ustanovení"); continue; }
                if (Pravidla.UvodniVeta(text))
                {
                    kategorie = "zmocneni_ze_zruseneho_predpisu";
                    dalsiZaklady = Pravidla.DalsiZakladyZmocneni(text, cil.Citace, c => aktPodleCitace.TryGetValue(c, out var dz) && VUcinnosti(dz));
                    popis = $"Předpis je vydaný podle předpisu {cil.Citace}, který byl zrušen k {cil.Zruseni:d. M. yyyy}, a sám zrušený není.";
                }
                else
                {
                    kategorie = "odkaz_na_zruseny_predpis";
                    popis = $"Odkaz míří na předpis {cil.Citace}, který byl zrušen k {cil.Zruseni:d. M. yyyy}.";
                }
            }
            else if (cil.Zruseni is { } planovane && planovane.DayNumber - den.DayNumber <= 730)
            {
                var (nov, zam) = Kontext(o.ZdrojIri);
                if (nov || zam) { V("plánované zrušení cíle, ale zdroj je novelizační nebo přechodné místo"); continue; }
                if (Pravidla.VeZneniRetezce(text, cil.Citace.Split(' ')[0])) { V("citace v řetězu „ve znění zákona č. …“"); continue; }
                if (Pravidla.ZanikneSCilem(zdrojAkt.Zruseni, planovane)) { V("plánované zrušení cíle, ale zdroj zanikne nejpozději s ním"); continue; }
                if (Pravidla.VNazvuJinehoPredpisu(text, cil.Citace.Split(' ')[0])) { V("číslo je součástí názvu jiného předpisu („… a o změně zákona č. …“)"); continue; }
                if (Pravidla.UvodniVeta(text))
                {
                    kategorie = "zmocneni_ze_zruseneho_predpisu";
                    dalsiZaklady = Pravidla.DalsiZakladyZmocneni(text, cil.Citace, c => aktPodleCitace.TryGetValue(c, out var dz) && VUcinnosti(dz));
                    popis = $"Předpis je vydaný podle předpisu {cil.Citace}, jehož zrušení je naplánované k {planovane:d. M. yyyy}, a sám zrušení naplánované nemá.";
                }
                else
                {
                    kategorie = "rozbije_se_brzy";
                    popis = $"Předpis {cil.Citace} má zrušení naplánované k {planovane:d. M. yyyy}.";
                }
            }
            else if (o.Kotva is not null && aktualni.TryGetValue(o.CilAkt, out var cilDoc))
            {
                var predpony = Predpony(o.Kotva).ToList();
                if (predpony.Any(k => zrusene.Contains((cilDoc, k))))
                {
                    var (nov, zam) = Kontext(o.ZdrojIri);
                    if (nov || zam) { V("záměrný odkaz na zrušené ustanovení"); continue; }
                    kategorie = "odkaz_na_zruseny_paragraf";
                    popis = $"{Pravidla.Ustanoveni(o.Kotva)} předpisu {cil.Citace} je v účinném znění zrušeno.";
                }
                else if (!existujici.Contains((cilDoc, o.Kotva)))
                {
                    // Ruční ověření vzorku: 1 skutečná chyba z 30, zbytek přílohy, smlouvy bez kotev a chybné propojení.
                    // Kategorie se proto jen počítá a nezveřejňuje.
                    V("odkaz na ustanovení, které v datech chybí (při ručním ověření 1 skutečná chyba z 30, nezveřejňuje se)");
                    continue;
                }
            }
            if (kategorie is null) continue;
            if (!Pravidla.MeniSeNovelami(zdrojAkt.Druh) && !MimoVzorekAleUstavni.Contains(zdrojAkt.Citace))
            {
                V("předpis se nenovelizuje (nález, úplné znění, sdělení, oznámení, usnesení, rozhodnutí, opatření), odkaz odpovídá době vydání");
                continue;
            }

            var zdrojKotva = Pravidla.Kotva(o.ZdrojIri);
            // Zrušený cíl se posuzuje jako celek, kotva slouží popisu. Číslo ustanovení se proto srovná s textem.
            var cilKotva = o.Kotva is { } ok && kategorie != "odkaz_na_zruseny_paragraf" ? Pravidla.KotvaPodleCitace(ok, o.CitaceCil, text) : o.Kotva;
            nalezy.Add(new JsonObject
            {
                ["kategorie"] = kategorie,
                ["stupen"] = "pravdepodobny",
                ["zdroj"] = Misto(zdrojAkt, eliZneni.GetValueOrDefault(o.ZdrojDoc), zdrojKotva, Uryvek(text, o.CitaceCil)),
                ["cil"] = Misto(cil, aktualni.TryGetValue(cil.Iri, out var cd) ? eliZneni.GetValueOrDefault(cd) : null, cilKotva, null),
                ["zruseno"] = cil.Zruseni is { } zd ? new JsonObject { ["kdy"] = zd.ToString("yyyy-MM-dd"), ["cim"] = cil.ZruseniTextem } : null,
                ["roky_rozbito"] = roky,
                ["popis"] = popis,
                ["zmocneni_i_podle"] = dalsiZaklady.Count > 0 ? new JsonArray(dalsiZaklady.Select(c => (JsonNode)new JsonObject { ["citace"] = c, ["nazev"] = aktPodleCitace[c].Nazev }).ToArray()) : null,
                ["_cil_iri"] = kategorie == "odkaz_na_zruseny_paragraf" ? cil.Iri : null,
                ["typ_odkazu"] = o.Typ,
                ["citace_v_textu"] = o.CitaceCil,
                ["oprava_ve_sbirce"] = Oprava(zdrojAkt, () => budouciOdkazy.Contains((zdrojAkt.Iri, zdrojKotva ?? "", cil.Iri, o.Kotva))),
            });
        }
        // Citace ustanovení přečtené z textu: existuje cílové ustanovení v účinném znění?
        var videne = new HashSet<(long, string?, long, string)>();
        long citaciOvereno = 0;
        foreach (var (fragment, doc, zdrojKotva, c) in citaceVTextu)
        {
            var zdrojAkt = akty[docVzorku[doc]];
            Akt cilAkt; long cilDoc; string? kotva;
            if (c.Relativni) { cilAkt = zdrojAkt; cilDoc = doc; kotva = Pravidla.RelativniKotva(zdrojKotva, c.Kotva); }
            else if (c.Predpis is null) { cilAkt = zdrojAkt; cilDoc = doc; kotva = c.Kotva; }
            else
            {
                if (!aktPodleCitace.TryGetValue(c.Predpis, out var ca)) { Vyluc("citace z textu: číslo předpisu není v metadatech"); continue; }
                if (Zrusen(ca) || !aktualni.TryGetValue(ca.Iri, out var cd)) { Vyluc("citace z textu: cílový předpis je zrušený nebo bez účinného znění (řeší jiné kategorie)"); continue; }
                cilAkt = ca; cilDoc = cd; kotva = c.Kotva;
            }
            if (kotva is null) { Vyluc("citace z textu: relativní odkaz nejde vztáhnout k místu"); continue; }
            if (!docSOsnovou.Contains(cilDoc)) { Vyluc("citace z textu: cílový předpis nemá v datech osnovu"); continue; }
            if (!videne.Add((doc, zdrojKotva, cilDoc, kotva))) continue;
            citaciOvereno++;
            var predpony = Predpony(kotva).ToList();
            var existuje = kotvaIndex.TryGetValue(kotva, out var kk) && osnova.Contains((cilDoc, kk));
            bool Zrusena(string k) => kotvaIndex.TryGetValue(k, out var x) && osnovaZrusene.Contains((cilDoc, x));
            string kategorie, popis;
            var kde = cilAkt == zdrojAkt ? "tohoto předpisu" : $"předpisu {cilAkt.Citace}";
            if (existuje && !predpony.Any(Zrusena)) continue;
            if (predpony.Any(Zrusena))
            {
                kategorie = "odkaz_na_zruseny_paragraf";
                popis = $"{Pravidla.Ustanoveni(kotva)} {kde} je v účinném znění zrušeno.";
            }
            else
            {
                var prvni = predpony[0];
                var maParagraf = kotvaIndex.TryGetValue(prvni, out var pk) && osnova.Contains((cilDoc, pk));
                kategorie = "odkaz_na_neexistujici_ustanoveni";
                popis = maParagraf
                    ? $"{Pravidla.Ustanoveni(prvni)} {kde} existuje, ale {Pravidla.Ustanoveni(kotva)} v něm v účinném znění není."
                    : $"{Pravidla.Ustanoveni(kotva)} {kde} v účinném znění není.";
            }
            if (kategorie == "odkaz_na_neexistujici_ustanoveni" && fragmentyParagrafu.TryGetValue((cilDoc, predpony[0]), out var fp)
                && Pravidla.VTextuParagrafu(kotva, fp.Select(f => texty[f].Text)))
            { Vyluc("citace z textu: ustanovení je v textu paragrafu, v osnově dat chybí jako uzel"); continue; }
            var iri = iriPodleFragmentu.GetValueOrDefault(fragment);
            var (nov, zam) = iri is null ? (false, false) : Kontext(iri);
            if (nov) { Vyluc("citace z textu: novelizační, přechodné nebo zrušovací místo"); continue; }
            var text = texty.TryGetValue(fragment, out var tt) ? tt.Text : "";
            if (zam || Pravidla.ZamernyOdkazNaZruseny(text) || Pravidla.CasovyKontext(text) || (iri is not null && Pravidla.CasovyKontext(TextPredku(iri))))
            { Vyluc("citace z textu: záměrný odkaz na dřívější znění"); continue; }
            if (iri is not null && !iri.Contains("/dokument/norma/")) { Vyluc("citace z textu: mimo normativní část (přílohy, úvod)"); continue; }
            if (RokPredpisu(zdrojAkt) is < 1990) { Vyluc("citace z textu: předpis z doby před rokem 1990"); continue; }
            var uryvekCitace = text.Length > c.Pozice ? text.Substring(c.Pozice, Math.Min(60, text.Length - c.Pozice)) : "";
            nalezy.Add(new JsonObject
            {
                ["kategorie"] = kategorie,
                ["stupen"] = "pravdepodobny",
                ["zdroj"] = Misto(zdrojAkt, eliZneni.GetValueOrDefault(doc), string.IsNullOrEmpty(zdrojKotva) ? null : zdrojKotva, Uryvek(text, uryvekCitace.Length > 12 ? uryvekCitace[..12] : uryvekCitace)),
                ["cil"] = Misto(cilAkt, eliZneni.GetValueOrDefault(cilDoc), kotva, null),
                ["zruseno"] = null, ["roky_rozbito"] = null,
                ["popis"] = popis,
                ["_cil_iri"] = cilAkt.Iri,
                ["typ_odkazu"] = c.Relativni ? "TEXT_RELATIVNI" : c.Predpis is null ? "TEXT_VNITRNI" : "TEXT_VNEJSI",
                ["citace_v_textu"] = uryvekCitace,
                ["oprava_ve_sbirce"] = Oprava(zdrojAkt, () => budouciCitace.Contains((zdrojAkt.Iri, zdrojKotva ?? "", c.Zapis))),
            });
        }
        Log($"Citací z textu ověřeno proti osnově: {citaciOvereno:N0}");

        // Dvě ustanovení se stejným označením v jednom předpisu.
        foreach (var d in duplicity.DistinctBy(d => (d.Doc, d.Uplna)))
        {
            var a = akty[docVzorku[d.Doc]];
            if (!Pravidla.MeniSeNovelami(a.Druh)) continue;
            if (fragmentyParagrafu.TryGetValue((d.Doc, d.Kotva), out var df))
            {
                // Dvojí znění téhož paragrafu (konsolidace nechala starou i novou verzi) není chyba předpisu, ale dat.
                var druhy = df.ToLookup(f => iriPodleFragmentu.GetValueOrDefault(f)?.Contains($"/{d.Kotva}:") == true, f => texty[f].Text);
                if (Pravidla.TemerStejnyText(druhy[false], druhy[true])) { Vyluc("duplicitní paragraf: dvojí znění téhož textu v datech"); continue; }
            }
            nalezy.Add(new JsonObject
            {
                ["kategorie"] = "duplicitni_ustanoveni",
                ["stupen"] = "pravdepodobny",
                ["zdroj"] = Misto(a, eliZneni.GetValueOrDefault(d.Doc), d.Uplna, null),
                ["cil"] = null, ["zruseno"] = null, ["roky_rozbito"] = null,
                ["popis"] = $"Předpis obsahuje víc ustanovení označených {Pravidla.Ustanoveni(d.Kotva)}.",
                ["oprava_ve_sbirce"] = Oprava(a, () => true),
            });
        }

        foreach (var n in textoveNalezy.DistinctBy(n => (n.Doc, n.Kotva, n.Co)))
        {
            var a = akty[aktPodleDoc[n.Doc]];
            nalezy.Add(new JsonObject
            {
                ["kategorie"] = n.Kategorie,
                ["stupen"] = "pravdepodobny",
                ["zdroj"] = Misto(a, eliZneni.GetValueOrDefault(n.Doc), string.IsNullOrEmpty(n.Kotva) ? null : n.Kotva, Uryvek(n.Text, n.Co)),
                ["cil"] = null, ["zruseno"] = null, ["roky_rozbito"] = null,
                ["popis"] = n.Kategorie == "nemozne_datum" ? $"Datum „{n.Co}“ neexistuje." : $"Zdvojené slovo „{n.Co}“.",
                ["oprava_ve_sbirce"] = Oprava(a, () => budouciTexty.Contains((a.Iri, n.Kotva ?? "", n.Co))),
            });
        }

        var opraveno = nalezy.Count(n => n["oprava_ve_sbirce"]?["stav"]?.GetValue<string>() == "opraveno");
        Log($"Nálezů, které už opravuje vyhlášená novela: {opraveno:N0}, s budoucím zněním, které chybu ponechává: {nalezy.Count(n => n["oprava_ve_sbirce"]?["stav"]?.GetValue<string>() == "trva"):N0}");

        // Původ chyby: která novela cílové ustanovení zrušila, přečíslovala nebo naposledy změnila.
        var chtenePuvody = nalezy.Where(n => S(n, "_cil_iri") is not null).Select(n => S(n, "_cil_iri")!).ToHashSet();
        var zasahy = new Dictionary<string, List<Zasah>>();
        if (chtenePuvody.Count > 0 && File.Exists(Path.Combine(data, "007PravniAktKonsolidacniVazba.json.gz")))
        {
            foreach (var radky in PolozkyRadky(Path.Combine(data, "007PravniAktKonsolidacniVazba.json.gz"), "konsolidační vazby",
                         r => r.Contains("\"ZRUSCAST\"") || r.Contains("\"PRECISLUJE\"") || r.Contains("\"VKLADA\"") || r.Contains("\"UPRAVUJE\"") || r.Contains("\"ZAMENUJE\"")))
            {
                var v = JsonNode.Parse(radky)!;
                var cilIri = v["znění-fragment-cíl"]?["iri"]?.GetValue<string>();
                var novIri = v["znění-fragment-novela"]?["iri"]?.GetValue<string>();
                if (cilIri is null || novIri is null || Pravidla.AktIri(cilIri) is not { } ca || !chtenePuvody.Contains(ca)) continue;
                if (Pravidla.Kotva(cilIri) is not { } k || Datum(v["vazba-konsolidační-účinnost-od"]?.GetValue<string>()) is not { } od) continue;
                if (Pravidla.AktIri(novIri) is not { } na || !akty.TryGetValue(na, out var nAkt)) continue;
                (zasahy.TryGetValue(ca, out var l) ? l : zasahy[ca] = []).Add(new Zasah(Pravidla.BezPoradi(k), v["cis-esb-typ-novelizační-instrukce-položka"]!.GetValue<string>(), od, nAkt.Citace));
            }
        }
        var sPuvodem = 0;
        foreach (var n in nalezy)
        {
            var ci = S(n, "_cil_iri");
            n.Remove("_cil_iri");
            if (ci is null) continue;
            if (S(n["cil"], "kotva") is not { } ck || !zasahy.TryGetValue(ci, out var zl)) continue;
            if (Pravidla.PuvodChyby(zl, ck, den) is not { } pv) continue;
            n["puvod"] = new JsonObject
            {
                ["predpis"] = pv.Zasah.Novela, ["ucinnost_od"] = pv.Zasah.Od.ToString("yyyy-MM-dd"), ["typ"] = pv.Zasah.Typ,
                ["ustanoveni"] = Pravidla.Ustanoveni(pv.Zasah.Kotva), ["stupen"] = pv.Stupen,
                ["popis"] = Pravidla.PopisPuvodu(pv.Zasah, pv.Stupen, pv.Zasah.Novela),
            };
            sPuvodem++;
        }
        Log($"Nálezů s dohledanou novelou, která chybu způsobila: {sPuvodem:N0}");

        nalezy = nalezy.DistinctBy(n => (S(n, "kategorie"), S(n["zdroj"], "citace"), S(n["zdroj"], "kotva"), S(n["cil"], "citace"), S(n["cil"], "kotva"), S(n, "citace_v_textu"))).ToList();
        nalezy = nalezy.OrderBy(n => Poradi(n["kategorie"]!.GetValue<string>()))
            .ThenBy(n => n["zdroj"]!["citace"]!.GetValue<string>()).ToList();
        var cisla = StalaCisla(nalezy);
        for (var i = 0; i < nalezy.Count; i++) nalezy[i].Insert(0, "id", cisla[i]);

        // Osnovy cílových předpisů a seznam zrušených předpisů pro důkazy v Lean (src/Lean.cs).
        {
            var potrebne = new Dictionary<long, string>();
            foreach (var n in nalezy.Where(n => S(n, "kategorie") == "odkaz_na_neexistujici_ustanoveni"))
                if (S(n["cil"], "citace") is { } cc && aktPodleCitace.TryGetValue(cc, out var ca) && aktualni.TryGetValue(ca.Iri, out var cd)) potrebne[cd] = cc;
            var kotvyDoc = potrebne.Keys.ToDictionary(d => d, _ => new List<string>());
            foreach (var (d, k) in osnova) if (kotvyDoc.TryGetValue(d, out var l)) l.Add(kotvyTabulka[k]!);
            var predpisy = new JsonObject();
            foreach (var (d, cc) in potrebne.OrderBy(x => x.Value)) predpisy[cc] = new JsonArray(kotvyDoc[d].Distinct().Order(StringComparer.Ordinal).Select(k => (JsonNode)k!).ToArray());
            var zruseneSb = akty.Values.Where(a => a.Iri.Contains("/sb/") && Zrusen(a)).Select(a => a.Citace).Distinct().Order(StringComparer.Ordinal);
            var osnovyJson = new JsonObject { ["datum_stavu"] = den.ToString("yyyy-MM-dd"), ["predpisy"] = predpisy, ["zrusene"] = new JsonArray(zruseneSb.Select(c => (JsonNode)c!).ToArray()) };
            File.WriteAllText(Path.Combine(vystup, "osnovy.json"), osnovyJson.ToJsonString(new JsonSerializerOptions { Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
            Log($"Osnovy pro Lean: {potrebne.Count:N0} předpisů, zrušených předpisů: {zruseneSb.Count():N0}");
        }

        var souhrn = new JsonObject();
        foreach (var g in nalezy.GroupBy(n => n["kategorie"]!.GetValue<string>())) souhrn[g.Key] = g.Count();
        var vylouc = new JsonObject();
        foreach (var (k, v) in vylouceno.OrderByDescending(x => x.Value)) vylouc[k] = v;

        var vysledek = new JsonObject
        {
            ["vygenerovano"] = DateTime.Now.ToString("s"),
            ["datum_stavu"] = den.ToString("yyyy-MM-dd"),
            ["zdroj_dat"] = "https://opendata.eselpoint.gov.cz/datove-sady-esbirka/",
            ["vzorek"] = VsechnyDruhy ? "Všechny předpisy Sbírky zákonů v účinnosti, bez čistých novel"
                : DruhyVzorku.SetEquals(["ZAKON", "ZAKONUST"]) ? "Ústava, ústavní zákony, Listina a zákony v účinnosti, bez čistých novel"
                : "Ústava, Listina a předpisy druhů " + string.Join(", ", DruhyVzorku.Order()) + " v účinnosti, bez čistých novel",
            ["pokryti"] = new JsonObject
            {
                ["predpisu_v_ucinnosti"] = vzorek.Count + novely,
                ["zkontrolovano_predpisu"] = vzorek.Count,
                ["podle_druhu"] = new JsonObject(vzorek.GroupBy(a => a.Druh).OrderByDescending(g => g.Count()).Select(g => KeyValuePair.Create(g.Key, (JsonNode?)g.Count()))),
                ["vynechano_novel"] = novely,
                ["vynechano_slovenskych"] = slovenskych,
                ["vynechano_jednorazovych"] = jednorazovych,
                ["zkontrolovano_odkazu"] = odkazy.Count,
                ["statickych_odkazu_vynechano"] = statickych,
            },
            ["souhrn"] = souhrn,
            ["vylouceno"] = vylouc,
            ["vylouceno_priklady"] = priklady.Vyber(),
            ["nalezy"] = new JsonArray(nalezy.ToArray<JsonNode>()),
        };
        var cesta = Path.Combine(vystup, "nalezy.json");
        File.WriteAllText(cesta, vysledek.ToJsonString(new JsonSerializerOptions { WriteIndented = true, Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
        Log($"Nálezů: {nalezy.Count:N0} → {cesta}");
        foreach (var (k, v) in souhrn) Log($"  {k}: {v}");
        foreach (var (k, v) in vylouc) Log($"  vyloučeno – {k}: {v}");
        return 0;
    }

    static string? S(JsonNode? n, string k) => n?[k] is JsonValue v && v.TryGetValue<string>(out var s) ? s : null;

    static int Poradi(string k) => k switch
    {
        "odkaz_na_zruseny_predpis" => 0, "odkaz_na_zruseny_paragraf" => 1, "odkaz_na_neexistujici_ustanoveni" => 2,
        "rozbije_se_brzy" => 3, "zmocneni_ze_zruseneho_predpisu" => 4, "nemozne_datum" => 5, "duplicitni_ustanoveni" => 6, _ => 7,
    };

    static int? RokPredpisu(Akt a) => a.Citace.Split(' ')[0].Split('/') is [_, var r] && int.TryParse(r, out var rok) ? rok : null;

    /// <summary>Stálé číslo nálezu: otisk klíče nálezu (Rozdil.Klic), takže zůstane stejné, dokud chyba trvá, i když jiné nálezy přibudou nebo zmizí.
    /// Shodný klíč (vzácné) dostane příponu podle pořadí.</summary>
    public static List<string> StalaCisla(IReadOnlyList<JsonNode> nalezy)
    {
        var pouzita = new HashSet<string>();
        var vysledek = new List<string>();
        foreach (var n in nalezy)
        {
            var zaklad = "N" + Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(System.Text.Encoding.UTF8.GetBytes(Rozdil.Klic(n))))[..8];
            var id = zaklad;
            for (var k = 2; !pouzita.Add(id); k++) id = $"{zaklad}-{k}";
            vysledek.Add(id);
        }
        return vysledek;
    }

    static IEnumerable<string> Predpony(string kotva)
    {
        var c = kotva.Split('-');
        for (var i = 1; i <= c.Length; i++) yield return string.Join("-", c.Take(i));
    }

    static JsonObject Misto(Akt a, string? eliZneni, string? kotva, string? text)
    {
        var url = "https://e-sbirka.gov.cz" + (eliZneni ?? a.Iri.Replace("esel-esb:", "/")).Replace("/eli/cz/", "/");
        if (kotva is not null) url += "#" + kotva;
        return new JsonObject
        {
            ["citace"] = a.Citace, ["nazev"] = a.Nazev, ["druh"] = a.Druh,
            ["eli"] = eliZneni ?? a.Iri.Replace("esel-esb:", "/"),
            ["kotva"] = kotva, ["ustanoveni"] = Pravidla.Ustanoveni(kotva),
            ["text"] = text, ["url"] = url,
        };
    }

    static string Uryvek(string text, string hledane)
    {
        if (text.Length <= 400) return text;
        var i = text.IndexOf(hledane.TrimEnd('.'), StringComparison.Ordinal);
        if (i < 0) return text[..400] + " …";
        var od = Math.Max(0, i - 180);
        return (od > 0 ? "… " : "") + text.Substring(od, Math.Min(400, text.Length - od)) + (od + 400 < text.Length ? " …" : "");
    }

    static readonly Regex Znacky = new("<[^>]+>", RegexOptions.Compiled);
    internal static string BezZnacek(string? s) => s is null ? "" : System.Net.WebUtility.HtmlDecode(Znacky.Replace(s, "")).Trim();

    internal static DateOnly? Datum(string? s) => s is { Length: >= 10 } && DateOnly.TryParse(s[..10], out var d) && d.Year > 1 ? d : null;

    // ---- Proudové čtení ----

    /// <summary>Položka jako sada řádků s rychlým čtením polí na dané úrovni odsazení.</summary>
    public sealed class Polozka(List<string> radky)
    {
        public string? Str(string klic, int odsazeni = 2)
        {
            var hledane = new string(' ', odsazeni) + "\"" + klic + "\" : ";
            foreach (var r in radky)
            {
                if (!r.StartsWith(hledane, StringComparison.Ordinal)) continue;
                var v = r[hledane.Length..].TrimEnd(',', ' ');
                if (v == "null") return null;
                return v.StartsWith('"') ? JsonSerializer.Deserialize<string>(v) : v;
            }
            return null;
        }

        public long? Long(string klic, int odsazeni = 2) => long.TryParse(Str(klic, odsazeni), out var v) ? v : null;

        public System.Text.Json.Nodes.JsonNode Json() => System.Text.Json.Nodes.JsonNode.Parse(string.Join('\n', radky))!;
    }

    internal static IEnumerable<Polozka> Polozky(string soubor, string popis, Func<string, bool>? predfiltr = null)
    {
        foreach (var radky in Bloky(soubor, popis, predfiltr)) yield return new Polozka(radky);
    }

    internal static IEnumerable<string> PolozkyRadky(string soubor, string popis, Func<string, bool> predfiltr)
    {
        foreach (var radky in Bloky(soubor, popis, predfiltr)) yield return string.Join('\n', radky).TrimEnd(',');
    }

    static IEnumerable<List<string>> Bloky(string soubor, string popis, Func<string, bool>? predfiltr)
    {
        Log($"Čtu {Path.GetFileName(soubor)} ({popis}) …");
        using var fs = File.OpenRead(soubor);
        using var gz = new GZipStream(fs, CompressionMode.Decompress);
        using var sr = new StreamReader(gz, Encoding.UTF8, false, 1 << 20);
        var vPoli = false;
        List<string>? blok = null;
        var shoda = predfiltr is null;
        long pocet = 0;
        string? r;
        while ((r = sr.ReadLine()) is not null)
        {
            if (!vPoli) { if (r.StartsWith("\"položky\"")) vPoli = true; continue; }
            if (blok is null) { if (r == "{") { blok = [r]; shoda = predfiltr is null; } continue; }
            if (r.Length > 0 && r[0] == '}')
            {
                blok.Add("}");
                if (++pocet % 2_000_000 == 0) Log($"  … {pocet:N0} položek, čteno {fs.Position / 1_048_576:N0} / {fs.Length / 1_048_576:N0} MB");
                if (shoda) yield return blok;
                blok = null;
                continue;
            }
            blok.Add(r);
            if (!shoda && predfiltr!(r)) shoda = true;
        }
        Log($"  hotovo, {pocet:N0} položek");
    }
}
