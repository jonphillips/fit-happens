import FitHappensCore
import Foundation
import Testing

struct ActivityProjectionTests {
  @Test func completionWithoutHealthWorkoutMarksStrengthDay() {
    let calendar = makeCalendar()
    let now = makeDate(calendar, day: 18, hour: 12)
    let completionDate = makeDate(calendar, day: 17, hour: 8)
    let completion = Completion(id: UUID(), workoutKey: "A", completedAt: completionDate)

    let day = ActivityProjection.calendarDays(
      now: now, calendar: calendar, completions: [completion], strengthWorkouts: [], walkingWorkouts: []
    )[22]

    #expect(day.training == .strength)
  }

  @Test func calendarHasFourLocaleWeeksAndCombinesWorkoutKinds() throws {
    let calendar = makeCalendar()
    let now = makeDate(calendar, day: 18, hour: 12)
    let strengthDay = makeDate(calendar, day: 17, hour: 8)
    let walk = HealthWalkingWorkout(
      id: UUID(), start: strengthDay, end: strengthDay.addingTimeInterval(3_600), distanceMeters: 1_609.344
    )
    let completion = Completion(id: UUID(), workoutKey: "A", completedAt: strengthDay)
    let distance = HealthDailyDistance(date: strengthDay, meters: 1_609.344)
    let days = ActivityProjection.calendarDays(
      now: now, calendar: calendar, completions: [completion], strengthWorkouts: [], walkingWorkouts: [walk],
      walkingDistances: [distance]
    )

    #expect(days.count == 28)
    #expect(calendar.component(.day, from: days[0].date) == 26)
    #expect(days[22].training == .both)
    #expect(days[22].walkingMiles == 1)
  }

  @Test func futureDayRemainsBlankEvenWhenHealthHasWorkouts() {
    let calendar = makeCalendar()
    let now = makeDate(calendar, day: 18, hour: 12)
    let futureDate = makeDate(calendar, day: 19, hour: 8)
    let completion = Completion(id: UUID(), workoutKey: "A", completedAt: futureDate)
    let strength = HealthWorkout(id: UUID(), start: futureDate, end: futureDate.addingTimeInterval(3_600))
    let walk = HealthWalkingWorkout(
      id: UUID(), start: futureDate, end: futureDate.addingTimeInterval(3_600), distanceMeters: 1_000
    )

    let distance = HealthDailyDistance(date: futureDate, meters: 1_609.344)

    let day = ActivityProjection.calendarDays(
      now: now, calendar: calendar, completions: [completion], strengthWorkouts: [strength], walkingWorkouts: [walk],
      walkingDistances: [distance]
    )[24]

    #expect(day.isFuture)
    #expect(day.training == .neither)
    #expect(day.walkingMiles == nil)
  }

  @Test func healthStrengthWorkoutAloneMarksStrengthDay() {
    let calendar = makeCalendar()
    let now = makeDate(calendar, day: 18, hour: 12)
    let workoutDate = makeDate(calendar, day: 17, hour: 8)
    let strength = HealthWorkout(id: UUID(), start: workoutDate, end: workoutDate.addingTimeInterval(3_600))

    let day = ActivityProjection.calendarDays(
      now: now, calendar: calendar, completions: [], strengthWorkouts: [strength], walkingWorkouts: []
    )[22]

    #expect(day.training == .strength)
  }

  @Test func walkWithoutDailyDistanceShowsWalkMarkWithoutMiles() {
    let calendar = makeCalendar()
    let now = makeDate(calendar, day: 18, hour: 12)
    let walkDate = makeDate(calendar, day: 17, hour: 8)
    let walk = HealthWalkingWorkout(
      id: UUID(), start: walkDate, end: walkDate.addingTimeInterval(3_600), distanceMeters: 1_609.344
    )

    let day = ActivityProjection.calendarDays(
      now: now, calendar: calendar, completions: [], strengthWorkouts: [], walkingWorkouts: [walk]
    )[22]

    #expect(day.training == .walking)
    #expect(day.walkingMiles == nil)
  }

