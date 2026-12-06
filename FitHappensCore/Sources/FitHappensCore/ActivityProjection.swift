import Foundation

public struct ActivityDay: Equatable, Identifiable, Sendable {
  public enum Training: Equatable, Sendable {
    case neither
    case strength
    case walking
    case both
  }

  public var date: Date
  public var training: Training
  public var walkingMiles: Double?
  public var activeCalories: Double?
  public var isFuture: Bool

  public var id: Date { date }

  public init(
    date: Date, training: Training, walkingMiles: Double?, activeCalories: Double? = nil, isFuture: Bool = false
  ) {
    self.date = date
    self.training = training
    self.walkingMiles = walkingMiles
    self.activeCalories = activeCalories
    self.isFuture = isFuture
  }
}

public struct ActiveCaloriesDay: Equatable, Identifiable, Sendable {
  public var date: Date
  public var calories: Double?
  public var sevenDayAverage: Double?

  public var id: Date { date }

  public init(date: Date, calories: Double?, sevenDayAverage: Double?) {
    self.date = date
    self.calories = calories
    self.sevenDayAverage = sevenDayAverage
  }
}

public struct ActivityWeeklySummary: Equatable, Sendable {
  public var activeCalories: Double?
  public var strengthSessions: Int
  public var walkingMiles: Double
  public var calorieChangePercent: Int?

  public init(activeCalories: Double?, strengthSessions: Int, walkingMiles: Double, calorieChangePercent: Int?) {
    self.activeCalories = activeCalories
    self.strengthSessions = strengthSessions
    self.walkingMiles = walkingMiles
    self.calorieChangePercent = calorieChangePercent
  }
}

public struct ExerciseProgression: Equatable, Sendable {
  public var exerciseKey: String
  public var exerciseName: String
  public var currentPounds: Double
  public var previousPounds: Double?
  public var previousDate: Date?

  public init(
    exerciseKey: String, exerciseName: String, currentPounds: Double,
    previousPounds: Double?, previousDate: Date?
  ) {
    self.exerciseKey = exerciseKey
    self.exerciseName = exerciseName
    self.currentPounds = currentPounds
    self.previousPounds = previousPounds
    self.previousDate = previousDate
  }
}

public enum ActivityProjection {
  private struct Snapshot {
    var date: Date
    var id: UUID
    var pounds: Double
  }

  // M2 S3 defines a four-week display; each calendar week has seven days.
  private static let calendarDayCount = 4 * 7
  // Six prior days complete the first displayed day's trailing seven-day window.
  private static let averageLookbackDays = 6
  // At least four observed days keep a sparse window from presenting a misleading average.
  private static let averageMinimumSampleCount = 4
  // Brief-defined edges map Jon's expected daily range into four sequential color steps.
  public static let activeCaloriesBucketEdges = [250.0, 500.0, 750.0]
  // The international mile is exactly 1,609.344 meters.
  private static let metersPerMile = 1_609.344
  // M2 S3 compares against the most recent snapshot at least 90 days old.
  private static let progressionLookbackDays = 90

