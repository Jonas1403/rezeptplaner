/// Hält eine gerade getippte Zeile kurz in ihrem Abschnitt, damit das Häkchen dort zu sehen ist.
/// Betrifft nur die Anzeige. Ohne Eintrag entscheidet der gespeicherte Stand.
struct PlacementHold {
    private var isDoneByID: [AnyHashable: Bool] = [:]
    /// Steigt mit jedem Tipp und startet damit die Wartezeit neu.
    private(set) var revision = 0

    var isEmpty: Bool { isDoneByID.isEmpty }

    /// - Parameter wasChecked: Stand vor dem Tipp. Zählt nur beim ersten Tipp, danach bleibt die Zeile, wo sie ist.
    mutating func hold(_ id: some Hashable, wasChecked: Bool) {
        if isDoneByID[AnyHashable(id)] == nil { isDoneByID[AnyHashable(id)] = wasChecked }
        revision += 1
    }

    mutating func releaseAll() {
        isDoneByID = [:]
    }

    /// Ob die Zeile unter „Erledigt“ steht.
    func isDone(_ id: some Hashable, isChecked: Bool) -> Bool {
        isDoneByID[AnyHashable(id)] ?? isChecked
    }
}
