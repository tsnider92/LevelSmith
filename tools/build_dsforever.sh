#!/usr/bin/env bash
# Builds the DS Forever edition: LevelSmith-DSForever-<version>.zip with the folders LevelSmith and LevelSmith_DSForever (the names, and
# the zip's, are what DS Forever's installer looks for). The files are the ones DSForever/LevelSmith.toc lists: the edition's own from
# DSForever/, every other one from the repository root, shared with the desktop edition.
#   tools/build_dsforever.sh <version> [output folder]
set -euo pipefail
V="$1"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$(mkdir -p "${2:-$ROOT}" && cd "${2:-$ROOT}" && pwd)/LevelSmith-DSForever-$V.zip"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
D="$TMP/LevelSmith"
mkdir -p "$D"
sed "s/@project-version@/$V/" "$ROOT/DSForever/LevelSmith.toc" > "$D/LevelSmith.toc"
while IFS= read -r f; do
  if [ -f "$ROOT/DSForever/$f" ]; then cp "$ROOT/DSForever/$f" "$D/"; else cp "$ROOT/$f" "$D/"; fi
done < <(tr -d '\r' < "$ROOT/DSForever/LevelSmith.toc" | grep -E '^[A-Za-z0-9_]+\.lua$')
cp "$ROOT/Bindings.xml" "$ROOT/LICENSE" "$D/"
cp "$ROOT/CHANGELOG-DSForever.md" "$D/CHANGELOG.md"
cp -r "$ROOT/Art" "$D/"
cp -r "$ROOT/LevelSmith_DSForever" "$TMP/"
sed -i "s/@project-version@/$V/" "$TMP/LevelSmith_DSForever/LevelSmith_DSForever.toc"
rm -f "$OUT"
(cd "$TMP" && zip -q -r -X "$OUT" LevelSmith LevelSmith_DSForever)
echo "$OUT"
