import UIKit
import XCTest

/// Bedient die App mit den Demodaten aus `DemoData`. Erwartet einen frischen Simulator wie in der CI.
@MainActor
final class RezeptplanerUITests: XCTestCase {
    private lazy var app = XCUIApplication()

    // MARK: Rezepte

    func testRecipeDetailAndServings() {
        launch("-tab", "recipes")
        let card = app.buttons["Tomatensuppe, 4 Portionen, 5 Zutaten"]
        assertAppears(card)
        card.tap()

        assertAppears(app.navigationBars["Rezept"])
        assertAppears(element("800 g Tomaten"))
        attachScreenshot("Detail, 4 Portionen")

        // Reihenfolge im Stepper: weniger, mehr. Die Beschriftung hängt von der Systemsprache ab.
        let stepper = app.steppers.firstMatch
        assertAppears(stepper)
        stepper.buttons.element(boundBy: 1).tap()
        assertAppears(element("1 kg Tomaten"))
        assertAppears(element("625 ml Gemüsebrühe"))
        assertAppears(element("Umgerechnet. Das Rezept ist für 4 Portionen angelegt."))
        assertDisappears(element("800 g Tomaten"))
        attachScreenshot("Detail, 5 Portionen")

        stepper.buttons.element(boundBy: 0).tap()
        assertAppears(element("800 g Tomaten"))
        assertDisappears(element("1 kg Tomaten"))

        let back = NSPredicate(format: "identifier == 'BackButton' OR label IN {'Rezepte', 'Zurück'}")
        app.navigationBars["Rezept"].buttons.matching(back).firstMatch.tap()
        assertDisappears(app.navigationBars["Rezept"])
        assertAppears(app.navigationBars["Rezepte"])
        XCTAssertTrue(card.isHittable, "Die Karte ist nach der Rückkehr nicht bedienbar")
        attachScreenshot("Bibliothek nach der Rückkehr")
    }

    // MARK: Kochmodus

    func testCookModeToTheEndAndBack() {
        let first = element("Schritt 1 von 3. Zwiebel und Tomaten grob schneiden.")
        let second = element("Schritt 2 von 3. Alles mit der Brühe 15 Minuten weich kochen.")
        let third = element("Schritt 3 von 3. Die Suppe fein pürieren und mit Salz abschmecken.")
        let done = element("Guten Appetit!")

        launch("-screen", "detail")
        tap("Kochen")
        assertAppears(first)

        tap("Weiter")
        assertAppears(second)
        assertDisappears(first)

        tapPreviousStep()
        assertAppears(first)
        assertDisappears(second)

        tap("Weiter")
        assertAppears(second)
        tap("Weiter")
        assertAppears(third)
        assertDisappears(app.buttons["Weiter"])
        attachScreenshot("Letzter Schritt")

        tap("Fertig")
        assertAppears(done)
        assertDisappears(third)
        assertDisappears(app.buttons["Fertig"])
        attachScreenshot("Guten Appetit")

        tapPreviousStep()
        assertAppears(third)
        assertDisappears(done)

        tap("Fertig")
        tap("Kochmodus beenden")
        assertAppears(app.navigationBars["Rezept"])
    }

    // MARK: Einkauf

    func testShoppingList() {
        let open = shoppingRow("2 TL Currypulver", value: "Offen")
        let checked = shoppingRow("2 TL Currypulver", value: "Abgehakt")
        let doneTitle = element("Erledigt")

        launch("-tab", "shopping")
        assertAppears(open)
        XCTAssertFalse(checked.exists)
        open.tap()
        assertDisappears(open)

        scroll(to: checked) { app.swipeUp() }
        XCTAssertTrue(doneTitle.exists, "Der Abschnitt „Erledigt“ fehlt")
        XCTAssertGreaterThan(checked.frame.minY, doneTitle.frame.minY, "Die Zutat steht nicht unter „Erledigt“")
        attachScreenshot("Zutat erledigt")

        // „Butter“ ist deutsch wie englisch richtig, die Autokorrektur lässt es deshalb stehen.
        let field = app.textFields["Eigener Eintrag"]
        assertAppears(field)
        field.tap()
        field.typeText("Butter\n")
        assertAppears(shoppingRow("Butter", value: "Offen"))
        XCTAssertFalse(app.buttons["Eintrag hinzufügen"].isEnabled, "Das Eingabefeld wurde nicht geleert")
        attachScreenshot("Eigener Eintrag")

        scroll(to: checked) { app.swipeUp() }
        checked.tap()
        assertDisappears(checked)
        assertDisappears(doneTitle)
        scroll(to: open) { app.swipeDown() }
        attachScreenshot("Haken entfernt")
    }

    // MARK: Woche

