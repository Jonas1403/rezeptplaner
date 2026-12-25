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

## Abnahme (Commit 25bead9, 25.12.2026)
Erfüllt für alle abgebildeten Zustände, mit Einschränkungen. F20 bis F27 sind an den Bildern bestätigt. Die Live-Aktivität ist
kompakt, ausgeklappt und in der Mitteilungszentrale lesbar, offen sind dort nur F28 und F29 („kann“). Der echte
Sperrbildschirm, die minimale Insel, der Ablauf und alle Bewegungen sind nicht geprüft.

| Punkt der Checkliste | Ergebnis |
|---|---|
| Hell und Dunkel | erfüllt, graue Nebentexte in Hell jetzt mindestens 4,7:1 (gemessene Texte). Platzhalter in Eingabefeldern und Systemrot liegen darunter, siehe unten, „Pause“ in der Mitteilungszentrale knapp (F28). `recipes-image`, `recipes-empty` und `week-empty` nur in Hell geprüft |
| Große Schrift | erfüllt im sichtbaren Ausschnitt, dieselben drei Bilder und die Live-Aktivität nur in normaler Schrift geprüft |
| VoiceOver | am Gerät offen, neue Teile nicht erneut im Code geprüft |
| Tippflächen 44 pt | nicht durchgehend erfüllt: Ausnahmen F8 und F13, F7 und F14 am Gerät offen |
| Leer, Laden, Fehler | erfüllt, soweit abgebildet, Rest siehe „Ohne Bild“ |
| Standardkomponenten | erfüllt |

## Prüfstand (Commit 25bead9, 25.12.2026)
Zu 25bead9 nur die vier neuen Bilder der Live-Aktivität angesehen und gemessen. Seit 81800c3 haben sich nur UI-Test, CI-Skript
und dieses Dokument geändert, die übrigen Angaben gelten daher weiter:
Zu aa0a8d1 alle 71 Bilder und die 15 Bilder der UI-Tests angesehen. Zu 81800c3 die von F23 bis F26 betroffenen hellen Bilder
und die UI-Test-Bilder erneut angesehen, Kontraste an ausgewählten Texten in Hell und Dunkel gemessen. Die Bilder in Hell,
Dunkel und großer Schrift per Pixelvergleich abgeglichen: keine verschobenen Inhalte, größere Abweichungen nur bei laufendem Timer
und Ladeanimation (Startbild nicht verglichen). Die Bilder zeigen nur einen Bildschirmausschnitt. Die Spalten VoiceOver und Tippflächen stammen aus der Codeprüfung zu
400fc98 und decken die seitdem geänderten Teile nicht ab.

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
- Kochmodus: Timer anderer Schritte, Hinweis „Die Restzeit ist geschätzt, …“, Hinweis auf ausgeschaltete Mitteilungen, Leerzustände.
- Live-Aktivität: echter Sperrbildschirm, minimale Insel, Ablauf und Alarm, große Schrift, fertiger Pausezustand (das Bild
  „Dynamic Island nach Pause“ liegt mitten im Übergang), Pause in der Mitteilungszentrale, andere Hintergrundbilder.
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
| F20 | sollte | detail, shopping, cook-ingredients | Mengen in Systemgrau, nur 3,7:1 in Hell. Jetzt `AppColor.secondaryText`, rechnerisch 6,5:1 auf Weiß und 7,7:1 auf Dunkelgrau. | designer | behoben, gemessen in Hell 6,5:1 (detail, shopping) und 4,7:1 (cook-ingredients auf grauem Sheet), in Dunkel mindestens 6,3:1 |
| F21 | sollte | cook* | „Nicht eindeutig“ ist ein Urteil ohne Nutzen, auch „Geeignet“ sagt nicht, was zu tun ist. Regeln und Texte in `docs/motion.md`, Abschnitt 4. | cookmode | behoben, am Bild bestätigt: Schritt ohne Gerätebezug ohne Karte, sonst konkrete Kopfzeile, nichts abgeschnitten |
| F22 | sollte | cook-timer, cook-running, cook-paused, cook-finished | Timer jetzt mit Ring, die Karte ist dadurch höher. Prüfen, ob die Buttons über der unteren Leiste sichtbar bleiben. | designer | behoben, am Bild bestätigt: alle Timer-Buttons frei über der Leiste, bei großer Schrift Balken statt Ring. Der Beginn der Karte darunter liegt teils hinter der Leiste und ist scrollbar |
| F23 | sollte | recipes, detail, cook*, cook-done, shopping-empty, import-error | Graue Texte der gemeinsamen Komponenten in Hell zu schwach: Schrittzähler 3,3:1, Schrittnummer 4,0:1, Kartenangaben 3,4:1, Beschreibung in Leer- und Fehlerzustand 3,3:1 bis 3,4:1. Jetzt `AppColor.secondaryText`. | designer | behoben, gemessen in Hell: Schrittzähler 5,8:1, Schrittnummer und Kartenangaben 6,5:1, Beschreibungen 5,8:1 bis 6,5:1 |
| F24 | sollte | cook-running, cook-machine, cook-ingredients | Timerhinweis und Sicherheits-Fußnote der Karte 3,4:1, Kopf „Für 4 Portionen“ 3,2:1 in Hell. `AppColor.secondaryText` setzen, beim Kopf als eigener `header`. | cookmode | behoben, gemessen in Hell: Timerhinweis und Fußnote 6,5:1, Kopf 5,3:1. Der Hinweis zur geschätzten Restzeit ist nur im Code geändert |
| F25 | sollte | shopping*, week, detail | Fußzeile „Eigene Einträge …“ 3,3:1, Zeitraum und Portionen 4,0:1 in Hell. `AppColor.secondaryText` setzen, ebenso bei den übrigen `.secondary`-Texten und Fußzeilen in Planner. | planner | behoben, gemessen in Hell: Fußzeile 5,8:1, Zeitraum und Portionen 6,5:1. „Umgerechnet. …“ liegt im Bild hinter der Leiste, übrige Stellen ohne Bild nur im Code geändert |
| F26 | sollte | import, import-preview | Fußzeilen unter „Link oder Text“ und „Screenshot“ 3,3:1 in Hell. `AppColor.secondaryText` setzen, ebenso bei „Min.“ in der Vorschau. | importer | behoben, gemessen in Hell: beide Fußzeilen 5,8:1. „Min.“ ist ohne Bild, nur im Code geändert |
| F27 | sollte | Dynamic Island (UI-Test) | Die kompakte Insel war im Bild zu 81800c3 leer, das Bild war zu früh aufgenommen. | Lead | behoben, am Bild bestätigt: Der Test wartet auf den Inhalt und prüft ihn. Symbol 9,6:1, Restzeit 21:1, nichts abgeschnitten |
| F28 | kann | Live-Aktivität, Mitteilungszentrale | „Pause“ (15 pt, halbfett) in Akzentfarbe auf getöntem, durchscheinendem Button: 4,4:1, knapp unter 4,5:1 und vom Hintergrundbild abhängig. In der Insel 5,4:1. Vorschlag: Beschriftung in `.primary`, Tönung behalten. | cookmode | offen |
| F29 | kann | Dynamic Island ausgeklappt | Beim Pausieren rücken Balken und Buttons etwa 6 pt nach oben, die Insel wird flacher. Vermutlich hält der laufende Balken Platz für seine leere Beschriftung frei, nicht belegt. Am Gerät ansehen, bei Bedarf dem Balken eine feste Höhe geben. | cookmode | offen |

