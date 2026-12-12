import Dependencies
import Foundation

public struct HealthWorkout: Equatable, Identifiable, Sendable {
  public var id: UUID
  public var start: Date
  public var end: Date

  public init(id: UUID, start: Date, end: Date) {
    self.id = id
    self.start = start
    self.end = end
  }
}

public struct HealthWalkingWorkout: Equatable, Identifiable, Sendable {
  public var id: UUID
  public var start: Date
  public var end: Date
  public var distanceMeters: Double?

  public init(id: UUID, start: Date, end: Date, distanceMeters: Double?) {
    self.id = id
    self.start = start
    self.end = end
    self.distanceMeters = distanceMeters
  }
}

public struct HealthBodyMass: Equatable, Sendable {
  public var pounds: Double
  public var date: Date

  public init(pounds: Double, date: Date) {
    self.pounds = pounds
    self.date = date
  }
}

public struct HealthWaist: Equatable, Sendable {
  public var inches: Double
  public var date: Date

  public init(inches: Double, date: Date) {
    self.inches = inches
    self.date = date
  }
}

public enum HealthWriteError: Error, Equatable, Sendable {
  case denied
}

public struct HealthActiveCalories: Equatable, Sendable {
  public var date: Date
  public var calories: Double

  public init(date: Date, calories: Double) {
    self.date = date
    self.calories = calories
  }
}

public struct HealthDailyDistance: Equatable, Sendable {
  public var date: Date
  public var meters: Double

  public init(date: Date, meters: Double) {
    self.date = date
    self.meters = meters
  }
}

public enum HealthReadAccess: Equatable, Sendable {
  case ready
  case needsRequest
  case waiting
  case failed(String)
}

public enum HealthAuthorizationRequestTrigger: Equatable, Sendable {
  case screenActivation
  case connectButton
}

public enum HealthAuthorizationRequestStatus: Equatable, Sendable {
  case shouldRequest
  case unnecessary
  case unknown
}

public actor HealthAuthorizationCoordinator {
  private let requestStatus: @Sendable () async throws -> HealthAuthorizationRequestStatus
  private let requestAuthorization: @Sendable () async throws -> Void
  private var inFlight: (id: UUID, task: Task<HealthReadAccess, Error>)?
  private var latestAccess: HealthReadAccess = .waiting

  public init(
    requestStatus: @escaping @Sendable () async throws -> HealthAuthorizationRequestStatus,
    requestAuthorization: @escaping @Sendable () async throws -> Void
  ) {
    self.requestStatus = requestStatus
    self.requestAuthorization = requestAuthorization
  }

  public func requestReadAccess(
    triggeredBy trigger: HealthAuthorizationRequestTrigger = .screenActivation
  ) async throws -> HealthReadAccess {
    try Task.checkCancellation()
    if let inFlight, trigger == .screenActivation {
      return try await finish(inFlight)
    }

    let requestID = UUID()
    let task = Task { try await self.checkAndRequest() }
    let request = (id: requestID, task: task)
    inFlight = request
    latestAccess = .waiting
    return try await finish(request)
  }

  private func finish(
    _ request: (id: UUID, task: Task<HealthReadAccess, Error>)
  ) async throws -> HealthReadAccess {
    do {
      let result = try await request.task.value
      guard inFlight?.id == request.id else {
        return latestAccess
      }
      inFlight = nil
      latestAccess = result
      try Task.checkCancellation()
      return result
    } catch {
      if inFlight?.id == request.id {
        inFlight = nil
        throw error
      }
      if Task.isCancelled {
        throw CancellationError()
      }
      return latestAccess
    }
  }

  private func checkAndRequest() async throws -> HealthReadAccess {
    do {
      let status = try await requestStatus()
      guard status == .shouldRequest else {
        return status == .unnecessary ? .ready : .failed("Health authorization status is unavailable.")
      }

      try await requestAuthorization()
      try Task.checkCancellation()
      let updatedStatus = try await requestStatus()
      return switch updatedStatus {
      case .shouldRequest: .needsRequest
      case .unnecessary: .ready
      case .unknown: .failed("Health authorization status is unavailable.")
      }
    } catch is CancellationError {
      throw CancellationError()
    } catch {
      return .failed(error.localizedDescription)
    }
  }
}

public struct HealthClient: Sendable {
  public var requestReadAuthorization: @Sendable (HealthAuthorizationRequestTrigger) async throws -> HealthReadAccess
  public var strengthWorkouts: @Sendable (Date, Date) async throws -> [HealthWorkout]
  public var walkingWorkouts: @Sendable (Date, Date) async throws -> [HealthWalkingWorkout]
  public var latestBodyMass: @Sendable () async throws -> HealthBodyMass?
  public var bodyMassSamples: @Sendable (Date, Date) async throws -> [HealthBodyMass]
  public var fitHappensBodyMassSamples: @Sendable (Date, Date) async throws -> [HealthBodyMass]
  public var activeCalories: @Sendable (Date, Date, Calendar) async throws -> [HealthActiveCalories]
  public var walkingDistance: @Sendable (Date, Date, Calendar) async throws -> [HealthDailyDistance]
  public var latestWaist: @Sendable () async throws -> HealthWaist?
  public var waistSamples: @Sendable (Date, Date) async throws -> [HealthWaist]
  public var saveWaist: @Sendable (Double, Date) async throws -> Void
  public var saveScaleReading: @Sendable (ScaleReading) async throws -> Void

