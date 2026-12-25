# Bewegung, Live-Aktivität und Gerätehinweise

Verbindlicher Entwurf. Grundlage: HIG „Motion“ und „Live Activities“, nachgelesen am 24.12.2026.

## 1. Live-Aktivität des Küchentimers (cookmode, `TimerWidget/`)

Zeigt in jeder Form zuerst die Restzeit, dann wofür sie gilt. Daten: `CookTimerMetadata` und `AlarmPresentationState.mode`.

| Form | Inhalt |
|---|---|
| Sperrbildschirm | Oben links Rezepttitel (`headline`, eine Zeile), darunter „Schritt 3“ (`subheadline`, `.secondary`). Rechts Restzeit (`AppFont.timer`, eine Zeile, `minimumScaleFactor(0.6)`). Darunter Fortschrittsbalken, darunter die Buttons. |
| Expanded | `leading`: Symbol `timer` und „Schritt 3“. `trailing`: Restzeit (`title2`, halbfett, rechtsbündig). `bottom`: Rezepttitel, Balken, Buttons. |
| Compact | `leading`: Symbol. `trailing`: Restzeit in `caption`, halbfett, feste Höchstbreite von etwa 52 pt, ab einer Stunde etwa 60 pt. |
| Minimal | Restzeit als Ring (`ProgressView(timerInterval:)`, `.circular`) mit Symbol darin. Keine Ziffern, sie wären zu klein. |

**Zustände**

| Modus | Symbol | Restzeit | Balken | Buttons (Sperrbildschirm, Expanded) |
|---|---|---|---|---|
| `.countdown` | `timer` | `Text(timerInterval: start...fireDate, countsDown: true)` | `ProgressView(timerInterval: start...fireDate, countsDown: true)`, ohne Beschriftung | „Pause“ (`pause.fill`), „Abbrechen“ (`xmark`) |
| `.paused` | `pause.fill` | fester Text aus `DurationText.clock` | `ProgressView(value:)`, steht still | „Fortsetzen“ (`play.fill`), „Abbrechen“ (`xmark`) |
| `.alert` | `bell.fill` | „Fertig“ | keiner | keine eigenen, „Stopp“ liefert das System |

- `start` ist immer `fireDate - totalCountdownDuration`. Nur so springt der Balken nach einer Pause nicht auf voll.
  Restzeit in Pause: `totalCountdownDuration - previouslyElapsedDuration`.
- `Text(timerInterval:)` nimmt sonst die ganze Breite ein: immer `monospacedDigit()`, `multilineTextAlignment(.trailing)` und eine Höchstbreite setzen.
- Buttons: beide mit Text und Symbol, mindestens 44 pt hoch, gleich breit nebeneinander, „Pause“/„Fortsetzen“ links. „Abbrechen“ ist
  neutral grau statt rot. Passt die Höhe von 160 pt nicht, zuerst den Balken weglassen, nie die Buttons verkleinern.
- Farben: Symbol, Balken und Keyline in `AppColor.accent`, in Pause `AppColor.warning`, bei Ablauf `AppColor.success`. Die Insel ist immer
  schwarz, deshalb dort Dunkel erzwingen (`.environment(\.colorScheme, .dark)`). Text in `.primary`, Hintergrund des Systems, Rand 14 pt.
- Der Zustand steht nie nur in der Farbe: „Pausiert“ ergänzt auf dem Sperrbildschirm „Schritt 3“ zu „Schritt 3 · Pausiert“.
- VoiceOver: ein Element „Linsensuppe, Schritt 3, Timer läuft“ mit der Restzeit als Wert, Buttons einzeln. In Compact und Minimal bekommt das Symbol
  das Label „Küchentimer“.
- Antippen öffnet die App. Ein Sprung zum Schritt ist nicht Teil dieses Entwurfs.
- Bewegung: nur `contentTransition(.numericText(countsDown: true))` an der Restzeit und `contentTransition(.symbolEffect(.replace))` am
  Symbol. Im Always-On-Zustand läuft nichts davon, die Anzeige muss auch ohne stimmen.
