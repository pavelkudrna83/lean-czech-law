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
            Rovno(true, Pravidla.JeJednorazovy("Vyhláška o Programu statistických zjišťování na rok 2021"), "statistický program na jeden rok");
            Rovno(true, Pravidla.JeJednorazovy("Nařízení vlády o úpravě náhrady za ztrátu na výdělku po skončení pracovní neschopnosti vzniklé pracovním úrazem nebo nemocí z povolání"), "roční valorizace náhrady");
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
            Seznam([], Pravidla.NemoznaData("Pod Vodárenskou věží 4, 182 08 Praha 89. prosince 20204. ledna 2026"), "tabulka bez mezer slepí PSČ a den, den nad 31 není chyba");
            Seznam(["31. června 1990"], Pravidla.NemoznaData("Praha, dne 31. června 1990."), "31. června je chyba");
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
            Rovno(true, Pravidla.JeNovela("Vyhláška federálního ministerstva dopravy o změně vyhlášky č. 1/1980 Sb., kterou se vydávají základní podmínky"), "vydavatel mezi druhem a „o změně“");
            Rovno(true, Pravidla.JeNovela("Vyhláška federálního ministerstva paliv a energetiky o změně a doplnění vyhlášky federálního ministerstva paliv a energetiky č. 106/1977 Sb."), "o změně a doplnění");
            Rovno(true, Pravidla.JeNovela("Vyhláška Českého úřadu zeměměřického a katastrálního o doplnění vyhlášky Českého úřadu zeměměřického a katastrálního č. 126/1993 Sb."), "o doplnění vyhlášky");
            Rovno(true, Pravidla.JeNovela("Nařízení vlády České a Slovenské Federativní Republiky, kterým se mění a doplňuje nařízení vlády Československé socialistické republiky č. 223/1988 Sb."), "vydavatel před „kterým se mění“");
            Rovno(false, Pravidla.JeNovela("Vyhláška ministerstva životního prostředí České republiky o zřízení chráněné krajinné oblasti"), "vydavatel a vlastní obsah");
            Rovno(false, Pravidla.JeNovela("Nařízení vlády o podmínkách provádění agroenvironmentálních opatření"), "vlastní obsah");
            Rovno(false, Pravidla.JeNovela("Nařízení vlády, kterým se stanoví výše příspěvku a kterým se mění nařízení vlády č. 1/2000 Sb."), "vlastní obsah a k tomu změna jiného");
        });

        Bezpecne("Rozdil", () =>
        {
            static System.Text.Json.Nodes.JsonObject N(string id, string kat, string zdroj, string? kotva, string? cil, string? cilKotva, string text) => new()
            {
                ["id"] = id, ["kategorie"] = kat,
                ["zdroj"] = new System.Text.Json.Nodes.JsonObject { ["citace"] = zdroj, ["kotva"] = kotva, ["text"] = text },
                ["cil"] = cil is null ? null : new System.Text.Json.Nodes.JsonObject { ["citace"] = cil, ["kotva"] = cilKotva },
            };
            var a = N("N0001", "rozbije_se_brzy", "1/2000 Sb.", "par_1", "2/2001 Sb.", "par_5", "text A");
            var aPrecislovany = N("N0007", "rozbije_se_brzy", "1/2000 Sb.", "par_1", "2/2001 Sb.", "par_5", "text A po novele jinde v odstavci");
            var b = N("N0002", "zdvojene_slovo", "3/2003 Sb.", "par_2", null, null, "podle podle zákona");
            var bJinyText = N("N0003", "zdvojene_slovo", "3/2003 Sb.", "par_2", null, null, "a a dále");
            Rovno(Rozdil.Klic(a), Rozdil.Klic(aPrecislovany), "odkaz se pozná podle zdroje a cíle, ne podle id ani textu");
            Rovno(false, Rozdil.Klic(b) == Rozdil.Klic(bJinyText), "textový nález se rozlišuje i textem");
            Rovno(false, Rozdil.Klic(N("N0004", "odkaz_na_zruseny_predpis", "4/2004 Sb.", null, "2/2001 Sb.", null, "řádek 1 přílohy"))
                == Rozdil.Klic(N("N0005", "odkaz_na_zruseny_predpis", "4/2004 Sb.", null, "2/2001 Sb.", null, "řádek 2 přílohy")), "odkazy v příloze bez kotvy se rozlišují textem");
            var (nove, zmizele) = Rozdil.Porovnej([a, b], [aPrecislovany, bJinyText]);
            Seznam(["N0003"], nove.Select(n => n["id"]!.GetValue<string>()), "nové nálezy");
            Seznam(["N0002"], zmizele.Select(n => n["id"]!.GetValue<string>()), "zmizelé nálezy");
            var (bezZmen, nic) = Rozdil.Porovnej([a], [a]);
            Rovno(0, bezZmen.Count + nic.Count, "stejný běh nemá rozdíl");
        });

        Bezpecne("MeniSeNovelami", () =>
        {
            foreach (var d in new[] { "ZAKON", "ZAKONUST", "VYHLASKA", "NARIZVLA", "NARIZENI", "VYHLASVL", "OPATRZAK" })
                Rovno(true, Pravidla.MeniSeNovelami(d), $"{d} se drží aktuální novelami");
            foreach (var d in new[] { "NALEZ", "ZNENIUPL", "SDELENI", "SDELENIUS", "OZNAMENI", "USNESENI", "ROZHOD", "OPATRENI", "OZNREDAK", "DEKRET" })
                Rovno(false, Pravidla.MeniSeNovelami(d), $"{d} je text k době vydání, odkaz na tehdejší právo je správně");
        });
        Bezpecne("NovejsiMetadata", () =>
        {
            Rovno(true, Pravidla.NovejsiMetadata(null, 18840), "první záznam se bere");
            Rovno(true, Pravidla.NovejsiMetadata(18840, 47108), "novější záznam (se zrušením) nahradí starší");
            Rovno(false, Pravidla.NovejsiMetadata(47474, 18086), "starší záznam bez zrušení nepřepíše novější");
        });
        Bezpecne("ZanikneSCilem", () =>
        {
            Rovno(true, Pravidla.ZanikneSCilem(new DateOnly(2027, 1, 1), new DateOnly(2027, 1, 1)), "prováděcí vyhláška končí se zákonem");
            Rovno(true, Pravidla.ZanikneSCilem(new DateOnly(2026, 6, 1), new DateOnly(2027, 1, 1)), "zdroj končí dřív");
            Rovno(false, Pravidla.ZanikneSCilem(null, new DateOnly(2027, 1, 1)), "zdroj zrušený není");
            Rovno(false, Pravidla.ZanikneSCilem(new DateOnly(2028, 1, 1), new DateOnly(2027, 1, 1)), "zdroj přežije cíl");
        });
        Bezpecne("UvodniVeta", () =>
        {
            Rovno(true, Pravidla.UvodniVeta("Česká národní banka stanoví podle § 110 odst. 1 zákona č. 426/2011 Sb., o důchodovém spoření:"), "vyhláška stanoví podle");
            Rovno(true, Pravidla.UvodniVeta("Vláda nařizuje k provedení zákona č. 220/1999 Sb., o průběhu základní nebo náhradní služby:"), "vláda nařizuje k provedení");
            Rovno(true, Pravidla.UvodniVeta("Federální ministerstvo financí na základě § 4 a § 2 odst. 3 zákona č. 499/1990 Sb., o přepočtu devizových aktiv, stanoví:"), "na základě … stanoví");
            Rovno(true, Pravidla.UvodniVeta("Předsednictvo České národní rady se usneslo podle čl. 121 odst. 3 ústavního zákona č. 143/1968 Sb., o československé federaci, na tomto zákonném opatření:"), "zákonné opatření");
            Rovno(true, Pravidla.UvodniVeta("Vláda České a Slovenské Federativní Republiky podle čl. 79 ústavního zákona č. 143/1968 Sb., o československé federaci, na základě § 70 odst. 3 hospodářského zákoníku nařizuje:"), "vláda podle … nařizuje");
            Rovno(false, Pravidla.UvodniVeta("(3) Orgán veřejné správy postupuje podle § 26 zákona č. 320/2001 Sb."), "běžné ustanovení");
            Rovno(false, Pravidla.UvodniVeta("Ministerstvo stanoví podle § 5 zákona č. 1/2000 Sb. vyhláškou podrobnosti o:"), "zmocnění v těle zákona není úvodní věta");
        });
        Bezpecne("ZrusenUzPredUcinnosti", () =>
        {
            Rovno(true, Pravidla.ZrusenUzPredUcinnosti(new DateOnly(1990, 7, 1), new DateOnly(1962, 1, 1)), "rehabilitace odkazuje na trestní zákon zrušený dávno před ní");
            Rovno(true, Pravidla.ZrusenUzPredUcinnosti(new DateOnly(1991, 1, 1), new DateOnly(1991, 1, 1)), "cíl zrušen v den účinnosti zdroje (zdroj ho nahradil)");
            Rovno(false, Pravidla.ZrusenUzPredUcinnosti(new DateOnly(2001, 6, 1), new DateOnly(2019, 4, 24)), "cíl zrušen až později, odkaz zastaral");
            Rovno(false, Pravidla.ZrusenUzPredUcinnosti(null, new DateOnly(2019, 4, 24)), "bez data účinnosti zdroje");
        });
        Bezpecne("ZamernyOdkaz – předmět zřízený podle starého zákona", () =>
        {
            Rovno(true, Pravidla.ZamernyOdkazNaZruseny("(10) Národní parky a chráněné krajinné oblasti vyhlášené podle § 8 zákona č. 40/1956 Sb. jsou nadále chráněny jako národní parky"), "vyhlášené podle");
            Rovno(true, Pravidla.ZamernyOdkazNaZruseny("w) stanoví převod zvláště chráněných území zřízených podle zákona č. 40/1956 Sb., o státní ochraně přírody,"), "zřízených podle");
            Rovno(true, Pravidla.ZamernyOdkazNaZruseny("Změna a doplnění zákona České národní rady č. 550/1991 Sb., o všeobecném zdravotním pojištění"), "nadpis novelizační části „Změna a doplnění zákona“");
            Rovno(true, Pravidla.ZamernyOdkazNaZruseny("ZMĚNA A DOPLNĚNÍ ZÁKONA Č. 42/1994 SB., O PENZIJNÍM PŘIPOJIŠTĚNÍ"), "nadpis velkými písmeny");
            Rovno(false, Pravidla.ZamernyOdkazNaZruseny("(2) Na činnost policie se vztahuje zákon č. 101/2000 Sb., o ochraně osobních údajů, s výjimkou § 16 až 19"), "obyčejný odkaz");
            Rovno(false, Pravidla.ZamernyOdkazNaZruseny("Pro příslušnost stavebního úřadu se použije § 94j zákona č. 183/2006 Sb. obdobně."), "použije se obdobně");
        });
        Bezpecne("DeklaratorniAkt", () =>
        {
            Rovno(true, Pravidla.DeklaratorniAkt("Vyhláška ministerstva životního prostředí České republiky o zřízení chráněné krajinné oblasti Železné hory"), "zřízení CHKO");
            Rovno(true, Pravidla.DeklaratorniAkt("Vyhláška ministerstva životního prostředí České republiky o zřízení státních přírodních rezervací Borek u Velhartic"), "zřízení rezervací");
            Rovno(true, Pravidla.DeklaratorniAkt("Vyhláška Ministerstva zdravotnictví, kterou se prohlašují další zdroje přirozeně se vyskytujících minerálních vod za přírodní léčivý zdroj"), "prohlášení léčivého zdroje");
            Rovno(true, Pravidla.DeklaratorniAkt("Vyhláška Ministerstva zdravotnictví o ochranných pásmech přírodního léčivého zdroje v Hronově"), "ochranná pásma");
            Rovno(false, Pravidla.DeklaratorniAkt("Vyhláška o rozsahu činností depozitáře účastnického fondu"), "běžná prováděcí vyhláška");
            Rovno(false, Pravidla.DeklaratorniAkt("Vyhláška ministerstva zdravotnictví České republiky o závaznosti Doplňku k Československému lékopisu"), "lékopis není prohlášení předmětu");
        });
        Bezpecne("Snemovna.AktualniObdobi", () =>
        {
            var d = (int r, int m, int dd) => (DateOnly?)new DateOnly(r, m, dd);
            var dnes = new DateOnly(2026, 12, 13);
            Rovno(174L, Snemovna.AktualniObdobi([(172L, d(3021, 3, 31)), (173L, d(2025, 6, 11)), (174L, d(2026, 11, 2)), (172L, d(2020, 8, 27))], dnes), "překlep v datu z budoucnosti období neurčuje");
            Rovno(173L, Snemovna.AktualniObdobi([(173L, d(2025, 6, 11)), (172L, null)], dnes), "tisk bez data se nepočítá");
            Rovno(10, Snemovna.CisloObdobiProAdresu(174), "období 174 je v adresách psp.cz 10");
            Rovno(9, Snemovna.CisloObdobiProAdresu(173), "období 173 je 9");
        });
        Bezpecne("Snemovna.Faze", () =>
        {
            foreach (var (typ, faze) in new[] { (1, "ceka"), (7, "ceka"), (17, "ceka"), (40, "ceka"), (2, "ted"), (3, "ted"), (4, "ted"), (21, "po"), (54, "po"), (55, "po"), (5, "po"), (12, "po"), (8, "po"), (999, "ceka"), (-1, "ceka") })
                Rovno(faze, Snemovna.Faze(typ), $"fáze stavu typu {typ}");
            Rovno("ted", Snemovna.NejdulezitejsiFaze(["ceka", "po", "ted"]), "druhé čtení má přednost");
            Rovno("ceka", Snemovna.NejdulezitejsiFaze(["po", "ceka"]), "návrh před druhým čtením má přednost před tím po něm");
            Rovno<string?>(null, Snemovna.NejdulezitejsiFaze([]), "bez tisku není fáze");
            Rovno("nikdo", Snemovna.FazeNalezu("nikdo", []), "bez návrhu je fáze stav řešení");
            Rovno("ted", Snemovna.FazeNalezu("tisk", ["ceka", "ted"]), "s návrhem je fáze návrhu");
            Rovno("opraveno", Snemovna.FazeNalezu("opraveno", ["ted"]), "opravený nález zůstane opravený, i když Sněmovna předpis mění");
            Rovno("ceka", Snemovna.FazeNalezu("tisk", [null]), "neznámá fáze tisku čeká");
        });
        Bezpecne("Snemovna.GarancniVybory", () =>
        {
            string[][] hist = [["100", "7"], ["101", "7"], ["102", "8"], ["103", "8"], ["x"]];
            string[][] vybory = [["1", "1761", "1", "100"], ["2", "1766", "2", "101"], ["3", "1772", "3", "101"], ["4", "1767", "1", "102"], ["5", "1768", "1", "103"], ["6", "1", "2", "999"], ["", ""]];
            var v = Snemovna.GarancniVybory(hist, vybory);
            Rovno(1766, v[7], "přikázaný garanční výbor má přednost před doporučeným, další výbor se nebere");
            Rovno(1768, v[8], "z doporučení platí nejnovější");
            Rovno(2, v.Count, "řádek bez tisku se přeskočí");
        });
        Bezpecne("Zarazeni", () =>
        {
            // Vlastní kopie převodníku, aby úprava ostrého (nové výbory po volbách) neshodila testy v denním běhu.
            var prevodnik = File.ReadAllText(File.Exists("tests/fixtures/prevodnik.json") ? "tests/fixtures/prevodnik.json" : "fixtures/prevodnik.json");
            var p = Zarazeni.Nacti(prevodnik);
            Rovno("zivotni-prostredi", Zarazeni.MinisterstvoPodleNazvu("Ministerstvo vnitra a životního prostředí České republiky", p), "historický název podle dnešního resortu");
            Rovno("finance", Zarazeni.MinisterstvoPodleNazvu("Federální ministerstvo financí", p), "federální ministerstvo");
            Rovno("doprava", Zarazeni.MinisterstvoPodleNazvu("Ministerstvo dopravy a spojů", p), "ministerstvo dopravy a spojů");
            Rovno("bansky-urad", Zarazeni.MinisterstvoPodleNazvu("Český báňský úřad", p), "úřad, který vydává vyhlášky");
            foreach (var neni in new[] { "Vláda", "Parlament", "Česká národní rada", "Federální shromáždění České a Slovenské Federativní Republiky" })
                Rovno<string?>(null, Zarazeni.MinisterstvoPodleNazvu(neni, p), $"{neni} není gestor");

            string[] zdravi = ["Správní právo", "Zdravotnictví", "Ochrana veřejného zdraví"], dane = ["Finance", "Daně"], soud = ["Občanské právo", "Občanské právo hmotné"];
            var vyhlaska = Zarazeni.Zarad("1/2099 Sb.", [zdravi, dane], ["Ministerstvo zdravotnictví"], [], p);
            Seznam(["zdravi-a-leky"], vyhlaska.Obory, "obecný pojem daně se u určitějšího oboru nepřidá");
            Seznam(["zdravotnictvi"], vyhlaska.Ministerstva, "ministerstvo ze schvalovatele");
            Seznam(["zdravotnictvi"], vyhlaska.Vybory, "výbor z oboru");
            Rovno((false, false, true), (vyhlaska.OboryOrientacni, vyhlaska.MinisterstvaOrientacni, vyhlaska.VyboryOrientacni), "orientační je jen výbor z převodníku");

            var zakon = Zarazeni.Zarad("2/2099 Sb.", [dane, soud], ["Parlament"], [1767, 1767], p);
            Seznam(["dane-finance-sporeni", "soudy-a-spravedlnost"], zakon.Obory, "bez určitějšího oboru rozhodnou obecné pojmy");
            Seznam(["finance", "spravedlnost"], zakon.Ministerstva, "zákon dostane ministerstvo z oboru");
            Rovno(true, zakon.MinisterstvaOrientacni, "ministerstvo zákona je orientační");
            Seznam(["zdravotnictvi"], zakon.Vybory, "výbor z tisku má přednost a neopakuje se");
            Rovno(false, zakon.VyboryOrientacni, "výbor z tisku není orientační");

            var rucne = Zarazeni.Zarad("634/2004 Sb.", [zdravi], ["Parlament"], [], p);
            Seznam(["urady-a-obce", "dane-finance-sporeni"], rucne.Obory, "ruční rozhodnutí má přednost před rejstříkem");
            Rovno(true, rucne.OboryOrientacni, "ruční obor je orientační");
            Seznam(["zdravotnictvi"], Zarazeni.Zarad("634/2004 Sb.", [], ["Ministerstvo zdravotnictví"], [], p).Ministerstva, "schvalovatel z e-Sbírky má přednost před ručním ministerstvem");

            var nic = Zarazeni.Zarad("3/2099 Sb.", [], [], [4242], p);
            Rovno((0, 0, 0), (nic.Obory.Count, nic.Ministerstva.Count, nic.Vybory.Count), "předpis bez údajů a neznámý výbor nikam nepatří a nespadne");

            var klice = p.Obory.Select(o => o.Klic).Concat(p.Ministerstva.Select(m => m.Klic)).Concat(p.Vybory.Select(v => v.Klic));
            Rovno(true, klice.All(k => System.Text.RegularExpressions.Regex.IsMatch(k, "^[a-z0-9]+(-[a-z0-9]+)*$")), "klíče jsou použitelné v adrese");
            Rovno(p.Obory.Length, p.Obory.Select(o => o.Klic).Distinct().Count(), "klíče oborů se neopakují");
            var chyba = "";
            try { Zarazeni.Nacti(prevodnik.Replace("\"Doprava\": \"doprava\"", "\"Doprava\": \"dopravaa\"")); }
            catch (InvalidDataException e) { chyba = e.Message; }
            Rovno(true, chyba.Contains("dopravaa"), "překlep v převodníku běh zastaví a řekne kde");

            var formalizace = Directory.Exists("tests/fixtures/formalizace") ? "tests/fixtures/formalizace" : "fixtures/formalizace";
            Seznam(["500/2004 Sb."], Zarazeni.PrevedenePredpisy(formalizace), "zařazují se i předpisy převedené do logiky, složky bez zveřejněných nálezů se přeskočí");
            Seznam([], Zarazeni.PrevedenePredpisy("slozka-ktera-neni"), "bez složky formalizace se nic nepřidá");

            using var proud = new MemoryStream(System.Text.Encoding.UTF8.GetBytes("""{"položky":[{"iri":"a/1","název":{"cs":"Vláda"}},{"iri":"a/2"}]}"""));
            Rovno("Vláda", Zarazeni.Schvalovatele(proud)["a/1"], "číselník schvalovatelů, položka bez názvu se přeskočí");
        });
        Bezpecne("Snemovna.Reseni", () =>
        {
            Rovno("opraveno", Snemovna.Reseni("opraveno", true), "vyhlášená oprava má přednost před tiskem");
            Rovno("tisk", Snemovna.Reseni("trva", true), "novela chybu nechává, ale Sněmovna předpis mění");
            Rovno("tisk", Snemovna.Reseni("bez_novely", true), "jen tisk");
            Rovno("trva", Snemovna.Reseni("trva", false), "novela vyšla a chybu přehlédla");
            Rovno("nikdo", Snemovna.Reseni("bez_novely", false), "nic se neděje");
            Rovno("nikdo", Snemovna.Reseni(null, false), "bez údaje o Sbírce");
            Rovno("opraveno", Snemovna.Reseni("zrusi_se", false), "předpis s chybou se vyhlášeně ruší");
            Rovno("zrusi_se", Pravidla.StavOpravy(new DateOnly(2026, 12, 14), new DateOnly(2026, 12, 11), true, false), "plánované zrušení zdroje má přednost");
            Rovno("opraveno", Pravidla.StavOpravy(null, new DateOnly(2026, 12, 11), true, false), "budoucí znění chybu nemá");
            Rovno("trva", Pravidla.StavOpravy(null, new DateOnly(2026, 12, 11), true, true), "budoucí znění chybu ponechává");
            Rovno("bez_novely", Pravidla.StavOpravy(new DateOnly(2020, 1, 1), new DateOnly(2026, 12, 11), false, false), "zrušení v minulosti se nepočítá");
        });
        Bezpecne("UstavniZakladPusobnosti", () =>
        {
            var veta = "Předsednictvo České národní rady se usneslo podle čl. 121 odst. 3 ústavního zákona č. 143/1968 Sb., o československé federaci, na tomto zákonném opatření:";
            Rovno(true, Pravidla.UstavniZakladPusobnosti(veta, "ZAKONUST"), "úvodní věta cituje ústavní zákon jako základ působnosti");
            Rovno(false, Pravidla.UstavniZakladPusobnosti("Vláda nařizuje k provedení zákona č. 220/1999 Sb., o průběhu služby:", "ZAKON"), "prováděcí předpis k zákonu");
            Rovno(false, Pravidla.UstavniZakladPusobnosti("(1) Podle čl. 5 ústavního zákona č. 143/1968 Sb. se postupuje", "ZAKONUST"), "běžné ustanovení");
        });
        Bezpecne("VNazvuJinehoPredpisu", () =>
        {
            Rovno(true, Pravidla.VNazvuJinehoPredpisu("podle § 91 odst. 1 zákona č. 56/2001 Sb., o podmínkách provozu vozidel na pozemních komunikacích a o změně zákona č. 168/1999 Sb., o pojištění", "168/1999"), "a o změně zákona č. X v názvu");
            Rovno(true, Pravidla.VNazvuJinehoPredpisu("zákona č. 325/1999 Sb., o azylu a o změně zákona č. 283/1991 Sb., o Policii České republiky", "283/1991"), "zákon o azylu");
            Rovno(false, Pravidla.VNazvuJinehoPredpisu("postupuje se podle § 10 zákona č. 100/1988 Sb., o sociálním zabezpečení.", "100/1988"), "přímý odkaz");
            Rovno(false, Pravidla.VNazvuJinehoPredpisu("o změně registrace podle zákona č. 160/1992 Sb., o zdravotní péči", "160/1992"), "„o změně registrace“ není název předpisu");
        });
        Bezpecne("TextoveKontroly", () =>
        {
            Rovno(false, Pravidla.TextoveKontroly("OZNREDAK"), "oprava chyby cituje chybný text schválně");
            Rovno(true, Pravidla.TextoveKontroly("SDELENI"), "sdělení (mezinárodní smlouvy) se kontroluje");
            Rovno(true, Pravidla.TextoveKontroly("ZAKON"), "zákon se kontroluje");
        });

        Bezpecne("Doklady.ZrusovaciSeznam", () =>
        {
            Rovno(true, Doklady.ZacatekZrusovacihoSeznamu("Zrušují se:"), "„Zrušují se:“ otevírá seznam");
            Rovno(true, Doklady.ZacatekZrusovacihoSeznamu("Zrušuje se:"), "„Zrušuje se:“ otevírá seznam");
            Rovno(false, Doklady.ZacatekZrusovacihoSeznamu("„Zrušují se:"), "citovaný text novely seznam neotevírá");
            Rovno(true, Doklady.ZacatekZrusovacihoSeznamu("Zrušují se"), "bez dvojtečky");
            Rovno(false, Doklady.ZacatekZrusovacihoSeznamu("V § 5 se zrušují tato slova:"), "novela ruší slova");
            Rovno(false, Doklady.ZacatekZrusovacihoSeznamu("14. Za řádkem 1.2 se zrušují tyto položky:"), "novela ruší položky tabulky");
            Rovno(true, Doklady.ZacatekZrusovacihoSeznamu("Tímto výnosem se zrušují:"), "výnos");
            Rovno(true, Doklady.ZacatekZrusovacihoSeznamu("Zrušují se s působností pro Českou republiku:"), "s působností");
            Rovno(true, Doklady.ZacatekZrusovacihoSeznamu("Zrušují se všechny předpisy, pokud odporují této vyhlášce, zejména:"), "zejména");
            Rovno(true, Doklady.SamZanika("(2) Toto nařízení pozbývá platnosti uplynutím dne 31. prosince 2023."), "nařízení s časovou platností");
            Rovno(true, Doklady.SamZanika("Tento zákon pozbývá platnosti dnem 31. prosince 2025."), "zákon s časovou platností");
            Rovno(false, Doklady.SamZanika("Rozhodnutí pozbývá platnosti uplynutím lhůty."), "rozhodnutí není předpis");
            Rovno(false, Doklady.ZacatekZrusovacihoSeznamu("34. V § 32 odst. 1 se písmeno b) zrušuje."), "novelizační bod");
            Rovno(("146/2024 Sb.", true), Doklady.PolozkaSeznamu("10. Vyhláška č. 146/2024 Sb., o požadavcích na výstavbu."), "celá vyhláška");
            Rovno(("148/2023 Sb.", true), Doklady.PolozkaSeznamu("1. Zákon č. 148/2023 Sb., o jednotném environmentálním stanovisku."), "celý zákon");
            Rovno(("36/2019 Sb.", true), Doklady.PolozkaSeznamu("3. Nařízení vlády č. 36/2019 Sb., o podrobnostech služebního hodnocení."), "nařízení vlády");
            Rovno(("550/1991 Sb.", true), Doklady.PolozkaSeznamu("1. zákon České národní rady č. 550/1991 Sb., o všeobecném zdravotním pojištění"), "malé písmeno v položce");
            Rovno(("100/1970 Sb.", false), Doklady.PolozkaSeznamu("1. § 48 odst. 1 věta druhá zákona č. 100/1970 Sb., o služebním poměru"), "jen paragrafy");
            Rovno(("465/2023 Sb.", false), Doklady.PolozkaSeznamu("2. Část šestá zákona č. 465/2023 Sb., kterým se mění zákon č. 416/2009 Sb."), "jen část předpisu");
            Rovno<(string, bool)?>(null, Doklady.PolozkaSeznamu("ČÁST PADESÁTÁ SEDMÁ"), "nadpis seznam ukončí");
            Rovno(("234/2014 Sb.", true), Doklady.ZrusujeVeVete("Zákon č. 234/2014 Sb., o státní službě, se zrušuje."), "zákon se zrušuje");
            Rovno(("234/2014 Sb.", true), Doklady.ZrusujeVeVete("Zrušuje se zákon č. 234/2014 Sb., o státní službě."), "zrušuje se zákon");
            Rovno(("452/2024 Sb.", true), Doklady.ZrusujeVeVete("Vyhláška č. 452/2024 Sb., o úřednické zkoušce, se zrušuje."), "vyhláška se zrušuje");
            Rovno<(string, bool)?>(null, Doklady.ZrusujeVeVete("V § 5 zákona č. 234/2014 Sb. se odstavec 3 zrušuje."), "zrušení odstavce není zrušení předpisu");
            Rovno<(string, bool)?>(null, Doklady.ZrusujeVeVete("„Zrušuje se zákon č. 1/2000 Sb.“"), "citovaný text novely");
        });
        Bezpecne("Doklady.Nazvy", () =>
        {
            Rovno(true, Doklady.StejnyNazev("o požadavcích na výstavbu", "O požadavcích na výstavbu"), "stejný název bez ohledu na velikost");
            Rovno(false, Doklady.StejnyNazev("o požadavcích na výstavbu", "kterou se mění vyhláška č. 146/2024 Sb., o požadavcích na výstavbu"), "novela není nástupce");
            Rovno(true, Doklady.PodobnyNazev("o podrobnostech služebního hodnocení státních zaměstnanců a vazbě osobního příplatku", "o služebním hodnocení státních zaměstnanců a vazbě osobního příplatku"), "podobný název");
            Rovno(false, Doklady.PodobnyNazev("o služebním hodnocení státních zaměstnanců", "o cestovních náhradách státních zaměstnanců"), "jen společné slovo");
        });
        Bezpecne("Doklady.RozporMetadat", () =>
        {
            Rovno(false, Doklady.RozporMetadat([new DateOnly(2027, 1, 1), null]), "starší záznam bez zrušení není rozpor, platí novější");
            Rovno(true, Doklady.RozporMetadat([new DateOnly(2027, 1, 1), new DateOnly(2028, 1, 1)]), "dvě různá data zrušení");
            Rovno(false, Doklady.RozporMetadat([new DateOnly(2027, 1, 1), new DateOnly(2027, 1, 1)]), "shodné záznamy");
            Rovno(false, Doklady.RozporMetadat([null]), "jediný záznam");
        });
        Bezpecne("Doklady.PrechodneZachovava", () =>
        {
            Rovno(true, Doklady.PrechodneZachovava("(31) Do nabytí účinnosti nařízení vlády podle § 72 odst. 7 se postupuje podle nařízení vlády č. 36/2019 Sb., o podrobnostech služebního hodnocení, ve znění účinném ke dni nabytí účinnosti tohoto zákona."), "postupuje se podle starého nařízení");
            Rovno(true, Doklady.PrechodneZachovava("Vyhláška č. 5/2001 Sb. zůstává v platnosti do dne nabytí účinnosti prováděcího předpisu."), "zůstává v platnosti");
            Rovno(true, Doklady.PrechodneZachovava("Prováděcí předpis vydaný podle zákona č. 1/2000 Sb. se považuje za prováděcí předpis vydaný podle tohoto zákona."), "považuje se za prováděcí předpis");
            Rovno(true, Doklady.PrechodneZachovava("(27) Rovnocennost úřednických zkoušek se do nabytí účinnosti nařízení vlády podle § 68 odst. 2 a 3 posuzuje podle nařízení vlády č. 136/2015 Sb., o rovnocennosti."), "do nabytí účinnosti se posuzuje podle");
            Rovno(false, Doklady.PrechodneZachovava("V § 5 zákona č. 1/2000 Sb. se slova „ministerstvo“ nahrazují slovy „úřad“."), "běžná novela");
        });
        Bezpecne("Doklady.Mezera", () =>
        {
            var den = new DateOnly(2026, 12, 13);
            Rovno("Od 1. 1. 2027 bude odkaz mířit na zrušený předpis. Opravu nikdo nevyhlásil ani nenavrhl, takže konec není v dohledu.",
                Doklady.PopisMezery(den, new DateOnly(2027, 1, 1), null, "nikdo"), "budoucí rozbití bez opravy");
            Rovno("Od 1. 1. 2027 do 1. 9. 2027 bude odkaz mířit na zrušený předpis, pak platí vyhlášená oprava.",
                Doklady.PopisMezery(den, new DateOnly(2027, 1, 1), new DateOnly(2027, 9, 1), "opraveno"), "mezera do vyhlášené opravy");
            Rovno("Odkaz míří na zrušený předpis od 1. 11. 2026. Sněmovna projednává návrh, který předpis mění, termín opravy není jistý.",
                Doklady.PopisMezery(den, new DateOnly(2026, 11, 1), null, "tisk"), "trvající mezera s tiskem");
            Rovno("Odkaz míří na zrušený předpis od 1. 1. 2012. Vyhlášená novela předpisu chybu přehlédla, konec není v dohledu.",
                Doklady.PopisMezery(den, new DateOnly(2012, 1, 1), null, "trva"), "novela chybu přehlédla");
        });
        Bezpecne("Doklady.DuvodZavaznosti", () =>
        {
            var den = new DateOnly(2026, 12, 13);
            Rovno(("Odkaz míří na zrušený předpis už 2 roky. Ve Sbírce ani ve Sněmovně se oprava nechystá. Nesoulad tedy trvá a nikdo ho neřeší.", true),
                Doklady.DuvodZavaznosti(den, new DateOnly(2024, 1, 1), "nikdo", null, [], false, null), "nikdo neřeší");
            Rovno(("Odkaz míří na zrušený předpis už 14 let. Novela účinná od 1. 9. 2020 chybu přehlédla. Ve Sbírce je možná náhrada zrušeného předpisu (255/2026 Sb.), odkaz na ni ale nevede. Nesoulad tedy trvá a nikdo ho neřeší.", true),
                Doklady.DuvodZavaznosti(den, new DateOnly(2012, 1, 1), "trva", new DateOnly(2020, 9, 1), [], false, "255/2026 Sb."), "novela chybu přehlédla, nástupce existuje");
            Rovno(("Od 1. 1. 2027 bude odkaz mířit na zrušený předpis. Novela účinná od 1. 9. 2027 chybu přehlédla. Nesoulad tedy nastane a nikdo ho neřeší.", true),
                Doklady.DuvodZavaznosti(den, new DateOnly(2027, 1, 1), "trva", new DateOnly(2027, 9, 1), [], false, null), "budoucí rozbití");
            Rovno(("Odkaz míří na zrušený předpis už rok. Sněmovna sice projednává návrh, který předpis mění, ale vadné místo v něm není. Nesoulad tedy trvá a nikdo ho neřeší.", true),
                Doklady.DuvodZavaznosti(den, new DateOnly(2025, 11, 1), "tisk", null, ["nezminuje"], false, null), "tisk chybu neopravuje");
            Rovno(("Odkaz míří na zrušený předpis už 6 měsíců. Sněmovna projednává návrh, který vadné místo mění.", false),
                Doklady.DuvodZavaznosti(den, new DateOnly(2026, 6, 1), "tisk", null, ["nezminuje", "zminuje_ustanoveni"], false, null), "tisk chybu opravuje");
            Rovno(("Odkaz míří na zrušený předpis už měsíc. Oprava už vyšla ve Sbírce.", false),
                Doklady.DuvodZavaznosti(den, new DateOnly(2026, 11, 1), "opraveno", new DateOnly(2027, 1, 1), [], false, null), "oprava vyšla");
            Rovno(("Nejde o chybu. Zákon, který cíl zrušil, starý předpis výslovně zachovává do vydání náhrady.", false),
                Doklady.DuvodZavaznosti(den, new DateOnly(2026, 11, 1), "nikdo", null, [], true, null), "přechodný stav");
        });
        Bezpecne("Doklady.Prevod", () =>
        {
            Rovno(true, Doklady.PrevodniVeta("Odkazem na nařízení vlády č. 176/2008 Sb. se rozumí odkaz na nařízení Evropského parlamentu a Rady (EU) 2023/1230."), "odkazem se rozumí");
            Rovno(true, Doklady.PrevodniVeta("Odkazy na zákon č. 234/2014 Sb. v jiných právních předpisech se považují za odkazy na tento zákon."), "odkazy se považují");
            Rovno(true, Doklady.PrevodniVeta("Kde se v jiných právních předpisech hovoří o zákonu o státní službě, rozumí se tím zákon o státních zaměstnancích."), "kde se hovoří");
            Rovno(false, Doklady.PrevodniVeta("Pro účely tohoto zákona se rozumí"), "definice");
            Rovno(false, Doklady.PrevodniVeta("1. Nařízení vlády č. 176/2008 Sb., o technických požadavcích na strojní zařízení."), "položka zrušení");
            Rovno(false, Doklady.PrevodniVeta("(1) Odkazuje-li přímo použitelný předpis Evropské unie v oblasti strojních zařízení na vnitrostátní orgán, je tímto orgánem v České republice orgán dozoru."), "orgán podle předpisu EU");
            Rovno(true, Doklady.PrevodCile("Odkazem na nařízení vlády č. 176/2008 Sb. se rozumí odkaz na nařízení (EU) 2023/1230.", "176/2008 Sb.", "o technických požadavcích na strojní zařízení") is not null, "převod podle čísla");
            Rovno(true, Doklady.PrevodCile("Odkazem na nařízení vlády o technických požadavcích na strojní zařízení se rozumí odkaz na přímo použitelný předpis Evropské unie.", "176/2008 Sb.", "o technických požadavcích na strojní zařízení") is not null, "převod podle názvu");
            Rovno(true, Doklady.PrevodCile("Odkazem na nařízení vlády č. 176/2008 Sb. se rozumí odkaz na nařízení (EU) 2023/1230.", "122/2016 Sb.", "o posuzování shody výtahů") is null, "jiný cíl");
            Rovno(("Odkaz míří na zrušený předpis už 2 roky. Předpis 1/2026 Sb. v § 5 ale určuje, jak odkaz na zrušený předpis číst, takže nesoulad je vyřešený.", false),
                Doklady.DuvodZavaznosti(new DateOnly(2026, 12, 13), new DateOnly(2024, 1, 1), "nikdo", null, [], false, null, "1/2026 Sb. v § 5"), "převodní ustanovení");
        });
        Bezpecne("Doklady.ZminkaVTextu", () =>
        {
            var tisk = "Čl. II\nZákon č. 151/2025 Sb., o dávce státní sociální pomoci, se mění takto:\n1. V § 22 odst. 4 písm. c) se slova „vyhlášky č. 146/2024 Sb.“ nahrazují slovy „nařízení vlády“.";
            Rovno(true, Doklady.ZminkaVTextu(tisk, "146/2024 Sb.") is not null, "tisk zmiňuje cíl");
            Rovno(true, Doklady.ZminkaUstanoveni(tisk, "§ 22 odst. 4 písm. c)") is not null, "tisk mění vadné ustanovení");
            Rovno(true, Doklady.ZminkaUstanoveni(tisk, "§ 22 odst. 4") is not null, "zápis odstavce");
            Rovno<string?>(null, Doklady.ZminkaUstanoveni(tisk, "§ 2"), "§ 2 není § 22");
            Rovno<string?>(null, Doklady.ZminkaVTextu(tisk, "46/2024 Sb."), "46/2024 není 146/2024");
        });
        Bezpecne("Doklady.TextDocx", () =>
        {
            using var ms = new MemoryStream();
            using (var zip = new System.IO.Compression.ZipArchive(ms, System.IO.Compression.ZipArchiveMode.Create, true))
            using (var w = new StreamWriter(zip.CreateEntry("word/document.xml").Open()))
                w.Write("<w:document xmlns:w=\"x\"><w:body><w:p><w:r><w:t>Zákon č. 151/2025 Sb.</w:t></w:r></w:p><w:p><w:r><w:t xml:space=\"preserve\">§ 22 </w:t></w:r><w:r><w:t>odst. 4</w:t></w:r></w:p></w:body></w:document>");
            Rovno("Zákon č. 151/2025 Sb.\n§ 22 odst. 4", Doklady.TextDocx(ms.ToArray()), "odstavce na řádky, běhy slepené");
        });

        Bezpecne("Pouziti", () =>
        {
            System.Text.Json.Nodes.JsonNode Nalez(string citace, string zneni, string nazev = "Vyhláška", string kategorie = "odkaz_na_zruseny_predpis", string rozbor = "{}") =>
                System.Text.Json.Nodes.JsonNode.Parse($$$"""{"kategorie":"{{{kategorie}}}","zdroj":{"citace":"{{{citace}}}","nazev":"{{{nazev}}}","eli":"/eli/cz/sb/x/{{{zneni}}}","url":"https://e-sbirka.gov.cz/sb/x/{{{zneni}}}#par_9"},"rozbor":{{{rozbor}}}}""")!;
            string Skupina(System.Text.Json.Nodes.JsonObject? z) => z is null ? "chyba" : $"{z["skupina"]}/{z["podle"]}";
            var posouzene = Pouziti.Nacti("""[{"predpis":"79/2007 Sb.","zneni":"2023-04-01","skupina":"minulost","ustanoveni":"§ 3 odst. 6","kotva":"par_3-odst_6","text":"nelze podat","vysvetleni":"Nejde."}]""");
            var den = new DateOnly(2026, 12, 19);
            string Z(System.Text.Json.Nodes.JsonNode n, DateOnly? d = null) => Skupina(Pouziti.Zarad(n, posouzene, d ?? den));

            Rovno("minulost/text", Z(Nalez("79/2007 Sb.", "2023-04-01")), "posouzený předpis ve stejném znění");
            Rovno("https://e-sbirka.gov.cz/sb/x/2023-04-01#par_3-odst_6", Pouziti.Zarad(Nalez("79/2007 Sb.", "2023-04-01"), posouzene, den)!["url"]!.GetValue<string>(), "odkaz míří na doklad, ne na nález");
            Rovno("nejiste/zmena", Z(Nalez("79/2007 Sb.", "2027-01-01")), "po novele se posouzení nepřenáší");
            Rovno("chyba", Z(Nalez("79/2007 Sb.", "2023-04-01", kategorie: "zdvojene_slovo")), "překlep zůstává chybou i ve starém předpisu");
            Rovno("chyba", Z(Nalez("1/2020 Sb.", "2020-01-01")), "neposouzený předpis zůstává chybou");
            const string Rok = "Vyhláška o parametrech přerozdělování pro rok 2026";
            Rovno("chyba", Z(Nalez("107/2025 Sb.", "2025-04-30", Rok)), "předpis pro běžící rok");
            Rovno("minulost/nazev", Z(Nalez("107/2025 Sb.", "2025-04-30", Rok), new DateOnly(2027, 1, 1)), "předpis pro uplynulý rok");
            foreach (var slozeny in new[] { "Nařízení vlády o vyměřovacím základu pro rok 2021 a o zvýšení důchodů", "Zákon o rozpočtu pro rok 2004 a o změně některých zákonů", "Vyhláška pro rok 2021 a následující roky" })
                Rovno("nejiste/nazev", Z(Nalez("1/2021 Sb.", "2021-01-01", slozeny)), $"složený název nález z chyb nevyřadí: {slozeny}");
            var vicZneni = Pouziti.Nacti("""[{"predpis":"197/2022 Sb.","zneni":"2022-07-01","dalsiZneni":["2027-01-01"],"skupina":"minulost","ustanoveni":"§ 7","kotva":"par_7","text":"t","vysvetleni":"v"}]""");
            Rovno("minulost/text", Skupina(Pouziti.Zarad(Nalez("197/2022 Sb.", "2027-01-01"), vicZneni, den)), "posouzení platí i pro ověřené další znění");
            Rovno("nejiste/zmena", Skupina(Pouziti.Zarad(Nalez("197/2022 Sb.", "2028-01-01"), vicZneni, den)), "neověřené další znění je nejisté");
            Rovno(true, null == Pouziti.RokZNazvu("Nařízení vlády pro rok 2021 a pro rok 2022"), "víc roků v názvu nerozhoduje");
            Rovno(true, null == Pouziti.RokZNazvu("Vyhláška pro rok 2021 až 2030"), "období víc let nerozhoduje");
            Rovno(true, null == Pouziti.RokZNazvu("Zákon o sčítání lidu v roce 2001"), "rok bez „pro rok“ nerozhoduje");
            Rovno("nejiste/model", Z(Nalez("1/2020 Sb.", "2020-01-01", rozbor: """{"pouziti":"minulost","pouziti_duvod":"Lhůta skončila."}""")), "podezření modelu nález z chyb nevyřadí");
            Rovno("chyba", Z(Nalez("1/2020 Sb.", "2020-01-01", rozbor: """{"pouziti":"novy_pripad"}""")), "model: nový případ");
            Rovno("chyba", Z(Nalez("1/2020 Sb.", "2020-01-01", rozbor: """{"pouziti":["minulost"]}""")), "nečekaný tvar odpovědi modelu krok neshodí");
            var bezDokladu = false;
            try { Pouziti.Nacti("""[{"predpis":"1/2000 Sb.","zneni":"2000-01-01","skupina":"minulost","ustanoveni":"§ 1","kotva":"par_1","text":"","vysvetleni":"x"}]"""); } catch (InvalidDataException) { bezDokladu = true; }
            Rovno(true, bezDokladu, "posouzení bez doslovného dokladu se nenačte");
            // Zpřesnění skupiny minulost: příchozí odkazy, novely a běžící závazky. Vzor je dvanáct předpisů ručně ověřených 22. 12. 2026.
            {
                FaktaPredpisu F(string p, string[]? odk = null, string[]? nov = null, string? bud = null) => new(p, odk ?? [], nov ?? [], bud);
                Zavazky Zv(string p, string? doDne, string co = "nic netrvá") => new(p, "x", doDne, co, "sonnet", "2026-12-22");
                var fakta = new[]
                {
                    F("197/2022 Sb.", bud: "215/2026 Sb."),
                    F("79/2007 Sb.", odk: ["75/2015 Sb.", "50/2015 Sb.", "75/2007 Sb."]),
                    F("539/2020 Sb."), F("77/2010 Sb."), F("107/1991 Sb."), F("103/2024 Sb."), F("118/2023 Sb."),
                    F("99/2022 Sb."), F("216/2020 Sb."), F("114/2019 Sb."), F("71/2018 Sb."), F("60/2012 Sb."),
                }.ToDictionary(f => f.Predpis);
                var zavazky = new[]
                {
                    Zv("197/2022 Sb.", "2032-12-31", "stavby smí stát, dokud se nerozhodne o trvalé stavbě"),
                    Zv("79/2007 Sb.", "2019-12-31"), Zv("539/2020 Sb.", null), Zv("77/2010 Sb.", null), Zv("107/1991 Sb.", null),
                    Zv("103/2024 Sb.", null), Zv("118/2023 Sb.", null), Zv("99/2022 Sb.", null), Zv("216/2020 Sb.", null),
                    Zv("114/2019 Sb.", null), Zv("71/2018 Sb.", "2019-12-31"), Zv("60/2012 Sb.", "2019-12-31"),
                }.ToDictionary(z => z.Predpis);
                string Zr(string p)
                {
                    var minulost = Pouziti.Zapis(Pouziti.Minulost, "§ 1", "t", "u", "v", "text");
                    var z = Pouziti.Zpresni(minulost, p, fakta, zavazky, den);
                    return $"{z["skupina"]}/{z["zruseni"]?.GetValue<string>() ?? z["podle"]!.GetValue<string>()}";
                }
                Rovno("nejiste/novela", Zr("197/2022 Sb."), "vyhlášená budoucí novela předpis z minulosti vyřadí");
                Rovno("minulost/po-uprave", Zr("79/2007 Sb."), "věcně citovaný předpis jde zrušit až po úpravě navazujících");
                foreach (var p in new[] { "539/2020 Sb.", "77/2010 Sb.", "107/1991 Sb.", "103/2024 Sb.", "118/2023 Sb.", "99/2022 Sb.", "216/2020 Sb.", "114/2019 Sb.", "71/2018 Sb.", "60/2012 Sb." })
                    Rovno("minulost/bez-dopadu", Zr(p), $"bez odkazů a doběhlý: {p}");
                Rovno("nejiste/novela", Pouziti.Zpresni(Pouziti.Zapis(Pouziti.Minulost, "", "", "u", "v", "text"), "60/2012 Sb.",
                    new Dictionary<string, FaktaPredpisu> { ["60/2012 Sb."] = F("60/2012 Sb.", nov: ["1/2020 Sb."]) }, zavazky, den) is var x ? $"{x["skupina"]}/{x["podle"]}" : "", "samostatná novela po skončení lhůty vyřadí");
                Rovno("minulost/dobehne", Pouziti.Zpresni(Pouziti.Zapis(Pouziti.Minulost, "", "", "u", "v", "text"), "77/2010 Sb.", fakta,
                    new Dictionary<string, Zavazky> { ["77/2010 Sb."] = Zv("77/2010 Sb.", "2027-06-30", "záznamy se uchovávají") }, den) is var y ? $"{y["skupina"]}/{y["zruseni"]}" : "", "závazek po dnešku: ještě doběhne");
                Rovno(true, Pouziti.Zpresni(Pouziti.Zapis(Pouziti.Minulost, "", "", "u", "v", "text"), "77/2010 Sb.", fakta,
                    new Dictionary<string, Zavazky> { ["77/2010 Sb."] = Zv("77/2010 Sb.", "2027-06-30", "záznamy se uchovávají") }, den)["vysvetleni"]!.GetValue<string>().Contains("jazykový model"), "u závazků je napsané, že je to verdikt modelu");
                Rovno("minulost/neovereno", Pouziti.Zpresni(Pouziti.Zapis(Pouziti.Minulost, "", "", "u", "v", "text"), "77/2010 Sb.", fakta, new Dictionary<string, Zavazky>(), den) is var w ? $"{w["skupina"]}/{w["zruseni"]}" : "", "bez posouzení závazků se o zrušení nerozhoduje");
                Rovno("nejiste/model", Skupina(Pouziti.Zpresni(Pouziti.Zapis(Pouziti.Nejiste, "", "", "u", "v", "model"), "1/2020 Sb.", fakta, zavazky, den)), "nejisté zůstává nejisté");
                Rovno(true, Pouziti.Odkaz.Vecny("esel-esb:eli/cz/sb/2015/75/2023-04-01/dokument/norma/par_12/odst_3", "Nařízení vlády o podmínkách provádění agroenvironmentálně-klimatických opatření"), "odkaz z normy platného předpisu je věcný");
                Rovno(false, Pouziti.Odkaz.Vecny("esel-esb:eli/cz/sb/1997/252/2014-05-01/dokument/poznamkypodcarou/ppc_31", "Zákon o zemědělství"), "poznámka pod čarou není věcný odkaz");
                Rovno(false, Pouziti.Odkaz.Vecny("esel-esb:eli/cz/sb/2013/400/2014-01-01/dokument/norma/cl_1/bod_3", "Nařízení vlády, kterým se mění některá nařízení vlády"), "spotřebovaná novela není věcný odkaz");
                var odp = Pouziti.ZavazkyZOdpovedi("Rozbor…\n```json\n{\"do\": \"neurcito\", \"co\": \"Stavby stojí, dokud se nerozhodne.\"}\n```", "197/2022 Sb.", "2022-07-01", "sonnet", new DateOnly(2026, 12, 22));
                Rovno("9999-12-31|Stavby stojí, dokud se nerozhodne.", $"{odp!.Do}|{odp.Co}", "bez pevného konce běží pořád");
                Rovno(true, Pouziti.ZavazkyZOdpovedi("{\"do\": null, \"co\": \"Nic.\"}", "77/2010 Sb.", "", "sonnet", new DateOnly(2026, 12, 22))!.Do is null, "nic neběží");
                Rovno(true, Pouziti.ZavazkyZOdpovedi("nevím", "77/2010 Sb.", "", "sonnet", new DateOnly(2026, 12, 22)) is null, "nesrozumitelná odpověď se nezapíše");
                Rovno(true, Pouziti.Odkaz.SamostatnaNovela("Nařízení vlády, kterým se mění nařízení vlády č. 60/2012 Sb., o zvláštní podpoře", "60/2012 Sb."), "novela jen tohoto předpisu");
                Rovno(false, Pouziti.Odkaz.SamostatnaNovela("Nařízení vlády, kterým se mění některá nařízení vlády v souvislosti s přijetím nařízení vlády provádějících Strategický plán", "79/2007 Sb."), "hromadná novela odkazů není znamení, že předpis žije");
                Rovno(false, Pouziti.Odkaz.SamostatnaNovela("Nařízení vlády o podmínkách provádění agroenvironmentálně-klimatických opatření a o změně nařízení vlády č. 79/2007 Sb.", "79/2007 Sb."), "nová úprava s přechodnou změnou starého předpisu");
            }
            var ostre = Pouziti.Nacti(File.ReadAllText(File.Exists("pouziti/predpisy.json") ? "pouziti/predpisy.json" : "../pouziti/predpisy.json"));
            Rovno(true, ostre.Count > 0, "ostrý seznam posouzených předpisů se načte");
        });
        Bezpecne("Rozbor.Odpoved", () =>
        {
            var odp = "Tady je výsledek:\n```json\n[{\"id\":\"N0001\",\"verdikt\":\"skutecna_chyba\",\"zavaznost\":\"vysoka\",\"zduvodneni\":\"Text.\",\"komu_vadi\":\"žadatelům\",\"modelovy_priklad\":\"Modelový příklad: …\"},{\"id\":\"N0002\",\"verdikt\":\"blbost\"}]\n```";
            var r = Rozbor.ParseOdpoved(odp);
            Rovno(1, r.Count, "neplatný verdikt se zahodí");
            Rovno("vysoka", r["N0001"]["zavaznost"]!.GetValue<string>(), "závažnost");
            Rovno(0, Rozbor.ParseOdpoved("nic").Count, "odpověď bez JSON");
        });
        Bezpecne("Doklady.ZpusobPrechodu", () =>
        {
            Rovno("cituje_zruseny_predpis", Doklady.ZpusobPrechodu("(1) Bylo-li provádění energetického auditu zahájeno přede dnem nabytí účinnosti této vyhlášky, zpráva o provedeném energetickém auditu se dokončí podle vyhlášky č. 140/2021 Sb., ve znění účinném přede dnem nabytí účinnosti této vyhlášky.", "140/2021 Sb."), "§ 12 vyhlášky 183/2026");
            Rovno("dosavadni_predpisy", Doklady.ZpusobPrechodu("(5) Řízení zahájená přede dnem nabytí účinnosti tohoto zákona se dokončí podle dosavadních právních předpisů.", "101/2000 Sb."), "dosavadní předpisy bez čísla");
            Rovno<string?>(null, Doklady.ZpusobPrechodu("Zrušuje se zákon č. 58/1969 Sb., o odpovědnosti za škodu způsobenou rozhodnutím orgánu státu.", "58/1969 Sb."), "zrušovací věta přechod není");
            Rovno<string?>(null, Doklady.ZpusobPrechodu("6. Vyhláška č. 140/2021 Sb., o energetickém auditu.", "140/2021 Sb."), "položka zrušovacího seznamu");
            Rovno<string?>(null, Doklady.ZpusobPrechodu("(1) Řízení se dokončí podle vyhlášky č. 140/2021 Sb.", "141/2021 Sb."), "jiný předpis");
        });
        Bezpecne("Brana.Vady", () =>
        {
            System.Text.Json.Nodes.JsonNode J(string j) => System.Text.Json.Nodes.JsonNode.Parse(j)!;
            var podklady = J("""{"zdroj":{"citace":"280/2023 Sb."},"cil":{"citace":"140/2021 Sb."},"zruseno":{"kdy":"2026-11-01"},"doklady":{"zruseni":[{"predpis":"183/2026 Sb.","ustanoveni":"§ 13"}],"nastupce":[],"prechodna_ustanoveni_cile":{"pocet":1,"ustanoveni":[{"predpis":"183/2026 Sb.","ustanoveni":"§ 12 odst. 1"}]}}}""");
            int V(string zduvodneni, string verdikt = "skutecna_chyba", System.Text.Json.Nodes.JsonNode? p = null) =>
                Brana.Vady(p ?? podklady, new System.Text.Json.Nodes.JsonObject { ["verdikt"] = verdikt, ["zduvodneni"] = zduvodneni }).Count;
            Rovno(0, V("Vyhláška č. 140/2021 Sb. je zrušená od 1. 11. 2026. Přechodné ustanovení kryje jen dřív zahájené audity."), "posudek, který sedí s doklady");
            Rovno(1, V("Doklady neukazují žádné přechodné ustanovení."), "popřený doklad");
            Rovno(1, V("Přechodné ustanovení se nenašlo."), "popřený doklad v opačném slovosledu");
            Rovno(0, V("Doklady neukazují nástupce."), "nástupce v dokladech opravdu není");
            var sNastupcem = J("""{"doklady":{"nastupce":[{"predpis":"262/2006 Sb."}]}}""");
            Rovno(0, V("Doklady neukazují žádné přechodné ustanovení, které by zmocnění zachovávalo, a nástupcem je nový zákoník práce.", p: sNastupcem), "zápor patří k jiné části věty");
            Rovno(1, V("V dokladech není žádný nástupce.", p: sNastupcem), "popřený nástupce");
            Rovno(1, V("Vyhlášku nahradila vyhláška č. 999/2025 Sb."), "předpis, který v podkladech není");
            Rovno(1, V("Vyhláška je zrušená od 1. prosince 2026."), "datum, které v podkladech není");
            Rovno(0, V("Vyhláška je zrušená od 1. listopadu 2026."), "datum slovem");
            Rovno(1, V("Jde o přechodný stav.", "prechodny_stav"), "přechodný stav bez ustanovení, které předpis zachovává");
            var sVytkou = podklady.DeepClone();
            sVytkou["vady_predchoziho_posudku"] = new System.Text.Json.Nodes.JsonArray("předpis 999/2025 v podkladech není");
            Rovno(1, V("Vyhlášku nahradila vyhláška č. 999/2025 Sb.", p: sVytkou), "výtka není podklad");
            var bez = J("""{"doklady":{"zruseni":[],"nastupce":[]}}""");
            Rovno(0, V("Doklady neukazují žádné přechodné ustanovení.", p: bez), "popření, kterému doklady neodporují");
        });
        Bezpecne("Rozbor.Uloz", () =>
        {
            var soubor = Path.GetTempFileName();
            File.WriteAllText(soubor, """{"a":{"verdikt":"stary"},"b":{"verdikt":"stary"}}""");
            var pamet = System.Text.Json.Nodes.JsonNode.Parse(File.ReadAllText(soubor))!.AsObject();
            File.WriteAllText(soubor, """{"a":{"verdikt":"novy odjinud"},"b":{"verdikt":"stary"},"c":{"verdikt":"novy odjinud"}}""");
            pamet["b"] = new System.Text.Json.Nodes.JsonObject { ["verdikt"] = "novy odsud" };
            Rozbor.Uloz(soubor, pamet, ["b"]);
            var disk = System.Text.Json.Nodes.JsonNode.Parse(File.ReadAllText(soubor))!;
            Seznam(["novy odjinud", "novy odsud", "novy odjinud"], new[] { "a", "b", "c" }.Select(k => disk[k]!["verdikt"]!.GetValue<string>()), "uložení nepřepíše posudky, které mezitím zapsal jiný běh");
            Rovno("novy odjinud", pamet["a"]!["verdikt"]!.GetValue<string>(), "běh převezme posudky zapsané jiným během");
            File.Delete(soubor);
        });
        Bezpecne("Rozbor.PlatnyPosudek", () =>
        {
            const string Nalez = """{"id":"N1","kategorie":"odkaz_na_zruseny_predpis","zdroj":{"citace":"280/2023 Sb.","kotva":"pril_1"},"cil":{"citace":"140/2021 Sb.","kotva":null},"citace_v_textu":"x","reseni":"nikdo","doklady":{}}""";
            var n = System.Text.Json.Nodes.JsonNode.Parse(Nalez)!;
            var klic = Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(System.Text.Encoding.UTF8.GetBytes(Rozdil.Klic(n))))[..16];
            System.Text.Json.Nodes.JsonObject Cache(string zduvodneni) => new() { ["starsi"] = new System.Text.Json.Nodes.JsonObject { ["verdikt"] = "skutecna_chyba", ["zduvodneni"] = zduvodneni, ["klic"] = klic, ["datum"] = "2026-12-01" } };
            n["prechodna_ustanoveni_cile"] = new System.Text.Json.Nodes.JsonObject { ["pocet"] = 1 };
            Rovno(true, Rozbor.PlatnyPosudek(n, Cache("Odkaz míří na zrušený předpis.")) is not null, "starší posudek platí, když novým dokladům neodporuje");
            Rovno(true, Rozbor.PlatnyPosudek(n, Cache("Doklady neukazují žádné přechodné ustanovení.")) is null, "starší posudek neplatí, když doklad popírá");
            Rovno(true, Rozbor.Chybi(n, Cache("Odkaz míří na zrušený předpis.")), "nový doklad vyžádá nový posudek");
            var zamitnuty = new System.Text.Json.Nodes.JsonObject { [Rozbor.Otisk(n)] = new System.Text.Json.Nodes.JsonObject { ["verdikt"] = "nejiste", ["zamitnuto"] = new System.Text.Json.Nodes.JsonArray("vada") } };
            Rovno(true, Rozbor.PlatnyPosudek(n, zamitnuty) is null, "zamítnutý posudek se nepoužije");
            Rovno(false, Rozbor.Chybi(n, zamitnuty), "zamítnutý posudek se znovu neposílá, dokud se doklady nezmění");
        });
        Bezpecne("Zdroj.Vady", () =>
        {
            var den = new DateOnly(2026, 12, 30);
            var n = System.Text.Json.Nodes.JsonNode.Parse("""{"kategorie":"odkaz_na_zruseny_predpis","zdroj":{"text":"… podle vyhlášky č. 140/2021  Sb. …"},"cil":{"citace":"140/2021 Sb.","kotva":null},"zruseno":{"kdy":"2026-11-01"}}""")!;
            var sedi = new Zdroj.Data((new DateOnly(2023, 10, 1), null), null, new DateOnly(2026, 11, 1), ["Údaje zpracované podle vyhlášky č. 140/2021 Sb. a dalších"]);
            Seznam([], Zdroj.Vady(n, sedi, den), "nález souhlasí se zdrojem");
            Seznam(["znění předpisu v datech není"], Zdroj.Vady(n, sedi with { Zneni = null }, den), "znění chybí");
            Seznam(["znění předpisu dnes neplatí"], Zdroj.Vady(n, sedi with { Zneni = (new DateOnly(2023, 10, 1), new DateOnly(2026, 12, 1)) }, den), "staré znění");
            Seznam(["předpis s nálezem je zrušený"], Zdroj.Vady(n, sedi with { ZruseniZdroje = new DateOnly(2026, 1, 1) }, den), "zrušený zdroj");
            Seznam(["citovaný text ve znění není", "číslo 140/2021 Sb. v textu předpisu není"], Zdroj.Vady(n, sedi with { Texty = ["podle vyhlášky č. 1140/2021 Sb."] }, den), "text ve zdroji není");
            var nazvem = System.Text.Json.Nodes.JsonNode.Parse("""{"kategorie":"rozbije_se_brzy","citace_v_textu":"zákona upravujícího finanční kontrolu","zdroj":{"text":"podle zákona upravujícího finanční kontrolu"},"cil":{"citace":"320/2001 Sb.","kotva":null,"nazev":"Zákon o finanční kontrole ve veřejné správě"},"zruseno":{"kdy":"2026-11-01"}}""")!;
            var textNazvem = sedi with { Texty = ["podle zákona upravujícího finanční kontrolu, a"] };
            Seznam([], Zdroj.Vady(nazvem, textNazvem, den), "cíl citovaný názvem");
            nazvem["cil"]!["nazev"] = "Zákon o odpadech";
            Seznam(["číslo 320/2001 Sb. v textu předpisu není"], Zdroj.Vady(nazvem, textNazvem, den), "název patří jinému předpisu");
            Seznam(["datum zrušení 140/2021 Sb. nesouhlasí s metadaty"], Zdroj.Vady(n, sedi with { ZruseniCile = new DateOnly(2027, 1, 1) }, den), "jiné datum zrušení");
        });
        Bezpecne("Rozbor.Otisk", () =>
        {
            var a = System.Text.Json.Nodes.JsonNode.Parse("{\"kategorie\":\"k\",\"zdroj\":{\"citace\":\"1/2000 Sb.\",\"kotva\":\"par_1\",\"text\":\"t\"},\"cil\":{\"citace\":\"2/2000 Sb.\",\"kotva\":null},\"citace_v_textu\":\"x\",\"reseni\":\"nikdo\",\"id\":\"N0001\"}")!;
            var b = System.Text.Json.Nodes.JsonNode.Parse("{\"kategorie\":\"k\",\"zdroj\":{\"citace\":\"1/2000 Sb.\",\"kotva\":\"par_1\",\"text\":\"t\"},\"cil\":{\"citace\":\"2/2000 Sb.\",\"kotva\":null},\"citace_v_textu\":\"x\",\"reseni\":\"nikdo\",\"id\":\"N0999\"}")!;
            Rovno(Rozbor.Otisk(a), Rozbor.Otisk(b), "jiné číslo nálezu otisk nemění");
            b["reseni"] = "tisk";
            Rovno(false, Rozbor.Otisk(a) == Rozbor.Otisk(b), "změna řešení vyžádá nový rozbor");
        });

        Bezpecne("CitaceUstanoveni", () =>
        {
            IEnumerable<string> C(string t) => Pravidla.CitaceUstanoveni(t).Select(c => c.Zapis);
            Seznam(["par_12-odst_3-pism_b@"], C("postupuje se podle § 12 odst. 3 písm. b) tohoto zákona."), "vnitřní s „tohoto zákona“");
            Seznam(["par_5-odst_2@"], C("Ustanovení § 5 odst. 2 se použije obdobně."), "vnitřní bez určení předpisu");
            Seznam(["par_5-odst_2@40/2009 Sb."], C("trestný čin podle § 5 odst. 2 zákona č. 40/2009 Sb., trestní zákoník, ve znění"), "vnější s číslem předpisu");
            Seznam([], C("podle § 7 občanského zákoníku"), "vnější jen názvem se přeskočí");
            Seznam([], C("podle § 2 odst. 1 zákona o daních z příjmů"), "vnější jen názvem zákona");
            Seznam([], C("podle § 4 zvláštního právního předpisu1)"), "zvláštní předpis");
            Seznam([], C("podle § 4 téhož zákona"), "téhož zákona nevíme kterého");
            Seznam(["par_5@586/1992 Sb.", "par_7@586/1992 Sb."], C("podle § 5 a § 7 zákona č. 586/1992 Sb."), "řetěz paragrafů dědí cíl posledního");
            Seznam(["par_5@", "par_8@"], C("ustanovení § 5 až 8 se nepoužijí"), "rozsah paragrafů, kontrolují se konce");
            Seznam(["par_5@", "par_6@", "par_8@"], C("v § 5, 6 a 8 se"), "výčet paragrafů");
            Seznam(["par_3-odst_1@", "par_3-odst_2@"], C("podle § 3 odst. 1 a 2 se"), "výčet odstavců");
            Seznam(["par_3-odst_1-pism_a@", "par_3-odst_1-pism_c@"], C("podle § 3 odst. 1 písm. a) až c) se"), "rozsah písmen");
            Seznam(["~odst_3"], C("Ve lhůtě podle odstavce 3 může"), "relativní odstavec");
            Seznam(["~pism_b"], C("v případě podle písmene b) se"), "relativní písmeno");
            Seznam(["~odst_1-pism_a"], C("osoba uvedená v odstavci 1 písm. a) je povinna"), "relativní odstavec s písmenem");
            Seznam([], C("§ 5 odst. 2 zní: „(2) Podle § 9 odst. 4 se postupuje.“"), "citace v uvozovkách se přeskočí");
            Seznam(["cl_2-odst_3@2/1993 Sb."], C("právo podle čl. 2 odst. 3 Listiny základních práv a svobod"), "Listina");
            Seznam(["cl_10@1/1993 Sb."], C("smlouvy podle čl. 10 Ústavy jsou"), "Ústava");
            Seznam([], C("čl. 3 nařízení Evropského parlamentu a Rady (EU)"), "článek předpisu EU se přeskočí");
            Seznam(["par_5@"], C("podle § 5 a 100 Kč za den"), "číslo s jednotkou není paragraf");
            Seznam(["par_5-odst_1@1/2000 Sb."], C("podle § 5 odst. 1 věty druhé zákona č. 1/2000 Sb."), "věta mezi citací a předpisem");
            Seznam(["par_5@123/2001 Sb."], C("podle § 5 vyhlášky č. 123/2001 Sb."), "vyhláška s číslem");
            Seznam(["par_9a@"], C("podle § 9a tohoto nařízení"), "paragraf s písmenem");
            Seznam([], C("povinnost podle § 101 odst. 3 a 4 písm. a) zákoníku práce prostřednictvím"), "výčet odstavců s písmenem a názvem zákona");
            Seznam([], C("předpisy vydanými podle § 210, odst. 1 zákona ze dne 24. června 1926, č. 103 Sb."), "zákon datem");
            Seznam([], C("a) § 1 odst. 3, § 2 odst. 1 písm. b), § 16 v části udělení, § 21 odst. 2, § 24 až 26 zákona o dočasné ochraně cizinců a"), "dlouhý výčet zakončený názvem zákona");
            Seznam(["par_21-odst_2-pism_a@", "par_21-odst_2-pism_c@", "par_21-odst_3@"], C("úkoly vyplývající z § 21 odst. 2 písm. a) až c) a odstavce 3."), "odstavec za paragrafem patří k němu");
            Seznam([], C("doklady uvedené v § 46 odst. 1 písm. a) a v odstavci 2 písm. a) zákona o živnostenském podnikání"), "odstavec za paragrafem cizího zákona");
            Seznam([], C("(§ 341 odst. 4 o. s. ř.),"), "zkratka občanského soudního řádu");
            Seznam([], C("vyjde-li to podle § 142 odst. 1 z. z. ř. najevo"), "zkratka zákona o zvláštních řízeních");
            Seznam([], C("podle § 38 odst. 6 část věty první za středníkem správního řádu"), "část věty před názvem zákona");
            Seznam([], C("podle § 104 odst. 1 písm. a) a písm. b) bodů 2 a 3 atomového zákona"), "další písmeno a body před názvem zákona");
            Seznam(["~odst_1-pism_a", "~odst_1-pism_c"], C("žádost podle odstavce 1 písmen a) a c) musí být podána"), "relativní odstavec s písmeny slovem");
            Seznam([], C("uvedené v odstavci 1 písm. a) bodu 11, 12 a 25 a v odstavci 2"), "relativní odkaz na body se přeskočí");
            Seznam([], C("uvedených v odstavcích 2 až 4 a kapitole IV odstavci 5, pokud"), "kapitoly v textu, relativní odkazy nejisté");
            Seznam(["par_5@1/2000 Sb."], C("podle § 2 písm. g) v příslušném kalendářním roce nesplní podmínky podle § 5 zákona č. 1/2000 Sb."), "dlouhá mezera přeruší řetěz, zákon dál ve větě");
            Seznam([], C("§ 174 Požární nádrž§ 183 Dopravníky§ 186 Přípravné"), "slepená tabulka");
            Seznam([], C("podle § 21 odst. 3 a uvedené v bodě 12 v příloze č. 4 k zákonu o odpadech"), "zákon jmenovaný dál ve větě");
            Seznam(["par_7@"], C("Ustanovení § 7 se použije obdobně. Podle zákona o správním řízení se nepostupuje."), "zákon až v další větě nevadí");
        });

        Bezpecne("PriponyKotvy", () =>
        {
            Seznam(["cl_1-par_5-odst_2", "par_5-odst_2"], Pravidla.PriponyKotvy("esel-esb:eli/cz/sb/2000/1/2020-01-01/dokument/norma/cl_1/par_5/odst_2"), "paragraf v článku");
            Seznam(["par_5"], Pravidla.PriponyKotvy("esel-esb:eli/cz/sb/2000/1/2020-01-01/dokument/norma/cast_1/par_5/frag_3"), "obyčejný paragraf");
        });

        Bezpecne("PuvodChyby", () =>
        {
            var den = new DateOnly(2026, 12, 15);
            var z = new List<Zasah>
            {
                new("par_5", "UPRAVUJE", new(2015, 1, 1), "1/2015 Sb."),
                new("par_5-odst_2", "ZRUSCAST", new(2018, 1, 1), "2/2018 Sb."),
                new("par_5-odst_4", "ZRUSCAST", new(2020, 1, 1), "3/2020 Sb."),
                new("par_5-odst_4", "ZRUSCAST", new(2027, 1, 1), "4/2027 Sb."),
            };
            Rovno("3/2020 Sb.", Pravidla.PuvodChyby(z, "par_5-odst_4", den)?.Zasah.Novela, "přímé zrušení, budoucí se nepočítá");
            Rovno("3/2020 Sb.", Pravidla.PuvodChyby(z, "par_5-odst_4-pism_b", den)?.Zasah.Novela, "zrušení nadřazeného odstavce");
            Rovno(2, Pravidla.PuvodChyby(z, "par_5-odst_5", den)?.Stupen, "posun číslování po zrušení souseda");
            Rovno("3/2020 Sb.", Pravidla.PuvodChyby(z, "par_5-odst_5", den)?.Zasah.Novela, "nejpozdější soused");
            Rovno(3, Pravidla.PuvodChyby([z[0]], "par_5-odst_7", den)?.Stupen, "jen změna paragrafu");
            Rovno<int?>(null, Pravidla.PuvodChyby(z, "par_6", den)?.Stupen, "jiný paragraf nic");
            Rovno("Ustanovení zrušil předpis 3/2020 Sb. s účinností od 1. 1. 2020.", Pravidla.PopisPuvodu(z[2], 1, "3/2020 Sb."), "popis");
        });

        Bezpecne("CasovyKontext", () =>
        {
            Rovno(true, Pravidla.CasovyKontext("Tento zákon nabývá účinnosti dnem 1. října 1995, s výjimkou § 17 až 29"), "účinnost");
            Rovno(true, Pravidla.CasovyKontext("Ustanovení § 5 se použije ve znění účinném do 31. prosince 2012."), "dřívější znění");
            Rovno(false, Pravidla.CasovyKontext("Ve lhůtě podle § 5 odst. 2 může žadatel"), "běžný text");
        });

        Bezpecne("RelativniKotva", () =>
        {
            Rovno("par_5-odst_3", Pravidla.RelativniKotva("par_5-odst_1-pism_a", "odst_3"), "odstavec ve stejném paragrafu");
            Rovno("par_5-odst_1-pism_c", Pravidla.RelativniKotva("par_5-odst_1", "pism_c"), "písmeno ve stejném odstavci");
            Rovno<string?>(null, Pravidla.RelativniKotva("par_5-pism_a", "pism_c"), "písmeno z písmene v paragrafu bez odstavců nejde určit");
            Rovno("cl_4-odst_2", Pravidla.RelativniKotva("cl_4-odst_1", "odst_2"), "článek");
            Rovno<string?>(null, Pravidla.RelativniKotva(null, "odst_2"), "bez zdroje nic");
            Rovno<string?>(null, Pravidla.RelativniKotva("par_5", "pism_a"), "písmeno bez odstavce ve zdroji nejde určit");
            Rovno("par_3-odst_1", Pravidla.RelativniKotva("cl_1-par_3-odst_2", "odst_1"), "paragraf uvnitř článku");
            Rovno("par_42a-odst_5", Pravidla.RelativniKotva("par_41b-par_42a-odst_8-pism_c", "odst_5"), "vnořený paragraf");
            Rovno<string?>(null, Pravidla.RelativniKotva("par_16-odst_3-pism_a", "pism_d"), "písmeno z písmene výčtu nejde určit");
            Rovno("par_8-odst_1", Pravidla.RelativniKotva("par_8:2-odst_3", "odst_1"), "duplicitní paragraf bez pořadí");
        });

        Bezpecne("DuplicitniUzel", () =>
        {
            Rovno("par_21", Pravidla.DuplicitniUzel("esel-esb:eli/cz/sb/1976/161/2020-01-01/dokument/norma/cast_2/par_21:2"), "druhý § 21");
            Rovno("par_21", Pravidla.DuplicitniUzel("esel-esb:eli/cz/sb/1976/161/2020-01-01/dokument/norma/cast_2/par_21:2/odst_1/frag_5"), "uvnitř druhého § 21");
            Rovno<string?>(null, Pravidla.DuplicitniUzel("esel-esb:eli/cz/sb/1976/161/2020-01-01/dokument/norma/par_21/odst_1"), "obyčejný paragraf");
            Rovno<string?>(null, Pravidla.DuplicitniUzel("esel-esb:eli/cz/sb/2000/1/2020-01-01/dokument/novela/cl_1:2"), "článek novely se nepočítá");
        });

        Bezpecne("VTextuParagrafu", () =>
        {
            Rovno(true, Pravidla.VTextuParagrafu("par_15-odst_4-pism_i", ["(4) Žádost obsahuje", "h) údaj o místě, i) podpis žadatele."]), "písmeno uvnitř textu odstavce");
            Rovno(true, Pravidla.VTextuParagrafu("par_97-odst_1", ["§ 97", "(1) Kdo se dopustí … (2) Za přestupek"]), "odstavec uvnitř textu");
            Rovno(false, Pravidla.VTextuParagrafu("par_15-odst_4-pism_i", ["(4) Žádost obsahuje", "a) jméno, b) příjmení."]), "písmeno v textu není");
            Rovno(false, Pravidla.VTextuParagrafu("par_5-odst_3", ["(1) Lhůta je 3 dny.", "(2) Platí to i pro 3) poznámku."]), "jiné číslo v závorce není odstavec");
            Rovno(false, Pravidla.VTextuParagrafu("par_5", ["§ 5"]), "celý paragraf se v textu nehledá");
        });

        Bezpecne("TemerStejnyText", () =>
        {
            Rovno(true, Pravidla.TemerStejnyText(["§ 9", "(1) Památku, která je vybavená signalizací, lze připojit."], ["§ 9", "(1) Památku, která je vybavena signalizací, lze připojit."]), "dvojí znění téhož");
            Rovno(false, Pravidla.TemerStejnyText(["§ 5", "Seznam útvarů je v příloze č. 2."], ["§ 5", "Účinnost", "Tato vyhláška nabývá účinnosti dnem 15. března 2011."]), "dva různé paragrafy");
            Rovno(false, Pravidla.TemerStejnyText([], ["§ 5"]), "chybí text");
        });

        Bezpecne("StalaCisla", () =>
        {
            System.Text.Json.Nodes.JsonObject N(string kat, string zdroj, string kotva) => new() { ["kategorie"] = kat, ["zdroj"] = new System.Text.Json.Nodes.JsonObject { ["citace"] = zdroj, ["kotva"] = kotva, ["text"] = "t" }, ["cil"] = null };
            var a = N("zdvojene_slovo", "1/2000 Sb.", "par_1");
            var b = N("zdvojene_slovo", "2/2000 Sb.", "par_2");
            var prvni = Zpracovani.StalaCisla([a, b]);
            var druhy = Zpracovani.StalaCisla([N("nemozne_datum", "9/2000 Sb.", "par_9"), N("zdvojene_slovo", "2/2000 Sb.", "par_2"), N("zdvojene_slovo", "1/2000 Sb.", "par_1")]);
            Rovno(prvni[0], druhy[2], "stejný nález má stejné číslo i v jiném pořadí");
            Rovno(prvni[1], druhy[1], "číslo nezávisí na ostatních nálezech");
            Rovno(true, System.Text.RegularExpressions.Regex.IsMatch(prvni[0], "^N[0-9A-F]{8}$"), "tvar N a osm šestnáctkových číslic");
            var dvojce = Zpracovani.StalaCisla([a, (System.Text.Json.Nodes.JsonObject)a.DeepClone()]);
            Rovno(true, dvojce[0] != dvojce[1], "shodný klíč dostane rozlišené číslo");
        });

        Bezpecne("KRozboru", () =>
        {
            Rovno(true, Rozbor.KRozboru(new System.Text.Json.Nodes.JsonObject { ["kategorie"] = "odkaz_na_zruseny_predpis" }), "zveřejňovaná kategorie jde k rozboru");
            Rovno(false, Rozbor.KRozboru(new System.Text.Json.Nodes.JsonObject { ["kategorie"] = "odkaz_na_neexistujici_ustanoveni" }), "nezveřejňovaná kategorie se modelu neposílá");
        });

        Bezpecne("Lean", () =>
        {
            Rovno("353", Lean.Kod("a").ToString(), "kód jednoho znaku");
            Rovno("90465", Lean.Kod("aa").ToString(), "kód dvou znaků");
            Rovno("O_2004_100", Lean.Jmeno("100/2004 Sb."), "jméno modulu předpisu");
            Rovno("(.uzel (.uzel .prazdny 1 .prazdny) 2 (.uzel .prazdny 3 .prazdny))", Lean.Strom([3, 1, 2, 2]), "vyvážený seřazený strom bez opakování");
            Rovno(".prazdny", Lean.Strom([]), "prázdný strom");
            Rovno("\"§ 5 \\\"x\\\"\"", Lean.Retezec("§ 5 \"x\""), "řetězec v Lean");
        });

        Bezpecne("Flowbiz", () =>
        {
            Seznam(["konecDny", "vcasOdvolani"], Flowbiz.LeanKroky("def pomoc := 1\nnamespace Kroky\n\n/-- x -/\ndef konecDny (u d : Nat) : Nat := u\ndef vcasOdvolani : Bool := true\nend Kroky\ndef jiny := 2"), "kroky jen z jmenného prostoru Kroky");
            Seznam(["step=lhuta", "ustanoveni=par40-odst1-pismc"], Flowbiz.Tagy("Lhůta začíná dnem následujícím. step..lhuta ustanoveni..par40-odst1-pismc").Select(t => t.Klic + "=" + t.Hodnota), "značky z řádku");
            Seznam([], Flowbiz.Tagy("Pátek.. sobota a § 40 odst. 1").Select(t => t.Klic), "dvě tečky v textu nejsou značka");
            Rovno("par40-odst1-pismc", Flowbiz.Ustanoveni("par_40-odst_1-pism_c"), "kotva na hodnotu značky");

            var kotvy = new HashSet<string> { "par_40-odst_1", "par_40-odst_1-pism_c", "par_83-odst_1" };
            string[] defs = ["konecLhuty", "vcasOdvolani"];
            var dobre = """
                FLOW Odvolání flow..odvolani actor..ucastnik ustanoveni..par83-odst1
                  STARTS WHEN je účastníkovi oznámeno rozhodnutí.
                  WAIT UNTIL účastník podá odvolání AT MOST 15 days step..vcasOdvolani
                  ON TIMEOUT
                    Lhůta končí podle pravidel počítání. step..konecLhuty ustanoveni..par40-odst1-pismc
                    FAIL rozhodnutí nabývá právní moci.
                  FINISH
                """;
            Seznam([], Flowbiz.Kontrola(dobre, kotvy, defs), "správný popis projde");

            Seznam(["3: odsazení tabulátorem"], Flowbiz.Kontrola("FLOW A ustanoveni..par83-odst1\n  STARTS WHEN x.\n\tFINISH", kotvy, []), "tabulátor");
            Seznam(["2: odsazení není násobek dvou mezer"], Flowbiz.Kontrola("FLOW A ustanoveni..par83-odst1\n   FINISH", kotvy, []), "liché odsazení");
            Seznam(["2: ELSE bez IF"], Flowbiz.Kontrola("FLOW A ustanoveni..par83-odst1\n  ELSE\n    FINISH", kotvy, []), "ELSE bez IF");
            Seznam(["2: ON TIMEOUT bez WAIT UNTIL"], Flowbiz.Kontrola("FLOW A ustanoveni..par83-odst1\n  ON TIMEOUT\n    FINISH", kotvy, []), "ON TIMEOUT bez čekání");
            Seznam(["2: neznámé klíčové slovo UNLESS"], Flowbiz.Kontrola("FLOW A ustanoveni..par83-odst1\n  UNLESS x\n    FINISH", kotvy, []), "neznámé klíčové slovo");
            Seznam(["2: ustanoveni..par99 v předpisu není"], Flowbiz.Kontrola("FLOW A ustanoveni..par83-odst1\n  Krok. ustanoveni..par99\n  FINISH", kotvy, []), "odkaz na neexistující paragraf");
            Seznam(["1: řádek bez ustanoveni.. (ani zděděného)", "2: řádek bez ustanoveni.. (ani zděděného)"], Flowbiz.Kontrola("FLOW A\n  Krok.\n  FINISH", kotvy, []), "chybějící ustanovení");
            Seznam(["2: step..nic není definováno v Lean", "v Lean chybí popis kroku vcasOdvolani"],
                Flowbiz.Kontrola("FLOW A ustanoveni..par83-odst1\n  Krok. step..nic\n  FINISH", kotvy, ["vcasOdvolani"]), "nesoulad kroků s Lean");
        });

        Bezpecne("Vyjimky", () =>
        {
            string[] radky =
            [
                "par_84\t§ 84",
                "par_84-odst_1\t(1) Osoba může podat odvolání do 30 dnů, nejpozději však do 1 roku; zmeškání úkonu nelze prominout. Ustanovení tohoto odstavce neplatí pro účastníky uvedené v § 27 odst. 1.",
                "par_84-odst_2\t(2) Neoznámení rozhodnutí se nemůže dovolávat ten, kdo se s ním prokazatelně seznámil.",
                "par_84-odst_3\t(3) Odkladný účinek lze vyloučit, pokud zvláštní zákon nestanoví jinak.",
                "par_90\t§ 90 Ustanovení § 83 až 85 se nepoužijí na rozklad.",
                "par_91-odst_1\t(1) Kromě § 12 platí vše.",
            ];
            var mista = Vyjimky.Mista(radky);
            Seznam(["par_84-odst_1 výjimka", "par_84-odst_2 výjimka", "par_84-odst_3 jiný zákon", "par_90 výjimka", "par_91-odst_1 výjimka"], mista.Select(m => m.Kotva + " " + m.Druh), "věty s výjimkou");
            Rovno("Ustanovení tohoto odstavce neplatí pro účastníky uvedené v § 27 odst. 1.", mista[0].Veta, "celá věta, zkratka odst. ji nedělí");
            Rovno(true, Vyjimky.Zminuje("Ustanovení § 83 až 85 se nepoužijí", "par_84") && !Vyjimky.Zminuje("Ustanovení § 83 až 85 se nepoužijí", "par_86"), "rozsah paragrafů");

            var lean = """
                vyjimky := [
                  { ustanoveni := "par_84-odst_1"
                    citace := "Ustanovení tohoto odstavce neplatí pro účastníky uvedené v § 27 odst. 1."
                    plati := fun u => u.hlavni }]
                theorem failing_a : strop.dopada soused = true ∧ x = false := by decide +kernel
                theorem failing_b : x = false := by decide +kernel
                theorem vyjimka_hlavni : strop.dopada zadatel = false := by decide +kernel
                """;
            string[] kus = radky[..3];
            var popis = "FLOW A ustanoveni..par84-odst1\n  IF je hlavní účastník vyjimka..par84-odst1\n  Krok. ustanoveni..par84-odst2\n  // bezvyjimky..par84-odst2 „Neoznámení rozhodnutí se nemůže dovolávat ten, kdo se s ním prokazatelně seznámil.“ je samostatný krok výš";
            Seznam([], Vyjimky.Kontrola(kus, popis, lean), "výjimky zpracované");
            Seznam(["popis nemá řádek se značkou vyjimka..par84-odst1"], Vyjimky.Kontrola(kus, popis.Replace("vyjimka..", "ustanoveni.."), lean), "výjimka jen v Leanu");
            Seznam(["výjimka v par_84-odst_1 není zpracovaná: „Ustanovení tohoto odstavce neplatí pro účastníky uvedené v § 27 odst. 1.“"],
                Vyjimky.Kontrola(kus, popis, "theorem happy_a : x := by decide +kernel"), "vynechaná výjimka neprojde");
            Seznam(["výjimka v Lean: citace „Neplatí pro žadatele.“ není doslova v par_84-odst_1", "výjimka v par_84-odst_1 není zpracovaná: „Ustanovení tohoto odstavce neplatí pro účastníky uvedené v § 27 odst. 1.“"],
                Vyjimky.Kontrola(kus, popis, lean.Replace("Ustanovení tohoto odstavce neplatí pro účastníky uvedené v § 27 odst. 1.", "Neplatí pro žadatele.")), "vymyšlená citace neprojde");
            Seznam(["Lean má 1 výjimek, ale jen 0 vět vyjimka_…, které ukazují člověka, na kterého pravidlo nedopadá"], Vyjimky.Kontrola(kus, popis, lean.Replace("theorem vyjimka_hlavni", "theorem happy_hlavni")), "výjimka bez příkladu neprojde");
            Seznam(["odstavec par_84-odst_2 popis vůbec nezmiňuje"], Vyjimky.Kontrola(["par_84-odst_1\t(1) Text.", "par_84-odst_2\t(2) Text."], "FLOW A ustanoveni..par84-odst1", ""), "vynechaný odstavec neprojde");
            Seznam([], Vyjimky.Kontrola(["par_84-odst_1\t(1) Text.", "par_84-odst_2\t(2) Text."], "FLOW A ustanoveni..par84-odst1\n// vynechano..par84-odst2 jen zmocnění k vydání vyhlášky", ""), "vynechaný odstavec s důvodem projde");
            Seznam(["bezvyjimky..par84-odst2: chybí citace v „…“ a za ní důvod"], Vyjimky.Kontrola(["par_84-odst_2\t(2) Text."], "// bezvyjimky..par84-odst2 nic", ""), "odmítnutí bez důvodu neprojde");
            Seznam(["Lean počítá čas sám („.r * 12“), použij Pravo.Cas (Lhuta, KalendarniRok, KalendarniMesic, KalendarniCtvrtleti)"], Vyjimky.Kontrola([], "", "def m (x : Datum) := x.r * 12 + x.m -- x.r + 1"), "vlastní počítání měsíců neprojde");

            Seznam([], Vyjimky.KontrolaNalezu("N", ["par_84-odst_1"], "failing_a", popis, lean), "nález ověřuje, že pravidlo dopadá");
            Rovno(1, Vyjimky.KontrolaNalezu("N", ["par_84-odst_1"], "failing_b", popis, lean).Count, "nález bez ověřeného dopadu neprojde");
            Rovno(1, Vyjimky.KontrolaNalezu("N", ["par_84-odst_1"], "failing_a", popis + "\n// vynechano..par84-odst3 zatím vynecháno z převodu", lean).Count, "nález z paragrafu s vynechaným odstavcem neprojde");

            Rovno("ano ano ne", string.Join(" ", new[] { "par_84", "par_12", "par_2" }.Select(p => Vyjimky.Zminuje("§ 83 a 84 a § 10, 12 a 14 odst. 2 se nepoužijí", p) ? "ano" : "ne")), "výčet paragrafů");
            string[] sPismeny = ["par_5-odst_3\tOdstavec 1 se nepoužije, pokud člen domácnosti,", "par_5-odst_3-pism_a\ta) studoval, nebo", "par_5-odst_3-pism_b\tb) pečoval.", "par_5-odst_4\tJiné."];
            Rovno("Odstavec 1 se nepoužije, pokud člen domácnosti, a) studoval, nebo b) pečoval.", Vyjimky.Mista(sPismeny)[0].Cela, "výjimka se čte i s písmeny");
            Rovno("Na toho, kdo a) nemusí.", Vyjimky.Mista(["par_6\tNa toho, kdo", "par_6-pism_a\ta) nemusí."])[0].Cela.Replace("Na toho, kdo, ", "Na toho, kdo "), "písmeno se čte i s návětím");
            Rovno("par_7", string.Join(",", Vyjimky.Nezpracovane(["par_7\t§ 7", "par_7\tÚřad rozhodne.", "par_8\t§ 8", "par_8\tNadpis", "par_8-odst_1\tText."], "FLOW A ustanoveni..par8-odst1")), "paragraf bez odstavců nesmí zmizet");
            var mistaNalezu = Vyjimky.MistaNalezu(["par_84-odst_1"], radky, mista, "FLOW A ustanoveni..par84-odst1");
            Seznam(["par_84-odst_1 výjimka", "par_84-odst_2 výjimka", "par_90 výjimka", "par_84-odst_3 nezpracované ustanovení"], mistaNalezu.Select(m => m.Kotva + " " + m.Druh), "co může nález přehlédnout");
            static System.Text.Json.Nodes.JsonObject Json(string j) => (System.Text.Json.Nodes.JsonObject)System.Text.Json.Nodes.JsonNode.Parse(j)!;
            var potvrzeny = Json("""{"verdikt": "potvrzeno", "duvod": "D", "model": "sonnet"}""");
            var zuzeny = Json("""{"mista": [{"misto": 1, "jak": "zuzuje"}, {"misto": 2, "jak": "nesouvisi"}], "omezeni": "Neplatí pro žadatele."}""");
            var dveMista = mista.Take(2).ToList();
            var zaznam = Formalizace.SVyjimkami(potvrzeny, zuzeny, dveMista);
            Rovno("potvrzeno D Neplatí pro žadatele.", $"{zaznam?["verdikt"]} {zaznam?["duvod"]} {zaznam?["omezeni"]}", "zúžení se přidá, verdikt zůstane");
            Rovno(true, Formalizace.VerdiktPlati(zaznam, dveMista) && !Formalizace.VerdiktPlati(zaznam, mista), "nové místo znamená novou kontrolu");
            Rovno(false, Formalizace.VerdiktPlati(potvrzeny, dveMista), "starý verdikt bez vyjádření k výjimkám neplatí");
            Rovno(true, Formalizace.VerdiktPlati(potvrzeny, []), "nález bez výjimek platí dál");
            Rovno(null, Formalizace.SVyjimkami(potvrzeny, zuzeny, mista.Take(3).ToList()), "nevyjádřil se ke všem místům");
            zuzeny["omezeni"] = "";
            Rovno(null, Formalizace.SVyjimkami(potvrzeny, zuzeny, dveMista), "zúžení beze slov, koho se netýká, neprojde");
            var vyvraceny = Json("""{"mista": [{"misto": 1, "jak": "vyvraci"}, {"misto": 2, "jak": "zuzuje"}], "duvod": "Platí opak."}""");
            var namitka = Formalizace.SVyjimkami(potvrzeny, vyvraceny, dveMista)!;
            Rovno("potvrzeno D Platí opak.", $"{namitka["verdikt"]} {namitka["duvod"]} {namitka["namitka"]}", "námitka sama nález nezamítne");
            Rovno("True False", $"{Formalizace.CekaNaDruhe(namitka)} {Formalizace.VerdiktPlati(namitka, dveMista)}", "námitka čeká na druhé posouzení");
            string[] doslova = ["(8) Písemnost je doručena třetím dnem ode dne,  kdy byla odeslána. Jinak platí potvrzení."];
            string? Druhe(string odpoved) => Formalizace.PoDruhem(namitka, Json(odpoved), doslova) is { } d ? $"{d["verdikt"]} {d["duvod"]} {d["omezeni"]} {Formalizace.VerdiktPlati(d, dveMista)}" : null;
            Rovno("zamitnuto Nenastane.  True", Druhe("""{"nastane": "ne", "veta": "„Písemnost je doručena třetím dnem ode dne, kdy byla odeslána.“", "duvod": "Nenastane."}"""), "shoda obou posouzení nález zamítne");
            Rovno("potvrzeno D  True", Druhe("""{"nastane": "ano", "veta": "Písemnost je doručena třetím dnem ode dne, kdy byla odeslána.", "duvod": "Nastane."}"""), "bez shody nález zůstává");
            Rovno("potvrzeno D Neplatí pro e-mail. True", Druhe("""{"nastane": "nekdy", "veta": "Jinak platí potvrzení.", "omezeni": "Neplatí pro e-mail.", "duvod": "Jen pošta."}"""), "problém jen pro někoho nález zúží");
            Rovno(null, Druhe("""{"nastane": "nekdy", "veta": "Jinak platí potvrzení.", "omezeni": "", "duvod": "Jen pošta."}"""), "zúžení beze slov neprojde ani podruhé");
            Rovno(null, Druhe("""{"nastane": "ne", "veta": "Tahle věta v zákoně není.", "duvod": "Nenastane."}"""), "zamítnutí s vymyšlenou citací neprojde");
            Rovno(null, Druhe("""{"nastane": "ne", "veta": "Písemnost", "duvod": "Nenastane."}"""), "zamítnutí s útržkem citace neprojde");
            var stary = Formalizace.ObnovNamitku(Json("""{"verdikt": "zamitnuto", "duvod": "Platí opak.", "mista_otisk": "x", "vyvraci": ["par_1"]}"""));
            Rovno("potvrzeno Platí opak. True", $"{stary["verdikt"]} {stary["namitka"]} {Formalizace.CekaNaDruhe(stary)}", "dřívější zamítnutí jedním dotazem se posoudí podruhé");
            Rovno("zamitnuto", Formalizace.ObnovNamitku(Json("""{"verdikt": "zamitnuto", "duvod": "D"}"""))["verdikt"]?.ToString(), "zamítnutí prvního kola zůstává");
            Rovno(false, Formalizace.PromptDruhy(new("s", "500/2004 Sb.", "správní řád", "M", new HashSet<string>()), [("F1", Json("""{"nazev": "N", "popis": "P", "scenar_popis": "S", "ustanoveni": ["par_1"]}"""))], _ => doslova).Contains("Platí opak."), "druhý dotaz námitku neprozradí");
            Rovno("", Vyjimky.Otisk([]), "nález bez výjimek se znovu neposuzuje");
        });

        Bezpecne("Formalizace", () =>
        {
            string[] radky =
            [
                "par_1\t§ 1", "par_1-odst_1\t(1) aaaa", "par_2\t§ 2", "par_2-odst_1\t(1) bbbb",
                "par_3\t§ 3", "par_3-odst_1\t(1) cccc", "par_24\t§ 24", "par_24-odst_1\t(1) dddd",
            ];
            var kusy = Formalizace.Kusy(radky, 70, new HashSet<string> { "par_24" });
            Seznam(["par_1,par_2", "par_3"], kusy.Select(k => string.Join(",", k.Paragrafy)), "paragrafy po kusech do limitu, hotové vynechané");
            Rovno(4, kusy[0].Radky.Count, "kus nese všechny řádky svých paragrafů");
            Rovno("par_24", Formalizace.Paragraf("par_24-odst_1-pism_a"), "paragraf z kotvy");
            var dirPrijate = Directory.CreateTempSubdirectory().FullName; Directory.CreateDirectory(Path.Combine(dirPrijate, "kusy"));
            File.WriteAllText(Path.Combine(dirPrijate, "kusy", "kus01.json"), "{}"); File.WriteAllText(Path.Combine(dirPrijate, "kusy", "kus02a.json"), "{}");
            Rovno(false, Formalizace.VsechnyKusyPrijate(dirPrijate, 2), "rozpůlený kus bez druhé půlky není přijatý");
            File.WriteAllText(Path.Combine(dirPrijate, "kusy", "kus02b.json"), "{}");
            Rovno(true, Formalizace.VsechnyKusyPrijate(dirPrijate, 2), "celé i rozpůlené kusy přijaté");
            Rovno(false, Formalizace.VsechnyKusyPrijate(dirPrijate, 3), "chybí třetí kus");
            File.Delete(Path.Combine(dirPrijate, "kusy", "kus02b.json"));
            File.WriteAllText(Path.Combine(dirPrijate, "kusy", "kus02ba.json"), "{}");
            Rovno(false, Formalizace.VsechnyKusyPrijate(dirPrijate, 2), "půlka rozdělená dál bez jedné části není přijatá");
            File.WriteAllText(Path.Combine(dirPrijate, "kusy", "kus02bb.json"), "{}");
            Rovno(true, Formalizace.VsechnyKusyPrijate(dirPrijate, 2), "půlka rozdělená dál je přijatá, když má obě části");
            Seznam(["02a", "02ba", "02bb"], Formalizace.Casti("02", c => File.Exists(Path.Combine(dirPrijate, "kusy", $"kus{c}.json"))), "části kusu v pořadí textu");
            Seznam(["01"], Formalizace.Casti("01", c => File.Exists(Path.Combine(dirPrijate, "kusy", $"kus{c}.json"))), "celý kus má jednu část");
            var dlouhy = new string('x', 1500);
            Rovno(true, Formalizace.Rozdelit(new(["par_1", "par_2"], ["par_1\t" + dlouhy, "par_2\t" + dlouhy])), "velký kus se dělí předem");
            Rovno(false, Formalizace.Rozdelit(new(["par_1"], ["par_1\t" + dlouhy, "par_1-odst_1\t" + dlouhy])), "jediný paragraf se nedělí");
            Rovno(false, Formalizace.Rozdelit(new(["par_1", "par_2"], ["par_1\ta", "par_2\tb"])), "malý kus se nedělí");
            var (pulA, pulB) = Formalizace.Pulky(new(["par_1", "par_2", "par_3"], ["par_1\ta", "par_2\tb", "par_2-odst_1\tc", "par_3\td"]));
            Seznam(["par_1\ta", "|", "par_2\tb", "par_2-odst_1\tc", "par_3\td"], [.. pulA.Radky, "|", .. pulB.Radky], "půlky dohromady nesou všechen text");
            Rovno("pravo-formalizace-582-1991-04", Formalizace.JmenoSezeni("formalizace/582-1991", "04"), "sezení nese předpis, souběžné převody se nepřebírají");
            Rovno("pravo-formalizace-48-1997-kontrola", Formalizace.JmenoSezeni("formalizace/48-1997/", "kontrola"), "sezení kontroly nese předpis");
            Rovno("par_24a", Formalizace.Paragraf("par_24a-odst_1"), "paragraf s písmenem");

            string[] smlouva = ["cl_1\tČlánek 1", "cl_1-odst_1\t(1) aaaa", "cl_2\tČlánek 2", "cl_2-odst_1\t(1) bbbb"];
            Seznam(["cl_1", "cl_2"], Formalizace.Kusy(smlouva, 30, new HashSet<string>()).Select(k => string.Join(",", k.Paragrafy)), "smlouva bez paragrafů se dělí po článcích");
            string[] nalez = ["uvod\tÚstavní soud rozhodl", "bod_1\tI. Návrh se zamítá.", "cast_1\tI. Návrh", "cast_1-bod_1\t1. aaaa", "cast_2-bod_1\t1. bbbb"];
            Seznam(["uvod,bod_1", "cast_1,cast_2"], Formalizace.Kusy(nalez, 70, new HashSet<string>()).Select(k => string.Join(",", k.Paragrafy)), "nález se dělí po částech a bodech");
            string[] nalezSOduvodnenim = ["uvod\tÚstavní soud rozhodl", "bod_1\tI. Návrh se zamítá.", "uvod\tOdůvodnění", "cast_1\tI."];
            Seznam(["uvod,bod_1,cast_1"], Formalizace.Kusy(nalezSOduvodnenim, 200, new HashSet<string>()).Select(k => string.Join(",", k.Paragrafy)), "úvod rozdělený výrokem je v kusu jednou");
            string[] novela = ["par_1\t§ 1", "par_1-odst_1\t(1) aaaa", "cl_2\tČlánek II", "cl_2-bod_1\t1. přechodné"];
            Seznam(["par_1"], Formalizace.Kusy(novela, 70, new HashSet<string>()).Select(k => string.Join(",", k.Paragrafy)), "předpis s paragrafy dál bere jen paragrafy");
            Rovno(true, Formalizace.Prompt(Formalizace.Nastaveni(System.Text.Json.Nodes.JsonNode.Parse("""{"slozka": "14-2026", "predpis": "14/2026 Sb.", "nazev": "Nález", "modul": "Nalez"}""")!), "Pravo.Nalez.Kus01",
                new Formalizace.Kus(["cast_1"], ["cast_1-bod_1\t1. aaaa"]), "k", "v", "s").Contains("není členěný na paragrafy"), "zadání dokumentu bez paragrafů to říká");

            Rovno("cast_1-bod_3", Text.Kotva("esel-esb:eli/cz/sb/2026/14/0000-00-00/dokument/norma/cast_1/bod_3"), "kotva bodu nálezu");
            Rovno("uvod", Text.Kotva("esel-esb:eli/cz/sb/2026/14/0000-00-00/dokument/norma/frag_1239525563"), "úvod nálezu");
            Rovno("par_5-odst_1", Text.Kotva("esel-esb:eli/cz/sb/2004/500/2026-01-01/dokument/norma/cast_1/par_5/odst_1"), "kotva paragrafu beze změny");
            Seznam(["norma/frag_1", "prilohy/cast_1/cl_1"], Text.Uzly(["x/dokument/norma/frag_1", "x/dokument/prilohy/cast_1/cl_1", "x/dokument/prilohy/cast_1/frag_2", "x/dokument/prefix/frag_3"]).Select(i => i[(i.IndexOf("/dokument/") + 10)..]),
                "smlouva vyhlášená sdělením bere články z přílohy");
            Seznam(["norma/par_1"], Text.Uzly(["x/dokument/norma/par_1", "x/dokument/prilohy/cast_1/cl_1"]).Select(i => i[(i.IndexOf("/dokument/") + 10)..]),
                "zákon s paragrafy přílohy nebere");

            var nDavka = Formalizace.Nastaveni(System.Text.Json.Nodes.JsonNode.Parse("""{"slozka": "151-2025", "predpis": "151/2025 Sb.", "nazev": "Zákon o dávce státní sociální pomoci", "modul": "DavkaPomoci"}""")!);
            Rovno("151/2025 Sb.|Zákon o dávce státní sociální pomoci|DavkaPomoci|0", $"{nDavka.Citace}|{nDavka.Nazev}|{nDavka.Modul}|{nDavka.RucneHotove.Count}", "nastavení formalizace z predpisy.json");
            var nSpravni = Formalizace.Nastaveni(System.Text.Json.Nodes.JsonNode.Parse("""{"slozka": "500-2004", "predpis": "500/2004 Sb.", "nazev": "Správní řád", "modul": "Spravni", "rucne_hotove": ["par_24", "par_40"]}""")!);
            Rovno(true, nSpravni.RucneHotove.SetEquals(["par_24", "par_40"]), "ručně hotové paragrafy z predpisy.json");
            var prompt = Formalizace.Prompt(nDavka, "Pravo.DavkaPomoci.Kus01", kusy[0], "kalendář", "vzor", "scénáře");
            Rovno(false, prompt.Contains("není členěný na paragrafy"), "zadání zákona o tom mlčí");
            Rovno(true, prompt.Contains("Formalizuješ český předpis 151/2025 Sb. (Zákon o dávce státní sociální pomoci)"), "zadání pro model nese předpis a název");
            Rovno(true, prompt.Contains("namespace Pravo.DavkaPomoci.Kus01") && prompt.Contains("lean/Pravo/DavkaPomoci/Kus01.lean"), "modul Lean podle předpisu");
            Rovno(false, prompt.Contains("správní řád)"), "zadání jiného zákona nemluví o správním řádu");
            Rovno(true, Formalizace.PromptKontroly(nDavka, [], new Dictionary<string, string>()).Contains("formalizoval Zákon o dávce státní sociální pomoci (151/2025 Sb.)"), "kontrola nálezů nese předpis");

            var odp = "Tady je výsledek:\n```json\n{\"flowbiz\": \"FLOW A\", \"lean\": \"x\", \"nalezy\": [{\"typ\": \"svinarna\", \"ustanoveni\": [\"par_3-odst_1\"], \"nazev\": \"N\", \"popis\": \"P\", \"scenar\": \"failing_x\"}, {\"typ\": \"spatny\", \"nazev\": \"X\"}]}\n```";
            var v = Formalizace.ParseOdpoved(odp);
            Rovno("FLOW A", v?.Flowbiz, "popis z odpovědi");
            Rovno(1, v?.Nalezy.Count, "nález s neznámým typem se zahodí");
            Rovno("svinarna", v?.Nalezy[0]["typ"]?.GetValue<string>(), "typ nálezu");
            Rovno<Formalizace.Vystup?>(null, Formalizace.ParseOdpoved("nic"), "odpověď bez JSON");

            Seznam([], Formalizace.Audit("theorem a : 1 = 1 := by decide +kernel"), "čistý Lean");
            Seznam(["sorry", "axiom", "native_decide"], Formalizace.Audit("theorem a : x := sorry\naxiom b : False\nexample : y := by native_decide"), "zakázané konstrukce");
            Seznam([], Formalizace.Audit("-- tady není sorry ani axiom\ntheorem a : 1 = 1 := rfl"), "zmínka v komentáři nevadí");
        });

        Bezpecne("Zverejnit", () =>
        {
            var lean = "namespace Kroky\ndef a := 1\ndef b := 2\nend Kroky\n/-- Failing: úřad zkrátí lhůtu. -/\ntheorem failing_x : a = 1 := by decide +kernel\ntheorem happy_y : b = 2 := by decide +kernel";
            var vety = Formalizace.DocVety(lean);
            Rovno("Failing: úřad zkrátí lhůtu.", vety.GetValueOrDefault("failing_x"), "popis věty z doc komentáře");
            Rovno(2, Formalizace.PocetVet(lean), "počet scénářů");

            var nalez = new System.Text.Json.Nodes.JsonObject { ["typ"] = "svinarna", ["nazev"] = "Pozdní oprava", ["popis"] = "P", ["ustanoveni"] = new System.Text.Json.Nodes.JsonArray("par_83-odst_2"), ["citace"] = System.Text.Json.Nodes.JsonNode.Parse("""[{"kotva":"par_83-odst_2","text":"Odvolání lze podat do 90 dnů"}]"""), ["scenar"] = "failing_x", ["scenar_popis"] = "Failing: úřad zkrátí lhůtu." };
            var zamitnuty = new System.Text.Json.Nodes.JsonObject { ["typ"] = "lemplovina", ["nazev"] = "Slabé", ["popis"] = "Q", ["ustanoveni"] = new System.Text.Json.Nodes.JsonArray("par_1"), ["scenar"] = null };
            var kus = System.Text.Json.Nodes.JsonNode.Parse("""{"kus": "01", "modul": "Pravo.Spravni.Kus01", "paragrafy": ["par_83", "par_1"], "pravidel": 3, "scenaru": 4}""")!;
            kus["nalezy"] = new System.Text.Json.Nodes.JsonArray(nalez, zamitnuty);
            var idA = Formalizace.IdNalezu(nalez);
            var idB = Formalizace.IdNalezu(zamitnuty);
            Rovno(true, System.Text.RegularExpressions.Regex.IsMatch(idA, "^F[0-9A-F]{8}$"), "tvar id nálezu formalizace");
            var verdikty = new Dictionary<string, System.Text.Json.Nodes.JsonObject>
            {
                [idA] = new() { ["verdikt"] = "potvrzeno", ["duvod"] = "D", ["omezeni"] = "Neplatí pro žadatele." },
                [idB] = new() { ["verdikt"] = "zamitnuto", ["duvod"] = "slabé" },
            };
            var z = Formalizace.Zverejnit([kus], verdikty, "500/2004 Sb.", "správní řád", "2026-12-15", ["par_83-odst_2\tOdvolání lze podat do 90 dnů ode dne oznámení."]);
            Rovno(0, Formalizace.Zverejnit([kus], verdikty, "500/2004 Sb.", "správní řád", "2026-12-15", ["par_83-odst_2\tJiný text ustanovení."])["nalezy"]!.AsArray().Count, "potvrzený nález s citací, která v textu není, na web nejde");
            Rovno(1, z["nalezy"]!.AsArray().Count, "zveřejní se jen potvrzené");
            Rovno("P Neplatí pro žadatele.", z["nalezy"]![0]!["popis"]!.ToString(), "popis říká i pro koho nález neplatí");
            Rovno(2, z["kontrola"]!["celkem"]!.GetValue<int>(), "kolik nálezů prošlo kontrolou");
            Rovno(1, z["kontrola"]!["potvrzeno"]!.GetValue<int>(), "kolik potvrzeno");
            Rovno(3, z["pravidel"]!.GetValue<int>(), "počet pravidel");
            Rovno(2, z["paragrafu"]!.GetValue<int>(), "počet paragrafů");
            var u = z["nalezy"]![0]!["ustanoveni"]![0]!;
            Rovno("§ 83 odst. 2", u["text"]!.GetValue<string>(), "ustanovení čitelně");
            Rovno("https://e-sbirka.gov.cz/sb/2004/500#par_83-odst_2", u["url"]!.GetValue<string>(), "odkaz na e-Sbírku");
            Rovno("Pravo.Spravni.Kus01.failing_x", z["nalezy"]![0]!["lean"]!["veta"]!.GetValue<string>(), "plné jméno věty");
        });

        Bezpecne("Text.Spust bere dnešní znění", () =>
        {
            // e-Sbírka vede u předpisu i původní vyhlášený text (0000-00-00) bez konce účinnosti. Na pořadí záznamů v souboru nezáleží.
            var koren = Directory.CreateTempSubdirectory("zneni").FullName;
            void Gz(string jmeno, params string[] polozky)
            {
                using var gz = new System.IO.Compression.GZipStream(File.Create(Path.Combine(koren, jmeno)), System.IO.Compression.CompressionMode.Compress);
                gz.Write(System.Text.Encoding.UTF8.GetBytes("{\n\n\"položky\":[\n" + string.Join(",\n", polozky) + "\n]\n}\n"));
            }
            string Z(string verze, int dok, string od, string? doKdy, string stav = "PUBLIKOV") =>
                $"{{\n  \"iri\" : \"esel-esb:eli/cz/sb/2006/1/{verze}\",\n  \"akt-citace\" : \"1/2006 Sb.\",\n  \"znění-dokument-id\" : {dok},\n  \"znění-datum-účinnosti-od\" : \"{od}\",\n  \"znění-datum-účinnosti-do\" : {(doKdy is null ? "null" : $"\"{doKdy}\"")},\n  \"znění-nikdy-nebyl-účinný\" : false,\n  \"cis-esb-stav-vyhlášení-aktu-položka\" : \"{stav}\"\n}}";
            string F(int dok, int frag) => $"{{\n  \"iri\" : \"esel-esb:eli/cz/sb/2006/1/x{dok}/dokument/norma/par_1\",\n  \"znění-fragment-hierarchie-hex\" : \"58\",\n  \"znění-dokument-id\" : {dok},\n  \"právní-akt-fragment\" : {{\n    \"fragment-id\" : {frag}\n  }}\n}}";
            string T(int frag, string text) => $"{{\n  \"fragment-id\" : {frag},\n  \"fragment-text\" : \"{text}\"\n}}";
            try
            {
                var (puvodni, stare, dnesni, budouci) = (Z("0000-00-00", 1, "2006-05-09", null), Z("2006-05-09", 2, "2006-05-09", "2025-12-31"), Z("2026-01-01", 3, "2026-01-01", "2026-12-31"), Z("2027-01-01", 4, "2027-01-01", null));
                Gz("003PravniAktZneniFragment.json.gz", F(1, 11), F(2, 11), F(3, 13), F(4, 14));
                Gz("004PravniAktFragment.json.gz", T(11, "původní text"), T(13, "dnešní text"), T(14, "budoucí text"));
                var text = Path.Combine(koren, "1-2006", "text.tsv");
                foreach (var poradi in new[] { new[] { puvodni, stare, dnesni, budouci }, [budouci, dnesni, stare, puvodni] })
                {
                    Gz("001PravniAktZneni.json.gz", poradi);
                    Rovno(0, Text.Spust(koren, "1/2006 Sb.", new(2026, 12, 26), text), "text se vypsal");
                    Rovno("par_1\tdnešní text", File.ReadAllText(text).Trim(), "text je z dnešního znění, ne z původního vyhlášeného");
                    Rovno(3L, DnesniZneni.DokumentTextu(Path.GetDirectoryName(text)!), "u textu je zapsané, ze kterého znění je");
                }
                var prevod = DnesniZneni.Otisk(text);
                File.WriteAllText(Path.Combine(koren, "1-2006", "zverejnit.json"), "{\"predpis\":\"1/2006 Sb.\"}");
                Rovno(0, Text.Platnost(koren, koren, new(2026, 12, 26)), "platnost se zapsala");
                Rovno(true, DnesniZneni.Plati(koren, Path.Combine(koren, "1-2006"), "1/2006 Sb.", prevod, "2026-12-26"), "převod z dnešního znění smí na web");
                Rovno(false, DnesniZneni.Plati(koren, Path.Combine(koren, "1-2006"), "1/2006 Sb.", "JINY", "2026-12-26"), "starý převod vedle nového textu na web nesmí");
                Rovno(false, DnesniZneni.Plati(koren, Path.Combine(koren, "1-2006"), "1/2006 Sb.", prevod, "2026-12-27"), "zastaralé ověření platnosti nestačí");
                Text.Platnost(koren, koren, new(2027, 1, 1));
                Rovno(false, DnesniZneni.Plati(koren, Path.Combine(koren, "1-2006"), "1/2006 Sb.", prevod, "2027-01-01"), "po změně zákona převod na web nesmí");
                Text.Platnost(koren, koren, new(2026, 12, 26));
                File.AppendAllText(text, "par_2\tcizí text\n");
                Rovno(false, DnesniZneni.Plati(koren, Path.Combine(koren, "1-2006"), "1/2006 Sb.", prevod, "2026-12-26"), "text změněný po vypsání na web nesmí");
                File.Delete(Path.Combine(koren, "1-2006", "zneni.json"));
                Rovno(false, DnesniZneni.Plati(koren, Path.Combine(koren, "1-2006"), "1/2006 Sb.", prevod, "2026-12-26"), "převod bez zapsaného znění na web nesmí");
            }
            finally { Directory.Delete(koren, true); }
        });

        Bezpecne("Kontrola nálezu a platnost textu", () =>
        {
            string? V(string json) => Formalizace.PrvniVerdikt(System.Text.Json.Nodes.JsonNode.Parse(json)!.AsObject(), "m") is { } z ? $"{z["verdikt"]}" : null;
            Rovno("potvrzeno", V("""{"verdikt":"potvrzeno","platnost":"bez_pochybnosti","duvod":"D"}"""), "potvrzený nález bez pochybností");
            Rovno("pochybnost", V("""{"verdikt":"potvrzeno","platnost":"pochybnost","duvod":"Pozor, větu zrušil Ústavní soud."}"""), "pochybnost o platnosti přebije potvrzení");
            Rovno("zamitnuto", V("""{"verdikt":"zamitnuto","platnost":"pochybnost","duvod":"D"}"""), "zamítnutý zůstává zamítnutý");
            Rovno(null, V("""{"verdikt":"potvrzeno","duvod":"D"}"""), "bez odpovědi na platnost se nález posoudí znovu");
            var pochybny = new System.Text.Json.Nodes.JsonObject { ["verdikt"] = "pochybnost", ["duvod"] = "D" };
            Rovno(true, Formalizace.VerdiktPlati(pochybny, [new Vyjimky.Misto("par_1", "k", "výjimka", "v")]), "pochybný nález se na výjimky nekontroluje");
            Rovno(true, Formalizace.PromptKontroly(new("1-2006", "1/2006 Sb.", "Zákon", "Zakon1_2006", new HashSet<string>()), [], new Dictionary<string, string>()).Contains("\"platnost\""), "zadání se na platnost ptá");
        });

        Bezpecne("Převod a verdikt patří ke konkrétnímu textu", () =>
        {
            System.Text.Json.Nodes.JsonObject J(string s) => System.Text.Json.Nodes.JsonNode.Parse(s)!.AsObject();
            Rovno("A", Formalizace.TextKusu([J("""{"text_otisk":"A"}"""), J("""{"text_otisk":"A"}""")]), "všechny kusy z téhož textu");
            Rovno(null, Formalizace.TextKusu([J("""{"text_otisk":"A"}"""), J("""{"text_otisk":"B"}""")]), "kusy z různých textů");
            Rovno(null, Formalizace.TextKusu([J("""{"text_otisk":"A"}"""), J("{}")]), "kus bez zapsaného textu");
            Rovno(true, Formalizace.VerdiktKTextu(J("""{"verdikt":"potvrzeno","platnost":"bez_pochybnosti","text_otisk":"A"}"""), "A"), "verdikt k dnešnímu textu platí");
            Rovno(false, Formalizace.VerdiktKTextu(J("""{"verdikt":"potvrzeno","platnost":"bez_pochybnosti","text_otisk":"A"}"""), "B"), "po změně textu se potvrzený nález posoudí znovu");
            Rovno(false, Formalizace.VerdiktKTextu(J("""{"verdikt":"potvrzeno","duvod":"D"}"""), "A"), "staré potvrzení bez otázky na platnost neplatí");
            Rovno(true, Formalizace.VerdiktKTextu(J("""{"verdikt":"zamitnuto","duvod":"D"}"""), "A"), "zamítnutý nález se znovu neposuzuje");
        });

        Bezpecne("Citat: citace se ověřuje programem", () =>
        {
            const string z = "/sb/2012/89/2026-01-01";
            var url = "https://e-sbirka.gov.cz" + z + "#par_29-odst_1";
            List<Citat.Uzel> uzly = [new("par_29-odst_1", "(1) Má se za to, že dnem změny pohlaví je den\u00a0uvedený v potvrzení podle zákona č. 100/1988 Sb."), new("par_30", "Plně svéprávným se člověk stává zletilostí.")];
            Rovno(0, Citat.Chyby(url, "… Má se za to, že dnem změny  pohlaví je den uvedený …", z, uzly).Count, "doslovná citace sedí, mezery a výpustky na okraji nevadí");
            Rovno(1, Citat.Chyby(url, "Změna pohlaví člověka nastává chirurgickým zákrokem", z, uzly).Count, "zrušená věta v dnešním textu není");
            Rovno(1, Citat.Chyby(url, "Plně svéprávným se člověk stává zletilostí.", z, uzly).Count, "text z jiného paragrafu neprojde");
            Rovno(1, Citat.Chyby(url, "Má se za to, že dnem změny pohlaví … podle zákona", z, uzly).Count, "vynechaný kus uprostřed neprojde");
            Rovno(1, Citat.Chyby(url, "je den", z, uzly).Count, "krátká citace nestačí");
            Rovno(1, Citat.Chyby(url.Replace("2026-01-01", "0000-00-00"), "Má se za to, že dnem změny pohlaví", z, uzly).Count, "odkaz na jiné než dnešní znění neprojde");
            Rovno(1, Citat.Chyby(url.Replace("par_29-odst_1", "par_999"), "Má se za to, že dnem změny pohlaví", z, uzly).Count, "neexistující ustanovení neprojde");
            Rovno(1, Citat.Chyby("https://e-sbirka.gov.cz/sb/2012/89#par_29", "Má se za to, že dnem změny pohlaví", z, uzly).Count, "odkaz bez data znění neprojde");
            Rovno(0, Citat.Chyby(url, "", z, uzly).Count, "bez textu stačí existující ustanovení");
            Rovno("True False", $"{Citat.UvadiPredpis(uzly[0].Text, "100/1988 Sb.")} {Citat.UvadiPredpis("č. 2100/1988 Sb.", "100/1988 Sb.")}", "číslo citovaného předpisu v textu");

            var kotvy = Citat.Kotvy([("/sb/1/dokument", "/sb/1"), ("/sb/1/dokument/prefix/frag_1", null), ("/sb/1/dokument/norma/par_5", "/sb/1#par_5"), ("/sb/1/dokument/norma/par_5/frag_2", null)]);
            Rovno("par_5", kotvy["/sb/1/dokument/norma/par_5/frag_2"], "volný odstavec patří k nadřazenému paragrafu");
            Rovno(null, kotvy["/sb/1/dokument/prefix/frag_1"], "úvodní věta patří k celému předpisu");
            Rovno(true, Citat.Odkaz("https://e-sbirka.gov.cz/sb/1971/n152/0000-00-00") is not null, "registrovaná vyhláška má číslo s n");

            string[] radky = ["par_29-odst_1\tMá se za to, že dnem změny pohlaví je den uvedený v potvrzení.", "par_30\tPlně svéprávným se člověk stává zletilostí."];
            int N(string json) => Citat.ChybyNalezu(System.Text.Json.Nodes.JsonNode.Parse(json)!, radky).Count;
            Rovno(0, N("""{"ustanoveni":["par_30"],"citace":[{"kotva":"par_30","text":"se člověk stává zletilostí"}]}"""), "nález z převodu s doslovnou citací");
            Rovno(1, N("""{"ustanoveni":["par_30"],"citace":[{"kotva":"par_30","text":"člověk se stává svéprávným v patnácti"}]}"""), "vymyšlená citace");
            Rovno(1, N("""{"ustanoveni":["par_29-odst_1","par_30"],"citace":[{"kotva":"par_30","text":"se člověk stává zletilostí"}]}"""), "každé ustanovení potřebuje citaci");
            Rovno(1, N("""{"ustanoveni":["par_30"]}"""), "nález bez citace neprojde");
        });

        Bezpecne("Prubeh.Paragrafy", () =>
        {
            // Mezi zkratkou a číslem je nezlomitelná mezera, aby se na mobilu řádek nezlomil mezi „čl.“ a číslem.
            Rovno("§\u00a01, §\u00a02, §\u00a013", Prubeh.Paragrafy(["par_1", "par_2", "par_13"]), "paragrafy čitelně");
            Rovno("čl.\u00a01, čl.\u00a09, čl.\u00a010, čl.\u00a013", Prubeh.Paragrafy(["cl_1", "cl_9", "cl_10", "cl_13"]), "články neztrácejí číslice");
            Rovno("úvod, bod\u00a01, bod\u00a012, část\u00a03", Prubeh.Paragrafy(["uvod", "bod_1", "bod_12", "cast_3"]), "úvod, body a části");
        });

        Bezpecne("Prubeh", () =>
        {
            var plan = System.Text.Json.Nodes.JsonNode.Parse("""{"nazev": "Plán <x>", "kroky": [{"text": "A", "stav": "hotovo"}, {"text": "B", "stav": "probiha"}]}""")!;
            List<Prubeh.Radek> kusy = [new("01", "§ 1, § 2", "prijato", 3, ""), new("02", "§ 3", "chyby", 0, "popis: x"), new("03", "§ 4", "ceka", 0, "")];
            var html = Prubeh.Html(plan, kusy, "teď kus 02", new DateTime(2026, 12, 15, 14, 5, 0));
            Rovno(true, html.Contains("<meta http-equiv=\"refresh\" content=\"60\">"), "obnova každou minutu");
            Rovno(true, html.Contains("Plán &lt;x&gt;"), "text se escapuje");
            Rovno(true, html.Contains("1 / 3"), "počet přijatých kusů");
            Rovno(true, html.Contains("15. 12. 2026 14:05"), "čas aktualizace");
            Rovno(true, html.Contains("teď kus 02"), "co právě běží");
            var plan2 = System.Text.Json.Nodes.JsonNode.Parse("""{"nazev": "P", "ted": "Píšu n8n flow", "kroky": [{"text": "Flow", "stav": "probiha", "faze": [{"text": "Implementace", "stav": "hotovo"}, {"text": "Testy", "stav": "probiha"}]}]}""")!;
            var html2 = Prubeh.Html(plan2, [], "", new DateTime(2026, 12, 15, 14, 5, 0));
            Rovno(true, html2.Contains("Píšu n8n flow"), "co teď dělá Claude");
            Rovno(true, html2.Contains("Implementace") && html2.Contains("Testy"), "fáze kroku");
            Rovno(true, html2.Contains("color-scheme: dark"), "tmavý režim");
            var vrstvy = System.Text.Json.Nodes.JsonNode.Parse("""{"popis": "Od nejvyšší síly.", "skupiny": [{"nazev": "Soudní rozhodnutí", "vrstvy": [{"nazev": "Nejvyšší správní soud", "zavaznost": "Jen v dané věci.", "popis": "Správní právo", "kontrola": "hotovo", "formalizace": "probiha", "konflikty": "ceka"}]}]}""")!;
            var html3 = Prubeh.Html(plan2, [], "", new DateTime(2026, 12, 15, 14, 5, 0), vrstvy);
            Rovno(true, html3.Contains("Vrstvy práva") && html3.Contains("Soudní rozhodnutí") && html3.Contains("Nejvyšší správní soud") && html3.Contains("Jen v dané věci."), "tabulka vrstev práva se skupinou a závazností");
        });

        Bezpecne("Live", () =>
        {
            var meta = System.Text.Json.Nodes.JsonNode.Parse("""{"slozka": "500-2004", "predpis": "500/2004 Sb.", "nazev": "Správní řád", "vrstva": "Zákony", "zneni_k": "2026-12-15", "revize": "ceka", "zverejneni": "castecne", "zverejneni_detail": "staging hotový"}""")!;
            List<Live.KusLive> hotove = [new("01", "§ 1, § 2", "hotovo", 10, 20, 2, 1), new("02", "§ 3", "hotovo", 5, 6, 1, 1)];
            var pilot = new Live.KusLive("00", "§ 24", "hotovo", 7, 11, 3, 1);
            var p = Live.Predpis(meta, hotove, pilot, 1176, 6);
            var kroky = p["kroky"]!.AsArray();
            Rovno("hotovo", kroky.First(k => k!["text"]!.GetValue<string>().StartsWith("Přepis po kusech"))!["stav"]!.GetValue<string>(), "všechny kusy přijaté = přepis hotový");
            Rovno("2 z 2 kusů", kroky.First(k => k!["text"]!.GetValue<string>().StartsWith("Přepis po kusech"))!["detail"]!.GetValue<string>(), "počet kusů v kroku");
            Rovno("hotovo", kroky.First(k => k!["text"]!.GetValue<string>().StartsWith("Kontrola nálezů"))!["stav"]!.GetValue<string>(), "zkontrolováno vše = kontrola hotová");
            Rovno("potvrzeno 3 z 6", kroky.First(k => k!["text"]!.GetValue<string>().StartsWith("Kontrola nálezů"))!["detail"]!.GetValue<string>(), "potvrzené včetně pilotu");
            Rovno(true, kroky.Any(k => k!["text"]!.GetValue<string>().StartsWith("Pilot")), "pilot jako krok");
            Rovno("probiha", p["stav"]!.GetValue<string>(), "předpis s nehotovou revizí běží");
            Rovno(6, p["nalezu"]!.GetValue<int>(), "nálezy předpisu včetně pilotu");
            Rovno(22, p["pravidel"]!.GetValue<int>(), "pravidla předpisu včetně pilotu");
            Rovno(2, p["kusy"]!.AsArray().Count, "pilot není mezi kusy");
            Rovno("https://e-sbirka.gov.cz/sb/2004/500", p["url"]!.GetValue<string>(), "odkaz na předpis");

            List<Live.KusLive> rozdelane = [new("01", "§ 1", "hotovo", 1, 1, 1, 0), new("02", "§ 2", "probiha", 0, 0, 0, 0), new("03", "§ 3", "ceka", 0, 0, 0, 0)];
            var r = Live.Predpis(meta, rozdelane, null, 10, 0);
            var rk = r["kroky"]!.AsArray();
            Rovno("probiha", rk.First(k => k!["text"]!.GetValue<string>().StartsWith("Přepis po kusech"))!["stav"]!.GetValue<string>(), "rozdělaný přepis běží");
            Rovno("1 z 3 kusů", rk.First(k => k!["text"]!.GetValue<string>().StartsWith("Přepis po kusech"))!["detail"]!.GetValue<string>(), "počet hotových kusů");
            Rovno("ceka", rk.First(k => k!["text"]!.GetValue<string>().StartsWith("Kontrola nálezů"))!["stav"]!.GetValue<string>(), "nic nezkontrolováno = kontrola čeká");
            Rovno(false, rk.Any(k => k!["text"]!.GetValue<string>().StartsWith("Pilot")), "bez pilotu žádný krok pilotu");
            Rovno("1|3", $"{rk.First(k => k!["text"]!.GetValue<string>().StartsWith("Přepis po kusech"))!["hotovo"]}|{rk.First(k => k!["text"]!.GetValue<string>().StartsWith("Přepis po kusech"))!["celkem"]}", "přepis nese hotovo z celkem pro procenta");
            Rovno(null, rk.First(k => k!["text"]!.GetValue<string>().StartsWith("Ruční revize"))!["celkem"], "ruční krok bez počtu nemá procenta");
            Rovno("6|6", $"{kroky.First(k => k!["text"]!.GetValue<string>().StartsWith("Kontrola nálezů"))!["hotovo"]}|{kroky.First(k => k!["text"]!.GetValue<string>().StartsWith("Kontrola nálezů"))!["celkem"]}", "kontrola nese zkontrolováno z nálezů");

            var t0 = new DateTimeOffset(2026, 12, 1, 8, 0, 0, TimeSpan.FromHours(1));
            List<(DateTimeOffset, int)> rovnomerne = [(t0, 0), (t0.AddHours(12), 10), (t0.AddHours(24), 20)];
            Rovno((t0.AddHours(24 + 36), false), Live.Odhad(rovnomerne, 20, 40, t0.AddHours(24)), "tempo z celého okna, zbytek krát 1,5");
            Rovno(((DateTimeOffset?)null, false), Live.Odhad([(t0, 0), (t0.AddHours(12), 10)], 10, 40, t0.AddHours(12)), "málo měření, žádný odhad");
            Rovno(((DateTimeOffset?)null, false), Live.Odhad([(t0, 0), (t0.AddHours(1), 5), (t0.AddHours(2), 10)], 10, 40, t0.AddHours(2)), "krátké okno, žádný odhad");
            Rovno(((DateTimeOffset?)null, true), Live.Odhad(rovnomerne, 20, 40, t0.AddHours(24 + 25)), "den bez změny = stojí");
            Rovno(((DateTimeOffset?)null, false), Live.Odhad(rovnomerne, 40, 40, t0.AddHours(24)), "hotové nemá odhad");
            Rovno((t0.AddHours(24 + 252), false), Live.Odhad([(t0.AddDays(-20), 0), .. rovnomerne], 20, 40, t0.AddHours(24)), "tempo z posledních sedmi dní včetně klidu, starší měření je jen základ okna");
            var nerovne = Live.Odhad([(t0, 0), (t0.AddHours(12), 10), (t0.AddHours(13), 11)], 11, 40, t0.AddHours(13).AddMinutes(20));
            Rovno(0, nerovne.Item1!.Value.Minute + nerovne.Item1!.Value.Second, "odhad zaokrouhlený nahoru na celou hodinu");

            var historie = new System.Text.Json.Nodes.JsonObject();
            Live.Zaznamenej(historie, "Přepis", 1, 3, t0);
            Live.Zaznamenej(historie, "Přepis", 1, 3, t0.AddHours(1));
            Live.Zaznamenej(historie, "Přepis", 2, 3, t0.AddHours(2));
            Rovno(2, historie["Přepis"]!.AsArray().Count, "měření se zapíše jen při změně");
            Rovno(2, Live.Mereni(historie, "Přepis")[1].Item2, "měření jde přečíst zpět");
            Live.Zaznamenej(historie, "Přepis", 3, 3, t0.AddDays(40));
            Rovno(2, historie["Přepis"]!.AsArray().Count, "starší než 30 dní se maže, poslední starší zůstává jako základ");
            var metaRevize = meta.DeepClone(); metaRevize["revize"] = "probiha"; metaRevize["revize_hotovo"] = 2;
            var rv = Live.Predpis(metaRevize, hotove, pilot, 1176, 6)["kroky"]!.AsArray().First(k => k!["text"]!.GetValue<string>().StartsWith("Ruční revize"))!;
            Rovno("2|3", $"{rv["hotovo"]}|{rv["celkem"]}", "ruční revize nese zrevidováno z potvrzených");

            var akce = System.Text.Json.Nodes.JsonNode.Parse("""[{"nazev": "Úmluvy", "stav": "probiha", "kroky": [{"text": "Seznam", "stav": "probiha", "hotovo": 1, "celkem": 4}, {"text": "Bez počtu", "stav": "probiha"}]}]""")!.AsArray();
            var hAkci = new System.Text.Json.Nodes.JsonObject();
            Live.DoplnOdhadyAkci(akce, hAkci, t0);
            Rovno(1, Live.Mereni(hAkci, "Úmluvy: Seznam").Count, "krok akce s počtem se měří pod jménem akce");
            Rovno(false, hAkci.ContainsKey("Úmluvy: Bez počtu"), "krok bez počtu se neměří");

            Rovno("ceka", Live.StavKusu("chyby"), "kus s chybami se zkusí znovu, veřejně čeká");
            Rovno("hotovo", Live.StavKusu("prijato"), "přijatý kus je hotový");
            Rovno("probiha", Live.StavKusu("bezi"), "běžící kus");

            Rovno("Správní řád, přepis do Lean 4: kus 08/31 (§ 41, § 42)", Live.Prave("formalizuje se kus 08/31: § 41, § 42", "Správní řád"), "co právě běží, čitelně");
            Rovno(null, Live.Prave("stránka přegenerována ručně", "Správní řád"), "ruční přegenerování nic neběží");

            var napric = System.Text.Json.Nodes.JsonNode.Parse("""[{"nazev": "Konflikty mezi zákony", "popis": "Další na řadě.", "stav": "ceka", "kroky": [{"text": "Vybrat dvojice", "stav": "ceka"}]}]""")!;
            var vrstvy = System.Text.Json.Nodes.JsonNode.Parse("""{"popis": "x", "skupiny": [{"nazev": "Předpisy", "vrstvy": [{"nazev": "Zákony", "zavaznost": "Všichni.", "popis": "Sbírka.", "zjisteni": "hotovo", "zjisteniDetail": "3 223 platných zákonů", "kontrola": "hotovo", "formalizace": "probiha", "konflikty": "ceka"}, {"nazev": "Vyhlášky", "zavaznost": "Všichni.", "popis": "v", "kontrola": "hotovo", "formalizace": "ceka", "konflikty": "ceka"}]}]}""")!;
            var cas = new DateTimeOffset(2026, 12, 15, 17, 0, 0, TimeSpan.FromHours(1));
            p["vrstva"] = "Zákony";
            var s = Live.Sestav(napric, vrstvy, [p], null, cas);
            Rovno("2026-12-15T17:00:00+01:00", s["cas"]!.GetValue<string>(), "čas s časovou zónou");
            Rovno("Konflikty mezi zákony", s["napric"]![0]!["nazev"]!.GetValue<string>(), "akce napříč právem");
            var zakony = s["skupiny"]![0]!["vrstvy"]![0]!;
            Rovno("Správní řád", zakony["predpisy"]![0]!["nazev"]!.GetValue<string>(), "předpis ve své vrstvě");
            Rovno(0, s["skupiny"]![0]!["vrstvy"]![1]!["predpisy"]!.AsArray().Count, "vrstva bez předpisu má prázdný seznam");
            Rovno("hotovo|3 223 platných zákonů", zakony["zjisteni"]!.GetValue<string>() + "|" + zakony["zjisteniDetail"]!.GetValue<string>(), "zjištění stavu vrstvy jde na web");
            Rovno(1, s["cisla"]!["predpisu"]!.GetValue<int>(), "počet formalizovaných předpisů");
            Rovno(3, s["cisla"]!["potvrzeno"]!.GetValue<int>(), "potvrzené nálezy celkem");
            Rovno("Správní řád: Ruční revize nálezů", s["prave"]?.GetValue<string>(), "bez běhu se ukáže první probíhající nebo čekající krok");
            Rovno(false, s.ToJsonString().Contains("vrstva\""), "pomocné pole vrstvy nejde ven");

            var typy = System.Text.Json.Nodes.JsonNode.Parse("""{"skupiny": [{"nazev": "G", "vrstvy": [{"nazev": "Vyhlášky", "formalizace": "ceka", "celkem": 4392}, {"nazev": "Nálezy", "formalizace": "ceka"}]}]}""")!;
            System.Text.Json.Nodes.JsonObject VPraci(params string[] stavy) => new() { ["vrstva"] = "Vyhlášky", ["kroky"] = new System.Text.Json.Nodes.JsonArray(), ["kusy"] = new System.Text.Json.Nodes.JsonArray([.. stavy.Select(x => (System.Text.Json.Nodes.JsonNode)new System.Text.Json.Nodes.JsonObject { ["stav"] = x })]), ["pravidel"] = 0, ["scenaru"] = 0, ["nalezu"] = 0, ["potvrzeno"] = 0 };
            var sTypy = Live.Sestav(null, typy, [VPraci("hotovo", "hotovo"), VPraci("hotovo", "ceka"), VPraci()], null, cas)["skupiny"]![0]!["vrstvy"]!;
            Rovno("1|4392|castecne", $"{sTypy[0]!["hotovo"]}|{sTypy[0]!["celkem"]}|{sTypy[0]!["formalizace"]}", "typ nese počet celých převedených předpisů ze všech platných");
            Rovno("0||ceka", $"{sTypy[1]!["hotovo"]}|{sTypy[1]!["celkem"]}|{sTypy[1]!["formalizace"]}", "typ s neznámým rozsahem nemá celkem");
            var sPocty = System.Text.Json.Nodes.JsonNode.Parse("""[{"nazev": "K", "kroky": [{"text": "S", "stav": "probiha", "pocet": "slovnik"}, {"text": "X", "stav": "ceka", "pocet": "jiny"}]}]""")!.AsArray();
            Live.DoplnPocty(sPocty, new Dictionary<string, (int, int)> { ["slovnik"] = (13, 1018) });
            Rovno("""[{"text":"S","stav":"probiha","hotovo":13,"celkem":1018},{"text":"X","stav":"ceka"}]""", sPocty[0]!["kroky"]!.ToJsonString(), "počet kroku akce se dopočítá z dat");

            var hPostup = new System.Text.Json.Nodes.JsonObject();
            Live.DoplnPostup(s, hPostup, t0.AddHours(24));
            Rovno("0|1", $"{s["napric"]![0]!["hotovo"]}|{s["napric"]![0]!["celkem"]}", "postup akce z jejích kroků");
            var predpisVeVrstve = s["skupiny"]![0]!["vrstvy"]![0]!["predpisy"]![0]!;
            Rovno("5|7", $"{predpisVeVrstve["hotovo"]}|{predpisVeVrstve["celkem"]}", "postup předpisu z jeho kroků");
            Rovno(true, hPostup.ContainsKey("akce: Konflikty mezi zákony") && hPostup.ContainsKey("predpis: 500/2004 Sb."), "postup akcí a předpisů se měří");
            Rovno(null, s["napric"]![0]!["odhad"], "čekající akce nemá odhad");

            var korenPrubehu = Path.Combine(Path.GetTempPath(), $"pravo-prubeh-{Guid.NewGuid():N}");
            var slozkaPrubehu = Path.Combine(korenPrubehu, "108-2006");
            Directory.CreateDirectory(Path.Combine(slozkaPrubehu, "kusy"));
            Prubeh.Zapis(slozkaPrubehu, [], "nic");
            Rovno(true, File.Exists(Path.Combine(slozkaPrubehu, "prubeh.json")), "průběh se zapisuje i do složky předpisu, souběžné převody si počty nepřepisují");
            Directory.Delete(korenPrubehu, true);

            var jednotky = System.Text.Json.Nodes.JsonNode.Parse("""{"napric": [], "skupiny": [{"vrstvy": [{"nazev": "Zákony", "zjisteni": "hotovo", "kontrola": "ceka", "formalizace": "probiha", "konflikty": "nelze", "predpisy": [{"predpis": "108/2006 Sb.", "stav": "probiha", "kroky": [{"text": "Text", "stav": "hotovo"}, {"text": "Přepis", "stav": "probiha", "hotovo": 25, "celkem": 35}, {"text": "Kontrola", "stav": "hotovo", "hotovo": 3, "celkem": 4}, {"text": "Revize", "stav": "nelze", "hotovo": 0, "celkem": 9}]}]}]}]}""")!.AsObject();
            Live.DoplnPostup(jednotky, new System.Text.Json.Nodes.JsonObject(), t0);
            var predpisJednotky = jednotky["skupiny"]![0]!["vrstvy"]![0]!["predpisy"]![0]!;
            var vsePlatne = System.Text.Json.Nodes.JsonNode.Parse("""{"napric": [{"nazev": "A", "stav": "probiha", "kroky": [{"text": "x", "stav": "hotovo"}]}], "skupiny": [{"vrstvy": [ {"nazev": "Zákony", "formalizace": "castecne", "celkem": 10, "hotovo": 1, "predpisy": [ {"predpis": "1", "stav": "hotovo", "kroky": [], "kusy": [{"stav": "hotovo"}, {"stav": "hotovo"}]}, {"predpis": "2", "stav": "probiha", "kroky": [], "kusy": [{"stav": "hotovo"}, {"stav": "ceka"}, {"stav": "ceka"}, {"stav": "ceka"}]}]}, {"nazev": "Nálezy", "formalizace": "castecne", "hotovo": 1, "predpisy": [{"predpis": "3", "stav": "hotovo", "kroky": [], "kusy": [{"stav": "hotovo"}]}]}, {"nazev": "Návrhy", "formalizace": "nelze", "celkem": 50}]}]}""")!.AsObject();
            var hPlatne = new System.Text.Json.Nodes.JsonObject();
            Live.Zaznamenej(hPlatne, "predpisy", 0, 10000, t0.AddHours(-24));
            Live.Zaznamenej(hPlatne, "predpisy", 625, 10000, t0.AddHours(-12));
            Live.DoplnPostup(vsePlatne, hPlatne, t0);
            Rovno("1250|10000|1|10", $"{vsePlatne["postup"]!["hotovo"]}|{vsePlatne["postup"]!["celkem"]}|{vsePlatne["postup"]!["predpisu"]}|{vsePlatne["postup"]!["platnych"]}",
                "celkový postup se měří proti všem platným předpisům typů se známým rozsahem, rozpracovaný předpis svým podílem hotových kusů, v tisícinách předpisu");
            Rovno(true, vsePlatne["postup"]!["odhad"] is not null, "celkový postup má opatrný odhad z měření");
            Rovno("2|3", $"{predpisJednotky["hotovo"]}|{predpisJednotky["celkem"]}", "postup předpisu dál z jeho kroků");

            var korenSeznamu = Path.Combine(Path.GetTempPath(), $"pravo-seznam-{Guid.NewGuid():N}");
            Directory.CreateDirectory(Path.Combine(korenSeznamu, "a"));
            File.WriteAllText(Path.Combine(korenSeznamu, "predpisy.json"), """[{"slozka": "a"}]""");
            Parallel.For(0, 16, i =>
            {
                if (i == 0) Live.ZapisCasDoSouboru(Path.Combine(korenSeznamu, "a"), "formalizace_do", prepsat: false);
                else Predpisy.Uprav(korenSeznamu, seznam => seznam.Add(new System.Text.Json.Nodes.JsonObject { ["slozka"] = $"n{i}" }));
            });
            var seznamPo = System.Text.Json.Nodes.JsonNode.Parse(File.ReadAllText(Path.Combine(korenSeznamu, "predpisy.json")))!.AsArray();
            Rovno("16|True", $"{seznamPo.Count}|{seznamPo[0]!["formalizace_do"] is not null}",
                "souběžné zápisy do predpisy.json se nepřepisují: každý pod zámkem znovu načte čerstvý seznam");
            Directory.Delete(korenSeznamu, true);

            Rovno(13L, Live.ZnakuTextu(["par_1\t§ 1", "par_1-odst_1\t(1) Text x", "bez tabulatoru"]), "znaky textu předpisu z text.tsv");
            var tsv = Path.Combine(Path.GetTempPath(), $"pravo-test-{Guid.NewGuid():N}.tsv");
            File.WriteAllLines(tsv, ["par_1\t§ 1", "par_1-odst_1\t(1) Text  x", "par_2\t§ 2"]);
            Rovno(16L, Live.ZnakuTextu(File.ReadLines(tsv)), "znaky ze souboru čteného po řádcích, mezery se počítají jako v e-Sbírce");
            File.Delete(tsv);
            var metaMereni = System.Text.Json.Nodes.JsonNode.Parse("""{"formalizace_od": "2026-12-15T12:00:00+01:00", "formalizace_do": "2026-12-15T15:00:00+01:00"}""")!;
            Rovno("{\"znaku\":30000,\"sekund\":10800}", Live.MereniFormalizace(metaMereni, 30000)?.ToJsonString(), "měření tempa formalizace: znaky a doba od začátku do konce");
            Rovno(null, Live.MereniFormalizace(System.Text.Json.Nodes.JsonNode.Parse("""{"formalizace_od": "2026-12-15T12:00:00+01:00"}""")!, 30000), "bez konce se tempo neměří");
            var seznam = System.Text.Json.Nodes.JsonNode.Parse("""[{"slozka": "500-2004"}]""")!.AsArray();
            Live.ZapisCas(seznam, "500-2004", "formalizace_od", t0, prepsat: false);
            Live.ZapisCas(seznam, "500-2004", "formalizace_od", t0.AddHours(1), prepsat: false);
            Live.ZapisCas(seznam, "500-2004", "formalizace_do", t0.AddHours(2), prepsat: true);
            Live.ZapisCas(seznam, "500-2004", "formalizace_do", t0.AddHours(3), prepsat: true);
            Rovno("2026-12-01T08:00:00+01:00|2026-12-01T11:00:00+01:00", $"{seznam[0]!["formalizace_od"]}|{seznam[0]!["formalizace_do"]}", "začátek se zapíše jednou, konec při každém dokončení");
        });
        Bezpecne("Zakony", () =>
        {
            System.Text.Json.Nodes.JsonNode M(long id, string citace, string nazev, string podtyp = "ZAKON", string? zruseni = null, string? zkraceny = null, params string[] oblasti)
                => System.Text.Json.Nodes.JsonNode.Parse(System.Text.Json.JsonSerializer.Serialize(new Dictionary<string, object?>
                {
                    ["metadata-id"] = id, ["akt-iri"] = "esel-esb:eli/cz/sb/" + citace, ["metadata-citace"] = citace, ["metadata-název"] = nazev,
                    ["metadata-název-zkrácený"] = zkraceny, ["metadata-datum-zrušení"] = zruseni, ["metadata-datum-platnosti-do"] = null,
                    ["cis-esb-podtyp-právní-akt-položka"] = podtyp,
                    ["metadata-oblast-úpravy"] = oblasti.Select(o => new Dictionary<string, string> { ["iri"] = "esel-esb:cvs-koncept/" + o }).ToArray(),
                }))!;
            var nazvy = new Dictionary<string, string> { ["esel-esb:cvs-koncept/1"] = "Správní právo", ["esel-esb:cvs-koncept/2"] = "Správní řízení", ["esel-esb:cvs-koncept/3"] = "Odvolání", ["esel-esb:cvs-koncept/9"] = "Trestní právo" };
            var rodice = new Dictionary<string, IReadOnlyList<string>> { ["esel-esb:cvs-koncept/2"] = ["esel-esb:cvs-koncept/1"], ["esel-esb:cvs-koncept/3"] = ["esel-esb:cvs-koncept/2"] };
            var z = Zakony.Sestav([
                M(1, "500/2004 Sb.", "Zákon správní řád", oblasti: ["3", "9"]),
                M(2, "500/2004 Sb.", "Zákon správní řád", oblasti: ["2"]),
                M(3, "1/2020 Sb.", "Zákon, kterým se mění zákon č. 500/2004 Sb., správní řád", oblasti: ["2"]),
                M(4, "2/2020 Sb.", "Zákon o odpadech", zruseni: "2021-01-01", oblasti: ["2"]),
                M(5, "3/2020 Sb.", "Vyhláška o něčem", podtyp: "VYHLASKA", oblasti: ["2"]),
                M(6, "89/2012 Sb.", "Zákon občanský zákoník", zkraceny: "občanský zákoník"),
            ], nazvy, rodice);
            Rovno("500/2004 Sb.|89/2012 Sb.", string.Join("|", z.Select(x => x.Citace)), "jen platné zákony bez novel, každý jednou");
            var sr = z.Single(x => x.Citace == "500/2004 Sb.");
            Rovno("Správní právo/Správní řízení", string.Join("|", sr.Oblasti.Select(o => o.Oblast + "/" + o.Podoblast)), "novější metadata vyhrají, podoblast je druhá úroveň rejstříku");
            Rovno("Správní řád", sr.Nazev, "název bez slova Zákon");
            Rovno("Občanský zákoník", z.Single(x => x.Citace == "89/2012 Sb.").Nazev, "zkrácený název s velkým písmenem");
            Rovno(0, z.Single(x => x.Citace == "89/2012 Sb.").Oblasti.Count, "zákon bez zařazení");
            var o = Zakony.Oblasti(["esel-esb:cvs-koncept/1"], nazvy, rodice);
            Rovno("Správní právo/Správní právo", string.Join("|", o.Select(x => x.Oblast + "/" + x.Podoblast)), "kořen rejstříku je oblast i podoblast");
            Rovno(true, Zakony.JeNovela("Zákon, kterým se mění zákon o daních z příjmů"), "novela");
            Rovno(true, Zakony.JeNovela("Zákon o změně některých zákonů v souvislosti s přijetím zákona o odpadech"), "změnový zákon");
            Rovno(false, Zakony.JeNovela("Zákon o odpadech"), "běžný zákon");
            Rovno("Zákon o dani z příjmů", Zakony.Zobrazeny("Zákon o dani z příjmů, ve znění pozdějších předpisů", null), "bez ve znění");
            Rovno("Zákon o ochraně svědka", Zakony.Zobrazeny("Zákon o ochraně svědka a o změně zákona č. 99/1963 Sb.", null), "bez připojené novely");

            Rovno(5, Zakony.Delka("a  b\n c "), "délka textu bez zdvojených mezer a zalomení, stejně jako text.tsv");
            Rovno((2, 13L), Zakony.Velikost([1, 2, 3], new Dictionary<long, string> { [1] = "§ 1", [2] = "", [3] = "(1) Text  x" }), "velikost zákona: ustanovení s textem a znaky");
            Rovno(11L, Zakony.UcinneZneni([(10L, new DateOnly(2020, 1, 1), (DateOnly?)new DateOnly(2024, 12, 31)), (11L, new DateOnly(2025, 1, 1), null)], new DateOnly(2026, 12, 15)), "znění účinné k danému dni");
            Rovno(null, Zakony.UcinneZneni([(10L, new DateOnly(2027, 1, 1), (DateOnly?)null)], new DateOnly(2026, 12, 15)), "budoucí znění se nepočítá");
            Rovno("500/2004 Sb.", Zakony.HodnotaRadku("  \"akt-citace\" : \"500/2004 Sb.\",", "akt-citace"), "hodnota řádku dumpu, text");
            Rovno("123", Zakony.HodnotaRadku("  \"znění-dokument-id\" : 123,", "znění-dokument-id"), "hodnota řádku dumpu, číslo");
            Rovno(null, Zakony.HodnotaRadku("    \"znění-dokument-id\" : 123,", "znění-dokument-id"), "vnořená hodnota se nebere");
        });

        Bezpecne("Llm", () =>
        {
            Seznam(["-p", "--output-format", "json", "--model", "opus", "--tools", "", "--strict-mcp-config", "--setting-sources", "", "--session-id", "11111111-1111-1111-1111-111111111111"],
                Llm.ClaudeArgumenty(Guid.Parse("11111111-1111-1111-1111-111111111111"), pokracovani: false, "opus"), "první dotaz na Claude Code zakládá sezení bez nástrojů");
            Rovno(true, Llm.ClaudeArgumenty(Guid.Empty, pokracovani: true, "opus").Contains("--resume"), "oprava po bráně pokračuje ve stejném sezení");
            Rovno("""{"name":"k","prompt":"p","model":"opus"}""", Llm.TeloDotazu("k", "p", "opus", bezNastroju: false, cwd: null).ToJsonString(), "dotaz na ClaudePool s nástroji jako dřív");
            Rovno("""{"name":"k","prompt":"p","model":"opus","noTools":true,"cwd":"/x"}""", Llm.TeloDotazu("k", "p", "opus", bezNastroju: true, cwd: "/x").ToJsonString(), "dotaz na ClaudePool bez nástrojů a s vlastní pracovní složkou");
            Rovno("""{"name":"k","prompt":"p","model":"opus","tempDir":"/t"}""", Llm.TeloDotazu("k", "p", "opus", bezNastroju: false, cwd: null, tmp: "/t").ToJsonString(), "dotaz na ClaudePool s vlastní dočasnou složkou");
            Rovno<string?>(null, Misto.Posud(5L << 30, 20L << 30, 2, 10), "místa je dost");
            Rovno("pracovní prostor není připojený", Misto.Posud(null, 20L << 30, 2, 10), "nepřipojený prostor převod zastaví");
            Rovno("na systémovém disku zbývá 9 GB, práh 10 GB", Misto.Posud(5L << 30, 9L << 30, 2, 10), "plný systémový disk převod zastaví");
            Rovno("v pracovním prostoru zbývá 1 GB, práh 2 GB", Misto.Posud(1L << 30, 20L << 30, 2, 10), "plný prostor převod zastaví");
            var ok = Llm.ZClaudeJson("""{"type":"result","is_error":false,"result":"{\"flowbiz\": \"x\"}","session_id":"s"}""");
            Rovno("200|{\"flowbiz\": \"x\"}", $"{ok.Status}|{ok.Text}", "odpověď Claude Code");
            Rovno(500, Llm.ZClaudeJson("""{"type":"result","is_error":true,"result":"limit"}""").Status, "chyba Claude Code");
            Rovno(true, Llm.JeVypadek(new AggregateException(new HttpRequestException("x", new System.Net.Sockets.SocketException(61)))), "odmítnuté spojení je výpadek");
            Rovno(true, Llm.JeVypadek(new AggregateException(new HttpRequestException("x", new HttpIOException(HttpRequestError.ResponseEnded)))), "spojení ukončené uprostřed odpovědi je výpadek");
            Rovno(true, Llm.JeUkonceny("""{"error":"Process stdout closed"}"""), "proces modelu ukončený při vypínání je výpadek");
            Rovno(false, Llm.JeVypadek(new AggregateException(new TaskCanceledException())), "vypršení času není výpadek");
            Rovno(500, Llm.ZClaudeJson("nesmysl").Status, "nečitelný výstup");

            // Podvržený ClaudePool: /query vrací předané odpovědi, /alive předané stavy (poslední se opakuje).
            int Stav((int Kod, string Telo) dotaz, params int[] zivy)
            {
                using var http = new HttpClient(new PodvrzenyPool(dotaz, zivy));
                return Llm.Zeptej(http, "http://pool", "x", "dotaz", "opus").Status;
            }
            var rozestup = Llm.Rozestup;
            Llm.Rozestup = TimeSpan.FromMilliseconds(1);
            var zavreno = (500, """{"error":"Process stdout closed"}""");
            Rovno(Llm.Obnoveno, Stav(zavreno, 0, 503, 200), "dotaz přerušený restartem počká na nový ClaudePool");
            Rovno(Llm.Preruseno, Stav(zavreno, 200), "proces modelu skončil, ClaudePool běží dál");
            Rovno(Llm.Obnoveno, Stav((0, ""), 0, 200), "spadlé spojení počká na nový ClaudePool");
            Rovno(504, Stav((504, "timeout"), 200), "vypršení času se nebere jako výpadek");
            Rovno(500, Stav((500, "jiná chyba"), 200), "jiná chyba se nebere jako výpadek");
            Llm.Rozestup = rozestup;
            Rovno(true, Llm.Rozestup >= TimeSpan.FromSeconds(10), "vypínající se ClaudePool má čas skončit");

            var vypadky = new Llm.Preruseni();
            Rovno(true, Enumerable.Range(0, 10).All(_ => vypadky.Zopakovat(Llm.Obnoveno)), "několik restartů za sebou kus nezahodí");
            var ukonceni = new Llm.Preruseni();
            Seznam(["True", "True", "True", "False"], [.. Enumerable.Range(0, 4).Select(_ => ukonceni.Zopakovat(Llm.Preruseno).ToString())], "opakovaně končící proces modelu se vzdá po třech");
            Rovno(false, new Llm.Preruseni().Zopakovat(504), "vypršení času se neopakuje");
        });

        Bezpecne("Rozhovor a revize", () =>
        {
            static string Objekt(string f) => new System.Text.Json.Nodes.JsonObject { ["flowbiz"] = f, ["lean"] = "def x := 1" }.ToJsonString();
            static List<string> Brana(Formalizace.Vystup v) => v.Flowbiz.StartsWith("vadny") ? ["popis: vada"] : [];
            (Formalizace.Prevod P, PoolSeSezenimi Pool) Beh(string[] odpovedi, int[] zavritPred, Func<Formalizace.Vystup, List<string>?>? revize = null, int[]? zavritTesnePred = null, int[]? spadnout = null)
            {
                var pool = new PoolSeSezenimi(odpovedi, zavritTesnePred ?? [], spadnout ?? []);
                using var http = new HttpClient(pool);
                // Čekání na kvótu: ClaudePool mezitím zavře sezení, které nic nedělá.
                var rozhovor = new Rozhovor(http, "http://pool", "k", "ZADANI", "sonnet", () => { if (zavritPred.Contains(pool.Dotazy.Count + 1)) pool.Zavri(); });
                return (Formalizace.Preved(rozhovor, 4, Brana, revize), pool);
            }

            var (p1, zivy) = Beh([Objekt("vadny"), Objekt("ok")], []);
            Rovno("ok", p1.Prijaty?.Flowbiz, "oprava po bráně");
            Rovno(false, zivy.Dotazy[1].Contains("ZADANI"), "živé sezení dostane jen chyby brány");

            var (p2, zavreny) = Beh([Objekt("vadny"), Objekt("ok")], [2]);
            Rovno("ok", p2.Prijaty?.Flowbiz, "oprava po zavřeném sezení");
            Rovno("True|True|True", $"{zavreny.Dotazy[1].Contains("ZADANI")}|{zavreny.Dotazy[1].Contains("vadny")}|{zavreny.Dotazy[1].Contains("popis: vada")}", "po zavřeném sezení jde zadání, poslední převod i chyby brány");

            var (p3, tesne) = Beh([Objekt("vadny"), "nemám zadání", Objekt("ok")], [], zavritTesnePred: [2]);
            Rovno("ok|3", $"{p3.Prijaty?.Flowbiz}|{tesne.Dotazy.Count}", "sezení zavřené těsně před dotazem se pozná z odpovědi");
            Rovno(true, tesne.Dotazy[^1].Contains("ZADANI"), "dotaz do cizího sezení se zopakuje celý");

            var (_, limit) = Beh([Objekt("vadny"), "You've hit your 5-hour limit", Objekt("ok")], [3]);
            Rovno("True|False", $"{limit.Dotazy[2].Contains("vadny")}|{limit.Dotazy[2].Contains("5-hour")}", "posílá se poslední převod, ne odpověď bez převodu");

            var rozestup = Llm.Rozestup;
            Llm.Rozestup = TimeSpan.FromMilliseconds(1);
            var (p4, spadly) = Beh([Objekt("vadny"), Objekt("ok")], [], spadnout: [2]);
            Llm.Rozestup = rozestup;
            Rovno("ok|True|True", $"{p4.Prijaty?.Flowbiz}|{spadly.Dotazy[^1].Contains("ZADANI")}|{spadly.Dotazy[^1].Contains("popis: vada")}", "po restartu ClaudePoolu se pokračuje od posledního převodu");

            var (r1, sVytkou) = Beh([Objekt("prvni"), Objekt("opraveny")], [2], _ => ["par_1: chybí pravomocně"]);
            Rovno("opraveny|1", $"{r1.Prijaty?.Flowbiz}|{r1.Vytky?.Count}", "výtky revize se opraví");
            Rovno("True|True|True", $"{sVytkou.Dotazy[1].Contains("ZADANI")}|{sVytkou.Dotazy[1].Contains("prvni")}|{sVytkou.Dotazy[1].Contains("chybí pravomocně")}", "výtky po zavřeném sezení jdou se zadáním i převodem");
            var revizi = 0;
            var (r2, bezVytek) = Beh([Objekt("prvni")], [], _ => { revizi++; return []; });
            Rovno("prvni|1|1", $"{r2.Prijaty?.Flowbiz}|{bezVytek.Dotazy.Count}|{revizi}", "bez výtek platí první převod");
            var (r3, vadnaOprava) = Beh([Objekt("prvni"), Objekt("vadny 2"), Objekt("opraveny")], [], _ => { revizi++; return ["par_1: vada"]; });
            Rovno("opraveny|2", $"{r3.Prijaty?.Flowbiz}|{revizi}", "oprava jde znovu branou, ale podruhé se nereviduje");
            Rovno(true, vadnaOprava.Dotazy[2].Contains("par_1: vada"), "výtky platí i po vrácení bránou");
            Rovno(true, Beh([Objekt("prvni"), Objekt("vadny")], [], _ => ["x"]).P is { Prijaty: null, Chyby.Count: > 0 }, "převod s neopravenými výtkami se nepřijme");
            Rovno(true, Beh([Objekt("prvni")], [], _ => null).P is { Prijaty: null, Chyby.Count: 1 }, "bez vyjádření revize se převod nepřijme");
            Rovno(true, Beh([Objekt("prvni")], []).P is { Prijaty: not null, Vytky: null }, "bez revize jako dřív");

            Rovno("0", Formalizace.ParseVytky("[]")?.Count.ToString(), "převod bez výtek");
            Seznam(["par_1: a"], Formalizace.ParseVytky("Výtky:\n```json\n[\"par_1: a\"]\n```") ?? [], "výtky v bloku kódu");
            Rovno(true, Formalizace.ParseVytky("Nemůžu.") is null && Formalizace.ParseVytky("[\"a") is null, "nečitelná revize není souhlas");

            Rovno(("sonnet", "opus"), Formalizace.Modely(null, null, false), "výchozí je Sonnet s revizí Opusem");
            Rovno(("opus", (string?)null), Formalizace.Modely("opus", null, false), "FORMALIZACE_MODEL=opus vrátí samotný Opus");
            Rovno(("sonnet", (string?)null), Formalizace.Modely("sonnet", "0", false), "revize jde vypnout");
            Rovno(("opus", "opus"), Formalizace.Modely("opus", "opus", false), "Opus jde revidovat na přání");
            Rovno(("sonnet", (string?)null), Formalizace.Modely("sonnet", null, true), "dobrovolník převádí bez revize");
        });

        Bezpecne("Delegovani", () =>
        {
            var kus = new Formalizace.Kus(["par_1", "par_2"], ["par_1\t§ 1", "par_1-odst_1\t(1) aaaa", "par_2\t§ 2"]);
            Rovno(16, Delegovani.Otisk(kus).Length, "otisk vstupu má 16 znaků");
            Rovno(false, Delegovani.Otisk(kus) == Delegovani.Otisk(kus with { Radky = ["par_1\t§ 1", "par_1-odst_1\t(1) aaab", "par_2\t§ 2"] }), "jiný text, jiný otisk");

            Seznam([], Delegovani.StatickyFiltr("import Pravo.Spravni.Kroky\nnamespace A\n-- #eval x\ndef f := 1\nend A"), "čistý Lean projde");
            Seznam(["zakázaná konstrukce #eval", "zakázaná konstrukce IO", "zakázaná konstrukce macro", "nepovolený import Lean.Elab"],
                Delegovani.StatickyFiltr("import Lean.Elab\n#eval IO.println 1\nmacro \"x\" : term => `(1)"), "spuštění kódu při buildu a cizí import");
            Rovno(true, Delegovani.StatickyFiltr("theorem t : True := by sorry").Contains("zakázaná konstrukce sorry"), "sorry neprojde");

            var popis = "FLOW A ustanoveni..par1\n  Úřad rozhodne. actor..urad\n  IF x\n    FAIL\n  WAIT UNTIL y AT MOST 30 days\nFLOW B ustanoveni..par3\n  Krok.";
            Seznam(["par_2"], Delegovani.Nepokryte(kus, popis), "paragraf bez zmínky v popisu");
            var f = Delegovani.FaktaPopisu(popis);
            Rovno("30 days|urad|1|1|1", $"{string.Join(",", f["par1"].Lhuty)}|{string.Join(",", f["par1"].Akteri)}|{f["par1"].Podminek}|{f["par1"].Selhani}|{f["par1"].Cekani}", "fakta paragrafu s děděním ustanovení");
            var g = Delegovani.FaktaPopisu("FLOW A ustanoveni..par1\n  Úřad rozhodne. actor..urad\n  IF x\n    FAIL\n  WAIT UNTIL y AT MOST 15 days");
            var s = Delegovani.Porovnej(["par_1", "par_2"], f, g);
            Rovno("par1:True,False,True,True|par2:False", $"{s[0].Paragraf}:{s[0].Pokryti},{s[0].Lhuty},{s[0].Akteri},{s[0].Vetveni}|{s[1].Paragraf}:{s[1].Pokryti}", "jiná lhůta a chybějící paragraf");
        });

        Bezpecne("Kostra", () =>
        {
            var s = Slovnik.Z(System.Text.Json.Nodes.JsonNode.Parse("""
                { "osy": {
                    "kdo": { "organ": null, "urad": "organ", "soud": "organ", "osoba": null, "ucastnik": "osoba" },
                    "ukon": { "dorucit": null, "dorucit-fikci": "dorucit", "podat": null, "byt": null, "zaniknout": "byt" },
                    "predmet": { "pisemnost": null, "rozhodnuti": "pisemnost", "lhuta": null },
                    "modalita": { "musi": null, "smi": null, "nesmi": null, "plati": null, "neplati": null },
                    "zpusob": { "pisemne": null } },
                  "popisy": { "ukon": { "podat": "podání úřadu" } } }
                """)!);
            Rovno(true, s.VPromptu().Contains("- podat: podání úřadu"), "vysvětlení atomu je v zadání");

            var popis = """
                // Komentář kostru nemá.
                FLOW Doručení ustanoveni..par24 kdo..urad
                  STARTS WHEN vydá rozhodnutí.
                  Úřad doručí rozhodnutí. ustanoveni..par24-odst1 modalita..musi ukon..dorucit predmet..rozhodnuti komu..ucastnik cas..do-15-dnu
                  IF adresát není doma
                    WAIT UNTIL si ji vyzvedne AT MOST 10 days ustanoveni..par24-odst2 kdo..ucastnik modalita..smi ukon..novy-vyzvednout predmet..pisemnost
                    FAIL
                  Lhůta končí dnem doručení. ustanoveni..par24-odst2-pisma modalita..plati ukon..zaniknout predmet..lhuta cas..po-1-dnu
                """;
            Seznam([], Kostra.Kontrola(popis, s), "úplná kostra projde, kdo se dědí z bloku jen tam, kde někdo něco dělá");
            Seznam(["par24-odst1|kdo..urad", "par24-odst2|kdo..ucastnik", "par24-odst2-pisma|kdo.."], Kostra.Vety(popis).Select(v => $"{v.Ustanoveni}|kdo..{v["kdo"]}"), "věty kostry s ustanovením a aktérem");
            Seznam(["ukon..vyzvednout"], Kostra.Navrhy(popis), "návrhy na doplnění slovníku");

            const string Zacatek = "FLOW A ustanoveni..par1\n  ";
            List<string> K(string radek) => Kostra.Kontrola(Zacatek + radek + " ustanoveni..par1", s);
            Seznam(["2: řádek s kostrou nemá vlastní ustanoveni.."], Kostra.Kontrola(Zacatek + "Doručí. kdo..urad modalita..musi ukon..dorucit predmet..pisemnost", s), "řádek bez vlastního ustanovení");
            Rovno(1, K("Lhůta končí. kdo..urad modalita..plati ukon..zaniknout predmet..lhuta").Count, "věta, která jen něco určuje, nemá aktéra");
            Rovno(1, K("Lhůta končí. modalita..neplati ukon..dorucit predmet..lhuta").Count, "k neplati patří jen úkon ze skupiny byt");
            Rovno(1, K("Úřad zanikne. kdo..urad modalita..musi ukon..zaniknout predmet..lhuta").Count, "úkon ze skupiny byt nemůže být povinnost");
            Seznam(["2: řádek nemá kdo.., modalita.., ukon.., predmet.."], K("Úřad doručí."), "řádek bez kostry");
            Seznam(["2: řádek nemá kdo.."], K("Doručí se. modalita..musi ukon..dorucit predmet..pisemnost"), "řádek bez aktéra");
            Rovno(1, K("Doručí. kdo..spravniOrgan modalita..musi ukon..dorucit predmet..pisemnost").Count, "atom mimo slovník");
            Rovno(1, K("Doručí. kdo..urad modalita..novy-muze ukon..dorucit predmet..pisemnost").Count, "modalita je uzavřená, návrh nejde");
            Rovno(1, K("Doručí. kdo..urad modalita..musi ukon..dorucit predmet..pisemnost cas..patnact-dnu").Count, "čas mimo pevný tvar");
            foreach (var c in new[] { "do-15-dnu", "nejmene-3-mesicu", "pred-5-pracovnich-dnu", "bezodkladne" }) Rovno(true, Kostra.PlatnyCas(c), "tvar času " + c);
            foreach (var c in new[] { "15-dnu", "do-dnu", "do-15-dni" }) Rovno(false, Kostra.PlatnyCas(c), "neplatný tvar času " + c);

            var stejna = Kostra.Porovnej(popis, popis, s);
            Rovno((3, 3, 1.0), (stejna.VetA, stejna.Cele, stejna.CelePodil), "převod se shoduje sám se sebou");
            string V(string telo) => Zacatek + telo;
            var a = V("Doručí. ustanoveni..par1-odst1 kdo..urad modalita..musi ukon..dorucit predmet..rozhodnuti\n  Podá. ustanoveni..par1-odst2 kdo..ucastnik modalita..smi ukon..podat predmet..pisemnost");
            var b = V("Podá. ustanoveni..par1-odst2 kdo..ucastnik modalita..smi ukon..podat predmet..pisemnost\n  Doručí. ustanoveni..par1-odst1 kdo..soud modalita..musi ukon..dorucit-fikci predmet..rozhodnuti");
            var ab = Kostra.Porovnej(a, b, s);
            Rovno((2, 1, 2), (ab.Paru, ab.Cele, ab.CeleKoren), "pořadí vět nevadí, jiný atom pod stejným kořenem se počítá jen na kořeni");
            Rovno((1, 2, 2), ab.Osy["kdo"], "shoda osy kdo");
            Rovno(0, Kostra.Porovnej(a, V("Jiné. ustanoveni..par1-odst1 kdo..ucastnik modalita..smi ukon..podat predmet..lhuta"), s).Paru, "věty bez společné osy se nepárují");
            Rovno(0, Kostra.Porovnej(a, a.Replace("-odst1", "-odst3").Replace("-odst2", "-odst4"), s).Paru, "věty z různých odstavců se nepárují");
            Rovno(2, Kostra.Porovnej(a, a.Replace("-odst1", "-odst3").Replace("-odst2", "-odst4"), s, poOdstavcich: false).Paru, "po paragrafech se párují");

            var vx = Kostra.Vety(V("Doručí do 15 dnů. kdo..urad modalita..musi ukon..dorucit predmet..rozhodnuti cas..do-15-dnu"))[0];
            var vy = Kostra.Vety(V("Doručí do 30 dnů. kdo..organ modalita..musi ukon..dorucit predmet..pisemnost cas..do-30-dnu"))[0];
            var vz = Kostra.Vety(V("Nesmí doručit. kdo..urad modalita..nesmi ukon..dorucit predmet..rozhodnuti"))[0];
            var vo = Kostra.Vety(V("Doručí. kdo..osoba modalita..musi ukon..dorucit predmet..rozhodnuti"))[0];
            var dv = Kostra.Dvojicky([("A", vx), ("B", vy), ("C", vz), ("D", vo), ("A", vz)], s);
            Seznam(["AC modalita 3", "CA  3", "AB čas 1", "BC modalita 1", "BA modalita 1"], dv.Select(d => $"{d.ZakonA}{d.ZakonB} {d.Duvod} {d.Skore}"), "dvojice s příbuzným aktérem, úkonem a předmětem, jen z různých zákonů");
            var vp = Kostra.Vety(V("Zanikne po třech měsících. modalita..plati ukon..zaniknout predmet..lhuta cas..po-3-mesicu\n  Nezanikne. modalita..neplati ukon..byt predmet..lhuta"));
            Seznam(["modalita"], Kostra.Dvojicky([("A", vp[0]), ("B", vp[1]), ("C", vx)], s).Select(d => d.Duvod), "platí proti neplatí, s povinností se určující věta nepáruje");

            var predpis = new Formalizace.PredpisFormalizace("1-2000", "1/2000 Sb.", "Zkušební", "Zk", new HashSet<string>());
            var kus = new Formalizace.Kus(["par_1"], ["par_1\tText."]);
            Rovno(true, Formalizace.Prompt(predpis, "Pravo.Zk.Kus01", kus, "", "", "", s).Contains("VĚTNÁ KOSTRA"), "zadání s kostrou");
            Rovno(false, Formalizace.Prompt(predpis, "Pravo.Zk.Kus01", kus, "", "", "").Contains("VĚTNÁ KOSTRA"), "zadání bez kostry");
            Rovno(12, Kostra.Otisk(s).Length, "verze pravidel kostry");
        });

        Bezpecne("Rozpor", () =>
        {
            var a = new Rozpor.Strana("1/2000 Sb.", "Pravo.A.Kus01", "", ["par_1\tA"], "§ 1");
            var b = new Rozpor.Strana("2/2000 Sb.", "Pravo.B.Kus02", "", ["par_2\tB"], "§ 2");
            const string Lean = "import Pravo.A.Kus01\nimport Pravo.B.Kus02\nnamespace M\ntheorem rozpor_lhuta : Pravo.A.Kus01.Kroky.f 1 = 15 ∧ Pravo.B.Kus02.Kroky.g 1 = 30 := by decide +kernel\nend M";
            Seznam([], Rozpor.Kontrola(new("rozpor", "", Lean, ""), a, b), "most, který volá pravidla obou zákonů");
            Rovno(1, Rozpor.Kontrola(new("rozpor", "", Lean.Replace("Pravo.B.Kus02.Kroky.g 1", "30"), ""), a, b).Count, "most, který pravidlo druhého zákona nahradil číslem");
            Rovno(1, Rozpor.Kontrola(new("soulad", "", Lean.Replace("theorem", "def"), ""), a, b).Count, "most bez věty");
            Rovno(1, Rozpor.Kontrola(new("rozpor", "", Lean.Replace("by decide +kernel", "by sorry"), ""), a, b).Count, "most se sorry");
            Rovno(1, Rozpor.Kontrola(new("nejde_zapsat", "", "", "nic"), a, b).Count, "nejde_zapsat musí říct, co chybí");
            Seznam([], Rozpor.Kontrola(new("nesouvisi", "", "", ""), a, b), "nesouvisející dvojice most nepotřebuje");
            Rovno("soulad", Rozpor.Parse("Tady: {\"verdikt\": \"soulad\", \"lean\": \"x\"}")?.Verdikt, "verdikt z odpovědi");
            Rovno<Rozpor.Most?>(null, Rozpor.Parse("{\"verdikt\": \"asi\"}"), "neznámý verdikt");
        });

        Bezpecne("Slovnik", () =>
        {
            var s = Slovnik.Z(System.Text.Json.Nodes.JsonNode.Parse("""
                { "osy": {
                    "kdo": { "organ-verejne-moci": null, "spravni-organ": "organ-verejne-moci", "urad-prace": "spravni-organ", "osoba": null, "ucastnik": "osoba" },
                    "ukon": { "dorucit": null, "dorucit-fikci": "dorucit", "podat": null, "podat-odvolani": "podat" },
                    "predmet": { "pisemnost": null, "rozhodnuti": "pisemnost" },
                    "modalita": { "musi": null, "smi": null, "nesmi": null } } }
                """)!);
            Rovno(2, s.Hloubka("kdo", "urad-prace"), "hloubka atomu ve stromu");
            Rovno("spravni-organ", s.Na("kdo", "urad-prace", 1), "předek na úrovni 1");
            Rovno("organ-verejne-moci", s.Na("kdo", "urad-prace", 0), "kořen");
            Rovno("ucastnik", s.Na("kdo", "ucastnik", 5), "mělčí atom zůstává sám sebou");
            Rovno(true, s.Zna("ukon", "dorucit-fikci"), "známý atom");
            Rovno(false, s.Zna("ukon", "dorucit-postou"), "neznámý atom");
            Seznam(["ukon..dorucit-postou"], s.Nezname("Písemnost se doručí. ukon..dorucit-postou predmet..pisemnost actor..urad"), "neznámé značky slovníku v řádku, actor.. se nekontroluje");
            Rovno(s.Otisk, Slovnik.Z(System.Text.Json.Nodes.JsonNode.Parse(s.Json())!).Otisk, "otisk slovníku nezávisí na zápisu");

            var popis = """
                FLOW Doručení ustanoveni..par24 actor..urad
                  IF adresát nepřevezme ustanoveni..par24-odst1
                    WAIT UNTIL si ji vyzvedne AT MOST 10 days ukon..dorucit-fikci predmet..pisemnost modalita..musi
                  Úřad doručí rozhodnutí. ukon..dorucit predmet..rozhodnuti kdo..spravni-organ
                FLOW Odvolání ustanoveni..par83 actor..ucastnik
                  WAIT UNTIL podá odvolání AT MOST 15 days ukon..podat-odvolani predmet..rozhodnuti modalita..smi
                  Řádek bez úkonu se do obarvení nedostane.
                """;
            var sit = Obarveni.Situace("500/2004 Sb.", popis);
            Seznam(["par24-odst1|urad|dorucit-fikci|pisemnost|musi|10 days", "par24|spravni-organ|dorucit|rozhodnuti||", "par83|ucastnik|podat-odvolani|rozhodnuti|smi|15 days"],
                sit.Select(x => $"{x.Ustanoveni}|{x.Kdo}|{x.Ukon}|{x.Predmet}|{x.Modalita}|{x.Lhuta}"), "situace z řádků s úkonem, ustanovení a aktér se dědí z bloku, kdo.. má přednost před actor..");
            Rovno("par24", Obarveni.Paragraf("par24-odst1-pisma"), "paragraf z hodnoty ustanovení");

            Situace S(string predpis, string ust, string kdo, string ukon, string pred, string? mod, string? lh) => new(predpis, ust, kdo, ukon, pred, mod, lh);
            var vse = new List<Situace>
            {
                S("500/2004 Sb.", "par24", "spravni-organ", "dorucit-fikci", "pisemnost", "musi", "10 days"),
                S("151/2025 Sb.", "par30", "urad-prace", "dorucit", "pisemnost", "musi", "15 days"),
                S("151/2025 Sb.", "par31", "urad-prace", "dorucit", "pisemnost", "musi", "15 days"),
                S("500/2004 Sb.", "par24-odst2", "spravni-organ", "dorucit", "pisemnost", "smi", null),
                S("500/2004 Sb.", "par83", "ucastnik", "podat-odvolani", "rozhodnuti", "smi", "15 days"),
            };
            var k1 = Obarveni.Kandidati(vse, s, 0);
            Rovno(5, k1.VeSkupinach, "dvojice se stejným kdo, úkonem a předmětem na úrovni kořenů (bez dvojic uvnitř jednoho paragrafu)");
            Seznam(["500/2004 Sb. par24 × 151/2025 Sb. par30", "500/2004 Sb. par24 × 151/2025 Sb. par31", "151/2025 Sb. par30 × 500/2004 Sb. par24-odst2", "151/2025 Sb. par31 × 500/2004 Sb. par24-odst2"],
                k1.PoSitu.Select(d => $"{d.A.Predpis} {d.A.Ustanoveni} × {d.B.Predpis} {d.B.Ustanoveni}"), "síto pustí jen dvojice s jinou modalitou nebo lhůtou");
            Rovno(3, Obarveni.Kandidati(vse, s, 1).VeSkupinach, "na úrovni 1 se doručení fikcí s doručením nepotká");
            Rovno(1, Obarveni.Kandidati(vse, s, 2).VeSkupinach, "na úrovni 2 zůstane jen dvojice úřadu práce");

            const string SKostrou = "FLOW A ustanoveni..par1 kdo..organ-prvniho-stupne\n  Doručí. ustanoveni..par1 kdo..organ modalita..musi ukon..dorucit predmet..pisemnost komu..osoba cas..do-15-dnu step..doruci";
            const string BezKostry = "FLOW A ustanoveni..par1\n  Doručí. ustanoveni..par1 komu..osoba cas..do-15-dnu step..doruci";
            Rovno(BezKostry, Obarveni.Podklad(SKostrou), "podklad obarvení je bez značek větné kostry");
            Rovno(true, Obarveni.JenPridaneZnacky(Obarveni.Podklad(SKostrou), Obarveni.Podklad(SKostrou) + " ukon..dorucit predmet..rozhodnuti"), "obarvení kusu s kostrou projde kontrolou");
            Rovno("FLOW A actor..urad\n  Krok.", Obarveni.Podklad("FLOW A actor..urad\n  Krok."), "kus bez kostry se nemění");
            Rovno(true, Obarveni.JenPridaneZnacky("FLOW A ustanoveni..par1\n  Krok.", "FLOW A ustanoveni..par1\n  Krok. ukon..dorucit predmet..pisemnost  "), "obarvení jen přidalo značky slovníku");
            Rovno(false, Obarveni.JenPridaneZnacky("FLOW A ustanoveni..par1\n  Krok.", "FLOW A ustanoveni..par1\n  Jiný krok. ukon..dorucit"), "obarvení změnilo text");
            Rovno(false, Obarveni.JenPridaneZnacky("FLOW A ustanoveni..par1\n  Krok.", "FLOW A ustanoveni..par2\n  Krok."), "obarvení změnilo jinou značku");
            Rovno(false, Obarveni.JenPridaneZnacky("FLOW A\n  Krok.", "FLOW A\n  Krok.\n  Navíc. ukon..dorucit"), "obarvení přidalo řádek");

            var zname = new List<(string, string)> { ("500/2004 Sb. par24", "151/2025 Sb. par30"), ("500/2004 Sb. par83", "151/2025 Sb. par99") };
            Rovno((1, 2), Obarveni.Zachyt(k1.VeSkupine, zname), "záchyt známých dvojic mezi kandidáty bez ohledu na pořadí");

            Rovno("FLOW A\n  Krok. ukon..dorucit", Obarveni.ZOdpovedi("Tady je:\n```flowbiz\nFLOW A\n  Krok. ukon..dorucit\n```\nHotovo."), "popis z bloku kódu v odpovědi");
            Rovno<string?>(null, Obarveni.ZOdpovedi("Nevím."), "odpověď bez bloku kódu");
            var vSlovniku = s.VPromptu();
            Rovno(true, vSlovniku.Contains("- dorucit-fikci (pod dorucit)") && vSlovniku.Contains("## ukon"), "slovník v promptu ukazuje stromovou vazbu");
            Rovno(("par24", "par30"), Obarveni.ZnamaDvojice("par_24-odst_1", "par_30"), "kotvy e-Sbírky na paragrafy známé dvojice");

            var shody = Obarveni.PorovnejObarveni(
                "FLOW A ustanoveni..par1\n  Krok. ukon..dorucit predmet..pisemnost modalita..musi\n  Druhý. ukon..dorucit",
                "FLOW A ustanoveni..par1\n  Krok. ukon..dorucit-fikci predmet..pisemnost modalita..smi\n  Druhý.", s);
            Seznam(["kdo 0/0/0/0/0", "ukon 0/1/0/1/0", "predmet 1/1/0/0/0", "modalita 0/0/1/0/0"],
                shody.Select(x => $"{x.Osa} {x.Presne}/{x.Koren}/{x.Jine}/{x.JenA}/{x.JenB}"), "shoda obarvení po řádcích: přesně, na kořeni, jinak, jen v prvním, jen ve druhém");
            var cisla = Obarveni.Ocislovane("FLOW A\n  Krok.\n  Druhý.");
            Rovno("1: FLOW A\n2:   Krok.\n3:   Druhý.", cisla, "řádky popisu očíslované pro řádkový formát");
            var pridano = Obarveni.PouzijZnacky("FLOW A\n  Krok.\n  Druhý.", """Tady: {"2": "ukon..dorucit predmet..pisemnost", "3": "ukon..zverejnit rm -rf", "9": "ukon..x"}""");
            Rovno("FLOW A\n  Krok. ukon..dorucit predmet..pisemnost\n  Druhý. ukon..zverejnit", pridano, "značky z řádkového formátu se připíšou, jiné než značky slovníku a neexistující řádky se zahodí");
            Rovno(true, Obarveni.JenPridaneZnacky("FLOW A\n  Krok.\n  Druhý.", pridano!), "řádkový formát nemůže změnit text");
            Rovno<string?>(null, Obarveni.PouzijZnacky("FLOW A", "Nevím."), "odpověď bez JSON");
            Rovno(0, Obarveni.PorovnejObarveni("FLOW A\n  Krok. ukon..dorucit", "FLOW A\n  Krok.\n  Navíc. ukon..dorucit", s).Sum(x => x.Presne + x.JenA + x.JenB), "různý počet řádků se neporovnává");
        });

        Bezpecne("Embeddingy", () =>
        {
            var seskupene = Embeddingy.Seskup([("par_1", "Tento zákon upravuje"), ("par_1-odst_2", "postup orgánů."), ("par_2", "Správní orgán"), ("cl_3", "Článek"), ("cl_3-odst_1", "tři.")], 1000);
            Seznam(["par_1:Tento zákon upravuje postup orgánů.", "par_2:Správní orgán", "cl_3:Článek tři."], seskupene.Select(x => $"{x.Paragraf}:{x.Text}"), "řádky se seskupí po paragrafech a článcích v pořadí");
            Rovno("abcde", Embeddingy.Seskup([("par_1", "abcdefgh")], 5)[0].Text, "dlouhý text se zkrátí");

            var v = Embeddingy.ZOllamy("""{"model":"bge-m3","embeddings":[[3,4],[0,2]]}""");
            Rovno("0.6,0.8|0,1", string.Join("|", v.Select(x => string.Join(",", x.Select(c => c.ToString(System.Globalization.CultureInfo.InvariantCulture))))), "vektory z Ollamy se znormují");

            float[][] body = [[1, 0], [0.99f, 0.141f], [0, 1], [0.98f, 0.199f]];
            int[] predpis = [0, 0, 1, 1];
            var dvojice = Embeddingy.Blizke(body, predpis, k: 1, prah: 0.5f);
            Seznam(["0-3", "1-3"], dvojice.Select(d => $"{d.A}-{d.B}"), "nejbližší soused z jiného předpisu, dvojice uvnitř předpisu se nepočítají");
            Rovno(0, Embeddingy.Blizke(body, predpis, k: 1, prah: 0.999f).Count, "práh odřízne vzdálené dvojice");
            Rovno("par24", Embeddingy.KratkyParagraf("par_24"), "kotva e-Sbírky na tvar indexu");
            Rovno<string?>("500/2004 Sb.", Embeddingy.CitaceZIri("esel-esb:eli/cz/sb/2004/500/2026-01-01/dokument/norma/par_24/odst_1"), "citace z IRI fragmentu");
            Rovno<string?>(null, Embeddingy.CitaceZIri("esel-esb:eli/cz/ms/2023/10/2023-03-01/dokument"), "jiná sbírka než Sb. se nepočítá");
            var odkazy = new List<(string, string)> { ("500/2004 Sb. par24", "151/2025 Sb. par30"), ("1/1993 Sb. cl3", "2/1993 Sb. cl1") };
            var nalezene = new List<(string, string)> { ("151/2025 Sb. par30", "500/2004 Sb. par24"), ("89/2012 Sb. par1", "40/2009 Sb. par1") };
            Rovno((1, 2), Embeddingy.Zachyt(nalezene, odkazy), "záchyt odkazovaných dvojic bez ohledu na pořadí");
            var verdikty = Embeddingy.Verdikty("Výsledek:\n```json\n[{\"id\":3,\"verdikt\":\"situace\"},{\"id\":7,\"verdikt\":\"formalni\"},{\"id\":9,\"verdikt\":\"blbost\"}]\n```");
            Seznam(["3:situace", "7:formalni"], verdikty.Select(kv => $"{kv.Key}:{kv.Value}"), "verdikty z odpovědi, neznámý verdikt se zahodí");
            Rovno(string.Join(",", Embeddingy.Vzorek([1, 2, 3, 4, 5], 2, 7)), string.Join(",", Embeddingy.Vzorek([1, 2, 3, 4, 5], 2, 7)), "vzorek je pevný pro dané semínko");
            Rovno(2, Embeddingy.Vzorek([1, 2, 3, 4, 5], 2, 7).Distinct().Count(), "vzorek má n různých prvků");
            Rovno(5, Embeddingy.Vzorek([1, 2, 3, 4, 5], 9, 7).Count, "vzorek větší než seznam vrátí celý seznam");
        });

        Bezpecne("Brzda", () =>
        {
            var den = new DateTimeOffset(2026, 12, 18, 12, 2, 0, TimeSpan.FromHours(1));
            var noc = new DateTimeOffset(2026, 12, 18, 2, 0, 0, TimeSpan.FromHours(1));
            var obnova5h = den.AddMinutes(78).ToUnixTimeSeconds();
            var obnovaTyden = den.AddDays(6).ToUnixTimeSeconds();
            System.Text.Json.Nodes.JsonNode Limity(double pet, long petDo, double tyden, long tydenDo) => System.Text.Json.Nodes.JsonNode.Parse(
                $$$"""{"utilization":0,"resetsAt":0,"hasData":true,"fiveHour":{"utilization":{{{pet.ToString(System.Globalization.CultureInfo.InvariantCulture)}}},"resetsAt":{{{petDo}}},"status":"allowed"},"sevenDay":{"utilization":{{{tyden.ToString(System.Globalization.CultureInfo.InvariantCulture)}}},"resetsAt":{{{tydenDo}}},"status":"allowed"}}""")!;
            var v = Brzda.Posud(Limity(0.9, obnova5h, 0.15, obnovaTyden), den, 0.8, 0.95, 0.8);
            Rovno(true, v.Cekat, "přes den 5h okno nad 80 % brzdí");
            Rovno(obnova5h, v.Do.ToUnixTimeSeconds(), "čeká do obnovení 5h okna");
            Rovno(false, Brzda.Posud(Limity(0.79, obnova5h, 0.15, obnovaTyden), den, 0.8, 0.95, 0.8).Cekat, "pod prahem se nebrzdí");
            Rovno(false, Brzda.Posud(Limity(0.9, noc.AddHours(1).ToUnixTimeSeconds(), 0.15, obnovaTyden), noc, 0.8, 0.95, 0.8).Cekat, "v noci smí 5h okno do 95 %");
            Rovno(true, Brzda.Posud(Limity(0.96, noc.AddHours(1).ToUnixTimeSeconds(), 0.15, obnovaTyden), noc, 0.8, 0.95, 0.8).Cekat, "v noci nad 95 % brzdí");
            var tyden = Brzda.Posud(Limity(0.9, obnova5h, 0.85, obnovaTyden), den, 0.8, 0.95, 0.8);
            Rovno(obnovaTyden, tyden.Do.ToUnixTimeSeconds(), "plný týden čeká do obnovení týdne, ne jen 5h okna");
            Rovno(true, Brzda.Posud(Limity(0.1, obnova5h, 0.85, obnovaTyden), noc, 0.8, 0.95, 0.8).Cekat, "týden nad 80 % brzdí i v noci");
            Rovno(false, Brzda.Posud(Limity(0.99, den.AddMinutes(-1).ToUnixTimeSeconds(), 0.15, obnovaTyden), den, 0.8, 0.95, 0.8).Cekat, "okno po obnovení už nebrzdí");
            System.Text.Json.Nodes.JsonNode Json(string s) => System.Text.Json.Nodes.JsonNode.Parse(s)!;
            var neznamy = Brzda.Posud(Json("""{"utilization":0,"resetsAt":0,"hasData":false,"fiveHour":null,"sevenDay":null}"""), den, 0.8, 0.95, 0.8);
            Rovno((true, true), (neznamy.Cekat, neznamy.Neznamy), "ClaudePool, který limit nezná, převod zastaví");
            Rovno(true, neznamy.Do > den, "neznámý limit se zkouší znovu později");
            Rovno(true, Brzda.Posud(null, den, 0.8, 0.95, 0.8) is { Cekat: true, Neznamy: true }, "nedostupný ClaudePool převod zastaví");
            Rovno(true, Brzda.Posud(Json("""{"utilization":0,"resetsAt":0,"hasData":true,"fiveHour":null,"sevenDay":null}"""), den, 0.8, 0.95, 0.8).Neznamy, "hlášení bez čísel je neznámý limit");
            Rovno(false, Brzda.Posud(Limity(0, obnova5h, 0, obnovaTyden), den, 0.8, 0.95, 0.8).Cekat, "okna na nule jsou známý limit");
            var souhrn = Brzda.Posud(Json($$$"""{"utilization":0.85,"resetsAt":{{{obnovaTyden}}},"hasData":true,"fiveHour":null,"sevenDay":null}"""), den, 0.8, 0.95, 0.8);
            Rovno((true, false), (souhrn.Cekat, souhrn.Neznamy), "bez oken brzdí souhrnný údaj");
            Rovno("čeká, ClaudePool nehlásí stav limitu Claude", Brzda.Text(neznamy), "text neznámého limitu, nezačíná jako čekání na kvótu, takže ho hlídání stání po třech hodinách nahlásí");
            Rovno("Správní řád: čeká, ClaudePool nehlásí stav limitu Claude", Live.Prave(Brzda.Text(neznamy), "Správní řád"), "neznámý limit je vidět na živé stránce");
            System.Text.Json.Nodes.JsonNode JenTyden(double tyden) => System.Text.Json.Nodes.JsonNode.Parse(
                $$$"""{"utilization":{{{tyden.ToString(System.Globalization.CultureInfo.InvariantCulture)}}},"resetsAt":{{{obnovaTyden}}},"hasData":true,"fiveHour":null,"sevenDay":{"utilization":{{{tyden.ToString(System.Globalization.CultureInfo.InvariantCulture)}}},"resetsAt":{{{obnovaTyden}}},"status":"allowed"}}""")!;
            Rovno(false, Brzda.Posud(JenTyden(0.94), den, 0.8, 0.8, 0.95).Cekat, "chybějící 5h okno převod pod týdenním stropem nezablokuje");
            Rovno(obnovaTyden, Brzda.Posud(JenTyden(0.95), den, 0.8, 0.8, 0.95) is { Cekat: true } plny ? plny.Do.ToUnixTimeSeconds() : 0, "bez 5h okna dál platí týdenní strop 95 %");
            Rovno(true, Brzda.JeDen(den.AddHours(-5)), "7:02 je den");
            Rovno(false, Brzda.JeDen(den.AddHours(11)), "23:02 je noc");
            Rovno(true, Brzda.Text(v).StartsWith("čeká na obnovení kvóty Claude do "), "text stavu");
            Rovno("Správní řád: čeká na obnovení kvóty Claude do 18. 12. 13:20 (okno 5 h 90 %, práh 80 %)",
                Live.Prave("čeká na obnovení kvóty Claude do 18. 12. 13:20 (okno 5 h 90 %, práh 80 %)", "Správní řád"), "čekání na kvótu je vidět na živé stránce");
        });

        Bezpecne("Brzda bez údaje o limitu", () =>
        {
            using var http = new HttpClient();
            using (var pool = new FalesnyPool { ZnamyPoDotazu = 1 })
            {
                Rovno(false, Brzda.Pockej(http, pool.Url, null, TimeSpan.FromMilliseconds(50)), "po restartu ClaudePoolu stačí jeden malý dotaz a převod pokračuje bez čekání");
                Rovno(1, pool.Dotazu, "na limit se ptá jedním dotazem");
                Rovno(false, Brzda.Pockej(http, pool.Url, null, TimeSpan.FromMilliseconds(50)), "známý limit pod prahem nebrzdí");
                Rovno(1, pool.Dotazu, "se známým limitem se zkušební dotaz neposílá");
            }
            using (var pool = new FalesnyPool { ZnamyPoDotazu = 3 })
            {
                var hlaseni = new List<string>();
                Rovno(true, Brzda.Pockej(http, pool.Url, hlaseni.Add, TimeSpan.FromMilliseconds(50)), "dokud se limit nedozví, převod čeká a pak se sám rozjede");
                Rovno(3, pool.Dotazu, "limit se zkouší zjistit opakovaně");
                Seznam(["čeká, ClaudePool nehlásí stav limitu Claude"], hlaseni, "čekání se hlásí jednou");
            }
            using (var pool = new FalesnyPool { ZnamyPoDotazu = 1, Zije = false })
            {
                var ozije = Task.Run(() => { Thread.Sleep(400); pool.Zije = true; });
                Rovno(true, Brzda.Pockej(http, pool.Url, null, TimeSpan.FromMilliseconds(50)), "na nedostupný ClaudePool se čeká");
                ozije.Wait();
                Rovno(1, pool.Dotazu, "nedostupnému ClaudePoolu se zkušební dotaz neposílá");
            }
        });

        Bezpecne("Přednost vývoje", () =>
        {
            var slozka = Path.Combine(Path.GetTempPath(), "pravo-prednost-" + Guid.NewGuid().ToString("N"));
            var puvodni = (Environment.GetEnvironmentVariable("BRZDA_PREDNOST"), Environment.GetEnvironmentVariable("PRAVO_PREDNOST"));
            try
            {
                Environment.SetEnvironmentVariable("BRZDA_PREDNOST", slozka);
                Environment.SetEnvironmentVariable("PRAVO_PREDNOST", null);
                var ted = DateTimeOffset.Now;
                Rovno<DateTimeOffset?>(null, Prednost.Do(slozka, ted), "bez přihlášené vývojové úlohy se neustupuje");
                Prednost.Prihlas(slozka);
                Rovno(true, Prednost.Do(slozka, ted) > ted, "živá vývojová úloha má přednost");
                Rovno<DateTimeOffset?>(null, Prednost.Do(slozka, ted + Prednost.Nejdele + TimeSpan.FromMinutes(1)), "přednost po dvou hodinách vyprší");
                File.WriteAllText(Path.Combine(slozka, "999999"), "");
                Prednost.Odhlas(slozka);
                Rovno<DateTimeOffset?>(null, Prednost.Do(slozka, ted), "úloha, jejíž proces už neběží, přednost nemá");

                using var http = new HttpClient();
                using var pool = new FalesnyPool();
                var adresa = pool.Url;
                Prednost.Prihlas(slozka);
                var hlaseni = new List<string>();
                var uvolni = Task.Run(() => { Thread.Sleep(700); Prednost.Odhlas(slozka); });
                Rovno(true, Brzda.Pockej(http, adresa, hlaseni.Add, TimeSpan.FromMilliseconds(100)), "ostrý převod vývojové úloze ustoupí a po ní pokračuje");
                uvolni.Wait();
                Rovno(true, hlaseni.Count == 1 && hlaseni[0].StartsWith("ustupuje vývojové úloze"), "ustoupení je vidět v průběhu a hlásí se jednou");

                Environment.SetEnvironmentVariable("PRAVO_PREDNOST", "1");
                Rovno(false, Brzda.Pockej(http, adresa, null, TimeSpan.FromMilliseconds(100)), "vývojová úloha sama sobě neustupuje");
                Rovno(true, Prednost.Do(slozka, DateTimeOffset.Now) is not null, "vývojová úloha se při dotazu sama přihlásí");
            }
            finally
            {
                Environment.SetEnvironmentVariable("BRZDA_PREDNOST", puvodni.Item1);
                Environment.SetEnvironmentVariable("PRAVO_PREDNOST", puvodni.Item2);
                if (Directory.Exists(slozka)) Directory.Delete(slozka, true);
            }
            Rovno("Správní řád: ustupuje vývojové úloze, nejdéle do 12:00", Live.Prave("ustupuje vývojové úloze, nejdéle do 12:00", "Správní řád"), "ustoupení je vidět na živé stránce");
        });

        Bezpecne("Fronta převodu", () =>
        {
            System.Text.Json.Nodes.JsonArray Pole(string j) => System.Text.Json.Nodes.JsonNode.Parse(j)!.AsArray();
            var predpisy = Pole("""[{"predpis":"48/1997 Sb.","formalizovat":true,"formalizace_do":"2026-12-18"},{"predpis":"1/2020 Sb.","formalizovat":true},{"predpis":"2/2020 Sb.","formalizovat":true,"odlozeno":"2026-12-19"},{"predpis":"3/2020 Sb."}]""");
            Rovno(1, predpisy.Count(p => Fronta.Ceka(p!)), "čeká jen vybraný, nedokončený a neodložený předpis");
            var zakony = Pole("""[{"citace":"5/2001 Sb.","nazev":"Zákon o dlouhém","znaku":900},{"citace":"6/2001 Sb.","nazev":"Zákon o krátkém","znaku":100},{"citace":"262/2006 Sb.","nazev":"Zákoník práce","znaku":5000},{"citace":"48/1997 Sb.","nazev":"Pojištění","znaku":10},{"citace":"276/2023 Sb.","nazev":"Zákon o zrušení obsoletních právních předpisů","znaku":10},{"citace":"7/2001 Sb.","nazev":"Zákon bez velikosti"}]""");
            Seznam(["262/2006 Sb.", "6/2001 Sb.", "5/2001 Sb."], Fronta.Dalsi(predpisy, zakony, ["48/1997 Sb.", "262/2006 Sb."]).Select(z => z.Citace), "pořadí, potom od nejkratšího, bez převedených, rušicích a bez velikosti");
            var z = Fronta.Zaznam("262/2006 Sb.", "Zákoník práce", new DateOnly(2026, 12, 19));
            Rovno("262-2006 Zakon262_2006", $"{z["slozka"]} {z["modul"]}", "složka a jméno modulu Lean");
        });

        Bezpecne("PrikladyVyrazeni", () =>
        {
            var p = new PrikladyVyrazeni();
            var volani = 0;
            System.Text.Json.Nodes.JsonObject Pr(string t) { volani++; return new() { ["text"] = t }; }
            for (var i = 0; i < 3; i++) p.Pridej("zrusovaci", "1/2000 Sb.", "VYHLASKA", () => Pr("vyhlaska"));
            p.Pridej("zrusovaci", "89/2012 Sb.", "ZAKON", () => Pr("prvni"));
            p.Pridej("zrusovaci", "89/2012 Sb.", "ZAKON", () => Pr("druhy"));
            p.Pridej("nazvem", "5/2001 Sb.", "VYHLASKA", () => Pr("jediny"));
            var v = p.Vyber();
            Rovno("prvni", v["zrusovaci"]?["text"]?.GetValue<string>(), "zákon má přednost před vyhláškou s víc odkazy");
            Rovno(2, v["zrusovaci"]?["v_predpisu"]?.GetValue<int>() ?? -1, "počet odkazů s důvodem ve vybraném předpisu");
            Rovno("jediny", v["nazvem"]?["text"]?.GetValue<string>(), "bez zákona se vezme vyhláška");
            Rovno(3, volani, "příklad se sestaví jen jednou za důvod a předpis");
            var q = new PrikladyVyrazeni();
            q.Pridej("x", "2/2000 Sb.", "ZAKON", () => Pr("maly"));
            for (var i = 0; i < 4; i++) q.Pridej("x", "3/2000 Sb.", "ZAKONUST", () => Pr("velky"));
            Rovno("velky", q.Vyber()["x"]?["text"]?.GetValue<string>(), "mezi zákony vyhraje ten s víc odkazy");
            var r = new PrikladyVyrazeni();
            for (var i = 0; i < 9; i++) r.Pridej("y", "117/1995 Sb.", "ZAKON", () => Pr("poznamka"), vhodny: false);
            r.Pridej("y", "89/2012 Sb.", "ZAKON", () => Pr("nevhodny"), vhodny: false);
            r.Pridej("y", "89/2012 Sb.", "ZAKON", () => Pr("vhodny"), vhodny: true);
            Rovno("vhodny", r.Vyber()["y"]?["text"]?.GetValue<string>(), "vhodný příklad má přednost a nahradí nevhodný z téhož předpisu");
            Rovno(2, r.Vyber()["y"]?["v_predpisu"]?.GetValue<int>() ?? -1, "počet se počítá i z nevhodných odkazů");
        });

        Bezpecne("Davky", () =>
        {
            System.Text.Json.Nodes.JsonObject P(string predpis, string nazev, string? konec) =>
                new() { ["predpis"] = predpis, ["nazev"] = nazev, ["formalizace_do"] = konec };
            var predpisy = new System.Text.Json.Nodes.JsonArray(
                P("500/2004 Sb.", "Správní řád", "2026-12-15T16:10:20+01:00"),
                P("108/2009 Sb.", "Zákon o jednorázové peněžní částce", "2026-12-16T09:00:00+01:00"),
                P("1/2000 Sb.", "Vyhláška o něčem", "2026-12-16T18:00:00+01:00"),
                P("2/2000 Sb.", "Nařízení vlády o něčem", "2026-12-16T19:00:00+01:00"),
                P("3/2000 Sb.", "Zákon o třetím", "2026-12-16T20:00:00+01:00"),
                P("4/2000 Sb.", "Rozpracovaný", null));
            System.Text.Json.Nodes.JsonObject R(int nove, int zmizele, bool prvni = false) => new()
            {
                ["nove"] = new System.Text.Json.Nodes.JsonArray(Enumerable.Range(0, nove).Select(_ => (System.Text.Json.Nodes.JsonNode)new System.Text.Json.Nodes.JsonObject()).ToArray()),
                ["zmizele"] = new System.Text.Json.Nodes.JsonArray(Enumerable.Range(0, zmizele).Select(_ => (System.Text.Json.Nodes.JsonNode)new System.Text.Json.Nodes.JsonObject()).ToArray()),
                ["prvni_beh"] = prvni,
            };
            string? Popis(System.Text.Json.Nodes.JsonArray h, string den) => h.FirstOrDefault(d => d?["den"]?.GetValue<string>() == den)?["popis"]?.GetValue<string>();

            var h = Davky.Sloz([], "2026-12-17", R(0, 0), predpisy);
            Rovno("2026-12-16|2026-12-15", string.Join("|", h.Select(d => d!["den"]!.GetValue<string>())), "převod se doplní zpětně, nejnovější den nahoře, den beze změny se nezapíše");
            Rovno("Do logiky přibyl Správní řád (500/2004 Sb.).", Popis(h, "2026-12-15"), "jeden předpis");
            Rovno("Do logiky přibyly 4 předpisy, mezi nimi zákon o třetím (3/2000 Sb.) a vyhláška o něčem (1/2000 Sb.).", Popis(h, "2026-12-16"), "víc předpisů jmenují ty s nejkratším názvem, druh předpisu malým písmenem");
            Rovno(4, h[0]!["prevedeno"]!.GetValue<int>(), "počet převedených za den");

            h = Davky.Sloz(h, "2026-12-30", R(2, 1), predpisy);
            Rovno("Kontrola našla 2 nové nálezy a 1 nález zmizel.", Popis(h, "2026-12-30"), "změna nálezů");
            Rovno(3, h.Count, "nový den se přidá k historii");
            h = Davky.Sloz(h, "2026-12-30", R(5, 0), predpisy);
            Rovno("Kontrola našla 5 nových nálezů.", Popis(h, "2026-12-30"), "druhý běh téhož dne dávku přepíše");
            Rovno(3, h.Count, "druhý běh téhož dne nepřidá další dávku");
            h = Davky.Sloz(h, "2026-12-30", R(0, 0), predpisy);
            Rovno(null, Popis(h, "2026-12-30"), "když druhý běh změnu nemá, dávka zmizí");
            h = Davky.Sloz(h, "2026-12-31", R(0, 3, prvni: true), predpisy);
            Rovno(null, Popis(h, "2026-12-31"), "první běh se nepočítá jako změna");
            h = Davky.Sloz(new([new System.Text.Json.Nodes.JsonObject { ["den"] = "2026-12-15", ["nove"] = 1, ["zmizele"] = 0 }]), "2026-12-17", R(0, 0), predpisy);
            Rovno("Kontrola našla 1 nový nález. Do logiky přibyl Správní řád (500/2004 Sb.).", Popis(h, "2026-12-15"), "uložené nálezy dne se spojí s převodem");
            var tecka = new System.Text.Json.Nodes.JsonArray(P("41/1953 Sb.", "Zákon o peněžní reformě.", "2026-12-21T10:00:00+01:00"));
            Rovno("Do logiky přibyl zákon o peněžní reformě (41/1953 Sb.).", Popis(Davky.Sloz([], "2026-12-21", R(0, 0), tecka), "2026-12-21"), "tečka na konci názvu se vynechá");
            var dva = new System.Text.Json.Nodes.JsonArray(P("7/2001 Sb.", "Zákon o sedmém", "2026-12-20T10:00:00+01:00"), P("8/2001 Sb.", "Celní zákon", "2026-12-20T11:00:00+01:00"));
            Rovno("Do logiky přibyly 2 předpisy: Celní zákon (8/2001 Sb.) a zákon o sedmém (7/2001 Sb.).", Popis(Davky.Sloz([], "2026-12-20", R(0, 0), dva), "2026-12-20"), "dva předpisy výčtem");
        });

        Bezpecne("Skupiny nálezů", () =>
        {
            var den = new DateOnly(2026, 12, 30);
            System.Text.Json.Nodes.JsonNode N(string j) => System.Text.Json.Nodes.JsonNode.Parse(j)!;
            string Sk(string j, string reseni = "nikdo", params string[] dalsi)
            {
                var n = N(j);
                return Skupiny.Urci(n, reseni, den, Skupiny.ZamernaMista(dalsi.Select(N).Append(n)));
            }
            const string Odkaz = """{"kategorie":"odkaz_na_zruseny_predpis","zdroj":{"citace":"219/2000 Sb.","kotva":"par_60a-odst_5","druh":"ZAKON"},"cil":{"citace":"72/1994 Sb.","kotva":"par_8-odst_2"},"zruseno":{"kdy":"2014-01-01"},"rozbor":{"verdikt":"skutecna_chyba"}}""";
            const string Zamer = """{"kategorie":"odkaz_na_zruseny_predpis","zdroj":{"citace":"219/2000 Sb.","kotva":"par_60a-odst_5","druh":"ZAKON"},"cil":{"citace":"72/1994 Sb."},"zruseno":{"kdy":"2014-01-01"},"rozbor":{"verdikt":"zamerny_odkaz"}}""";
            Rovno(Skupiny.Dnes, Sk(Odkaz), "odkaz na zrušený předpis je dnešní chyba");
            Rovno(Skupiny.Zamerne, Sk(Zamer), "záměrný odkaz do zrušeného zákona zůstává v nálezech ve své skupině");
            Rovno(Skupiny.Zamerne, Sk(Odkaz, "trva", Zamer), "celé místo jde do jedné skupiny, i když se posudky jeho odkazů liší");
            Rovno(Skupiny.Dnes, Sk(Odkaz, "nikdo", Zamer.Replace("par_60a-odst_5", "par_58a-odst_1")), "posudek jiného ustanovení se nepřenáší");
            Rovno(Skupiny.Dnes, Sk(Odkaz, "nikdo", Zamer.Replace("72/1994", "73/1994")), "posudek odkazu na jiný předpis se nepřenáší");
            Rovno(Skupiny.Dnes, Sk(Odkaz.Replace("skutecna_chyba", "prechodny_stav")), "přechodný stav jen podle modelu nález neskryje");
            Rovno(Skupiny.Vyrazeno, Sk(Odkaz.Replace("\"rozbor\"", "\"dopad\":{\"prechodny_stav\":true},\"rozbor\"")), "přechodný stav doložený ustanovením ze Sbírky nález vyřadí");
            Rovno(Skupiny.Zamerne, Sk(Odkaz.Replace("\"rozbor\"", "\"overeni\":{\"verdikt\":\"zamerne\"},\"rozbor\"")), "záměr podle ručního ověření");
            Rovno(Skupiny.Opraveno, Sk(Zamer, "opraveno"), "opravený nález je opravený bez ohledu na záměr");
            const string PrilohaA = """{"kategorie":"odkaz_na_zruseny_predpis","zdroj":{"citace":"245/2016 Sb.","kotva":null,"text":"metoda A","druh":"VYHLASKA"},"cil":{"citace":"84/2001 Sb."},"zruseno":{"kdy":"2023-07-01"},"rozbor":{"verdikt":"skutecna_chyba"}}""";
            Rovno(Skupiny.Dnes, Sk(PrilohaA, "nikdo", PrilohaA.Replace("metoda A", "metoda B").Replace("skutecna_chyba", "zamerny_odkaz")), "místa v příloze bez kotvy rozlišuje text");

            const string Brzy = """{"kategorie":"rozbije_se_brzy","zdroj":{"citace":"1/2020 Sb.","kotva":"par_1","druh":"ZAKON"},"cil":{"citace":"151/2025 Sb."},"zruseno":{"kdy":"2027-01-01"},"rozbor":{"verdikt":"skutecna_chyba"}}""";
            Rovno(Skupiny.Brzy, Sk(Brzy, "trva"), "budoucí zrušení není dnešní chyba");
            Rovno(Skupiny.Dnes, Sk(Brzy.Replace("2027-01-01", "2026-12-30")), "v den zrušení už je to dnešní chyba");
            Rovno(Skupiny.Brzy, Sk(Brzy.Replace("rozbije_se_brzy", "zmocneni_ze_zruseneho_predpisu")), "zmocnění z předpisu, který se teprve zruší, je budoucí");
            Rovno(Skupiny.Brzy, Sk(Brzy.Replace("skutecna_chyba", "zamerny_odkaz")), "verdikt záměr budoucí chybu neskryje");
            Rovno(Skupiny.Brzy, Sk(Brzy.Replace("skutecna_chyba", "prechodny_stav")), "přechodný stav jen podle modelu budoucí chybu neskryje");
            Rovno(Skupiny.Vyrazeno, Sk(Brzy.Replace("\"rozbor\"", "\"dopad\":{\"od\":\"2027-01-01\",\"do\":\"2027-01-01\"},\"rozbor\""), "opraveno"), "oprava účinná nejpozději dnem zrušení, chyba nikdy nenastane");
            Rovno(Skupiny.Opraveno, Sk(Brzy.Replace("\"rozbor\"", "\"dopad\":{\"od\":\"2027-01-01\",\"do\":\"2027-09-01\"},\"rozbor\""), "opraveno"), "oprava účinná až po zrušení");
            Rovno(Skupiny.Ceka, Sk(Odkaz.Replace(",\"rozbor\":{\"verdikt\":\"skutecna_chyba\"}", "")), "bez platného posudku nález čeká");
            Rovno(Skupiny.Dnes, Sk(Odkaz.Replace("\"rozbor\":{\"verdikt\":\"skutecna_chyba\"}", "\"overeni\":{\"verdikt\":\"spravne\"}")), "ruční ověření posudek nahradí");
            Rovno(Skupiny.Dnes, Sk(Zamer.Replace("\"rozbor\"", "\"overeni\":{\"verdikt\":\"spravne\"},\"rozbor\"")), "ruční ověření má přednost před modelem");
            Rovno(Skupiny.Vyrazeno, Sk(Odkaz.Replace("\"rozbor\"", "\"zdroj_overen\":{\"vady\":[\"citovaný text ve znění není\"]},\"rozbor\"")), "nález, který nesouhlasí se zdrojem, se nezveřejní");
            Rovno(Skupiny.Opraveno, Sk(Brzy, "opraveno"), "budoucí chyba, kterou už novela opravila");

            const string Preklep = """{"kategorie":"zdvojene_slovo","zdroj":{"citace":"191/1995 Sb.","kotva":null,"druh":"SDELENI"},"cil":null,"zruseno":null,"rozbor":{"verdikt":"skutecna_chyba"}}""";
            Rovno(Skupiny.MimoNovelu, Sk(Preklep), "překlep ve sdělení o mezinárodní smlouvě novela neopraví");
            Rovno(Skupiny.MimoNovelu, Sk(Preklep.Replace("SDELENI", "OZNAMENI").Replace("skutecna_chyba", "zamerny_odkaz")), "překlep není odkaz, verdikt záměrný odkaz u něj neplatí");
            Rovno(Skupiny.Dnes, Sk(Preklep.Replace("SDELENI", "VYHLASKA")), "překlep ve vyhlášce opraví novela");
        });

        Bezpecne("KotvaPodleCitace", () =>
        {
            string K(string kotva, string citace, string text = "") => Pravidla.KotvaPodleCitace(kotva, citace, text);
            Rovno("par_11-odst_8", K("par_11-odst_6", "8", "§ 11 odst. 1, 2, 4, 5, 7 a 8, § 12"), "samotné číslo z výčtu opraví poslední úroveň");
            Rovno("par_7-odst_2", K("par_7-odst_3", "§ 7 odst. 2"), "jiný odstavec než v textu");
            Rovno("par_176-pism_a", K("par_174-pism_a", "§ 176 písm. a)", "podle § 176 písm. a) a b) zákona"), "jiný paragraf než v textu");
            Rovno("par_176-pism_b", K("par_174-pism_b", "b)", "podle § 176 písm. a) a b) zákona č. 100/1988 Sb."), "písmeno z výčtu: paragraf v textu není, jediný uvedený je jiný");
            Rovno("par_5-odst_1-pism_c", K("par_5-odst_1-pism_c", "§ 5 odst. 1 písm. a) až f)"), "rozsah se neopravuje");
            Rovno("par_8", K("par_8", "§ 7 a 8"), "číslo z výčtu v citaci je");
            Rovno("cast_3", K("cast_3", "části třetí", "§ 5 a podle části třetí"), "číslo slovem se neopravuje");
            Rovno("par_13", K("par_13", "13", "§ 12, 13, 39"), "shodné číslo zůstává");
            Rovno("par_174-pism_b", K("par_174-pism_b", "b)", "podle § 176 písm. a) a b) a § 180 zákona"), "víc paragrafů v textu, nejde rozhodnout");
        });

        Bezpecne("DalsiZakladyZmocneni", () =>
        {
            const string Veta = "Česká národní banka stanoví podle § 110 odst. 1 zákona č. 426/2011 Sb., o důchodovém spoření, podle § 170 odst. 1 zákona č. 427/2011 Sb., o doplňkovém penzijním spoření, a podle § 41 odst. 4 zákona č. 6/1993 Sb., o České národní bance, ve znění zákona č. 57/2006 Sb.:";
            Seznam(["427/2011 Sb.", "6/1993 Sb."], Pravidla.DalsiZakladyZmocneni(Veta, "426/2011 Sb.", c => c != "426/2011 Sb."), "platné zákony ve zmocňovací větě bez novel");
            Seznam([], Pravidla.DalsiZakladyZmocneni("Vláda nařizuje podle § 134a odst. 2 zákona č. 65/1965 Sb., zákoník práce, ve znění zákona č. 155/2000 Sb.:", "65/1965 Sb.", c => c != "65/1965 Sb."), "novela za ve znění není další základ");
            Seznam([], Pravidla.DalsiZakladyZmocneni(Veta, "426/2011 Sb.", _ => false), "zrušené zákony se nepočítají");
        });

        Console.WriteLine($"Testy: {ok} prošlo, {chyb} selhalo");
        return chyb == 0 ? 0 : 1;
    }
}

