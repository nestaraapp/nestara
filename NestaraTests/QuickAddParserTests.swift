import Foundation
import Testing

@testable import Nestara

struct QuickAddParserTests {
    private let calendar = Calendar.current

    @Test func plainTextCarriesNoDate() {
        let result = QuickAddParser.parse("Buy stamps")
        #expect(result.date == nil)
        #expect(result.hasDate == false)
        #expect(result.title == "Buy stamps")
    }

    @Test func longerPlainTextCarriesNoDate() {
        let result = QuickAddParser.parse("Call the plumber about the sink")
        #expect(result.date == nil)
        #expect(result.title == "Call the plumber about the sink")
    }

    @Test func tomorrowWithTimeResolvesToTomorrowMorning() throws {
        let result = QuickAddParser.parse("Dentist tomorrow 8am")
        let date = try #require(result.date)
        let expectedDay = try #require(calendar.date(byAdding: .day, value: 1, to: Date()))

        #expect(calendar.isDate(date, inSameDayAs: expectedDay))
        #expect(calendar.component(.hour, from: date) == 8)
        #expect(result.timeIsSignificant)
        #expect(result.title == "Dentist")
    }

    @Test func weekdayWithTimeKeepsTheTitleAndTime() throws {
        let result = QuickAddParser.parse("Soccer practice Thursday 4pm")
        let date = try #require(result.date)

        // 5 == Thursday in the Gregorian calendar.
        #expect(calendar.component(.weekday, from: date) == 5)
        #expect(calendar.component(.hour, from: date) == 16)
        #expect(result.timeIsSignificant)
        #expect(result.title == "Soccer practice")
    }

    @Test func dateOnlyFallsBackToTheDefaultHour() throws {
        let result = QuickAddParser.parse("Dentist on September 3")
        let date = try #require(result.date)

        #expect(calendar.component(.month, from: date) == 9)
        #expect(calendar.component(.day, from: date) == 3)
        #expect(calendar.component(.hour, from: date) == QuickAddParser.defaultHour)
        #expect(result.timeIsSignificant == false)
        // The stranded "on" is dropped along with the date phrase.
        #expect(result.title == "Dentist")
    }

    @Test func emptyInputIsInert() {
        let result = QuickAddParser.parse("   ")
        #expect(result.date == nil)
        #expect(result.title.isEmpty)
    }

    @Test func aBareDateKeepsTheOriginalTextAsTheTitle() throws {
        let result = QuickAddParser.parse("tomorrow 8am")
        _ = try #require(result.date)
        #expect(result.title == "tomorrow 8am")
    }
}
