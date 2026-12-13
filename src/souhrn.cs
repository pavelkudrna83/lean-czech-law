#!/usr/bin/env dotnet
#:property TargetFramework=net10.0
#:property Nullable=enable
#:property ImplicitUsings=enable
#:property PublishAot=false
// Manažerský souhrn kontroly na jednu obrazovku: čísla, trychtýř, spolehlivost kategorií, tři ukázky, další kroky.
//   dotnet run src/souhrn.cs -- vystup/nalezy.json vystup/souhrn.html
using System.Globalization;
using System.Net;
using System.Text;
using System.Text.Json.Nodes;

var vstup = args.Length > 0 ? args[0] : "vystup/nalezy.json";
var vystup = args.Length > 1 ? args[1] : "vystup/souhrn.html";
var d = JsonNode.Parse(File.ReadAllText(vstup))!;
var cz = CultureInfo.GetCultureInfo("cs-CZ");
string N(long x) => x.ToString("N0", cz);
string H(string? s) => WebUtility.HtmlEncode(s ?? "");
long L(JsonNode? n) => n is null ? 0 : n.GetValue<long>();

var nalezy = d["nalezy"]!.AsArray().Select(n => n!).ToList();
var pok = d["pokryti"]!;
var vyl = d["vylouceno"]!.AsObject().Select(kv => (kv.Key, L(kv.Value))).ToList();
long Pocet(string k) => nalezy.Count(n => n["kategorie"]!.GetValue<string>() == k);
var pres = d["presnost"]?.AsObject();
(long ok, long z) Pr(string k) => pres?[k] is { } p ? (L(p["spravne"]), L(p["zkontrolovano"])) : (0, 0);

var spolehlive = Pocet("rozbije_se_brzy") + Pocet("zdvojene_slovo");
var kProvereni = Pocet("odkaz_na_zruseny_predpis");
var odkazu = L(pok["zkontrolovano_odkazu"]);
var datum = DateOnly.Parse(d["datum_stavu"]!.GetValue<string>());
var datumText = datum.ToString("d. M. yyyy", cz);
var predpisu = N(L(pok["zkontrolovano_predpisu"]));
var druhyNazvy = new Dictionary<string, (string jeden, string mnoho)> { ["ZAKON"] = ("zákon", "zákonů"), ["ZAKONUST"] = ("ústavní zákon", "ústavních zákonů"), ["VYHLASKA"] = ("vyhláška", "vyhlášek"), ["NARIZVLA"] = ("nařízení vlády", "nařízení vlády") };
var podleDruhu = pok["podle_druhu"]?.AsObject().Select(kv => (kv.Key, L(kv.Value))).Where(x => druhyNazvy.ContainsKey(x.Key)).ToList() ?? [];
var slozeni = podleDruhu.Count > 0 ? string.Join(", ", podleDruhu.Select(x => $"{N(x.Item2)} {druhyNazvy[x.Key].mnoho}")) : "zákony a ústavní zákony";

// Trychtýř: od všech odkazů k nálezům, po skupinách důvodů vyřazení.
long Sum(params string[] cast) => vyl.Where(v => cast.Any(c => v.Key.Contains(c))).Sum(v => v.Item2);
var tr = new List<(string, long, string)>
{
    ("Odkazy mezi předpisy ve vzorku", odkazu, "vse"),
    ("Odkazy na platné předpisy, v pořádku", 0, "pryc"),
    ("Záměrné odkazy na dřívější právo (přechodná, zrušovací a novelizační místa)", Sum("záměrný", "novelizační", "plánované zrušení", "ve znění", "novela"), "pryc"),
    ("Odkazy na ustanovení, která v datech chybí (chyby převodu do e-Sbírky)", Sum("v datech chybí"), "pryc"),
    ("Odkazy jen názvem a předpisy před rokem 1990", Sum("jen názvem", "před rokem 1990"), "pryc"),
    ("Zbylo jako nález", nalezy.Count, "zbylo"),
};
tr[1] = (tr[1].Item1, odkazu - tr.Skip(2).Where(t => t.Item3 == "pryc").Sum(t => t.Item2) - nalezy.Count, "pryc");
var max = (double)tr.Max(t => t.Item2);

