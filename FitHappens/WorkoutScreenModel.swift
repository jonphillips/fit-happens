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
  @ObservationIgnored @FetchAll(
    ProgramRevision.order { ($0.acceptedAt.desc(), $0.id.desc()) }.limit(1)
  ) private var latestProgramRevisions
  @ObservationIgnored @Shared(.dismissedHealthWorkouts)
  private var dismissedWorkoutEndDatesRaw
  @ObservationIgnored @Shared(.lastSentIntervalWalkFingerprint)
  private var storedIntervalWalkFingerprint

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
      _ = withErrorReporting {
        try database.write { database in
          try WorkoutHistoryOperations.completeFromHealth(
            workouts,
            now: currentDate,
            dismissedWorkoutIDs: HealthWorkoutDismissals.ids(in: dismissedWorkoutEndDatesRaw),
            makeID: { uuid() },
            in: database
          )
        }
      }
      $dismissedWorkoutEndDatesRaw.withLock {
        $0 = HealthWorkoutDismissals.pruning($0, olderThan: windowStart)
      }
    } catch is CancellationError {
      return
    } catch {
      healthReadAccess = .failed(error.localizedDescription)
    }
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
