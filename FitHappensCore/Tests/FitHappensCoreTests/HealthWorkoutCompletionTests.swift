@testable import FitHappensCore
import Foundation
import SQLiteData
import Testing

struct HealthWorkoutCompletionTests {
  @Test func completesCandidatesInOneWriteAndRechecksTheRotationAfterEachOne() throws {
    let database = try databaseWithTwoWorkouts()
    let initialCompletionDate = Date(timeIntervalSince1970: 100)
    let revisionDate = Date(timeIntervalSince1970: 150)
    let now = Date(timeIntervalSince1970: 500)
    let workoutBeforeCompletion = healthWorkout(1, start: 90, end: 110)
    let workoutBeforeRevision = healthWorkout(2, start: 120, end: 140)
    let dismissedWorkout = healthWorkout(3, start: 160, end: 165)
    let first = healthWorkout(4, start: 170, end: 180)
    let second = healthWorkout(5, start: 190, end: 200)
    try database.write { connection in
      try ProgramRevision.insert {
        ProgramRevision.Draft(ProgramRevision(id: uuid(40), acceptedAt: revisionDate, contractText: ""))
      }.execute(connection)
      _ = try WorkoutHistoryOperations.complete(
        workoutKey: "A", at: initialCompletionDate, completionID: uuid(41), makeID: { uuid(42) },
        in: connection
      )
    }

    var nextID = 50
    let recorded = try database.write { connection in
      try WorkoutHistoryOperations.completeFromHealth(
        [second, workoutBeforeCompletion, dismissedWorkout, first, workoutBeforeRevision],
        now: now,
        dismissedWorkoutIDs: [dismissedWorkout.id],
        makeID: {
          defer { nextID += 1 }
          return uuid(nextID)
        },
        in: connection
      )
    }

    #expect(recorded.map(\.id) == [first.id, second.id])
    let completions = try database.read { connection in
      try Completion.all.fetchAll(connection).sorted { $0.completedAt < $1.completedAt }
    }
    #expect(completions.map(\.workoutKey) == ["A", "B", "A"])
    #expect(completions.map(\.completedAt) == [initialCompletionDate, first.end, second.end])
    #expect(completions.map(\.healthWorkoutID) == [nil, first.id, second.id])

    let secondPass = try database.write { connection in
      try WorkoutHistoryOperations.completeFromHealth(
        [second, first], now: now, dismissedWorkoutIDs: [], makeID: { uuid(99) }, in: connection
      )
    }
    #expect(secondPass.isEmpty)
  }

  @Test func aHealthWorkoutAfterTheLastCompletionAdvancesAndDatesLastDone() throws {
    let database = try databaseWithTwoWorkouts()
    try database.write { connection in
      _ = try WorkoutHistoryOperations.complete(
        workoutKey: "A", at: Date(timeIntervalSince1970: 100), completionID: uuid(1), makeID: { uuid(11) },
        in: connection
      )
    }
    let before = try #require(try currentOverview(in: database))
    let workout = healthWorkout(1, start: 200, end: 300)

    try database.write { connection in
      _ = try WorkoutHistoryOperations.completeFromHealth(
        [workout], now: Date(timeIntervalSince1970: 500), dismissedWorkoutIDs: [], makeID: UUID.init,
        in: connection
      )
    }
    let after = try #require(try currentOverview(in: database))

    #expect(before.workoutKey == "B")
    #expect(after.workoutKey == "A")
    #expect(after.lastCompletion?.completedAt == workout.end)
  }

  @Test func aRemovedCompletionStaysRemovedWhenTheDatabaseIsReopened() throws {
    let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).sqlite")
    defer { try? FileManager.default.removeItem(at: url) }
    let first = healthWorkout(1, start: 100, end: 200)
    let second = healthWorkout(2, start: 300, end: 400)
    let now = Date(timeIntervalSince1970: 500)

    let database = try databaseWithTwoWorkouts(DatabaseQueue(path: url.path))
    try database.write { connection in
      _ = try WorkoutHistoryOperations.completeFromHealth(
        [first, second], now: now, dismissedWorkoutIDs: [], makeID: UUID.init, in: connection
      )
      // Backdating the later workout makes it non-latest while its Health workout stays newer than the latest
      // completion, so only the dismissal keeps it from being recorded again.
      let removed = try #require(try Completion.all.fetchAll(connection).first { $0.healthWorkoutID == second.id })
      try WorkoutHistoryOperations.correctDate(
        Date(timeIntervalSince1970: 50), completionID: removed.id, in: connection
      )
      try WorkoutHistoryOperations.remove(removed.id, in: connection)
    }
    let dismissals = HealthWorkoutDismissals.dismiss(second.id, at: now, in: "")
    try database.close()

    let reopened = try DatabaseQueue(path: url.path)
    let recorded = try reopened.write { connection in
      try WorkoutHistoryOperations.completeFromHealth(
        [first, second], now: now, dismissedWorkoutIDs: HealthWorkoutDismissals.ids(in: dismissals),
        makeID: UUID.init, in: connection
      )
    }

