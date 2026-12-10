#!/usr/bin/env bash
# Feld-Check der Rohdaten (docs/feldcheck.md): liest einen Export der App und gibt nur
# Zusammenfassungen aus. Läuft im selben Docker-Image wie swift-test.sh, ohne Netz.
# Die Exportdatei wird nur lesend eingebunden und gehört nicht ins Repo.
#
# Aufruf: scripts/feldcheck.sh <pfad/zum/export.ndjson.gz>
set -euo pipefail

if [ $# -ne 1 ] || [ ! -f "$1" ]; then
  echo "Aufruf: scripts/feldcheck.sh <pfad/zum/export.ndjson.gz>" >&2
  exit 2
fi

# Physische Pfade, damit auch ein Weg über Symlinks ins Repo auffällt.
ROOT="$(realpath "$(dirname "${BASH_SOURCE[0]}")/..")"
EXPORT="$(realpath "$1")"
case "$EXPORT" in
  "$ROOT"/*) echo "Die Exportdatei liegt im Repo. Gesundheitsdaten gehören nicht ins Repo, bitte woanders ablegen." >&2; exit 2 ;;
esac
case "$EXPORT$ROOT" in
  *:*) echo "Pfade mit Doppelpunkt lassen sich nicht in Docker einbinden, bitte Datei umbenennen oder verschieben." >&2; exit 2 ;;
esac

PACKAGE="ios/Packages/BandKit"
DOCKERFILE="$ROOT/scripts/swift.Dockerfile"
IMAGE="fitness-app-swift:$(sha256sum "$DOCKERFILE" | cut -c1-12)"

if ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
  echo "Baue lokales Swift-Image $IMAGE (einmalig, braucht Netz) …" >&2
  docker build --quiet --tag "$IMAGE" --file "$DOCKERFILE" "$ROOT/scripts" >/dev/null
fi

exec docker run --rm \
  --network none \
  --ulimit core=0 \
  --user "$(id -u):$(id -g)" \
  --env HOME=/tmp \
  --env FELDCHECK_TZ="${FELDCHECK_TZ:-Europe/Berlin}" \
  --volume "$ROOT:/src" \
  --volume "$EXPORT:/data/export.ndjson.gz:ro" \
  --workdir "/src/$PACKAGE" \
  "$IMAGE" \
  swift run --quiet -c release fieldcheck /data/export.ndjson.gz