- Titel der Systemmeldung bei Ablauf: „Linsensuppe, Schritt 3: Timer abgelaufen“.

## 2. Regeln für Bewegung

- Bewegung erklärt Ursache, Richtung oder Zustand. Wo sie das nicht tut, entfällt sie.
- Häufige Aktionen warten nie: Der Zustand ändert sich sofort, Schreiben und Speichern werden nicht verzögert, jede Bewegung ist unterbrechbar.
  Warten darf nur das Umsortieren einer Liste, damit sie nicht unter dem Finger verrutscht (Einkauf).
- Nur `Motion.quick` (0,2 s) und `Motion.standard` (0,3 s) aus DesignSystem. Ausnahmen: Timerring (linear, 1 s) und Systemübergänge.
- „Bewegung reduzieren“: `withAnimation(reduceMotion ? nil : Motion.standard)` mit `@Environment(\.accessibilityReduceMotion)`.
  `directionalTransition`, `rollingNumber` und die Komponenten berücksichtigen die Einstellung selbst.
- Information steht nie nur in der Bewegung. VoiceOver-Ansagen und Fokus bleiben, wie sie sind.
- Kein verzögerter Start, keine Animation nach dem Startbildschirm, keine Animation beim ersten Erscheinen eines Screens
  (einzige Ausnahme: „Guten Appetit!“).

## 3. Bewegungen je Screen

„Baustein“ heißt: steckt schon in DesignSystem, nichts zu tun.

| Screen | Auslöser | Animation / API | Bewegung reduzieren | Besitzer |
|---|---|---|---|---|
| Kochmodus | Weiter, Zurück, Sprung über die Timerleiste | `ZStack { page.id(index).directionalTransition(direction) }`, Wechsel in `withAnimation(Motion.standard)`. Neue Seite kommt aus der Blätterrichtung, alte blendet aus. | Baustein, Wechsel ohne Verschiebung | cookmode |
| Kochmodus | derselbe Wechsel | Fortschrittsbalken wächst oder schrumpft. Er muss dafür außerhalb der Seite mit `.id` stehen, z. B. in `safeAreaBar(edge: .top)`. | springt | cookmode |
| Kochmodus | letzter Schritt fertig | „Guten Appetit!“ im selben `ZStack`, Richtung vorwärts, `EmptyState(…, bouncesOnAppear: true)`. | Baustein, Symbol steht | cookmode |
| Timer | jede Sekunde | Ring leert sich gleichmäßig, Ziffern rollen abwärts. | Baustein, springt je Sekunde | designer |
| Timer | Start, Pause, Fortsetzen, Ablauf | Statussymbol wechselt per `.replace`, bei Ablauf schließt sich der Ring grün und das Symbol federt einmal. | Baustein, Wechsel ohne Bewegung | designer |
| Timer | derselbe Wechsel | Buttons überblenden: `.animation(reduceMotion ? nil : Motion.standard, value: state)` am Button-Bereich. | springt | cookmode |
| Timerleiste | Timer kommt dazu oder fällt weg | `.transition(.move(edge: .bottom).combined(with: .opacity))`, animiert über die Liste der IDs. | nur die ganze Leiste blendet ein und aus, einzelne Einträge springen | cookmode |
| Timerleiste | Sekunde, Ablauf | Text mit `rollingNumber(trigger: remaining, countsDown: true)`, Symbol mit `.contentTransition(.symbolEffect(.replace))`. Abgelaufene rücken animiert nach vorn. | springt | cookmode |
| Rezepte → Detail | Karte antippen | Karte: `.matchedTransitionSource(id: recipe.id, in: namespace)` mit `clipShape` und `Radius.card`. Ziel: `.navigationTransition(.zoom(sourceID: recipe.id, in: namespace))`. Nur hier, nicht aus dem Wochenplan. | regelt das System | planner |
| Detail | Portionen ändern | Mengen und Portionszahl rollen. | Baustein, springt | designer |
| Einkauf | Abhaken, Haken entfernen | Häkchen und Durchstreichen sofort an Ort und Stelle (Baustein), Daten sofort gespeichert. Die Zeile wandert erst 0,5 s nach dem letzten Tipp mit `Motion.standard` nach „Erledigt“ oder zurück. Jeder weitere Tipp beginnt die Wartezeit neu, ein Wochenwechsel beendet sie. Gilt auch für eigene Einträge. | wandert sofort, ohne Wartezeit und Bewegung | planner |
| Einkauf | Eintrag hinzufügen, löschen | `withAnimation(Motion.standard)` um Änderung und `save()`. | springt | planner |
| Woche, Einkauf | Wochenwechsel | Nur Titel und Zeitraum im `WeekSwitcher`: `ZStack { texte.id(week.start).directionalTransition(direction) }.clipped()`, Animation `Motion.quick` nur an diesem `ZStack`. Die Liste wechselt sofort. „Zur aktuellen Woche“ berechnet die Richtung aus dem Datum. VoiceOver-Element bleibt der äußere Container. | Baustein, Wechsel ohne Verschiebung | planner |
| Woche | Gericht einplanen, verschieben, entfernen | `withAnimation(Motion.standard)` um Änderung und Speichern. | springt | planner |
| Import | Laden → Vorschau oder Fehler | Weiterer Inhalt per `directionalTransition(.forward)`, „Zurück zur Eingabe“ und „Import abbrechen“ mit `.backward`. `ZStack` um den `switch`, `.animation(…, value: model.phase)`. | Baustein, Wechsel ohne Verschiebung | importer |
| Import | Laden | `LoadingState("Rezept wird gelesen …", systemImage: "text.viewfinder")`, Symbol atmet. | Baustein, normaler Ladekreisel | importer |
| Rezeptbild | Bild fertig geladen | Blendet über den Platzhalter. | Baustein, erscheint sofort | designer |

