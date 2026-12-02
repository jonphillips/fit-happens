import Foundation
import SQLiteData

public struct IntervalWalkOverview: Equatable, Sendable {
  public var plan: IntervalWalkPlan
  public var name: String
  public var planText: String
  public var totalMinutesText: String
  public var notes: String?

  public static func make(_ plan: IntervalWalkPlan) -> Self {
    Self(
      plan: plan,
      name: plan.name,
      planText: IntervalWalkResolver.planText(plan),
      totalMinutesText: "\(IntervalWalkResolver.minuteText(IntervalWalkResolver.totalMinutes(plan))) min",
      notes: plan.notes
    )
  }
}

public struct IntervalWalkWorkoutDefinition: Equatable, Sendable {
  public var name: String
  public var warmupSeconds: Double?
  public var fastSeconds: Double
  public var easySeconds: Double
  public var rounds: Int
  public var cooldownSeconds: Double?
}

public enum IntervalWalkWorkoutMapper {
  public static func make(_ plan: IntervalWalkPlan) -> IntervalWalkWorkoutDefinition {
    IntervalWalkWorkoutDefinition(
      name: plan.name,
      warmupSeconds: plan.warmupMinutes.map { $0 * 60 },
      fastSeconds: plan.fastMinutes * 60,
      easySeconds: plan.easyMinutes * 60,
      rounds: plan.rounds,
      cooldownSeconds: plan.cooldownMinutes.map { $0 * 60 }
    )
  }
}

public enum IntervalWalkResolver {
  public static func totalMinutes(_ plan: IntervalWalkPlan) -> Double {
    (plan.warmupMinutes ?? 0) + (plan.fastMinutes + plan.easyMinutes) * Double(plan.rounds)
      + (plan.cooldownMinutes ?? 0)
  }

  public static func planText(_ plan: IntervalWalkPlan) -> String {
    var parts: [String] = []
    if let warmup = plan.warmupMinutes { parts.append("\(minuteText(warmup)) min easy") }
    let intervals = "\(minuteText(plan.fastMinutes)) min fast, \(minuteText(plan.easyMinutes)) min easy"
    parts.append("\(plan.rounds) × (\(intervals))")
    if let cooldown = plan.cooldownMinutes { parts.append("\(minuteText(cooldown)) min easy") }
    return parts.joined(separator: " · ")
  }

  public static func minuteText(_ minutes: Double) -> String {
    minutes.formatted(.number.precision(.fractionLength(0...2)))
  }
}

public enum IntervalWalkChanges {
  public static func make(
    _ current: IntervalWalkPlan?, _ proposed: IntervalWalkPlan?
  ) -> IntervalWalkChange? {
    guard let current else {
      return proposed.map(IntervalWalkChange.added)
    }
    guard let proposed else {
      return .removed(current)
    }
    var changes: [IntervalWalkFieldChange] = []
    func add(_ field: String, _ old: String, _ new: String) {
      if old != new {
        changes.append(.value(field: field, oldValue: old, newValue: new))
      }
    }
    add("Name", current.name, proposed.name)
    add("Warm-up", current.warmupMinutes.map(minuteValue) ?? "none",
        proposed.warmupMinutes.map(minuteValue) ?? "none")
    add("Fast", minuteValue(current.fastMinutes), minuteValue(proposed.fastMinutes))
    add("Easy", minuteValue(current.easyMinutes), minuteValue(proposed.easyMinutes))
    add("Rounds", String(current.rounds), String(proposed.rounds))
    add("Cool-down", current.cooldownMinutes.map(minuteValue) ?? "none",
        proposed.cooldownMinutes.map(minuteValue) ?? "none")
    if current.notes != proposed.notes {
      changes.append(.notes)
    }
    if changes.isEmpty {
      return nil
    }
    return .changed(changes)
  }

  private static func minuteValue(_ minutes: Double) -> String {
    "\(IntervalWalkResolver.minuteText(minutes)) min"
  }
}

public enum IntervalWalkApplication {
  public static func reconcile(_ plan: IntervalWalkPlan?, in database: Database) throws {
    let rows = try IntervalWalk.all.fetchAll(database).sorted { $0.id.uuidString < $1.id.uuidString }
    guard let plan else {
      for row in rows {
        try IntervalWalk.find(row.id).delete().execute(database)
      }
      return
    }
    let row = IntervalWalk(id: rows.first?.id ?? UUID(), plan: plan)
    try IntervalWalk.upsert { IntervalWalk.Draft(row) }.execute(database)
    for duplicate in rows.dropFirst() {
      try IntervalWalk.find(duplicate.id).delete().execute(database)
    }
  }
}
