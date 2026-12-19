#!/usr/bin/env bash
# Kompiliert und testet das plattformunabhängige Swift-Paket BandKit lokal in
# Docker. Basis ist das offizielle Swift-Image in fester Version plus die
# SQLite-Header (scripts/swift.Dockerfile). SwiftUI und Core Bluetooth gibt es
# unter Linux nicht: Die iOS-App selbst baut nur GitHub Actions.
#
# Aufruf: scripts/swift-test.sh [weitere Argumente für swift test]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PACKAGE="ios/Packages/BandKit"
DOCKERFILE="$ROOT/scripts/swift.Dockerfile"
# Der Tag hängt am Inhalt des Dockerfiles, so wird das Image nach einer Änderung neu gebaut.
IMAGE="fitness-app-swift:$(sha256sum "$DOCKERFILE" | cut -c1-12)"

if ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
  echo "Baue lokales Swift-Image $IMAGE (einmalig, braucht Netz) …" >&2
  docker build --quiet --tag "$IMAGE" --file "$DOCKERFILE" "$ROOT/scripts" >/dev/null
fi

# --ulimit core=0: ein abstürzender Testprozess schreibt keine Speicherabbilder ins Paket.
exec docker run --rm \
  --network none \
  --ulimit core=0 \
  --user "$(id -u):$(id -g)" \
  --env HOME=/tmp \
  --volume "$ROOT:/src" \
  --workdir "/src/$PACKAGE" \
  "$IMAGE" \
  swift test "$@"
