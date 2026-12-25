import Core
import Foundation

/// Fundstelle in einer Original-Bedienungsanleitung der HOYER Handel GmbH (Hersteller, SilverCrest/Lidl).
/// `page` ist die auf der Seite gedruckte Seitenzahl.
struct ManualSource: Sendable, Hashable {
    let model: String
    let page: Int
    let url: String

    private static let cdn = "https://mc-web-content-cdn.tecpal.com/directus/"

    /// Monsieur Cuisine connect SKMC 1200 A1, IAN 290976.
    static func connect(_ page: Int) -> ManualSource {
        ManualSource(model: "connect SKMC 1200 A1", page: page, url: "https://www.lidl.de/de/asset/other/290976_DE.pdf")
    }

    /// Monsieur Cuisine smart SKMS 1200 A1, IAN 424636.
    static func smart(_ page: Int) -> ManualSource {
        ManualSource(model: "smart SKMS 1200 A1", page: page, url: cdn + "67c01109-a4e4-49a1-81ac-8152af80495f.pdf")
    }

    /// Monsieur Cuisine smart SKMS 1200 B2.
    static func smartB2(_ page: Int) -> ManualSource {
        ManualSource(model: "smart SKMS 1200 B2", page: page, url: cdn + "f19f7189-23df-4075-b75d-7dea67b2ac73.pdf")
    }

    /// Monsieur Cuisine édition plus SKMK 1200 E5, IAN 362034.
    static func plus(_ page: Int) -> ManualSource {
        ManualSource(model: "édition plus SKMK 1200 E5", page: page, url: cdn + "934c8a7a-686e-4554-83fe-6662ae451fa9.pdf")
    }
}

/// Ein Wert mit den Fundstellen, die ihn belegen.
struct Sourced<Value: Sendable>: Sendable {
    let value: Value
    let sources: [ManualSource]

    init(_ value: Value, _ sources: ManualSource...) {
        self.value = value
        self.sources = sources
    }
}

/// Gerätegrenzen aus den Herstellerunterlagen. Unterscheiden sich Modelle, gilt der vorsichtigere Wert.
/// Verglichen: connect SKMC 1200 A1, B2, C3, E5; connect trend SKMC 1200 F6; smart SKMS 1200 A1, B1, B2, B3, C1;
/// édition plus SKMK 1200 B2, C3, D4, E5. Ältere Modelle sind nicht geprüft.
enum MonsieurCuisineLimits {
    // MARK: Temperatur

    /// Wählbare Temperaturen in °C. smart nennt keine Rasterung, nur höchstens 130 °C.
    static let temperatures = Sourced(
        [37, 45, 50, 55, 60, 65, 70, 75, 80, 85, 90, 95, 100, 105, 110, 115, 120, 125, 130],
        .connect(16), .plus(17), .smart(57)
    )
    static let maxTemperature = Sourced(130, .connect(16), .plus(17), .smart(57))

    // MARK: Stufen

    static let speeds = Sourced(1...10, .connect(16), .smart(58), .plus(18))
    /// „Wenn eine Temperatur gewählt wurde, stehen nur die Geschwindigkeitsstufen 1 - 3 zur Verfügung.“
    static let maxSpeedWithHeat = Sourced(3, .connect(17), .smart(59), .plus(18))
    static let maxSpeedReverse = Sourced(3, .connect(17), .smart(60), .plus(18))
    static let maxSpeedWhisk = Sourced(4, .connect(12), .smart(58), .plus(18))

    // MARK: Zeit

    /// Stufe 1 bis 6: 90 Minuten bei édition plus, 99 Minuten bei connect und smart.
    static let maxSeconds = Sourced(90 * 60, .plus(17), .connect(16), .smart(58))
    /// Stufe 7 bis 10: 10 Minuten bei smart, 15 Minuten bei connect und édition plus.
    static let maxSecondsFast = Sourced(10 * 60, .smart(58), .connect(16), .plus(34))
    static let fastSpeedStart = Sourced(7, .smart(58), .connect(16), .plus(34))

    // MARK: Füllmengen

    /// 2,2 Liter bei édition plus, 3 Liter bei connect und smart.
    static let maxFillLiters = Sourced(2.2, .plus(20), .connect(11), .smart(41))
    /// Flüssigkeit auf Stufe 10 oder mit Turbo: 1 Liter bei édition plus, 2,5 Liter bei connect und smart.
    static let maxLiquidLitersAtTopSpeed = Sourced(1.0, .plus(20), .connect(11), .smart(41))

    // MARK: Turbo (wird nie vorgeschlagen)

    /// Turbo ist gesperrt, wenn der Inhalt diese Temperatur erreicht, und mit Rühraufsatz verboten.
    static let turboMaxTemperature = Sourced(60, .connect(18), .smart(61), .plus(19))

    // MARK: Programme

    /// Nur für „Kochen und Dünsten mit dem Kocheinsatz“ in Wasser: „z. B. 100 °C zum Kochen“, dazu Stufe 1
    /// „für eine gleichmäßige Verteilung der Wärme im Wasser“. Für Suppen, Nudeln und anderes Kochen lose im
    /// Mixbehälter nennt keine der verglichenen Anleitungen eine Einstellung.
    static let basketTemperature = Sourced(100, .connect(13), .smart(47))
    static let basketSpeed = Sourced(1, .connect(13), .smart(47))
    static let basketMinWaterMilliliters = Sourced(500, .connect(13), .smart(47))

    /// REIS KOCHEN, lose im Mixbehälter, Linkslauf. Programm nur bei smart, die Werte haben alle Modelle.
    static let riceTemperature = Sourced(100, .smart(88))
    static let riceSpeed = Sourced(1, .smart(88))
    static let riceMaxSeconds = Sourced(40 * 60, .smart(88))

