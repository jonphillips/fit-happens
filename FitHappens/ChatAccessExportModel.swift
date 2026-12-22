import ChatAccessKit
import Dependencies
import FitHappensCore
import FitHappensInboxKit
import Foundation
import Sharing
import SQLiteData
import UIKit

private struct ChatExportRows: Sendable {
  var exercises: [Exercise]
  var workouts: [Workout]
  var workoutItems: [WorkoutItem]
  var intervalWalks: [IntervalWalk]
  var completions: [Completion]
  var completionItems: [CompletionItem]

  static func fetch(in database: Database) throws -> Self {
    Self(
      exercises: try Exercise.all.fetchAll(database),
      workouts: try Workout.all.fetchAll(database),
      workoutItems: try WorkoutItem.all.fetchAll(database),
      intervalWalks: try IntervalWalk.all.fetchAll(database),
      completions: try Completion.all.fetchAll(database),
      completionItems: try CompletionItem.all.fetchAll(database)
    )
  }
}

private struct ChatAccessHealthReadings: Sendable {
  var walks: [HealthWalkingWorkout]
  var bodyMass: [HealthBodyMass]
  var waist: [HealthWaist]
  var walkingDistances: [HealthDailyDistance]
  var activeCalories: [HealthActiveCalories]
}

private struct ChatAccessExportSettings: @unchecked Sendable {
  var defaults: UserDefaults
  var isEnabled: Bool { defaults.bool(forKey: "fitHappensChatAccessEnabled") }
}

@MainActor
@Observable
final class ChatAccessExportModel {
  @ObservationIgnored @Shared(.appStorage("fitHappensChatAccessEnabled"))
  private var chatAccessEnabled = false
  @ObservationIgnored private let refreshModel: ChatAccessExportRefresh

  init() {
    @Dependency(\.defaultAppStorage) var defaults
    @Dependency(\.defaultDatabase) var database
    @Dependency(\.date) var date
    @Dependency(\.healthClient) var healthClient
    @Dependency(\.chatAccessContainer) var folderClient
    let settings = ChatAccessExportSettings(defaults: defaults)
    refreshModel = ChatAccessExportRefresh(
      writer: ChatAccessExportWriter(),
      resolveFolder: { try await folderClient.resolveFolder() },
      isEnabled: { settings.isEnabled },
      build: { generatedAt, device, checkCancellation in
        try checkCancellation()
        let rows = try await database.read { database in
          try ChatExportRows.fetch(in: database)
        }
        let health = await Self.readHealth(
          using: healthClient, from: generatedAt.addingTimeInterval(-365 * 86_400), through: generatedAt
        )
        try checkCancellation()
        let program = try CurrentProgramQuery.make(
          exerciseRows: rows.exercises, workoutRows: rows.workouts, itemRows: rows.workoutItems,
          intervalWalkRows: rows.intervalWalks
        )
        let export = FitHappensChatExportBuilder.make(
          program: program, completions: rows.completions, completionItems: rows.completionItems,
          exercises: rows.exercises, walks: health.walks, bodyMass: health.bodyMass,
          waist: health.waist,
          walkingDistances: health.walkingDistances, activeCalories: health.activeCalories,
          generatedAt: generatedAt, device: device, calendar: Calendar.current
        )
        try checkCancellation()
        return try export.encoded()
      },
      deviceClient: ChatAccessExportDeviceClient(name: { UIDevice.current.model }),
      now: { date.now }
    )
  }

  var isEnabled: Bool { chatAccessEnabled }
  var isRefreshing: Bool { refreshModel.isRefreshing }
  var lastExport: ChatAccessExportWriter.LastExport? { refreshModel.lastExport }
  var exportStatus: String? {
    guard chatAccessEnabled else {
      return nil
    }
    switch refreshModel.lastOutcome {
    case .alreadyWriting: return "An export is already being written."
    case .couldNotStartBackgroundTask:
      return "Fit Happens couldn't start a background task for the export. Try Refresh again."
    case let .failed(error): return error.localizedDescription
    case .written, .throttled, .none: return nil
    }
  }

  func enabledChanged(_ enabled: Bool) {
    $chatAccessEnabled.withLock { $0 = enabled }
    if enabled {
      refreshButtonTapped()
    } else {
      refreshModel.cancel()
    }
  }

  func refreshButtonTapped() {
    guard chatAccessEnabled, !isRefreshing else {
      return
    }
    Task {
      guard chatAccessEnabled, !isRefreshing else {
        return
      }
      await refreshModel.refresh()
    }
  }

  func appDidEnterBackground() async {
    guard !isRefreshing else {
      return
    }
    await refreshModel.appDidEnterBackground()
  }

  private nonisolated static func readHealth(
    using healthClient: HealthClient, from start: Date, through end: Date
  ) async -> ChatAccessHealthReadings {
    let calendar = Calendar.current
    async let walks = try? healthClient.walkingWorkouts(start, end)
    async let bodyMass = try? healthClient.bodyMassSamples(start, end)
    async let waist = try? healthClient.waistSamples(start, end)
    async let walkingDistances = try? healthClient.walkingDistance(start, end, calendar)
    async let activeCalories = try? healthClient.activeCalories(start, end, calendar)
    let values = await (walks, bodyMass, waist, walkingDistances, activeCalories)
    return ChatAccessHealthReadings(
      walks: values.0 ?? [], bodyMass: values.1 ?? [], waist: values.2 ?? [],
      walkingDistances: values.3 ?? [], activeCalories: values.4 ?? []
    )
  }
}
