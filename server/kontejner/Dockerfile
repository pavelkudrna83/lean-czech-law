# Izolovaný build Leanu z odevzdávky dobrovolníka (docs/index-ustanoveni.md, 6.5).
# Image nese toolchain a náš základ (Pravo.Spravni bez převedených kusů, Pravo.Audit), aby běh šel bez sítě.
# Spouští ho server/prijem.sh: --network none --read-only, bez roota, odevzdávka jen pro čtení, práce v tmpfs.
FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends curl ca-certificates git \
    && rm -rf /var/lib/apt/lists/* && useradd -m -u 1000 lean
USER lean
WORKDIR /home/lean
ARG TOOLCHAIN
RUN curl -fsSL https://raw.githubusercontent.com/leanprover/elan/master/elan-init.sh -o elan-init.sh \
    && sh elan-init.sh -y --no-modify-path --default-toolchain "$TOOLCHAIN" && rm elan-init.sh
COPY --chown=lean:lean zaklad /zaklad
RUN cd /zaklad && ~/.elan/bin/lake build Pravo.Spravni.Kroky Pravo.Audit 2>&1 | tail -2
COPY --chown=lean:lean over.sh /usr/local/bin/over.sh
ENTRYPOINT ["/bin/bash", "/usr/local/bin/over.sh"]
