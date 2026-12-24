# Design-Review

Pro Screen prüfen:
- [ ] Hell und Dunkel
- [ ] Große Schrift (Accessibility-Größe), nichts abgeschnitten
- [ ] VoiceOver-Labels und sinnvolle Lesereihenfolge
- [ ] Tippflächen mindestens 44 pt
- [ ] Leerzustand, Ladezustand, Fehlerzustand
- [ ] Standardkomponenten und SF Symbols statt Nachbauten

## Grundlagen aus den HIG (nachgelesen am 24.12.2026)
- Kontrast mindestens 4,5:1 (bis 17 pt), auch in Dunkel. Zustände nie nur über Farbe zeigen.
- Akzentfarbe nur für Interaktives, nicht für normalen Text.
- Liquid Glass nur für Navigation und Bedienelemente, nicht in der Inhaltsebene. Leisten nicht mit eigenen Hintergründen belegen.
- Bei großer Schrift stapeln statt nebeneinander setzen, Text möglichst nicht abschneiden.
- Höchstens ein bis zwei auffällige Buttons pro Ansicht.

Quellen: developer.apple.com/design/human-interface-guidelines (color, typography, accessibility, lists-and-tables,
materials, buttons, steppers, loading), developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass

## Prüfstand (Commit 7b08c68, 24.12.2026)
Alle 55 Bilder angesehen, keines ist leer. Sie zeigen jeweils nur den oberen Bildschirmausschnitt.
VoiceOver und Tippflächen sind im Code geprüft, nicht am Gerät. Leerzustände gibt es nur in Hell und normaler Schrift,
Ausnahme ist `shopping-checked`.

Zeichen: ✓ geprüft und in Ordnung, F*n* siehe Finding, ? noch ungeprüft, – trifft nicht zu.

| Screen | Hell | Dunkel | Große Schrift | VoiceOver (Code) | Tippflächen (Code) | Leer / Laden / Fehler | Standardkomponenten |
|---|---|---|---|---|---|---|---|
| recipes | ✓ | ✓ | ✓ | ✓ | ✓ | Leer: ✓ | ✓ |
| recipes-image | ✓ | ? | ? | ✓ | ✓ | – | ✓ |
| week | ✓ | ✓ | ✓ | ✓ | ✓ | Leer: ✓ | ✓ |
| shopping | ✓ | ✓ | ✓ | ✓ | ✓ | Leer: F15 | ✓ |
| shopping-checked | ? verdeckt | ? verdeckt | F15 | ✓ | ✓ | Leer: F15 | ✓ |
| detail, detail-image | ✓ | ✓ | ✓ | ✓ | F13 | ? | ✓ |
| plan-sheet | ✓ | ✓ | ✓, F16 | ✓ | F13 | – | ✓ |
| edit | ✓ | ✓ | ✓ | ✓ | F13, F14 | – | ✓ |
| cook | ✓ | ✓ | ✓ | ✓ | ✓ | ? | ✓ |
| cook-timer | ✓ | ✓ | ✓ | ✓ | ✓ | – | ✓ |
| cook-running | ✓ | ✓ | ✓ | ✓ | ✓ | – | ✓ |
| cook-finished | F17 | F17 | F17 | ✓ | ✓ | – | ✓ |
| cook-machine | ✓ | ✓ | ✓ | ✓ | ✓ | – | ✓ |
| import | ✓ | ✓ | ✓ | ✓ | F8 | siehe import-loading, import-error | ✓ |
| import-loading | ✓ | ✓ | ✓ | ✓ | ✓ | Laden: ✓ | ✓ |
| import-preview | ✓ | ✓ | ✓ | ✓ | F13, F14 | – | ✓ |
| import-error | ✓ | ✓ | ✓ | ✓ | ✓ | Fehler: ✓ | ✓ |

Ohne brauchbares Bild und damit ungeprüft:
- Einkauf: Abschnitt „Erledigt“. In `shopping-checked` liegt „Backpapier“ hinter der Tab-Leiste, bei großer Schrift außerhalb des Bildes. Abgehakte Planzutaten mit Rezeptzeile fehlen ganz.
- Kochmodus: pausierter Timer, Timer anderer Schritte, Hinweis auf ausgeschaltete Mitteilungen, Abschluss, Zutaten-Sheet, Leerzustände.
- Planung: „Planung ändern“, Gericht auswählen, „Keine Treffer“, gelöschtes Rezept, Fehlerhinweise in Formularen.
- Teilen-Erweiterung.

Nur am Gerät prüfbar: Lesereihenfolge und Ansagen mit VoiceOver, tatsächliche Trefferflächen (auch F14), Haptik,
„Kontrast erhöhen“, „Transparenz reduzieren“, Lesbarkeit des Timers aus Entfernung, aktiver „Einsetzen“-Button,
letzte Zeile über der unteren Leiste.

