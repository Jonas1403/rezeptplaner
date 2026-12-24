import Core
import Testing
@testable import CookMode

private func suggestion(_ text: String, seconds: Int? = nil, thermo: ThermoStep? = nil) throws -> ThermoSuggestion {
    try #require(ThermoAdvisor.advice(for: RecipeStep(text: text, timerSeconds: seconds, thermo: thermo)).suggestion)
}

// MARK: Vorschläge

@Test func boilingIsFullyDocumented() throws {
    let result = try suggestion("Alles mit der Brühe 15 Minuten weich kochen.", seconds: 900)
    #expect(result.origin == .manual)
    #expect(result.openPoints.isEmpty)
    #expect(!result.sources.isEmpty)
    #expect(result.thermoStep == ThermoStep(temperatureCelsius: 100, speed: 1, seconds: 900, reverse: true))
}

@Test func simmeringLeavesTemperatureAndSpeedOpen() throws {
    let result = try suggestion("12 Minuten sanft köcheln lassen.", seconds: 720)
    #expect(result.temperatureCelsius == nil)
    #expect(result.speed == nil)
    #expect(result.seconds == 720)
    #expect(result.reverse == true)
    #expect(result.openPoints.count == 2)
    #expect(result.thermoStep == nil)
}

@Test func usesTemperatureFromRecipe() throws {
    #expect(try suggestion("Milch auf 80 °C erhitzen.", seconds: 60).temperatureCelsius == 80)
    #expect(try suggestion("Milch auf 82 °C erhitzen.", seconds: 60).temperatureCelsius == nil)
    #expect(try suggestion("Milch auf 80 bis 90 °C erhitzen.", seconds: 60).temperatureCelsius == nil)
}

@Test func missingDurationStaysOpen() throws {
    let result = try suggestion("Die Suppe fein pürieren.")
    #expect(result.speed == 8)
    #expect(result.reverse == false)
    #expect(result.temperatureCelsius == nil)
    #expect(result.seconds == nil)
    #expect(result.openPoints.count == 1)
}

@Test func durationAboveLimitIsNotSuggested() throws {
    #expect(try suggestion("Teig kneten.", seconds: 120).seconds == 120)
    #expect(try suggestion("Teig kneten.", seconds: 600).seconds == nil)
    #expect(try suggestion("Brühe kochen.", seconds: 5400).seconds == 5400)
    #expect(try suggestion("Brühe kochen.", seconds: 5401).seconds == nil)
}

@Test func choppingSpeedNeedsExactlyOneKnownIngredient() throws {
    #expect(try suggestion("Zwiebel fein hacken.").speed == 6)
    #expect(try suggestion("Knoblauch hacken.").speed == 8)
    #expect(try suggestion("Zwiebel und Paprika hacken.").speed == nil)
    #expect(try suggestion("Schokolade hacken.").speed == nil)
}

@Test func steamingUsesProgramValues() throws {
    let result = try suggestion("Brokkoli 15 Minuten dampfgaren.", seconds: 900)
    #expect(result.temperatureCelsius == 120)
    #expect(result.speed == nil)
    #expect(result.program == "Dampfgaren")
}

@Test func whiskSpeedOnlyForCream() throws {
    #expect(try suggestion("Sahne steif schlagen.").speed == 3)
    #expect(try suggestion("Eiweiß steif schlagen.").speed == nil)
}

@Test func validRecipeSettingWins() throws {
    let thermo = ThermoStep(temperatureCelsius: 90, speed: 2, seconds: 300, reverse: true)
    let result = try suggestion("Soße köcheln lassen.", thermo: thermo)
    #expect(result.origin == .recipe)
    #expect(result.thermoStep == thermo)
}

@Test func invalidRecipeSettingIsReplacedAndExplained() {
    let thermo = ThermoStep(temperatureCelsius: 100, speed: 5, seconds: 300)
    let advice = ThermoAdvisor.advice(for: RecipeStep(text: "Suppe kochen.", timerSeconds: 300, thermo: thermo))
    #expect(advice.recipeProblems.count == 1)
    #expect(advice.suggestion?.origin == .manual)
    #expect(advice.suggestion?.speed == 1)
}

/// Kein Vorschlag darf die eigenen Grenzen verletzen.
@Test(arguments: ["Suppe kochen.", "Suppe pürieren.", "Zwiebel hacken.", "Knoblauch hacken."])
func completeSuggestionsStayWithinLimits(text: String) throws {
    let step = try #require(try suggestion(text, seconds: 30).thermoStep)
    #expect(MonsieurCuisineLimits.violations(in: step).isEmpty)
}

// MARK: Grenzen

@Test(arguments: [
    ThermoStep(temperatureCelsius: 37, speed: 1, seconds: 1),
    ThermoStep(temperatureCelsius: 130, speed: 3, seconds: 5400, reverse: true),
    ThermoStep(speed: 10, seconds: 600),
    ThermoStep(temperatureCelsius: 0, speed: 6, seconds: 5400),
    ThermoStep(speed: 4, seconds: 60, attachment: "Rühraufsatz"),
    ThermoStep(temperatureCelsius: 120, seconds: 3600, attachment: "Dampfgaraufsatz"),
])
func acceptsSettingsAtTheLimit(step: ThermoStep) {
    #expect(MonsieurCuisineLimits.violations(in: step).isEmpty)
}

@Test(arguments: [
    ThermoStep(temperatureCelsius: 36, speed: 1, seconds: 60),
    ThermoStep(temperatureCelsius: 131, speed: 1, seconds: 60),
    ThermoStep(temperatureCelsius: 92, speed: 1, seconds: 60),
    ThermoStep(temperatureCelsius: 100, speed: 4, seconds: 60),
    ThermoStep(speed: 11, seconds: 60),
    ThermoStep(speed: 2.5, seconds: 60),
    ThermoStep(speed: 4, seconds: 60, reverse: true),
    ThermoStep(speed: 5, seconds: 60, attachment: "Rühraufsatz"),
    ThermoStep(speed: 1, seconds: 5401),
    ThermoStep(speed: 7, seconds: 601),
    ThermoStep(speed: 1, seconds: 0),
    ThermoStep(temperatureCelsius: 100, seconds: 600, attachment: "Dampfgaraufsatz"),
    ThermoStep(temperatureCelsius: 120, seconds: 3601, attachment: "Dampfgaraufsatz"),
])
func reportsExactlyOneViolation(step: ThermoStep) {
    #expect(MonsieurCuisineLimits.violations(in: step).count == 1)
}
