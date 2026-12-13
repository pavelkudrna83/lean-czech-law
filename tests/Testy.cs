// Testy čistých funkcí z src/Pravidla.cs. Spouští se `dotnet run src/pravo.cs -- test`.
namespace PravoLean;

public static class Testy
{
    static int ok, chyb;

    static void Rovno<T>(T cekano, T skutecne, string co)
    {
        if (EqualityComparer<T>.Default.Equals(cekano, skutecne)) ok++;
        else { chyb++; Console.WriteLine($"  ✗ {co}: čekáno «{cekano}», je «{skutecne}»"); }
    }

    static void Seznam(IEnumerable<string> cekano, IEnumerable<string> skutecne, string co)
        => Rovno(string.Join("|", cekano), string.Join("|", skutecne), co);

    static void Bezpecne(string co, Action a)
    {
        try { a(); }
        catch (Exception e) { chyb++; Console.WriteLine($"  ✗ {co}: {e.GetType().Name} {e.Message}"); }
    }

    public static int Spust()
    {
        Bezpecne("AktIri", () =>
        {
            Rovno("esel-esb:eli/cz/sb/2012/89", Pravidla.AktIri("esel-esb:eli/cz/sb/2012/89/2024-04-01/dokument/norma/cast_1/par_5/odst_1"), "AktIri fragmentu");
            Rovno("esel-esb:eli/cz/sb/1918/28", Pravidla.AktIri("esel-esb:eli/cz/sb/1918/28/1918-11-09/dokument"), "AktIri dokumentu");
            Rovno("esel-esb:eli/cz/sb/1993/1", Pravidla.AktIri("esel-esb:eli/cz/sb/1993/1"), "AktIri aktu samotného");
            Rovno<string?>(null, Pravidla.AktIri("něco jiného"), "AktIri nesmyslu");
        });

        Bezpecne("Kotva", () =>
        {
            Rovno("par_129-odst_1-pism_c", Pravidla.Kotva("esel-esb:eli/cz/sb/2012/89/2024-04-01/dokument/norma/cast_1/hlava_2/dil_3/oddil_1/par_129/odst_1/pism_c"), "kotva písmene");
            Rovno("par_130", Pravidla.Kotva("esel-esb:eli/cz/sb/2012/89/2024-04-01/dokument/norma/cast_1/hlava_2/par_130/frag_7977535"), "kotva s frag uzlem");
            Rovno("cl_2", Pravidla.Kotva("esel-esb:eli/cz/sb/1993/1/2024-01-01/dokument/norma/hlava_1/cl_2"), "kotva článku");
            Rovno<string?>(null, Pravidla.Kotva("esel-esb:eli/cz/sb/1918/28/1918-11-09/dokument"), "dokument nemá kotvu");
            Rovno<string?>(null, Pravidla.Kotva("esel-esb:eli/cz/sb/2012/89/2024-04-01/dokument/norma/cast_1/frag_1"), "uzel nad paragrafy nemá kotvu");
        });

        Bezpecne("KandidatniKotvy", () =>
        {
            Seznam(["cast_1-hlava_2-par_5-odst_1", "hlava_2-par_5-odst_1", "par_5-odst_1", "odst_1"],
                Pravidla.KandidatniKotvy("esel-esb:eli/cz/sb/2012/89/2024-04-01/dokument/norma/cast_1/hlava_2/par_5/odst_1/frag_9"), "všechny přípony cesty");
            Seznam(["prilohy-cl_7", "cl_7"], Pravidla.KandidatniKotvy("esel-esb:eli/cz/sb/1989/212/1990-01-01/dokument/prilohy/cl_7"), "příloha");
            Seznam(["cast_37"], Pravidla.KandidatniKotvy("esel-esb:eli/cz/sb/2007/296/2008-01-01/dokument/norma/cast_37"), "část");
            Seznam([], Pravidla.KandidatniKotvy("esel-esb:eli/cz/sb/2007/296/2008-01-01/dokument"), "dokument");
        });

        Bezpecne("VeZneniRetezce", () =>
        {
            Rovno(true, Pravidla.VeZneniRetezce("zákon č. 172/1988 Sb., o zemědělské dani, ve znění zákona č. 157/1989 Sb., zákona č. 574/1990 Sb. a zákona", "574/1990"), "citace v řetězu novel");
            Rovno(false, Pravidla.VeZneniRetezce("podle zákona č. 574/1990 Sb., ve znění pozdějších předpisů", "574/1990"), "citace před ve znění");
            Rovno(false, Pravidla.VeZneniRetezce("ve znění pozdějších předpisů. Podle zákona č. 574/1990 Sb. se", "574/1990"), "nová věta");
        });

        Bezpecne("JeJednorazovy", () =>
        {
            Rovno(true, Pravidla.JeJednorazovy("Zákon o státním rozpočtu České republiky na rok 2009"), "státní rozpočet");
            Rovno(true, Pravidla.JeJednorazovy("Zákon o státním závěrečném účtu České republiky za rok 1995"), "závěrečný účet");
            Rovno(false, Pravidla.JeJednorazovy("Zákon o rozpočtových pravidlech"), "rozpočtová pravidla platí trvale");
        });

        Bezpecne("CitujeCislo", () =>
        {
            Rovno(true, Pravidla.CitujeCislo("podle § 7 zákona č. 137/2006 Sb., o veřejných zakázkách", "137/2006 Sb."), "výslovné číslo");
            Rovno(true, Pravidla.CitujeCislo("zák. č. 51/1964 Zb. v znení", "51/1964 Sb."), "slovenská zkratka Zb.");
            Rovno(false, Pravidla.CitujeCislo("podmínky stanovené zákonem o odpadech", "185/2001 Sb."), "jen název");
            Rovno(false, Pravidla.CitujeCislo("zákona č. 1137/2006 Sb.", "137/2006 Sb."), "jiné číslo s podobnou koncovkou");
        });

        Bezpecne("Ustanoveni", () =>
        {
            Rovno("§ 5 odst. 1 písm. c)", Pravidla.Ustanoveni("par_5-odst_1-pism_c"), "paragraf, odstavec, písmeno");
            Rovno("čl. 2", Pravidla.Ustanoveni("cl_2"), "článek");
            Rovno("§ 17a", Pravidla.Ustanoveni("par_17a"), "paragraf s písmenem");
            Rovno("celý předpis", Pravidla.Ustanoveni(null), "bez kotvy");
        });

        Bezpecne("JeZruseni", () =>
        {
            Rovno(true, Pravidla.JeZruseni("zrušen."), "zrušen.");
            Rovno(true, Pravidla.JeZruseni(" Zrušeno "), "Zrušeno");
            Rovno(true, Pravidla.JeZruseni("zrušena"), "zrušena");
            Rovno(false, Pravidla.JeZruseni("Zrušuje se zákon č. 1/2000 Sb."), "zrušovací věta není poznámka");
            Rovno(false, Pravidla.JeZruseni(null), "null");
            Rovno(true, Pravidla.JeZruseni("(2) zrušen"), "odstavec (2) zrušen");
            Rovno(true, Pravidla.JeZruseni("(b) (zrušeno)"), "písmeno se závorkou");
            Rovno(true, Pravidla.JeZruseni("§ 13 zrušen"), "paragraf zrušen");
            Rovno(true, Pravidla.JeZruseni("a) zrušeno"), "písmeno a) zrušeno");
            Rovno(true, Pravidla.JeZruseni("(Zrušen.)"), "v závorce s tečkou");
            Rovno(false, Pravidla.JeZruseni("c) okamžitým zrušením,"), "zrušením není poznámka");
            Rovno(false, Pravidla.JeZruseni("Zrušení registrace"), "nadpis Zrušení");
        });

        Bezpecne("AktualniZneni", () =>
        {
            var d = new DateOnly(2026, 12, 11);
            var z = new[]
            {
                new Zneni(1, null, null, false, "PUBLIKOV"),
                new Zneni(2, new(2020, 1, 1), new(2024, 12, 31), false, "PUBLIKOV"),
                new Zneni(3, new(2025, 1, 1), null, false, "PUBLIKOV"),
                new Zneni(4, new(2027, 1, 1), null, false, "PUBLIKOV"),
            };
            Rovno(3L, Pravidla.AktualniZneni(z, d)?.DokumentId, "účinné dnes");
            Rovno(4L, Pravidla.PosledniBudouciZneni(z, d)?.DokumentId, "vyhlášené budoucí znění");
            Rovno(null, Pravidla.PosledniBudouciZneni(z, new(2027, 6, 1))?.DokumentId, "budoucí znění není");
            Rovno(6L, Pravidla.PosledniBudouciZneni([.. z, new Zneni(5, new(2027, 7, 1), null, true, "PUBLIKOV"), new Zneni(6, new(2028, 1, 1), null, false, "PUBLIKOV")], d)?.DokumentId, "nejvzdálenější účinné budoucí znění");
            Rovno(2L, Pravidla.AktualniZneni(z, new(2024, 12, 31))?.DokumentId, "poslední den účinnosti");
            var jenDepublik = new[] { new Zneni(5, new(2025, 1, 1), null, false, "DEPUBLIK") };
            Rovno<long?>(null, Pravidla.AktualniZneni(jenDepublik, d)?.DokumentId, "depublikované se nebere");
        });

        Bezpecne("NemoznaData", () =>
        {
            Seznam(["31. dubna"], Pravidla.NemoznaData("lhůta končí 31. dubna každého roku"), "31. dubna");
            Seznam(["30. února 2010"], Pravidla.NemoznaData("dne 30. února 2010 nabývá"), "30. února");
            Seznam(["29. února 2023"], Pravidla.NemoznaData("do 29. února 2023"), "29. února nepřestupného roku");
            Seznam([], Pravidla.NemoznaData("do 29. února 2024 a 31. března"), "platná data");
            Seznam(["31. listopadu"], Pravidla.NemoznaData("k 31.listopadu"), "bez mezery");
        });

        Bezpecne("ZdvojenaSlova", () =>
        {
            Seznam(["podle podle"], Pravidla.ZdvojenaSlova("se postupuje podle podle § 5"), "podle podle");
            Seznam([], Pravidla.ZdvojenaSlova("ze státního fondu Fondu národního majetku"), "jiná velikost písmen bývá název");
            Seznam([], Pravidla.ZdvojenaSlova("které se se souhlasem vlastníka"), "se se je běžná vazba");
            Seznam([], Pravidla.ZdvojenaSlova("soudce Ústavního soudu soudu nižšího stupně"), "podstatné jméno ve dvou rolích");
            Seznam([], Pravidla.ZdvojenaSlova("b) náklady náklady, které vznikly"), "definiční vazba");
            Seznam(["humánního humánního"], Pravidla.ZdvojenaSlova("Název humánního humánního léčivého přípravku"), "zdvojené přídavné jméno");
            Seznam(["při při"], Pravidla.ZdvojenaSlova("spáchané při při dovozu"), "zdvojená předložka");
            Rovno(true, Pravidla.SlepenaTabulka("chirurgiedětská chirurgiedětská chirurgiespecializovaná způsobilostspecializovaná způsobilostspecializovaná"), "slepené buňky tabulky");
            Rovno(false, Pravidla.SlepenaTabulka("Vláda nařizuje podle podle § 11 odst. 1 zákona č. 383/2012 Sb., o podmínkách obchodování s povolenkami"), "běžná věta");
            Seznam([], Pravidla.ZdvojenaSlova("písm. a) a b)"), "výčet");
            Seznam([], Pravidla.ZdvojenaSlova("odst. 1 1"), "čísla");
            Seznam([], Pravidla.ZdvojenaSlova("tak, tak aby"), "čárka mezi slovy");
        });

        Bezpecne("ZamernyOdkazNaZruseny", () =>
        {
            Rovno(true, Pravidla.ZamernyOdkazNaZruseny("Řízení zahájená přede dnem nabytí účinnosti tohoto zákona se dokončí podle dosavadních právních předpisů."), "přechodné ustanovení");
            Rovno(true, Pravidla.ZamernyOdkazNaZruseny("Zrušuje se zákon č. 40/1964 Sb., občanský zákoník."), "zrušovací ustanovení");
            Rovno(true, Pravidla.ZamernyOdkazNaZruseny("V zákoně č. 40/1964 Sb. se § 5 mění takto:"), "novelizační bod");
            Rovno(true, Pravidla.ZamernyOdkazNaZruseny("podle zákona č. 1/1990 Sb., ve znění účinném do 31. prosince 2013,"), "výslovně historické znění");
            Rovno(false, Pravidla.ZamernyOdkazNaZruseny("Správní orgán postupuje podle § 13 zákona č. 101/2000 Sb."), "běžný odkaz");
            Rovno(true, Pravidla.ZamernyOdkazNaZruseny("Za § 200i se připojují nové § 200j, 200k a 200l, které znějí:"), "novelizační věta v zákoně");
            Rovno(true, Pravidla.ZamernyOdkazNaZruseny("(2) Byl-li podnikatel podle odstavce 1 povinen vést oddělenou evidenci podle zákona č. 151/2000 Sb.,"), "byl-li");
            Rovno(true, Pravidla.ZamernyOdkazNaZruseny("2. Došlo-li před 1. lednem 2008 k přerušení poskytování podle § 12 zákona č. 88/1968 Sb.,"), "došlo-li před datem");
            Rovno(true, Pravidla.ZamernyOdkazNaZruseny("(1) Strany a hnutí, které vznikly podle zákona č. 15/1990 Sb., o politických stranách,"), "vznikly podle");
            Rovno(true, Pravidla.ZamernyOdkazNaZruseny("(6) Osvobození, úlevy a výjimky přiznané podle § 22 odst. 3 zákona č. 76/1952 Sb.,"), "přiznané podle");
            Rovno(false, Pravidla.ZamernyOdkazNaZruseny("– u veřejných zakázek (§ 7 zákona č. 137/2006 Sb., o veřejných zakázkách) vyplněné formuláře"), "zastaralý odkaz zůstává");
            Rovno(true, Pravidla.ZamernyOdkazNaZruseny("Změna zákona o pojišťovnictví"), "nadpis změny zákona");
            Rovno(true, Pravidla.ZamernyOdkazNaZruseny("Přechodná ustanovení"), "nadpis přechodná ustanovení");
            Rovno(true, Pravidla.ZamernyOdkazNaZruseny("Společná, přechodná a závěrečná ustanovení"), "nadpis hlavy");
            Rovno(true, Pravidla.ZamernyOdkazNaZruseny("Zrušovací ustanovení"), "nadpis zrušovací");
            Rovno(true, Pravidla.ZamernyOdkazNaZruseny("Přechodné ustanovení"), "nadpis v jednotném čísle");
            Rovno(true, Pravidla.ZamernyOdkazNaZruseny("podle zákona č. 1/2010 Sb., ve znění účinném ode dne 1. ledna 2016,"), "ve znění účinném ode dne");
            Rovno(true, Pravidla.ZamernyOdkazNaZruseny("podle zákona č. 61/1988 Sb., který byl zrušen zákonem č. 44/1988 Sb.,"), "text sám říká, že byl zrušen");
        });

        Bezpecne("CitovanePredpisy", () =>
        {
            Seznam(["561/2004 Sb."], Pravidla.CitovanePredpisy("Vládní návrh zákona, kterým se mění zákon č. 561/2004 Sb., o předškolním … vzdělávání (školský zákon), ve znění pozdějších předpisů, a další související zákony"), "jeden zákon");
            Seznam(["283/1991 Sb.", "26/1993 Sb."], Pravidla.CitovanePredpisy("zákon č. 283/1991 Sb., o Policii České republiky ve znění zákona č. 26/1993 Sb."), "dva");
            Seznam(["361/2000 Sb.", "13/1997 Sb."], Pravidla.CitovanePredpisy("kterým se mění zákon č. 361/2000 Sb. a zákon č. 13/1997 Sb., o pozemních komunikacích, a zákon č. 361/2000 Sb."), "bez opakování");
        });
        Bezpecne("JeNovela", () =>
        {
            Rovno(true, Pravidla.JeNovela("Zákon, kterým se mění zákon č. 586/1992 Sb., o daních z příjmů"), "kterým se mění");
            Rovno(true, Pravidla.JeNovela("Zákon o změně některých zákonů v souvislosti s …"), "o změně");
            Rovno(true, Pravidla.JeNovela("Vyhláška, kterou se mění vyhláška č. 268/2009 Sb., o technických požadavcích na stavby"), "novela vyhlášky");
            Rovno(true, Pravidla.JeNovela("Nařízení vlády, kterým se mění nařízení vlády č. 361/2007 Sb."), "novela nařízení");
            Rovno(true, Pravidla.JeNovela("Vyhláška o změně některých vyhlášek v oblasti zdravotnictví"), "vyhláška o změně");
            Rovno(false, Pravidla.JeNovela("Vyhláška o technických požadavcích na stavby"), "běžná vyhláška");
            Rovno(false, Pravidla.JeNovela("Zákon o zpracování osobních údajů"), "samostatný zákon");
            Rovno(true, Pravidla.JeNovela("Zákon, kterým se zrušují některé zastaralé právní předpisy"), "zrušovací zákon");
            Rovno(true, Pravidla.JeNovela("Zákon o zrušení některých právních předpisů"), "o zrušení");
            Rovno(false, Pravidla.JeNovela("Zákon o daních z příjmů a o změně zákona č. 1/1990 Sb."), "samostatný zákon, který mimochodem mění jiný");
        });

        Console.WriteLine($"Testy: {ok} prošlo, {chyb} selhalo");
        return chyb == 0 ? 0 : 1;
    }
}
