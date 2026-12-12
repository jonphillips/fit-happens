import Dependencies
import FitHappensCore
import HealthKit
import OSLog

private let healthLogger = Logger(subsystem: "com.jonphillips.fithappens", category: "health")

enum HealthKitClient {
  static var live: HealthClient {
    let store = HealthStore()
    return HealthClient(
      requestReadAuthorization: { trigger in
        try await store.requestReadAuthorization(triggeredBy: trigger)
      },
      strengthWorkouts: { start, end in try await store.strengthWorkouts(start: start, end: end) },
      walkingWorkouts: { start, end in try await store.walkingWorkouts(start: start, end: end) },
      latestBodyMass: { try await store.latestBodyMass() },
      bodyMassSamples: { start, end in try await store.bodyMassSamples(start: start, end: end) },
      fitHappensBodyMassSamples: { start, end in try await store.fitHappensBodyMassSamples(start: start, end: end) },
      activeCalories: { start, end, calendar in
        try await store.activeCalories(start: start, end: end, calendar: calendar)
      },
      walkingDistance: { start, end, calendar in
        try await store.walkingDistance(start: start, end: end, calendar: calendar)
      },
      latestWaist: { try await store.latestWaist() },
      waistSamples: { start, end in try await store.waistSamples(start: start, end: end) },
      saveWaist: { inches, date in
        do {
          try await store.saveWaist(inches: inches, date: date)
        } catch let error as HKError where
          error.code == .errorAuthorizationDenied || error.code == .errorAuthorizationNotDetermined
        {
          throw HealthWriteError.denied
        }
      },
      saveScaleReading: { reading in
        do {
          try await store.saveScaleReading(reading)
        } catch let error as HKError where
          error.code == .errorAuthorizationDenied || error.code == .errorAuthorizationNotDetermined
        {
          throw HealthWriteError.denied
        }
      }
    )
  }
}