**Geschätzte Restzeit** (cookmode): Hat das System einen Wechsel, aber noch keine Zeit gemeldet, steht unter dem Timer „Die Restzeit ist geschätzt, bis
das System sie meldet.“ In der Timerleiste steht „ca.“ vor der Zeit, VoiceOver sagt „etwa“. Ein geschätzter Timer gilt nie als abgelaufen.

Richtung immer **vor** `withAnimation` setzen. Die alte Seite verschiebt sich bewusst nicht: SwiftUI kennt für sie noch die vorige Richtung.

**Haptik**, nur an zwei Stellen:
- Timer abgelaufen: `.success` (vorhanden, cookmode). Entfällt, wenn der Ablauf schon als Systemalarm gemeldet wird.
- Zutat abhaken: `.sensoryFeedback(.impact(weight: .light), trigger:)`, nur beim Abhaken, nicht beim Entfernen des Hakens (planner).

## 4. Monsieur-Cuisine-Karte ohne „Nicht eindeutig“ (cookmode)

Die Kopfzeile nennt Werte oder sagt, was zu tun ist. „Geeignet“, „Nicht geeignet“ und „Nicht eindeutig“ entfallen ersatzlos.
Hat die Karte nichts Hilfreiches, erscheint sie nicht.

### Reihenfolge der Regeln
Erst alle Teilsätze auswerten, dann gilt die erste passende Zeile. Der bisherige vorzeitige Abbruch bei einer Verneinung entfällt, sonst
verdeckt sie Warnungen aus anderen Teilsätzen. „Arbeitsgänge“ meint die Liste nach dem Zusammenfassen (Rühren gehört zum Garen usw.).

**Ort:** Garen nach Ofen, Grill, Mikrowelle oder Pfanne gehört zu diesem Ort und zählt nicht als Arbeitsgang für das Gerät.
- Ofen, Grill und Mikrowelle gelten auch über das Satzende hinaus, bis ein Teilsatz eine eigene Zutat nennt („Auflauf backen. Soße köcheln
  lassen.“). Ein Rückbezug wie „darin“ oder „dazugeben“ hält den Ort trotz neuer Zutat.
