import Foundation

/// Health workouts that must not be recorded: removed completions, and declines from before auto-completion.
/// Stored as `uuid:timestamp` pairs. The timestamp only decides when an entry is pruned.
public enum HealthWorkoutDismissals {
  public static func ids(in raw: String) -> Set<UUID> {
    Set(entries(in: raw).keys)
  }

  /// Dismisses `workoutID` as of `date`, the moment of the removal. A workout that ended before then leaves
  /// the candidate window no later than the entry is pruned, however its completion's date was changed.
  public static func dismiss(_ workoutID: UUID, at date: Date, in raw: String) -> String {
    var entries = entries(in: raw)
    entries[workoutID] = date
    return serialized(entries)
  }

  /// Drops entries older than the candidate window's 14-day limit. Not the window's full start: that moves up
  /// to the latest completion, and removing that completion later would bring a dropped workout back.
  public static func pruning(_ raw: String, now: Date) -> String {
    let cutoff = StrengthWorkoutCandidate.lookbackStart(now: now)
    return serialized(entries(in: raw).filter { $0.value >= cutoff })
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
