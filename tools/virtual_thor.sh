#!/usr/bin/env bash
# The virtual Thor: plays DS LevelSmith with DS Forever's own game add-ons (tests/thor/test_thor.py), then draws the same run on DS
# Forever's own bottom screen (tests/thor/BottomScreenTest.kt). Pictures of both screens for every step go to the output folder.
#   tools/virtual_thor.sh [--top] [output folder]        --top: the top screen only, without building the Android app
# DSFOREVER_DIR = a checkout of DS Forever to use; without it the version below is fetched. The app half needs Java 17+ and ANDROID_HOME
# (platform 36). GRADLE_ARGS adds arguments to its build. THOR_PACKAGE = another LevelSmith-DSForever zip to play instead of this one.
set -euo pipefail
DSFOREVER_REPO=https://github.com/Jreese702/DS-Forever.git
DSFOREVER_COMMIT=4ed4360e8d0ddb1c07d0fac5b91eab89e10d471e           # 1.0.63 and a little after (2026-12-22)
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TOP=0
if [ "${1:-}" = "--top" ]; then TOP=1; shift; fi
OUT="$(mkdir -p "${1:-$ROOT/.thor/out}" && cd "${1:-$ROOT/.thor/out}" && pwd)"
if [ -z "${DSFOREVER_DIR:-}" ]; then
  DSFOREVER_DIR="$ROOT/.thor/DS-Forever"
  if [ "$(git -C "$DSFOREVER_DIR" rev-parse HEAD 2>/dev/null)" != "$DSFOREVER_COMMIT" ]; then
    rm -rf "$DSFOREVER_DIR"
    git init -q "$DSFOREVER_DIR"
    git -C "$DSFOREVER_DIR" fetch -q --depth 1 "$DSFOREVER_REPO" "$DSFOREVER_COMMIT"
    git -C "$DSFOREVER_DIR" checkout -q FETCH_HEAD
  fi
fi
export DSFOREVER_DIR THOR_OUT="$OUT"
rm -f "$OUT"/*-top.png "$OUT"/*-bottom.png "$OUT"/*-bottom.txt "$OUT"/*.log "$OUT/steps.json"
python3 "$ROOT/tests/thor/test_thor.py"
if [ "$TOP" = 1 ]; then exit 0; fi
TEST="$DSFOREVER_DIR/app/src/test/java/com/jrees/wowcompanion/LevelSmithBottomScreenTest.kt"
# the three checks look for the app's Windows parts, which only a build of the whole app needs
bottom() {
  (cd "$DSFOREVER_DIR" && ./gradlew -I "$ROOT/tests/thor/mirror.init.gradle" ${GRADLE_ARGS:-} :app:testModernDebugUnitTest \
    --tests '*LevelSmithBottomScreenTest' --rerun -x checkSessionBridge -x checkTrimmedProton -x checkTestDrivers --console=plain)
}
# only a failed download is tried again (after 1 and 3 minutes); a failed test or build stops here at once
LOG="$(mktemp)"
trap 'rm -f "$TEST" "$LOG"' EXIT
cp "$ROOT/tests/thor/BottomScreenTest.kt" "$TEST"
for WAIT in 60 180 0; do
  if bottom 2>&1 | tee "$LOG"; then break; fi
  if [ "$WAIT" = 0 ] || ! grep -qE "Could not (GET|HEAD|download)|Received status code (429|5[0-9][0-9])|Failed to fetch maven artifact" "$LOG"; then
    exit 1
  fi
  echo "A download failed. Trying again in $WAIT seconds."
  sleep "$WAIT"
done
[ -n "$(ls "$OUT"/*-bottom.png 2>/dev/null)" ] || { echo "the bottom screen drew nothing"; exit 1; }
echo "Pictures: $OUT"
