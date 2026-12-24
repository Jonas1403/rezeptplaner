import Testing
@testable import Planner

@Suite struct PlacementHoldTests {
    @Test(arguments: [false, true])
    func rowStaysUntilReleased(wasChecked: Bool) {
        var hold = PlacementHold()
        hold.hold("a", wasChecked: wasChecked)
        #expect(hold.isDone("a", isChecked: !wasChecked) == wasChecked)
        #expect(hold.isDone("b", isChecked: true))
        #expect(!hold.isDone("b", isChecked: false))
        hold.releaseAll()
        #expect(hold.isEmpty)
        #expect(hold.isDone("a", isChecked: !wasChecked) == !wasChecked)
    }

    @Test func repeatedTapsKeepFirstPlace() {
        var hold = PlacementHold()
        hold.hold("a", wasChecked: false)
        hold.hold("a", wasChecked: true)
        #expect(!hold.isDone("a", isChecked: false))
        hold.hold("a", wasChecked: false)
        #expect(!hold.isDone("a", isChecked: true))
    }

    @Test func everyTapRestartsWaiting() {
        var hold = PlacementHold()
        hold.hold("a", wasChecked: false)
        let first = hold.revision
        hold.hold("b", wasChecked: true)
        let second = hold.revision
        #expect(second != first)
        // Sonst würde das Loslassen selbst eine neue Wartezeit starten.
        hold.releaseAll()
        #expect(hold.revision == second)
    }
}
