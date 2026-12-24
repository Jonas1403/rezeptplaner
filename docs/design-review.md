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

## Abnahme (Commit 400fc98, 24.12.2026)
Erfüllt für alle abgebildeten Zustände, mit Einschränkungen. Kein damaliges Finding verlangt noch eine Änderung, neu sind F20 bis F22.

| Punkt der Checkliste | Ergebnis |
|---|---|
| Hell und Dunkel | erfüllt, `recipes-image`, `recipes-empty` und `week-empty` nur in Hell geprüft. Systemgrau und Systemrot liegen in Hell unter 4,5:1, siehe unten |
| Große Schrift | erfüllt, dieselben drei Bilder nur in normaler Schrift geprüft |
| VoiceOver | nur im Code geprüft, am Gerät offen |
| Tippflächen 44 pt | nicht durchgehend erfüllt: Ausnahmen F8 und F13, F7 und F14 am Gerät offen |
| Leer, Laden, Fehler | erfüllt, soweit abgebildet, Rest siehe „Ohne Bild“ |
| Standardkomponenten | erfüllt |

## Prüfstand (Commit 400fc98, 24.12.2026)
Alle 69 Bilder liegen vor, keines ist leer. `cook-ingredients` und `shopping-checked` einzeln angesehen und gemessen, die
übrigen per Pixelvergleich mit cce71f7 abgeglichen: keine Abweichung außer laufendem Timer und Ladeanimation. Die Bilder
zeigen nur einen Bildschirmausschnitt. VoiceOver und Tippflächen sind im Code geprüft, nicht am Gerät.

Zeichen: ✓ geprüft und in Ordnung, F*n* siehe Finding, A Ausnahme vom Lead (Vorgabe nicht erfüllt), ? noch ungeprüft, – trifft nicht zu.

| Screen | Hell | Dunkel | Große Schrift | VoiceOver (Code) | Tippflächen (Code) | Leer / Laden / Fehler | Standardkomponenten |
|---|---|---|---|---|---|---|---|
| recipes | ✓ | ✓ | ✓ | ✓ | ✓ | Leer: ✓ | ✓ |
| recipes-image | ✓ | ? | ? | ✓ | ✓ | – | ✓ |
| week | ✓ | ✓ | ✓ | ✓ | ✓ | Leer: ✓ | ✓ |
| shopping, shopping-empty | ✓ | ✓ | ✓ | ✓ | ✓ | Leer: ✓ | ✓ |
| shopping-checked | ✓ | ✓ | ✓ | ✓ | ✓ | – | ✓ |
| detail, detail-image | ✓ | ✓ | ✓ | ✓ | A (F13) | ? | ✓ |
| plan-sheet, meal-edit | ✓ | ✓ | ✓ | ✓ | A (F13) | – | ✓ |
| edit | ✓ | ✓ | ✓ | ✓ | A (F13), F14 | – | ✓ |
| cook | ✓ | ✓ | ✓ | ✓ | ✓ | ? | ✓ |
| cook-timer | ✓ | ✓ | ✓ | ✓ | ✓ | – | ✓ |
| cook-running, cook-paused | ✓ | ✓ | ✓ | ✓ | ✓ | – | ✓ |
| cook-finished | ✓ | ✓ | ✓ | ✓ | ✓ | – | ✓ |
| cook-ingredients | ✓ | ✓ | ✓ | ✓ | ✓ | Leer: ? | ✓ |
| cook-done | ✓ | ✓ | ✓ | ✓ | ✓ | – | ✓ |
| cook-machine | ✓ | ✓ | ✓ | ✓ | ✓ | – | ✓ |
| import | ✓ | ✓ | ✓ | ✓ | A (F8) | siehe import-loading, import-error | ✓ |
| import-loading | ✓ | ✓ | ✓ | ✓ | ✓ | Laden: ✓ | ✓ |
| import-preview | ✓ | ✓ | ✓ | ✓ | A (F13), F14 | – | ✓ |
| import-error | ✓ | ✓ | ✓ | ✓ | ✓ | Fehler: ✓ | ✓ |

Ohne Bild und damit ungeprüft:
- Rezepte: Liste mit echtem Bild in Dunkel und großer Schrift, Leerzustand von Rezepten und Woche in Dunkel und großer Schrift.
- Kochmodus: Timer anderer Schritte, Hinweis auf ausgeschaltete Mitteilungen, Leerzustände.
- Planung: Gericht auswählen, „Keine Treffer“, gelöschtes Rezept, Fehlerhinweise in Formularen.
- Teilen-Erweiterung.