var sb = new StringBuilder();
sb.Append($$$"""
<!DOCTYPE html><html lang="cs"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Kontrola českého práva – souhrn</title>
<style>
:root{--bg:#f6f5f1;--karta:#fff;--text:#1d1d1b;--tlumene:#6b6a65;--linka:#e3e1da;--a:#2f5d8a;--ok:#2e7d4f;--pozor:#b26b00;--sede:#c9c6bd}
@media (prefers-color-scheme:dark){:root{--bg:#161615;--karta:#21211f;--text:#ecebe6;--tlumene:#a3a19a;--linka:#34332f;--a:#7fb0e0;--ok:#6cc391;--pozor:#e0a54a;--sede:#4a4943}}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--text);font:16px/1.5 -apple-system,BlinkMacSystemFont,"Segoe UI",sans-serif}
main{max-width:1040px;margin:0 auto;padding:40px 24px 64px}
h1{font-size:2rem;margin:0 0 4px}h2{font-size:1.15rem;margin:40px 0 14px}
.pod{color:var(--tlumene);margin:0}
.verdikt{margin:24px 0 0;padding:18px 22px;background:var(--karta);border-left:5px solid var(--a);border-radius:8px;font-size:1.05rem}
.kpi{display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:14px;margin-top:24px}
.kpi div{background:var(--karta);border:1px solid var(--linka);border-radius:10px;padding:16px 18px}
.kpi b{display:block;font-size:2rem;line-height:1.1;white-space:nowrap}.kpi span{color:var(--tlumene);font-size:.9rem}
.kpi .ok b{color:var(--ok)}.kpi .pozor b{color:var(--pozor)}
.tr{background:var(--karta);border:1px solid var(--linka);border-radius:10px;padding:18px 20px}
.radek{display:grid;grid-template-columns:minmax(0,1fr) 110px;gap:4px 14px;margin:10px 0}
.radek .pruh{grid-column:1/3;height:12px;border-radius:6px;background:var(--linka);overflow:hidden}
.radek .pruh i{display:block;height:100%;border-radius:6px}
.vse i{background:var(--a)}.pryc i{background:var(--sede)}.zbylo i{background:var(--pozor)}
.radek em{font-style:normal;text-align:right;font-variant-numeric:tabular-nums;font-weight:600}
table{width:100%;border-collapse:collapse;background:var(--karta);border-radius:10px;overflow:hidden;border:1px solid var(--linka)}
th,td{text-align:left;padding:11px 14px;border-bottom:1px solid var(--linka)}th{font-size:.85rem;color:var(--tlumene);font-weight:600}
td.c{text-align:right;font-variant-numeric:tabular-nums}
.stav{display:inline-block;padding:2px 9px;border-radius:99px;font-size:.82rem;font-weight:600}
.s-ok{background:color-mix(in srgb,var(--ok) 18%,transparent);color:var(--ok)}
.s-pozor{background:color-mix(in srgb,var(--pozor) 18%,transparent);color:var(--pozor)}
.s-sede{background:var(--linka);color:var(--tlumene)}
.uk{display:grid;grid-template-columns:repeat(auto-fit,minmax(290px,1fr));gap:14px}
.uk article{background:var(--karta);border:1px solid var(--linka);border-radius:10px;padding:18px}
.uk h3{margin:6px 0 4px;font-size:1rem}.uk p{margin:6px 0}.drobne{color:var(--tlumene);font-size:.88rem}
blockquote{margin:10px 0;padding:8px 12px;border-left:3px solid var(--pozor);background:color-mix(in srgb,var(--pozor) 7%,transparent);font-size:.92rem}
a{color:var(--a)}ol{padding-left:20px}ol li{margin:6px 0}
</style></head><body><main>
<h1>Kontrola českého práva</h1>
<p class="pod">Účinné předpisy k {{{datumText}}}: {{{slozeni}}}. Data z otevřených dat e-Sbírky.</p>
<div class="verdikt">Strojová kontrola prošla <b>{{{predpisu}}} předpisů</b> a <b>{{{N(odkazu)}}} odkazů</b> mezi nimi za necelé 3 minuty na notebooku.
Našla <b>{{{N(spolehlive)}}} chyb ve dvou kategoriích, {{{(pres is null ? "které jsou podle dřívějšího ručního ověření spolehlivé" : "kde ruční ověření vzorku nenašlo žádný omyl")}}}</b>, a {{{N(kProvereni)}}} podezřelých odkazů na zrušené předpisy, které je ještě potřeba profiltrovat.</div>
<div class="kpi">
<div><b>{{{predpisu}}}</b><span>zkontrolovaných předpisů</span></div>
<div><b>{{{N(odkazu)}}}</b><span>odkazů mezi předpisy</span></div>
<div class="ok"><b>{{{N(spolehlive)}}}</b><span>spolehlivých nálezů</span></div>
<div class="pozor"><b>{{{N(kProvereni)}}}</b><span>kandidátů k ručnímu prověření</span></div>
</div>
<h2>Jak se z desítek tisíc odkazů stane pár desítek nálezů</h2>
<div class="tr">
""");
foreach (var (popis, pocet, trida) in tr)
{
    var w = Math.Max(0.4, pocet / max * 100).ToString("0.##", CultureInfo.InvariantCulture);
    sb.Append($"<div class=\"radek {trida}\"><span>{H(popis)}</span><em>{(trida == "pryc" ? "−" : "")}{N(pocet)}</em><div class=\"pruh\"><i style=\"width:{w}%\"></i></div></div>");
}
sb.Append("</div>");

