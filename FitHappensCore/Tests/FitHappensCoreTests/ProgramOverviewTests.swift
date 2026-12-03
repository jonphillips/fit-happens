@testable import FitHappensCore
import Foundation
import Testing

struct ProgramOverviewTests {
  @Test func intervalWalkWorkoutMapperConvertsMinutesToSecondsAndKeepsRounds() {
    let full = IntervalWalkWorkoutMapper.make(
      IntervalWalkPlan(
        name: "Interval walk", warmupMinutes: 5, fastMinutes: 1.5, easyMinutes: 3,
        rounds: 5, cooldownMinutes: 2.25
      )
    )
    #expect(full == IntervalWalkWorkoutDefinition(
      name: "Interval walk", warmupSeconds: 300, fastSeconds: 90, easySeconds: 180,
      rounds: 5, cooldownSeconds: 135
    ))

    let minimal = IntervalWalkWorkoutMapper.make(
      IntervalWalkPlan(name: "Short walk", fastMinutes: 2, easyMinutes: 1, rounds: 2)
    )
    #expect(minimal.warmupSeconds == nil)
    #expect(minimal.cooldownSeconds == nil)
    #expect(minimal.fastSeconds == 120)
    #expect(minimal.easySeconds == 60)
    #expect(minimal.rounds == 2)
  }

  @Test func intervalWalkResolverWritesOptionalEasyEndsAndFractionalMinutes() {
    let full = IntervalWalkPlan(
      name: "Intervals", warmupMinutes: 5, fastMinutes: 3, easyMinutes: 3,
      rounds: 5, cooldownMinutes: 5
    )
    #expect(IntervalWalkResolver.planText(full) == "5 min easy · 5 × (3 min fast, 3 min easy) · 5 min easy")
    #expect(IntervalWalkResolver.totalMinutes(full) == 40)
    let minimal = IntervalWalkPlan(name: "Intervals", fastMinutes: 1.5, easyMinutes: 2, rounds: 2)
    #expect(IntervalWalkResolver.planText(minimal) == "2 × (1.5 min fast, 2 min easy)")
    #expect(IntervalWalkResolver.minuteText(1.5) == "1.5")
    #expect(IntervalWalkOverview.make(full).totalMinutesText == "40 min")
  }

  @Test func projectsEveryWorkoutInProgramOrderAndMarksTheNext() throws {
    let program = CurrentProgram(
      exercises: [
        CurrentExercise(key: "bench", name: "Bench press", loadKind: .weight, load: .weight(pounds: 135)),
        CurrentExercise(key: "chin", name: "Chin-up", loadKind: .bodyweight, load: .bodyweight)
      ],
      workouts: [
        CurrentWorkout(key: "A", exerciseKeys: ["bench"], prescriptions: ["bench": "3 × 5"]),
        CurrentWorkout(key: "B", exerciseKeys: ["chin"], prescriptions: ["chin": "3 × 8"])
      ]
    )
    let latest = CompletionSummary(id: UUID(), workoutKey: "A", completedAt: .now)
    let overview = try #require(ProgramOverview.make(program: program, latestCompletion: latest))

    #expect(overview.workouts.map(\.key) == ["A", "B"])
    #expect(overview.nextWorkoutKey == "B")
    #expect(overview.workouts[0].exercises[0].loadPounds == 135)
    #expect(overview.workouts[1].exercises[0].loadPounds == nil)
    let nextWorkout = WorkoutOverview.make(program: program, latestCompletion: latest)
    #expect(nextWorkout?.exercises == overview.workouts[1].exercises)
  }

  @Test func removedLatestWorkoutFallsBackToTheFirstAndEmptyProgramIsNil() throws {
    let program = CurrentProgram(
      exercises: [],
      workouts: [CurrentWorkout(key: "B", exerciseKeys: [], prescriptions: [:])]
    )
    let latest = CompletionSummary(id: UUID(), workoutKey: "A", completedAt: .now)
    #expect(ProgramOverview.make(program: program, latestCompletion: latest)?.nextWorkoutKey == "B")
    #expect(
      ProgramOverview.make(program: CurrentProgram(exercises: [], workouts: []), latestCompletion: nil) == nil
    )
  }
}