## Findings
| Nr. | Schwere | Screen | Problem und Vorschlag | Zuständig | Status |
|---|---|---|---|---|---|
| F1 | blockiert | detail | Titel oben links angeschnitten. | planner | behoben, am Bild bestätigt |
| F2 | blockiert | detail | Play-Symbol auf „Kochen“ unsichtbar. | designer | behoben, gemessen 7,0:1 in Hell und Dunkel |
| F3 | sollte | detail, cook* | Akzenttext auf getönten Buttons zu schwach. | designer | behoben, gemessen mindestens 4,7:1 in Hell und Dunkel |
| F4 | blockiert | cook* | „Geeignet“ und „Nicht eindeutig“ zu blass. | cookmode | behoben, gemessen 21:1 (hell) und 17:1 (dunkel) |
| F5 | sollte | edit, import-preview | Leistentitel abgeschnitten. | planner, importer | behoben, am Bild bestätigt |
| F6 | sollte | import | „Rezept lesen“ sah deaktiviert wie aktiv aus. | importer | behoben, am Bild bestätigt |
| F7 | sollte | cook-timer, cook-machine | Trefferfläche von „Mitteilungen einschalten“ und Quellen nur texthoch. | cookmode | behoben im Code, am Gerät gegenprüfen |
| F8 | sollte | import | „Einsetzen“ ist weiter nur 34 pt hoch (gemessen), bei großer Schrift 53 pt. `.controlSize(.large)` hat nichts bewirkt und kann weg. Vorschlag: als Systemkomponente Ausnahme wie F13, da über dem HIG-Minimum von 28 pt. | importer, Entscheidung Lead | offen |
| F9 | kann | shopping | Rezeptzeile bei großer Schrift eingerückt. | planner | behoben, am Bild bestätigt |
| F10 | kann | cook-machine | „Dreh-richtung“ brach neben dem Wert um. | cookmode | behoben, am Bild bestätigt (Stufe; Drehrichtung teils verdeckt) |
| F11 | kann | edit, import-preview | VoiceOver nannte bei Menge und Einheit die Zutat nicht. | planner, importer | behoben im Code, am Gerät gegenprüfen |
| F12 | kann | week, shopping | Wochenwechsel wurde nicht angesagt. | planner | behoben im Code, am Gerät gegenprüfen |
| F13 | kann | detail, edit, import-preview, plan-sheet | Der System-Stepper ist 32 pt hoch, unter unserer 44-pt-Regel, über dem HIG-Minimum von 28 pt. | Lead | Ausnahme, vom Lead entschieden: System-Stepper bleibt |
| F14 | kann | edit, import-preview | Trefferfläche von Textfeldern und kurzer Einheit („g“) im Code nicht belegbar. | Nutzer | am Gerät prüfen |
| F15 | sollte | shopping (leer) | Bei großer Schrift ist der Titel des Leerzustands abgeschnitten: „Noch keine Zut…“. Titel in `EmptyState` und `ErrorState` darf jetzt in die Höhe wachsen. | designer | geändert, noch nicht gebaut, neuer Screenshot nötig |
| F16 | sollte | Planung ändern | Aus `plan-sheet-xl` abgeleitet, nicht abgebildet: „Einplanen“ passt gerade noch zwischen „Abbrechen“ und „Sichern“, das längere „Planung ändern“ wird voraussichtlich abgeschnitten. Wie bei F5 `xmark` mit Textlabel verwenden. Dabei „Sichern“ in „Speichern“ ändern, so heißt es in den anderen Formularen. | planner | offen |
| F17 | kann | cook-finished | Unter dem abgelaufenen Timer steht weiter „Der Timer bleibt aktiv, auch wenn du den Kochmodus verlässt.“ Nur bei laufendem Timer zeigen. | cookmode | offen |

Geprüft und kein Finding:
- „Sortieren und löschen“ schwebt über Zeilen. Das ist das normale Verhalten der unteren Leiste in iOS 26, die Zeilen lassen sich darunter hervorscrollen. Ob die letzte Zeile frei wird, ist am Gerät zu prüfen.
- `import-xl`: „Screenshot auswählen“ bricht unter das Symbol um. Nichts ist abgeschnitten, vermutlich das Standardverhalten von Listen-Labels bei Accessibility-Größen.
- Graue Nebentexte (`.secondary`) liegen in Hell bei 3,3:1 bis 4,0:1. Das ist die Systemfarbe, sie passt sich bei „Kontrast erhöhen“ an. Wichtige Angaben deshalb nicht in `.secondary` setzen.