  @Test func dailyDistanceShowsAllWalkingWithoutChangingRecordedWalkMark() {
    let calendar = makeCalendar()
    let now = makeDate(calendar, day: 18, hour: 12)
    let distanceDate = makeDate(calendar, day: 17, hour: 8)
    let distance = HealthDailyDistance(date: distanceDate, meters: 12 * 1_609.344)

    let day = ActivityProjection.calendarDays(
      now: now, calendar: calendar, completions: [], strengthWorkouts: [], walkingWorkouts: [],
      walkingDistances: [distance]
    )[22]

    #expect(day.training == .neither)
    #expect(day.walkingMiles == 12)
  }

  @Test func distanceBelowDisplayedPrecisionShowsNoMiles() {
    let calendar = makeCalendar()
    let now = makeDate(calendar, day: 18, hour: 12)
    let distanceDate = makeDate(calendar, day: 17, hour: 8)
    let distance = HealthDailyDistance(date: distanceDate, meters: 80)

    let day = ActivityProjection.calendarDays(
      now: now, calendar: calendar, completions: [], strengthWorkouts: [], walkingWorkouts: [],
      walkingDistances: [distance]
    )[22]

    #expect(day.walkingMiles == nil)
  }

  @Test func activeCaloriesBucketsUseBriefEdgesAndTreatZeroAsUntinted() {
    #expect(ActivityProjection.activeCaloriesBucket(nil) == 0)
    #expect(ActivityProjection.activeCaloriesBucket(0) == 0)
    #expect(ActivityProjection.activeCaloriesBucket(249) == 1)
    #expect(ActivityProjection.activeCaloriesBucket(250) == 2)
    #expect(ActivityProjection.activeCaloriesBucket(750) == 4)
  }

  @Test func activeCaloriesAverageSkipsGapsAndRequiresFourObservedDays() throws {
    let calendar = makeCalendar()
    let now = makeDate(calendar, day: 18, hour: 12)
    let values = [12: 100.0, 13: 200.0, 15: 300.0, 18: 400.0].map { day, calories in
      HealthActiveCalories(date: makeDate(calendar, day: day, hour: 8), calories: calories)
    }
    let days = ActivityProjection.activeCaloriesDays(now: now, calendar: calendar, activeCalories: values)
    let target = try #require(days.first { calendar.component(.day, from: $0.date) == 18 })
    let sparse = try #require(days.first { calendar.component(.day, from: $0.date) == 14 })

    #expect(target.sevenDayAverage == 250)
    #expect(sparse.sevenDayAverage == nil)
  }

