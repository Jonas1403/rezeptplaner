#!/usr/bin/env bash
# Screenshots aller Screens: hell, dunkel und in Accessibility-Schriftgröße.
set -euo pipefail
UDID=$1
APP=com.jonasknaup.Rezeptplaner
MIN_BYTES=100000 # leer etwa 75 kB, echte Screens ab etwa 130 kB
xcrun simctl install "$UDID" DerivedData/Build/Products/Debug-iphonesimulator/Rezeptplaner.app

shot() { # name appearance textsize launch-argumente...
  local name=$1 appearance=$2 size=$3
  shift 3
  xcrun simctl ui "$UDID" appearance "$appearance"
  xcrun simctl ui "$UDID" content_size "$size"
  xcrun simctl terminate "$UDID" "$APP" 2>/dev/null || true
  xcrun simctl launch "$UDID" "$APP" "$@" -AppleLanguages "(de)" -AppleLocale de_DE >/dev/null
  # Der Runner startet die App manchmal langsam. Ein leeres Bild ist sehr klein, dann noch einmal aufnehmen.
  for _ in 1 2 3 4 5; do
    sleep 4
    xcrun simctl io "$UDID" screenshot "out/$name.png"
    [ "$(stat -f %z "out/$name.png")" -gt "$MIN_BYTES" ] && return
  done
  echo "Screenshot $name ist leer geblieben" | tee -a out/errors.txt
  return 1
}

variants() { # name launch-argumente...
  local name=$1
  shift
  shot "$name-light" light large "$@"
  shot "$name-dark" dark large "$@"
  shot "$name-xl" light accessibility-large "$@"
}

# Der erste Start nach dem Booten kann auf langsamen Runnern lange dauern. Einmal abwarten, ohne neu zu starten:
# Bleibt die App leer, hängt sie wirklich. Dann zeigt out/hang.txt, wo.
warm_up() {
  local start=$SECONDS
  xcrun simctl launch "$UDID" "$APP" -demoData >/dev/null
  while [ $((SECONDS - start)) -lt 150 ]; do
    sleep 3
    xcrun simctl io "$UDID" screenshot out/warm-up.png 2>/dev/null
    if [ "$(stat -f %z out/warm-up.png)" -gt "$MIN_BYTES" ]; then
      echo "Erster Start: Inhalt nach $((SECONDS - start)) s" | tee out/warm-up.txt
      rm out/warm-up.png
      return
    fi
  done
  echo "App zeigt 150 s nach dem ersten Start keinen Inhalt" | tee -a out/errors.txt
  sample Rezeptplaner 3 -file out/hang.txt >/dev/null 2>&1 || true
  return 1
}
warm_up

# Startbildschirm: Die App wartet auf einen Debugger, deshalb bleibt er stehen.
launch_screen() { # appearance
  xcrun simctl ui "$UDID" appearance "$1"
  xcrun simctl terminate "$UDID" "$APP" 2>/dev/null || true
  xcrun simctl launch --wait-for-debugger "$UDID" "$APP" >/dev/null
  sleep 4
  xcrun simctl io "$UDID" screenshot "out/launch-$1.png"
  xcrun simctl terminate "$UDID" "$APP" 2>/dev/null || true
  # Sonst hielte shot() den Startbildschirm für einen fertigen Screen.
  if [ "$(stat -f %z "out/launch-$1.png")" -gt "$MIN_BYTES" ]; then
    echo "launch-$1 ist größer als MIN_BYTES" | tee -a out/errors.txt
    return 1
  fi
}
launch_screen light
launch_screen dark

for tab in recipes week shopping; do
  variants "$tab" -demoData -tab "$tab"
  [ "$tab" = shopping ] || shot "$tab-empty" light large -emptyStore -tab "$tab"
done
for screen in detail edit cook cook-timer import import-preview import-error import-loading; do
  variants "$screen" -demoData -screen "$screen"
done
# Schritt "Fein pürieren": Karte mit belegten Werten, aufgeklappt.
variants cook-machine -demoData -screen cook-machine -expandMonsieurCuisine YES
variants cook-running -demoData -screen cook-timer -screenshotTimer running
variants cook-finished -demoData -screen cook-timer -screenshotTimer finished
variants detail-image -demoData -demoImage -screen detail
variants plan-sheet -demoData -screen detail -showPlanSheet YES
variants shopping-empty -emptyStore -tab shopping
variants shopping-checked -demoData -demoManualItems -tab shopping -scrollToEnd YES
variants meal-edit -demoData -tab week -showEditMealSheet YES
variants cook-paused -demoData -screen cook-timer -screenshotTimer paused
variants cook-ingredients -demoData -screen cook -showIngredientsSheet YES
variants cook-done -demoData -screen cook -showCookingFinished YES
shot recipes-image light large -demoData -demoImage -tab recipes
