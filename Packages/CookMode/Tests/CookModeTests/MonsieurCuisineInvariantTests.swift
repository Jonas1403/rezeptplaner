import Core
import Foundation
import Testing
@testable import CookMode

/// Gilt für jeden Satz: Im Zweifel bleibt ein Wert offen.
@Test(arguments: Set(moreSteps + headlineCases.map(\.0) + suitableSteps.map(\.0) + otherSteps.map(\.0)).sorted())
func suggestionsNeverExceedWhatIsDocumented(text: String) {
    // Jede Zeit im Text kann der Timer des Schritts sein, auch die zum Abkühlen.
    for seconds in [nil] + StepSuitability.durations(in: text).map(Optional.some) {
        let advice = ThermoAdvisor.advice(for: RecipeStep(text: text, timerSeconds: seconds))
        guard let suggestion = advice.suggestion else { continue }
        let speed = suggestion.speed ?? 0

        #expect(speed <= 3 || (suggestion.temperatureCelsius == nil && !suggestion.openPoints.contains { $0.setting == .temperature }))
        let step = ThermoStep(
            temperatureCelsius: suggestion.temperatureCelsius,
            speed: suggestion.speed.map(Double.init),
            seconds: suggestion.seconds ?? 1,
            reverse: suggestion.reverse ?? false,
            attachment: suggestion.attachment
        )
        #expect(MonsieurCuisineLimits.violations(in: step).isEmpty)

        guard let duration = suggestion.seconds else { continue }
        #expect(duration == seconds)
        #expect(duration <= maxSeconds(of: suggestion))
        #expect(fragments(of: text).contains { fragment in
            StepSuitability.durations(in: fragment).contains(duration) && fragment.matches(workWords) && !fragment.matches(waitingWords)
        })
    }
}

private func maxSeconds(of suggestion: ThermoSuggestion) -> Int {
    switch suggestion.program {
    case "Kneten": MonsieurCuisineLimits.kneadMaxSeconds.value
    case "Anbraten": MonsieurCuisineLimits.searMaxSeconds.value
    case "Dampfgaren": MonsieurCuisineLimits.steamMaxSeconds.value
    default: MonsieurCuisineLimits.maxSeconds.value
    }
}

/// Bewusst eigene, grobe Zerlegung statt der aus `StepSuitability`, sonst prüfte der Test sich selbst.
private func fragments(of text: String) -> [String] {
    text.replacingOccurrences(of: "Stunde und ", with: "Stunde ")
        .replacingOccurrences(of: "\\((\\d+ Minuten)\\)", with: "$1", options: .regularExpression)
        .replacingOccurrences(of: "[;()!?]|\\.\\s(?=[A-ZÄÖÜ])|,(?!\\d)|\\bund\\b|\\bdann\\b|(?<!\\d) – ", with: "\n", options: .regularExpression)
        .components(separatedBy: "\n")
}

private let workWords = "koch|köchel|gar|dünst|dämpf|knet|pürier|mix|schlagen|zerklein|hack|rühr|misch|anbrat|schwitz|schmelz|wärm|hitz"
private let waitingWords = "kühl|ruh|quell|marinier|einweich|abtropf|gehen|\\bvor|\\bnach (?!pack|belieb)|\\balle \\d"

