// Čisté funkce kontroly: rozbor adres fragmentů e-Sbírky, výběr aktuálního znění
// a textové kontroly. Bez I/O, aby šly testovat samostatně (viz tests/Testy.cs).
using System.Text.RegularExpressions;

namespace PravoLean;

public static partial class Pravidla
{
    [GeneratedRegex(@"^(esel-esb:eli/cz/[a-z0-9]+/\d{4}/[^/]+)(/|$)")]
    private static partial Regex AktRe();

    /// <summary>Z IRI fragmentu ("esel-esb:eli/cz/sb/2012/89/2024-04-01/dokument/...") vrátí IRI aktu ("esel-esb:eli/cz/sb/2012/89").</summary>
    public static string? AktIri(string iri)
    {
        var m = AktRe().Match(iri);
        return m.Success ? m.Groups[1].Value : null;
    }

    static readonly string[] KotvoveUzly = ["par_", "cl_"];

    /// <summary>Z IRI fragmentu vrátí kotvu ve tvaru, jaký používají odkazy ("par_5-odst_1", "cl_2"). Části, hlavy a díly vynechá, frag_ uzly také.</summary>
    public static string? Kotva(string iri)
    {
        var i = iri.IndexOf("/dokument/", StringComparison.Ordinal);
        if (i < 0) return null;
        var casti = iri[(i + "/dokument/".Length)..].Split('/');
        var start = Array.FindIndex(casti, c => KotvoveUzly.Any(c.StartsWith));
        if (start < 0) return null;
        var kotva = casti.Skip(start).Where(c => !c.StartsWith("frag_")).ToArray();
        return kotva.Length == 0 ? null : string.Join("-", kotva);
    }

    /// <summary>Všechny tvary kotvy, kterými se dá na uzel odkázat: celá cesta pod dokumentem (bez „norma" a frag_) i každá její přípona.</summary>
    public static List<string> KandidatniKotvy(string iri)
    {
        var i = iri.IndexOf("/dokument/", StringComparison.Ordinal);
        if (i < 0) return [];
        var casti = iri[(i + "/dokument/".Length)..].Split('/')
            .Where(c => c.Length > 0 && c != "norma" && !c.StartsWith("frag_")).ToArray();
        return Enumerable.Range(0, casti.Length).Select(k => string.Join("-", casti.Skip(k))).ToList();
    }

    /// <summary>Stojí citace předpisu v řetězu „ve znění zákona č. …" ve stejné větě? Takové citace jsou historický výčet novel, ne odkaz.</summary>
    public static bool VeZneniRetezce(string text, string cislo)
    {
        var poz = text.IndexOf(cislo, StringComparison.Ordinal);
        if (poz < 0) return false;
        var ve = text.LastIndexOf("ve znění", poz, StringComparison.Ordinal);
        if (ve < 0) return false;
        var mezi = text[ve..poz];
        return !Regex.IsMatch(mezi, @"(pozdějších předpisů|předpisů pozdějších)|\.\s+\p{Lu}");
    }

    /// <summary>Uvádí text předpis výslovně číslem („č. 137/2006 Sb.")? Odkazy jen názvem („zákon o odpadech") propojuje e-Sbírka sama a může se splést.</summary>
    public static bool CitujeCislo(string text, string citace)
    {
        var cislo = citace.Split(' ')[0];
        return Regex.IsMatch(text, @"(?<![\d/])" + Regex.Escape(cislo) + @"(?!\d)");
    }

    /// <summary>Je to jednorázový zákon na jeden rok (státní rozpočet, státní závěrečný účet)? Formálně zůstává v účinnosti, ale nic dalšího neupravuje.</summary>
    public static bool JeJednorazovy(string? nazev) =>
        nazev is not null && Regex.IsMatch(nazev, @"o\s+státním\s+rozpočtu|státním\s+závěrečném\s+účtu|programu\s+statistických\s+zjišťování\s+na\s+rok|o\s+úpravě\s+náhrady\s+za\s+ztrátu\s+na\s+výdělku|o\s+rozpočtu\s+.*\bna\s+rok\s+\d{4}", RegexOptions.IgnoreCase);

    static readonly Dictionary<string, string> Zkratky = new()
    {
        ["par"] = "§", ["cl"] = "čl.", ["odst"] = "odst.", ["pism"] = "písm.", ["bod"] = "bod", ["veta"] = "věta",
    };

