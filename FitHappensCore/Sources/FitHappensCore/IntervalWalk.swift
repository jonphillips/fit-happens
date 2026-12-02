import Foundation
import SQLiteData

public struct IntervalWalkOverview: Equatable, Sendable {
  public var name: String
  public var planText: String
  public var totalMinutesText: String
  public var notes: String?

  public static func make(_ plan: IntervalWalkPlan) -> Self {
    Self(
      name: plan.name,
      planText: IntervalWalkResolver.planText(plan),
      totalMinutesText: "\(IntervalWalkResolver.minuteText(IntervalWalkResolver.totalMinutes(plan))) min",
      notes: plan.notes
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
        changes.append(.init(field: field, oldValue: old, newValue: new))
      }
    }
    add("Name", current.name, proposed.name)
    add("Warm-up", current.warmupMinutes.map(IntervalWalkResolver.minuteText) ?? "none",
        proposed.warmupMinutes.map(IntervalWalkResolver.minuteText) ?? "none")
    add("Fast", IntervalWalkResolver.minuteText(current.fastMinutes),
        IntervalWalkResolver.minuteText(proposed.fastMinutes))
    add("Easy", IntervalWalkResolver.minuteText(current.easyMinutes),
        IntervalWalkResolver.minuteText(proposed.easyMinutes))
    add("Rounds", String(current.rounds), String(proposed.rounds))
    add("Cool-down", current.cooldownMinutes.map(IntervalWalkResolver.minuteText) ?? "none",
        proposed.cooldownMinutes.map(IntervalWalkResolver.minuteText) ?? "none")
    add("Notes", current.notes ?? "none", proposed.notes ?? "none")
    if changes.isEmpty {
      return nil
    }
    return .changed(changes)
  }
}

public enum IntervalWalkApplication {
  public static func convergeDuplicates(in database: Database) throws {
    let rows = try IntervalWalk.all.fetchAll(database).sorted { $0.id.uuidString < $1.id.uuidString }
    for duplicate in rows.dropFirst() {
      try IntervalWalk.find(duplicate.id).delete().execute(database)
    }
  }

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
