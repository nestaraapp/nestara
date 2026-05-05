import Foundation
import Testing
@testable import Nestara

struct RecurrenceRuleTests {

    private static var calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        return cal
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 9, minute: Int = 0) -> Date {
        Self.calendar.date(from: DateComponents(year: year, month: month, day: day,
                                                hour: hour, minute: minute)) ?? Date()
    }

    // MARK: - Parsing

    @Test func parseDailyWithCount() {
        let rule = RecurrenceRule.parse("FREQ=DAILY;COUNT=5")
        #expect(rule != nil)
        #expect(rule?.frequency == .daily)
        #expect(rule?.count == 5)
        #expect(rule?.interval == 1)
        #expect(rule?.byDay.isEmpty == true)
    }

    @Test func parseWeeklyWithByDay() {
        let rule = RecurrenceRule.parse("FREQ=WEEKLY;BYDAY=MO,WE,FR")
        #expect(rule?.frequency == .weekly)
        #expect(rule?.byDay == [.monday, .wednesday, .friday])
    }

    @Test func parseInterval() {
        let rule = RecurrenceRule.parse("FREQ=MONTHLY;INTERVAL=2")
        #expect(rule?.frequency == .monthly)
        #expect(rule?.interval == 2)
    }

    @Test func parseUntil() {
        let rule = RecurrenceRule.parse("FREQ=DAILY;UNTIL=20260601T000000Z")
        #expect(rule?.until != nil)
    }

    @Test func parseRejectsMissingFreq() {
        #expect(RecurrenceRule.parse("INTERVAL=2") == nil)
    }

    // MARK: - Expansion

    @Test func dailyExpansionByCount() {
        let rule = RecurrenceRule.parse("FREQ=DAILY;COUNT=3")
        let start = date(2026, 5, 5)
        let range = DateInterval(start: start, end: start.addingTimeInterval(60 * 86_400))
        let dates = rule?.expandedDates(from: start, in: range) ?? []
        #expect(dates.count == 3)
        #expect(Self.calendar.isDate(dates[0], inSameDayAs: date(2026, 5, 5)))
        #expect(Self.calendar.isDate(dates[1], inSameDayAs: date(2026, 5, 6)))
        #expect(Self.calendar.isDate(dates[2], inSameDayAs: date(2026, 5, 7)))
    }

    @Test func dailyWithIntervalSkipsDays() {
        let rule = RecurrenceRule.parse("FREQ=DAILY;INTERVAL=3;COUNT=4")
        let start = date(2026, 5, 5)
        let range = DateInterval(start: start, end: start.addingTimeInterval(60 * 86_400))
        let dates = rule?.expandedDates(from: start, in: range) ?? []
        #expect(dates.count == 4)
        #expect(Self.calendar.isDate(dates[1], inSameDayAs: date(2026, 5, 8)))
        #expect(Self.calendar.isDate(dates[3], inSameDayAs: date(2026, 5, 14)))
    }

    @Test func weeklyDefaultsToStartWeekday() {
        let rule = RecurrenceRule.parse("FREQ=WEEKLY;COUNT=4")
        // Monday May 4 2026
        let start = date(2026, 5, 4)
        let range = DateInterval(start: start, end: start.addingTimeInterval(120 * 86_400))
        let dates = rule?.expandedDates(from: start, in: range) ?? []
        #expect(dates.count == 4)
        #expect(Self.calendar.isDate(dates[1], inSameDayAs: date(2026, 5, 11)))
        #expect(Self.calendar.isDate(dates[3], inSameDayAs: date(2026, 5, 25)))
    }

    @Test func weeklyByDayMonWedFri() {
        let rule = RecurrenceRule.parse("FREQ=WEEKLY;BYDAY=MO,WE,FR;COUNT=6")
        // Monday May 4 2026
        let start = date(2026, 5, 4)
        let range = DateInterval(start: start, end: start.addingTimeInterval(120 * 86_400))
        let dates = rule?.expandedDates(from: start, in: range) ?? []
        #expect(dates.count == 6)
        #expect(Self.calendar.isDate(dates[0], inSameDayAs: date(2026, 5, 4))) // Mon
        #expect(Self.calendar.isDate(dates[1], inSameDayAs: date(2026, 5, 6))) // Wed
        #expect(Self.calendar.isDate(dates[2], inSameDayAs: date(2026, 5, 8))) // Fri
        #expect(Self.calendar.isDate(dates[3], inSameDayAs: date(2026, 5, 11))) // Mon
        #expect(Self.calendar.isDate(dates[5], inSameDayAs: date(2026, 5, 15))) // Fri week 2
    }

    @Test func weeklyByDaySkipsBeforeStartInStartWeek() {
        // Tuesday start, BYDAY includes Mon — Mon of the start week should be skipped.
        let rule = RecurrenceRule.parse("FREQ=WEEKLY;BYDAY=MO,WE;COUNT=4")
        let start = date(2026, 5, 5) // Tuesday
        let range = DateInterval(start: start, end: start.addingTimeInterval(60 * 86_400))
        let dates = rule?.expandedDates(from: start, in: range) ?? []
        #expect(dates.count == 4)
        // First should be Wed May 6 (not Mon May 4)
        #expect(Self.calendar.isDate(dates[0], inSameDayAs: date(2026, 5, 6)))
        #expect(Self.calendar.isDate(dates[1], inSameDayAs: date(2026, 5, 11)))
        #expect(Self.calendar.isDate(dates[2], inSameDayAs: date(2026, 5, 13)))
        #expect(Self.calendar.isDate(dates[3], inSameDayAs: date(2026, 5, 18)))
    }

    @Test func untilHaltsExpansion() {
        let rule = RecurrenceRule.parse("FREQ=DAILY;UNTIL=20260510T000000Z")
        let start = date(2026, 5, 5)
        let range = DateInterval(start: start, end: start.addingTimeInterval(60 * 86_400))
        let dates = rule?.expandedDates(from: start, in: range) ?? []
        #expect(!dates.isEmpty)
        #expect(dates.count <= 6) // 5 May → 10 May UTC, exact count depends on TZ but bounded
    }

    @Test func rangeFiltersOutsideOccurrences() {
        let rule = RecurrenceRule.parse("FREQ=DAILY;COUNT=10")
        let start = date(2026, 5, 5)
        let rangeStart = start.addingTimeInterval(2 * 86_400)
        let rangeEnd = start.addingTimeInterval(5 * 86_400)
        let range = DateInterval(start: rangeStart, end: rangeEnd)
        let dates = rule?.expandedDates(from: start, in: range) ?? []
        // Only the dates that fall within [rangeStart, rangeEnd] should appear.
        for date in dates { #expect(range.contains(date)) }
    }
}