private actor HealthStore {
  @Dependency(\.uuid) private var uuid
  private let store: HKHealthStore
  private let authorizationCoordinator: HealthAuthorizationCoordinator

  init() {
    let store = HKHealthStore()
    self.store = store
    self.authorizationCoordinator = HealthAuthorizationCoordinator(
      requestStatus: {
        healthLogger.notice("Checking Health authorization request status")
        let status = try await Self.requestStatus(for: store)
        let result: HealthAuthorizationRequestStatus = switch status {
        case HKAuthorizationRequestStatus.shouldRequest: .shouldRequest
        case HKAuthorizationRequestStatus.unnecessary: .unnecessary
        case HKAuthorizationRequestStatus.unknown: .unknown
        @unknown default: .unknown
        }
        healthLogger.notice(
          "Health authorization status: \(String(describing: result), privacy: .public)"
        )
        return result
      },
      requestAuthorization: {
        healthLogger.notice("Health authorization request starting")
        do {
          try await store.requestAuthorization(toShare: Self.shareTypes, read: Self.readTypes)
          healthLogger.notice("Health authorization request returned")
        } catch {
          healthLogger.error(
            "Health authorization request threw: \(error.localizedDescription, privacy: .public)"
          )
          throw error
        }
      }
    )
  }

  private static var readTypes: Set<HKObjectType> {
    [
      HKObjectType.workoutType(), HKQuantityType(.distanceWalkingRunning), HKQuantityType(.bodyMass),
      HKQuantityType(.activeEnergyBurned), HKQuantityType(.waistCircumference)
    ]
  }

  private static var shareTypes: Set<HKSampleType> {
    [HKQuantityType(.waistCircumference), HKQuantityType(.bodyMass), HKQuantityType(.bodyFatPercentage)]
  }

  private static func requestStatus(for store: HKHealthStore) async throws -> HKAuthorizationRequestStatus {
    let status = try await withCheckedThrowingContinuation {
      (continuation: CheckedContinuation<HKAuthorizationRequestStatus, Error>) in
      store.getRequestStatusForAuthorization(toShare: shareTypes, read: readTypes) { status, error in
        if let error {
          continuation.resume(throwing: error)
        } else {
          continuation.resume(returning: status)
        }
      }
    }
    try Task.checkCancellation()
    return status
  }

  func requestReadAuthorization(
    triggeredBy trigger: HealthAuthorizationRequestTrigger
  ) async throws -> HealthReadAccess {
    guard HKHealthStore.isHealthDataAvailable() else {
      return .failed("HealthKit isn’t available on this device.")
    }
    return try await authorizationCoordinator.requestReadAccess(triggeredBy: trigger)
  }

  func strengthWorkouts(start: Date, end: Date) async throws -> [HealthWorkout] {
    guard HKHealthStore.isHealthDataAvailable() else {
      return []
    }
    let workouts = try await queryWorkouts(start: start, end: end)
    return workouts
      .filter {
        $0.workoutActivityType == .traditionalStrengthTraining
          || $0.workoutActivityType == .functionalStrengthTraining
      }
      .map { HealthWorkout(id: $0.uuid, start: $0.startDate, end: $0.endDate) }
  }

  func walkingWorkouts(start: Date, end: Date) async throws -> [HealthWalkingWorkout] {
    guard HKHealthStore.isHealthDataAvailable() else {
      return []
    }
    let distance = HKQuantityType(.distanceWalkingRunning)
    return try await queryWorkouts(start: start, end: end)
      .filter { $0.workoutActivityType == .walking }
      .map { workout in
        HealthWalkingWorkout(
          id: workout.uuid,
          start: workout.startDate,
          end: workout.endDate,
          distanceMeters: workout.statistics(for: distance)?.sumQuantity()?.doubleValue(for: .meter())
        )
      }
  }

  func latestBodyMass() async throws -> HealthBodyMass? {
    guard HKHealthStore.isHealthDataAvailable() else {
      return nil
    }
    let type = HKQuantityType(.bodyMass)
    let descriptor = HKSampleQueryDescriptor(
      predicates: [.quantitySample(type: type)],
      sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
      limit: 1
    )
    guard let sample = try await descriptor.result(for: store).first else {
      return nil
    }
    return HealthBodyMass(pounds: sample.quantity.doubleValue(for: .pound()), date: sample.endDate)
  }

  func bodyMassSamples(start: Date, end: Date) async throws -> [HealthBodyMass] {
    try await bodyMassSamples(start: start, end: end, onlyFromThisApp: false)
  }

  func fitHappensBodyMassSamples(start: Date, end: Date) async throws -> [HealthBodyMass] {
    try await bodyMassSamples(start: start, end: end, onlyFromThisApp: true)
  }

  func latestWaist() async throws -> HealthWaist? {
    guard HKHealthStore.isHealthDataAvailable() else {
      return nil
    }
    let type = HKQuantityType(.waistCircumference)
    let descriptor = HKSampleQueryDescriptor(
      predicates: [.quantitySample(type: type)],
      sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)], limit: 1
    )
    guard let sample = try await descriptor.result(for: store).first else {
      return nil
    }
    return HealthWaist(inches: sample.quantity.doubleValue(for: .inch()), date: sample.endDate)
  }

  func waistSamples(start: Date, end: Date) async throws -> [HealthWaist] {
    guard HKHealthStore.isHealthDataAvailable() else {
      return []
    }
    let type = HKQuantityType(.waistCircumference)
    let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: [.strictEndDate])
    let descriptor = HKSampleQueryDescriptor(
      predicates: [.quantitySample(type: type, predicate: predicate)],
      sortDescriptors: [SortDescriptor(\.endDate)], limit: nil
    )
    return try await descriptor.result(for: store).map {
      HealthWaist(inches: $0.quantity.doubleValue(for: .inch()), date: $0.endDate)
    }
  }

  func saveWaist(inches: Double, date: Date) async throws {
    guard HKHealthStore.isHealthDataAvailable() else {
      throw HealthStoreError.unavailable
    }
    let type = HKQuantityType(.waistCircumference)
    let quantity = HKQuantity(unit: .inch(), doubleValue: inches)
    let sample = HKQuantitySample(
      type: type, quantity: quantity, start: date, end: date,
      metadata: [HKMetadataKeySyncIdentifier: uuid().uuidString, HKMetadataKeySyncVersion: 1,
                 HKMetadataKeyWasUserEntered: true]
    )
    try await store.save(sample)
  }

  func activeCalories(
    start: Date, end: Date, calendar: Calendar
  ) async throws -> [HealthActiveCalories] {
    guard HKHealthStore.isHealthDataAvailable() else {
      return []
    }
    let type = HKQuantityType(.activeEnergyBurned)
    let predicate = HKSamplePredicate.quantitySample(
      type: type,
      predicate: HKQuery.predicateForSamples(withStart: start, end: end, options: [.strictStartDate])
    )
    let descriptor = HKStatisticsCollectionQueryDescriptor(
      predicate: predicate,
      options: .cumulativeSum,
      anchorDate: calendar.startOfDay(for: start),
      intervalComponents: DateComponents(day: 1)
    )
    let collection = try await descriptor.result(for: store)
    var days: [HealthActiveCalories] = []
    collection.enumerateStatistics(from: start, to: end) { statistics, _ in
      guard let total = statistics.sumQuantity()?.doubleValue(for: .kilocalorie()) else {
        return
      }
      days.append(HealthActiveCalories(date: statistics.startDate, calories: total))
    }
    return days
  }

  func walkingDistance(
    start: Date, end: Date, calendar: Calendar
  ) async throws -> [HealthDailyDistance] {
    guard HKHealthStore.isHealthDataAvailable() else {
      return []
    }
    let type = HKQuantityType(.distanceWalkingRunning)
    let predicate = HKSamplePredicate.quantitySample(
      type: type,
      predicate: HKQuery.predicateForSamples(withStart: start, end: end, options: [.strictStartDate])
    )
    let descriptor = HKStatisticsCollectionQueryDescriptor(
      predicate: predicate,
      options: .cumulativeSum,
      anchorDate: calendar.startOfDay(for: start),
      intervalComponents: DateComponents(day: 1)
    )
    let collection = try await descriptor.result(for: store)
    var days: [HealthDailyDistance] = []
    collection.enumerateStatistics(from: start, to: end) { statistics, _ in
      guard let total = statistics.sumQuantity()?.doubleValue(for: .meter()) else {
        return
      }
      days.append(HealthDailyDistance(date: statistics.startDate, meters: total))
    }
    return days
  }

  private func queryWorkouts(start: Date, end: Date) async throws -> [HKWorkout] {
    let datePredicate = HKQuery.predicateForSamples(withStart: start, end: end, options: [.strictEndDate])
    let descriptor = HKSampleQueryDescriptor(
      predicates: [.workout(datePredicate)],
      sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
      limit: nil
    )
    return try await descriptor.result(for: store)
  }

  private enum HealthStoreError: Error {
    case unavailable
  }
}