private let moreSteps = [
    "Zwiebeln 3 Minuten andünsten, dann mit Brühe ablöschen und 20 Minuten köcheln lassen.",
    "Den Teig 2 Minuten kneten, anschließend 60 Minuten gehen lassen.",
    "Reis waschen und 15 Minuten kochen.",
    "Reis in 500 ml Wasser 15 Minuten kochen.",
    "Den Reis nach Packungsanweisung kochen.",
    "Reis nach Packungsanleitung in Salzwasser garen.",
    "200 g Reis mit 400 ml Wasser und etwas Salz 20 Minuten kochen.",
    "Reis, Wasser und Salz in den Topf geben und 20 Minuten kochen.",
    "Basmatireis 12 Minuten kochen.",
    "Den Reis zugedeckt 15 Minuten kochen.",
    "Reis 45 Minuten kochen.",
    "Reis ca. 15 Min. kochen.",
    "Kartoffeln im Kocheinsatz 25 Minuten garen.",
    "Kartoffeln im Kocheinsatz 25 Minuten kochen.",
    "Kartoffeln in den Kocheinsatz geben und 25 Minuten kochen.",
    "Gemüse im Dampfgaraufsatz 20 Minuten garen.",
    "Gemüse in den Dampfgaraufsatz legen und 20 Minuten garen.",
    "Brokkoli in den Dampfgaraufsatz geben, 15 Minuten dampfgaren.",
    "Den Fisch 12 Minuten dämpfen.",
    "Fisch bei 120 °C 15 Minuten dampfgaren.",
    "Den Teig glatt kneten.",
    "Alle Zutaten zu einem glatten Teig verkneten.",
    "Mehl, Hefe und Wasser 2 Minuten zu einem Teig kneten.",
    "Den Teig 10 Minuten kneten.",
    "Mehl, Wasser und Hefe zu einem Teig kneten, abgedeckt 1 Stunde gehen lassen.",
    "Zwiebel fein hacken.",
    "Zwiebel schälen und fein hacken.",
    "Zwiebel und Knoblauch hacken.",
    "Zwiebeln, Knoblauch und Möhren zerkleinern.",
    "Die Zwiebel schälen, vierteln und zerkleinern.",
    "Knoblauch schälen, dann hacken.",
    "Kräuter waschen, trocken schütteln und hacken.",
    "Petersilie hacken.",
    "Rote Zwiebel hacken.",
    "Die Zwiebeln 8 Sekunden zerkleinern.",
    "500 g Möhren in Stücken 8 Sekunden auf Stufe 6 zerkleinern.",
    "Sahne steif schlagen.",
    "Die kalte Sahne mit dem Zucker steif schlagen.",
    "Sahne mit Vanillezucker steif schlagen.",
    "200 ml Sahne 2 Minuten steif schlagen.",
    "Eiweiß mit einer Prise Salz steif schlagen.",
    "Sahne steif schlagen und unter die Creme heben.",
    "Zwiebeln in etwas Öl 5 Minuten anbraten.",
    "Zwiebeln und Speck 5 Minuten anbraten.",
    "Hackfleisch krümelig anbraten.",
    "Zwiebeln bei 120 °C 5 Minuten anbraten.",
    "Suppe 1 Minute pürieren.",
    "Die Suppe mit dem Pürierstab fein pürieren.",
    "Smoothie 45 Sekunden auf Stufe 10 mixen.",
    "Suppe 1 Minute auf Stufe 8 pürieren.",
    "Kalte Butter in Stücke schneiden und mit Mehl verkneten.",
    "Gemüse im Ofen rösten und anschließend pürieren.",
    "Kürbis aus dem Ofen nehmen und pürieren.",
    "Die heiße Suppe mixen.",
    "Tomaten 20 Minuten im Ofen garen, dann in den Topf geben und 10 Minuten köcheln lassen.",
    "Auflauf 30 Minuten im Ofen backen, inzwischen Reis 15 Minuten kochen.",
    "Fleisch in der Pfanne anbraten, dann im Topf 60 Minuten schmoren.",
    "Zwiebeln in der Pfanne anschwitzen und mit Brühe 10 Minuten köcheln.",
    "Öl in der Pfanne erhitzen, Nudeln in Salzwasser kochen.",
    "Butter in einem Topf schmelzen, Mehl einrühren und 2 Minuten anschwitzen.",
    "Milch auf 37 °C erwärmen, dann Hefe einrühren.",
    "Schokolade bei 45 °C schmelzen.",
    "Milch auf 40 °C erwärmen.",
    "Alles bei 70-80 °C 10 Minuten rühren.",
    "Soße bei 90 °C köcheln lassen und dabei ständig rühren.",
    "Wasser auf 95 °C erhitzen, Kaffee zugeben und 4 Minuten ziehen lassen.",
    "Nicht pürieren, sondern nur kurz rühren.",
    "Suppe nicht mehr kochen lassen, nur erwärmen.",
    "Die Sahne nicht zu steif schlagen.",
    "Nudeln kochen, ohne sie zu weich werden zu lassen.",
    "Teig nicht zu lange kneten.",
    "Zwiebeln andünsten, ohne dass sie braun werden.",
    "Suppe pürieren, ohne dass Stücke bleiben.",
    "Suppe pürieren und nicht mehr kochen.",
    "Keine Zwiebeln anbraten, sondern Lauch dünsten.",
    "Marmelade 4 Minuten sprudelnd kochen lassen.",
    "Wasser zum Kochen bringen.",
    "Wasser zum Kochen bringen, Nudeln hineingeben und 8 Minuten kochen.",
    "Nudeln 8 Min. bissfest kochen.",
    "Linsen eine halbe Stunde köcheln lassen.",
    "Alles 1 bis 1,5 Stunden köcheln lassen.",
    "Brühe 2 Stunden köcheln lassen.",
    "Bei schwacher Hitze 1 1/2 Stunden köcheln lassen.",
    "Eintopf 1 Std. 30 Min. köcheln lassen.",
    "Bei niedriger Hitze 5 Min. dünsten.",
    "Bei 95 °C ca. 20 Min. garen.",
    "Bei 95 Grad 20 Minuten garen.",
    "Ofen auf 180 °C vorheizen, Kartoffeln 20 Minuten kochen.",
    "Ofen auf 180 °C vorheizen und den Teig 2 Minuten kneten.",
    "Ofen vorheizen. Gemüse 10 Minuten garen.",
    "Backofen auf 120 °C vorheizen, Reis kochen.",
    "Auflaufform mit Butter einfetten, Kartoffeln kochen und hineinschichten.",
    "Zucker karamellisieren lassen.",
    "Eier hart kochen.",
    "Eier 10 Minuten kochen.",
    "Fischfilets auf dem Grill garen, Kartoffeln kochen.",
    "Gemüse waschen, putzen, in Stücke schneiden und dampfgaren.",
    "Pesto: Basilikum, Pinienkerne und Öl mixen.",
    "Parmesan reiben und unterrühren.",
    "Butter und Zucker cremig rühren.",
    "Butter schaumig schlagen.",
    "Mit dem Schneebesen verrühren.",
    "Backpulver mit Mehl mischen und unter den Teig rühren.",
    "Die Pfanne mit Butter ausstreichen, Teig 2 Minuten kneten.",
    "Gulasch bei 100 °C 90 Minuten garen, dabei nicht umrühren.",
    "Tomatensoße kochen, in die Mikrowelle gestellte Butter unterrühren.",
    "Kartoffeln kochen, stampfen und mit Milch verrühren.",
    "Vor dem Pürieren 5 Minuten abkühlen lassen.",
    "Nach 5 Minuten Abkühlzeit die Suppe pürieren.",
    "Suppe pürieren (vorher 5 Minuten abkühlen lassen).",
    "Den Teig nach 2 Minuten Ruhezeit kneten.",
    "Den 30 Minuten geruhten Teig kneten.",
    "Zum Kochen 10 Minuten vorher salzen.",
    "Reis 10 Minuten einweichen (nicht kochen).",
    "Suppe 5 Minuten abkühlen lassen – dann pürieren.",
    "Suppe 5 Minuten abkühlen lassen – pürieren.",
    "Vor dem Dampfgaren 10 Minuten marinieren.",
    "Nach dem Kochen 10 Minuten ruhen lassen.",
    "Vor dem Kneten 60 Minuten gehen lassen.",
    "Soße auf 60 °C abkühlen lassen und pürieren.",
    "Hefe in 37 °C warmem Wasser auflösen, dann den Teig 2 Minuten kneten.",
    "Brühe auf 80 °C abkühlen lassen, dann Zwiebeln zerkleinern.",
    "Zwiebeln 5 Sekunden auf Stufe 6 zerkleinern.",
    "Möhren auf Stufe 6 zerkleinern.",
    "Sahne auf Stufe 3 steif schlagen.",
    "Sahne auf Stufe 4 steif schlagen.",
    "Teig 2 Minuten auf Stufe 4 kneten.",
    "Reis bei 100 °C auf Stufe 1 15 Minuten kochen.",
    "Reis bei 100 °C 15 Minuten im Linkslauf kochen.",
    "Zwiebeln 5 Minuten bei 130 °C auf Stufe 1 anbraten.",
    "Reis 5 Minuten bei 100 °C kochen.",
    "Kartoffeln im Kocheinsatz bei 100 °C auf Stufe 1 25 Minuten kochen.",
    "Gemüse im Kocheinsatz 15 Minuten dünsten.",
    "Kocheinsatz einsetzen, Kartoffeln 25 Minuten kochen.",
    "Reis in den Kocheinsatz füllen und 20 Minuten garen.",
    "500 ml Wasser in den Mixbehälter geben, Gemüse in den Dampfgaraufsatz legen und 20 Minuten dampfgaren.",
    "Gemüse in den Dampfgaraufsatz legen, 20 Minuten garen.",
    "Blech mit Backpapier auslegen, Zwiebeln 5 Minuten andünsten.",
    "Teig auf das Blech legen. Für die Füllung Zwiebeln andünsten.",
    "Auflauf backen. Soße 10 Minuten köcheln lassen.",
    "Während der Kuchen gebacken wird, Schokolade schmelzen.",
    "Schokolade schmelzen, während der Kuchen gebacken wird.",
    "Backofen vorheizen, Milch auf 80 °C erwärmen.",
    "Butter in der Mikrowelle schmelzen, Zwiebeln andünsten.",
    "Zwiebeln in der Pfanne anbraten. Tomaten 20 Minuten köcheln lassen.",
    "Topf in den Ofen stellen und 30 Minuten garen.",
    "Bei 80 bis 90 °C 10 Minuten garen.",
    "Bei 80-90 °C köcheln lassen.",
    "Reis bei 90-100 °C kochen.",
    "Kartoffeln 20 Minuten kochen. Kräuter hacken.",
    "Fleisch bei 95 °C garen, bis 60 °C Kerntemperatur erreicht sind.",
    "Fleisch bei 95 °C bis zu einer Kerntemperatur von 60 °C garen.",
    "Zwiebel schälen.",
    "Zwiebel halbieren und 5 Sekunden zerkleinern.",
    "Möhren schälen, in Stücke schneiden und 8 Sekunden zerkleinern.",
    "Kartoffeln in Stücken zerkleinern.",
    "Knoblauchzehe hacken.",
    "2 Zwiebeln fein hacken.",
    "Eine Zwiebel fein würfeln.",
    "Alles gut mischen und 10 Minuten bei 100 °C kochen.",
    "Alle 5 Minuten rühren.",
    "Reis 15 Minuten kochen, ab und zu umrühren.",
    "Reis 15 Minuten kochen, danach 5 Minuten quellen lassen.",
    "Reis 15 Minuten kochen und 5 Minuten quellen lassen.",
    "Zwiebeln glasig dünsten.",
    "Nudeln kochen, nicht abschrecken.",
    "Kartoffeln mit Schale, ohne Salz kochen.",
    "Suppe aufkochen, 5 Minuten abkühlen lassen und pürieren.",
    "Soße nicht kochen, sondern bei 80 °C erwärmen.",
]