Nur am Gerät prüfbar: Lesereihenfolge und Ansagen mit VoiceOver (auch F11, F12), tatsächliche Trefferflächen (auch F7, F14), Haptik,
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
| F8 | sollte | import | „Einsetzen“ (System-`PasteButton`) ist nur 34 pt hoch, unter unserer 44-pt-Regel, über dem HIG-Minimum von 28 pt. Bei großer Schrift 53 pt. `.controlSize(.large)` blieb wirkungslos und ist entfernt. | Lead | Ausnahme, vom Lead entschieden, 44 pt nicht erfüllt |
| F9 | kann | shopping | Rezeptzeile bei großer Schrift eingerückt. | planner | behoben, am Bild bestätigt |
| F10 | kann | cook-machine | „Dreh-richtung“ brach neben dem Wert um. | cookmode | behoben, am Bild bestätigt (Stufe; Drehrichtung teils verdeckt) |
| F11 | kann | edit, import-preview | VoiceOver nannte bei Menge und Einheit die Zutat nicht. | planner, importer | behoben im Code, am Gerät gegenprüfen |
| F12 | kann | week, shopping | Wochenwechsel wurde nicht angesagt. | planner | behoben im Code, am Gerät gegenprüfen |
| F13 | kann | detail, edit, import-preview, plan-sheet, meal-edit | Der System-Stepper ist 32 pt hoch, unter unserer 44-pt-Regel, über dem HIG-Minimum von 28 pt. | Lead | Ausnahme, vom Lead entschieden, 44 pt nicht erfüllt |
| F14 | kann | edit, import-preview | Trefferfläche von Textfeldern und kurzer Einheit („g“) im Code nicht belegbar. | Nutzer | offen, nur am Gerät prüfbar |
| F15 | sollte | shopping-empty | Titel des Leerzustands war bei großer Schrift abgeschnitten. | designer | behoben, an `shopping-empty-xl` bestätigt, `import-error-xl` unverändert vollständig |
| F16 | sollte | meal-edit, plan-sheet | „Planung ändern“ drohte bei großer Schrift abgeschnitten zu werden, „Sichern“ hieß anders als sonst. | planner | behoben, am Bild bestätigt |
| F17 | kann | cook-finished | „Der Timer bleibt aktiv, …“ stand auch unter dem abgelaufenen Timer. | cookmode | behoben, am Bild bestätigt (nur noch bei laufendem Timer) |
| F18 | kann | cook-ingredients | Der rote „Weiter“-Button schien durch das halbhohe Zutaten-Sheet. | cookmode | behoben, am Bild bestätigt in Hell, Dunkel und großer Schrift |
| F19 | sollte | shopping-checked | Das Bild zeigte „Erledigt“ und eigene Einträge nicht. | planner | behoben, am Bild bestätigt: abgehakte Planzutat mit Rezeptzeile, eigene Einträge offen und abgehakt, nichts abgeschnitten |
| F20 | sollte | detail, shopping, cook-ingredients | Mengen in Systemgrau, nur 3,7:1 in Hell. Jetzt `AppColor.secondaryText`, rechnerisch 6,5:1 auf Weiß und 7,7:1 auf Dunkelgrau. | designer | behoben im Code, am Bild offen |
| F21 | sollte | cook* | „Nicht eindeutig“ ist ein Urteil ohne Nutzen, auch „Geeignet“ sagt nicht, was zu tun ist. Regeln und Texte in `docs/motion.md`, Abschnitt 4. | cookmode | offen |
| F22 | sollte | cook-timer, cook-running, cook-paused, cook-finished | Timer jetzt mit Ring, die Karte ist dadurch höher. Prüfen, ob die Buttons über der unteren Leiste sichtbar bleiben. | designer | offen, neue Bilder nötig |

Bewegungen lassen sich an Standbildern nicht prüfen. Sie sind am Gerät anzusehen, auch mit „Bewegung reduzieren“.

Geprüft und kein Finding:
- „Sortieren und löschen“ schwebt über Zeilen. Das ist das normale Verhalten der unteren Leiste in iOS 26, die Zeilen lassen sich darunter hervorscrollen. Ob die letzte Zeile frei wird, ist am Gerät zu prüfen.
- `import-xl`: „Screenshot auswählen“ bricht unter das Symbol um. Nichts ist abgeschnitten, vermutlich das Standardverhalten von Listen-Labels bei Accessibility-Größen.
- „Erledigte eigene Einträge löschen“ steht in Systemrot, 3,6:1 in Hell und 4,9:1 in Dunkel. Das ist die Standardfarbe für löschende Aktionen und passt sich bei „Kontrast erhöhen“ an.
- Graue Nebentexte (`.secondary`) liegen in Hell bei 3,2:1 bis 4,0:1. Das ist die Systemfarbe, sie passt sich bei „Kontrast erhöhen“ an. Wichtige Angaben deshalb in `AppColor.secondaryText` setzen.
