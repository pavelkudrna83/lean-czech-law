// Čtení citací ustanovení z textu předpisu („§ 12 odst. 3 písm. b) zákona č. 40/2009 Sb.", „podle odstavce 3").
// Výsledkem jsou kotvy ve tvaru e-Sbírky (par_12-odst_3-pism_b), které se pak porovnají s osnovou cílového předpisu.
// Citace jen názvem („§ 7 občanského zákoníku") se přeskakují, protože z textu nejde spolehlivě určit, o který předpis jde.
using System.Text;
using System.Text.RegularExpressions;

namespace PravoLean;

/// <summary>Jedna citace ustanovení. Predpis null znamená vlastní předpis, Relativni znamená odkaz vůči místu citace („odstavce 3").</summary>
public sealed record CitaceUst(string Kotva, string? Predpis, bool Relativni, int Pozice)
{
    public string Zapis => Relativni ? "~" + Kotva : $"{Kotva}@{Predpis}";
}

public static partial class Pravidla
{
    const string Cislo = @"\d{1,4}[a-z]{0,2}";
    const string Spojka = @"\s*(?:,|a|nebo|anebo|až|či)\s*";

    [GeneratedRegex(@"§\s*(" + Cislo + @")\b")]
    private static partial Regex ParagrafRe();

    [GeneratedRegex(@"\bčl\.\s*(\d{1,3}[a-z]?)\b")]
    private static partial Regex ClanekRe();

    [GeneratedRegex(@"^" + Spojka + @"(" + Cislo + @")\b(?!\s*(?:Kč|%|let|rok|dn|měs|hod|kg|km|m\b|eur|EUR|tis|mil|ks|osob|°))")]
    private static partial Regex DalsiCisloRe();

    [GeneratedRegex(@"^\s*odst\.\s*(\d{1,3})\b")]
    private static partial Regex OdstavecRe();

    [GeneratedRegex(@"^" + Spojka + @"(\d{1,3})\b(?!\s*(?:Kč|%|let|rok|dn|měs|hod|kg|km|m\b|eur|EUR|tis|mil|ks|osob|°))")]
    private static partial Regex DalsiOdstavecRe();

    [GeneratedRegex(@"^\s*písm\.\s*([a-z]{1,2})\)")]
    private static partial Regex PismenoRe();

    [GeneratedRegex(@"^" + Spojka + @"([a-z]{1,2})\)")]
    private static partial Regex DalsiPismenoRe();

    [GeneratedRegex(@"^\s*,?\s*(?:(?:věty?|větou)\s+(?:první|druhé|třetí|čtvrté|páté|šesté|poslední|před\s+středníkem|za\s+středníkem|za\s+čárkou)|(?:a\s+)?písm\.\s*[a-z]{1,2}\)(?:\s*(?:,|a|nebo|až)\s*[a-z]{1,2}\))*|bod(?:u|ů|y)?\s+\d+[a-z]?\.?(?:\s*(?:,|a|nebo|až)\s*\d+[a-z]?)*|část(?:i)?\s+věty\s+(?:(?:první|druhé|třetí|poslední)\s+)?(?:(?:před|za)\s+(?:středníkem|čárkou|dvojtečkou))?)")]
    private static partial Regex VetaRe();

    [GeneratedRegex(@"^\s*(?:tohoto|této)\s+(?:zákona|zákoníku|nařízení|vyhlášky|opatření|řádu|ústavního\s+zákona|předpisu|zákonného\s+opatření)\b")]
    private static partial Regex TentoPredpisRe();

    [GeneratedRegex(@"^\s*(?:ústavního\s+zákona|zákonného\s+opatření|zákona|vyhlášky|nařízení(?:\s+vlády)?|dekretu)(?:\s+(?:České\s+národní\s+rady|Federálního\s+shromáždění|Předsednictva\s+(?:České\s+národní\s+rady|Federálního\s+shromáždění)|Národního\s+shromáždění|presidenta\s+republiky|prezidenta\s+republiky|Senátu))?\s*č\.\s*(\d+)\s*/\s*(\d{4})\s*Sb\.")]
    private static partial Regex CislovanyPredpisRe();

    [GeneratedRegex(@"^\s*(?:[\p{L}\p{N}.,()]+\s+){0,4}?(?:zákon|zákoník|vyhlášk|nařízen|řád|předpis|ústav|listin|směrnic|úmluv|smlouv|dohod|opatřen|statut|kodex|dekret|zák\.)", RegexOptions.IgnoreCase)]
    private static partial Regex JmennyPredpisRe();

