import Foundation

/// Eine Kalenderwoche. Rechnet in Kalendertagen statt in 24-Stunden-Schritten, wegen der Zeitumstellung.
struct PlanWeek: Sendable, Hashable {
    let start: Date
    let calendar: Calendar

    init(containing date: Date, calendar: Calendar = .current) {
        self.calendar = calendar
        start = calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
    }

    /// Beginn der sieben Tage.
    var days: [Date] {
        (0..<7).map(day(atOffset:))
    }

    /// Beginn der Folgewoche, gehört nicht mehr dazu.
    var end: Date { day(atOffset: 7) }

    var next: PlanWeek { advanced(byWeeks: 1) }
    var previous: PlanWeek { advanced(byWeeks: -1) }

    func advanced(byWeeks weeks: Int) -> PlanWeek {
        PlanWeek(containing: day(atOffset: weeks * 7), calendar: calendar)
    }

    func contains(_ date: Date) -> Bool {
        date >= start && date < end
    }

    /// Vergleicht gespeicherte Wochenanfänge mit Spielraum, damit ein Wechsel der Zeitzone
    /// oder des ersten Wochentags die Zuordnung nicht verliert.
    func isSameWeek(start other: Date) -> Bool {
        abs(other.timeIntervalSince(start)) < 3.5 * 24 * 60 * 60
    }

    /// Zeitpunkt zum Speichern eines Gerichts: mittags, damit der Tag kleine Zeitzonenwechsel übersteht.
    func mealDate(on day: Date) -> Date {
        calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
    }

    /// Alle sieben Tage mit ihren Mahlzeiten, auch leere. Mahlzeiten anderer Wochen fallen weg.
    func schedule<Meal>(_ meals: [Meal], date: (Meal) -> Date) -> [PlanDay<Meal>] {
        days.map { day in
            PlanDay(date: day, meals: meals.filter { calendar.isDate(date($0), inSameDayAs: day) })
        }
    }

    private func day(atOffset offset: Int) -> Date {
        let date = calendar.date(byAdding: .day, value: offset, to: start) ?? start
        return calendar.startOfDay(for: date)
    }
}

struct PlanDay<Meal>: Identifiable {
    let date: Date
    let meals: [Meal]

    var id: Date { date }
}