- Die Pfanne gilt bis zum Satzende auch für die nächste Zutat, danach wie die anderen Orte.
- Ein neuer Ort (Topf, Mixbehälter) oder „aus dem Ofen nehmen“ beendet den alten sofort. „Vorheizen“ legt noch keinen fest.
- Ausnahme Kochen: Es bleibt nach Ofen und Grill ein Arbeitsgang für das Gerät, nach der Pfanne nur, wenn sie nicht im selben Teilsatz steht.

| Nr. | Fall | Kopfzeile | Symbol | Text in der Karte |
|---|---|---|---|---|
| 1 | Rezepteinstellung verletzt Grenzen (`recipeProblems`), egal in welchem Fall | „Einstellung im Rezept nicht übernehmen“ | `exclamationmark.triangle` | Verstöße wie bisher, danach der Inhalt des Falls, der sonst gälte. Wäre die Karte sonst ausgeblendet, nur die Verstöße. |
| 2 | zu hart (Knochen, Muskatnuss) | „Nicht im Gerät zerkleinern“ | `exclamationmark.triangle` | bisheriger Grund |
| 3 | Frittieren | „Nicht im Gerät frittieren“ | `exclamationmark.triangle` | bisheriger Grund |
| 4 | über 130 °C, nicht im Ofen | „Nicht im Gerät: über 130 °C nötig“ (Zahl aus `maxTemperature`) | `exclamationmark.triangle` | bisheriger Grund |
| 5 | nicht rühren, aber Garen | „Im Topf garen: Das Messer rührt mit“ | `exclamationmark.triangle` | bisheriger Grund |
| 6 | Pfanne, scharf anbraten | „In der Pfanne zubereiten“ | `frying.pan` | bisheriger Grund |
| 7 | „nicht“ oder „ohne“ im Teilsatz mit Arbeitsgang, ohne Hindernis in diesem Teilsatz | „Einstellung selbst wählen“ | `hand.raised` | „Im Schritt steht „nicht“ oder „ohne“. Das kann die App nicht sicher deuten und schlägt deshalb keine Werte vor.“ |
| 8 | verschiedene Arbeitsgänge | „Einzeln einstellen: Zerkleinern, Sanftes Garen“ (Titel ohne Dopplung, in Textreihenfolge) | `list.bullet` | „Der Schritt enthält mehrere Arbeitsgänge. Stelle jeden einzeln ein.“ Sind Teile nicht machbar, deren Grund dazu. |
| 9 | ein Arbeitsgang, daneben Ofen, Grill, Mikrowelle oder Schneiden | „Im Gerät nur: Kneten“ | `circle.lefthalf.filled` | „Den Rest erledigst du ohne das Gerät.“ und der Grund des anderen Teils |
| 10 | genau ein Arbeitsgang | Werte, siehe unten | `dial.medium` | Einstellungen wie bisher |
| 11 | alles andere: nur Ofen, Grill oder Mikrowelle, nur Schneiden, Handarbeit, Warten, kein Arbeitsgang, leerer Text | **keine Karte** | – | – |

- Fälle 2 bis 6 gelten auch, wenn der Schritt daneben machbare Arbeitsgänge enthält. Dann ergänzt der Text: „Im Gerät möglich: Kneten.“
- Mehrere Hindernisse: das oberste aus 2 bis 6 bestimmt die Kopfzeile, der Text nennt alle Gründe.
- **Heißer Inhalt:** Wird im Schritt gegart und püriert, gemixt oder nach dem Garen zerkleinert, steht der Sicherheitshinweis mit Quellen in der
  Karte (Temperatur auf 0, 10 Sekunden warten, dann Deckel öffnen). Das gilt in den Fällen 2 bis 9, auch wenn anderswo gegart wurde, etwa im
  Ofen. Pürieren allein (Fall 10) zeigt ihn immer. „Im Mixer zerkleinern“ zählt als Pürieren. Zerkleinern vor dem Garen braucht ihn nicht.