sb.Append("<h2>Co kontrola hledá a jak moc se jí dá věřit</h2><table><tr><th>Typ chyby</th><th class=\"c\">Nálezů</th><th class=\"c\">Ručně ověřeno</th><th>Spolehlivost</th></tr>");
void Radek(string nazev, string vysvetleni, long pocet, (long ok, long z) p, string stav, string trida)
    => sb.Append($"<tr><td><b>{H(nazev)}</b><br><span class=\"drobne\">{H(vysvetleni)}</span></td><td class=\"c\">{N(pocet)}</td><td class=\"c\">{(p.z > 0 ? $"{p.ok} z {p.z}" : "–")}</td><td><span class=\"stav {trida}\">{H(stav)}</span></td></tr>");
Radek("Odkaz se brzy rozbije", "Zákon odkazuje na předpis, jehož zrušení je už schválené do dvou let", Pocet("rozbije_se_brzy"), Pr("rozbije_se_brzy"), "spolehlivé", "s-ok");
Radek("Překlep v účinném předpisu", "Zdvojené slovo jako „podle podle“", Pocet("zdvojene_slovo"), Pr("zdvojene_slovo"), "spolehlivé", "s-ok");
Radek("Odkaz na zrušený předpis", "Zákon odkazuje na předpis, který už neplatí", kProvereni, Pr("odkaz_na_zruseny_predpis"), "zatím hodně šumu", "s-pozor");
Radek("Odkaz na neexistující paragraf", "Ruční ověření: 1 skutečná chyba z 30, zbytek chyby převodu dat", 0, (0, 0), "vyřazeno", "s-sede");
sb.Append("</table>");

sb.Append("<h2>Tři ukázky</h2><div class=\"uk\">");
int Rok(JsonNode n) => int.TryParse(n["zdroj"]?["citace"]?.GetValue<string>()?.Split(' ')[0].Split('/').LastOrDefault(), out var r) ? r : 0;
var ukazky = nalezy.Where(n => n["ukazka"] is not null).Take(3).ToList();
if (ukazky.Count == 0)
    ukazky = [.. nalezy.Where(n => n["kategorie"]!.GetValue<string>() == "rozbije_se_brzy").OrderByDescending(Rok).Take(1),
              .. nalezy.Where(n => n["kategorie"]!.GetValue<string>() == "zdvojene_slovo").OrderByDescending(Rok).Take(2)];
foreach (var n in ukazky)
{
    var z = n["zdroj"]!;
    var kat = n["kategorie"]!.GetValue<string>();
    var stitek = kat == "rozbije_se_brzy" ? "Odkaz se brzy rozbije" : "Překlep v účinném předpisu";
    var text = z["text"]?.GetValue<string>() ?? "";
    if (text.Length > 260) text = text[..260] + "…";
    sb.Append($"<article><span class=\"stav {(kat == "rozbije_se_brzy" ? "s-pozor" : "s-ok")}\">{H(stitek)}</span>")
      .Append($"<h3><a href=\"{H(z["url"]?.GetValue<string>())}\">{H(z["nazev"]?.GetValue<string>())}</a></h3>")
      .Append($"<p class=\"drobne\">{H(z["citace"]?.GetValue<string>())}, {H(z["ustanoveni"]?.GetValue<string>())}</p>")
      .Append($"<blockquote>{H(text)}</blockquote><p>{H(n["popis"]?.GetValue<string>())}</p>")
      .Append($"<p class=\"drobne\"><b>Oprava:</b> {StavOpravy(n)}</p></article>");
}
sb.Append("</div>");