    [GeneratedRegex(@"^\s*(?:\p{Ll}{1,5}\.\s*){2,4}")]
    private static partial Regex ZkratkaPredpisuRe();

    [GeneratedRegex(@"\b(?:zákon\w*|zákoník\w*|vyhlášk\w*|nařízení|řád\w*|předpis\w*|směrnic\w*|Ústav\w*|Listin\w*)\b|\b\p{Ll}{1,3}\.\s*\p{Ll}{1,3}\.\s*ř\.", RegexOptions.IgnoreCase)]
    private static partial Regex PredpisVeVeteRe();

    [GeneratedRegex(@"\b(?:tohoto|této|téhož)\s+\p{L}+")]
    private static partial Regex TentoSlovoRe();

    [GeneratedRegex(@"podle|pokud|který|které|kterého|jestliže|nebo\s+v\s+případě|;")]
    private static partial Regex PreruseniRetezuRe();

    [GeneratedRegex(@"^\s*(?:zní|se\s+(?:zrušuje|zrušují|mění|doplňuje|vkládá|nahrazuje|slova)|včetně\s+nadpisu)")]
    private static partial Regex NovelizacniPokynRe();

    [GeneratedRegex(@"^\d+\)")]
    private static partial Regex PoznamkaRe();

    [GeneratedRegex(@"^\s*(?:,|a|nebo|anebo|až|i|či)?\s*(?:a\s+|nebo\s+)?(?:v|ve|podle|dle|s|se|k|ke|z|ze|do|na)?\s*$")]
    private static partial Regex RetezRe();

    [GeneratedRegex(@"^\s*Ústavy\b")]
    private static partial Regex UstavaRe();

    [GeneratedRegex(@"^\s*Listiny\b")]
    private static partial Regex ListinaRe();

    [GeneratedRegex(@"\bodstav(?:ce|ci|cem|ců|cích|ec)\s+(\d{1,3})\b")]
    private static partial Regex RelOdstavecRe();

    [GeneratedRegex(@"\bpísmen(?:e|a|em|ech|ům|o)?\s+([a-z]{1,2})\)")]
    private static partial Regex RelPismenoRe();

    [GeneratedRegex(@"^\s*(?:§|zákon|zákoník|vyhláš|naříz|téhož|uveden|předch|citovan|tohoto\s+paragrafu|čl\.|článku)", RegexOptions.IgnoreCase)]
    private static partial Regex RelCiziRe();

    enum Cil { Vlastni, Cislovany, Jmenny, Implicitni }

    [GeneratedRegex(@"^\s*(?:,|a|nebo|anebo|i|či)?\s*(?:a\s+|nebo\s+)?(?:v|ve|podle|dle|z|ze|k|ke|s|se)?\s*odstav(?:ce|ci|cem|ců|cích|ec)\s+(\d{1,3})\b")]
    private static partial Regex NavazujiciOdstavecRe();

    [GeneratedRegex(@"[.;]\s+\p{Lu}|;")]
    private static partial Regex KonecVetyRe();