- Fälle 2 bis 9 zeigen keine Werte und keinen Vorschlag. Eine gültige Rezepteinstellung wird dort wie bisher nicht angezeigt.
- Der graue Absatz „Die App steuert das Gerät nicht, …“ bleibt nur in Fall 1 und 10. Er steht dort weiterhin ungekürzt.

### Kopfzeile mit Werten (Fall 10)
Teile mit „ · “ verbinden, in dieser Reihenfolge, fehlende weglassen:
1. „Programm Dampfgaren“, wenn `program` gesetzt ist. Temperatur und Stufe des Programms stehen dann nur in der Karte.
2. sonst Temperatur „100 °C“, bei 0 „ohne Temperatur“
3. sonst Stufe „Stufe 1“, bei 0 weglassen
4. „Linkslauf“, nur bei `reverse == true`
5. Dauer, nur wenn sie belegt ist (siehe unten): „15 Min.“, unter einer Minute „30 Sek.“, gemischt „1:30 Min.“
6. Was offen ist, ans Ende: „Temperatur selbst wählen“, „Stufe selbst wählen“, beides „Temperatur und Stufe selbst wählen“.
   Offene Dauer und Drehrichtung stehen nur in der Karte.

- Sind weder Programm, Temperatur noch Stufe bekannt, beginnt die Zeile mit dem Arbeitsgang und lässt die Dauer weg:
  „Kochen: Temperatur und Stufe selbst wählen“.
- Offene Punkte als Aufzählungstyp statt über den Anfang des Textes erkennen (z. B. `OpenPoint(setting: .speed, text: …)`).
- Ist gar kein Wert bekannt **und** gibt es keinen Hinweis (`notes` leer), erscheint keine Karte. Das trifft Zerkleinern von Zutaten ohne Herstellerangabe.
- **Dauer** nur, wenn sie als einzige Zeit im Teilsatz des Arbeitsgangs steht und `timerSeconds` entspricht. Sie bleibt offen, wenn der Teilsatz
  „vor“, „nach“, „vorher“ oder ein Wartewort (abkühlen, ruhen, quellen, ziehen, marinieren) enthält oder die Höchstzeit überschritten ist.
- **Abweichende Angaben:** Nennt das Rezept eine andere Temperatur oder Stufe als die belegte, nennt die Karte sie, und der Wert bleibt offen.
  Ein Programm entfällt dann. Das gilt auch für nicht einstellbare Temperaturen (82 °C) und für Bereiche: „80 bis 90 °C“ wird genannt, die App
  wählt keinen Wert daraus. Bei einer Kerntemperatur sagt die Karte, dass sie keine Einstellung ist.
- **Temperatur beim Garen:** Auch eine Angabe aus einem anderen Teilsatz lässt die Temperatur offen.
- **Temperatur bei Kneten, Pürieren, Aufschlagen, Zerkleinern, Rühren:** Es zählt nur der eigene Teilsatz („auf 60 °C abkühlen lassen und pürieren“
  ändert nichts). „Bei 37 °C“ ist eine Einstellung, „mit 37 °C warmem Wasser“ beschreibt womöglich nur die Zutat und bleibt offen. In beiden
  Fällen ist auch die Stufe offen.
- **Stufe über 3** steht nie neben einer gesetzten oder offenen Temperatur.
- **Linkslauf** wird nur vorgeschlagen, wo er belegt ist (Reis). Verlangt ihn das Rezept anderswo, bleibt die Drehrichtung offen, das Programm
  entfällt und eine Stufe über 3 bleibt offen.
- **Kocheinsatz:** Beim Kochen 100 °C und Stufe 1. Beim Garen und Dünsten nur Stufe 1, die Temperatur bleibt offen, weil die Anleitung 100 °C nur als
  Beispiel zum Kochen nennt. Dampfgaren im Kocheinsatz braucht 500 ml Wasser, im Dampfgaraufsatz 1 Liter.
