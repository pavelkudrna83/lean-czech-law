// Generátor důkazů v Lean 4. Z nalezy.json a osnovy.json (zapisuje je podpříkaz kontrola) vyrobí moduly v lean/Pravo/Gen:
//   O_<rok>_<číslo>.lean  osnova účinného znění cílového předpisu jako seřazený vyhledávací strom kódů kotev,
//                         věta, že strom je seřazený, a kontrola kódování na první kotvě,
//   Zrusene.lean          strom kódů citací zrušených předpisů Sbírky,
//   Nalezy.lean           jedna věta za každý nález („kotva v osnově není", „cíl je mezi zrušenými"),
//   Audit.lean            kontrola, že věty stojí jen na standardních axiomech.
// Ke každému nálezu s větou zapíše do nalezy.json pole "lean". Ověření samo dělá `lake build` ve složce lean/.
using System.Numerics;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace PravoLean;

public static class Lean
{
    /// <summary>Kód řetězce stejný jako Pravo.kod v Lean: bajty UTF-8 jako číslo o základu 256 s vedoucí jedničkou.</summary>
    public static BigInteger Kod(string s)
    {
        BigInteger a = 1;
        foreach (var b in Encoding.UTF8.GetBytes(s)) a = a * 256 + b;
        return a;
    }

    /// <summary>Jméno modulu předpisu: "100/2004 Sb." → "O_2004_100".</summary>
    public static string Jmeno(string citace)
    {
        var c = citace.Split(' ')[0].Split('/');
        return $"O_{c[1]}_{c[0]}";
    }

    /// <summary>Vyvážený vyhledávací strom v syntaxi Lean (Pravo.Strom), prvky seřazené a bez opakování.</summary>
    public static string Strom(IEnumerable<BigInteger> kody)
    {
        var a = kody.Distinct().Order().ToArray();
        var sb = new StringBuilder();
        void Uzel(int od, int po)
        {
            if (od > po) { sb.Append(".prazdny"); return; }
            var s = (od + po) / 2;
            sb.Append("(.uzel ");
            Uzel(od, s - 1);
            sb.Append(' ').Append(a[s]).Append(' ');
            Uzel(s + 1, po);
            sb.Append(')');
        }
        Uzel(0, a.Length - 1);
        return sb.ToString();
    }

    /// <summary>Řetězcový literál Lean.</summary>
    public static string Retezec(string s) => "\"" + s.Replace("\\", "\\\\").Replace("\"", "\\\"").Replace("\n", "\\n") + "\"";

    static string Komentar(string? s) => (s ?? "").Replace("-/", "- /").Replace("/-", "/ -");

