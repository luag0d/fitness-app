#!/usr/bin/env bash
# Schlaf-Check (docs/etappe-2-tragezeit-und-schlaf.md, Teil C): rechnet den Schlaf aus einem
# Export der App mit denselben Funktionen wie die App und vergleicht ihn mit eigenen Notizen.
# Gibt keine Rohwerte aus, aber Uhrzeiten einzelner Nächte: Auch die Ausgabe gehört nicht ins
# Repo. Läuft im selben Docker-Image wie swift-test.sh, ohne Netz.
# Export und Notizen werden nur lesend eingebunden und gehören nicht ins Repo.
#
# Aufruf: scripts/schlafcheck.sh <pfad/zum/export.ndjson.gz> [pfad/zu/notizen.csv]
set -euo pipefail

USAGE="Aufruf: scripts/schlafcheck.sh <pfad/zum/export.ndjson.gz> [pfad/zu/notizen.csv]"
if [ $# -lt 1 ] || [ $# -gt 2 ]; then
  echo "$USAGE" >&2
  exit 2
fi
for FILE in "$@"; do
  if [ ! -f "$FILE" ]; then
    echo "$USAGE" >&2
    exit 2
  fi
done

# Physische Pfade, damit auch ein Weg über Symlinks ins Repo auffällt.
ROOT="$(realpath "$(dirname "${BASH_SOURCE[0]}")/..")"
FILES=()
for FILE in "$@"; do
  FILE="$(realpath "$FILE")"
  case "$FILE" in
    "$ROOT"/*) echo "$FILE liegt im Repo. Gesundheitsdaten und Notizen gehören nicht ins Repo, bitte woanders ablegen." >&2; exit 2 ;;
  esac
  case "$FILE$ROOT" in
    *:*) echo "Pfade mit Doppelpunkt lassen sich nicht in Docker einbinden, bitte Datei umbenennen oder verschieben." >&2; exit 2 ;;
  esac
  FILES+=("$FILE")
done

MOUNTS=(--volume "${FILES[0]}:/data/export.ndjson.gz:ro")
ARGS=(/data/export.ndjson.gz)
if [ ${#FILES[@]} -eq 2 ]; then
  MOUNTS+=(--volume "${FILES[1]}:/data/notizen.csv:ro")
  ARGS+=(/data/notizen.csv)
fi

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
  "${MOUNTS[@]}" \
  --workdir "/src/$PACKAGE" \
  "$IMAGE" \
  swift run --quiet -c release sleepcheck "${ARGS[@]}"