  public init(
    requestReadAuthorization: @escaping @Sendable (HealthAuthorizationRequestTrigger) async throws -> HealthReadAccess,
    strengthWorkouts: @escaping @Sendable (Date, Date) async throws -> [HealthWorkout],
    walkingWorkouts: @escaping @Sendable (Date, Date) async throws -> [HealthWalkingWorkout],
    latestBodyMass: @escaping @Sendable () async throws -> HealthBodyMass?,
    bodyMassSamples: @escaping @Sendable (Date, Date) async throws -> [HealthBodyMass],
    fitHappensBodyMassSamples: @escaping @Sendable (Date, Date) async throws -> [HealthBodyMass],
    activeCalories: @escaping @Sendable (Date, Date, Calendar) async throws -> [HealthActiveCalories],
    walkingDistance: @escaping @Sendable (Date, Date, Calendar) async throws -> [HealthDailyDistance],
    latestWaist: @escaping @Sendable () async throws -> HealthWaist?,
    waistSamples: @escaping @Sendable (Date, Date) async throws -> [HealthWaist],
    saveWaist: @escaping @Sendable (Double, Date) async throws -> Void,
    saveScaleReading: @escaping @Sendable (ScaleReading) async throws -> Void
  ) {
    self.requestReadAuthorization = requestReadAuthorization
    self.strengthWorkouts = strengthWorkouts
    self.walkingWorkouts = walkingWorkouts
    self.latestBodyMass = latestBodyMass
    self.bodyMassSamples = bodyMassSamples
    self.fitHappensBodyMassSamples = fitHappensBodyMassSamples
    self.activeCalories = activeCalories
    self.walkingDistance = walkingDistance
    self.latestWaist = latestWaist
    self.waistSamples = waistSamples
    self.saveWaist = saveWaist
    self.saveScaleReading = saveScaleReading
  }

  public static let unimplemented = Self(
    requestReadAuthorization: { _ in fatalError("HealthClient is not configured") },
    strengthWorkouts: { _, _ in fatalError("HealthClient is not configured") },
    walkingWorkouts: { _, _ in fatalError("HealthClient is not configured") },
    latestBodyMass: { fatalError("HealthClient is not configured") },
    bodyMassSamples: { _, _ in fatalError("HealthClient is not configured") },
    fitHappensBodyMassSamples: { _, _ in fatalError("HealthClient is not configured") },
    activeCalories: { _, _, _ in fatalError("HealthClient is not configured") },
    walkingDistance: { _, _, _ in fatalError("HealthClient is not configured") },
    latestWaist: { fatalError("HealthClient is not configured") },
    waistSamples: { _, _ in fatalError("HealthClient is not configured") },
    saveWaist: { _, _ in fatalError("HealthClient is not configured") },
    saveScaleReading: { _ in fatalError("HealthClient is not configured") }
  )

  public static let preview = Self(
    requestReadAuthorization: { _ in .ready },
    strengthWorkouts: { _, _ in [] },
    walkingWorkouts: { _, _ in [] },
    latestBodyMass: { nil },
    bodyMassSamples: { _, _ in [] },
    fitHappensBodyMassSamples: { _, _ in [] },
    activeCalories: { _, _, _ in [] },
    walkingDistance: { _, _, _ in [] }, latestWaist: { nil }, waistSamples: { _, _ in [] }, saveWaist: { _, _ in },
    saveScaleReading: { _ in }
  )

  public static let test = Self(
    requestReadAuthorization: { _ in .ready },
    strengthWorkouts: { _, _ in [] },
    walkingWorkouts: { _, _ in [] },
    latestBodyMass: { nil },
    bodyMassSamples: { _, _ in [] },
    fitHappensBodyMassSamples: { _, _ in [] },
    activeCalories: { _, _, _ in [] },
    walkingDistance: { _, _, _ in [] }, latestWaist: { nil }, waistSamples: { _, _ in [] }, saveWaist: { _, _ in },
    saveScaleReading: { _ in }
  )
}

private enum HealthClientKey: DependencyKey {
  static var liveValue: HealthClient { .unimplemented }
  static var previewValue: HealthClient { .preview }
  static var testValue: HealthClient { .test }
}

public extension DependencyValues {
  var healthClient: HealthClient {
    get { self[HealthClientKey.self] }
    set { self[HealthClientKey.self] = newValue }
  }
}

public enum StrengthWorkoutCandidate {
  public static func windowStart(
    latestCompletionAt: Date?, latestProgramRevisionAt: Date?, now: Date
  ) -> Date {
    [latestCompletionAt, latestProgramRevisionAt]
      .compactMap { $0 }
      .reduce(lookbackStart(now: now), max)
  }

  /// The earliest a candidate can start, whatever the completions and revisions: 14 days before `now`.
  public static func lookbackStart(now: Date) -> Date {
    now.addingTimeInterval(-14 * 24 * 60 * 60)
  }

  public static func pick(
    from workouts: [HealthWorkout],
    latestCompletionAt: Date?,
    latestProgramRevisionAt: Date?,
    linkedWorkoutIDs: Set<UUID>,
    declinedWorkoutIDs: Set<UUID>,
    now: Date
  ) -> HealthWorkout? {
    let cutoff = windowStart(
      latestCompletionAt: latestCompletionAt, latestProgramRevisionAt: latestProgramRevisionAt, now: now
    )
    return workouts
      .filter { workout in
        workout.start >= cutoff
          && (latestCompletionAt.map { workout.start > $0 } ?? true)
          && (latestProgramRevisionAt.map { workout.start > $0 } ?? true)
          && workout.end <= now
          && !linkedWorkoutIDs.contains(workout.id)
          && !declinedWorkoutIDs.contains(workout.id)
      }
      .min { $0.start < $1.start }
  }
}
