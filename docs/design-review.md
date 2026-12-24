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

## Prüfstand (Commit 23fa7b6, 24.12.2026)
Bilder zeigen jeweils nur den oberen Bildschirmausschnitt. VoiceOver und Tippflächen sind im Code geprüft, nicht am Gerät.

Zeichen: ✓ geprüft und in Ordnung, F*n* siehe Finding, ? noch ungeprüft, – trifft nicht zu.

| Screen | Hell | Dunkel | Große Schrift | VoiceOver (Code) | Tippflächen (Code) | Leer / Laden / Fehler | Standardkomponenten |
|---|---|---|---|---|---|---|---|
| recipes | ✓ | ? Bild leer | ✓ | ✓ | ✓ | Leer: ? Bild leer | ✓ |
| week | ✓ | ✓ | ✓ | F12 | ✓ | Leer: ✓ | ✓ |
| shopping | ? Bild leer | ✓ | F9 | F12 | ✓ | Leer: ✓ | ✓ |
| detail | F1, F2, F3 | F1, F2 | F1, F2 | ✓ | F13 | ? | ✓ |
| edit | F5 | F5 | F5 | F11 | F13, F14 | – | ✓ |
| cook | F3, F4 | F4 | F4 | ✓ | ✓ | ? | ✓ |
| cook-timer | F3, F4 | F4 | F4 | ✓ | F7 | ? | ✓ |
| cook-machine | F3, F4 | F4 | F4, F10 | ✓ | F7 | – | ✓ |
| import | F6 | F6 | F6 | ✓ | F8 | Laden: ? | ✓ |
| import-preview | ✓ | ✓ | F5 | F11 | F13, F14 | – | ✓ |
| import-error | ✓ | ✓ | ✓ | ✓ | ✓ | Fehler: ✓ | ✓ |

Ohne Screenshot und damit ungeprüft: Einplanen und Ändern (`MealFormView`), Gericht auswählen, Zutaten im Kochmodus,
laufender, pausierter und abgelaufener Timer, Timer anderer Schritte, Hinweis auf ausgeschaltete Mitteilungen,
Abschluss des Kochmodus, Ladezustand des Imports, „Keine Treffer“, abgehakte Einkaufszeilen, Fehlerhinweise
in Formularen, Rezepte mit echtem Bild.

Nur am Gerät prüfbar: Lesereihenfolge und Ansagen mit VoiceOver, tatsächliche Trefferflächen, Haptik,
„Kontrast erhöhen“, „Transparenz reduzieren“, Lesbarkeit des Timers aus Entfernung, aktiver „Einsetzen“-Button.

## Findings
| Nr. | Schwere | Screen | Problem und Vorschlag | Zuständig | Status |
|---|---|---|---|---|---|
| F1 | blockiert | detail | Titel oben links angeschnitten. `listRowInsets(EdgeInsets())` legt ihn in die abgerundete Ecke der Listenzeile. Horizontal `Spacing.large`, vertikal `Spacing.small` als Einzug setzen. | planner | offen |
| F2 | blockiert | detail | Play-Symbol auf „Kochen“ in Hell unsichtbar (1:1), in Dunkel 2,7:1. Die Liste färbt Label-Symbole in der Akzentfarbe. `primaryActionStyle()` setzt das Symbol jetzt selbst auf Weiß. | designer | behoben, neuer Screenshot nötig |
| F3 | sollte | detail, cook* | Akzenttext auf getönten Buttons („Einplanen“, „Zurück“) in Hell nur 4,05:1. Akzentfarbe abgedunkelt, rechnerisch 4,7:1. | designer | behoben, neuer Screenshot nötig |
| F4 | blockiert | cook* | „Geeignet“ und „Nicht eindeutig“ nur 2,3:1 (hell) und 2,9:1 (dunkel). `.secondary` ist im Label der `DisclosureGroup` relativ zur Akzentfarbe. `Color.primary` verwenden. | cookmode | offen |
| F5 | sollte | edit, import-preview | Leistentitel abgeschnitten: „Rezept bear…“, bei großer Schrift „Reze…“ und „Rezept…“. Kürzer benennen („Bearbeiten“, „Prüfen“) und Abbrechen/Schließen als Symbol `xmark` mit Textlabel. | planner, importer | offen |
| F6 | sollte | import | „Rezept lesen“ sieht deaktiviert wie aktiv aus (21:1). Zeile bei `!model.canImport` auf `opacity(0.4)` setzen. | importer | offen |
| F7 | sollte | cook-timer, cook-machine | `minHeight` liegt außen an Button und Link, die Trefferfläche bleibt texthoch: „Mitteilungen einschalten“, Quellen-Links. „Quellen“ hat gar keine Mindesthöhe. Rahmen und `contentShape` ins Label ziehen. | cookmode | offen |
| F8 | sollte | import | „Einsetzen“ ist nur etwa 34 pt hoch, der äußere Rahmen vergrößert den Button nicht. `.controlSize(.large)` setzen. | importer | offen |
| F9 | kann | shopping | Bei großer Schrift ist die Rezeptzeile gegenüber dem Namen eingerückt, `originInset` skaliert anders als das Symbol. `IngredientRow(detail:)` nutzen, `originInset` entfällt. | planner | Baustein fertig, Umbau offen |
| F10 | kann | cook-machine | Bei großer Schrift bricht „Dreh-richtung“ neben dem Wert um. Name und Wert bei Accessibility-Größen stapeln. | cookmode | offen |
| F11 | kann | edit, import-preview | VoiceOver liest in jeder Zutatenzeile nur „Menge“ und „Einheit“. Zutat ergänzen: `.accessibilityLabel("Menge, \(field.name)")`. | planner, importer | offen |
| F12 | kann | week, shopping | Nach „Nächste Woche“ sagt VoiceOver die neue Woche nicht an. `.accessibilityValue(week.title())` an beide Pfeile. | planner | offen |
| F13 | kann | detail, edit, import-preview | Der System-Stepper ist 32 pt hoch, unter unserer 44-pt-Regel, über dem HIG-Minimum von 28 pt. Kein Nachbau, da Standardkomponente. | Lead | Ausnahme bestätigen |
| F14 | kann | edit, import-preview | Trefferfläche von Textfeldern und kurzer Einheit („g“) im Code nicht belegbar. | Nutzer | am Gerät prüfen |

Geprüft und kein Finding:
- „Sortieren und löschen“ schwebt über Zeilen. Das ist das normale Verhalten der unteren Leiste in iOS 26, die Zeilen lassen sich darunter hervorscrollen. Ob die letzte Zeile frei wird, ist am Gerät zu prüfen.
- `import-xl`: „Screenshot auswählen“ bricht unter das Symbol um. Nichts ist abgeschnitten, vermutlich das Standardverhalten von Listen-Labels bei Accessibility-Größen.
- Graue Nebentexte (`.secondary`) liegen in Hell bei 3,3:1 bis 4,0:1. Das ist die Systemfarbe, sie passt sich bei „Kontrast erhöhen“ an. Wichtige Angaben deshalb nicht in `.secondary` setzen.