    /// <summary>Lidský zápis kotvy: "par_5-odst_1-pism_c" → "§ 5 odst. 1 písm. c)".</summary>
    public static string Ustanoveni(string? kotva)
    {
        if (string.IsNullOrEmpty(kotva)) return "celý předpis";
        var vysledek = new List<string>();
        foreach (var uzel in kotva.Split('-'))
        {
            var p = uzel.Split('_', 2);
            if (p.Length != 2) { vysledek.Add(uzel); continue; }
            var zkr = Zkratky.GetValueOrDefault(p[0], p[0]);
            vysledek.Add(p[0] == "pism" ? $"{zkr} {p[1]})" : $"{zkr} {p[1]}");
        }
        return string.Join(" ", vysledek);
    }

    [GeneratedRegex(@"^\s*(?:(?:§\s*\d+[a-z]*|čl\.\s*[\dIVXLC]+[a-z]*|\(\s*[\da-z]+\s*\)|[\da-z]+[\.)])\s*)?\(?\s*zrušen[oaáéiy]?\s*\.?\s*\)?\s*\.?\s*$", RegexOptions.IgnoreCase)]
    private static partial Regex ZruseniRe();

    /// <summary>Je text fragmentu jen poznámka o zrušení ustanovení („zrušen.", „Zrušeno")?</summary>
    public static bool JeZruseni(string? text) => text is not null && ZruseniRe().IsMatch(text);

    /// <summary>Vybere znění účinné k danému dni: od ≤ den a (do je null nebo do ≥ den).</summary>
    public static Zneni? AktualniZneni(IEnumerable<Zneni> zneni, DateOnly den) =>
        zneni
            .Where(z => z.Stav == "PUBLIKOV" && !z.NikdyNebylUcinny && z.Od is { } od && od <= den && (z.Do is null || z.Do >= den))
            .OrderByDescending(z => z.Od)
            .FirstOrDefault();

    [GeneratedRegex(@"č\.\s*(\d+)\s*/\s*(\d{4})\s*Sb\.")]
    private static partial Regex CitaceSbRe();

    /// <summary>Čísla předpisů Sbírky zmíněná v textu, například v názvu sněmovního tisku, bez opakování.</summary>
    public static List<string> CitovanePredpisy(string text) =>
        CitaceSbRe().Matches(text).Select(m => $"{m.Groups[1].Value}/{m.Groups[2].Value} Sb.").Distinct().ToList();

    /// <summary>Nejvzdálenější už vyhlášené znění, které teprve nabude účinnosti: obsahuje všechny schválené budoucí změny.</summary>
    public static Zneni? PosledniBudouciZneni(IEnumerable<Zneni> zneni, DateOnly den) =>
        zneni
            .Where(z => z.Stav == "PUBLIKOV" && !z.NikdyNebylUcinny && z.Od is { } od && od > den)
            .OrderByDescending(z => z.Od)
            .FirstOrDefault();

    static readonly Dictionary<string, int> Mesice = new()
    {
        ["ledna"] = 1, ["února"] = 2, ["března"] = 3, ["dubna"] = 4, ["května"] = 5, ["června"] = 6,
        ["července"] = 7, ["srpna"] = 8, ["září"] = 9, ["října"] = 10, ["listopadu"] = 11, ["prosince"] = 12,
    };

    [GeneratedRegex(@"(?<!\d)(\d{1,2})\.\s*(ledna|února|března|dubna|května|června|července|srpna|září|října|listopadu|prosince)(?:\s+(\d{4}))?", RegexOptions.IgnoreCase)]
    private static partial Regex DatumRe();

    /// <summary>Metadata e-Sbírky mají u některých aktů víc záznamů. Platí ten s nejvyšším metadata-id (novější),
    /// starší záznam bez data zrušení by jinak zrušený předpis vydával za účinný.</summary>
    public static bool NovejsiMetadata(long? puvodniId, long? noveId) => puvodniId is null || (noveId ?? 0) > puvodniId;

    /// <summary>Zdroj zanikne nejpozději s cílem (prováděcí vyhláška se ruší spolu se zákonem), takže se odkaz nerozbije.</summary>
    public static bool ZanikneSCilem(DateOnly? zruseniZdroje, DateOnly zruseniCile) => zruseniZdroje is { } z && z <= zruseniCile;

