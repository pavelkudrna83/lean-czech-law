#!/usr/bin/env dotnet
#:property TargetFramework=net10.0
#:property Nullable=enable
#:property ImplicitUsings=enable
#:property PublishAot=false
#:property RollForward=Major
#:include Pravidla.cs
#:include Citace.cs
#:include Puvod.cs
#:include Skupiny.cs
#:include DnesniZneni.cs
// Manažerský souhrn kontroly: čísla, statistiky a nálezy rozdělené podle stavu řešení.
// Každý nález je rozbalovací karta s popisem problému, dopadem, návrhem řešení a stavem v legislativním procesu.
//   dotnet run src/souhrn.cs -- vystup/nalezy.json vystup/souhrn.html
// Volitelný třetí argument je cesta k JSON se stejným obsahem pro web (stránka /failing-state/law):
//   dotnet run src/souhrn.cs -- vystup/nalezy.json vystup/souhrn.html vystup/pravo-souhrn.json
using System.Globalization;
using System.Net;
using System.Text;
using System.Text.Json.Nodes;
using PravoLean;

var vstup = args.Length > 0 ? args[0] : "vystup/nalezy.json";
var vystup = args.Length > 1 ? args[1] : "vystup/souhrn.html";
var vystupJson = args.Length > 2 ? args[2] : null;
var d = JsonNode.Parse(File.ReadAllText(vstup))!;
var cz = CultureInfo.GetCultureInfo("cs-CZ");
string N(long x) => x.ToString("N0", cz);
// Kóduje jen znaky, které mají v HTML význam (< > & " '), české znaky zůstanou čitelné.
var htmlKoder = System.Text.Encodings.Web.HtmlEncoder.Create(System.Text.Unicode.UnicodeRanges.All);
string H(string? s) => htmlKoder.Encode(s ?? "");
long L(JsonNode? n) => n is null ? 0 : n.GetValue<long>();
string S(JsonNode? n) => n?.GetValue<string>() ?? "";
string Dt(string? iso) => DateOnly.TryParse(iso, out var x) ? x.ToString("d. M. yyyy", cz) : "";
string Proc(long a, long z) => z == 0 ? "–" : (100.0 * a / z).ToString("0", cz) + " %";

// Nález, jehož citace nebo odkaz podle programu nesedí s dnešní e-Sbírkou (pravo.cs citace), se nezveřejní ani nepočítá.
// Odkaz na neexistující ustanovení se počítá, ale nezveřejňuje: v kontrolním vzorku byla skutečnou chybou jen 6 z 30 (docs/metoda.md).
string[] nezverejnovane = ["odkaz_na_neexistujici_ustanoveni"];
var vsechny = d["nalezy"]!.AsArray().Select(n => n!).Where(n => !nezverejnovane.Contains(S(n["kategorie"])) && n["citace_chyby"] is not JsonArray { Count: > 0 }).ToList();
string Kat(JsonNode n) => S(n["kategorie"]);
string Verdikt(JsonNode n) => S(n["overeni"]?["verdikt"]);
// Předpis, který se podle svého textu nedá použít na nový případ (pravo.cs pouziti), se ukazuje zvlášť a jeho odkazy se nepočítají.
bool JenMinulost(JsonNode n) => S(n["pouziti"]?["skupina"]) == "minulost";
var minulost = vsechny.Where(JenMinulost).ToList();
// Ostatní nálezy se dělí do skupin (src/Skupiny.cs). Hlavní číslo jsou jen dnešní chyby. Budoucí chyby, záměrné odkazy do zrušeného
// práva a překlepy, které novela neopraví, mají vlastní seznam a vlastní počet.
var den = DateOnly.TryParse(S(d["datum_stavu"]), out var stavKeDni) ? stavKeDni : DateOnly.FromDateTime(DateTime.Today);
var zamernaMista = Skupiny.ZamernaMista(vsechny);
var skupinaNalezu = vsechny.Where(n => !JenMinulost(n)).ToDictionary(n => n, n => Skupiny.Urci(n, Reseni(n), den, zamernaMista));
List<JsonNode> VeSkupine(params string[] klice) => skupinaNalezu.Where(x => klice.Contains(x.Value)).Select(x => x.Key).ToList();
var vyrazene = VeSkupine(Skupiny.Vyrazeno);
var cekaji = VeSkupine(Skupiny.Ceka);
if (cekaji.Count > 0) Console.WriteLine($"Na posudek čeká {cekaji.Count} nálezů, v souhrnu nejsou: {string.Join(", ", cekaji.Select(n => S(n["id"])))}");
var nalezy = VeSkupine(Skupiny.Dnes, Skupiny.Opraveno);
var zvlast = VeSkupine(Skupiny.Brzy, Skupiny.Zamerne, Skupiny.MimoNovelu);
var zverejnene = nalezy.Concat(zvlast).ToList();
string Skupina(JsonNode n) => skupinaNalezu.GetValueOrDefault(n, "");
var pok = d["pokryti"]!;
var vyl = d["vylouceno"]!.AsObject().Select(kv => (kv.Key, L(kv.Value))).ToList();
var pres = d["presnost"]?.AsObject();
(long ok, long z) Pr(string k) => pres?[k] is { } p ? (L(p["spravne"]), L(p["zkontrolovano"])) : (0, 0);
var odkazu = L(pok["zkontrolovano_odkazu"]);
var predpisu = L(pok["zkontrolovano_predpisu"]);
var datumText = Dt(S(d["datum_stavu"]));

string Reseni(JsonNode n)
{
    var r = n["reseni"]?.GetValue<string>();
    if (r is not null) return r;
    var o = S(n["oprava_ve_sbirce"]?["stav"]);
    if (o is "opraveno" or "zrusi_se") return "opraveno";
    if (n["snemovna"] is JsonArray a && a.Count > 0) return "tisk";
    return o == "trva" ? "trva" : "nikdo";
}

var kategorie = new List<(string Klic, string Nazev, string Vysvetleni)>
{
    ("rozbije_se_brzy", "Odkaz se brzy rozbije", "Předpis odkazuje na předpis, jehož zrušení je už schválené."),
    ("zmocneni_ze_zruseneho_predpisu", "Prováděcí předpis bez zákona", "Vyhláška nebo nařízení provádí zákon, který už neplatí, a samo zrušené není."),
    ("odkaz_na_zruseny_predpis", "Odkaz na zrušený předpis", "Předpis odkazuje na předpis, který už neplatí."),
    ("odkaz_na_zruseny_paragraf", "Odkaz na zrušený paragraf", "Předpis odkazuje na paragraf, který už neplatí."),
    ("odkaz_na_neexistujici_ustanoveni", "Odkaz na neexistující ustanovení", "Předpis odkazuje na ustanovení, které v odkazovaném předpisu není."),
    ("duplicitni_ustanoveni", "Dvě ustanovení se stejným číslem", "Předpis obsahuje dva paragrafy se stejným označením."),
    ("zdvojene_slovo", "Překlep v účinném předpisu", "Zdvojené slovo jako „podle podle“."),
    ("nemozne_datum", "Nemožné datum", "Datum, které v kalendáři neexistuje."),
};
// Typ nálezu, který generátor zatím nezná, se ukáže pod svým klíčem. Nález tak nezmizí z některých částí a počty sedí všude.
foreach (var neznamy in zverejnene.Select(Kat).Distinct().Where(k => kategorie.All(x => x.Klic != k)).OrderBy(k => k, StringComparer.Ordinal))
    kategorie.Add((neznamy, neznamy, ""));
string NazevKat(string k) => kategorie.FirstOrDefault(x => x.Klic == k).Nazev ?? k;

var druhy = new Dictionary<string, (string Mnoho, string Kdo)>
{
    ["ZAKON"] = ("zákony", "Parlament, návrh podává vláda nebo poslanci"),
    ["ZAKONUST"] = ("ústavní zákony", "Parlament, třípětinovou většinou"),
    ["NARIZVLA"] = ("nařízení vlády", "vláda, návrh připraví příslušné ministerstvo"),
    ["VYHLASKA"] = ("vyhlášky ministerstev a úřadů", "ministerstvo nebo úřad, který vyhlášku vydal"),
    ["VYHLASVL"] = ("vyhlášky vlády", "vláda"),
    ["SDELENI"] = ("sdělení", "úřad, který sdělení vydal (oprava sdělením o opravě chyby)"),
    ["OZNAMENI"] = ("oznámení", "úřad, který oznámení vydal"),
};
string DruhMnoho(string k) => druhy.TryGetValue(k, out var x) ? x.Mnoho : k.ToLowerInvariant();
string Kdo(string k) => druhy.TryGetValue(k, out var x) ? x.Kdo : "orgán, který předpis vydal";