    /// <summary>Citace ustanovení v textu fragmentu. Text v uvozovkách („…“) se přeskakuje, je to citovaný text, ne odkaz.</summary>
    public static List<CitaceUst> CitaceUstanoveni(string text)
    {
        var t = BezUvozovek(text);
        if (Regex.IsMatch(t, @"\p{L}§")) return [];
        var spotrebovano = new bool[t.Length + 1];
        var polozky = new List<(List<string> Kotvy, Cil Cil, string? Predpis, int Od, int Do)>();

        foreach (Match m in ParagrafRe().Matches(t))
        {
            if (spotrebovano[m.Index]) continue;
            var (kotvy, konec) = Struktura(t, m, "par_");
            // „§ 21 odst. 2 a odstavce 3" – navazující odstavec patří ke stejnému paragrafu.
            if (kotvy.Count > 0 && NavazujiciOdstavecRe().Match(t[konec..]) is { Success: true } nm)
            {
                var par = kotvy[0].Split('-')[0];
                var odstavce = new List<string> { nm.Groups[1].Value };
                var poz = Seznam(t, konec + nm.Length, DalsiOdstavecRe(), odstavce);
                var pismena = new List<string>();
                if (PismenoRe().Match(t[poz..]) is { Success: true } pm) { pismena.Add(pm.Groups[1].Value); poz = Seznam(t, poz + pm.Length, DalsiPismenoRe(), pismena); }
                kotvy.AddRange(pismena.Count == 0 || odstavce.Count > 1 ? odstavce.Select(o => $"{par}-odst_{o}") : pismena.Select(p => $"{par}-odst_{odstavce[0]}-pism_{p}"));
                konec = poz;
            }
            for (var i = m.Index; i < konec; i++) spotrebovano[i] = true;
            var (cil, predpis) = UrciCil(t[konec..]);
            polozky.Add((kotvy, cil, predpis, m.Index, konec));
        }

        var vysledek = new List<CitaceUst>();
        // Citace bez určení předpisu převezme cíl nejbližší další citace ve stejné větě, která předpis určuje
        // („§ 5, § 7 odst. 2 a § 9 zákona č. …"). Když žádná taková není, jde o vlastní předpis.
        for (var i = 0; i < polozky.Count; i++)
        {
            if (polozky[i].Cil != Cil.Implicitni) continue;
            var cil = Cil.Vlastni; string? predpis = null; var navazano = false;
            for (var j = i + 1; j < polozky.Count; j++)
            {
                var mezera = t[polozky[j - 1].Do..polozky[j].Od];
                if (mezera.Length > 30 || KonecVetyRe().IsMatch(mezera) || PreruseniRetezuRe().IsMatch(mezera)) break;
                if (polozky[j].Cil != Cil.Implicitni) { cil = polozky[j].Cil; predpis = polozky[j].Predpis; navazano = true; break; }
            }
            if (!navazano)
            {
                // Bez navázání: když věta dál jmenuje jiný předpis, nejde poznat, ke kterému citace patří.
                var konec = KonecVetyRe().Match(t, polozky[i].Do) is { Success: true } kv ? kv.Index : t.Length;
                if (PredpisVeVeteRe().IsMatch(TentoSlovoRe().Replace(t[polozky[i].Do..konec], " "))) cil = Cil.Jmenny;
            }
            polozky[i] = polozky[i] with { Cil = cil, Predpis = predpis };
        }
        foreach (var p in polozky)
        {
            if (p.Cil == Cil.Jmenny) continue;
            foreach (var k in p.Kotvy) vysledek.Add(new CitaceUst(k, p.Cil == Cil.Cislovany ? p.Predpis : null, false, p.Od));
        }

        foreach (Match m in ClanekRe().Matches(t))
        {
            var (kotvy, konec) = Struktura(t, m, "cl_");
            for (var i = m.Index; i < konec; i++) spotrebovano[i] = true;
            var zbytek = t[konec..];
            var predpis = UstavaRe().IsMatch(zbytek) ? "1/1993 Sb." : ListinaRe().IsMatch(zbytek) ? "2/1993 Sb." : null;
            if (predpis is null) continue;
            foreach (var k in kotvy) vysledek.Add(new CitaceUst(k, predpis, false, m.Index));
        }

        var kapitoly = t.Contains("kapitol", StringComparison.OrdinalIgnoreCase);
        var odkazNaBody = false;
        foreach (Match m in RelOdstavecRe().Matches(t))
        {
            if (kapitoly) break;
            if (spotrebovano[m.Index]) continue;
            var odstavce = new List<string> { m.Groups[1].Value };
            var poz = m.Index + m.Length;
            poz = Seznam(t, poz, DalsiOdstavecRe(), odstavce);
            var pismena = new List<string>();
            if (Regex.Match(t[poz..], @"^\s*písm(?:\.|en(?:e|a|em|ech|ům|o)?)\s*([a-z]{1,2})\)") is { Success: true } pm)
            {
                pismena.Add(pm.Groups[1].Value);
                poz = Seznam(t, poz + pm.Length, DalsiPismenoRe(), pismena);
            }
            for (var i = m.Index; i < poz; i++) spotrebovano[i] = true;
            if (Regex.IsMatch(t[poz..], @"^\s*,?\s*bod")) { odkazNaBody = true; continue; }
            if (RelCiziRe().IsMatch(t[poz..])) continue;
            foreach (var o in odstavce)
                if (pismena.Count == 0 || odstavce.Count > 1) vysledek.Add(new CitaceUst($"odst_{o}", null, true, m.Index));
                else foreach (var p in pismena) vysledek.Add(new CitaceUst($"odst_{o}-pism_{p}", null, true, m.Index));
        }

        foreach (Match m in RelPismenoRe().Matches(t))
        {
            if (kapitoly) break;
            if (spotrebovano[m.Index]) continue;
            var pismena = new List<string> { m.Groups[1].Value };
            var poz = Seznam(t, m.Index + m.Length, DalsiPismenoRe(), pismena);
            if (RelCiziRe().IsMatch(t[poz..]) || Regex.IsMatch(t[poz..], @"^\s*(?:odst\.|odstavce|bodu)")) continue;
            foreach (var p in pismena) vysledek.Add(new CitaceUst($"pism_{p}", null, true, m.Index));
        }

        // Relativní odkaz na body („odstavci 1 písm. a) bodu 11") značí strukturu přílohy nebo předpisu EU, relativní odkazy celého textu jsou pak nejisté.
        if (odkazNaBody) vysledek.RemoveAll(c => c.Relativni);
        return vysledek.OrderBy(c => c.Pozice).ToList();
    }

