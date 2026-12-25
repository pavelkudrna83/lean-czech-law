namespace PravoLean;

/// <summary>
/// Hlídání místa na disku pro převod s vlastním pracovním prostorem (PRAVO_TMP, zakládá ho server/prostor.sh).
/// Před každým dotazem se podívá, jestli je prostor připojený a jestli v něm i na disku s kódem zbývá místo. Bez PRAVO_TMP
/// nic nehlídá. Prahy v GB jdou přepsat proměnnými PRAVO_MIN_SYSTEM_GB a PRAVO_MIN_PROSTOR_GB.
/// </summary>
public static class Misto
{
    public static string? Tmp => Environment.GetEnvironmentVariable("PRAVO_TMP") is { Length: > 0 } t ? t : null;

    static long Prah(string promenna, long vychozi) => long.TryParse(Environment.GetEnvironmentVariable(promenna), out var p) ? p : vychozi;

    /// <summary>Rozhodne z volných bajtů, co chybí. Nepřipojený prostor má null. Vrací null, když je místa dost.</summary>
    public static string? Posud(long? prostor, long system, long minProstorGb, long minSystemGb) =>
        prostor is null ? "pracovní prostor není připojený"
        : system < minSystemGb << 30 ? $"na systémovém disku zbývá {system >> 30} GB, práh {minSystemGb} GB"
        : prostor < minProstorGb << 30 ? $"v pracovním prostoru zbývá {prostor >> 30} GB, práh {minProstorGb} GB"
        : null;

    /// <summary>Důvod, proč teď nezačínat další dotaz, nebo null.</summary>
    public static string? Chybi()
    {
        if (Tmp is not { } tmp) return null;
        return Posud(Directory.Exists(tmp) ? new DriveInfo(tmp).AvailableFreeSpace : null,
            new DriveInfo(Directory.GetCurrentDirectory()).AvailableFreeSpace, Prah("PRAVO_MIN_PROSTOR_GB", 2), Prah("PRAVO_MIN_SYSTEM_GB", 10));
    }
}
