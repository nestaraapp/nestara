import Foundation
import Testing
@testable import Nestara

struct RecognitionServiceTests {

    private static var calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/New_York") ?? .current
        return cal
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int,
                      hour: Int = 9, minute: Int = 0) -> Date {
        Self.calendar.date(from: DateComponents(
            year: year, month: month, day: day,
            hour: hour, minute: minute
        )) ?? Date()
    }

    // MARK: - nextStreak

    @Test func firstCompletionStartsStreakAtOne() {
        let outcome = RecognitionService.nextStreak(
            currentStreak: 0,
            lastStreakDate: nil,
            completionDate: date(2026, 5, 5),
            calendar: Self.calendar
        )
        #expect(outcome == .set(1))
    }

    @Test func sameDayCompletionDoesNotChangeStreak() {
        let today = date(2026, 5, 5, hour: 14)
        let earlierToday = date(2026, 5, 5, hour: 9)
        let outcome = RecognitionService.nextStreak(
            currentStreak: 3,
            lastStreakDate: earlierToday,
            completionDate: today,
            calendar: Self.calendar
        )
        #expect(outcome == .unchanged)
    }

    @Test func consecutiveDayIncrementsStreak() {
        let yesterday = date(2026, 5, 4)
        let today = date(2026, 5, 5)
        let outcome = RecognitionService.nextStreak(
            currentStreak: 3,
            lastStreakDate: yesterday,
            completionDate: today,
            calendar: Self.calendar
        )
        #expect(outcome == .set(4))
    }

    @Test func gapResetsStreakToOne() {
        let threeDaysAgo = date(2026, 5, 2)
        let today = date(2026, 5, 5)
        let outcome = RecognitionService.nextStreak(
            currentStreak: 8,
            lastStreakDate: threeDaysAgo,
            completionDate: today,
            calendar: Self.calendar
        )
        #expect(outcome == .set(1))
    }

    // MARK: - resetIfStale

    @Test func resetIfStaleReturnsZeroAfterTwoDayGap() {
        let twoDaysAgo = date(2026, 5, 3)
        let today = date(2026, 5, 5)
        let result = RecognitionService.resetIfStale(
            currentStreak: 5,
            lastStreakDate: twoDaysAgo,
            now: today,
            calendar: Self.calendar
        )
        #expect(result == 0)
    }

    @Test func resetIfStaleNilWhenLastDateIsYesterday() {
        let yesterday = date(2026, 5, 4)
        let today = date(2026, 5, 5)
        let result = RecognitionService.resetIfStale(
            currentStreak: 5,
            lastStreakDate: yesterday,
            now: today,
            calendar: Self.calendar
        )
        #expect(result == nil)
    }

    @Test func resetIfStaleNilWhenLastDateIsToday() {
        let today = date(2026, 5, 5, hour: 9)
        let later = date(2026, 5, 5, hour: 18)
        let result = RecognitionService.resetIfStale(
            currentStreak: 5,
            lastStreakDate: today,
            now: later,
            calendar: Self.calendar
        )
        #expect(result == nil)
    }

    @Test func resetIfStaleNilWhenStreakIsZero() {
        let twoDaysAgo = date(2026, 5, 3)
        let today = date(2026, 5, 5)
        let result = RecognitionService.resetIfStale(
            currentStreak: 0,
            lastStreakDate: twoDaysAgo,
            now: today,
            calendar: Self.calendar
        )
        #expect(result == nil)
    }

    // MARK: - Point-earning activity types

    @Test func choreActivityEarnsPoints() {
        let event = ActivityEvent(type: "chore", userId: "u1", message: "done", points: 5)
        #expect(event.earnsPoints)
    }

    @Test func todoItemActivityEarnsPoints() {
        let event = ActivityEvent(type: "todoItem", userId: "u1", message: "done", points: 5)
        #expect(event.earnsPoints)
    }

    @Test func badgeActivityDoesNotEarnPoints() {
        let event = ActivityEvent(type: "badge", userId: "u1", message: "earned")
        #expect(event.earnsPoints == false)
    }
}
