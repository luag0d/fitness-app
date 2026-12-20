# Lokales Swift-Image für scripts/swift-test.sh: das offizielle Image in fester
# Version plus die SQLite-Header, die BandKit unter Linux braucht (zlib ist schon drin).
# Das Image ist per Digest festgelegt, ein neu gebautes Image unter demselben Tag kommt
# also nicht unbemerkt herein. Neue Version: Digest mit
# `docker buildx imagetools inspect swift:<Version>-noble` abfragen (Zeile „Digest“).
FROM swift:6.3.3-noble@sha256:d537278870c89bf370127584b7953f11885b9255b64970e681f7473a7cebfbc6

# libsqlite3-dev bewusst ohne feste Version: Das Ubuntu-Archiv entfernt alte Versionen,
# eine feste Version bräche den Build bei der nächsten Sicherheitsaktualisierung. Die
# Pakete sind von Ubuntu signiert, und die Tests laufen ohne Netz.
RUN apt-get update \
 && apt-get install -y --no-install-recommends libsqlite3-dev \
 && rm -rf /var/lib/apt/lists/*
