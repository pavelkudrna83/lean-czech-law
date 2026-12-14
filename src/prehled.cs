#!/usr/bin/env dotnet
#:property TargetFramework=net10.0
#:property Nullable=enable
#:property ImplicitUsings=enable
#:property PublishAot=false
#:property RollForward=Major

// Grafický HTML přehled nálezů pro laika. Jediný soubor bez externích závislostí.
//   dotnet run src/prehled.cs -- vystup/nalezy.json vystup/prehled.html
using System.Globalization;
using System.Net;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;

if (args.Length < 2) { Console.Error.WriteLine("Použití: prehled.cs <nalezy.json> <prehled.html>"); return 2; }
var cs = new CultureInfo("cs-CZ");
var koren = JsonNode.Parse(File.ReadAllText(args[0]))?.AsObject() ?? throw new InvalidDataException("Prázdný vstup");
var nalezy = (koren["nalezy"] as JsonArray)?.Select(n => n!.AsObject()).ToList() ?? new();

var kategorie = new (string Kod, string Nazev, string Napoveda)[]
{
    ("odkaz_na_zruseny_predpis", "Odkaz na zrušený předpis", "Účinný předpis odkazuje na předpis, který je celý zrušený."),
    ("odkaz_na_zruseny_paragraf", "Odkaz na zrušený paragraf", "Odkaz míří na paragraf, který je v dnešním znění zrušený."),
    ("odkaz_na_neexistujici_ustanoveni", "Odkaz na neexistující ustanovení", "Takový paragraf nebo odstavec v dnešním znění cíle vůbec není."),
    ("nemozne_datum", "Nemožné datum", "Datum, které v kalendáři neexistuje, třeba 31. dubna."),
    ("zdvojene_slovo", "Zdvojené slovo", "Překlep typu „podle podle“."),
    ("rozbije_se_brzy", "Rozbije se brzy", "Cíl odkazu má zrušení naplánované do budoucna."),
    ("zmocneni_ze_zruseneho_predpisu", "Prováděcí předpis bez zákona", "Předpis je vydaný podle zákona, který je zrušený nebo se brzy zruší, a sám zrušený není."),
};
string NazevKat(string kod) => kategorie.FirstOrDefault(k => k.Kod == kod).Nazev ?? Humanizuj(kod);
static string Humanizuj(string s) { s = s.Replace('_', ' '); return s.Length == 0 ? s : char.ToUpper(s[0]) + s[1..]; }

string? Txt(JsonNode? n, string k) => n is JsonObject o && o[k] is JsonValue v && v.TryGetValue<string>(out var s) ? s : null;
double? Cis(JsonNode? n, string k) => n is JsonObject o && o[k] is JsonValue v && v.TryGetValue<double>(out var d) ? d : null;
long Cele(JsonNode? n, string k) => (long)(Cis(n, k) ?? 0);
string H(string? s) => WebUtility.HtmlEncode(s ?? "");
string Cislo(long n) => n.ToString("N0", cs).Replace(' ', ' ').Replace(' ', ' ');
string Datum(string? iso) => DateTime.TryParse(iso, CultureInfo.InvariantCulture, DateTimeStyles.None, out var d) ? $"{d.Day}. {d.Month}. {d.Year}" : (iso ?? "");
string Roky(double r)
{
    r = Math.Round(r, 1);
    if (r < 1) return "méně než rok";
    if (r == Math.Floor(r)) return r == 1 ? "1 rok" : r < 5 ? $"{r:0} roky" : $"{r:0} let";
    return r.ToString("0.0", cs) + " roku";
}
string Zvyrazni(string? text, string? citace)
{
    text ??= "";
    if (!string.IsNullOrEmpty(citace))
    {
        var i = text.IndexOf(citace, StringComparison.Ordinal);
        if (i >= 0) return H(text[..i]) + "<mark>" + H(citace) + "</mark>" + H(text[(i + citace.Length)..]);
    }
    return H(text);
}
string Odkaz(string? url, string? text) =>
    url is not null && (url.StartsWith("https://") || url.StartsWith("http://")) ? $"<a href=\"{H(url)}\" target=\"_blank\" rel=\"noopener\">{H(text)}</a>" : H(text);

var pokryti = koren["pokryti"];
var souhrn = kategorie.Select(k => (k.Kod, Pocet: nalezy.Count(n => Txt(n, "kategorie") == k.Kod))).ToList();
foreach (var kod in nalezy.Select(n => Txt(n, "kategorie") ?? "?").Distinct().Where(k => souhrn.All(s => s.Kod != k)))
    souhrn.Add((kod, nalezy.Count(n => Txt(n, "kategorie") == kod)));