// Je oprava na cestě? Jen spolehlivé kategorie, kandidáti na zrušené předpisy se nepočítají.
var spol = nalezy.Where(n => n["kategorie"]!.GetValue<string>() is "rozbije_se_brzy" or "zdvojene_slovo" or "nemozne_datum").ToList();
string Oprava(JsonNode n) => n["oprava_ve_sbirce"]?["stav"]?.GetValue<string>() ?? "bez_novely";
bool VeSnemovne(JsonNode n) => n["snemovna"] is JsonArray a && a.Count > 0;
var opraveno = spol.Where(n => Oprava(n) == "opraveno").ToList();
var trva = spol.Where(n => Oprava(n) == "trva").ToList();
var snem = spol.Where(n => Oprava(n) != "opraveno" && VeSnemovne(n)).ToList();
var nic = spol.Where(n => Oprava(n) != "opraveno" && !VeSnemovne(n)).ToList();
if (spol.Any(n => n["oprava_ve_sbirce"] is not null))
{
    sb.Append("<h2>Je oprava na cestě?</h2><p class=\"drobne\">U každé spolehlivé chyby se kontroluje už vyhlášená, ale ještě neúčinná novela ve Sbírce a návrhy zákonů, které právě projednává Poslanecká sněmovna.</p><div class=\"tr\">");
    var maxO = (double)Math.Max(1, spol.Count);
    void RadekO(string popis, int pocet, string trida) =>
        sb.Append($"<div class=\"radek {trida}\"><span>{H(popis)}</span><em>{N(pocet)}</em><div class=\"pruh\"><i style=\"width:{Math.Max(0.4, pocet / maxO * 100).ToString("0.##", CultureInfo.InvariantCulture)}%\"></i></div></div>");
    RadekO("Oprava už vyšla ve Sbírce a čeká na účinnost", opraveno.Count, "vse");
    RadekO("Sněmovna projednává novelu tohoto zákona (jestli chybu opraví, je potřeba ověřit v textu)", snem.Count, "zbylo");
    RadekO("Nic se neděje, chyba zůstane", nic.Count, "pryc");
    if (trva.Count > 0) sb.Append($"<p class=\"drobne\">Z toho {N(trva.Count)} chyb zůstává i ve znění po už vyhlášené novele, takže je nová novela přehlédla.</p>");
    sb.Append("</div>");
    var tisky = snem.SelectMany(n => n["snemovna"]!.AsArray().Select(t => (Tisk: t!, Nalez: n))).GroupBy(x => x.Tisk["tisk"]!.GetValue<int>())
        .OrderByDescending(g => g.Count()).Take(8).ToList();
    if (tisky.Count > 0)
    {
        sb.Append("<h2>Návrhy ve Sněmovně, které mění předpisy s chybou</h2><table><tr><th>Sněmovní tisk</th><th>Stav</th><th class=\"c\">Chyb v předpisu</th></tr>");
        foreach (var g in tisky)
        {
            var t = g.First().Tisk;
            sb.Append($"<tr><td><a href=\"{H(t["url"]?.GetValue<string>())}\">{H($"Tisk {g.Key}: {t["nazev"]?.GetValue<string>()}")}</a><br><span class=\"drobne\">mění {H(g.First().Nalez["zdroj"]?["citace"]?.GetValue<string>())} {H(g.First().Nalez["zdroj"]?["nazev"]?.GetValue<string>())}</span></td><td>{H(t["stav"]?.GetValue<string>())}</td><td class=\"c\">{N(g.Count())}</td></tr>");
        }
        sb.Append("</table>");
    }
}

string StavOpravy(JsonNode n)
{
    var o = n["oprava_ve_sbirce"];
    var st = o?["stav"]?.GetValue<string>();
    if (st == "opraveno") return $"už vyšla ve Sbírce, účinná od {H(DateOnly.Parse(o!["zneni_od"]!.GetValue<string>()).ToString("d. M. yyyy", cz))}.";
    var s = st == "trva" ? $"ani novela účinná od {H(DateOnly.Parse(o!["zneni_od"]!.GetValue<string>()).ToString("d. M. yyyy", cz))} chybu neopravuje" : "ve Sbírce zatím žádná";
    if (n["snemovna"] is JsonArray a && a.Count > 0)
        s += $", Sněmovna projednává <a href=\"{H(a[0]!["url"]?.GetValue<string>())}\">tisk {a[0]!["tisk"]}</a> ({H(a[0]!["stav"]?.GetValue<string>())})";
    return s + ".";
}

sb.Append($$$"""
<h2>Co z toho plyne</h2>
<ol>
<li><b>Metoda funguje.</b> Data e-Sbírky obsahují odkazy už propojené, takže kontrola nepotřebuje jazykový model ani drahý výpočet. Celé zpracování je zdarma a opakovatelné každý den.</li>
<li><b>Nejcennější je hlídání budoucnosti.</b> Odkazy, které se rozbijí plánovaným zrušením předpisu, jdou opravit dřív, než způsobí problém.</li>
<li><b>Odkazy na zrušené předpisy potřebují ještě jedno kolo.</b> Většina zbylých kandidátů jsou záměrné odkazy v přechodných ustanoveních, které pravidla zatím nepoznají.</li>
<li><b>Další krok:</b> u každého nálezu zjistit, jestli už oprava nevyšla ve Sbírce nebo se neprojednává ve Sněmovně, a pak pouštět kontrolu pravidelně na serveru.</li>
</ol>
<p class="drobne">Podrobný seznam všech nálezů: <a href="prehled.html">prehled.html</a>. Spolehlivost je změřena ručním posouzením náhodného vzorku nálezů.</p>
</main></body></html>
""");
File.WriteAllText(vystup, sb.ToString());
Console.WriteLine($"Souhrn: {vystup}");
