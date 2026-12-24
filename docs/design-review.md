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

## Findings
| Screen | Problem | Zuständig | Status |
|---|---|---|---|
