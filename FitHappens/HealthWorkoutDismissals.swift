import Foundation

enum HealthWorkoutDismissals {
  static func ids(in raw: String) -> Set<UUID> {
    Set(entries(in: raw).keys)
  }

  static func dismiss(_ workoutID: UUID, endedAt date: Date, in raw: String) -> String {
    var entries = entries(in: raw)
    entries[workoutID] = date
    return serialized(entries)
  }

  static func pruning(_ raw: String, olderThan cutoff: Date) -> String {
    serialized(entries(in: raw).filter { $0.value >= cutoff })
  }

  private static func entries(in raw: String) -> [UUID: Date] {
    raw.split(separator: ",").reduce(into: [:]) { entries, entry in
      let fields = entry.split(separator: ":", maxSplits: 1)
      guard fields.count == 2,
            let id = UUID(uuidString: String(fields[0])),
            let timestamp = Double(fields[1])
      else {
        return
      }
      entries[id] = Date(timeIntervalSince1970: timestamp)
    }
  }

  private static func serialized(_ entries: [UUID: Date]) -> String {
    entries
      .sorted { $0.key.uuidString < $1.key.uuidString }
      .map { "\($0.key.uuidString):\($0.value.timeIntervalSince1970)" }
      .joined(separator: ",")
  }
}
