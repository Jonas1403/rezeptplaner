# Rezeptplaner

iOS-App (SwiftUI, SwiftData, iOS 26, Swift 6): Rezepte speichern und importieren (Web, Instagram-Text, Screenshot),
Wochenplan, Einkaufsliste, Kochmodus mit optionaler Monsieur-Cuisine-Anleitung. UI-Sprache ist Deutsch.

## Bauen und Prüfen
In Cloud-Sessions (Linux) gibt es **kein Xcode**. Gebaut und getestet wird nur in GitHub Actions:

1. Änderungen committen und pushen.
2. `bash ci/fetch-results.sh` wartet auf das Ergebnis und legt es unter `.ci-results/` ab
   (`status.txt`, `errors.txt`, `test.log`, Screenshots).
3. Screenshots ansehen (Read auf die PNG-Dateien). Nichts als fertig melden, was nicht grün gebaut wurde.

Auf einem Mac: `brew install xcodegen && xcodegen generate`, dann in Xcode öffnen.

## Architektur
- `Packages/Core`: Modelle, Protokolle, Persistenz. Hängt von nichts ab.
- `Packages/DesignSystem`: Farben, Typografie, Komponenten. Hängt von nichts ab.
- `Packages/Importer`, `Packages/Planner`, `Packages/CookMode`: hängen nur von Core und DesignSystem ab, nie voneinander.
- `App/`: setzt die Module zusammen. `ShareExtension/`: nimmt geteilte Links und Texte an.
- Das Xcode-Projekt wird aus `project.yml` erzeugt und nicht eingecheckt.

Die Schnittstellen stehen in `docs/interfaces.md`.

## Dateibesitz (verbindlich für das Team)
| Rolle | Besitzt |
|---|---|
| Lead | Core, App, project.yml, ci, .github, docs/interfaces.md |
| importer | Packages/Importer, ShareExtension |
| planner | Packages/Planner (Bibliothek, Detail, Wochenplan, Einkaufsliste) |
| cookmode | Packages/CookMode |
| designer | Packages/DesignSystem, docs/design-review.md |

Fremde Dateien nicht ändern, sondern den Besitzer anschreiben. **Nur der Lead committet und pusht** (gemeinsames Arbeitsverzeichnis).

## Regeln
- Das Repo ist **öffentlich**: keine Schlüssel, keine persönlichen Daten, keine fremden Captions oder Rezepttexte (Testdaten selbst schreiben).
- Kein Scraping von Instagram. Text kommt über Teilen, Einfügen oder Screenshot.
- Keine API-Schlüssel in der App. LLM-Extraktion über das Foundation-Models-Framework, immer mit regelbasiertem Fallback
  (nicht jedes Gerät und nicht der CI-Simulator hat das Modell).
- Monsieur Cuisine: keine Gerätesteuerung. Temperaturen und Stufen nur aus belegten Herstellerangaben, nie raten.
- Apple HIG: Standardkomponenten, Dynamic Type, Dark Mode, VoiceOver, Tippflächen mindestens 44 pt.
