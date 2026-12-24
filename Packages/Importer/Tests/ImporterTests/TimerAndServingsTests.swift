import Testing
@testable import Importer

@Suite struct TimerAndServingsTests {
    @Test(arguments: [
        ("15 Minuten köcheln lassen.", 900),
        ("Etwa 10-12 Min. backen", 600),
        ("Im Ofen bei 180 °C 1 Stunde garen", 3600),
        ("1 1/2 Stunden ruhen lassen", 5400),
        ("1½ Std. kühlen", 5400),
        ("Eine halbe Stunde quellen lassen", 1800),
        ("1 Stunde und 20 Minuten schmoren", 4800),
        ("30 Sekunden rühren", 30),
        ("Zwei bis drei Minuten rösten", 120),
        ("Zugedeckt 5 Minuten dünsten, dann 20 Minuten kochen", 300),
        ("2h kalt stellen", 7200),
    ])
    func readsTimer(text: String, seconds: Int) {
        #expect(StepTimer.seconds(in: text) == seconds)
    }

    @Test(arguments: ["Ofen auf 200 °C vorheizen", "3 Eier trennen", "2 mittelgroße Zwiebeln schälen", "Über Nacht ziehen lassen"])
    func ignoresTextWithoutTime(text: String) {
        #expect(StepTimer.seconds(in: text) == nil)
    }

    @Test(arguments: [("PT15M", 900), ("PT1H30M", 5400), ("P0DT0H45M", 2700), ("PT90S", 90), ("PT0.5H", 1800), ("P1DT2H", 93_600)])
    func readsISODuration(text: String, seconds: Int) {
        #expect(StepTimer.seconds(iso8601: text) == seconds)
    }

    @Test(arguments: ["", "PT0M", "30 Minuten", "P"])
    func rejectsInvalidDuration(text: String) {
        #expect(StepTimer.seconds(iso8601: text) == nil)
    }

    @Test(arguments: [
        ("Für 4 Personen", 4), ("4 Portionen", 4), ("2-3 Portionen", 2), ("Portionen: 6", 6), ("Zutaten für zwei Personen:", 2),
        ("Ergibt ca. 12 Stück", 12), ("Für 12 Muffins", 12),
    ])
    func readsServings(text: String, servings: Int) {
        #expect(ServingsParser.servings(in: text) == servings)
    }

    @Test(arguments: ["450 kcal pro 1 Portion", "Für den Teig", "200 g Mehl", "Für 2 EL Öl reicht ein kleiner Topf"])
    func ignoresOtherNumbers(text: String) {
        #expect(ServingsParser.servings(in: text) == nil)
    }
}
