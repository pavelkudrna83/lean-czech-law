using System.Text.RegularExpressions;

namespace PravoLean;

/// <summary>
/// Větná kostra převodu: každý řádek popisu, který něco ukládá, dovoluje, zakazuje nebo určuje, nese kdo, modalitu, úkon
/// a předmět ze společného slovníku a podle potřeby komu, způsob a čas. Díky ní mají různé zákony stejnou podobu
/// a jdou porovnat programem. Zapíná se PRAVO_KOSTRA=1.
/// </summary>
public static partial class Kostra
{
    public static bool Zapnuta => Environment.GetEnvironmentVariable("PRAVO_KOSTRA") == "1";

    /// <summary>Předpona atomu, který ve slovníku chybí. Řádek projde a atom se zapíše jako návrh na doplnění.</summary>
    public const string Navrh = "novy-";

    /// <summary>Modality věty, která nikomu nic neukládá, jen určuje, co platí a co ne (definice, fikce, účinnost, působnost).</summary>
    static readonly HashSet<string> Urcuje = ["plati", "neplati"];

    /// <summary>Kořen úkonů, které nikdo nedělá (povazovat-se, vzniknout, nalezet). Patří právě k větám, které jen něco určují.</summary>
    const string Stav = "byt";

    /// <summary>Osy kostry a osa slovníku, ze které berou atomy. Čas má místo slovníku pevný tvar.</summary>
    public static readonly (string Osa, string Slovnik)[] Osy =
        [("kdo", "kdo"), ("modalita", "modalita"), ("ukon", "ukon"), ("predmet", "predmet"), ("komu", "kdo"), ("zpusob", "zpusob")];

    [GeneratedRegex(@"^(?:(?:do|nejmene|nejvyse|po|pred)-\d+-(?:hodin|dnu|pracovnich-dnu|tydnu|mesicu|let)|bezodkladne|bez-zbytecneho-odkladu|predem|soucasne|kdykoli)$")]
    private static partial Regex CasRe();

    public static bool PlatnyCas(string hodnota) => CasRe().IsMatch(hodnota);

    /// <summary>Jeden řádek kostry i s ustanovením a s číslem řádku popisu. Kdo a ustanovení se dědí z nadřazeného bloku.</summary>
    public sealed record Veta(int Radek, string Ustanoveni, bool VlastniUstanoveni, IReadOnlyDictionary<string, string> Osy)
    {
        public string this[string osa] => Osy.GetValueOrDefault(osa, "");
        public override string ToString() => string.Join(" ", Osy.Select(o => $"{o.Key}..{o.Value}"));
    }

    [GeneratedRegex(@"^(?:FLOW|STARTS WHEN|IF|ELSE IF|ELSE|ON TIMEOUT|ON FAILURE|TRY|FINISH|FAIL|FOR EACH|WHILE|REPEAT|UNTIL|IN PARALLEL|BRANCH|RUN FLOW)(?=\s|$)")]
    private static partial Regex BezKostryRe();

    /// <summary>Řádky popisu, které kostru mít mají: věty a čekání. Podmínky, nadpisy a komentáře ji nemají.</summary>
    static IEnumerable<Veta> Radky(string popis)
    {
        var bloky = new List<(int Uroven, string? Ust, string? Kdo)>();
        var cislo = 0;
        foreach (var radek in popis.Replace("\r", "").Split('\n'))
        {
            cislo++;
            var obsah = radek.Trim();
            if (obsah.Length == 0 || obsah.StartsWith("//", StringComparison.Ordinal)) continue;
            var uroven = radek.Length - radek.TrimStart().Length;
            while (bloky.Count > 0 && bloky[^1].Uroven >= uroven) bloky.RemoveAt(bloky.Count - 1);
            var tagy = Flowbiz.Tagy(obsah).GroupBy(t => t.Klic).ToDictionary(g => g.Key, g => g.First().Hodnota);
            var ust = tagy.GetValueOrDefault("ustanoveni") ?? bloky.Select(b => b.Ust).LastOrDefault(u => u is not null);
            var kdo = tagy.GetValueOrDefault("kdo") ?? bloky.Select(b => b.Kdo).LastOrDefault(k => k is not null);
            bloky.Add((uroven, ust, kdo));
            if (BezKostryRe().IsMatch(obsah)) continue;
            var osy = tagy.Where(t => t.Key == "cas" || Osy.Any(o => o.Osa == t.Key)).ToDictionary(t => t.Key, t => t.Value);
            if (kdo is not null && !Urcuje.Contains(osy.GetValueOrDefault("modalita", ""))) osy["kdo"] = kdo;
            yield return new Veta(cislo, ust ?? "", tagy.ContainsKey("ustanoveni"), osy);
        }
    }