    #expect(recorded.isEmpty)
    #expect(try reopened.read { try Completion.all.fetchAll($0).map(\.healthWorkoutID) } == [first.id])
    #expect(try currentOverview(in: reopened)?.workoutKey == "B")
  }

  @Test func removingMiddleCompletionLeavesRotationOnLatestCompletion() throws {
    let database = try databaseWithTwoWorkouts()
    try database.write { connection in
      _ = try WorkoutHistoryOperations.complete(
        workoutKey: "A", at: Date(timeIntervalSince1970: 100), completionID: uuid(1), makeID: { uuid(11) },
        in: connection
      )
      _ = try WorkoutHistoryOperations.complete(
        workoutKey: "B", at: Date(timeIntervalSince1970: 200), completionID: uuid(2), makeID: { uuid(12) },
        in: connection
      )
      _ = try WorkoutHistoryOperations.complete(
        workoutKey: "A", at: Date(timeIntervalSince1970: 300), completionID: uuid(3), makeID: { uuid(13) },
        in: connection
      )
      try WorkoutHistoryOperations.remove(uuid(2), in: connection)
    }

    #expect(try currentOverview(in: database)?.workoutKey == "B")
  }

  @Test func removedWorkoutStaysOutAfterTheLatestCompletionIsRemovedToo() throws {
    let database = try databaseWithTwoWorkouts()
    let day: TimeInterval = 24 * 60 * 60
    let start = Date(timeIntervalSince1970: 10_000_000)
    let classWorkout = healthWorkout(1, start: start.timeIntervalSince1970, end: start.timeIntervalSince1970 + 3_600)
    let realWorkout = healthWorkout(
      2, start: start.timeIntervalSince1970 + day, end: start.timeIntervalSince1970 + day + 3_600
    )
    var nextID = 50
    func makeID() -> UUID {
      defer { nextID += 1 }
      return uuid(nextID)
    }
    _ = try database.write { connection in
      try WorkoutHistoryOperations.completeFromHealth(
        [classWorkout, realWorkout], now: start.addingTimeInterval(2 * day), dismissedWorkoutIDs: [],
        makeID: makeID, in: connection
      )
    }
    let completions = try database.read { try Completion.all.fetchAll($0).sorted { $0.completedAt < $1.completedAt } }

    // Remove the class, then the real workout; the app opens in between and after.
    let removedAt = start.addingTimeInterval(2 * day)
    var dismissals = HealthWorkoutDismissals.dismiss(classWorkout.id, at: removedAt, in: "")
    try database.write { try WorkoutHistoryOperations.remove(completions[0].id, in: $0) }
    dismissals = HealthWorkoutDismissals.pruning(dismissals, now: removedAt.addingTimeInterval(day))
    dismissals = HealthWorkoutDismissals.dismiss(realWorkout.id, at: removedAt.addingTimeInterval(day), in: dismissals)
    try database.write { try WorkoutHistoryOperations.remove(completions[1].id, in: $0) }
    let reopenedAt = removedAt.addingTimeInterval(2 * day)
    dismissals = HealthWorkoutDismissals.pruning(dismissals, now: reopenedAt)

    let recorded = try database.write { connection in
      try WorkoutHistoryOperations.completeFromHealth(
        [classWorkout, realWorkout], now: reopenedAt, dismissedWorkoutIDs: HealthWorkoutDismissals.ids(in: dismissals),
        makeID: makeID, in: connection
      )
    }

    #expect(recorded.isEmpty)
  }
}

private func databaseWithTwoWorkouts(_ queue: DatabaseQueue? = nil) throws -> DatabaseQueue {
  let database = try queue ?? DatabaseQueue()
  try FitHappensDatabaseMigrations.makeMigrator().migrate(database)
  let exercise = Exercise(id: uuid(20), key: "lift", name: "Lift", loadKind: .weight, currentLoadPounds: 10)
  let workoutA = Workout(id: uuid(21), key: "A", position: 0)
  let workoutB = Workout(id: uuid(22), key: "B", position: 1)
  try database.write { connection in
    try Exercise.insert { Exercise.Draft(exercise) }.execute(connection)
    try Workout.insert { [workoutA, workoutB].map(Workout.Draft.init) }.execute(connection)
    try WorkoutItem.insert {
      [workoutA, workoutB].enumerated().map { position, workout in
        WorkoutItem.Draft(WorkoutItem(
          id: uuid(30 + position), workoutID: workout.id, exerciseID: exercise.id,
          position: 0, prescription: "3 × 5"
        ))
      }
    }.execute(connection)
  }
  return database
}

private func currentOverview(in database: DatabaseQueue) throws -> WorkoutOverview? {
  try database.read { connection in
    let program = try CurrentProgramQuery.fetch(in: connection)
    let latest = CompletionSummary.latest(in: try Completion.all.fetchAll(connection).map {
      CompletionSummary(id: $0.id, workoutKey: $0.workoutKey, completedAt: $0.completedAt)
    })
    return WorkoutOverview.make(program: program, latestCompletion: latest)
  }
}

private func healthWorkout(_ value: Int, start: TimeInterval, end: TimeInterval) -> HealthWorkout {
  HealthWorkout(
    id: uuid(100 + value), start: Date(timeIntervalSince1970: start), end: Date(timeIntervalSince1970: end)
  )
}

private func uuid(_ value: Int) -> UUID {
  UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", value))!
}
