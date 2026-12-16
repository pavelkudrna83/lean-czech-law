---
title: Nasazení pravo-lean na herní PC
created: 2026-12-16
status: active
tags: [pravo-lean, herni-pc, lean, nasazeni]
---

# Nasazení pravo-lean na herní PC

Herní PC (`herni-comp`, i9-10850K, 32 GB, WSL Ubuntu 24.04) slouží na dotaz k výpočtům. Před
každým použitím platí pravidlo z `~/.claude/HERNI-PC.md`, protože na PC hrají děti.

## Nástroj

`server/nasad-pc.sh` probudí PC přes `~/.claude/bin/herni-pc.sh`, ověří, že se
nehraje, přenese kód do `~/pravo-lean/kod` ve WSL a doinstaluje elan s toolchainem z
`lean/lean-toolchain`. `--jen-kod` přenese jen kód, `--build` navíc udělá plný `lake build` od nuly
na PC i na laptopu a porovná časy. PC po práci neuspává. Log `~/Library/Logs/pravo-nasad-pc.log`,
testy `tests/test-nasad-pc.sh`.

Kód se přenáší jako tar bez `.git`, `data`, výstupů, `.lake` a rozpracovaných kusů bez `kusNN.json`.
Stávající `lean/.lake` na PC se zachová, takže další build je přírůstkový.

## Měření 16. 12. 2026

První nasazení trvalo 1 min 51 s (přenos 280 souborů, instalace elan a Lean 4.37.0, oba buildy).

| | plný `lake build` (133 jobů) |
|---|---|
| herní PC (WSL) | 2 s |
| laptop | 9 s |

Build je tak krátký, že jeho přesun na PC převod zákonů nezrychlí. Čas formalizace kusu (kolem
4 minut) tvoří volání LLM přes ClaudePool, které běží jen na laptopu. PC má smysl až pro těžší
výpočty nebo pro souběh mnoha kontrol najednou.

## Pasti

- macOS tar přidává hlavičky `LIBARCHIVE.xattr.com.apple.provenance`, GNU tar ve WSL je ohlásí a
  ignoruje. Neškodí.
- WSL má ve výchozím stavu jen 15 GB RAM.

## Zkouška delegování (PC jako dobrovolník)

Postup z `docs/index-ustanoveni.md`, kapitola 6. PC dostane slepou kopii repa bez našich převodů a převede
zadané kusy svým Claude Code, ne přes ClaudePool. Výsledek zašifruje veřejným klíčem příjmu a laptop ho stáhne.

```bash
dotnet run src/pravo.cs -- ukol formalizace/500-2004/text.tsv formalizace/500-2004 1 4 delegovani/ukoly/500-2004-01-04.json
server/dobrovolnik-pc.sh priprav delegovani/ukoly/500-2004-01-04.json   # kopie, .NET, age, Claude Code ve WSL
ssh -t pavel@10.0.1.14 "wsl -e bash -lc ~/.local/bin/claude"            # přihlášení dělá Pavel (/login)
server/dobrovolnik-pc.sh prace delegovani/ukoly/500-2004-01-04.json     # převod na PC
server/dobrovolnik-pc.sh stahni delegovani/ukoly/500-2004-01-04.json    # stažení a server/prijem.sh
```

- Klíč příjmu si Pavel vytvoří sám: `age-keygen -o ~/n8n/secrets/pravo-prijem-age-key`, veřejnou část
  `age-keygen -y … > prijem/prijemce.age.txt`. Agent soukromý klíč nečte.
- Příjem (`server/prijem.sh`) builduje Lean z odevzdávky jen v kontejneru OrbStacku bez sítě, bez roota,
  s odevzdávkou jen pro čtení. Image `pravo-lean-build:<otisk základu>` se postaví jednou ze
  `server/kontejner/`. OrbStack, který skript zapnul, zase vypne.
- Testy: `tests/test-prijem.sh` (bez kontejneru), ostrý běh s kontejnerem ověřen 16. 12. na vlastním převodu
  kusů 1 až 8: 9 modulů, 191 vět, lež v Leanu, cizí klíč i podstrčený soubor odmítnuty.
- Každý úkol má na PC vlastní kopii `~/pravo-lean/dobrovolnik-<id>`, takže víc úkolů běží souběžně.
  PC během `prace` drží vzhůru `server/pc-vzhuru.ps1`. Časovač uspání nestačil, PC usnulo i s ním.
- Ostrý běh 16. 12.: kusy 1 až 4 správního řádu převedené na PC prošly celým příjmem (kontrola, Lean
  v kontejneru 4 moduly a 53 vět, audit axiomů). Pokrytí sedí 23 z 23 paragrafů, lhůty 22 z 23.
  Aktéři sedí jen ve 2, protože jména nejsou svázaná se slovníkem (my `spravni-organ`, dobrovolník
  `urad`). Struktura je stejná, srovnání faktů ale potřebuje aktéry ze slovníku, osa `kdo`.
- PC čeká skoro celou dobu na model (CPU 2 %, GPU 0 %). Lean build trvá dvě sekundy. Využití se zvedne
  jen souběžnými úkoly a strop dává limit předplatného.
- Claude Code na PC jede na Pavlově předplatném a ujídá ze stejného limitu jako ClaudePool. Po zkoušce `/logout`.

## Ollama a embeddingy na GPU

Ověřeno 16. 12. 2026. Ollama běží ve WSL bez sudo, jen po dobu práce.

- Instalace: `~/.local/ollama` (balíček `ollama-linux-amd64.tar.zst` z GitHubu, rozbalený `zstd` z `apt-get download`),
  modely v `~/.ollama` na disku WSL, který leží na C: (volných asi 55 GB). Spouští se `~/.local/bin/ollama-serve`
  (poslouchá na 127.0.0.1:11434 ve WSL), přes SSH: `ssh pavel@10.0.1.14 "wsl -e /home/pavel/.local/bin/ollama-serve"`.
- Modely: `bge-m3` (1,2 GB), `qwen3-embedding:0.6b` (0,6 GB), `gemma4:12b` (8 GB, jen zkouška obarvení).
- GPU ve WSL funguje (CUDA, RTX 4070). bge-m3 udělá asi 3 000 paragrafů za minutu, celý export 75 676 paragrafů
  za 25 minut. qwen3-embedding:4b je asi dvacetkrát pomalejší, na celý export by potřeboval kolem osmi hodin.
- Gemma 4 má zapnuté přemýšlení a v obarvení se zacyklí až do stropu kontextu. Dotaz musí mít `"think": false`
  a omezený `num_predict`.
- `herni-pc.sh stav` považuje vlastní vytížení GPU za hraní (VOLNY=ne, HRY=žádné). Během vlastní práce rozhoduje
  `HRY` a `KONZOLE`, ne procento GPU.
- Kód a data pro embeddingy jsou v `~/pravo-lean/embeddingy` (src, ustanoveni.tsv, vektory, blízké dvojice), zkouška
  obarvení v `~/pravo-lean/obarveni-test`. Matice vektorů je přegenerovatelná a do gitu nepatří.