    [GeneratedRegex(@"\b(stanoví|nařizuje|se\s+usnesl[oa]|vyhlašuje)\b")]
    private static partial Regex UvodniSlovesoRe();
    [GeneratedRegex(@"\b(podle|k\s+provedení|na\s+základě)\b")]
    private static partial Regex UvodniZakladRe();

    /// <summary>Úvodní (zmocňovací) věta předpisu: „Ministerstvo stanoví podle § 5 zákona č. …:", „Vláda nařizuje k provedení …:".
    /// Zaznamenává právní základ k době vydání. Když je ten zákon zrušený, nejde o překlep, ale o prováděcí předpis bez zákona.</summary>
    public static bool UvodniVeta(string text)
    {
        var t = text.Trim();
        if (!t.EndsWith(':') || t.Length < 15) return false;
        if (t[0] == '(' || char.IsDigit(t[0]) || char.IsLower(t[0])) return false;
        if (Regex.IsMatch(t, @"\b(vyhláškou|nařízením|předpisem)\b")) return false;
        return UvodniSlovesoRe().IsMatch(t) && UvodniZakladRe().IsMatch(t);
    }

    /// <summary>Cíl byl zrušený už v den účinnosti zdroje nebo dřív, takže zákonodárce odkazoval na staré právo vědomě
    /// (rehabilitace a restituce odkazují na zákony z 50. let, nový zákon na ten, který sám nahradil).</summary>
    public static bool ZrusenUzPredUcinnosti(DateOnly? ucinnostZdroje, DateOnly zruseniCile) => ucinnostZdroje is { } u && zruseniCile <= u;

    /// <summary>Předpis, který jen prohlašuje nebo zřizuje předmět ochrany (chráněné území, léčivý zdroj, ochranné pásmo).
    /// Předmět trvá i po zrušení zákona, podle kterého vznikl (přechodná ustanovení nového zákona), takže zrušený zákon
    /// v úvodní větě není prováděcí předpis bez zákona.</summary>
    public static bool DeklaratorniAkt(string? nazev) => nazev is not null &&
        Regex.IsMatch(nazev, @"\b(kterou|kterým|jímž|jíž)\s+se\s+(prohlašuj|vyhlašuj)\p{L}*|\bo\s+zřízení\s+(chráněn|národní|státní|přírodní|ochrann)|\bo\s+ochranných\s+pásmech|\bo\s+vyhlášení\s+(chráněn|národní|přírodní|ochrann)", RegexOptions.IgnoreCase);

    /// <summary>Stav nálezu ve Sbírce: předpis s chybou se vyhlášeně ruší (zrusi_se), vyhlášené budoucí znění chybu
    /// nemá (opraveno) nebo ji ponechává (trva), nebo předpis žádnou vyhlášenou změnu nemá (bez_novely).</summary>
    public static string StavOpravy(DateOnly? zruseniZdroje, DateOnly den, bool maBudouciZneni, bool trvaVBudoucim) =>
        zruseniZdroje is { } z && z > den ? "zrusi_se" : !maBudouciZneni ? "bez_novely" : trvaVBudoucim ? "trva" : "opraveno";

    /// <summary>Úvodní věta cituje ústavní zákon jako základ působnosti vydavatele („se usneslo podle čl. 121 ústavního zákona …").
    /// Jde o tehdejší pravomoc, ne o zákon, který by předpis prováděl.</summary>
    public static bool UstavniZakladPusobnosti(string text, string druhCile) => druhCile is "ZAKONUST" && UvodniVeta(text);

    /// <summary>Číslo předpisu je součástí názvu jiného předpisu („zákon č. 56/2001 Sb., … a o změně zákona č. 168/1999 Sb."),
    /// takže text na starý předpis neodkazuje.</summary>
    public static bool VNazvuJinehoPredpisu(string text, string cislo)
    {
        var poz = text.IndexOf(cislo, StringComparison.Ordinal);
        if (poz < 0) return false;
        var pred = text[Math.Max(0, poz - 120)..poz];
        return Regex.IsMatch(pred, @"\bo\s+změně(\s+a\s+doplnění)?\s+(zákona|vyhlášky|nařízení(\s+vlády)?)(\s+\p{L}+){0,4}\s+č\.\s*$");
    }