    /// <summary>Paragraf nebo článek s výčty a rozsahy na každé úrovni. Při výčtu na vyšší úrovni se nižší úroveň nečte.</summary>
    static (List<string> Kotvy, int Konec) Struktura(string t, Match m, string uzel)
    {
        var hlavni = new List<string> { m.Groups[1].Value };
        var poz = Seznam(t, m.Index + m.Length, DalsiCisloRe(), hlavni);
        if (hlavni.Count > 1) return (hlavni.Select(h => uzel + h).ToList(), poz);
        var odstavce = new List<string>();
        if (OdstavecRe().Match(t[poz..]) is { Success: true } om)
        {
            odstavce.Add(om.Groups[1].Value);
            poz = Seznam(t, poz + om.Length, DalsiOdstavecRe(), odstavce);
        }
        var pismena = new List<string>();
        if (PismenoRe().Match(t[poz..]) is { Success: true } pm)
        {
            pismena.Add(pm.Groups[1].Value);
            poz = Seznam(t, poz + pm.Length, DalsiPismenoRe(), pismena);
        }
        while (VetaRe().Match(t[poz..]) is { Success: true } vm) poz += vm.Length;
        var zaklad = uzel + hlavni[0];
        if (odstavce.Count == 0) return (pismena.Count == 0 ? [zaklad] : pismena.Select(p => $"{zaklad}-pism_{p}").ToList(), poz);
        if (pismena.Count == 0 || odstavce.Count > 1) return (odstavce.Select(o => $"{zaklad}-odst_{o}").ToList(), poz);
        return (pismena.Select(p => $"{zaklad}-odst_{odstavce[0]}-pism_{p}").ToList(), poz);
    }

    static int Seznam(string t, int poz, Regex dalsi, List<string> seznam)
    {
        while (dalsi.Match(t[poz..]) is { Success: true } d)
        {
            seznam.Add(d.Groups[1].Value);
            poz += d.Length;
        }
        return poz;
    }

    static (Cil, string?) UrciCil(string zbytek)
    {
        if (KonecVetyRe().Match(zbytek) is { Success: true } kv) zbytek = zbytek[..(kv.Index + 1)];
        if (NovelizacniPokynRe().IsMatch(zbytek)) return (Cil.Jmenny, null);
        if (TentoPredpisRe().IsMatch(zbytek)) return (Cil.Vlastni, null);
        if (CislovanyPredpisRe().Match(zbytek) is { Success: true } c) return (Cil.Cislovany, $"{c.Groups[1].Value}/{c.Groups[2].Value} Sb.");
        if (ZkratkaPredpisuRe().IsMatch(zbytek)) return (Cil.Jmenny, null);
        if (PoznamkaRe().IsMatch(zbytek) || JmennyPredpisRe().IsMatch(zbytek)) return (Cil.Jmenny, null);
        if (Regex.IsMatch(zbytek, @"^\s*(?:,|a|nebo|anebo|až|i|či)?\s*(?:a\s+|nebo\s+)?(?:v|ve|podle|dle|s|se|k|ke|z|ze|do|na)?\s*§")) return (Cil.Implicitni, null);
        return (Cil.Implicitni, null);
    }

    /// <summary>Nahradí text v českých uvozovkách mezerami, pozice ostatního textu zůstanou.</summary>
    static string BezUvozovek(string text)
    {
        var sb = new StringBuilder(text);
        var hloubka = 0;
        for (var i = 0; i < sb.Length; i++)
        {
            if (sb[i] == '„') hloubka++;
            else if (sb[i] == '“' && hloubka > 0) { hloubka--; sb[i] = ' '; continue; }
            if (hloubka > 0) sb[i] = ' ';
        }
        return sb.ToString();
    }