    func testWeekSwitching() {
        let emptyHint = element("Für diese Woche ist noch nichts geplant. Füge bei einem Tag ein Gericht hinzu.")
        let toCurrentWeek = app.buttons["Zur aktuellen Woche"]

        launch("-tab", "week")
        assertAppears(weekTitle("Diese Woche"))
        XCTAssertFalse(emptyHint.exists)
        XCTAssertFalse(toCurrentWeek.exists)

        tap("Nächste Woche")
        assertAppears(weekTitle("Nächste Woche"))
        assertDisappears(weekTitle("Diese Woche"))
        assertAppears(emptyHint)
        attachScreenshot("Nächste Woche")

        tap("Nächste Woche")
        assertAppears(weekTitle("Kalenderwoche"))
        assertDisappears(weekTitle("Nächste Woche"))

        tap("Zur aktuellen Woche")
        assertAppears(weekTitle("Diese Woche"))
        assertDisappears(weekTitle("Kalenderwoche"))
        assertDisappears(emptyHint)
        assertDisappears(toCurrentWeek)

        tap("Vorherige Woche")
        assertAppears(weekTitle("Letzte Woche"))
        assertDisappears(weekTitle("Diese Woche"))
        attachScreenshot("Letzte Woche")

        tap("Nächste Woche")
        assertAppears(weekTitle("Diese Woche"))
        assertDisappears(emptyHint)
    }

    // MARK: Timer

    /// `-systemTimers YES` schaltet trotz Demodaten die echten System-Timer ein, sonst käme nie eine Abfrage.
    func testSystemTimer() {
        launch("-screen", "cook-timer", "-systemTimers", "YES")
        assertAppears(timer("Bereit"))
        tap("Timer starten")
        allowSystemRequests()

        assertAppears(app.buttons["Pause"])
        assertAppears(timer("Läuft"))
        assertAppears(element("Der Timer läuft weiter, auch wenn du die App schließt."))
        attachScreenshot("Timer läuft")

        tap("Pause")
        assertAppears(timer("Pausiert"))
        assertAppears(app.buttons["Fortsetzen"])
        assertDisappears(app.buttons["Pause"])
        attachScreenshot("Timer pausiert")

        tap("Fortsetzen")
        assertAppears(timer("Läuft"))
        assertDisappears(app.buttons["Fortsetzen"])

        leaveApp()
        assertIslandShowsTimer()
        pauseFromSystemViews()
        app.activate()
        assertAppears(timer("Pausiert"))

        tap("Abbrechen")
        assertAppears(timer("Bereit"))
        assertAppears(app.buttons["Timer starten"])
        assertDisappears(app.buttons["Abbrechen"])
        attachScreenshot("Timer abgebrochen")
    }

    /// Auf langsamen Runnern geht der erste Druck auf die Home-Taste manchmal verloren.
    private func leaveApp() {
        for attempt in 1...2 {
            XCUIDevice.shared.press(.home)
            let deadline = Date.now.addingTimeInterval(12)
            while app.state == .runningForeground, Date.now < deadline {
                RunLoop.current.run(until: .now.addingTimeInterval(0.5))
            }
            if app.state != .runningForeground { break }
            attachScreenshot("App noch vorn nach Home-Taste \(attempt)")
        }
        XCTAssertTrue(
            [.runningBackground, .runningBackgroundSuspended].contains(app.state),
            "App nicht im Hintergrund, Zustand \(app.state.rawValue)"
        )
    }

    /// Die kompakte Insel füllt sich erst kurz nach dem Verlassen der App. Ihr Inhalt ist für den Test nur im Bild greifbar:
    /// Rechts muss helle Schrift auf überwiegend schwarzem Grund stehen.
    private func assertIslandShowsTimer() {
        let deadline = Date.now.addingTimeInterval(20)
        var isFilled = false
        repeat {
            RunLoop.current.run(until: .now.addingTimeInterval(1))
            isFilled = islandHasText(XCUIScreen.main.screenshot().image)
        } while !isFilled && Date.now < deadline
        attachScreenshot("Timer bei verlassener App")
        XCTAssertTrue(isFilled, "Die Dynamic Island zeigt keine Restzeit")
    }

