# Lokales Swift-Image für scripts/swift-test.sh: das offizielle Image in fester
# Version plus die SQLite-Header, die BandKit unter Linux braucht (zlib ist schon drin).
FROM swift:6.3.3-noble

RUN apt-get update \
 && apt-get install -y --no-install-recommends libsqlite3-dev \
 && rm -rf /var/lib/apt/lists/*
