// Který předpis chybu způsobil: z konsolidačních vazeb e-Sbírky (novela → fragment cílového předpisu, typ instrukce)
// vybere zásah, který cílové ustanovení zrušil, přečísloval nebo naposledy změnil.
namespace PravoLean;

/// <summary>Jeden zásah novely do ustanovení cílového předpisu.</summary>
public sealed record Zasah(string Kotva, string Typ, DateOnly Od, string Novela);

public static partial class Pravidla
{
    static readonly HashSet<string> RusiciTypy = ["ZRUSCAST", "PRECISLUJE"];
    static readonly HashSet<string> MenicTypy = ["UPRAVUJE", "ZAMENUJE"];

    static bool JePredpona(string predpona, string kotva) => kotva == predpona || kotva.StartsWith(predpona + "-", StringComparison.Ordinal);

    static string? Rodic(string kotva) => kotva.LastIndexOf('-') is var i and > 0 ? kotva[..i] : null;

    /// <summary>Zásah, který nejspíš způsobil, že citované ustanovení chybí nebo je zrušené. Pořadí: zrušení nebo přečíslování
    /// ustanovení či jeho nadřazeného uzlu, pak zrušení, přečíslování nebo vložení sousedního ustanovení (posun číslování),
    /// pak změna nadřazeného uzlu. V rámci stupně vyhrává nejhlubší a nejpozdější zásah. Zásahy po dni kontroly se nepočítají.</summary>
    public static (Zasah Zasah, int Stupen)? PuvodChyby(IEnumerable<Zasah> zasahy, string kotva, DateOnly den)
    {
        var rodic = Rodic(kotva);
        var kandidati = zasahy.Where(z => z.Od <= den).Select(z =>
        {
            var stupen = RusiciTypy.Contains(z.Typ) && JePredpona(z.Kotva, kotva) ? 1
                : (RusiciTypy.Contains(z.Typ) || z.Typ == "VKLADA") && rodic is not null && Rodic(z.Kotva) == rodic ? 2
                : MenicTypy.Contains(z.Typ) && JePredpona(z.Kotva, kotva) ? 3
                : 0;
            return (z, stupen);
        }).Where(x => x.stupen > 0);
        var nej = kandidati.OrderBy(x => x.stupen).ThenByDescending(x => x.z.Kotva.Length).ThenByDescending(x => x.z.Od).FirstOrDefault();
        return nej.z is null ? null : (nej.z, nej.stupen);
    }

    /// <summary>Věta pro čtenáře o původu chyby.</summary>
    public static string PopisPuvodu(Zasah z, int stupen, string citaceNovely) => stupen switch
    {
        1 when z.Typ == "PRECISLUJE" => $"Ustanovení přečísloval předpis {citaceNovely} s účinností od {z.Od:d. M. yyyy}.",
        1 => $"Ustanovení zrušil předpis {citaceNovely} s účinností od {z.Od:d. M. yyyy}.",
        2 => $"Číslování posunul předpis {citaceNovely}, který s účinností od {z.Od:d. M. yyyy} {(z.Typ == "VKLADA" ? "vložil" : z.Typ == "PRECISLUJE" ? "přečísloval" : "zrušil")} sousední {Ustanoveni(z.Kotva)}.",
        _ => $"Ustanovení naposledy změnil předpis {citaceNovely} s účinností od {z.Od:d. M. yyyy}.",
    };
}
