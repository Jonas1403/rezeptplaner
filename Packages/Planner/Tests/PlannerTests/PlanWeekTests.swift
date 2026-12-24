import Foundation
import Testing
@testable import Planner

func testCalendar(zone: String = "Europe/Berlin", firstWeekday: Int = 2) throws -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.locale = Locale(identifier: "de_DE")
    calendar.timeZone = try #require(TimeZone(identifier: zone))
    calendar.firstWeekday = firstWeekday
    calendar.minimumDaysInFirstWeek = 4
    return calendar
}

func testDate(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0, in calendar: Calendar) throws -> Date {
    try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)))
}

@Suite struct PlanWeekTests {
    @Test func startFollowsCalendar() throws {
        let monday = try testCalendar()
        let sunday = try testCalendar(firstWeekday: 1)
        let date = try testDate(2026, 12, 31, 18, in: monday)
        let expectedMonday = try testDate(2026, 12, 28, in: monday)
        let expectedSunday = try testDate(2026, 12, 27, in: sunday)
        #expect(PlanWeek(containing: date, calendar: monday).start == expectedMonday)
        #expect(PlanWeek(containing: date, calendar: sunday).start == expectedSunday)
    }

    @Test func pagesAcrossYearChange() throws {
        let calendar = try testCalendar()
        let week = PlanWeek(containing: try testDate(2026, 12, 31, in: calendar), calendar: calendar)
        let expected = try testDate(2027, 1, 4, in: calendar)
        #expect(week.next.start == expected)
        #expect(week.next.previous == week)
        #expect(week.end == week.next.start)
    }

    @Test func directionFollowsDate() throws {
        let calendar = try testCalendar()
        let week = PlanWeek(containing: try testDate(2026, 12, 31, in: calendar), calendar: calendar)
        #expect(week.direction(to: week.next) == .forward)
        #expect(week.direction(to: week.previous) == .backward)
        #expect(week.advanced(byWeeks: 5).direction(to: week) == .backward)
        #expect(week.advanced(byWeeks: -5).direction(to: week) == .forward)
    }

    /// Umstellung am 29.03.2026 (Sommerzeit) und 25.10.2026 (Winterzeit).
    @Test(arguments: [(3, 23, 167.0), (10, 19, 169.0)])
    func daysStayAtMidnightAcrossClockChange(month: Int, firstDay: Int, hours: Double) throws {
        let calendar = try testCalendar()
        let week = PlanWeek(containing: try testDate(2026, month, firstDay + 2, in: calendar), calendar: calendar)
        #expect(week.end.timeIntervalSince(week.start) == hours * 3600)
        for (offset, day) in week.days.enumerated() {
            let expected = try testDate(2026, month, firstDay + offset, in: calendar)
            #expect(day == expected)
        }
    }

    @Test func schedulesMealsByDay() throws {
        let calendar = try testCalendar()
        let week = PlanWeek(containing: try testDate(2026, 3, 25, in: calendar), calendar: calendar)
        let meals = [
            ("Montag", try testDate(2026, 3, 23, in: calendar)),
            ("Sonntag früh", try testDate(2026, 3, 29, 0, 30, in: calendar)),
            ("Sonntag spät", try testDate(2026, 3, 29, 23, 30, in: calendar)),
            ("Folgewoche", try testDate(2026, 3, 30, in: calendar)),
        ]
        let days = week.schedule(meals) { $0.1 }
        #expect(days.count == 7)
        #expect(days[0].meals.map { $0.0 } == ["Montag"])
        #expect(days[1].meals.isEmpty)
        #expect(days[6].meals.map { $0.0 } == ["Sonntag früh", "Sonntag spät"])
        #expect(week.contains(meals[2].1))
        #expect(!week.contains(meals[3].1))
    }

    @Test func mealDateSurvivesTimeZoneChange() throws {
        let berlin = try testCalendar()
        let newYork = try testCalendar(zone: "America/New_York")
        let day = try testDate(2026, 3, 29, in: berlin)
        let stored = PlanWeek(containing: day, calendar: berlin).mealDate(on: day)
        #expect(berlin.isDate(stored, inSameDayAs: day))
        #expect(newYork.component(.day, from: stored) == 29)
    }

    @Test func titleIsRelativeToToday() throws {
        let calendar = try testCalendar()
        let now = try testDate(2026, 12, 24, 10, in: calendar)
        let week = PlanWeek(containing: now, calendar: calendar)
        #expect(week.title(now: now) == "Diese Woche")
        #expect(week.next.title(now: now) == "Nächste Woche")
        #expect(week.previous.title(now: now) == "Letzte Woche")
        #expect(week.advanced(byWeeks: -2).title(now: now) == "Kalenderwoche 50")
    }
}