    /// <summary>Věty s kostrou, tedy s modalitou.</summary>
    public static List<Veta> Vety(string popis) => [.. Radky(popis).Where(v => v["modalita"] != "")];

    /// <summary>Chyby brány: řádek bez povinné osy, atom mimo slovník a čas v jiném než pevném tvaru.</summary>
    public static List<string> Kontrola(string popis, Slovnik slovnik)
    {
        var chyby = new List<string>();
        foreach (var v in Radky(popis))
        {
            var urcuje = Urcuje.Contains(v["modalita"]);
            var chybi = Jadro.Where(o => v[o] == "" && !(urcuje && o == "kdo")).ToList();
            if (chybi.Count > 0) chyby.Add($"{v.Radek}: řádek nemá {string.Join(", ", chybi.Select(o => o + ".."))}");
            if (!v.VlastniUstanoveni) chyby.Add($"{v.Radek}: řádek s kostrou nemá vlastní ustanoveni..");
            if (urcuje && v["kdo"] != "") chyby.Add($"{v.Radek}: u modalita..{v["modalita"]} nikdo nic nedělá, kdo.. tam nepatří. Koho se to týká, patří do komu..");
            if (v["ukon"] is { Length: > 0 } u && v["modalita"] != "" && slovnik.Zna("ukon", u) && slovnik.Cesta("ukon", u)[0] == Stav != urcuje)
                chyby.Add(urcuje ? $"{v.Radek}: modalita..{v["modalita"]} chce úkon pod {Stav} (byt, povazovat-se, vztahovat-se, vzniknout, zaniknout, nalezet a další), ne {u}"
                    : $"{v.Radek}: ukon..{u} nikdo nedělá, patří jen k modalita..plati nebo neplati");
            foreach (var (osa, zdroj) in Osy)
                if (v[osa] is { Length: > 0 } a && !slovnik.Zna(zdroj, a) && !(a.StartsWith(Navrh, StringComparison.Ordinal) && osa != "modalita"))
                    chyby.Add($"{v.Radek}: {osa}..{a} ve slovníku není. Použij nejbližší obecnější atom, a když žádný nesedí, napiš {osa}..{Navrh}{a}");
            if (v["cas"] is { Length: > 0 } c && !PlatnyCas(c)) chyby.Add($"{v.Radek}: cas..{c} nemá pevný tvar (například cas..do-15-dnu)");
        }
        return chyby;
    }

    /// <summary>Navržené atomy mimo slovník, každý jednou.</summary>
    public static List<string> Navrhy(string popis) =>
        [.. Vety(popis).SelectMany(v => v.Osy.Where(o => o.Value.StartsWith(Navrh, StringComparison.Ordinal)).Select(o => $"{o.Key}..{o.Value[Navrh.Length..]}")).Distinct().Order(StringComparer.Ordinal)];

    static readonly string[] Jadro = ["kdo", "modalita", "ukon", "predmet"];

    /// <summary>
    /// Shoda dvou převodů téhož textu. Věty se párují uvnitř odstavce podle počtu shodných os jádra. Osa → kolik párů ji má
    /// stejnou (přesně, na kořeni slovníku) z kolika párů, kde ji má aspoň jedna strana.
    /// </summary>
    public sealed record Shoda(int VetA, int VetB, int Paru, int Cele, int CeleKoren, IReadOnlyDictionary<string, (int Presne, int Koren, int Z)> Osy)
    {
        /// <summary>Podíl vět, které mají v druhém převodu protějšek se stejným jádrem.</summary>
        public double CelePodil => VetA + VetB == 0 ? 1 : 2.0 * Cele / (VetA + VetB);
        public double CeleKorenPodil => VetA + VetB == 0 ? 1 : 2.0 * CeleKoren / (VetA + VetB);
        public double ParyPodil => VetA + VetB == 0 ? 1 : 2.0 * Paru / (VetA + VetB);

        public static Shoda operator +(Shoda a, Shoda b) => new(a.VetA + b.VetA, a.VetB + b.VetB, a.Paru + b.Paru, a.Cele + b.Cele, a.CeleKoren + b.CeleKoren,
            a.Osy.ToDictionary(o => o.Key, o => (o.Value.Presne + b.Osy[o.Key].Presne, o.Value.Koren + b.Osy[o.Key].Koren, o.Value.Z + b.Osy[o.Key].Z)));
    }

    static string BezNavrhu(string atom) => atom.StartsWith(Navrh, StringComparison.Ordinal) ? atom[Navrh.Length..] : atom;