var oddily = new (string Klic, string Nazev, string Popis, string Trida)[]
{
    ("nikdo", "Bez řešení", "Ve Sbírce nevyšla žádná oprava a Sněmovna neprojednává nic, co by předpis měnilo. Chyba zůstane, dokud se jí někdo neujme.", "o-cervena"),
    ("trva", "Novela vyšla, ale chybu přehlédla", "Předpis už má ve Sbírce vyhlášenou novelu, která teprve nabude účinnosti. Chybu ale ponechává, takže ji autoři novely přehlédli.", "o-oranzova"),
    ("tisk", "Na cestě ve Sněmovně", "Sněmovna projednává návrh, který předpis mění. U každého nálezu je z textu návrhu uvedeno, jestli sahá na vadné místo. Samotná změna předpisu chybu neopravuje.", "o-modra"),
    ("opraveno", "Už opraveno ve Sbírce", "Oprava nebo zrušení předpisu už vyšly ve Sbírce a čekají na účinnost.", "o-zelena"),
};
// Skupiny vedle hlavního čísla.
var skupiny = new (string Klic, string Nazev, string Popis)[]
{
    (Skupiny.Zamerne, "Záměrné odkazy do zrušeného práva", "Platný předpis posílá čtenáře do předpisu, který je zrušený, a podle posouzení to dělá schválně. Nejasnost to je i tak. Občan má znát zákony, které platí dnes, a zrušené ho zajímat nemusí."),
    (Skupiny.Brzy, "Brzy se rozbije", "Odkaz dnes míří na platný předpis, ale jeho zrušení je už schválené. Ještě to není chyba a dá se opravit včas."),
    (Skupiny.MimoNovelu, "Překlepy, které novela neopraví", "Překlepy ve sděleních o mezinárodních smlouvách a v oznámeních úřadů. Tyto dokumenty se nenovelizují, opravit je může jen sdělení o opravě chyby."),
};
// Popisky dlaždic s počty. Jsou to samostatné texty, protože vlastní jména (Sněmovna, Sbírka) mají velké písmeno.
string KpiPopisek(string klic) => klic switch
{
    "nikdo" => "bez řešení",
    "trva" => "novela vyšla, ale chybu přehlédla",
    "tisk" => "na cestě ve Sněmovně",
    "opraveno" => "už opraveno ve Sbírce",
    _ => klic,
};
// "v 1 předpisu", ale "v 2 předpisech", "v 5 předpisech", "v 0 předpisech".
string VPredpisech(long n) => n == 1 ? "v 1 předpisu" : $"v {N(n)} předpisech";
// Shoda s číslovkou: 1 nález, 2 až 4 nálezy, 5 a více nálezů.
string Cislovka(long n, string jeden, string dva, string pet) => n == 1 ? jeden : n is >= 2 and <= 4 ? dva : pet;
int Pocet(string r) => nalezy.Count(n => Reseni(n) == r);
// Hlavní číslo jsou jen dnešní chyby, které ve Sbírce trvají. Opravené už chybou nejsou a ukazují se zvlášť.
var trvajici = nalezy.Where(n => Reseni(n) != "opraveno").ToList();
var predpisuSNalezem = trvajici.Select(n => S(n["zdroj"]?["citace"])).Distinct().Count();

var sb = new StringBuilder();
sb.Append($$$"""
<!DOCTYPE html><html lang="cs"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Kontrola českého práva – souhrn</title>
<style>
:root{--bg:#f6f5f1;--karta:#fff;--text:#1d1d1b;--tlumene:#6b6a65;--linka:#e3e1da;--a:#2f5d8a;--ok:#2e7d4f;--pozor:#b26b00;--zle:#b3261e;--sede:#c9c6bd}
@media (prefers-color-scheme:dark){:root{--bg:#161615;--karta:#21211f;--text:#ecebe6;--tlumene:#a3a19a;--linka:#34332f;--a:#7fb0e0;--ok:#6cc391;--pozor:#e0a54a;--zle:#ef7b72;--sede:#4a4943}}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--text);font:16px/1.5 -apple-system,BlinkMacSystemFont,"Segoe UI",sans-serif}
main{max-width:1080px;margin:0 auto;padding:40px 24px 64px}
h1{font-size:2rem;margin:0 0 4px}h2{font-size:1.3rem;margin:44px 0 6px}h3{font-size:1.05rem;margin:28px 0 10px}
.pod{color:var(--tlumene);margin:0}.drobne{color:var(--tlumene);font-size:.88rem}
.verdikt{margin:24px 0 0;padding:18px 22px;background:var(--karta);border-left:5px solid var(--a);border-radius:8px;font-size:1.05rem}
.kpi{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:12px;margin-top:22px}
.kpi a,.kpi div{display:block;background:var(--karta);border:1px solid var(--linka);border-radius:10px;padding:14px 16px;color:inherit;text-decoration:none}
.kpi a:hover{border-color:var(--a)}
.kpi b{display:block;font-size:1.9rem;line-height:1.1;white-space:nowrap;font-variant-numeric:tabular-nums}.kpi span{color:var(--tlumene);font-size:.85rem}
.kpi .o-cervena b,.o-cervena>summary .pocet{color:var(--zle)}.kpi .o-oranzova b,.o-oranzova>summary .pocet{color:var(--pozor)}
.kpi .o-modra b,.o-modra>summary .pocet{color:var(--a)}.kpi .o-zelena b,.o-zelena>summary .pocet{color:var(--ok)}
table{width:100%;border-collapse:collapse;background:var(--karta);border-radius:10px;overflow:hidden;border:1px solid var(--linka)}
th,td{text-align:left;padding:10px 14px;border-bottom:1px solid var(--linka);vertical-align:top}th{font-size:.82rem;color:var(--tlumene);font-weight:600}
td.c,th.c{text-align:right;font-variant-numeric:tabular-nums}tr.celkem td{font-weight:700}
.stat{display:grid;grid-template-columns:repeat(auto-fit,minmax(460px,1fr));gap:18px}
details{background:var(--karta);border:1px solid var(--linka);border-radius:10px;margin:10px 0}
details>summary{cursor:pointer;padding:12px 16px;list-style:none;display:flex;gap:12px;align-items:baseline}
details>summary::-webkit-details-marker{display:none}
details>summary::before{content:"▸";color:var(--tlumene);transition:transform .15s}
details[open]>summary::before{transform:rotate(90deg)}
details>summary .t{flex:1}details>summary .pocet{font-weight:700;font-variant-numeric:tabular-nums;white-space:nowrap}
details .vnitrek{padding:0 16px 14px 16px}
details details{background:var(--bg);margin:8px 0}
details details details{background:var(--karta)}
.oddil>summary{font-size:1.15rem;font-weight:700;padding:16px 18px}
.oddil>.vnitrek>p{margin:0 0 12px}
dl{display:grid;grid-template-columns:150px 1fr;gap:6px 14px;margin:4px 0 10px}dt{color:var(--tlumene);font-size:.88rem;padding-top:2px}dd{margin:0}
blockquote{margin:8px 0;padding:8px 12px;border-left:3px solid var(--pozor);background:color-mix(in srgb,var(--pozor) 7%,transparent);font-size:.9rem}
.stav{display:inline-block;padding:1px 8px;border-radius:99px;font-size:.78rem;font-weight:600;white-space:nowrap}
.s-ok{background:color-mix(in srgb,var(--ok) 18%,transparent);color:var(--ok)}
.s-pozor{background:color-mix(in srgb,var(--pozor) 18%,transparent);color:var(--pozor)}
.s-sede{background:var(--linka);color:var(--tlumene)}
a{color:var(--a)}ol{padding-left:20px}ol li{margin:6px 0}
.radek{display:grid;grid-template-columns:minmax(0,1fr) 110px;gap:4px 14px;margin:10px 0}
.radek .pruh{grid-column:1/3;height:10px;border-radius:5px;background:var(--linka);overflow:hidden}.radek .pruh i{display:block;height:100%;background:var(--sede)}
.radek em{font-style:normal;text-align:right;font-variant-numeric:tabular-nums;font-weight:600}
@media (max-width:640px){dl{grid-template-columns:1fr}.stat{grid-template-columns:1fr}}
</style></head><body><main>
<h1>Kontrola českého práva</h1>
<p class="pod">Účinné předpisy Sbírky zákonů k {{{datumText}}}. Otevřená data e-Sbírky a Poslanecké sněmovny.</p>
<div class="verdikt">Strojová kontrola prošla předpisů: <b>{{{N(predpisu)}}}</b>, odkazů mezi nimi: <b>{{{N(odkazu)}}}</b>.
Počet problémů, které ve Sbírce trvají: <b>{{{N(trvajici.Count)}}}</b> ({{{VPredpisech(predpisuSNalezem)}}}).
Podle stavu řešení: bez řešení <b>{{{N(Pocet("nikdo"))}}}</b>, novela vyšla, ale chybu přehlédla {{{N(Pocet("trva"))}}}, dotčeno návrhem ve Sněmovně {{{N(Pocet("tisk"))}}}.
Už opraveno ve Sbírce: <b>{{{N(Pocet("opraveno"))}}}</b>.
Mimo toto číslo vedeme {{{string.Join(", ", skupiny.Select(s => $"{char.ToLower(s.Nazev[0], cz)}{s.Nazev[1..]}: <b>{N(VeSkupine(s.Klic).Count)}</b>"))}}}.</div>
<div class="kpi">
<div><b>{{{N(predpisu)}}}</b><span>zkontrolovaných předpisů</span></div>
<div><b>{{{N(trvajici.Count)}}}</b><span>{{{Cislovka(trvajici.Count, "trvající problém", "trvající problémy", "trvajících problémů")}}} {{{VPredpisech(predpisuSNalezem)}}}</span></div>
""");
foreach (var o in oddily)
    sb.Append($"<a class=\"{o.Trida}\" href=\"#{o.Klic}\"><b>{N(Pocet(o.Klic))}</b><span>{H(KpiPopisek(o.Klic))}</span></a>");
