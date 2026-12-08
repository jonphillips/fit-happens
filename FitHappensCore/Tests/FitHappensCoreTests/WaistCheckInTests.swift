import FitHappensCore
import Foundation
import Testing

@Suite struct WaistCheckInTests {
  private var calendar: Calendar {
    var value = Calendar(identifier: .gregorian)
    value.timeZone = TimeZone(identifier: "America/New_York")!
    return value
  }

  @Test func weekStartsWednesdayAtLocalMidnight() throws {
    let wednesday = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 11)))
    let tuesday = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 11)))
    let afterMidnight = try #require(calendar.date(from: DateComponents(
      year: 2026, month: 12, day: 9, hour: 0, minute: 30
    )))
    #expect(calendar.component(.hour, from: WaistCheckIn.weekStart(containing: wednesday, calendar: calendar)!) == 0)
    #expect(calendar.component(.day, from: WaistCheckIn.weekStart(containing: tuesday, calendar: calendar)!) == 2)
    #expect(WaistCheckIn.isDue(now: afterMidnight, latestWaist: nil, skippedWeek: nil, calendar: calendar))
  }

  @Test func dueStateRespectsSampleAndSkipForTheCurrentWednesdayWeek() throws {
    let monday = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 9)))
    let currentWeek = try #require(WaistCheckIn.weekStart(containing: monday, calendar: calendar))
    let previousWednesday = currentWeek
    #expect(!WaistCheckIn.isDue(
      now: monday, latestWaist: HealthWaist(inches: 37, date: previousWednesday), skippedWeek: nil, calendar: calendar
    ))
    #expect(!WaistCheckIn.isDue(
      now: monday, latestWaist: nil, skippedWeek: WaistCheckIn.dayString(for: currentWeek, calendar: calendar),
      calendar: calendar
    ))
    let nextWednesday = try #require(calendar.date(byAdding: .day, value: 2, to: monday))
    #expect(WaistCheckIn.isDue(
      now: nextWednesday, latestWaist: nil, skippedWeek: WaistCheckIn.dayString(for: currentWeek, calendar: calendar),
      calendar: calendar
    ))
  }

  @Test func aSampleSinceThisWednesdayIsDoneAndOneBeforeItIsDue() throws {
    let wednesdayMorning = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 7)))
    let justAfterMidnight = try #require(calendar.date(from: DateComponents(
      year: 2026, month: 12, day: 9, hour: 0, minute: 30
    )))
    let lastTuesday = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 23)))
    #expect(!WaistCheckIn.isDue(
      now: wednesdayMorning, latestWaist: HealthWaist(inches: 37, date: justAfterMidnight), skippedWeek: nil,
      calendar: calendar
    ))
    #expect(WaistCheckIn.isDue(
      now: wednesdayMorning, latestWaist: HealthWaist(inches: 37, date: lastTuesday), skippedWeek: nil,
      calendar: calendar
    ))
  }
}