    public static Shoda Porovnej(string popisA, string popisB, Slovnik slovnik, bool poOdstavcich = true)
    {
        string Koren(string osa, string atom) => osa == "cas" || atom == "" ? atom : slovnik.Na(Osy.First(o => o.Osa == osa).Slovnik, BezNavrhu(atom), 0);
        string Klic(Veta v) => poOdstavcich ? string.Join("-", v.Ustanoveni.Split('-').Take(v.Ustanoveni.Contains("-odst") ? 2 : 1)) : v.Ustanoveni.Split('-')[0];
        var vsechnyOsy = Osy.Select(o => o.Osa).Append("cas").ToArray();
        var (a, b) = (Vety(popisA), Vety(popisB));
        var pocty = vsechnyOsy.ToDictionary(o => o, _ => (Presne: 0, Koren: 0, Z: 0));
        var (paru, cele, celeKoren) = (0, 0, 0);
        int Skore(Veta x, Veta y) => Jadro.Sum(o => BezNavrhu(x[o]) == BezNavrhu(y[o]) ? 3 : Koren(o, x[o]) == Koren(o, y[o]) ? 1 : 0) * 10 + (x["cas"] == y["cas"] ? 1 : 0);
        foreach (var g in a.GroupBy(Klic))
        {
            var volneB = b.Where(v => Klic(v) == g.Key).ToList();
            var volneA = g.ToList();
            while (volneA.Count > 0 && volneB.Count > 0)
            {
                var (x, y, skore) = volneA.SelectMany(x => volneB.Select(y => (x, y, Skore(x, y)))).MaxBy(p => p.Item3);
                // Dvojice, kterou spojuje nejvýš jedna osa, není tatáž věta.
                if (skore < 40) break;
                volneA.Remove(x);
                volneB.Remove(y);
                paru++;
                if (Jadro.All(o => BezNavrhu(x[o]) == BezNavrhu(y[o]))) cele++;
                if (Jadro.All(o => Koren(o, x[o]) == Koren(o, y[o]))) celeKoren++;
                foreach (var o in vsechnyOsy.Where(o => x[o] != "" || y[o] != ""))
                {
                    var p = pocty[o];
                    pocty[o] = (p.Presne + (BezNavrhu(x[o]) == BezNavrhu(y[o]) ? 1 : 0), p.Koren + (Koren(o, x[o]) == Koren(o, y[o]) ? 1 : 0), p.Z + 1);
                }
            }
        }
        return new Shoda(a.Count, b.Count, paru, cele, celeKoren, pocty);
    }

    /// <summary>kostra-porovnej &lt;složka A&gt; &lt;složka B&gt; [slovník]: shoda dvou převodů stejných kusů (soubory se stejným jménem).</summary>
    public static int PorovnejPrikaz(string[] args)
    {
        var slovnik = Slovnik.Nacti(args.Length > 2 ? args[2] : "formalizace/slovnik-kostra.json");
        Shoda? celkem = null, paragrafy = null;
        var navrhy = new Dictionary<string, int>();
        foreach (var fa in Directory.GetFiles(args[0], "*.flowbiz", SearchOption.AllDirectories).Order(StringComparer.Ordinal))
        {
            var fb = Path.Combine(args[1], Path.GetRelativePath(args[0], fa));
            if (!File.Exists(fb)) continue;
            var (ta, tb) = (File.ReadAllText(fa), File.ReadAllText(fb));
            foreach (var n in Navrhy(ta).Concat(Navrhy(tb))) navrhy[n] = navrhy.GetValueOrDefault(n) + 1;
            var s = Porovnej(ta, tb, slovnik);
            celkem = celkem is null ? s : celkem + s;
            var p = Porovnej(ta, tb, slovnik, poOdstavcich: false);
            paragrafy = paragrafy is null ? p : paragrafy + p;
            Console.WriteLine($"{Path.GetRelativePath(args[0], fa),-32} vět {s.VetA,3}/{s.VetB,3}  spárováno {s.ParyPodil,4:P0}  jádro {s.CelePodil,4:P0}  na kořeni {s.CeleKorenPodil,4:P0}");
        }
        if (celkem is null || paragrafy is null) { Console.WriteLine("Žádný společný kus."); return 1; }
        foreach (var (co, s) in new[] { ("po odstavcích", celkem), ("po paragrafech", paragrafy) })
        {
            Console.WriteLine($"Celkem {co}: vět {s.VetA}/{s.VetB}, spárováno {s.ParyPodil:P0}, celé jádro {s.CelePodil:P0}, na kořeni {s.CeleKorenPodil:P0}");
            foreach (var (osa, (presne, koren, z)) in s.Osy) Console.WriteLine($"  {osa,-9} přesně {(z == 0 ? 1 : (double)presne / z),4:P0}, kořen {(z == 0 ? 1 : (double)koren / z),4:P0} z {z}");
        }
        Console.WriteLine($"Navržené atomy ({navrhy.Count}): " + string.Join(", ", navrhy.OrderByDescending(n => n.Value).ThenBy(n => n.Key, StringComparer.Ordinal).Select(n => $"{n.Key} {n.Value}×")));
        return 0;
    }