/// <summary>ClaudePool pro testy. Stav 0 znamená odmítnuté spojení.</summary>
sealed class PodvrzenyPool((int Kod, string Telo) dotaz, int[] zivy) : HttpMessageHandler
{
    int _poradi;

    protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken ct)
    {
        var (kod, telo) = request.RequestUri!.AbsolutePath == "/query" ? dotaz : (zivy[Math.Min(_poradi++, zivy.Length - 1)], "");
        if (kod == 0) throw new HttpRequestException("odmítnuto", new System.Net.Sockets.SocketException(61));
        return Task.FromResult(new HttpResponseMessage((System.Net.HttpStatusCode)kod) { Content = new StringContent(telo) });
    }
}

/// <summary>
/// ClaudePool se sezeními: každá odpověď nese id sezení a zavřené sezení nahradí při dalším dotazu nové.
/// Dotaz s pořadím z <c>zavritPred</c> už do starého sezení nedorazí, dotaz ze <c>spadnout</c> skončí restartem.
/// </summary>
sealed class PoolSeSezenimi(string[] odpovedi, int[] zavritPred, int[] spadnout) : HttpMessageHandler
{
    int _sezeni, _odpoved;
    bool _zije, _dole;

    public List<string> Dotazy { get; } = [];

    public void Zavri() => _zije = false;

    protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken ct)
    {
        static HttpResponseMessage Json(int kod, string telo) => new((System.Net.HttpStatusCode)kod) { Content = new StringContent(telo) };
        switch (request.RequestUri!.AbsolutePath)
        {
            case "/alive":
                var kod = _dole ? 503 : 200;
                _dole = false;
                return Json(kod, "");
            case "/sessions":
                return Json(200, _zije ? $$"""{"live":[{"name":"k","sessionId":"s{{_sezeni}}"}],"history":[]}""" : """{"live":[],"history":[]}""");
        }
        Dotazy.Add(System.Text.Json.Nodes.JsonNode.Parse(await request.Content!.ReadAsStringAsync(ct))!["prompt"]!.GetValue<string>());
        if (spadnout.Contains(Dotazy.Count)) { _zije = false; _dole = true; return Json(500, """{"error":"Process stdout closed"}"""); }
        if (zavritPred.Contains(Dotazy.Count)) _zije = false;
        if (!_zije) { _sezeni++; _zije = true; }
        var text = odpovedi[Math.Min(_odpoved++, odpovedi.Length - 1)];
        return Json(200, new System.Text.Json.Nodes.JsonObject { ["result"] = text, ["sessionId"] = $"s{_sezeni}" }.ToJsonString());
    }
}