  @Test func weeklySummaryComparesTheSameDaysAndHandlesSundayAndMissingPriorWeek() throws {
    var calendar = makeCalendar()
    calendar.firstWeekday = 1
    let tuesday = makeDate(calendar, day: 24, hour: 12)
    let calories = [
      HealthActiveCalories(date: makeDate(calendar, day: 15, hour: 8), calories: 100),
      HealthActiveCalories(date: makeDate(calendar, day: 16, hour: 8), calories: 200),
      HealthActiveCalories(date: makeDate(calendar, day: 17, hour: 8), calories: 300),
      HealthActiveCalories(date: makeDate(calendar, day: 22, hour: 8), calories: 200),
      HealthActiveCalories(date: makeDate(calendar, day: 23, hour: 8), calories: 300),
      HealthActiveCalories(date: makeDate(calendar, day: 24, hour: 8), calories: 400)
    ]
    let distances = [
      HealthDailyDistance(date: makeDate(calendar, day: 21, hour: 8), meters: 100 * 1_609.344),
      HealthDailyDistance(date: makeDate(calendar, day: 22, hour: 8), meters: 1 * 1_609.344),
      HealthDailyDistance(date: makeDate(calendar, day: 23, hour: 8), meters: 2 * 1_609.344),
      HealthDailyDistance(date: makeDate(calendar, day: 24, hour: 8), meters: 3 * 1_609.344)
    ]
    let walkDate = makeDate(calendar, day: 23, hour: 8)
    let walk = HealthWalkingWorkout(
      id: UUID(), start: walkDate, end: walkDate.addingTimeInterval(3_600), distanceMeters: 5 * 1_609.344
    )
    let summary = try #require(ActivityProjection.weeklySummary(
      now: tuesday, calendar: calendar, completions: [], strengthWorkouts: [], walkingWorkouts: [walk],
      walkingDistances: distances, activeCalories: calories
    ))
    #expect(summary.activeCalories == 900)
    #expect(summary.walkingMiles == 6)
    #expect(summary.calorieChangePercent == 50)

    let sunday = try #require(ActivityProjection.weeklySummary(
      now: makeDate(calendar, day: 22, hour: 12), calendar: calendar, completions: [], strengthWorkouts: [],
      walkingWorkouts: [], walkingDistances: distances, activeCalories: calories
    ))
    #expect(sunday.activeCalories == 200)
    #expect(sunday.walkingMiles == 1)
    #expect(sunday.calorieChangePercent == 100)

    let noPriorWeek = try #require(ActivityProjection.weeklySummary(
      now: tuesday, calendar: calendar, completions: [], strengthWorkouts: [], walkingWorkouts: [],
      walkingDistances: distances, activeCalories: Array(calories.suffix(3))
    ))
    #expect(noPriorWeek.calorieChangePercent == nil)

    let noCurrentWeekData = try #require(ActivityProjection.weeklySummary(
      now: tuesday, calendar: calendar, completions: [], strengthWorkouts: [], walkingWorkouts: [],
      walkingDistances: distances, activeCalories: Array(calories.prefix(3))
    ))
    #expect(noCurrentWeekData.activeCalories == nil)
    #expect(noCurrentWeekData.calorieChangePercent == nil)
  }

  @Test func progressionUsesLatestSnapshotAtLeastNinetyDaysOldIncludingSyncedExerciseRows() throws {
    let calendar = makeCalendar()
    let now = makeDate(calendar, day: 19, hour: 12)
    let exercise = bench(id: "00000000-0000-0000-0000-000000000001", pounds: 145)
    let syncedExercise = bench(id: "00000000-0000-0000-0000-000000000002", pounds: 145)
    let snapshots = [-120, -95, -80].map { daysAgo in
      Completion(id: UUID(), workoutKey: "A", completedAt: calendar.date(byAdding: .day, value: daysAgo, to: now)!)
    }
    let items = zip(snapshots, [100.0, 110.0, 120.0]).map { completion, pounds in
      completionItem(completion, exercise: syncedExercise, pounds: pounds)
    }

    let progression = try #require(ActivityProjection.progression(
      exercise: exercise, exercises: [exercise, syncedExercise], completions: snapshots,
      items: items, now: now, calendar: calendar
    ))

    #expect(progression.previousPounds == 110)
    #expect(progression.previousDate == snapshots[1].completedAt)
  }

  @Test func progressionFallsBackToEarliestSnapshotWhenNoneIsNinetyDaysOld() throws {
    let calendar = makeCalendar()
    let now = makeDate(calendar, day: 19, hour: 12)
    let exercise = bench(id: "00000000-0000-0000-0000-000000000001", pounds: 145)
    let snapshots = [-80, -20].map { daysAgo in
      Completion(id: UUID(), workoutKey: "A", completedAt: calendar.date(byAdding: .day, value: daysAgo, to: now)!)
    }
    let items = zip(snapshots, [120.0, 135.0]).map { completion, pounds in
      completionItem(completion, exercise: exercise, pounds: pounds)
    }

    let progression = try #require(ActivityProjection.progression(
      exercise: exercise, exercises: [exercise], completions: snapshots,
      items: items, now: now, calendar: calendar
    ))

    #expect(progression.previousPounds == 120)
    #expect(progression.previousDate == snapshots[0].completedAt)
  }

  @Test func progressionWithoutSnapshotsShowsCurrentWeightAlone() throws {
    let calendar = makeCalendar()
    let now = makeDate(calendar, day: 19, hour: 12)
    let exercise = bench(id: "00000000-0000-0000-0000-000000000001", pounds: 145)

    let progression = try #require(ActivityProjection.progression(
      exercise: exercise, exercises: [exercise], completions: [], items: [], now: now, calendar: calendar
    ))

    #expect(progression.currentPounds == 145)
    #expect(progression.previousPounds == nil)
    #expect(progression.previousDate == nil)
  }

  @Test func defaultIsFirstEligibleWeightedExerciseInWorkoutOrder() throws {
    let retired = Exercise(
      id: UUID(), key: "retired", name: "Retired", loadKind: .weight,
      currentLoadPounds: 50, isRetired: true
    )
    let bodyweight = Exercise(id: UUID(), key: "pushup", name: "Push-up", loadKind: .bodyweight)
    let row = Exercise(id: UUID(), key: "row", name: "Row", loadKind: .weight, currentLoadPounds: 95)
    let bench = bench(id: "00000000-0000-0000-0000-000000000001", pounds: 145)
    let squat = Exercise(id: UUID(), key: "squat", name: "Squat", loadKind: .weight, currentLoadPounds: 185)
    let program = CurrentProgram(exercises: [], workouts: [
      CurrentWorkout(key: "A", exerciseKeys: ["retired", "pushup", "row", "bench"], prescriptions: [:]),
      CurrentWorkout(key: "B", exerciseKeys: ["squat"], prescriptions: [:])
    ])
    let exercises = [retired, bodyweight, row, bench, squat]

    let ordered = ActivityProjection.orderedWeightedExercises(program: program, exercises: exercises)
    let defaultExercise = try #require(ActivityProjection.defaultExercise(program: program, exercises: exercises))

    #expect(ordered.map(\.key) == ["row", "bench", "squat"])
    #expect(defaultExercise.key == "row")

    let noWeightsInFirstWorkout = CurrentProgram(exercises: [], workouts: [
      CurrentWorkout(key: "A", exerciseKeys: ["retired", "pushup"], prescriptions: [:]),
      CurrentWorkout(key: "B", exerciseKeys: ["squat"], prescriptions: [:])
    ])
    #expect(ActivityProjection.defaultExercise(program: noWeightsInFirstWorkout, exercises: exercises)?.key == "squat")
  }

  private func makeCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    calendar.firstWeekday = 2
    return calendar
  }

  private func makeDate(_ calendar: Calendar, day: Int, hour: Int) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour))!
  }

  private func bench(id: String, pounds: Double) -> Exercise {
    Exercise(
      id: UUID(uuidString: id)!, key: "bench", name: "Bench press", loadKind: .weight, currentLoadPounds: pounds
    )
  }

  private func completionItem(_ completion: Completion, exercise: Exercise, pounds: Double) -> CompletionItem {
    CompletionItem(
      id: UUID(), completionID: completion.id, exerciseID: exercise.id, position: 0,
      name: exercise.name, prescription: "3 × 5", loadKind: .weight, loadPounds: pounds
    )
  }
}

extension ActivityProjectionTests {
  @Test func weeklyMilesEqualThisWeeksCalendarDaysAddedUp() throws {
    let calendar = makeCalendar()
    let now = makeDate(calendar, day: 18, hour: 12)
    let distances = [(15, 7.0), (16, 1.04), (17, 1.04), (18, 2.5)].map { day, miles in
      HealthDailyDistance(date: makeDate(calendar, day: day, hour: 8), meters: miles * 1_609.344)
    }
    let week = try #require(calendar.dateInterval(of: .weekOfYear, for: now))
    let days = ActivityProjection.calendarDays(
      now: now, calendar: calendar, completions: [], strengthWorkouts: [], walkingWorkouts: [],
      walkingDistances: distances
    )
    let summary = try #require(ActivityProjection.weeklySummary(
      now: now, calendar: calendar, completions: [], strengthWorkouts: [], walkingWorkouts: [],
      walkingDistances: distances, activeCalories: []
    ))
    let addedUp = days.filter { week.contains($0.date) }.compactMap(\.walkingMiles).reduce(0, +)

    #expect(abs(summary.walkingMiles - addedUp) < 0.000_001)
    #expect(abs(addedUp - 4.58) < 0.000_001)
  }
}