    /// <summary>Druhy předpisů, které se novelizují a mají držet krok s platným právem. Ostatní (nálezy, úplná znění,
    /// sdělení, oznámení, usnesení, rozhodnutí, opatření) jsou texty k době vydání a odkaz na tehdy platné právo je v nich správně.</summary>
    public static bool MeniSeNovelami(string druh) => druh is "ZAKON" or "ZAKONUST" or "VYHLASKA" or "NARIZVLA" or "NARIZENI" or "VYHLASVL" or "OPATRZAK";

    /// <summary>Jestli se v předpisu hledají překlepy a nemožná data. Oprava chyby (OZNREDAK) chybný text cituje schválně.</summary>
    public static bool TextoveKontroly(string druh) => druh != "OZNREDAK";

    [GeneratedRegex(@"§\s*(\d+[a-z]*)")]
    private static partial Regex CisloParagrafuRe();
    [GeneratedRegex(@"odst\.\s*(\d+[a-z]*)")]
    private static partial Regex CisloOdstavceRe();
    [GeneratedRegex(@"písm\.\s*([a-z]+)\)")]
    private static partial Regex PismenoCitaceRe();

    /// <summary>Kotva cíle srovnaná s číslem, které v textu opravdu stojí. Propojení v datech e-Sbírky někdy míří na jiný paragraf nebo odstavec.
    /// Rozsahy („až") a čísla slovem se nechávají, jak jsou.</summary>
    /// <param name="citace">Část textu, kterou odkaz pokrývá, u výčtu i jen samotné číslo.</param>
    /// <param name="text">Celý text ustanovení, ze kterého odkaz vede.</param>
    public static string KotvaPodleCitace(string kotva, string citace, string text)
    {
        if (Regex.IsMatch(citace, @"\baž\b|[–-]")) return kotva;
        var uzly = kotva.Split('-');
        void Srovnej(string druh, Regex re)
        {
            var i = Array.FindLastIndex(uzly, u => u.StartsWith(druh));
            if (i < 0) return;
            var ma = uzly[i][druh.Length..];
            var cisla = re.Matches(citace).Select(m => m.Groups[1].Value).Distinct().ToList();
            if (cisla.Count == 1 && !Regex.IsMatch(citace, $@"(?<![\p{{L}}\d]){Regex.Escape(ma)}(?![\p{{L}}\d])")) uzly[i] = druh + cisla[0];
        }
        Srovnej("par_", CisloParagrafuRe());
        Srovnej("odst_", CisloOdstavceRe());
        Srovnej("pism_", PismenoCitaceRe());
        if (Regex.IsMatch(citace, @"^\d+[a-z]*$") && uzly[^1].Split('_') is ["par" or "odst", var posledni] && posledni != citace)
            uzly[^1] = uzly[^1].Split('_')[0] + "_" + citace;
        // Citace bez paragrafu („b)" z výčtu): paragraf kotvy v textu není a text uvádí jen jeden jiný.
        if (!citace.Contains('§') && uzly.Length > 1 && uzly[0].StartsWith("par_"))
        {
            var vTextu = CisloParagrafuRe().Matches(text).Select(m => m.Groups[1].Value).Distinct().ToList();
            if (vTextu.Count == 1 && vTextu[0] != uzly[0]["par_".Length..]) uzly[0] = "par_" + vTextu[0];
        }
        return string.Join("-", uzly);
    }

    /// <summary>Platné předpisy, o které se zmocňovací věta opírá vedle zrušeného. Novely za „ve znění" se nepočítají.</summary>
    public static List<string> DalsiZakladyZmocneni(string text, string zruseny, Func<string, bool> plati) =>
        CitovanePredpisy(text).Where(c => c != zruseny && !VeZneniRetezce(text, c.Split(' ')[0]) && plati(c)).ToList();

    /// <summary>Najde v textu data, která neexistují („31. dubna", „30. února", „29. února 2023").
    /// Den nad 31 se nehlásí: vzniká z tabulky převedené do textu bez mezer („Praha 8" a „9. prosince" dá „89. prosince").</summary>
    public static List<string> NemoznaData(string text)
    {
        var vysledek = new List<string>();
        foreach (Match m in DatumRe().Matches(text))
        {
            var den = int.Parse(m.Groups[1].Value);
            var mesic = Mesice[m.Groups[2].Value.ToLowerInvariant()];
            int? rok = m.Groups[3].Success ? int.Parse(m.Groups[3].Value) : null;
            var max = mesic == 2 ? (rok is { } r && !DateTime.IsLeapYear(r) ? 28 : 29) : DateTime.DaysInMonth(2001, mesic);
            if (den > 31) continue;
            if (den < 1 || den > max)
                vysledek.Add(rok is null ? $"{den}. {m.Groups[2].Value}" : $"{den}. {m.Groups[2].Value} {rok}");
        }
        return vysledek;
    }