    /// DAMPFGAREN: Temperatur fest, Stufe vom Programm vorgegeben.
    static let steamTemperature = Sourced(120, .connect(23), .smart(68), .plus(24))
    /// édition plus nennt keine Höchstzeit.
    static let steamMaxSeconds = Sourced(60 * 60, .connect(23), .smart(68))
    static let steamWaterLiters = Sourced(1, .connect(23), .smart(70))
    static let steamBasketWaterMilliliters = Sourced(500, .connect(24), .smart(73))

    /// KNETEN: Stufe fest, Drehrichtung vom Programm gesteuert.
    static let kneadSpeed = Sourced(4, .connect(25), .smart(64), .plus(27))
    /// 2 Minuten bei connect, 3 bei édition plus, 4 bzw. 6 bei smart.
    static let kneadMaxSeconds = Sourced(2 * 60, .connect(25), .plus(27), .smart(64))
    static let kneadMaxFlourGrams = Sourced(500, .connect(25), .plus(27))

    /// ANBRATEN: nur leichtes Anbraten, Stufe fest, Drehrichtung vom Programm gesteuert.
    static let searTemperature = Sourced(130, .connect(26), .smart(67), .plus(28))
    static let searSpeed = Sourced(1, .connect(26), .smart(67), .plus(28))
    static let searMaxSeconds = Sourced(14 * 60, .connect(26), .smart(67), .plus(28))
    static let searMaxGrams = Sourced(500, .connect(26), .smart(67))

    /// PÜRIEREN gibt es als Programm nur bei smart, dort mit Rechtslauf. Die Stufe haben alle Modelle.
    static let pureeSpeed = Sourced(8, .smart(85))

    /// Schlagsahne: Stufe 3 bei smart B2, B3 und C1, Stufe 4 bei smart A1 und B1.
    static let creamSpeed = Sourced(3, .smartB2(50), .smart(49))
    static let creamMinGrams = Sourced(200, .connect(9))
    static let eggWhiteMinCount = Sourced(4, .connect(9))

    struct ChopSetting: Sendable {
        /// Regulärer Ausdruck für die Zutat im Schritttext.
        let pattern: String
        let speed: Int
        /// Menge und Zeit aus der Tabelle, nur als Hinweis.
        let hint: String
    }

    /// Tabelle „Lebensmittel zerkleinern“, Auszug.
    static let chopping = Sourced(
        [
            ChopSetting(pattern: "zwiebeln?", speed: 6, hint: "1 Zwiebel: 8 Sekunden"),
            ChopSetting(pattern: "knoblauch|knoblauchzehen?", speed: 8, hint: "1 Knoblauchzehe: 5 Sekunden"),
            ChopSetting(pattern: "kräuter", speed: 6, hint: "20 g Kräuter: 8 Sekunden"),
            ChopSetting(pattern: "möhren?|karotten?", speed: 6, hint: "500 g Möhren in 5-cm-Stücken: 8 Sekunden"),
            ChopSetting(pattern: "kartoffeln?", speed: 5, hint: "1 kg Kartoffeln in Stücken: 10 Sekunden"),
        ],
        .smart(50)
    )

    // MARK: Prüfung

    /// Verstöße einer vorhandenen Einstellung gegen die belegten Grenzen, auf Deutsch. Leer heißt: innerhalb der Grenzen.
    /// Temperatur 0 und Stufe 0 bedeuten am Gerät „aus“.
    static func violations(in step: ThermoStep) -> [String] {
        var result: [String] = []
        let temperature = step.temperatureCelsius ?? 0
        let speed = step.speed ?? 0
        let attachment = (step.attachment ?? "").lowercased()

        if temperature != 0, !temperatures.value.contains(temperature) {
            result.append(temperatureProblem(temperature))
        }
        if speed != 0 {
            if speed != speed.rounded() || speed < Double(speeds.value.lowerBound) || speed > Double(speeds.value.upperBound) {
                result.append("Einstellbar sind nur die ganzen Stufen \(speeds.value.lowerBound) bis \(speeds.value.upperBound).")
            }
            if temperature > 0, speed > Double(maxSpeedWithHeat.value) {
                result.append("Mit Temperatur ist höchstens Stufe \(maxSpeedWithHeat.value) möglich.")
            }
            if step.reverse, speed > Double(maxSpeedReverse.value) {
                result.append("Der Linkslauf geht nur bis Stufe \(maxSpeedReverse.value).")
            }
            if attachment.contains("rühr"), speed > Double(maxSpeedWhisk.value) {
                result.append("Der Rühraufsatz darf höchstens mit Stufe \(maxSpeedWhisk.value) laufen.")
            }
        }

        if step.seconds < 1 {
            result.append("Es ist keine Dauer angegeben.")
        }
        let limit = attachment.contains("dampf") ? steamMaxSeconds.value : maxSeconds(forSpeed: speed)
        if step.seconds > limit {
            result.append(durationProblem(limit: limit))
        }
        if attachment.contains("dampf"), temperature != 0, temperature != steamTemperature.value {
            result.append("Das Programm Dampfgaren läuft fest mit \(steamTemperature.value) °C.")
        }
        return result
    }

    static func maxSeconds(forSpeed speed: Double) -> Int {
        speed >= Double(fastSpeedStart.value) ? maxSecondsFast.value : maxSeconds.value
    }

    static func temperatureProblem(_ temperature: Int) -> String {
        "\(temperature) °C ist nicht für alle Modelle als einstellbar belegt."
    }

    static func durationProblem(limit: Int) -> String {
        "Die Dauer liegt über der belegten Höchstzeit von \(limit / 60) Minuten."
    }
}
