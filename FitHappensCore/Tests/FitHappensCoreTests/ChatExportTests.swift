@testable import FitHappensCore
import Foundation
import Testing

struct ChatExportTests {
  @Test func builderExportsProgramRampAndIntervalWalk() throws {
    let day = Date(timeIntervalSince1970: 1_790_000_000)
    let bench = Exercise(id: UUID(), key: "bench", name: "Bench", loadKind: .weight, currentLoadPounds: 145)
    let curl = Exercise(
      id: UUID(), key: "curl", name: "Curl", loadKind: .weight,
      currentLoadPounds: 20, isRetired: true
    )
    let program = CurrentProgram(
      exercises: [CurrentExercise(key: "bench", name: "Bench", loadKind: .weight, load: .weight(pounds: 145))],
      retiredExercises: [CurrentExercise(key: "curl", name: "Curl", loadKind: .weight, load: .weight(pounds: 20))],
      workouts: [CurrentWorkout(
        key: "A", exerciseKeys: ["bench"], prescriptions: ["bench": ""],
        ramps: ["bench": [
          RampStep(reps: "10", offset: -20), RampStep(reps: "8", offset: -10), RampStep(reps: "6", offset: 0)
        ]]
      )],
      intervalWalk: IntervalWalkPlan(
        name: "Interval walk", warmupMinutes: 5, fastMinutes: 3, easyMinutes: 3,
        rounds: 5, cooldownMinutes: 5
      )
    )
    let export = FitHappensChatExportBuilder.make(
      program: program, completions: [], completionItems: [], exercises: [bench, curl],
      walks: [], bodyMass: [], generatedAt: day, device: "iPhone"
    )
    #expect(export.program.nextWorkoutKey == "A")
    #expect(export.program.exercises.first?.increment == 5)
    #expect(export.program.retiredExercises.first?.currentWeight == 20)
    #expect(export.program.workouts.first?.items.first?.prescription == "10 @ 125 · 8 @ 135 · 6 @ 145")
    #expect(export.program.workouts.first?.items.first?.ramp?.last?.offset == 0)
    #expect(try FitHappensChatExport.decode(export.encoded()) == export)
    #expect(export.program.intervalWalk == program.intervalWalk)
  }

  @Test func builderExportsHistoryWalkMinutesAndLatestDailyWeight() throws {
    let day = Date(timeIntervalSince1970: 1_790_000_000)
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    let exerciseID = UUID()
    let completionID = UUID()
    let exercise = Exercise(id: exerciseID, key: "bench", name: "Bench", loadKind: .weight)
    let completion = Completion(id: completionID, workoutKey: "A", completedAt: day)
    let item = CompletionItem(
      id: UUID(), completionID: completionID, exerciseID: exerciseID, position: 0,
      name: "Bench", prescription: "3 × 5", loadKind: .weight, loadPounds: 140
    )
    let export = FitHappensChatExportBuilder.make(
      program: CurrentProgram(exercises: [], workouts: [
        CurrentWorkout(key: "A", exerciseKeys: [], prescriptions: [:])
      ]),
      completions: [completion], completionItems: [item], exercises: [exercise],
      walks: [HealthWalkingWorkout(
        id: UUID(), start: day, end: day.addingTimeInterval(40 * 60), distanceMeters: nil
      )],
      bodyMass: [
        HealthBodyMass(pounds: 180, date: day), HealthBodyMass(pounds: 179, date: day.addingTimeInterval(3600))
      ],
      generatedAt: day.addingTimeInterval(7200), device: "iPhone", calendar: calendar
    )
    #expect(export.completions.first?.items.first?.loadPounds == 140)
    #expect(export.walks.first?.miles == nil)
    #expect(export.walks.first?.minutes == 40)
    #expect(export.bodyMass.count == 1)
    #expect(export.bodyMass.first?.pounds == 179)
  }

