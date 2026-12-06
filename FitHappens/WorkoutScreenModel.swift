import Dependencies
import FitHappensCore
import Foundation
import Sharing
import SQLiteData
import SwiftUI

@MainActor
@Observable
final class WorkoutScreenModel {
  @ObservationIgnored @Dependency(\.defaultDatabase) private var database
  @ObservationIgnored @Dependency(\.date) private var date
  @ObservationIgnored @Dependency(\.uuid) private var uuid
  @ObservationIgnored @Dependency(\.healthClient) private var healthClient
  @ObservationIgnored @FetchAll(Exercise.all) private var exercises
  @ObservationIgnored @FetchAll(Workout.all) private var workouts
  @ObservationIgnored @FetchAll(WorkoutItem.all) private var workoutItems
  @ObservationIgnored @FetchAll(IntervalWalk.all) private var intervalWalks
  @ObservationIgnored @FetchAll(
    Completion.order { ($0.completedAt.desc(), $0.id.desc()) }.limit(20)
  ) private var completionHistory
  @ObservationIgnored @FetchAll(Completion.all) private var allCompletions
  @ObservationIgnored @FetchAll(
    ProgramRevision.order { ($0.acceptedAt.desc(), $0.id.desc()) }.limit(1)
  ) private var latestProgramRevisions
  @ObservationIgnored @Shared(.appStorage("fitHappensDeclinedHealthWorkouts"))
  private var declinedWorkoutEndDatesRaw = ""
  @ObservationIgnored @Shared(.appStorage("fitHappensLastSentIntervalWalkFingerprint"))
  private var storedIntervalWalkFingerprint: String? = nil

  private(set) var recentStrengthWorkouts: [HealthWorkout] = []
  private(set) var healthReadAccess: HealthReadAccess?

  var currentProgram: CurrentProgram? {
    withErrorReporting {
      try CurrentProgramQuery.make(
        exerciseRows: exercises, workoutRows: workouts, itemRows: workoutItems,
        intervalWalkRows: intervalWalks
      )
    }
  }

  var hasSentIntervalWalk: Bool { storedIntervalWalkFingerprint != nil }

  var overview: WorkoutOverview? {
    guard let currentProgram else {
      return nil
    }
    return WorkoutOverview.make(program: currentProgram, latestCompletion: latestCompletion)
  }

  var latestCompletion: CompletionSummary? {
    completionHistory.first.map {
      CompletionSummary(id: $0.id, workoutKey: $0.workoutKey, completedAt: $0.completedAt)
    }
  }

  func daysAgo(_ workout: HealthWorkout, calendar: Calendar) -> Int {
    StrengthWorkoutCandidate.daysAgo(workout, now: date.now, calendar: calendar)
  }

  var healthWorkoutCandidate: HealthWorkout? {
    StrengthWorkoutCandidate.pick(
      from: recentStrengthWorkouts,
      latestCompletionAt: latestCompletion?.completedAt,
      latestProgramRevisionAt: latestProgramRevisions.first?.acceptedAt,
      linkedWorkoutIDs: Set(allCompletions.compactMap(\.healthWorkoutID)),
      declinedWorkoutIDs: Set(declinedWorkoutEndDates.keys),
      now: date.now
    )
  }

  func screenAppeared() async {
    await loadHealth(trigger: .screenActivation)
  }

  func connectToHealthButtonTapped() async {
    await loadHealth(trigger: .connectButton)
  }

  private func loadHealth(trigger: HealthAuthorizationRequestTrigger) async {
    if healthReadAccess != .ready {
      healthReadAccess = .waiting
    }
    do {
      let access = try await healthClient.requestReadAuthorization(trigger)
      healthReadAccess = access
      guard access == .ready else {
        recentStrengthWorkouts = []
        return
      }
      await refreshHealthWorkouts()
    } catch is CancellationError {
      return
    } catch {
      healthReadAccess = .failed(error.localizedDescription)
      recentStrengthWorkouts = []
    }
  }

  func acceptHealthWorkoutButtonTapped() {
    guard let candidate = healthWorkoutCandidate, let overview else {
      return
    }
    _ = withErrorReporting {
      try database.write { database in
        try WorkoutHistoryOperations.complete(
          workoutKey: overview.workoutKey,
          at: candidate.end,
          completionID: uuid(),
          healthWorkoutID: candidate.id,
          makeID: { uuid() },
          in: database
        )
      }
    }
  }

  func declineHealthWorkoutButtonTapped() {
    guard let candidate = healthWorkoutCandidate else {
      return
    }
    var declined = declinedWorkoutEndDates
    declined[candidate.id] = candidate.end
    let serializedDeclined = declined
      .sorted { $0.key.uuidString < $1.key.uuidString }
      .map { "\($0.key.uuidString):\($0.value.timeIntervalSince1970)" }
      .joined(separator: ",")
    $declinedWorkoutEndDatesRaw.withLock { $0 = serializedDeclined }
  }

  private func refreshHealthWorkouts() async {
    guard currentProgram != nil else {
      recentStrengthWorkouts = []
      return
    }
    let currentDate = date.now
    let windowStart = StrengthWorkoutCandidate.windowStart(
      latestCompletionAt: latestCompletion?.completedAt,
      latestProgramRevisionAt: latestProgramRevisions.first?.acceptedAt,
      now: currentDate
    )
    do {
      let workouts = try await healthClient.strengthWorkouts(windowStart, currentDate)
      recentStrengthWorkouts = workouts
      pruneDeclinedWorkoutIDs(olderThan: windowStart)
    } catch is CancellationError {
      return
    } catch {
      healthReadAccess = .failed(error.localizedDescription)
    }
  }

  private var declinedWorkoutEndDates: [UUID: Date] {
    Dictionary(uniqueKeysWithValues: declinedWorkoutEndDatesRaw.split(separator: ",").compactMap { entry in
      let fields = entry.split(separator: ":", maxSplits: 1)
      guard fields.count == 2,
            let id = UUID(uuidString: String(fields[0])),
            let endTimestamp = Double(fields[1])
      else {
        return nil
      }
      return (id, Date(timeIntervalSince1970: endTimestamp))
    })
  }

  private func pruneDeclinedWorkoutIDs(olderThan cutoff: Date) {
    let retained = declinedWorkoutEndDates.filter { $0.value >= cutoff }
    let serializedRetained = retained
      .sorted { $0.key.uuidString < $1.key.uuidString }
      .map { "\($0.key.uuidString):\($0.value.timeIntervalSince1970)" }
      .joined(separator: ",")
    $declinedWorkoutEndDatesRaw.withLock { $0 = serializedRetained }
  }

  func loadStepperChanged(_ exercise: WorkoutOverviewExercise, by direction: Int) {
    guard let row = CurrentProgramQuery.canonicalExerciseRows(exercises).first(where: { $0.key == exercise.key }) else {
      return
    }
    withErrorReporting {
      try database.write { database in
        try WorkoutHistoryOperations.stepLoad(
          exerciseID: row.id, direction: direction, configuredIncrement: exercise.increment, in: database
        )
      }
    }
  }

  func completeWorkoutButtonTapped() {
    guard let overview else {
      return
    }
    _ = withErrorReporting {
      try database.write { database in
        try WorkoutHistoryOperations.complete(
          workoutKey: overview.workoutKey, at: date.now, completionID: uuid(), makeID: { uuid() }, in: database
        )
      }
    }
  }

}
