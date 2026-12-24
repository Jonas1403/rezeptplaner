#!/usr/bin/env bash
set -euo pipefail
UDID=$1
APP=com.jonasknaup.Rezeptplaner
xcrun simctl install "$UDID" DerivedData/Build/Products/Debug-iphonesimulator/Rezeptplaner.app

shot() { # name appearance textsize tab
  xcrun simctl ui "$UDID" appearance "$2"
  xcrun simctl ui "$UDID" content_size "$3"
  xcrun simctl terminate "$UDID" "$APP" 2>/dev/null || true
  xcrun simctl launch "$UDID" "$APP" -demoData -tab "$4" -AppleLanguages "(de)" -AppleLocale de_DE >/dev/null
  sleep 4
  xcrun simctl io "$UDID" screenshot "out/$1.png"
}

for tab in recipes week shopping; do
  shot "$tab-light" light large "$tab"
  shot "$tab-dark" dark large "$tab"
  shot "$tab-xl" light accessibility-large "$tab"
done
