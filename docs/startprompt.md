Lies CLAUDE.md und docs/interfaces.md. Du bist Lead und baust diese App mit einem Agent Team fertig.

1. Erstelle ein Agent Team mit vier Teammates mit den Namen importer, planner, cookmode und designer,
   jeweils vom gleichnamigen Agent-Typ aus .claude/agents. Falls nur normale Subagents statt Teammates
   entstehen, sag mir das sofort und warte.
2. Zerlege die Arbeit in 5 bis 6 Tasks pro Teammate. Der designer liefert zuerst die Grundkomponenten.
3. Warte auf die Teammates, statt ihre Module selbst zu implementieren.
4. Committe und pushe in kleinen Schritten und prüfe jeden Stand mit `bash ci/fetch-results.sh`.
5. Lass den designer die Screenshots prüfen, bis die Checkliste in docs/design-review.md erfüllt ist.
6. Fertig ist es, wenn Build und Tests grün sind und du mir sagst, was ich nur auf echtem Gerät testen kann.

Arbeite selbstständig und frag nur bei Entscheidungen, die nicht rückgängig zu machen sind.