  @Test func exportRoundTripsAndRejectsANewerVersion() throws {
    let export = FitHappensChatExport(
      generatedAt: Date(timeIntervalSince1970: 1), device: "iPhone",
      program: ChatProgram(workouts: [], exercises: [], retiredExercises: [], nextWorkoutKey: nil, lastCompletion: nil),
      completions: [], walks: [], bodyMass: []
    )
    let data = try export.encoded()
    #expect(try FitHappensChatExport.decode(data) == export)
    let json = String(decoding: data, as: UTF8.self)
      .replacingOccurrences(of: "\"version\":1", with: "\"version\":2")
    let newer = Data(json.utf8)
    #expect(throws: FitHappensChatExport.DecodeError.unsupportedVersion(2)) {
      try FitHappensChatExport.decode(newer)
    }
  }

  @Test func historyAndActivityReportFilteredDataAndLatestWeight() throws {
    let now = Date(timeIntervalSince1970: 1_790_000_000)
    let recent = ChatBodyMass(date: now.addingTimeInterval(-10), pounds: 175)
    let export = FitHappensChatExport(
      generatedAt: now, device: "iPhone",
      program: ChatProgram(workouts: [], exercises: [], retiredExercises: [], nextWorkoutKey: nil, lastCompletion: nil),
      completions: [ChatCompletion(date: now, workoutKey: "A", items: [])],
      walks: [ChatWalk(date: now, miles: 2)], bodyMass: [recent]
    )
    #expect(FitHappensChatProjection.history(export, days: 90).count == 1)
    #expect(FitHappensChatProjection.history(export, days: 1, exercise: "missing").isEmpty)
    let activity = FitHappensChatProjection.activity(export, days: 90)
    #expect(activity.bodyMass == [recent])
    #expect(activity.latestBodyMass == recent)
  }

  @Test func historyProjectionIdentifiesSnapshotLoadChangeDates() throws {
    let firstDate = Date(timeIntervalSince1970: 1_790_000_000)
    let laterDate = firstDate.addingTimeInterval(10 * 86_400)
    let export = FitHappensChatExport(
      generatedAt: laterDate, device: "iPhone",
      program: ChatProgram(workouts: [], exercises: [], retiredExercises: [], nextWorkoutKey: nil, lastCompletion: nil),
      completions: [
        ChatCompletion(date: firstDate, workoutKey: "A", items: [
          ChatCompletionItem(exerciseKey: "bench", loadKind: .weight, loadPounds: 135)
        ]),
        ChatCompletion(date: laterDate, workoutKey: "B", items: [
          ChatCompletionItem(exerciseKey: "bench", loadKind: .weight, loadPounds: 145)
        ])
      ], walks: [], bodyMass: []
    )
    let history = FitHappensChatProjection.historyDetails(export, days: 30, exercise: "bench")
    #expect(history.completions.count == 2)
    #expect(history.loadChanges == [ChatLoadChange(exerciseKey: "bench", date: laterDate, pounds: 145)])
  }

  @Test func rotationStillUsesTheLastCompletionOutsideTheExportWindow() throws {
    let yearAgo = Date(timeIntervalSince1970: 1_700_000_000)
    let now = yearAgo.addingTimeInterval(400 * 86_400)
    let program = CurrentProgram(
      exercises: [], workouts: [
        CurrentWorkout(key: "A", exerciseKeys: [], prescriptions: [:]),
        CurrentWorkout(key: "B", exerciseKeys: [], prescriptions: [:])
      ]
    )
    let oldCompletion = Completion(id: UUID(), workoutKey: "A", completedAt: yearAgo)
    let export = FitHappensChatExportBuilder.make(
      program: program, completions: [oldCompletion], completionItems: [], exercises: [],
      walks: [], bodyMass: [], generatedAt: now, device: "iPhone"
    )
    #expect(export.completions.isEmpty)
    #expect(export.program.lastCompletion?.date == yearAgo)
    #expect(export.program.nextWorkoutKey == "B")
  }

  @Test func builderExportsDailyActivityWithPhoneCalendarDaysAndRoundedValues() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
    let previousDay = try #require(calendar.date(from: DateComponents(
      year: 2026, month: 6, day: 10, hour: 23, minute: 30
    )))
    let generatedAt = try #require(calendar.date(from: DateComponents(year: 2026, month: 6, day: 11, hour: 1)))
    let currentDay = try #require(calendar.date(from: DateComponents(
      year: 2026, month: 6, day: 11, hour: 0, minute: 30
    )))
    let export = FitHappensChatExportBuilder.make(
      program: CurrentProgram(exercises: [], workouts: []), completions: [], completionItems: [],
      exercises: [], walks: [], bodyMass: [],
      walkingDistances: [
        HealthDailyDistance(date: previousDay, meters: 2.346 * 1_609.344),
        HealthDailyDistance(date: currentDay, meters: 3.456 * 1_609.344)
      ],
      activeCalories: [HealthActiveCalories(date: previousDay, calories: 412.6)],
      generatedAt: generatedAt, device: "iPhone", calendar: calendar
    )

    #expect(export.dailyActivity == [
      ChatDailyActivity(day: "2026-06-10", miles: 2.35, activeCalories: 413),
      ChatDailyActivity(day: "2026-06-11", miles: 3.46, activeCalories: nil, partial: true)
    ])
    let encoded = String(decoding: try export.encoded(), as: UTF8.self)
    #expect(encoded.contains("\"day\":\"2026-06-10\",\"miles\":2.35"))
    #expect(!encoded.contains("\"partial\":false"))
    #expect(encoded.contains("\"day\":\"2026-06-11\""))
    #expect(encoded.contains("\"partial\":true"))
  }

  @Test func versionOneExportWithoutDailyActivityStillDecodesAndProjectsEmptyDays() throws {
    let export = FitHappensChatExport(
      generatedAt: Date(timeIntervalSince1970: 1_790_000_000), device: "iPhone",
      program: ChatProgram(workouts: [], exercises: [], retiredExercises: [], nextWorkoutKey: nil, lastCompletion: nil),
      completions: [], walks: [], bodyMass: []
    )
    let object = try #require(JSONSerialization.jsonObject(with: export.encoded()) as? [String: Any])
    var legacy = object
    legacy.removeValue(forKey: "dailyActivity")
    legacy.removeValue(forKey: "waist")
    let data = try JSONSerialization.data(withJSONObject: legacy)
    let decoded = try FitHappensChatExport.decode(data)
    #expect(decoded.dailyActivity == nil)
    #expect(FitHappensChatProjection.activity(decoded, days: 90).days.isEmpty)
    #expect(FitHappensChatProjection.activity(decoded, days: 90).waist.isEmpty)
  }

  @Test func builderExportsWaistInLocalDayOrderAndProjectionFindsLatest() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
    let first = try #require(calendar.date(from: DateComponents(year: 2026, month: 6, day: 10, hour: 23, minute: 30)))
    let correction = first.addingTimeInterval(3600)
    let generatedAt = correction.addingTimeInterval(3600)
    let export = FitHappensChatExportBuilder.make(
      program: CurrentProgram(exercises: [], workouts: []), completions: [], completionItems: [],
      exercises: [], walks: [], bodyMass: [],
      waist: [HealthWaist(inches: 37.256, date: correction), HealthWaist(inches: 37, date: first)],
      generatedAt: generatedAt, device: "iPhone", calendar: calendar
    )
    #expect(export.waist == [ChatWaist(day: "2026-06-10", inches: 37), ChatWaist(day: "2026-06-11", inches: 37.26)])
    #expect(FitHappensChatProjection.activity(export).latestWaist == export.waist?.last)
  }

  @Test func activityProjectionFiltersDailyRowsByDayWindow() throws {
    let generatedAt = ISO8601DateFormatter().date(from: "2026-11-19T12:00:00Z")!
    let export = FitHappensChatExport(
      generatedAt: generatedAt, device: "iPhone",
      program: ChatProgram(workouts: [], exercises: [], retiredExercises: [], nextWorkoutKey: nil, lastCompletion: nil),
      completions: [], walks: [], bodyMass: [], dailyActivity: [
        ChatDailyActivity(day: "2026-11-01", miles: 1, activeCalories: 100),
        ChatDailyActivity(day: "2026-11-10", miles: 2, activeCalories: 200),
        ChatDailyActivity(day: "2026-11-19", miles: 3, activeCalories: 300, partial: true)
      ]
    )
    #expect(FitHappensChatProjection.activity(export, days: 10).days.map(\.day) == ["2026-11-10", "2026-11-19"])
  }

  @Test func activityProjectionWindowsWaistButKeepsLatestFromTheWholeExport() throws {
    let generatedAt = ISO8601DateFormatter().date(from: "2026-11-19T12:00:00Z")!
    let export = FitHappensChatExport(
      generatedAt: generatedAt, device: "iPhone",
      program: ChatProgram(workouts: [], exercises: [], retiredExercises: [], nextWorkoutKey: nil, lastCompletion: nil),
      completions: [], walks: [], bodyMass: [], waist: [
        ChatWaist(day: "2026-11-01", inches: 38),
        ChatWaist(day: "2026-11-11", inches: 37.5)
      ]
    )
    #expect(FitHappensChatProjection.activity(export, days: 10).waist.map(\.day) == ["2026-11-11"])
    let lastWeek = FitHappensChatProjection.activity(export, days: 7)
    #expect(lastWeek.waist.isEmpty)
    #expect(lastWeek.latestWaist == ChatWaist(day: "2026-11-11", inches: 37.5))
  }
}

struct IntervalWalkExportTests {
  @Test func exportCarriesContractWalkAndRoundedWalkDuration() throws {
    let start = Date(timeIntervalSince1970: 1_790_000_000)
    let plan = IntervalWalkPlan(name: "Interval walk", fastMinutes: 3, easyMinutes: 3, rounds: 5)
    let program = CurrentProgram(exercises: [], workouts: [], intervalWalk: plan)
    let export = FitHappensChatExportBuilder.make(
      program: program, completions: [], completionItems: [], exercises: [],
      walks: [HealthWalkingWorkout(
        id: UUID(), start: start, end: start.addingTimeInterval(39 * 60 + 30), distanceMeters: nil
      )],
      bodyMass: [], generatedAt: start.addingTimeInterval(60), device: "iPhone"
    )
    #expect(export.program.intervalWalk == plan)
    #expect(export.walks.first?.minutes == 40)
    let encoded = String(decoding: try export.encoded(), as: UTF8.self)
    #expect(encoded.contains("\"intervalWalk\":{\"easyMinutes\":3,\"fastMinutes\":3"))
  }
}
