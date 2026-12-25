import Core
import Foundation
import SwiftData

/// Inhalt eines `ShoppingCheck` als reiner Wert.
struct ShoppingCheckRecord: Sendable, Hashable {
    var itemKey: String
    var weekStart: Date
    var amount: Double?
}

extension ShoppingCheckRecord {
    init(_ check: ShoppingCheck) {
        self.init(itemKey: check.itemKey, weekStart: check.weekStart, amount: check.amount)
    }
}

enum ShoppingChecks {
    /// Abgehakt, solange der Bedarf die beim Abhaken gemerkte Menge nicht übersteigt.
    static func isChecked(_ item: ShoppingItem, in week: PlanWeek, records: [ShoppingCheckRecord]) -> Bool {
        records.contains { record in
            guard belongs(record, to: item, in: week) else { return false }
            guard let needed = item.amount else { return true }
            guard let bought = record.amount else { return false }
            // Toleranz gegen Rundungsfehler beim Aufsummieren in anderer Reihenfolge.
            return needed <= bought + max(0.001, bought * 0.000_001)
        }
    }

    /// Ersetzt vorhandene Einträge der Position, dadurch bleiben keine veralteten oder doppelten zurück.
    static func setChecked(
        _ checked: Bool,
        item: ShoppingItem,
        in week: PlanWeek,
        existing: [ShoppingCheck],
        context: ModelContext
    ) {
        for check in existing where belongs(ShoppingCheckRecord(check), to: item, in: week) {
            context.delete(check)
        }
        if checked {
            context.insert(ShoppingCheck(itemKey: item.itemKey, weekStart: week.start, amount: item.amount))
        }
    }

    /// Einträge, die mehr als vier Wochen zurückliegen. Innerhalb einer Woche bleiben auch Einträge ohne
    /// aktuelle Position erhalten: Wird das Gericht wieder eingeplant, ist die Zutat ja schon gekauft.
    static func isOutdated(_ record: ShoppingCheckRecord, currentWeek: PlanWeek) -> Bool {
        record.weekStart < currentWeek.advanced(byWeeks: -4).start
    }

    static func deleteOutdated(_ checks: [ShoppingCheck], currentWeek: PlanWeek, context: ModelContext) {
        for check in checks where isOutdated(ShoppingCheckRecord(check), currentWeek: currentWeek) {
            context.delete(check)
        }
    }

    private static func belongs(_ record: ShoppingCheckRecord, to item: ShoppingItem, in week: PlanWeek) -> Bool {
        record.itemKey == item.itemKey && week.isSameWeek(start: record.weekStart)
    }
}