    [GeneratedRegex(@"(?<![\p{L}\d])(\p{L}{2,})\s+(\p{L}+)(?![\p{L}\d)])")]
    private static partial Regex DvojiceRe();

    // Zvratné zájmeno před předložkou („se se souhlasem", „si si") bývá správně.
    static readonly HashSet<string> BezneDvojice = ["se", "si"];

    // Předložky, spojky a podobná slova, jejichž zdvojení je vždy překlep.
    static readonly HashSet<string> FunkcniSlova = ["podle", "dle", "při", "a", "i", "v", "ve", "na", "s", "z", "ze", "k", "ke", "o", "do", "za", "pro", "od", "po", "před", "mezi", "nad", "pod", "u", "že", "aby", "nebo", "anebo", "který", "která", "které", "jako", "jen", "také", "též", "není", "je", "jsou", "být", "tohoto", "této", "tento", "tato", "toto", "jeho", "jejich"];

    [GeneratedRegex(@"(ního|nímu|ních|ními|ého|ému|ých|ými|ské|ský|ská|ského|ném|ným)$")]
    private static partial Regex PridavneJmenoRe();

    // Tabulka převedená do textu bez mezer mezi buňkami dává dlouhá slepená slova a falešná zdvojení.
    public static bool SlepenaTabulka(string text) =>
        text.Split((char[])[' ', '\n', '\t'], StringSplitOptions.RemoveEmptyEntries).Count(s => s.Length >= 22 && s.All(char.IsLetter)) >= 2;

    // Zdvojené podstatné jméno bývá správně („náklady náklady, které…", „Ústavního soudu soudu nižšího stupně"),
    // proto se za chybu počítá jen zdvojené funkční slovo nebo přídavné jméno.
    static bool ZdvojeniJeChyba(string slovo) =>
        FunkcniSlova.Contains(slovo.ToLowerInvariant()) || PridavneJmenoRe().IsMatch(slovo.ToLowerInvariant());

    /// <summary>Najde zdvojená slova („podle podle"). Jen přesně stejný zápis, výčtová písmena „a) a)", čísla a „se se" ignoruje.</summary>
    public static List<string> ZdvojenaSlova(string text)
    {
        var vysledek = new List<string>();
        var pozice = 0;
        while (pozice < text.Length)
        {
            var m = DvojiceRe().Match(text, pozice);
            if (!m.Success) break;
            if (m.Groups[1].Value == m.Groups[2].Value && !BezneDvojice.Contains(m.Groups[1].Value) && ZdvojeniJeChyba(m.Groups[1].Value))
            {
                vysledek.Add(m.Value);
                pozice = m.Index + m.Length;
            }
            else pozice = m.Groups[2].Index;
        }
        return vysledek;
    }

    [GeneratedRegex(@"dosavadní|zrušuj[eí] se|zrušují se|se zrušuj|mění takto|se mění|se doplňuje|se vkládá|se vkládají|se nahrazuj|se připojuj|se zrušuj|zní:|znějí:|ve znění účinném|přechodn[áé]\s+(a\s+\p{L}+\s+)?ustanovení|zrušovací\s+ustanovení|^\s*změn[aeyě]\s+(a\s+doplněn\p{L}*\s+)?(zákona|zákonů|předpis|vyhlášky|nařízení)|\b(byl|byla|bylo|byly)\s+zrušen|přede dnem nabytí účinnosti|ode dne nabytí účinnosti tohoto|řízení zahájen|zůstávají zachován|zůstávají v platnosti|se považuj|podle dřívějších|vydan[éáý] podle zákona|\b(vyhlášen|zřízen|uzavřen)\p{L}*\s+podle|\b(byl|byla|bylo|byly|došlo|nabyl|nabyla|nabylo|vznikl|vznikla|vzniklo|vznikly)-li\b|\bvznikl[aoyé]?\s+podle|\bpřiznan[éáýá]\s+podle|\bpřed\s+\d{1,2}\.\s*\p{L}+\s+\d{4}", RegexOptions.IgnoreCase)]
    private static partial Regex ZamernyRe();