    private func islandHasText(_ image: UIImage) -> Bool {
        guard let source = image.cgImage else { return false }
        let size = CGSize(width: source.width, height: source.height)
        // Restzeit rechts in der Insel, gemessen am 6,3-Zoll-Gerät der CI.
        let area = CGRect(x: size.width * 0.69, y: size.height * 0.028, width: size.width * 0.09, height: size.height * 0.018)
        guard let crop = source.cropping(to: area.integral) else { return false }
        var pixels = [UInt8](repeating: 0, count: crop.width * crop.height)
        let isDrawn = pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress, width: crop.width, height: crop.height, bitsPerComponent: 8,
                bytesPerRow: crop.width, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return false }
            context.draw(crop, in: CGRect(x: 0, y: 0, width: crop.width, height: crop.height))
            return true
        }
        guard isDrawn else { return false }
        let dark = pixels.count { $0 < 40 }
        let bright = pixels.count { $0 > 180 }
        return dark > pixels.count / 2 && bright > pixels.count / 50
    }

    /// Mitteilungszentrale (Ansicht wie auf dem Sperrbildschirm) ansehen, dann in der ausgeklappten Insel pausieren.
    private func pauseFromSystemViews() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.002))
            .press(forDuration: 0.1, thenDragTo: springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.8)))
        RunLoop.current.run(until: .now.addingTimeInterval(3))
        attachScreenshot("Timer in der Mitteilungszentrale")
        XCUIDevice.shared.press(.home)
        RunLoop.current.run(until: .now.addingTimeInterval(2))

        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.037)).press(forDuration: 1.2)
        let pause = springboard.buttons["Pause"]
        let isExpanded = pause.waitForExistence(timeout: 10)
        attachScreenshot("Dynamic Island ausgeklappt")
        let hierarchy = XCTAttachment(string: springboard.debugDescription)
        hierarchy.name = "Elemente bei ausgeklappter Insel"
        hierarchy.lifetime = .keepAlways
        add(hierarchy)
        XCTAssertTrue(isExpanded, "Kein Pause-Button in der ausgeklappten Insel")
        pause.tap()
        // Das System weckt dafür die App, auf langsamen Runnern dauert das.
        let isPaused = springboard.buttons["Fortsetzen"].waitForExistence(timeout: 60)
        attachScreenshot("Dynamic Island nach Pause")
        XCTAssertTrue(isPaused, "Pausieren in der Insel wirkt nicht")
    }

    /// Erst die Alarme, danach nur im Ersatzfall die Mitteilungen.
    private func allowSystemRequests() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        var titles: [String] = []
        while titles.count < 2, springboard.alerts.firstMatch.waitForExistence(timeout: titles.isEmpty ? 15 : 3) {
            let title = springboard.alerts.firstMatch.label
            attachScreenshot("Systemabfrage \(titles.count + 1)")
            let alert = springboard.alerts[title]
            alert.buttons.matching(NSPredicate(format: "label IN {'Erlauben', 'Allow', 'OK'}")).firstMatch.tap()
            assertDisappears(alert)
            titles.append(title)
        }
        XCTAssertFalse(
            titles.isEmpty,
            "Keine Systemabfrage: Entweder wirkt -systemTimers nicht oder die Erlaubnis besteht schon (App im Simulator löschen)."
        )
    }

    // MARK: Hilfen

    private func launch(_ arguments: String...) {
        continueAfterFailure = false
        app.launchArguments = ["-demoData", "-AppleLanguages", "(de)", "-AppleLocale", "de_DE"] + arguments
        app.launch()
    }

    /// Unabhängig vom Elementtyp, den SwiftUI für zusammengefasste Elemente wählt.
    private func element(_ label: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
    }

    private func shoppingRow(_ label: String, value: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND value == %@", label, value)).firstMatch
    }

    /// Titel samt Zeitraum. Der Strich unterscheidet ihn vom gleichnamigen Pfeil-Button.
    private func weekTitle(_ title: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS '–'", title)).firstMatch
    }

    private func timer(_ status: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == 'Timer' AND value BEGINSWITH %@", status)).firstMatch
    }

    private func tap(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons[label]
        assertAppears(button, file: file, line: line)
        button.tap()
    }

    /// „Zurück“ kann auch in der Navigationsleiste stehen, gemeint ist der untere Button.
    private func tapPreviousStep(file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons.matching(NSPredicate(format: "label == 'Zurück'")).allElementsBoundByIndex
            .max { $0.frame.minY < $1.frame.minY }
        guard let button else { return XCTFail("„Zurück“ fehlt", file: file, line: line) }
        button.tap()
    }

    /// Listen erzeugen Zeilen erst beim Scrollen.
    private func scroll(to element: XCUIElement, by swipe: () -> Void, file: StaticString = #filePath, line: UInt = #line) {
        for _ in 0..<6 {
            if element.exists, element.isHittable { return }
            swipe()
        }
        XCTAssertTrue(element.exists && element.isHittable, "Nicht erreichbar: \(element)", file: file, line: line)
    }

    private func assertAppears(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 15), "Fehlt: \(element)", file: file, line: line)
    }

    private func assertDisappears(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForNonExistence(timeout: 5), "Noch da: \(element)", file: file, line: line)
    }

    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
