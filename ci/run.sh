#!/usr/bin/env bash
# Läuft auf dem macOS-Runner: Projekt erzeugen, testen, Screenshots aufnehmen.
set -uo pipefail
mkdir -p out
echo "failed" > out/status.txt

xcodegen generate 2>&1 | tee out/generate.log || exit 1

UDID=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
devices = json.load(sys.stdin)["devices"]
phones = [(rt, d["udid"]) for rt, ds in devices.items() if "iOS-" in rt for d in ds if d["name"].startswith("iPhone")]
def version(rt): return [int(x) for x in rt.split("iOS-")[1].split("-")]
print(max(phones, key=lambda p: version(p[0]))[1])')
xcrun simctl boot "$UDID"
xcrun simctl bootstatus "$UDID" -b

xcodebuild test -project Rezeptplaner.xcodeproj -scheme Rezeptplaner \
  -destination "id=$UDID" -derivedDataPath DerivedData \
  -IDEBuildingContinueBuildingAfterErrors=YES > out/test.log 2>&1
result=$?
grep -E "error:|✘|failed|warning: .*Sendable" out/test.log | sort -u | head -200 > out/errors.txt
tail -n 300 out/test.log > out/tail.log && mv out/tail.log out/test.log
[ $result -ne 0 ] && exit $result

bash ci/screenshots.sh "$UDID" || exit 1
echo "success" > out/status.txt
