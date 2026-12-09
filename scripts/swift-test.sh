#!/usr/bin/env bash
# Kompiliert und testet das plattformunabhängige Swift-Paket BandKit lokal in
# Docker, mit dem offiziellen Swift-Image in fester Version. SwiftUI und Core
# Bluetooth gibt es unter Linux nicht: Die iOS-App selbst baut nur GitHub Actions.
#
# Aufruf: scripts/swift-test.sh [weitere Argumente für swift test]
set -euo pipefail

IMAGE="swift:6.3.3-noble"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PACKAGE="ios/Packages/BandKit"

exec docker run --rm \
  --network none \
  --user "$(id -u):$(id -g)" \
  --env HOME=/tmp \
  --volume "$ROOT:/src" \
  --workdir "/src/$PACKAGE" \
  "$IMAGE" \
  swift test "$@"