    /// <summary>Dvě věty z různých zákonů o téže situaci. Duvod říká, čím se výsledek liší, prázdný znamená, že kostra rozdíl nevidí.</summary>
    public sealed record Dvojice(string ZakonA, Veta A, string ZakonB, Veta B, int Skore, string Duvod);

    static bool Pribuzne(Slovnik s, string osa, string a, string b)
    {
        var zdroj = Osy.First(o => o.Osa == osa).Slovnik;
        var (x, y) = (BezNavrhu(a), BezNavrhu(b));
        return x == y || s.Cesta(zdroj, x).Contains(y) || s.Cesta(zdroj, y).Contains(x);
    }

    static string Rozdil(Veta a, Veta b)
    {
        if (a["modalita"] != b["modalita"]) return "modalita";
        return a["cas"] != b["cas"] && a["cas"] != "" && b["cas"] != "" ? "čas" : "";
    }

    /// <summary>
    /// Dvojice vět z různých zákonů, které mají stejný nebo příbuzný úkon, předmět i aktéra (jeden atom leží na cestě druhého
    /// ke kořeni). Skóre počítá přesné shody, první jsou nejbližší. Věta, která něco určuje, se páruje jen s větou téhož druhu.
    /// </summary>
    public static List<Dvojice> Dvojicky(IReadOnlyList<(string Zakon, Veta Veta)> vety, Slovnik slovnik)
    {
        var vysledek = new List<Dvojice>();
        for (var i = 0; i < vety.Count; i++)
            for (var j = i + 1; j < vety.Count; j++)
            {
                var ((za, a), (zb, b)) = (vety[i], vety[j]);
                if (za == zb || !Pribuzne(slovnik, "predmet", a["predmet"], b["predmet"])) continue;
                if (Urcuje.Contains(a["modalita"]) != Urcuje.Contains(b["modalita"]) || !Pribuzne(slovnik, "ukon", a["ukon"], b["ukon"])) continue;
                if (a["kdo"] != "" && b["kdo"] != "" && !Pribuzne(slovnik, "kdo", a["kdo"], b["kdo"])) continue;
                var skore = new[] { "kdo", "ukon", "predmet", "komu" }.Count(o => a[o] != "" && BezNavrhu(a[o]) == BezNavrhu(b[o]));
                vysledek.Add(new Dvojice(za, a, zb, b, skore, Rozdil(a, b)));
            }
        return [.. vysledek.OrderByDescending(d => d.Skore).ThenByDescending(d => d.Duvod != "")];
    }

    /// <summary>kostra-dvojice &lt;výstup.tsv&gt; &lt;složka zákona s kusy&gt;…: dvojice vět z různých zákonů se stejnou situací.</summary>
    public static int DvojicePrikaz(string[] args)
    {
        var slovnik = Slovnik.Nacti("formalizace/slovnik-kostra.json");
        var vety = args[1..].SelectMany(d => Directory.GetFiles(Path.Combine(d, "kusy"), "kus*.flowbiz").Order(StringComparer.Ordinal)
            .SelectMany(f => Vety(File.ReadAllText(f)).Select(v => ($"{Path.GetFileName(d.TrimEnd('/'))}/{Path.GetFileNameWithoutExtension(f)[3..]}", v)))).ToList();
        var zakony = vety.Select(v => (Zakon: v.Item1.Split('/')[0], v.v, Kus: v.Item1)).ToList();
        var kus = zakony.ToDictionary(z => z.v, z => z.Kus, ReferenceEqualityComparer.Instance);
        var d = Dvojicky([.. zakony.Select(z => (z.Zakon, z.v))], slovnik);
        File.WriteAllLines(args[0], d.Select(x => string.Join("\t", x.Skore, x.Duvod, kus[x.A], x.A.Ustanoveni, kus[x.B], x.B.Ustanoveni, x.A, x.B)));
        Console.WriteLine($"Vět {vety.Count} ze zákonů {zakony.Select(z => z.Zakon).Distinct().Count()}, dvojic {d.Count}, z toho s viditelným rozdílem {d.Count(x => x.Duvod != "")}.");
        return 0;
    }