foreach (var s in skupiny)
    sb.Append($"<a href=\"#{s.Klic}\"><b>{N(VeSkupine(s.Klic).Count)}</b><span>{H(char.ToLower(s.Nazev[0], cz) + s.Nazev[1..])}</span></a>");
sb.Append("</div>");

// Statistiky
sb.Append("<h2>Statistiky</h2><p class=\"drobne\">Kolik problémů je v jaké kategorii a v jakém stavu řešení.</p>");
sb.Append("<h3>Podle typu problému a stavu řešení</h3><table><tr><th>Typ problému</th>");
// Součet je stejný jako hlavní číslo stránky. Opravené nálezy se do něj nepočítají, proto stojí až za ním.
var sloupce = oddily.Where(o => o.Klic != "opraveno").ToArray();
foreach (var o in sloupce) sb.Append($"<th class=\"c\">{H(o.Nazev)}</th>");
sb.Append("<th class=\"c\">Celkem trvá</th><th class=\"c\">Už opraveno</th></tr>");
foreach (var k in kategorie)
{
    var kn = nalezy.Where(n => Kat(n) == k.Klic).ToList();
    if (kn.Count == 0) continue;
    var opravenych = kn.Count(n => Reseni(n) == "opraveno");
    sb.Append($"<tr><td><b>{H(k.Nazev)}</b><br><span class=\"drobne\">{H(k.Vysvetleni)}</span></td>");
    foreach (var o in sloupce) sb.Append($"<td class=\"c\">{N(kn.Count(n => Reseni(n) == o.Klic))}</td>");
    sb.Append($"<td class=\"c\"><b>{N(kn.Count - opravenych)}</b></td><td class=\"c\">{N(opravenych)}</td></tr>");
}
sb.Append("<tr class=\"celkem\"><td>Celkem</td>");
foreach (var o in sloupce) sb.Append($"<td class=\"c\">{N(Pocet(o.Klic))}</td>");
sb.Append($"<td class=\"c\">{N(trvajici.Count)}</td><td class=\"c\">{N(Pocet("opraveno"))}</td></tr></table>");

sb.Append("<div class=\"stat\"><div><h3>Podle druhu předpisu</h3><table><tr><th>Druh předpisu</th><th class=\"c\">Předpisů s problémem</th><th class=\"c\">Problémů</th><th class=\"c\">Bez řešení</th></tr>");
foreach (var g in trvajici.GroupBy(n => S(n["zdroj"]?["druh"])).OrderByDescending(g => g.Count()))
    sb.Append($"<tr><td>{H(DruhMnoho(g.Key))}</td><td class=\"c\">{N(g.Select(n => S(n["zdroj"]?["citace"])).Distinct().Count())}</td><td class=\"c\">{N(g.Count())}</td><td class=\"c\">{N(g.Count(n => Reseni(n) == "nikdo"))}</td></tr>");
sb.Append("</table></div>");

sb.Append("<div><h3>Jak moc se dá nálezům věřit</h3><table><tr><th>Typ problému</th><th class=\"c\">Ručně ověřeno</th><th class=\"c\">Skutečná chyba</th></tr>");
foreach (var k in kategorie)
{
    var (ok, z) = Pr(k.Klic);
    var poznamka = k.Klic switch
    {
        "zdvojene_slovo" or "nemozne_datum" => "chyba je přímo v textu",
        "odkaz_na_zruseny_predpis" => "u vyhlášek a nařízení většinou chyba, u zákonů často záměr",
        "zmocneni_ze_zruseneho_predpisu" => "nejisté případy posoudí právník",
        _ => ""
    };
    sb.Append($"<tr><td>{H(k.Nazev)}<br><span class=\"drobne\">{H(poznamka)}</span></td><td class=\"c\">{(z > 0 ? N(z) : "–")}</td><td class=\"c\">{(z > 0 ? $"{N(ok)} ({Proc(ok, z)})" : "–")}</td></tr>");
}
sb.Append($"</table><p class=\"drobne\">Ověřoval Claude podle úryvků textu, ne právník. U {N(vyrazene.Count)} nálezů data ze Sbírky dokládají, že chyba nevzniká, v seznamech nejsou. Dalších {N(minulost.Count)} je v předpisech, které se už nedají použít na nový případ.</p></div></div>");