// Pruhový graf v HTML: popisek nad pruhem, aby se na mobilu nic nekrátilo.
string Pruhy(IEnumerable<(string Popis, string? Pozn, long Pocet, string? Odkaz)> radky, string trida)
{
    var r = radky.ToList(); var max = Math.Max(1, r.Select(x => x.Pocet).DefaultIfEmpty(1).Max());
    var sb = new StringBuilder("<ul class=\"pruhy " + trida + "\">");
    foreach (var x in r)
        sb.Append($"<li><div class=\"pruh-hlava\"><span class=\"pruh-popis\">{H(x.Popis)}</span><b>{Cislo(x.Pocet)}</b></div>" +
                  $"<div class=\"pruh-draha\"><div class=\"pruh-vypln\" style=\"width:{Math.Max(x.Pocet > 0 ? 1.5 : 0, 100.0 * x.Pocet / max).ToString("0.##", CultureInfo.InvariantCulture)}%\"></div></div>" +
                  (x.Pozn is null ? "" : $"<div class=\"pruh-pozn\">{H(x.Pozn)}</div>") + "</li>");
    return sb.Append("</ul>").ToString();
}
var grafKategorie = Pruhy(souhrn.Where(s => s.Pocet > 0 || kategorie.Any(k => k.Kod == s.Kod)).Select(s => (NazevKat(s.Kod), (string?)kategorie.FirstOrDefault(k => k.Kod == s.Kod).Napoveda, (long)s.Pocet, (string?)null)), "kat");