  public static func calendarDays(
    now: Date, calendar: Calendar, completions: [Completion],
    strengthWorkouts: [HealthWorkout], walkingWorkouts: [HealthWalkingWorkout],
    walkingDistances: [HealthDailyDistance] = [], activeCalories: [HealthActiveCalories] = []
  ) -> [ActivityDay] {
    guard let currentWeek = calendar.dateInterval(of: .weekOfYear, for: now),
          let firstDay = calendar.date(byAdding: .weekOfYear, value: -3, to: currentWeek.start)
    else {
      return []
    }

    let milesByDay = Dictionary(
      walkingDistances.map { (calendar.startOfDay(for: $0.date), $0.meters / metersPerMile) },
      uniquingKeysWith: { _, latest in latest }
    )

    return (0..<calendarDayCount).compactMap { offset in
      guard let day = calendar.date(byAdding: .day, value: offset, to: firstDay) else {
        return nil
      }
      let isFuture = day > calendar.startOfDay(for: now)
      let completionsToday = !isFuture && completions.contains {
        calendar.isDate($0.completedAt, inSameDayAs: day)
      }
      let healthStrengthToday = !isFuture && strengthWorkouts.contains {
        calendar.isDate($0.start, inSameDayAs: day)
      }
      let walks = isFuture ? [] : walkingWorkouts.filter { calendar.isDate($0.start, inSameDayAs: day) }
      let dailyMiles = isFuture ? nil : milesByDay[calendar.startOfDay(for: day)]
      let miles = dailyMiles.flatMap { ($0 * 10).rounded() > 0 ? $0 : nil }
      let hasStrength = completionsToday || healthStrengthToday
      let hasWalking = !walks.isEmpty
      let training: ActivityDay.Training = switch (hasStrength, hasWalking) {
      case (false, false): .neither
      case (true, false): .strength
      case (false, true): .walking
      case (true, true): .both
      }
      let calories = isFuture ? nil : activeCalories.first { calendar.isDate($0.date, inSameDayAs: day) }?.calories
      return ActivityDay(
        date: day, training: training, walkingMiles: miles, activeCalories: calories, isFuture: isFuture
      )
    }
  }

  public static func activeCaloriesBucket(_ calories: Double?) -> Int {
    guard let calories, calories > 0 else {
      return 0
    }
    return 1 + activeCaloriesBucketEdges.filter { calories >= $0 }.count
  }

  public static func activeCaloriesDays(
    now: Date, calendar: Calendar, activeCalories: [HealthActiveCalories]
  ) -> [ActiveCaloriesDay] {
    guard let currentWeek = calendar.dateInterval(of: .weekOfYear, for: now),
          let firstCalendarDay = calendar.date(byAdding: .weekOfYear, value: -3, to: currentWeek.start),
          let firstDay = calendar.date(byAdding: .day, value: -averageLookbackDays, to: firstCalendarDay)
    else {
      return []
    }
    let valuesByDay = Dictionary(
      activeCalories.map { (calendar.startOfDay(for: $0.date), $0.calories) },
      uniquingKeysWith: { _, latest in latest }
    )
    return (0..<(calendarDayCount + averageLookbackDays)).compactMap { offset in
      guard let day = calendar.date(byAdding: .day, value: offset, to: firstDay) else {
        return nil
      }
      let isFuture = day > calendar.startOfDay(for: now)
      let calories = isFuture ? nil : valuesByDay[day]
      let window = (0...averageLookbackDays).compactMap { trailingOffset -> Double? in
        guard let date = calendar.date(byAdding: .day, value: -trailingOffset, to: day) else {
          return nil
        }
        return valuesByDay[date]
      }
      let average = window.count >= averageMinimumSampleCount ? window.reduce(0, +) / Double(window.count) : nil
      guard offset >= averageLookbackDays else {
        return nil
      }
      return ActiveCaloriesDay(date: day, calories: calories, sevenDayAverage: isFuture ? nil : average)
    }
  }

