import Core
import Foundation
import SwiftData
import Testing
@testable import Planner

@Suite struct ShoppingChecksTests {
    private func makeWeek() throws -> PlanWeek {
        let calendar = try testCalendar()
        return PlanWeek(containing: try testDate(2026, 3, 25, in: calendar), calendar: calendar)
    }

    private func item(_ amount: Double?) -> ShoppingItem {
        ShoppingItem(itemKey: "tomate|mass", name: "Tomaten", amount: amount, displayUnit: .gram, recipeTitles: [])
    }

    @Test func reopensOnlyWhenNeedRises() throws {
        let week = try makeWeek()
        let records = [ShoppingCheckRecord(itemKey: "tomate|mass", weekStart: week.start, amount: 500)]
        #expect(ShoppingChecks.isChecked(item(500), in: week, records: records))
        #expect(ShoppingChecks.isChecked(item(500.000_000_1), in: week, records: records))
        #expect(ShoppingChecks.isChecked(item(300), in: week, records: records))
        #expect(!ShoppingChecks.isChecked(item(600), in: week, records: records))
    }

    @Test func checksCountPerWeekAndKey() throws {
        let week = try makeWeek()
        let record = ShoppingCheckRecord(itemKey: "tomate|mass", weekStart: week.start, amount: 500)
        var other = record
        other.itemKey = "tomate|count"
        #expect(!ShoppingChecks.isChecked(item(500), in: week.next, records: [record]))
        #expect(!ShoppingChecks.isChecked(item(500), in: week.previous, records: [record]))
        #expect(!ShoppingChecks.isChecked(item(500), in: week, records: [other]))
        #expect(!ShoppingChecks.isChecked(item(500), in: week, records: []))
    }

    @Test func itemWithoutAmountCanBeChecked() throws {
        let week = try makeWeek()
        let record = ShoppingCheckRecord(itemKey: "tomate|mass", weekStart: week.start, amount: nil)
        #expect(ShoppingChecks.isChecked(item(nil), in: week, records: [record]))
        #expect(!ShoppingChecks.isChecked(item(1), in: week, records: [record]))
    }

    @Test func checkSurvivesTimeZoneChange() throws {
        let berlin = try makeWeek()
        let newYork = PlanWeek(containing: berlin.days[2], calendar: try testCalendar(zone: "America/New_York"))
        let record = ShoppingCheckRecord(itemKey: "tomate|mass", weekStart: berlin.start, amount: 500)
        #expect(ShoppingChecks.isChecked(item(500), in: newYork, records: [record]))
    }

    @Test func oldRecordsAreOutdated() throws {
        let week = try makeWeek()
        func record(_ weeks: Int) -> ShoppingCheckRecord {
            ShoppingCheckRecord(itemKey: "tomate|mass", weekStart: week.advanced(byWeeks: weeks).start, amount: 1)
        }
        #expect(ShoppingChecks.isOutdated(record(-5), currentWeek: week))
        #expect(!ShoppingChecks.isOutdated(record(-4), currentWeek: week))
        #expect(!ShoppingChecks.isOutdated(record(1), currentWeek: week))
    }

    @MainActor
    @Test func togglingKeepsSingleRecord() throws {
        let week = try makeWeek()
        let container = try Persistence.makeContainer(inMemory: true)
        let context = container.mainContext
        @MainActor func stored() throws -> [ShoppingCheck] { try context.fetch(FetchDescriptor<ShoppingCheck>()) }

        ShoppingChecks.setChecked(true, item: item(500), in: week, existing: try stored(), context: context)
        try context.save()
        ShoppingChecks.setChecked(true, item: item(800), in: week, existing: try stored(), context: context)
        try context.save()
        #expect(try stored().map(\.amount) == [800])

        ShoppingChecks.setChecked(false, item: item(800), in: week, existing: try stored(), context: context)
        try context.save()
        #expect(try stored().isEmpty)
    }
}
