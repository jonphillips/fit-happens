@testable import FitHappensCore
import Foundation
import Testing

struct HealthWorkoutDismissalsTests {
  private let day: TimeInterval = 24 * 60 * 60
  private let workoutID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!

  @Test func readsEntriesWrittenAsDeclines() {
    let raw = "\(workoutID.uuidString):1000.0,not-an-entry"

    #expect(HealthWorkoutDismissals.ids(in: raw) == [workoutID])
  }

  @Test func keepsAnEntryForFourteenDaysAfterItsDismissal() {
    let removedAt = Date(timeIntervalSince1970: 10_000_000)
    let raw = HealthWorkoutDismissals.dismiss(workoutID, at: removedAt, in: "")

    let thirteenDaysLater = HealthWorkoutDismissals.pruning(raw, now: removedAt.addingTimeInterval(13 * day))
    let fifteenDaysLater = HealthWorkoutDismissals.pruning(raw, now: removedAt.addingTimeInterval(15 * day))

    #expect(HealthWorkoutDismissals.ids(in: thirteenDaysLater) == [workoutID])
    #expect(HealthWorkoutDismissals.ids(in: fifteenDaysLater).isEmpty)
  }
}