// Trychtýř vyřazených odkazů, zabalený
long Sum(params string[] cast) => vyl.Where(v => cast.Any(c => v.Key.Contains(c))).Sum(v => v.Item2);
var tr = new List<(string Klic, string Popis, long Pocet)>
{
    ("zamerne", "Záměrné odkazy na dřívější právo (přechodná, zrušovací a novelizační místa)", Sum("záměrný", "novelizační", "plánované zrušení", "ve znění", "novela", "cíl byl zrušený", "nenovelizuje", "chráněného", "úvodní věta", "součástí názvu")),
    ("chybi", "Odkazy na ustanovení, která v datech chybí (chyby převodu do e-Sbírky)", Sum("v datech chybí")),
    ("nazvem", "Odkazy jen názvem a předpisy před rokem 1990", Sum("jen názvem", "před rokem 1990")),
};
// Ukázkové odkazy k důvodům vyřazení (Zpracovani.cs, vylouceno_priklady): u každého kroku nejvýš dva, z důvodů s nejvíc
// vyřazenými odkazy. Klíč důvodu nese web v texty.json, duvodText je české znění pro důvody bez klíče.
var castiKroku = new Dictionary<string, string[]>
{
    ["zamerne"] = ["záměrný", "novelizační", "plánované zrušení", "ve znění", "novela", "cíl byl zrušený", "nenovelizuje", "chráněného", "úvodní věta", "součástí názvu"],
    ["chybi"] = ["v datech chybí"],
    ["nazvem"] = ["jen názvem", "před rokem 1990"],
};
string KlicDuvodu(string duvod) => duvod switch
{
    _ when duvod.Contains("(typ fragmentu)") => "zrusovaci_misto",
    _ when duvod.StartsWith("záměrný odkaz na dřívější právo", StringComparison.Ordinal) => "zamerny_text",
    _ when duvod.Contains("jen názvem") => "jen_nazvem",
    _ when duvod.Contains("před rokem 1990") => "pred_1990",
    _ when duvod.Contains("v datech chybí") => "chybi_v_datech",
    _ => "jiny",
};
JsonArray? PrikladyKroku(string klic)
{
    if (!castiKroku.TryGetValue(klic, out var casti) || d["vylouceno_priklady"] is not JsonObject vp) return null;
    var vybrane = vp.Where(kv => casti.Any(c => kv.Key.Contains(c)) && kv.Value is JsonObject)
        .OrderByDescending(kv => vyl.FirstOrDefault(v => v.Key == kv.Key).Item2)
        .ThenByDescending(kv => L(kv.Value!["v_predpisu"]))
        .ThenBy(kv => kv.Key, StringComparer.Ordinal)
        .Take(2)
        .Select(kv =>
        {
            var p = kv.Value!;
            return (JsonNode)new JsonObject
            {
                ["duvod"] = KlicDuvodu(kv.Key), ["duvodText"] = kv.Key,
                ["predpis"] = S(p["zdroj"]?["citace"]), ["nazev"] = S(p["zdroj"]?["nazev"]),
                ["ustanoveni"] = S(p["zdroj"]?["ustanoveni"]), ["text"] = S(p["zdroj"]?["text"]), ["url"] = S(p["zdroj"]?["url"]),
                ["cil"] = S(p["cil"]?["citace"]), ["cilNazev"] = S(p["cil"]?["nazev"]), ["cilUrl"] = S(p["cil"]?["url"]),
                ["vPredpisu"] = L(p["v_predpisu"]),
            };
        }).ToArray();
    return new JsonArray(vybrane);
}
var vporadku = odkazu - tr.Sum(t => t.Pocet) - vsechny.Count;
tr.Insert(0, ("vporadku", "Odkazy na platné předpisy, v pořádku", vporadku));
tr.Add(("nalez", "Zbylo jako nález", vsechny.Count));
var max = (double)Math.Max(1, odkazu);
sb.Append($"<details><summary><span class=\"t\"><b>Jak se z {N(odkazu)} odkazů stane {N(vsechny.Count)} {Cislovka(vsechny.Count, "nález", "nálezy", "nálezů")}</b></span></summary><div class=\"vnitrek\">");
foreach (var (_, popis, pocet) in tr)
    sb.Append($"<div class=\"radek\"><span>{H(popis)}</span><em>{N(pocet)}</em><div class=\"pruh\"><i style=\"width:{Math.Max(0.4, pocet / max * 100).ToString("0.##", CultureInfo.InvariantCulture)}%\"></i></div></div>");
sb.Append("</div></details>");

// Manažerský popis jednoho nálezu
string Cil(JsonNode n) => $"{S(n["cil"]?["citace"])} {S(n["cil"]?["nazev"])}".Trim();
// Text nálezu se skládá z úseků (text, nebo odkaz s adresou). HTML souhrn z nich skládá značky, JSON pro web je posílá
// beze změny a web je vykreslí sám, takže v datech pro web není žádné HTML.
Usek[] CilOdkaz(JsonNode n) => n["cil"]?["url"] is { } u ? [new Usek(Cil(n), S(u))] : [new Usek(Cil(n))];
Usek[] Slozit(params object[] casti) => casti.SelectMany(c => c switch { string t => new[] { new Usek(t) }, Usek[] u => u, _ => throw new ArgumentException("Neznámá část textu.") }).ToArray();
string Html(IEnumerable<Usek> useky) => string.Concat(useky.Select(u => u.Url is null ? H(u.Text) : $"<a href=\"{H(u.Url)}\">{H(u.Text)}</a>"));
JsonArray UsekyJson(IEnumerable<Usek> useky) => new(useky.Select(u => (JsonNode)(u.Url is null
    ? new JsonObject { ["typ"] = "text", ["text"] = u.Text }
    : new JsonObject { ["typ"] = "odkaz", ["text"] = u.Text, ["url"] = u.Url })).ToArray());
(Usek[] Co, string Proc, string Navrh) Popis(JsonNode n)
{
    var kdy = Dt(S(n["zruseno"]?["kdy"]));
    if (Skupina(n) == Skupiny.Zamerne)
        return (
            Slozit("Ustanovení odkazuje na ", CilOdkaz(n), $", který je zrušený od {kdy}. Podle posouzení je odkaz záměrný."),
            "Občan má znát zákony, které platí dnes, a zrušené ho zajímat nemusí. Tady ho ale platný předpis posílá do zrušeného, a je jedno, jestli omylem, nebo schválně.",
            "Napsat pravidlo přímo do platného předpisu, aby se starý předpis nemusel dohledávat.");
    var dalsi = (n["zmocneni_i_podle"] as JsonArray ?? []).Select(z => $"{S(z!["citace"])} {S(z["nazev"])}".Trim()).ToList();
    return Kat(n) switch
    {
        "zmocneni_ze_zruseneho_predpisu" when dalsi.Count > 0 => (
            Slozit("Předpis je vydaný také k provedení ", CilOdkaz(n), $", který {(DateOnly.TryParse(S(n["zruseno"]?["kdy"]), out var zk) && zk > den ? $"se ruší k {kdy}" : $"je zrušený od {kdy}")}. Opírá se ale i o platný předpis: {string.Join(", ", dalsi)}."),
            "Část předpisu, která prováděla zrušený zákon, ztratila oporu. Zbytek platí dál a z textu nejde snadno poznat, co je co.",
            "Při nejbližší novele vypustit zrušený zákon z úvodní věty i ustanovení, která ho prováděla. Posoudit by to měl právník."),
        "odkaz_na_zruseny_predpis" => (
            Slozit("Ustanovení odkazuje na ", CilOdkaz(n), $", který je zrušený od {kdy}."),
            "Kdo se ustanovením řídí, je odkázán na předpis, který už neplatí. Úřady i soudy musí dohledávat, co ho nahradilo, a vzniká prostor pro spory.",
            "Při nejbližší novele nahradit odkaz platným předpisem, nebo ustanovení zrušit, pokud už nemá smysl."),
        "rozbije_se_brzy" => (
            Slozit("Ustanovení odkazuje na ", CilOdkaz(n), $", jehož zrušení je schválené k {kdy}."),
            "Od toho dne bude odkaz mířit na neplatný předpis. Teď se to dá opravit v klidu, potom už jen dodatečně.",
            $"Upravit odkaz novelou, která nabude účinnosti nejpozději {kdy}."),
        "zmocneni_ze_zruseneho_predpisu" => (
            Slozit("Předpis je vydaný k provedení ", CilOdkaz(n), $", který je zrušený od {kdy}. Sám zrušený není."),
            "Prováděcí předpis bez zákona nemá zákonnou oporu. Není jasné, jestli ještě platí a v jakém rozsahu, a adresáti nevědí, jestli se jím mají řídit.",
            "Předpis zrušit, nebo ho vydat znovu podle zákona, který zrušený zákon nahradil. Posoudit by to měl právník."),
        "odkaz_na_neexistujici_ustanoveni" => (
            Slozit(S(n["popis"]).Replace("tohoto předpisu", "téhož předpisu"), " ", CilOdkaz(n)),
            "Odkaz nikam nevede. Kdo se ustanovením řídí, musí hádat, co zákonodárce myslel, a obvykle jde o pozůstatek novely, která ustanovení zrušila nebo přečíslovala.",
            "Při nejbližší novele opravit odkaz na ustanovení, které platí, nebo odkaz vypustit."),
        "duplicitni_ustanoveni" => (
            Slozit(S(n["popis"])),
            "Odkaz na takový paragraf je dvojznačný. Nejde poznat, které z obou ustanovení se myslí.",
            "Přečíslovat jedno z ustanovení novelou, nebo opravit sdělením, pokud jde o chybu při vyhlášení."),
        "zdvojene_slovo" => (
            Slozit($"V textu je {S(n["popis"]).TrimEnd('.').ToLower(cz)}."),
            "Smysl ustanovení to nemění, ale v závazném textu státu jde o chybu, která snižuje jeho důvěryhodnost.",
            "Opravit při nejbližší novele, nebo sdělením o opravě chyby."),
        "nemozne_datum" => (
            Slozit(S(n["popis"])),
            "Datum, které neexistuje, nejde použít pro počítání lhůt ani účinnosti.",
            "Opravit sdělením o opravě chyby."),
        _ => (Slozit(S(n["popis"])), "", "")
    };
}
Usek[] StavText(JsonNode n)
{
    var o = n["oprava_ve_sbirce"];
    var st = S(o?["stav"]);
    var od = Dt(S(o?["zneni_od"]));
    var s = Reseni(n) switch
    {
        "opraveno" when st == "zrusi_se" => $"Předpis s chybou se ruší k {od}.",
        "opraveno" => $"Oprava už vyšla ve Sbírce, účinná od {od}.",
        "trva" => $"Novela účinná od {od} už vyšla, ale chybu ponechává.",
        "tisk" => st == "trva" ? $"Novela účinná od {od} chybu ponechává. Sněmovna ale projednává další návrh, který předpis mění." : "Sněmovna projednává návrh, který předpis mění.",
        _ => "Ve Sbírce ani ve Sněmovně se nic nechystá."
    };
    var textTisku = (n["doklady"]?["tisky"] as JsonArray)?.Where(t => t is not null).ToDictionary(t => t!["tisk"]!.GetValue<int>(), t => S(t!["stav"])) ?? [];
    string Obsah(int cislo) => textTisku.TryGetValue(cislo, out var st) ? st switch
    {
        "nezminuje" => ", text návrhu vadné místo ani zrušený předpis nezmiňuje",
        "zminuje_cil" => ", text návrhu zmiňuje zrušený předpis, ne vadné ustanovení",
        "zminuje_ustanoveni" => ", text návrhu sahá na vadné ustanovení",
        "zminuje_ustanoveni_i_cil" => ", text návrhu sahá na vadné ustanovení a zmiňuje zrušený předpis",
        _ => ", text návrhu se nepodařilo stáhnout"
    } : "";
    if (Skupina(n) == Skupiny.MimoNovelu) s = "Dokument se nenovelizuje. Překlep může opravit jen sdělení o opravě chyby.";
    if (Skupina(n) == Skupiny.Zamerne && Reseni(n) == "trva") s = $"Novela účinná od {od} už vyšla a odkaz na zrušený předpis v textu nechává.";
    var useky = new List<Usek> { new(s) };
    if (n["snemovna"] is JsonArray a && a.Count > 0)
        for (var i = 0; i < a.Count; i++)
        {
            var t = a[i]!;
            useky.Add(new Usek(" "));
            useky.Add(new Usek($"Tisk {t["tisk"]}", S(t["url"])));
            useky.Add(new Usek($" ({S(t["stav"])}{(t["vladni"]?.GetValue<bool>() == true ? ", vládní návrh" : "")}{Obsah(t["tisk"]!.GetValue<int>())})."));
        }
    return useky.ToArray();
}
// Závažnost podle jazykového modelu a ověření nálezu jako klíče, ze kterých se skládají štítky v HTML i v JSON pro web.
string ZavaznostKlic(JsonNode n) => S(n["rozbor"]?["zavaznost"]) is "vysoka" or "stredni" or "nizka" ? S(n["rozbor"]?["zavaznost"]) : "";
string OvereniKlic(JsonNode n) => Verdikt(n) switch
{
    "spravne" => "spravne",
    "nejiste" => "nejiste",
    _ when Kat(n) == "odkaz_na_zruseny_predpis" && S(n["zdroj"]?["druh"]).StartsWith("ZAKON") => "zakony",
    _ => ""
};
string Zavaznost(JsonNode n) => ZavaznostKlic(n) switch
{
    "vysoka" => "<span class=\"stav s-pozor\" title=\"posoudil jazykový model\">závažnost vysoká</span>",
    "stredni" => "<span class=\"stav s-sede\" title=\"posoudil jazykový model\">závažnost střední</span>",
    "nizka" => "<span class=\"stav s-sede\" title=\"posoudil jazykový model\">závažnost nízká</span>",
    _ => ""
};
string Stitek(JsonNode n) => Zavaznost(n) + OvereniKlic(n) switch
{
    "spravne" => "<span class=\"stav s-ok\">ověřeno: skutečná chyba</span>",
    "nejiste" => "<span class=\"stav s-pozor\">ověřeno: nejisté</span>",
    "zakony" => "<span class=\"stav s-sede\">u zákonů ověřit</span>",
    _ => ""
};
// Ustanovení z dat v čitelné podobě: "pril 3 bod 1" -> "příloha 3 bod 1", "cast 3" -> "část 3".
string Cti(string ustanoveni) => System.Text.RegularExpressions.Regex.Replace(ustanoveni, @"\b(pril|cast)\b", m => m.Value == "pril" ? "příloha" : "část");
// Nadpis nálezu jako prostý text: ustanovení a u odkazu cíl, na který míří (předpis a ustanovení, u celého předpisu jen citace).
// U odkazu z celého předpisu je ustanovením cílové ustanovení.
string NadpisNalezu(JsonNode n)
{
    var kde = Cti(S(n["zdroj"]?["ustanoveni"]));
    if (n["cil"] is not { } c) return kde;
    var citace = S(c["citace"]);
    var kam = Cti(S(c["ustanoveni"]));
    if (kde == "celý předpis")
        return $"{(Kat(n) == "zmocneni_ze_zruseneho_predpisu" ? "zmocnění" : "odkaz")}: {kam} {citace}";
    var cil = kam is "" or "celý předpis" ? citace : $"{citace} {kam}";
    return cil.Length == 0 ? kde : kde.Length == 0 ? $"→ {cil}" : $"{kde} → {cil}";
}
// Prováděcí předpis, který se opírá i o platný zákon, není bez zákona.
string NazevNalezu(JsonNode n) => n["zmocneni_i_podle"] is JsonArray { Count: > 0 } ? "Prováděcí předpis zčásti bez zákona" : NazevKat(Kat(n));
void Nalez(JsonNode n)
{
    var z = n["zdroj"]!;
    var (co, proc, _) = Popis(n);
    var duvod = S(n["dopad"]?["duvod"]);
    var nikdoNeresi = n["dopad"]?["nikdo_neresi"]?.GetValue<bool>() == true;
    var text = S(z["text"]);
    if (text.Length > 320) text = text[..320] + "…";
    var nadpis = $"<b>{H(NadpisNalezu(n))}</b>";
    sb.Append($"<details><summary><span class=\"t\">{nadpis} – {H(NazevNalezu(n))}</span>{Stitek(n)}</summary><div class=\"vnitrek\"><dl>")
      .Append($"<dt>Co je špatně</dt><dd>{Html(co)}</dd>")
      .Append($"<dt>Proč to vadí</dt><dd>{H(proc)}</dd>")
      .Append(duvod.Length == 0 ? "" : $"<dt>{(nikdoNeresi ? "Proč je to závažné" : "Proč to není naléhavé")}</dt><dd>{H(duvod)}</dd>")
      .Append($"<dt>Kdo to může opravit</dt><dd>{H(Kdo(S(z["druh"])))}</dd>")
      .Append($"<dt>Stav řešení</dt><dd>{Html(StavText(n))}</dd>");
    if (n["dopad"]?["popis"] is { } dp) sb.Append($"<dt>Dopad v čase</dt><dd>{H(S(dp))}</dd>");
    var r = n["rozbor"];
    if (r?["komu_vadi"] is { } kv) sb.Append($"<dt>Komu to vadí</dt><dd>{H(S(kv))}</dd>");
    if (r?["modelovy_priklad"] is { } mp) sb.Append($"<dt>Příklad</dt><dd>{H(S(mp))}</dd>");
    if (r?["zduvodneni"] is { } zd) sb.Append($"<dt>Posouzení</dt><dd>{H(S(zd))} <span class=\"drobne\">(posoudil jazykový model)</span></dd>");
    var dk = n["doklady"];
    if (dk?["zruseni"] is JsonArray zr && zr.Count > 0)
        sb.Append("<dt>Doklad zrušení</dt><dd>" + string.Join("<br>", zr.Select(x => $"<a href=\"{H(S(x!["url"]))}\">{H(S(x["predpis"]))}, {H(S(x["ustanoveni"]))}</a>{(x["ucinnost_predpisu"] is { } u ? $", účinnost {Dt(S(u))}" : "")}")) + "</dd>");
    else if (S(dk?["zruseni_stav"]) == "nedohledano") sb.Append("<dt>Doklad zrušení</dt><dd>Zrušující ustanovení se v textu Sbírky nepodařilo dohledat, datum je jen z metadat.</dd>");
    if (dk?["nastupce"] is JsonArray na && na.Count > 0)
        sb.Append("<dt>Možný nástupce</dt><dd>" + string.Join("<br>", na.Select(x => $"<a href=\"{H(S(x!["url"]))}\">{H(S(x["predpis"]))} {H(S(x["nazev"]))}</a>")) + "</dd>");
    if (n["puvod"]?["popis"] is { } pu) sb.Append($"<dt>Kdo chybu způsobil</dt><dd>{H(S(pu))}</dd>");
    if (n["lean"]?["tvrzeni"] is { } lt) sb.Append($"<dt>Důkaz</dt><dd>{H(S(lt))} <span class=\"drobne\">(ověřeno v Lean 4, věta {H(S(n["lean"]?["veta"]))})</span></dd>");
    if (n["overeni"]?["duvod"] is { } du) sb.Append($"<dt>Ruční ověření</dt><dd>{H(S(du))}</dd>");
    sb.Append("</dl>");
    if (text.Length > 0) sb.Append($"<blockquote>{H(text)}</blockquote>");
    sb.Append($"<p class=\"drobne\"><a href=\"{H(S(z["url"]))}\">Ustanovení v e-Sbírce</a> · nález {H(S(n["id"]))}</p></div></details>");
}

// Seznam nálezů: typ problému → předpis → nález
void Strom(List<JsonNode> seznam)
{
    foreach (var k in kategorie)
    {
        var kn = seznam.Where(n => Kat(n) == k.Klic).ToList();
        if (kn.Count == 0) continue;
        var predpisy = kn.GroupBy(n => S(n["zdroj"]?["citace"])).OrderByDescending(g => g.Count()).ThenBy(g => g.Key).ToList();
        sb.Append($"<details><summary><span class=\"t\"><b>{H(k.Nazev)}</b> <span class=\"drobne\">{H(k.Vysvetleni)}</span></span><span class=\"pocet\">{N(kn.Count)} {VPredpisech(predpisy.Count)}</span></summary><div class=\"vnitrek\">");
        foreach (var g in predpisy)
        {
            var z = g.First()["zdroj"]!;
            sb.Append($"<details><summary><span class=\"t\">{H(g.Key)} <b>{H(S(z["nazev"]))}</b> <span class=\"drobne\">{H(DruhMnoho(S(z["druh"])))}</span></span><span class=\"pocet\">{N(g.Count())}</span></summary><div class=\"vnitrek\">");
            foreach (var n in g.OrderByDescending(n => n["dopad"]?["nikdo_neresi"]?.GetValue<bool>() == true)) Nalez(n);
            sb.Append("</div></details>");
        }
        sb.Append("</div></details>");
    }
}
// Oddíly podle stavu řešení
foreach (var o in oddily)
{
    var on = nalezy.Where(n => Reseni(n) == o.Klic).ToList();
    sb.Append($"<details class=\"oddil {o.Trida}\" id=\"{o.Klic}\"{(o.Klic == "nikdo" ? " open" : "")}><summary><span class=\"t\">{H(o.Nazev)}</span><span class=\"pocet\">{N(on.Count)}</span></summary><div class=\"vnitrek\"><p>{H(o.Popis)}</p>");
    Strom(on);
    sb.Append("</div></details>");
}
foreach (var s in skupiny)
{
    var sn = VeSkupine(s.Klic);
    sb.Append($"<details class=\"oddil\" id=\"{s.Klic}\"><summary><span class=\"t\">{H(s.Nazev)}</span><span class=\"pocet\">{N(sn.Count)}</span></summary><div class=\"vnitrek\"><p>{H(s.Popis)}</p>");
    Strom(sn);
    sb.Append("</div></details>");
}

sb.Append($$$"""
<h2>Co z toho plyne</h2>
<ol>
<li><b>Většinu chyb nikdo neřeší.</b> {{{N(Pocet("nikdo"))}}} z {{{N(trvajici.Count)}}} trvajících problémů nemá opravu ve Sbírce ani návrh ve Sněmovně.</li>
<li><b>Novely chyby přehlížejí.</b> U {{{N(Pocet("trva"))}}} problémů mezitím vyšla novela předpisu, ale chybu přehlédla.</li>
<li><b>Nejcennější je hlídání budoucnosti.</b> {{{N(VeSkupine(Skupiny.Brzy).Count)}}} nálezů se teprve stane chybou. Odkazy, které se rozbijí plánovaným zrušením předpisu, jdou opravit dřív, než způsobí problém.</li>
<li><b>Kontrola je levná a opakovatelná.</b> Data e-Sbírky obsahují odkazy už propojené, takže samotné hledání chyb nepotřebuje jazykový model. Ten jen posuzuje nalezené chyby, a kontrola tak může běžet každý den.</li>
</ol>
<h2>Co chystáme dál</h2>
<ul>
<li><b>Jiné cesty ze slepé uličky.</b> Ověříme, jestli odkaz na zrušený předpis neopravuje převodní ustanovení („odkazem na X se rozumí odkaz na Y“) nebo přímo použitelné nařízení EU.</li>
<li><b>Obecní a krajské vyhlášky.</b> Státní předpisy jsou zkontrolované všechny. Dál přijdou vyhlášky obcí a krajů ze Sbírky právních předpisů územních samosprávných celků, nejdřív vzorek obcí, pak postupně kraj po kraji.</li>
<li><b>Návrhy v připomínkovém řízení.</b> Zjistíme, jestli opravu nechystá ministerstvo v návrhu, který ještě nedošel do Sbírky ani do Sněmovny.</li>
<li><b>Veřejné nálezy a případy ombudsmana.</b> Zprávy veřejného ochránce práv přiřadíme k předpisům, kterých se týkají. O data nejdřív požádáme jeho kancelář.</li>
<li><b>Ruční ověření.</b> Nálezy s vysokou závažností a nejisté nálezy projdeme ručně.</li>
<li><b>Denní běh.</b> Kontrola poběží každý den a stránka ukáže, co přibylo a co se opravilo.</li>
</ul>
<p class="drobne">Technický seznam všech nálezů: <a href="prehled.html">prehled.html</a>. Spolehlivost je změřena ručním posouzením náhodného vzorku nálezů.</p>
</main></body></html>
""");
// Soubory se nejdřív celé zapíšou vedle cílových pod dočasným jménem a pak se přejmenují, takže čtenář (web) nikdy neuvidí
// napůl zapsaný soubor. Když zápis selže, dočasné soubory se smažou a cílové zůstanou, jaké byly.
var zapis = new List<(string Cil, string Tmp)> { (vystup, vystup + ".tmp-" + Guid.NewGuid().ToString("N")) };
if (vystupJson is not null) zapis.Add((vystupJson, vystupJson + ".tmp-" + Guid.NewGuid().ToString("N")));
try
{
    File.WriteAllText(zapis[0].Tmp, sb.ToString());
    if (vystupJson is not null)
        File.WriteAllText(zapis[1].Tmp, SouhrnJson().ToJsonString(new System.Text.Json.JsonSerializerOptions { Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
    foreach (var (cil, tmp) in zapis) File.Move(tmp, cil, overwrite: true);
}
finally
{
    foreach (var (_, tmp) in zapis) if (File.Exists(tmp)) File.Delete(tmp);
}
Console.WriteLine($"Souhrn: {vystup}" + (vystupJson is null ? "" : $", JSON pro web: {vystupJson}"));
return;

// Stejný obsah jako HTML souhrn ve strojově čitelné podobě pro web. Texty s odkazy (co je špatně, stav řešení) jsou hotové
// úryvky HTML ze stejných funkcí jako v souhrnu, ostatní pole jsou prostý text. Názvy typů, oddílů a druhů předpisů
// nesou jen klíče, jejich znění si doplní web ve svých jazycích.
JsonObject SouhrnJson()
{
    JsonObject Rozpis(IEnumerable<JsonNode> ns) => new(oddily.Select(o => KeyValuePair.Create(o.Klic, (JsonNode?)(long)ns.Count(n => Reseni(n) == o.Klic))));
    void Dopln(JsonObject o, string klic, string? hodnota) { if (!string.IsNullOrEmpty(hodnota)) o[klic] = hodnota; }

    JsonObject Doklad(JsonNode p)
    {
        var o = new JsonObject { ["vysvetleni"] = S(p["vysvetleni"]), ["url"] = S(p["url"]) };
        Dopln(o, "ustanoveni", S(p["ustanoveni"]));
        Dopln(o, "text", S(p["text"]));
        Dopln(o, "podle", S(p["podle"]));
        return o;
    }

    JsonObject NalezJson(JsonNode n)
    {
        var z = n["zdroj"]!;
        var dopad = n["dopad"];
        var r = n["rozbor"];
        var dk = n["doklady"];
        var (co, proc, _) = Popis(n);
        var text = S(z["text"]);
        if (text.Length > 320) text = text[..320] + "…";
        var o = new JsonObject { ["id"] = S(n["id"]), ["nadpis"] = NadpisNalezu(n), ["typ"] = Kat(n), ["druh"] = S(z["druh"]), ["co"] = UsekyJson(co), ["stav"] = UsekyJson(StavText(n)) };
        // Filtry na webu: fáze opravy (nikdo, trva, ceka, ted, po, opraveno) a příčina. Chyby stejného typu se stejným cílem mají
        // v jednom předpisu jednu příčinu, například 35 odkazů na jeden zrušený předpis.
        o["faze"] = n["faze"] is { } fz ? S(fz) : Reseni(n) == "tisk" ? "ceka" : Reseni(n);
        Dopln(o, "pricina", S(n["cil"]?["citace"]));
        // Vlastní „proč to vadí“, když pro nález neplatí obecné vysvětlení typu z procVadi.
        if (Skupina(n) == Skupiny.Zamerne || n["zmocneni_i_podle"] is JsonArray { Count: > 0 }) Dopln(o, "proc", proc);
        if (n["zmocneni_i_podle"] is JsonArray { Count: > 0 } dz) o["zmocneniIPodle"] = dz.DeepClone();
        Dopln(o, "zavaznost", ZavaznostKlic(n));
        Dopln(o, "overeni", OvereniKlic(n));
        // Z textu nejde poznat, jestli se předpis ještě použije na nový případ.
        if (S(n["pouziti"]?["skupina"]) == "nejiste") o["pouziti"] = Doklad(n["pouziti"]!);
        Dopln(o, "duvod", S(dopad?["duvod"]));
        if (S(dopad?["duvod"]).Length > 0) o["naleha"] = dopad?["nikdo_neresi"]?.GetValue<bool>() == true;
        // Pole pro řazení na webu: zda to nikdo neřeší a od kdy odkaz míří na zrušený předpis (datum ISO, jen když ho nález má).
        o["nikdoNeresi"] = dopad?["nikdo_neresi"]?.GetValue<bool>() == true;
        if (DateOnly.TryParse(S(dopad?["od"]), out var od)) o["od"] = od.ToString("yyyy-MM-dd");
        Dopln(o, "dopad", dopad?["popis"] is { } dp ? S(dp) : null);
        Dopln(o, "komuVadi", r?["komu_vadi"] is { } kv ? S(kv) : null);
        Dopln(o, "priklad", r?["modelovy_priklad"] is { } mp ? S(mp) : null);
        Dopln(o, "posouzeni", r?["zduvodneni"] is { } zd ? S(zd) : null);
        Dopln(o, "puvod", n["puvod"]?["popis"] is { } pu ? S(pu) : null);
        if (n["lean"] is { } ln) o["lean"] = new JsonObject { ["veta"] = S(ln["veta"]), ["tvrzeni"] = S(ln["tvrzeni"]) };
        if (dk?["zruseni"] is JsonArray zr && zr.Count > 0)
            o["zruseni"] = new JsonArray(zr.Select(x =>
            {
                var j = new JsonObject { ["url"] = S(x!["url"]), ["predpis"] = S(x["predpis"]), ["ustanoveni"] = S(x["ustanoveni"]) };
                if (x["ucinnost_predpisu"] is { } u) j["ucinnost"] = Dt(S(u));
                return (JsonNode)j;
            }).ToArray());
        else if (S(dk?["zruseni_stav"]) == "nedohledano") o["zruseniNedohledano"] = true;
        if (dk?["nastupce"] is JsonArray na && na.Count > 0)
            o["nastupce"] = new JsonArray(na.Select(x => (JsonNode)new JsonObject { ["url"] = S(x!["url"]), ["predpis"] = S(x["predpis"]), ["nazev"] = S(x["nazev"]) }).ToArray());
        Dopln(o, "overeniDuvod", n["overeni"]?["duvod"] is { } du ? S(du) : null);
        Dopln(o, "text", text);
        o["url"] = S(z["url"]);
        return o;
    }

    JsonArray TypyJson(List<JsonNode> seznam)
    {
    var typy = new JsonArray();
    foreach (var k in kategorie)
    {
        var kn = seznam.Where(n => Kat(n) == k.Klic).ToList();
        if (kn.Count == 0) continue;
        var predpisy = new JsonArray();
        var skupiny = kn.GroupBy(n => S(n["zdroj"]?["citace"])).OrderByDescending(g => g.Count()).ThenBy(g => g.Key).ToList();
        foreach (var g in skupiny)
        {
            var z = g.First()["zdroj"]!;
            predpisy.Add(new JsonObject
            {
                ["citace"] = g.Key, ["nazev"] = S(z["nazev"]), ["druh"] = S(z["druh"]), ["pocet"] = g.Count(),
                ["nalezy"] = new JsonArray(g.OrderByDescending(n => n["dopad"]?["nikdo_neresi"]?.GetValue<bool>() == true).Select(n => (JsonNode)NalezJson(n)).ToArray()),
            });
        }
        typy.Add(new JsonObject { ["typ"] = k.Klic, ["pocet"] = kn.Count, ["predpisu"] = skupiny.Count, ["predpisy"] = predpisy });
    }
        return typy;
    }

    var oddilyJson = new JsonArray();
    foreach (var o in oddily)
    {
        var on = nalezy.Where(n => Reseni(n) == o.Klic).ToList();
        oddilyJson.Add(new JsonObject { ["klic"] = o.Klic, ["trida"] = o.Trida, ["pocet"] = on.Count, ["typy"] = TypyJson(on) });
    }
    // Skupiny vedle hlavního čísla mají stejný strom jako oddíly, takže je web vykreslí stejně.
    var skupinyJson = new JsonArray();
    foreach (var s in skupiny)
    {
        var sn = VeSkupine(s.Klic);
        skupinyJson.Add(new JsonObject
        {
            ["klic"] = s.Klic, ["pocet"] = sn.Count, ["mist"] = sn.Select(Skupiny.Misto).Distinct().Count(),
            ["predpisu"] = sn.Select(n => S(n["zdroj"]?["citace"])).Distinct().Count(), ["typy"] = TypyJson(sn),
        });
    }

    var typyStat = new JsonArray();
    foreach (var k in kategorie)
    {
        var kn = nalezy.Where(n => Kat(n) == k.Klic).ToList();
        if (kn.Count == 0) continue;
        typyStat.Add(new JsonObject { ["typ"] = k.Klic, ["reseni"] = Rozpis(kn), ["celkem"] = kn.Count, ["trvajicich"] = kn.Count(n => Reseni(n) != "opraveno") });
    }
    var druhyStat = new JsonArray();
    foreach (var g in nalezy.GroupBy(n => S(n["zdroj"]?["druh"])).OrderByDescending(g => g.Count()))
        druhyStat.Add(new JsonObject
        {
            ["druh"] = g.Key, ["predpisu"] = g.Select(n => S(n["zdroj"]?["citace"])).Distinct().Count(),
            ["problemu"] = g.Count(), ["nikdo"] = g.Count(n => Reseni(n) == "nikdo"),
        });
    var spolehlivost = new JsonArray();
    foreach (var k in kategorie)
    {
        var (ok, zk) = Pr(k.Klic);
        spolehlivost.Add(new JsonObject { ["typ"] = k.Klic, ["zkontrolovano"] = zk, ["spravne"] = ok });
    }
    // Vysvětlení "Proč to vadí" je pro typ problému vždy stejné, proto je v tabulce typů a ne u každého nálezu.
    var vysvetleni = new JsonObject();
    foreach (var k in kategorie)
        if ((nalezy.FirstOrDefault(n => Kat(n) == k.Klic && n["zmocneni_i_podle"] is null) ?? zverejnene.FirstOrDefault(n => Kat(n) == k.Klic)) is { } prvni) vysvetleni[k.Klic] = Popis(prvni).Proc;
    var kdoOpravi = new JsonObject();
    foreach (var dr in zverejnene.Select(n => S(n["zdroj"]?["druh"])).Distinct()) kdoOpravi[dr] = Kdo(dr);

    var formalizace = FormalizaceProWeb(Environment.GetEnvironmentVariable("PRAVO_FORMALIZACE") ?? "formalizace", S(d["datum_stavu"]));

    // Zařazení předpisů (příkaz pravo.cs zarazeni). Posílají se jen předpisy, které mají zveřejněný nález nebo jsou převedené do logiky.
    var zarazeni = d["zarazeni"]?.DeepClone().AsObject();
    if (zarazeni?["predpisy"] is JsonObject zp)
    {
        var citaceNaWebu = zverejnene.Select(n => S(n["zdroj"]?["citace"])).Concat(formalizace.Select(f => S(f!["predpis"]))).ToHashSet();
        foreach (var klic in zp.Select(x => x.Key).Where(k => !citaceNaWebu.Contains(k)).ToList()) zp.Remove(klic);
    }

    var souhrnJson = new JsonObject
    {
        ["datum"] = S(d["datum_stavu"]),
        ["predpisu"] = predpisu,
        ["odkazu"] = odkazu,
        ["problemu"] = trvajici.Count,
        ["problemuVcetneOpravenych"] = nalezy.Count,
        ["predpisuSNalezem"] = predpisuSNalezem,
        ["zamernych"] = vyrazene.Count,
        ["nejistePouziti"] = trvajici.Count(n => S(n["pouziti"]?["skupina"]) == "nejiste"),
        ["minulost"] = new JsonArray(minulost.GroupBy(n => S(n["zdroj"]?["citace"])).OrderByDescending(g => g.Count()).ThenBy(g => g.Key, StringComparer.Ordinal).Select(g =>
        {
            var z = g.First()["zdroj"]!;
            return (JsonNode)new JsonObject
            {
                ["citace"] = g.Key, ["nazev"] = S(z["nazev"]), ["druh"] = S(z["druh"]), ["pocet"] = g.Count(), ["doklad"] = Doklad(g.First()["pouziti"]!),
                ["zruseni"] = S(g.First()["pouziti"]?["zruseni"]) is { Length: > 0 } zr ? zr : null,
                ["odkazujici"] = g.First()["pouziti"]?["odkazujici"]?.DeepClone(),
                ["zavazky"] = g.First()["pouziti"]?["zavazky"] is JsonObject zv ? new JsonObject { ["do"] = S(zv["do"]), ["co"] = S(zv["co"]) } : null,
                ["cile"] = new JsonArray(g.Select(n => S(n["cil"]?["citace"])).Where(c => c.Length > 0).Distinct().Order(StringComparer.Ordinal).Select(c => (JsonNode)c).ToArray()),
            };
        }).ToArray()),
        ["reseni"] = Rozpis(nalezy),
        ["statistiky"] = new JsonObject { ["typy"] = typyStat, ["druhy"] = druhyStat, ["spolehlivost"] = spolehlivost },
        ["trychtyr"] = new JsonArray(tr.Select(t =>
        {
            var krok = new JsonObject { ["klic"] = t.Klic, ["pocet"] = t.Pocet };
            if (PrikladyKroku(t.Klic) is { Count: > 0 } pk) krok["priklady"] = pk;
            return (JsonNode)krok;
        }).ToArray()),
        ["nalezuVse"] = vsechny.Count,
        ["procVadi"] = vysvetleni,
        ["kdoOpravi"] = kdoOpravi,
        ["oddily"] = oddilyJson,
        ["skupiny"] = skupinyJson,
        ["formalizace"] = formalizace,
        ["pokryti"] = Path.Combine(Environment.GetEnvironmentVariable("PRAVO_FORMALIZACE") ?? "formalizace", "vrstvy.json") is var vrstvy && File.Exists(vrstvy) ? JsonNode.Parse(File.ReadAllText(vrstvy)) : null,
        ["zakony"] = ZakonyProWeb(Environment.GetEnvironmentVariable("PRAVO_ZAKONY") ?? Path.Combine(Path.GetDirectoryName(Path.GetFullPath(vstup))!, "zakony.json"),
            trvajici.GroupBy(n => S(n["zdroj"]?["citace"])).ToDictionary(g => g.Key, g => g.Count())),
    };
    if (zarazeni is not null) souhrnJson["zarazeni"] = zarazeni;
    // Denní dávky změn (příkaz pravo.cs davky) pro stránku změn na webu, nejnovější den první.
    if (Environment.GetEnvironmentVariable("PRAVO_DAVKY") is { Length: > 0 } davky && File.Exists(davky))
        souhrnJson["davky"] = JsonNode.Parse(File.ReadAllText(davky));
    return souhrnJson;
}

/// <summary>Potvrzené nálezy formalizace (formalizace/&lt;předpis&gt;/zverejnit.json, příkaz pravo.cs zverejni) pro web.</summary>
static JsonArray FormalizaceProWeb(string slozka, string den)
{
    var vysledek = new JsonArray();
    var vynechano = 0;
    if (!Directory.Exists(slozka)) return vysledek;
    foreach (var soubor in Directory.GetDirectories(slozka).Order(StringComparer.Ordinal).Select(d => Path.Combine(d, "zverejnit.json")).Where(File.Exists))
    {
        var z = JsonNode.Parse(File.ReadAllText(soubor))!;
        // Převod z jiného než dnes účinného znění na web nesmí.
        if (!DnesniZneni.Plati(slozka, Path.GetDirectoryName(soubor)!, z["predpis"]?.GetValue<string>() ?? "", z["text_otisk"]?.GetValue<string>(), den)) { vynechano++; continue; }
        // Stejný nález popsaný ve dvou kusech zákona má stejné id, na web jde jednou a jednou se i počítá.
        var vsechny = z["nalezy"] as JsonArray ?? [];
        var nalezy = new JsonArray([.. vsechny.DistinctBy(n => n!["id"]?.GetValue<string>()).Select(n => n!.DeepClone())]);
        foreach (var lean in nalezy.Select(n => n!["lean"]).OfType<JsonObject>())
            if (lean["tvrzeni"]?.GetValue<string>() is { } tvrzeni) lean["tvrzeni"] = PribehProWeb(tvrzeni);
        JsonNode? Bez(string pole) => z["kontrola"]?[pole]?.GetValue<int>() - (vsechny.Count - nalezy.Count);
        vysledek.Add(new JsonObject
        {
            ["predpis"] = z["predpis"]?.DeepClone(), ["nazev"] = z["nazev"]?.DeepClone(), ["zneniK"] = z["zneni_k"]?.DeepClone(),
            ["paragrafu"] = z["paragrafu"]?.DeepClone(), ["pravidel"] = z["pravidel"]?.DeepClone(), ["scenaru"] = z["scenaru"]?.DeepClone(),
            ["zkontrolovano"] = Bez("celkem"), ["potvrzeno"] = Bez("potvrzeno"),
            ["nalezy"] = nalezy,
        });
    }
    if (vynechano > 0) Console.WriteLine($"Zákony v logice: vynecháno převodů, které nejsou z dnes účinného znění: {vynechano}");
    return vysledek;
}

/// <summary>Příběh bez pracovního označení na začátku („Failing (sviňárna): člověk…“ → „Člověk…“). Druh nálezu ukazuje web sám.</summary>
static string PribehProWeb(string text)
{
    const string Druh = "(?:failing|v[ýy]klad|sviňárna|lemplovina|net[aá]hlovina|mezera)";
    var cisty = System.Text.RegularExpressions.Regex.Replace(text, $@"^\s*{Druh}(?: a {Druh})?(?: \([^)]*\))?:\s*", "", System.Text.RegularExpressions.RegexOptions.IgnoreCase);
    return cisty.Length == 0 ? text : char.ToUpperInvariant(cisty[0]) + cisty[1..];
}

/// <summary>Úsek textu nálezu: prostý text, nebo odkaz (když je vyplněná adresa).</summary>

/// <summary>Seznam platných zákonů s oblastmi práva (pravo.cs zakony) doplněný o počet zveřejněných nálezů každého zákona, které ve Sbírce trvají.</summary>
static JsonArray ZakonyProWeb(string soubor, Dictionary<string, int> nalezuPodlePredpisu)
{
    if (!File.Exists(soubor)) return [];
    var vysledek = new JsonArray();
    foreach (var z in JsonNode.Parse(File.ReadAllText(soubor))!.AsArray())
    {
        var kopie = z!.DeepClone().AsObject();
        kopie["nalezu"] = nalezuPodlePredpisu.GetValueOrDefault(z["citace"]?.GetValue<string>() ?? "");
        vysledek.Add(kopie);
    }
    return vysledek;
}


record Usek(string Text, string? Url = null);