- **Zutaten:** Belegte Werte für eine bestimmte Zutat (Reis, Zwiebeln, Sahne) gelten nur, wenn der Schritt bis dahin keine weitere, nicht belegte
  Zutat nennt. Vorbereiten wie Schälen oder Waschen stört nicht.
- Im ersten Absatz der Karte entfällt in Fall 10 „… ist im Monsieur Cuisine möglich.“, die Werte sagen es schon.

| Schritt | Timer | Kopfzeile |
|---|---|---|
| „Reis 15 Minuten kochen.“ | 15 Min. | „100 °C · Stufe 1 · Linkslauf · 15 Min.“ |
| „Reis mit Milch 30 Minuten kochen.“ | 30 Min. | „Kochen: Temperatur und Stufe selbst wählen“ |
| „Brokkoli 15 Minuten dampfgaren.“ | 15 Min. | „Programm Dampfgaren · 15 Min.“ |
| „Fisch bei 80 °C 15 Minuten dampfgaren.“ | 15 Min. | „Dampfgaren: Temperatur selbst wählen“ |
| „Bei 90 °C 10 Minuten köcheln lassen.“ | 10 Min. | „90 °C · 10 Min. · Stufe selbst wählen“ |
| „Teig 5 Minuten ruhen lassen, dann 2 Minuten kneten.“ | 5 Min. | „Programm Kneten“ |
| „Suppe auf Stufe 5 pürieren.“ | – | „Pürieren: Stufe selbst wählen“ |
| „Alles mit der Brühe 15 Minuten weich kochen.“ | 15 Min. | „Kochen: Temperatur und Stufe selbst wählen“ |
| „Kartoffeln kochen, dann pürieren.“ | – | „Einzeln einstellen: Kochen, Pürieren“, mit Hinweis zu heißem Inhalt |
| „Suppe aufkochen und im Mixer fein zerkleinern.“ | – | „Einzeln einstellen: Kochen, Pürieren“, mit Hinweis zu heißem Inhalt |
| „Teig kneten und im Ofen backen.“ | – | „Im Gerät nur: Kneten“ |
| „Auf dem Grill garen, dann im Topf köcheln lassen.“ | – | „Im Gerät nur: Sanftes Garen“ |
| „In den Ofen schieben und 30 Minuten garen.“ | 30 Min. | keine Karte |
| „Auflauf backen. Soße 10 Minuten köcheln lassen.“ | 10 Min. | „Im Gerät nur: Sanftes Garen“ |
| „Öl in der Pfanne erhitzen, Zwiebeln andünsten.“ | – | „In der Pfanne zubereiten“ |
| „Bei 80 bis 90 °C 10 Minuten garen.“ | 10 Min. | „Sanftes Garen: Temperatur und Stufe selbst wählen“ |
| „Soße auf 60 °C abkühlen lassen und pürieren.“ | – | „Stufe 8“ |
| „Vor dem Pürieren 5 Minuten abkühlen lassen.“ | 5 Min. | „Stufe 8“ |
| „Suppe im Linkslauf pürieren.“ | – | „Pürieren: Stufe selbst wählen“ |
| „Kartoffeln im Kocheinsatz 25 Minuten garen.“ | 25 Min. | „Stufe 1 · 25 Min. · Temperatur selbst wählen“ |
| „Tomaten grob schneiden.“, „Teig ruhen lassen.“ | – | keine Karte |
| „Das Steak scharf anbraten.“ | – | „In der Pfanne zubereiten“ |
| „Nudeln nicht zu weich kochen.“ | – | „Einstellung selbst wählen“ |

VoiceOver liest „Monsieur Cuisine, “ und die Kopfzeile, die Dauer ausgeschrieben („15 Minuten“). Symbole sind dekorativ. Die Kopfzeile darf
umbrechen, nie abschneiden. Tests: jede Zeile beider Tabellen, dazu Rangfolge (Muskatnuss neben „nicht zu weich kochen“ ergibt Fall 2) und
Fall 1 bei sonst ausgeblendeter Karte.