/// <summary>Náhradní ClaudePool pro testy brzdy: limit zná až po zadaném počtu dotazů, stejně jako skutečný po restartu.</summary>
sealed class FalesnyPool : IDisposable
{
    readonly System.Net.HttpListener _server = new();
    int _dotazu;

    public string Url { get; }
    public int ZnamyPoDotazu { get; init; }
    public volatile bool Zije = true;
    public int Dotazu => _dotazu;

    public FalesnyPool()
    {
        using (var volny = new System.Net.Sockets.TcpListener(System.Net.IPAddress.Loopback, 0))
        {
            volny.Start();
            Url = $"http://127.0.0.1:{((System.Net.IPEndPoint)volny.LocalEndpoint).Port}";
        }
        _server.Prefixes.Add(Url + "/");
        _server.Start();
        _ = Task.Run(Obsluhuj);
    }

    void Obsluhuj()
    {
        while (true)
        {
            System.Net.HttpListenerContext c;
            try { c = _server.GetContext(); } catch (Exception e) when (e is System.Net.HttpListenerException or ObjectDisposedException or InvalidOperationException) { return; }
            var cesta = c.Request.Url!.AbsolutePath;
            if (cesta == "/query") Interlocked.Increment(ref _dotazu);
            var obnova = DateTimeOffset.Now.AddDays(1).ToUnixTimeSeconds();
            var telo = cesta == "/query" ? """{"result":"ok","sessionId":"x"}"""
                : cesta != "/limits" ? "{}"
                : _dotazu < ZnamyPoDotazu ? """{"utilization":0,"resetsAt":0,"hasData":false,"fiveHour":null,"sevenDay":null}"""
                : $$$"""{"utilization":0.1,"resetsAt":{{{obnova}}},"hasData":true,"fiveHour":null,"sevenDay":{"utilization":0.1,"resetsAt":{{{obnova}}},"status":"allowed"}}""";
            c.Response.StatusCode = Zije ? 200 : 503;
            using var w = new StreamWriter(c.Response.OutputStream);
            w.Write(telo);
        }
    }

    public void Dispose() => _server.Close();
}