    public static int Spust(string nalezyCesta, string osnovyCesta, string leanDir)
    {
        var nalezyDoc = JsonNode.Parse(File.ReadAllText(nalezyCesta))!.AsObject();
        var osnovy = JsonNode.Parse(File.ReadAllText(osnovyCesta))!.AsObject();
        var den = osnovy["datum_stavu"]!.GetValue<string>();
        var gen = Path.Combine(leanDir, "Pravo", "Gen");
        if (Directory.Exists(gen)) Directory.Delete(gen, true);
        Directory.CreateDirectory(gen);

        var predpisy = osnovy["predpisy"]!.AsObject();
        foreach (var (citace, kotvyNode) in predpisy)
        {
            var kotvy = kotvyNode!.AsArray().Select(k => k!.GetValue<string>()).ToList();
            if (kotvy.Count == 0) continue;
            var kody = kotvy.Select(Kod).ToList();
            var horni = kody.Max() + 1;
            var jm = Jmeno(citace);
            File.WriteAllText(Path.Combine(gen, jm + ".lean"), $$"""
                import Pravo.Zaklad
                set_option maxRecDepth 100000

                namespace Pravo.Gen.{{jm}}

                /-- Osnova účinného znění předpisu {{citace}} ke dni {{den}} podle e-Sbírky: {{kotvy.Count}} kotev ustanovení. -/
                def osnova : Strom := {{Strom(kody)}}

                def horni : Nat := {{horni}}

                theorem serazeno : osnova.serazeny 0 horni = true := by decide +kernel

                /-- Kódování v generátoru odpovídá funkci `kod`: první kotva osnovy se ve stromu najde. -/
                theorem kodovani : osnova.obsahuje (kod {{Retezec(kotvy[0])}}) = true := by decide +kernel

                end Pravo.Gen.{{jm}}

                """);
        }

        var zrusene = osnovy["zrusene"]!.AsArray().Select(z => z!.GetValue<string>()).ToList();
        File.WriteAllText(Path.Combine(gen, "Zrusene.lean"), $$"""
            import Pravo.Zaklad
            set_option maxRecDepth 100000

            namespace Pravo.Gen.Zrusene

            /-- Citace předpisů Sbírky zákonů, které jsou ke dni {{den}} podle metadat e-Sbírky zrušené: {{zrusene.Count}} předpisů. -/
            def strom : Strom := {{Strom(zrusene.Select(Kod))}}

            end Pravo.Gen.Zrusene

            """);

        var vety = new StringBuilder();
        var jmenaVet = new List<string>();
        var moduly = new SortedSet<string> { "Zrusene" };
        foreach (var n in nalezyDoc["nalezy"]!.AsArray().Select(x => x!.AsObject()))
        {
            n.Remove("lean");
            var id = n["id"]!.GetValue<string>();
            var kat = n["kategorie"]!.GetValue<string>();
            var cilCitace = n["cil"]?["citace"]?.GetValue<string>();
            var cilKotva = n["cil"]?["kotva"]?.GetValue<string>();
            var veta = "n" + id[1..].ToLowerInvariant().Replace('-', '_');
            var popis = $"{id}: {n["zdroj"]?["citace"]} {n["zdroj"]?["ustanoveni"]} – {n["popis"]}";
            string? tvrzeni = null, dukaz = null, citelne = null;
            if (kat == "odkaz_na_neexistujici_ustanoveni" && cilCitace is not null && cilKotva is not null && predpisy.ContainsKey(cilCitace) && predpisy[cilCitace]!.AsArray().Count > 0)
            {
                var jm = Jmeno(cilCitace);
                moduly.Add(jm);
                tvrzeni = $"kod {Retezec(cilKotva)} ∉ Gen.{jm}.osnova.prvky";
                dukaz = $"Strom.nenalezeno Gen.{jm}.osnova 0 Gen.{jm}.horni _ Gen.{jm}.serazeno (by decide +kernel)";
                citelne = $"{Pravidla.Ustanoveni(cilKotva)} v osnově účinného znění předpisu {cilCitace} není.";
            }
            else if (kat is "odkaz_na_zruseny_predpis" or "zmocneni_ze_zruseneho_predpisu" && cilCitace is not null && zrusene.Contains(cilCitace))
            {
                tvrzeni = $"kod {Retezec(cilCitace)} ∈ Gen.Zrusene.strom.prvky";
                dukaz = "Strom.nalezeno _ _ (by decide +kernel)";
                citelne = $"Předpis {cilCitace} je mezi zrušenými předpisy.";
            }
            if (tvrzeni is null) continue;
            vety.Append($"/-- {Komentar(popis)} -/\ntheorem {veta} : {tvrzeni} :=\n  {dukaz}\n\n");
            jmenaVet.Add("Pravo.Gen." + veta);
            n["lean"] = new JsonObject { ["veta"] = "Pravo.Gen." + veta, ["tvrzeni"] = citelne };
        }

        File.WriteAllText(Path.Combine(gen, "Nalezy.lean"),
            string.Join("\n", moduly.Select(m => $"import Pravo.Gen.{m}")) + "\nset_option maxRecDepth 100000\n\nnamespace Pravo.Gen\n\n" + vety + "end Pravo.Gen\n");
        File.WriteAllText(Path.Combine(gen, "Audit.lean"),
            "import Pravo.Gen.Nalezy\nimport Pravo.Audit\n\n#jen_standardni_axiomy Pravo.Strom.nenalezeno Pravo.Strom.nalezeno\n"
            + string.Concat(jmenaVet.Chunk(200).Select(ch => "#jen_standardni_axiomy " + string.Join(" ", ch) + "\n")));

        nalezyDoc["lean"] = new JsonObject { ["vet"] = jmenaVet.Count, ["predpisu"] = predpisy.Count, ["datum_stavu"] = den };
        File.WriteAllText(nalezyCesta, nalezyDoc.ToJsonString(new JsonSerializerOptions { WriteIndented = true, Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
        Console.WriteLine($"Lean: {jmenaVet.Count} vět, {predpisy.Count} osnov předpisů, {zrusene.Count} zrušených předpisů → {gen}");
        return 0;
    }
}