Bewegungen lassen sich an Standbildern nicht prüfen. Sie sind am Gerät anzusehen, auch mit „Bewegung reduzieren“.
Pausieren aus der ausgeklappten Insel dauerte im CI-Simulator rund 18 Sekunden (Angabe des Leads). Am Gerät prüfen, ob es sofort reagiert.

Geprüft und kein Finding:
- „Sortieren und löschen“ schwebt über Zeilen. Das ist das normale Verhalten der unteren Leiste in iOS 26, die Zeilen lassen sich darunter hervorscrollen. Ob die letzte Zeile frei wird, ist am Gerät zu prüfen.
- `import-xl`: „Screenshot auswählen“ bricht unter das Symbol um. Nichts ist abgeschnitten, vermutlich das Standardverhalten von Listen-Labels bei Accessibility-Größen.
- „Erledigte eigene Einträge löschen“ steht in Systemrot, 3,5:1 in Hell und 4,9:1 in Dunkel. Das ist die Standardfarbe für löschende Aktionen und passt sich bei „Kontrast erhöhen“ an.
- Graue Nebentexte stehen in `AppColor.secondaryText` statt `.secondary`: gemessen mindestens 4,7:1 in Hell und 6,3:1 in Dunkel. Das Systemgrau lag in Hell bei 3,2:1 bis 4,0:1 und reicht für kleinen Text nicht. `.secondary` steht nur noch an zwei dekorativen Timersymbolen und in der Live-Aktivität bei „Schritt 2“: dort 6,1:1 auf der dunklen Karte der Mitteilungszentrale, kein Änderungsbedarf.
- Platzhalter in Eingabefeldern haben die Systemfarbe und liegen unter 4,5:1: „Link oder Rezepttext“ und „Eigener Eintrag“ 1,7:1 in Hell und 2,5:1 in Dunkel, Suchfeld 3,1:1 in Hell. Belassen, weil es Standardkomponenten sind und Überschrift oder Symbol den Zweck zeigen.
- Die Zustandsfarben des Timers reichen aus: „Pausiert“ 6,2:1 in Hell und 9,9:1 in Dunkel, „Fertig“ 5,4:1 und 9,1:1.
- Live-Aktivität in der Mitteilungszentrale: Rezept, Schritt, Restzeit, Balken und beide Buttons vollständig, Texte außer „Pause“ (F28) mindestens 6,1:1. Ausgeklappte Insel: Texte mindestens 5,4:1, Buttons rund 46 pt hoch, nichts abgeschnitten.
