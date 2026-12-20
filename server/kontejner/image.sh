#!/bin/bash
# Vypíše jméno image pro izolovaný build Leanu (server/kontejner/Dockerfile) a postaví ho, pokud ještě není.
# Image nese toolchain a náš základ (Pravo.Spravni bez převedených kusů, Pravo.Cas, Pravo.Pravidlo, Pravo.Audit). Stavba potřebuje síť,
# běhy z něj už ne. Jméno obsahuje otisk základu, takže změna Kroky nebo Dockerfile postaví nový image.
# Používá ho server/lake-kontejner.sh. Proměnná DOCKER (výchozí docker).
set -euo pipefail
REPO="$(cd "$(dirname "$0")/../.." && pwd)"
DOCKER="${DOCKER:-docker}"
cd "$REPO"
otisk="$(cat lean/lakefile.toml lean/Pravo/{Audit,Cas,Pravidlo}.lean $(find lean/Pravo/Spravni -maxdepth 1 -name '*.lean' ! -name 'Kus*' | sort) server/kontejner/Dockerfile server/kontejner/over.sh | shasum | cut -c1-8)"
IMAGE="pravo-lean-build:$otisk"
if ! "$DOCKER" image inspect "$IMAGE" >/dev/null 2>&1; then
    ctx="$(mktemp -d)"; trap 'rm -rf "$ctx"' EXIT
    mkdir -p "$ctx/zaklad/Pravo/Spravni"
    cp lean/lakefile.toml lean/lean-toolchain lean/lake-manifest.json "$ctx/zaklad/"
    cp lean/Pravo/{Audit,Cas,Pravidlo}.lean "$ctx/zaklad/Pravo/"
    find lean/Pravo/Spravni -maxdepth 1 -name '*.lean' ! -name 'Kus*' -exec cp {} "$ctx/zaklad/Pravo/Spravni/" \;
    cp server/kontejner/Dockerfile server/kontejner/over.sh "$ctx/"
    "$DOCKER" build -q --build-arg "TOOLCHAIN=$(cat lean/lean-toolchain)" -t "$IMAGE" "$ctx" >&2
fi
echo "$IMAGE"