  public static func weeklySummary(
    now: Date, calendar: Calendar, completions: [Completion], strengthWorkouts: [HealthWorkout],
    walkingWorkouts: [HealthWalkingWorkout], walkingDistances: [HealthDailyDistance] = [],
    activeCalories: [HealthActiveCalories]
  ) -> ActivityWeeklySummary? {
    guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else {
      return nil
    }
    let today = calendar.startOfDay(for: now)
    let elapsedDays = calendar.dateComponents([.day], from: week.start, to: today).day ?? 0
    guard let currentEnd = calendar.date(byAdding: .day, value: elapsedDays + 1, to: week.start),
          let previousStart = calendar.date(byAdding: .weekOfYear, value: -1, to: week.start),
          let previousEnd = calendar.date(byAdding: .day, value: elapsedDays + 1, to: previousStart)
    else {
      return nil
    }

    func inRange(_ date: Date, _ start: Date, _ end: Date) -> Bool { date >= start && date < end }
    let currentCalories = activeCalories.filter { inRange($0.date, week.start, currentEnd) }
    let previousCalories = activeCalories.filter { inRange($0.date, previousStart, previousEnd) }
    let currentCompletions = completions.filter { inRange($0.completedAt, week.start, currentEnd) }
    let currentCompletionIDs = Set(currentCompletions.compactMap(\.healthWorkoutID))
    let currentStrength = currentCompletions.count
      + strengthWorkouts.filter {
        inRange($0.start, week.start, currentEnd) && !currentCompletionIDs.contains($0.id)
      }.count
    let currentMiles = walkingDistances
      .filter { inRange($0.date, week.start, currentEnd) }
      .reduce(0) { $0 + $1.meters / metersPerMile }
    let previousTotal = previousCalories.reduce(0) { $0 + $1.calories }
    let currentTotal = currentCalories.isEmpty ? nil : currentCalories.reduce(0) { $0 + $1.calories }
    let change: Int? = if let currentTotal, !previousCalories.isEmpty, previousTotal != 0 {
      Int(((currentTotal - previousTotal) / previousTotal * 100).rounded())
    } else {
      nil
    }
    return ActivityWeeklySummary(
      activeCalories: currentTotal, strengthSessions: currentStrength,
      walkingMiles: currentMiles, calorieChangePercent: change
    )
  }

  public static func orderedWeightedExercises(program: CurrentProgram, exercises: [Exercise]) -> [Exercise] {
    let canonicalExercises = CurrentProgramQuery.canonicalExerciseRows(exercises)
    let exercisesByKey = Dictionary(uniqueKeysWithValues: canonicalExercises.map { ($0.key, $0) })
    let orderedKeys = program.workouts.flatMap(\.exerciseKeys)
    var seen = Set<String>()
    return orderedKeys.compactMap { key in
      guard seen.insert(key).inserted, let exercise = exercisesByKey[key],
            !exercise.isRetired, exercise.loadKind == .weight, exercise.currentLoadPounds != nil
      else {
        return nil
      }
      return exercise
    }
  }

  public static func defaultExercise(program: CurrentProgram, exercises: [Exercise]) -> Exercise? {
    orderedWeightedExercises(program: program, exercises: exercises).first
  }

  public static func progression(
    exercise: Exercise?, exercises: [Exercise], completions: [Completion], items: [CompletionItem], now: Date,
    calendar: Calendar
  ) -> ExerciseProgression? {
    guard let exercise, let currentPounds = exercise.currentLoadPounds else {
      return nil
    }
    let matchingExerciseIDs = Set(exercises.filter { $0.key == exercise.key }.map(\.id)).union([exercise.id])
    let matchingItems = items.filter { matchingExerciseIDs.contains($0.exerciseID) }
    let itemByCompletion = Dictionary(grouping: matchingItems, by: \.completionID)
    let snapshots = completions.compactMap { completion -> Snapshot? in
      guard let item = itemByCompletion[completion.id]?.first, let pounds = item.loadPounds else {
        return nil
      }
      return Snapshot(date: completion.completedAt, id: completion.id, pounds: pounds)
    }.sorted {
      if $0.date == $1.date {
        return $0.id.uuidString < $1.id.uuidString
      }
      return $0.date < $1.date
    }
    let threshold = calendar.date(byAdding: .day, value: -progressionLookbackDays, to: now) ?? .distantPast
    let baseline = snapshots.last { $0.date <= threshold } ?? snapshots.first
    return ExerciseProgression(
      exerciseKey: exercise.key, exerciseName: exercise.name, currentPounds: currentPounds,
      previousPounds: baseline?.pounds, previousDate: baseline?.date
    )
  }
}