    /// <summary>Kotva relativní citace („odstavce 3", „písmene b)") vůči kotvě místa, kde citace stojí. Null, když nejde určit.</summary>
    public static string? RelativniKotva(string? zdroj, string relativni)
    {
        if (zdroj is null) return null;
        var casti = BezPoradi(zdroj).Split('-');
        var h = Array.FindLastIndex(casti, c => c.StartsWith("par_") || c.StartsWith("cl_"));
        if (h < 0) return null;
        var hlava = casti[h];
        var pod = casti.Skip(h + 1).ToArray();
        if (relativni.StartsWith("odst_")) return hlava + "-" + relativni;
        // „písmene b)" jde vztáhnout jen z textu odstavce. Z písmene výčtu míří obvykle na odstavec zmíněný v úvodní větě.
        if (pod.Length == 1 && pod[0].StartsWith("odst_")) return $"{hlava}-{pod[0]}-{relativni}";
        return null;
    }

    [GeneratedRegex(@"^(par_\d+[a-z]*):\d+$")]
    private static partial Regex DuplicitniRe();

    /// <summary>Druhé a další ustanovení se stejným číslem v normativní části předpisu („par_21:2"). Vrací kotvu bez pořadí.</summary>
    /// <summary>Je poslední odstavec nebo písmeno kotvy vidět v textu paragrafu, i když v osnově dat chybí jako samostatný uzel?
    /// Data e-Sbírky občas nechají písmena nebo odstavce slité v textu nadřazeného fragmentu.</summary>
    public static bool VTextuParagrafu(string kotva, IEnumerable<string> texty)
    {
        var posledni = kotva.Split('-')[^1];
        string? vzor = posledni.StartsWith("odst_") ? $@"\({Regex.Escape(posledni[5..])}\)\s"
            : posledni.StartsWith("pism_") ? $@"(?:^|[\s,;:]){Regex.Escape(posledni[5..])}\)\s" : null;
        return vzor is not null && texty.Any(t => Regex.IsMatch(t + " ", vzor));
    }

    /// <summary>Mají dvě sady textů skoro stejná slova (podobnost množin slov aspoň 0,7)?</summary>
    public static bool TemerStejnyText(IEnumerable<string> a, IEnumerable<string> b)
    {
        static HashSet<string> Slova(IEnumerable<string> t) =>
            Regex.Matches(string.Join(" ", t).ToLowerInvariant(), @"\p{L}{3,}").Select(m => m.Value).ToHashSet();
        var (sa, sb) = (Slova(a), Slova(b));
        if (sa.Count == 0 || sb.Count == 0) return false;
        return (double)sa.Intersect(sb).Count() / sa.Union(sb).Count() >= 0.7;
    }

    public static string? DuplicitniUzel(string iri)
    {
        var i = iri.IndexOf("/dokument/norma/", StringComparison.Ordinal);
        if (i < 0) return null;
        foreach (var c in iri[(i + "/dokument/norma/".Length)..].Split('/'))
            if (DuplicitniRe().Match(c) is { Success: true } m) return m.Groups[1].Value;
        return null;
    }

    /// <summary>Kotva bez pořadí duplicitního uzlu („par_21:2-odst_1" → „par_21-odst_1").</summary>
    public static string BezPoradi(string kotva) => Regex.Replace(kotva, @":\d+", "");
}

public static partial class Pravidla
{
    /// <summary>Kotva uzlu a každá její přípona, která začíná paragrafem nebo článkem („cl_1-par_5-odst_2" → i „par_5-odst_2").
    /// Na § uvnitř článku smíšeného zákona se v jeho textu odkazuje bez článku.</summary>
    public static List<string> PriponyKotvy(string iri)
    {
        if (Kotva(iri) is not { } k) return [];
        var casti = k.Split('-');
        return Enumerable.Range(0, casti.Length).Where(i => casti[i].StartsWith("par_") || casti[i].StartsWith("cl_"))
            .Select(i => string.Join("-", casti.Skip(i))).ToList();
    }
}

public static partial class Pravidla
{
    [GeneratedRegex(@"nabýv\w*\s+účinnosti|pozbýv\w*\s+(?:platnosti|účinnosti)|účinnosti\s+dnem|zrušuj\w*\s+se|se\s+zrušuj|ve\s+znění\s+(?:účinném|platném|do)|dosavadní|přechodn", RegexOptions.IgnoreCase)]
    private static partial Regex CasovyKontextRe();

    /// <summary>Text o účinnosti, zrušení nebo přechodu na nové právo: citace v něm míří na znění, které už nemusí platit.</summary>
    public static bool CasovyKontext(string text) => CasovyKontextRe().IsMatch(text);
}
