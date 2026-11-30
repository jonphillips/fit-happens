import CustomDump
@testable import FitHappensCore
import Foundation
import Testing

struct HealthWorkoutCandidateTests {
  @Test func workoutFromThreeDaysAgoIsEligible() {
    let now = Date(timeIntervalSince1970: 1_000_000)
    let start = now.addingTimeInterval(-3 * day)
    let workout = healthWorkout(1, start: start, end: start.addingTimeInterval(3_600))

    expectNoDifference(pick([workout], now: now), workout)
  }

  @Test func workoutStartingBeforeLatestCompletionIsExcluded() {
    let completion = Date(timeIntervalSince1970: 999_970)
    let now = Date(timeIntervalSince1970: 1_000_000)
    let startedBeforeButEndedAfter = healthWorkout(
      2, start: completion.addingTimeInterval(-10), end: completion.addingTimeInterval(20)
    )
    let startedAfter = healthWorkout(3, start: completion.addingTimeInterval(1), end: completion.addingTimeInterval(20))

    expectNoDifference(pick([startedBeforeButEndedAfter, startedAfter], completion: completion, now: now), startedAfter)
  }

  @Test func workoutStartingBeforeLatestProgramRevisionIsExcluded() {
    let revision = Date(timeIntervalSince1970: 999_970)
    let now = Date(timeIntervalSince1970: 1_000_000)
    let startedBefore = healthWorkout(4, start: revision.addingTimeInterval(-1), end: revision.addingTimeInterval(10))
    let startedAfter = healthWorkout(5, start: revision.addingTimeInterval(1), end: revision.addingTimeInterval(10))

    expectNoDifference(pick([startedBefore, startedAfter], revision: revision, now: now), startedAfter)
  }

  @Test func fourteenDayBoundaryIsIncludedAndOlderWorkoutIsExcluded() {
    let now = Date(timeIntervalSince1970: 1_000_000)
    let boundary = now.addingTimeInterval(-14 * day)
    let atBoundary = healthWorkout(6, start: boundary, end: boundary.addingTimeInterval(600))
    let outsideWindow = healthWorkout(7, start: boundary.addingTimeInterval(-1), end: boundary.addingTimeInterval(600))

    expectNoDifference(pick([atBoundary], now: now), atBoundary)
    expectNoDifference(pick([outsideWindow], now: now), nil)
  }

  @Test func oldestCandidateIsOfferedThenNextAfterCompletionAtItsEnd() {
    let now = Date(timeIntervalSince1970: 1_000_000)
    let earlierStart = now.addingTimeInterval(-4 * day)
    let earlier = healthWorkout(8, start: earlierStart, end: earlierStart.addingTimeInterval(3_600))
    let later = healthWorkout(9, start: now.addingTimeInterval(-2 * day), end: now.addingTimeInterval(-2 * day + 3_600))

    let first = pick([later, earlier], now: now)
    let second = pick([later], completion: earlier.end, now: now)

    expectNoDifference(first, earlier)
    expectNoDifference(second, later)
  }

  @Test func linkedAndDeclinedWorkoutsStayExcluded() {
    let now = Date(timeIntervalSince1970: 1_000_000)
    let linked = healthWorkout(10, start: now.addingTimeInterval(-600), end: now.addingTimeInterval(-300))
    let declined = healthWorkout(11, start: now.addingTimeInterval(-900), end: now.addingTimeInterval(-700))

    let candidate = StrengthWorkoutCandidate.pick(
      from: [linked, declined], latestCompletionAt: nil, latestProgramRevisionAt: nil,
      linkedWorkoutIDs: [linked.id], declinedWorkoutIDs: [declined.id], now: now
    )

    expectNoDifference(candidate, nil)
  }

  @Test func daysAgoCountsCalendarDaysFromTheWorkoutStart() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/New_York")!
    func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
      calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))!
    }
    func daysAgo(start: Date, now: Date) -> Int {
      StrengthWorkoutCandidate.daysAgo(
        healthWorkout(13, start: start, end: start.addingTimeInterval(3_600)), now: now, calendar: calendar
      )
    }

    #expect(daysAgo(start: date(30, 7), now: date(30, 21)) == 0)
    #expect(daysAgo(start: date(29, 23, 30), now: date(30, 0, 10)) == 1)
    #expect(daysAgo(start: date(27, 7), now: date(30, 9)) == 3)
  }

  @Test func unfinishedWorkoutIsExcluded() {
    let now = Date(timeIntervalSince1970: 1_000_000)
    let unfinished = healthWorkout(12, start: now.addingTimeInterval(-300), end: now.addingTimeInterval(60))

    expectNoDifference(pick([unfinished], now: now), nil)
  }
}

private let day: TimeInterval = 24 * 60 * 60

private func pick(
  _ workouts: [HealthWorkout], completion: Date? = nil, revision: Date? = nil, now: Date
) -> HealthWorkout? {
  StrengthWorkoutCandidate.pick(
    from: workouts, latestCompletionAt: completion, latestProgramRevisionAt: revision,
    linkedWorkoutIDs: [], declinedWorkoutIDs: [], now: now
  )
}

private func healthWorkout(_ value: Int, start: Date, end: Date) -> HealthWorkout {
  HealthWorkout(id: healthWorkoutID(value), start: start, end: end)
}

private func healthWorkoutID(_ value: Int) -> UUID {
  UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", value))!
}
