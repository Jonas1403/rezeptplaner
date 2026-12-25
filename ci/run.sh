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

xcode() { # aktion
  xcodebuild "$1" -project Rezeptplaner.xcodeproj -scheme Rezeptplaner \
    -destination "id=$UDID" -derivedDataPath DerivedData \
    -parallel-testing-enabled NO -IDEBuildingContinueBuildingAfterErrors=YES >> out/test.log 2>&1
}
xcode build-for-testing
built=$?
[ $built -eq 0 ] && xcode test-without-building
result=$?
grep -E "error:|✘|failed|warning: .*Sendable" out/test.log | sort -u | head -200 > out/errors.txt
tail -n 400 out/test.log > out/tail.log && mv out/tail.log out/test.log
[ $built -eq 0 ] || exit $built

# Bilder aus den UI-Tests, auch und gerade bei Fehlschlägen.
xcrun xcresulttool export attachments --path DerivedData/Logs/Test/*.xcresult --output-path out/uitests || true
# Videos fehlgeschlagener UI-Tests sprengen die Dateigrenze von GitHub.
find out/uitests -type f -size +20M -delete
cat out/errors.txt
cp ~/Library/Logs/DiagnosticReports/{Rezeptplaner,TimerWidget}*.ips out/ 2>/dev/null || true

# Auch nach fehlgeschlagenen Tests, die Bilder helfen beim Suchen.
bash ci/screenshots.sh "$UDID" || exit 1
[ $result -eq 0 ] || exit $result
echo "success" > out/status.txt
