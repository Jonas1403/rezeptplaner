#!/usr/bin/env bash
# Screenshots aller Screens: hell, dunkel und in Accessibility-Schriftgröße.
set -euo pipefail
UDID=$1
APP=com.jonasknaup.Rezeptplaner
xcrun simctl install "$UDID" DerivedData/Build/Products/Debug-iphonesimulator/Rezeptplaner.app

shot() { # name appearance textsize launch-argumente...
  local name=$1 appearance=$2 size=$3
  shift 3
  xcrun simctl ui "$UDID" appearance "$appearance"
  xcrun simctl ui "$UDID" content_size "$size"
  xcrun simctl terminate "$UDID" "$APP" 2>/dev/null || true
  xcrun simctl launch "$UDID" "$APP" "$@" -AppleLanguages "(de)" -AppleLocale de_DE >/dev/null
  sleep 4
  xcrun simctl io "$UDID" screenshot "out/$name.png"
}

variants() { # name launch-argumente...
  local name=$1
  shift
  shot "$name-light" light large "$@"
  shot "$name-dark" dark large "$@"
  shot "$name-xl" light accessibility-large "$@"
}

for tab in recipes week shopping; do
  variants "$tab" -demoData -tab "$tab"
  shot "$tab-empty" light large -emptyStore -tab "$tab"
done
for screen in detail edit cook cook-timer import import-preview import-error; do
  variants "$screen" -demoData -screen "$screen"
done
# Schritt "Fein pürieren": Karte mit belegten Werten, aufgeklappt.
variants cook-machine -demoData -screen cook-machine -expandMonsieurCuisine YES
