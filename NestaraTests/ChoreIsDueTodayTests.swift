import Foundation
import Testing
@testable import Nestara

struct ChoreIsDueTodayTests {

    private static var calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        return cal
    }()

    private func makeChore(recurrence: String, createdAt: Date?) -> Chore {
        Chore(
            id: "c1",
            title: "T",
            description: nil,
            assignedTo: "u1",
            recurrence: recurrence,
            dueTime: "20:00",
            points: 10,
            photoRequired: false,
            active: true,
            templateId: nil,
            createdBy: "u1",
            createdAt: createdAt
        )
    }

    @Test func weeklyOnWednesdayIsDueOnWednesday() {
        let now = Self.calendar.date(from: DateComponents(
            year: 2026, month: 5, day: 6, hour: 15, minute: 55))!
        let anchor = Self.calendar.date(from: DateComponents(
            year: 2026, month: 5, day: 6, hour: 15, minute: 50))!
        let chore = makeChore(recurrence: "FREQ=WEEKLY;BYDAY=WE", createdAt: anchor)
        #expect(chore.isDueToday(now: now) == true)
    }

    @Test func weeklyOnWednesdayWithAnchorLastWeekIsDueOnWednesday() {
        let now = Self.calendar.date(from: DateComponents(
            year: 2026, month: 5, day: 6, hour: 15, minute: 55))!
        let anchor = Self.calendar.date(from: DateComponents(
            year: 2026, month: 4, day: 29, hour: 8, minute: 0))!
        let chore = makeChore(recurrence: "FREQ=WEEKLY;BYDAY=WE", createdAt: anchor)
        #expect(chore.isDueToday(now: now) == true)
    }

    @Test func dailyIsDueAnyDay() {
        let now = Self.calendar.date(from: DateComponents(
            year: 2026, month: 5, day: 6, hour: 15, minute: 55))!
        let anchor = Self.calendar.date(from: DateComponents(
            year: 2026, month: 5, day: 1, hour: 8, minute: 0))!
        let chore = makeChore(recurrence: "FREQ=DAILY", createdAt: anchor)
        #expect(chore.isDueToday(now: now) == true)
    }

    @Test func weeklyChoreCreatedTodayWithSubSecondPrecision() {
        // Real Firestore timestamps land with sub-second precision.
        // 2026-05-06 22:43:29 UTC = 2026-05-06 15:43:29 PDT (Wed)
        let anchor = Date(timeIntervalSince1970: 1_778_107_409.456)
        // 2026-05-06 23:15:17 UTC
        let now = Date(timeIntervalSince1970: 1_778_109_317.789)
        let chore = makeChore(recurrence: "FREQ=WEEKLY;BYDAY=WE", createdAt: anchor)
        #expect(chore.isDueToday(now: now) == true)
    }

    @Test func nilCreatedAtFallsBackToDayStart() {
        let now = Self.calendar.date(from: DateComponents(
            year: 2026, month: 5, day: 6, hour: 15, minute: 55))!
        let chore = makeChore(recurrence: "FREQ=WEEKLY;BYDAY=WE", createdAt: nil)
        #expect(chore.isDueToday(now: now) == true)
    }
}