private extension HealthStore {
  func bodyMassSamples(start: Date, end: Date, onlyFromThisApp: Bool) async throws -> [HealthBodyMass] {
    guard HKHealthStore.isHealthDataAvailable() else {
      return []
    }
    let type = HKQuantityType(.bodyMass)
    let datePredicate = HKQuery.predicateForSamples(withStart: start, end: end, options: [.strictEndDate])
    let predicate: NSPredicate = onlyFromThisApp
      ? NSCompoundPredicate(andPredicateWithSubpredicates: [
        datePredicate, HKQuery.predicateForObjects(from: .default())
      ])
      : datePredicate
    let descriptor = HKSampleQueryDescriptor(
      predicates: [.quantitySample(type: type, predicate: predicate)],
      sortDescriptors: [SortDescriptor(\.endDate)], limit: nil
    )
    return try await descriptor.result(for: store).map {
      HealthBodyMass(pounds: $0.quantity.doubleValue(for: .pound()), date: $0.endDate)
    }
  }

  func saveScaleReading(_ reading: ScaleReading) async throws {
    guard HKHealthStore.isHealthDataAvailable() else {
      throw HealthStoreError.unavailable
    }
    let mass = HKQuantitySample(
      type: HKQuantityType(.bodyMass),
      quantity: HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: reading.kilograms),
      start: reading.takenAt,
      end: reading.takenAt,
      metadata: [HKMetadataKeySyncIdentifier: "\(reading.id.uuidString).mass", HKMetadataKeySyncVersion: 1,
                 HKMetadataKeyWasUserEntered: false]
    )
    var samples: [HKObject] = [mass]
    if let bodyFatPercent = reading.bodyFatPercent {
      samples.append(HKQuantitySample(
        type: HKQuantityType(.bodyFatPercentage),
        quantity: HKQuantity(unit: .percent(), doubleValue: reading.bodyFatFraction ?? bodyFatPercent / 100),
        start: reading.takenAt,
        end: reading.takenAt,
        metadata: [HKMetadataKeySyncIdentifier: "\(reading.id.uuidString).fat", HKMetadataKeySyncVersion: 1,
                   HKMetadataKeyWasUserEntered: false]
      ))
    }
    try await store.save(samples)
  }
}
