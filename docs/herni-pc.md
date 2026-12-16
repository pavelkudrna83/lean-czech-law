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