// Histogram stáří rozbitého odkazu: SVG, pevný viewBox 420 x 250.
var roky = nalezy.Select(n => Cis(n, "roky_rozbito")).Where(r => r is not null).Select(r => r!.Value).ToList();
var kose = new (string Popis, double Od, double Do)[] { ("do 1", 0, 1), ("1–2", 1, 2), ("2–3", 2, 3), ("3–5", 3, 5), ("5–10", 5, 10), ("10–20", 10, 20), ("20+", 20, double.MaxValue) };
var pocty = kose.Select(k => roky.Count(r => r >= k.Od && r < k.Do)).ToArray();
string Histogram()
{
    if (roky.Count == 0) return "<p class=\"prazdno\">Žádný nález zatím nemá spočítané stáří.</p>";
    const int w = 420, h = 250, l = 8, p = 8, dolu = 38, nahoru = 24;
    var max = Math.Max(1, pocty.Max()); var sloupec = (w - l - p) / (double)kose.Length; var vyska = h - dolu - nahoru;
    var sb = new StringBuilder($"<svg viewBox=\"0 0 {w} {h}\" role=\"img\" aria-label=\"Počet rozbitých odkazů podle toho, jak dlouho jsou rozbité\" class=\"histogram\">");
    sb.Append($"<line x1=\"{l}\" y1=\"{h - dolu}\" x2=\"{w - p}\" y2=\"{h - dolu}\" class=\"osa\"/>");
    for (var i = 0; i < kose.Length; i++)
    {
        var vh = vyska * pocty[i] / (double)max; var x = l + i * sloupec + sloupec * 0.12; var sw = sloupec * 0.76; var y = h - dolu - vh;
        sb.Append($"<rect x=\"{x.ToString("0.#", CultureInfo.InvariantCulture)}\" y=\"{y.ToString("0.#", CultureInfo.InvariantCulture)}\" width=\"{sw.ToString("0.#", CultureInfo.InvariantCulture)}\" height=\"{vh.ToString("0.#", CultureInfo.InvariantCulture)}\" rx=\"3\" class=\"sloupec\"/>");
        sb.Append($"<text x=\"{(x + sw / 2).ToString("0.#", CultureInfo.InvariantCulture)}\" y=\"{(y - 6).ToString("0.#", CultureInfo.InvariantCulture)}\" text-anchor=\"middle\" class=\"hodnota\">{Cislo(pocty[i])}</text>");
        sb.Append($"<text x=\"{(x + sw / 2).ToString("0.#", CultureInfo.InvariantCulture)}\" y=\"{h - dolu + 18}\" text-anchor=\"middle\" class=\"popisek\">{kose[i].Popis}</text>");
    }
    sb.Append($"<text x=\"{w / 2}\" y=\"{h - 4}\" text-anchor=\"middle\" class=\"popisek osa-nazev\">let rozbitý odkaz</text></svg>");
    return sb.ToString();
}

// Top 15 předpisů.
var top = nalezy.GroupBy(n => Txt(n["zdroj"], "citace") ?? "?").Select(g => (Citace: g.Key, Nazev: Txt(g.First()["zdroj"], "nazev") ?? "", Pocet: (long)g.Count()))
    .OrderByDescending(x => x.Pocet).ThenBy(x => x.Citace, StringComparer.Ordinal).Take(15).ToList();
string Zkrat(string s, int n) => s.Length <= n ? s : s[..(n - 1)].TrimEnd() + "…";
var grafTop = top.Count == 0 ? "<p class=\"prazdno\">Žádné nálezy.</p>" : Pruhy(top.Select(t => ($"{t.Citace} {Zkrat(t.Nazev, 60)}", (string?)null, t.Pocet, (string?)null)), "top");

// Ukázkové příběhy: přednostně nálezy označené po ručním ověření ("ukazka": true), jinak nejdéle rozbité odkazy z předpisů s krátkým názvem, každý předpis jednou.
var vybrane = nalezy.Where(n => n["ukazka"]?.GetValue<bool>() == true).Take(3).ToList();
var pribehy = vybrane.Count > 0 ? vybrane : nalezy.Where(n => Cis(n, "roky_rozbito") is not null && n["cil"] is JsonObject && (Txt(n["zdroj"], "nazev") ?? "").Length is > 0 and <= 60 && !string.IsNullOrWhiteSpace(Txt(n["zdroj"], "text")))
    .OrderByDescending(n => Cis(n, "roky_rozbito")).GroupBy(n => Txt(n["zdroj"], "citace")).Select(g => g.First()).Take(3).ToList();
var sbP = new StringBuilder();
foreach (var n in pribehy)
{
    var z = n["zdroj"]; var c = n["cil"]; var zr = n["zruseno"];
    var kdeZ = Txt(z, "ustanoveni"); var kdeC = Txt(c, "ustanoveni");
    sbP.Append("<article class=\"pribeh\">")
       .Append(Cis(n, "roky_rozbito") is { } rokyR
           ? $"<div class=\"pribeh-roky\">{H(Roky(rokyR))}</div><div class=\"pribeh-stitek\">rozbitý odkaz</div>"
           : $"<div class=\"pribeh-roky\">{H(Txt(n, "kategorie") == "rozbije_se_brzy" ? "brzy" : "překlep")}</div><div class=\"pribeh-stitek\">{H(Txt(n, "kategorie") == "rozbije_se_brzy" ? "odkaz se rozbije" : "v účinném zákoně")}</div>")
       .Append($"<h3>{Odkaz(Txt(z, "url"), Txt(z, "nazev"))}</h3>")
       .Append($"<p class=\"drobne\">{H(Txt(z, "citace"))}{(kdeZ is null ? "" : ", " + H(kdeZ))}</p>")
       .Append($"<blockquote>{Zvyrazni(Txt(z, "text"), Txt(n, "citace_v_textu"))}</blockquote>")
       .Append($"<p>Odkaz míří na {Odkaz(Txt(c, "url"), (Txt(c, "citace") ?? "") + (kdeC is null ? "" : ", " + kdeC))}")
       .Append(Txt(zr, "kdy") is { } kdy ? $", který je zrušený od {H(Datum(kdy))}." : ".")
       .Append("</p></article>");
}
var htmlPribehy = pribehy.Count == 0 ? "<p class=\"prazdno\">Zatím není z čeho vybrat.</p>" : sbP.ToString();

// Vyřazené.
var sbV = new StringBuilder();
if (koren["vylouceno"] is JsonObject vyl)
    foreach (var (k, v) in vyl.OrderByDescending(kv => kv.Value?.GetValue<double>() ?? 0)) sbV.Append($"<li><b>{Cislo((long)(v?.GetValue<double>() ?? 0))}</b><span>{H(PopisVyrazeni(k))}</span></li>");
if (Cele(pokryti, "vynechano_novel") > 0) sbV.Append($"<li><b>{Cislo(Cele(pokryti, "vynechano_novel"))}</b><span>Novely. Zrušují nebo mění jiné předpisy, takže odkazy v nich jsou záměrně rozbité.</span></li>");
if (Cele(pokryti, "statickych_odkazu_vynechano") > 0) sbV.Append($"<li><b>{Cislo(Cele(pokryti, "statickych_odkazu_vynechano"))}</b><span>Statické odkazy. Míří na konkrétní znění v minulosti, takže nejsou chybou.</span></li>");
var htmlVyrazeno = sbV.Length == 0 ? "<p class=\"prazdno\">Žádná vyřazená položka.</p>" : "<ul class=\"vyrazeno\">" + sbV + "</ul>";
static string PopisVyrazeni(string k) => Humanizuj(k);

// Přesnost z ruční kontroly.
var htmlPresnost = "";
if (koren["presnost"] is JsonObject pr && pr.Count > 0)
{
    var sb = new StringBuilder("<section id=\"presnost\"><h2>Jak moc to sedí</h2><p class=\"uvod\">Část nálezů jsme prošli ručně a ověřili, jestli opravdu jde o chybu.</p><table class=\"mala\"><thead><tr><th>Kategorie</th><th>Zkontrolováno</th><th>Správně</th><th>Úspěšnost</th></tr></thead><tbody>");
    foreach (var (k, v) in pr)
    {
        var zk = Cele(v, "zkontrolovano"); var sp = Cele(v, "spravne");
        sb.Append($"<tr><td>{H(NazevKat(k))}</td><td>{Cislo(zk)}</td><td>{Cislo(sp)}</td><td>{(zk > 0 ? (100.0 * sp / zk).ToString("0", cs) + " %" : "—")}</td></tr>");
    }
    htmlPresnost = sb.Append("</tbody></table></section>").ToString();
}

// Vložená data: jen to, co stránka potřebuje, bez polí pro Lean.
var data = new JsonObject
{
    ["kategorie"] = new JsonObject(kategorie.Select(k => KeyValuePair.Create<string, JsonNode?>(k.Kod, k.Nazev))),
    ["nalezy"] = new JsonArray(nalezy.Select(n =>
    {
        var kopie = JsonNode.Parse(n.ToJsonString())!.AsObject(); kopie.Remove("lean_teorem");
        var zz = kopie["zdroj"] as JsonObject; zz?.Remove("eli"); zz?.Remove("kotva");
        var cc = kopie["cil"] as JsonObject; cc?.Remove("eli"); cc?.Remove("kotva");
        return (JsonNode?)kopie;
    }).ToArray()),
};
foreach (var s in souhrn.Where(s => kategorie.All(k => k.Kod != s.Kod))) ((JsonObject)data["kategorie"]!)[s.Kod] = Humanizuj(s.Kod);
var json = data.ToJsonString(new JsonSerializerOptions { WriteIndented = false });
if (json.Contains("</", StringComparison.Ordinal)) throw new InvalidOperationException("Neescapované </ v JSON");

var stupne = nalezy.GroupBy(n => Txt(n, "stupen") ?? "?").ToDictionary(g => g.Key, g => g.Count());
var poznStupen = nalezy.Count == 0 ? "" :
    stupne.Count == 1 && stupne.ContainsKey("pravdepodobny") ? "Všechny nálezy jsou zatím jen pravděpodobné. Samy se neověřily, může se tedy stát, že u některých jde o chybu v našem čtení textu."
    : $"Jisté nálezy: {Cislo(stupne.GetValueOrDefault("jisty"))}. Pravděpodobné: {Cislo(stupne.GetValueOrDefault("pravdepodobny"))}.";
var vzorek = Txt(koren, "vzorek");

var sablona = Sablona.Html;
var vystup = sablona
    .Replace("%%DATUM%%", H(Datum(Txt(koren, "datum_stavu"))))
    .Replace("%%PREDPISU%%", Cislo(Cele(pokryti, "zkontrolovano_predpisu")))
    .Replace("%%ODKAZU%%", Cislo(Cele(pokryti, "zkontrolovano_odkazu")))
    .Replace("%%NALEZU%%", Cislo(nalezy.Count))
    .Replace("%%POZN_STUPEN%%", H(poznStupen))
    .Replace("%%VZOREK%%", string.IsNullOrWhiteSpace(vzorek) ? "" : $"<p class=\"drobne\">{H(vzorek)}</p>")
    .Replace("%%GRAF_KATEGORIE%%", grafKategorie)
    .Replace("%%HISTOGRAM%%", Histogram())
    .Replace("%%GRAF_TOP%%", grafTop)
    .Replace("%%PRIBEHY%%", htmlPribehy)
    .Replace("%%VYRAZENO%%", htmlVyrazeno)
    .Replace("%%PRESNOST%%", htmlPresnost)
    .Replace("%%ZDROJ%%", H(Txt(koren, "zdroj_dat") ?? ""))
    .Replace("%%VYGENEROVANO%%", H(Datum(Txt(koren, "vygenerovano"))))
    .Replace("%%DATA%%", json);
Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(args[1]))!);
File.WriteAllText(args[1], vystup, new UTF8Encoding(false));
Console.WriteLine($"Přehled: {args[1]} ({nalezy.Count} nálezů, {vystup.Length / 1024} kB)");
return 0;

static class Sablona
{
    public const string Html = """
<!DOCTYPE html>
<html lang="cs">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Rozbité odkazy v českém právu</title>
<style>
:root{--bg:#f7f6f2;--karta:#fff;--text:#1d2530;--tlum:#5b6573;--cara:#e3e1da;--akc:#b4472b;--akc2:#f3dcd4;--mod:#2b5c8a;--mark:#ffe58a}
*{box-sizing:border-box}
html{-webkit-text-size-adjust:100%}
body{margin:0;background:var(--bg);color:var(--text);font:16px/1.55 system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;overflow-wrap:anywhere}
main,header,footer{max-width:1080px;margin:0 auto;padding:0 16px}
header{padding-top:36px}
h1{font-size:clamp(1.7rem,5vw,2.6rem);line-height:1.15;margin:0 0 12px}
h2{font-size:1.4rem;margin:44px 0 8px}
h3{font-size:1.05rem;margin:4px 0}
.uvod{font-size:1.1rem;color:var(--tlum);margin:0 0 20px;max-width:46em}
.drobne,.pruh-pozn{color:var(--tlum);font-size:.85rem;margin:4px 0}
.cisla{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:12px;margin:20px 0 8px}
.cislo{background:var(--karta);border:1px solid var(--cara);border-radius:12px;padding:14px 16px}
.cislo b{display:block;white-space:nowrap;font-size:clamp(1.4rem,4.5vw,2.1rem);line-height:1.1;font-variant-numeric:tabular-nums}
.cislo.hlavni b{color:var(--akc)}
.cislo span{color:var(--tlum);font-size:.9rem}
.panel{background:var(--karta);border:1px solid var(--cara);border-radius:12px;padding:16px}
.mrizka{display:grid;grid-template-columns:1fr;gap:16px}
@media(min-width:860px){.mrizka{grid-template-columns:1fr 1fr}}
.pruhy{list-style:none;margin:0;padding:0}
.pruhy li{margin:0 0 12px}
.pruh-hlava{display:flex;justify-content:space-between;gap:12px;font-size:.95rem}
.pruh-hlava b{font-variant-numeric:tabular-nums;white-space:nowrap}
.pruh-draha{height:12px;background:#efede6;border-radius:6px;overflow:hidden;margin-top:3px}
.pruh-vypln{height:100%;background:var(--akc);border-radius:6px}
.top .pruh-vypln{background:var(--mod)}
.histogram{width:100%;height:auto;display:block}
.histogram .sloupec{fill:var(--akc)}
.histogram .osa{stroke:#b9b6ab;stroke-width:1}
.histogram text{font:12px system-ui,sans-serif;fill:var(--text)}
.histogram .popisek{fill:var(--tlum)}
.pribehy{display:grid;grid-template-columns:1fr;gap:14px}
@media(min-width:860px){.pribehy{grid-template-columns:repeat(3,1fr)}}
.pribeh{background:var(--karta);border:1px solid var(--cara);border-radius:12px;padding:16px}
.pribeh-roky{font-size:1.9rem;font-weight:700;color:var(--akc);line-height:1.1}
.pribeh-stitek{font-size:.8rem;text-transform:uppercase;letter-spacing:.05em;color:var(--tlum)}
blockquote{margin:10px 0;padding:8px 12px;border-left:3px solid var(--cara);background:#faf9f6;font-size:.92rem}
mark{background:var(--mark);padding:0 2px;border-radius:3px}
a{color:var(--mod)}
.vyrazeno{list-style:none;margin:0;padding:0;display:grid;gap:10px}
.vyrazeno li{display:flex;gap:14px;align-items:baseline;background:var(--karta);border:1px solid var(--cara);border-radius:10px;padding:10px 14px}
.vyrazeno b{min-width:4.5em;font-size:1.2rem;font-variant-numeric:tabular-nums;color:var(--mod)}
.filtry{display:flex;flex-wrap:wrap;gap:10px;margin:12px 0}
.filtry select,.filtry input{font:inherit;padding:9px 12px;border:1px solid #cfccc2;border-radius:8px;background:#fff;min-width:0;max-width:100%}
.filtry input{flex:1 1 220px}
table{border-collapse:collapse;width:100%;background:var(--karta)}
th,td{text-align:left;vertical-align:top;padding:10px;border-bottom:1px solid var(--cara);font-size:.9rem}
th{background:#efede6;font-size:.8rem;text-transform:uppercase;letter-spacing:.04em;color:var(--tlum)}
table.mala{max-width:640px}
.stitek{display:inline-block;background:var(--akc2);color:#7a2a14;border-radius:999px;padding:1px 9px;font-size:.78rem;margin-bottom:4px}
.stitek.jiny{background:#e0e9f2;color:#1f4568}
.strankovani{display:flex;flex-wrap:wrap;align-items:center;gap:10px;margin:12px 0}
.strankovani button{font:inherit;padding:8px 14px;border:1px solid #cfccc2;border-radius:8px;background:#fff;cursor:pointer}
.strankovani button:disabled{opacity:.4;cursor:default}
.tabulka-okoli{overflow-x:auto}
#tabulka-nalezu td.uryvek{min-width:240px}
@media(max-width:720px){
  #tabulka-nalezu thead{display:none}
  #tabulka-nalezu,#tabulka-nalezu tbody,#tabulka-nalezu tr,#tabulka-nalezu td{display:block;width:100%}
  #tabulka-nalezu tr{background:var(--karta);border:1px solid var(--cara);border-radius:10px;margin:0 0 12px;padding:4px 0}
  #tabulka-nalezu td{border:0;padding:6px 12px}
  #tabulka-nalezu td::before{content:attr(data-label);display:block;font-size:.72rem;text-transform:uppercase;letter-spacing:.04em;color:var(--tlum)}
  #tabulka-nalezu td.uryvek{min-width:0}
}
footer{padding:20px 16px 48px;margin-top:44px;border-top:1px solid var(--cara);color:var(--tlum);font-size:.9rem}
.upozorneni{font-weight:600;color:var(--text)}
.prazdno{color:var(--tlum)}
.rozbor{margin:8px 0;padding:8px 10px;background:#faf9f6;border-radius:8px}
.rozbor p{margin:6px 0}
.v-skutecna_chyba{background:var(--akc2);color:#7a2a14}.v-zamerny_odkaz,.v-prechodny_stav{background:#e3efe3;color:#24502a}.v-nejiste{background:#eee;color:#444}
.z-vysoka{background:#b4472b;color:#fff}.z-stredni{background:#f0c78a;color:#5a3a06}.z-nizka{background:#e7e5de;color:#444}
details.doklady summary{cursor:pointer;color:var(--mod);font-size:.85rem}
details.doklady ul{margin:6px 0;padding-left:18px;font-size:.85rem}
</style>
</head>
<body>
<header>
<h1>Rozbité odkazy v českém právu</h1>
<p class="uvod">Hledáme zákony, které odkazují na předpisy a paragrafy, které už neexistují.</p>
<div class="cisla">
<div class="cislo"><b>%%PREDPISU%%</b><span>zkontrolovaných předpisů</span></div>
<div class="cislo"><b>%%ODKAZU%%</b><span>zkontrolovaných odkazů</span></div>
<div class="cislo hlavni"><b>%%NALEZU%%</b><span>nalezených problémů</span></div>
<div class="cislo"><b>%%DATUM%%</b><span>datum stavu dat</span></div>
</div>
<p class="drobne">%%POZN_STUPEN%%</p>
%%VZOREK%%
</header>
<main>
<section id="grafy">
<h2>Co jsme našli</h2>
<div class="mrizka">
<div class="panel"><h3>Nálezy podle druhu</h3>%%GRAF_KATEGORIE%%</div>
<div class="panel"><h3>Jak dlouho je odkaz rozbitý</h3><p class="drobne">Jen odkazy na zrušené cíle, u ostatních druhů se stáří nepočítá.</p>%%HISTOGRAM%%</div>
</div>
<div class="panel" style="margin-top:16px"><h3>Předpisy s nejvíc nálezy</h3>%%GRAF_TOP%%</div>
</section>
<section id="pribehy">
<h2>Tři ukázkové příběhy</h2>
<p class="uvod">Nejdéle rozbité odkazy ze zákonů s krátkým názvem.</p>
<div class="pribehy">%%PRIBEHY%%</div>
</section>
<section id="vyrazeno">
<h2>Co jsme vyřadili a proč</h2>
<p class="uvod">Raději něco přehlédneme, než abychom zbytečně obvinili zákon z chyby. Tohle jsme do nálezů nezařadili.</p>
%%VYRAZENO%%
</section>
%%PRESNOST%%
<section id="nalezy">
<h2>Všechny nálezy</h2>
<div class="filtry">
<select id="filtr-kategorie" aria-label="Druh nálezu"></select>
<input id="filtr-text" type="search" placeholder="Hledat v názvech, textu a popisech" aria-label="Hledat">
</div>
<div class="strankovani" id="stranky-nahore"></div>
<div class="tabulka-okoli">
<table id="tabulka-nalezu">
<thead><tr><th>Kde</th><th>Úryvek</th><th>Na co odkazuje</th><th>Zrušeno</th><th>Popis</th></tr></thead>
<tbody></tbody>
</table>
</div>
<div class="strankovani" id="stranky-dole"></div>
</section>
</main>
<footer>
<p><b>Zdroj dat:</b> otevřená data e-Sbírky, <a href="%%ZDROJ%%" target="_blank" rel="noopener">%%ZDROJ%%</a>. Stav k %%DATUM%%, přehled vygenerován %%VYGENEROVANO%%.</p>
<p><b>Metoda:</b> program projde text každého platného předpisu, najde v něm odkazy na jiné předpisy a paragrafy a porovná je s dnešním zněním cíle. Když cíl neexistuje nebo je zrušený, odkaz označí.</p>
<p class="upozorneni">Je to experiment, ne právní stanovisko. Nic z toho nenahrazuje právníka.</p>
</footer>
<script id="data" type="application/json">%%DATA%%</script>
<script>
(function(){
var D=JSON.parse(document.getElementById('data').textContent);
var KAT=D.kategorie, N=D.nalezy, PO=25, strana=0, vyfiltrovano=[];
var cs=new Intl.NumberFormat('cs-CZ');
function e(s){return String(s==null?'':s).replace(/[&<>"']/g,function(c){return {'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c];});}
function datum(s){var m=/^(\d{4})-(\d{2})-(\d{2})/.exec(s||'');return m?(+m[3])+'. '+(+m[2])+'. '+m[1]:(s||'');}
function odkaz(url,t){return /^https?:\/\//.test(url||'')?'<a href="'+e(url)+'" target="_blank" rel="noopener">'+e(t)+'</a>':e(t);}
function zvyrazni(t,c){t=t||'';var i=c?t.indexOf(c):-1;return i<0?e(t):e(t.slice(0,i))+'<mark>'+e(c)+'</mark>'+e(t.slice(i+c.length));}
function roky(r){r=Math.round(r*10)/10;if(r<1)return 'méně než rok';if(r===Math.floor(r))return r===1?'1 rok':(r<5?r+' roky':r+' let');return String(r).replace('.',',')+' roku';}
var VERDH={skutecna_chyba:'skutečná chyba',zamerny_odkaz:'záměrný odkaz',prechodny_stav:'přechodný stav',nejiste:'nejisté'};
N.forEach(function(n){var z=n.zdroj||{},c=n.cil||{};n._h=[n.id,z.citace,z.nazev,z.ustanoveni,z.text,c.citace,c.nazev,c.ustanoveni,n.popis,KAT[n.kategorie],n.rozbor&&n.rozbor.modelovy_priklad,n.rozbor&&VERDH[n.rozbor.verdikt]].join(' ').toLowerCase();});
N.sort(function(a,b){var x=a.roky_rozbito==null?-1:a.roky_rozbito,y=b.roky_rozbito==null?-1:b.roky_rozbito;return y-x||(a.id<b.id?-1:1);});
var sel=document.getElementById('filtr-kategorie');
var poc={};N.forEach(function(n){poc[n.kategorie]=(poc[n.kategorie]||0)+1;});
sel.innerHTML='<option value="">Všechny druhy ('+cs.format(N.length)+')</option>'+Object.keys(KAT).map(function(k){return '<option value="'+e(k)+'">'+e(KAT[k])+' ('+cs.format(poc[k]||0)+')</option>';}).join('');
function radek(n){
 var z=n.zdroj||{},c=n.cil,zr=n.zruseno;
 var kde=z.ustanoveni?'<br>'+e(z.ustanoveni):'';
 var cil=c?odkaz(c.url,c.citace||'')+(c.nazev?'<br>'+e(c.nazev):'')+(c.ustanoveni?'<br>'+e(c.ustanoveni):''):'—';
 var kdy=zr&&zr.kdy?datum(zr.kdy)+(zr.cim?'<br><span class="drobne">zrušil '+e(zr.cim)+'</span>':''):'—';
 if(n.roky_rozbito!=null)kdy+='<br><span class="drobne">rozbité '+e(roky(n.roky_rozbito))+'</span>';
 return '<tr><td data-label="Kde"><span class="stitek'+(n.kategorie==='rozbije_se_brzy'?' jiny':'')+'">'+e(KAT[n.kategorie]||n.kategorie)+'</span><br>'+odkaz(z.url,z.citace||'')+' '+e(z.nazev||'')+kde+'</td>'
  +'<td class="uryvek" data-label="Úryvek">'+zvyrazni(z.text,n.citace_v_textu)+'</td>'
  +'<td data-label="Na co odkazuje">'+cil+'</td><td data-label="Zrušeno">'+kdy+'</td><td data-label="Popis">'+e(n.popis||'')+rozsireni(n)+'</td></tr>';
}
var VERD={skutecna_chyba:'skutečná chyba',zamerny_odkaz:'záměrný odkaz',prechodny_stav:'přechodný stav',nejiste:'nejisté'};
var ZAV={vysoka:'vysoká',stredni:'střední',nizka:'nízká'};
var TISK={nezminuje:'text návrhu vadné ustanovení ani cíl nezmiňuje, chybu tedy neopravuje',zminuje_cil:'text návrhu zmiňuje cíl odkazu, ale ne vadné ustanovení',zminuje_ustanoveni:'text návrhu mění vadné ustanovení, oprava je možná',zminuje_ustanoveni_i_cil:'text návrhu mění vadné ustanovení a zmiňuje cíl, oprava je pravděpodobná',nestazeno:'text návrhu se nepodařilo stáhnout'};
function rozsireni(n){
 var h='',r=n.rozbor,d=n.doklady||{},p=n.dopad,dd=[];
 if(r)h+='<div class="rozbor"><span class="stitek v-'+e(r.verdikt)+'">'+e(VERD[r.verdikt]||r.verdikt)+'</span> <span class="stitek z-'+e(r.zavaznost)+'">závažnost '+e(ZAV[r.zavaznost]||r.zavaznost)+'</span><p>'+e(r.modelovy_priklad)+'</p><p class="drobne">'+e(r.zduvodneni)+(r.komu_vadi?' Komu vadí: '+e(r.komu_vadi)+'.':'')+' Posoudil jazykový model podle dokladů, ne právník.</p></div>';
 if(p&&p.duvod)h+='<p><b>'+(p.nikdo_neresi?'Proč je to závažné:':'Proč to není naléhavé:')+'</b> '+e(p.duvod)+'</p>';
 else if(p)h+='<p><b>Období bez řešení:</b> '+e(p.popis)+'</p>';
 (d.zruseni||[]).slice(0,2).forEach(function(z){dd.push('Zrušení: '+odkaz(z.url,(z.predpis||'')+' '+(z.ustanoveni||''))+(z.cely_predpis?'':' (ruší jen část)')+(z.casova_platnost?' (předpis s časovou platností)':'')+', „'+e(z.text)+'“');});
 if(d.zruseni_stav==='nedohledano')dd.push('Ustanovení, které cíl ruší, se v textech Sbírky dohledat nepodařilo. Datum zrušení je jen z metadat.');
 if(d.prevod_odkazu){var v=d.prevod_odkazu;dd.push('Převodní ustanovení: '+odkaz(v.url,(v.predpis||'')+' '+(v.ustanoveni||''))+', „'+e(v.text)+'“');}
 else if(d.zruseni_stav)dd.push('Převodní ustanovení, které by určovalo, jak odkaz na zrušený předpis číst, se v celé Sbírce nenašlo.');
 if(d.prechodne_ustanoveni){var q=d.prechodne_ustanoveni;dd.push('Přechodné ustanovení: '+odkaz(q.url,(q.predpis||'')+' '+(q.ustanoveni||''))+', „'+e(q.text)+'“');}
 (d.nastupce||[]).slice(0,2).forEach(function(x){dd.push('Možný nástupce ('+e(x.shoda)+'): '+odkaz(x.url,x.predpis)+' '+e(x.nazev||'')+', účinnost od '+e(datum(x.ucinnost_od))+(x.zruseni?', zrušen '+e(datum(x.zruseni)):''));});
 if(d.nastupce&&!d.nastupce.length)dd.push('Nástupce zrušeného předpisu se ve Sbírce nenašel.');
 (d.zminky_v_rusicim||[]).slice(0,2).forEach(function(x){if(d.prechodne_ustanoveni&&x.url===d.prechodne_ustanoveni.url)return;dd.push('Rušící předpis o předpisu s nálezem: '+odkaz(x.url,(x.predpis||'')+' '+(x.ustanoveni||''))+', „'+e(x.text)+'“');});
 (d.tisky||[]).forEach(function(t){dd.push('Sněmovní tisk '+odkaz(t.url_textu,String(t.tisk))+': '+e(TISK[t.stav]||t.stav)+(t.uryvek_ustanoveni?', „'+e(t.uryvek_ustanoveni)+'“':''));});
 if(d.pripominkove_rizeni)dd.push('Návrhy vyhlášek a nařízení v připomínkovém řízení: automaticky neověřeno, '+odkaz(d.pripominkove_rizeni.kde_hledat,'hledat v ODok')+'.');
 if(dd.length)h+='<details class="doklady"><summary>Doklady ze Sbírky a Sněmovny</summary><ul>'+dd.map(function(x){return '<li>'+x+'</li>';}).join('')+'</ul></details>';
 return h;
}
function stranky(){
 var pocet=Math.max(1,Math.ceil(vyfiltrovano.length/PO));
 var h='<button type="button" data-d="-1"'+(strana<=0?' disabled':'')+'>Předchozí</button><span>Strana '+(strana+1)+' z '+pocet+' · '+cs.format(vyfiltrovano.length)+' nálezů</span><button type="button" data-d="1"'+(strana>=pocet-1?' disabled':'')+'>Další</button>';
 document.getElementById('stranky-nahore').innerHTML=h;document.getElementById('stranky-dole').innerHTML=h;
}
function kresli(){
 var cast=vyfiltrovano.slice(strana*PO,strana*PO+PO);
 document.querySelector('#tabulka-nalezu tbody').innerHTML=cast.length?cast.map(radek).join(''):'<tr><td colspan="5">Nic nenalezeno.</td></tr>';
 stranky();
}
function filtruj(){
 var k=sel.value,t=document.getElementById('filtr-text').value.trim().toLowerCase();
 vyfiltrovano=N.filter(function(n){return (!k||n.kategorie===k)&&(!t||n._h.indexOf(t)>=0);});
 strana=0;kresli();
}
var cas;
sel.addEventListener('change',filtruj);
document.getElementById('filtr-text').addEventListener('input',function(){clearTimeout(cas);cas=setTimeout(filtruj,150);});
['stranky-nahore','stranky-dole'].forEach(function(id){document.getElementById(id).addEventListener('click',function(ev){var b=ev.target.closest('button');if(!b||b.disabled)return;strana+=+b.dataset.d;kresli();if(id==='stranky-dole')document.getElementById('nalezy').scrollIntoView();});});
filtruj();
})();
</script>
</body>
</html>
""";
}