    /// <summary>Text, kde odkaz na zrušený předpis bývá záměrný (přechodná a zrušovací ustanovení, „dosavadní předpisy", novelizační body).</summary>
    public static bool ZamernyOdkazNaZruseny(string? text) => text is not null && ZamernyRe().IsMatch(text);

    // Mezi druhem a slovesem může stát vydavatel („Vyhláška federálního ministerstva dopravy o změně …"). Vydavatel nikdy
    // neobsahuje samostatné „o", takže „Zákon o daních z příjmů a o změně zákona …" zůstane samostatným zákonem.
    [GeneratedRegex(@"^\s*(ústavní\s+zákon|zákon|vyhláška|nařízení(\s+vlády)?|zákonné\s+opatření(\s+senátu)?)(\s+(?!o\s|kter|jímž|jíž)\S+){0,14}?\s*,?\s*(kterým|kterou|jímž|jíž)\s+se\s+(mění|doplňuje|ruší|zrušuj)|^\s*(ústavní\s+zákon|zákon|vyhláška|nařízení(\s+vlády)?)(\s+(?!o\s|kter|jímž|jíž)\S+){0,14}?\s+o\s+(změně|zrušení|doplnění)\b", RegexOptions.IgnoreCase)]
    private static partial Regex NovelaRe();

    /// <summary>Je akt čistá novela („Zákon, kterým se mění zákon …")? Její text po zapracování už nic neupravuje.</summary>
    public static bool JeNovela(string? nazev) => nazev is not null && NovelaRe().IsMatch(nazev);
}

public record Zneni(long DokumentId, DateOnly? Od, DateOnly? Do, bool NikdyNebylUcinny, string Stav);

/// <summary>Ke každému důvodu, proč se odkaz nepočítá jako nález, drží jeden ukázkový odkaz pro web. Vybírá ho z předpisu,
/// kde je odkazů s tím důvodem nejvíc, a přednost mají zákony, které čtenář zná (zrušovací výčet občanského zákoníku řekne víc
/// než výčet v neznámé vyhlášce). Vhodný příklad (konkrétní ustanovení, v textu číslo cíle) má přednost před nevhodným,
/// třeba poznámkou pod čarou. Příklad se sestaví jen u prvního odkazu předpisu, nevhodný se ještě vymění za první vhodný.</summary>
public sealed class PrikladyVyrazeni
{
    sealed class Zaznam { public int Pocet; public required bool Zakon; public bool Vhodny; public required System.Text.Json.Nodes.JsonObject Priklad; }
    readonly Dictionary<string, Dictionary<string, Zaznam>> data = new(StringComparer.Ordinal);

    public void Pridej(string duvod, string predpis, string druh, Func<System.Text.Json.Nodes.JsonObject> priklad, bool vhodny = true)
    {
        if (!data.TryGetValue(duvod, out var podlePredpisu)) data[duvod] = podlePredpisu = new(StringComparer.Ordinal);
        if (!podlePredpisu.TryGetValue(predpis, out var z))
            podlePredpisu[predpis] = z = new Zaznam { Zakon = druh is "ZAKON" or "ZAKONUST", Vhodny = vhodny, Priklad = priklad() };
        else if (vhodny && !z.Vhodny) { z.Vhodny = true; z.Priklad = priklad(); }
        z.Pocet++;
    }

    /// <summary>Důvod → příklad doplněný o <c>v_predpisu</c>, kolik odkazů s tím důvodem vybraný předpis má.</summary>
    public System.Text.Json.Nodes.JsonObject Vyber()
    {
        var vysledek = new System.Text.Json.Nodes.JsonObject();
        foreach (var (duvod, podlePredpisu) in data.OrderBy(x => x.Key, StringComparer.Ordinal))
        {
            var (_, z) = podlePredpisu.OrderByDescending(x => x.Value.Vhodny).ThenByDescending(x => x.Value.Zakon).ThenByDescending(x => x.Value.Pocet).ThenBy(x => x.Key, StringComparer.Ordinal).First();
            var priklad = (System.Text.Json.Nodes.JsonObject)z.Priklad.DeepClone();
            priklad["v_predpisu"] = z.Pocet;
            vysledek[duvod] = priklad;
        }
        return vysledek;
    }
}