    /// <summary>Verze pravidel kostry: otisk zadání i se slovníkem. Nese ji každý převedený kus.</summary>
    public static string Otisk(Slovnik slovnik) =>
        Convert.ToHexStringLower(System.Security.Cryptography.SHA256.HashData(System.Text.Encoding.UTF8.GetBytes(VZadani(slovnik))))[..12];

    /// <summary>Část zadání převodu, která kostru popisuje.</summary>
    public static string VZadani(Slovnik slovnik) => $"""
        VĚTNÁ KOSTRA. Různé zákony musí mít po převodu stejnou podobu, aby je program mohl porovnat. Každý řádek popisu, který je
        větou (nezačíná klíčovým slovem), a každý řádek WAIT UNTIL nese proto značky v tomto pořadí:
          ustanoveni..<kotva> kdo..<atom> modalita..<atom> ukon..<atom> predmet..<atom>
        a za nimi podle pravidel níže komu..<atom osy kdo> zpusob..<atom> cas..<tvar>.
        - Kostra popis jen doplňuje, Lean kvůli ní nezkracuj. Každé pravidlo s podmínkou, lhůtou, částkou nebo výčtem má dál vlastní
          funkci v Kroky a v popisu svůj step...
        - Jedna povinnost, jedno oprávnění nebo jeden zákaz je právě jeden řádek. Věta zákona se dvěma úkony jsou dva řádky,
          jeden úkon se neopakuje ve dvou řádcích. Vysvětlivky, které zákon neříká, piš jako komentář //.
        - Řádek má nejpřesnější ustanoveni.., ze kterého pochází (písmeno před odstavcem, odstavec před paragrafem).
        - kdo je ten, kdo úkon dělá nebo má dělat, i když je věta zákona v trpném rodě („rozhodnutí se oznamuje“ dělá orgán,
          „nedotknutelnost může být omezena“ dělá orgán, „svoboda je zaručena“ dělá stát).
        - modalita, rozhoduje slovo zákona, ne tvoje úvaha:
          musi: povinnost, i oznamovací věta typu „úřad rozhodne“, „osoba předloží“.
          smi: může, lze, je oprávněn, má právo, i u orgánu a i s omezením („lze jen prostřednictvím“, „může pouze“).
          nesmi: nesmí, nelze, není možné, nikdo nemůže.
          plati a neplati: nikdo nic nedělá, zákon jen určuje, co je, vzniká, zaniká, náleží, považuje se nebo se použije (plati), nebo
          že to tak není („nevztahuje se“, „nepoužije se“, „nepovažuje se“ je neplati). Úkon je pak vždy ze skupiny byt a kdo se nepíše,
          s ostatními modalitami naopak úkon ze skupiny byt být nesmí.
        - predmet je to, čeho se úkon týká, ne jeho důvod ani následek.
        - komu: jen když příjemce nebo dotčenou osobu jmenuje sama věta zákona, ze které řádek je. Nedomýšlej ho.
        - zpusob: jen když ho věta výslovně nařizuje a je ve slovníku.
        - cas: každá lhůta nebo doba, kterou věta říká číslem, i u plati. Tvar do-15-dnu, nejmene-3-mesicu, nejvyse-1-let, po-10-dnu,
          pred-5-pracovnich-dnu (jednotky hodin, dnu, pracovnich-dnu, tydnu, mesicu, let), nebo bezodkladne,
          bez-zbytecneho-odkladu, predem, soucasne, kdykoli. „Do“ a „nejpozději do“ je do-, „po dobu nejvýše“ je nejvyse-,
          následek po uplynutí doby je po-. Dvě lhůty v jedné větě jsou dva řádky. Slovní číslovku převeď na číslici.
        - Ber nejjemnější atom, který přesně sedí, jinak jeho nadřazený. Jen když nesedí ani žádný kořen osy, napiš
          <osa>..{Navrh}<slovo malými písmeny bez diakritiky s pomlčkami>.
        - Značku actor.. nepiš, nahrazuje ji kdo...
        Příklady:
        Úřad doručí rozhodnutí účastníkovi do vlastních rukou do 15 dnů. ustanoveni..par72-odst1 kdo..spravni-organ modalita..musi ukon..dorucit predmet..rozhodnuti komu..ucastnik zpusob..do-vlastnich-rukou cas..do-15-dnu
        Smlouva neuveřejněná do tří měsíců je zrušena. ustanoveni..par7-odst1 modalita..plati ukon..zaniknout predmet..smlouva cas..po-3-mesicu

        SLOVNÍK:
        {slovnik.VPromptu()}
        """;
}
