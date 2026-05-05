import Foundation
import Testing
@testable import Nestara

struct ChoreServiceTests {

    private static var calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/New_York") ?? .current
        return cal
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int,
                      hour: Int = 9, minute: Int = 0, second: Int = 0) -> Date {
        Self.calendar.date(from: DateComponents(
            year: year, month: month, day: day,
            hour: hour, minute: minute, second: second
        )) ?? Date()
    }

    private func makeChore(title: String = "Trash",
                           recurrence: String = "FREQ=DAILY",
                           dueTime: String = "20:00",
                           points: Int = 10,
                           photoRequired: Bool = false,
                           active: Bool = true,
                           createdAt: Date? = nil) -> Chore {
        Chore(
            id: "c1",
            title: title,
            description: nil,
            assignedTo: "u1",
            recurrence: recurrence,
            dueTime: dueTime,
            points: points,
            photoRequired: photoRequired,
            active: active,
            templateId: nil,
            createdBy: "p1",
            createdAt: createdAt
        )
    }

    // MARK: - Recurrence / due-today

    @Test func dailyChoreDueEveryDay() {
        let anchor = date(2026, 5, 1)
        let chore = makeChore(recurrence: "FREQ=DAILY", createdAt: anchor)
        let monday = date(2026, 5, 4)
        let tuesday = date(2026, 5, 5)
        let saturday = date(2026, 5, 9)
        #expect(chore.isDueToday(now: monday, calendar: Self.calendar))
        #expect(chore.isDueToday(now: tuesday, calendar: Self.calendar))
        #expect(chore.isDueToday(now: saturday, calendar: Self.calendar))
    }

    @Test func weeklyByDayOnlyOnSelectedDays() {
        let anchor = date(2026, 5, 4) // Monday
        let chore = makeChore(recurrence: "FREQ=WEEKLY;BYDAY=MO,WE",
                              createdAt: anchor)
        let monday = anchor
        let tuesday = date(2026, 5, 5)
        let wednesday = date(2026, 5, 6)
        let friday = date(2026, 5, 8)
        #expect(chore.isDueToday(now: monday, calendar: Self.calendar))
        #expect(!chore.isDueToday(now: tuesday, calendar: Self.calendar))
        #expect(chore.isDueToday(now: wednesday, calendar: Self.calendar))
        #expect(!chore.isDueToday(now: friday, calendar: Self.calendar))
    }

    @Test func archivedChoreNeverDue() {
        let anchor = date(2026, 5, 1)
        let chore = makeChore(recurrence: "FREQ=DAILY",
                              active: false,
                              createdAt: anchor)
        #expect(!chore.isDueToday(now: date(2026, 5, 5), calendar: Self.calendar))
    }

    // MARK: - onTime detection

    @Test func onTimeAtExactDueTime() {
        let chore = makeChore(dueTime: "20:00")
        let dueMoment = date(2026, 5, 5, hour: 20, minute: 0)
        #expect(chore.isOnTime(completedAt: dueMoment, calendar: Self.calendar))
    }

    @Test func onTimeJustBeforeDueTime() {
        let chore = makeChore(dueTime: "20:00")
        let just = date(2026, 5, 5, hour: 19, minute: 59, second: 59)
        #expect(chore.isOnTime(completedAt: just, calendar: Self.calendar))
    }

    @Test func notOnTimeJustPastDueTime() {
        let chore = makeChore(dueTime: "20:00")
        let just = date(2026, 5, 5, hour: 20, minute: 0, second: 1)
        #expect(!chore.isOnTime(completedAt: just, calendar: Self.calendar))
    }

    @Test func unparseableDueTimeDefaultsToOnTime() {
        let chore = makeChore(dueTime: "noon")
        let any = date(2026, 5, 5, hour: 23, minute: 59)
        #expect(chore.isOnTime(completedAt: any, calendar: Self.calendar))
    }

    // MARK: - Points award math

    @Test func fullPointsWhenOnTime() {
        let chore = makeChore(points: 10)
        let onTime = date(2026, 5, 5, hour: 19, minute: 0)
        #expect(chore.pointsAwarded(completedAt: onTime, calendar: Self.calendar) == 10)
    }

    @Test func halfPointsWhenLate() {
        let chore = makeChore(points: 10)
        let late = date(2026, 5, 5, hour: 21, minute: 0)
        #expect(chore.pointsAwarded(completedAt: late, calendar: Self.calendar) == 5)
    }

    @Test func halfPointsRoundsDown() {
        let chore = makeChore(points: 7)
        let late = date(2026, 5, 5, hour: 21, minute: 0)
        #expect(chore.pointsAwarded(completedAt: late, calendar: Self.calendar) == 3)
    }

    @Test func halfPointsOfOneIsZero() {
        let chore = makeChore(points: 1)
        let late = date(2026, 5, 5, hour: 21, minute: 0)
        #expect(chore.pointsAwarded(completedAt: late, calendar: Self.calendar) == 0)
    }

    // MARK: - Template round-trip

    @Test func saveAsTemplateProducesMatchingDefaults() {
        let chore = makeChore(
            title: "Trash",
            recurrence: "FREQ=WEEKLY;BYDAY=MO",
            dueTime: "07:00",
            points: 5,
            photoRequired: true
        )
        let template = chore.toTemplate(createdBy: "p1")
        #expect(template.title == "Trash")
        #expect(template.defaultPoints == 5)
        #expect(template.defaultDueTime == "07:00")
        #expect(template.defaultPhotoRequired)
        #expect(template.defaultRecurrence == "FREQ=WEEKLY;BYDAY=MO")
        #expect(template.createdBy == "p1")
        #expect(template.useCount == 0)
    }

    @Test func makeChoreFromTemplateUsesDefaults() {
        let template = ChoreTemplate(
            id: "t1",
            title: "Vacuum",
            description: "Living room and hall",
            defaultPoints: 8,
            defaultDueTime: "18:00",
            defaultPhotoRequired: false,
            defaultRecurrence: "FREQ=WEEKLY;BYDAY=SA",
            createdBy: "p1",
            createdAt: nil,
            useCount: 3
        )
        let chore = template.makeChore(assignTo: "u1", createdBy: "p1")
        #expect(chore.title == "Vacuum")
        #expect(chore.assignedTo == "u1")
        #expect(chore.points == 8)
        #expect(chore.dueTime == "18:00")
        #expect(chore.recurrence == "FREQ=WEEKLY;BYDAY=SA")
        #expect(chore.templateId == "t1")
        #expect(chore.active)
    }

    @Test func makeChoreFromTemplateAllowsOverrides() {
        let template = ChoreTemplate(
            id: "t1",
            title: "Vacuum",
            defaultPoints: 8,
            defaultDueTime: "18:00",
            defaultPhotoRequired: false,
            defaultRecurrence: "FREQ=WEEKLY;BYDAY=SA",
            createdBy: "p1"
        )
        let chore = template.makeChore(
            assignTo: "u1",
            createdBy: "p1",
            customRecurrence: "FREQ=DAILY",
            customDueTime: "09:00"
        )
        #expect(chore.recurrence == "FREQ=DAILY")
        #expect(chore.dueTime == "09:00")
        #expect(chore.points == 8) // unchanged
    }

    // MARK: - todayKey

    @Test func todayKeyFormatsAsISODate() {
        let day = date(2026, 5, 5)
        let key = ChoreService.todayKey(day, calendar: Self.calendar)
        #expect(key == "2026-05-05")
    }
}
