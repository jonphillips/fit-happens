import CryptoKit
import Dependencies
import FitHappensCore
import HealthKit
import Sharing
import SwiftUI
import WatchConnectivity
import WorkoutKit

struct IntervalWalkWatchControls: View {
  var plan: IntervalWalkPlan
  var lastSentFingerprint: String?
  var onSend: () -> Void

  @Dependency(\.watchPairingClient) private var watchPairingClient
  @State private var isPreviewPresented = false
  @State private var isWatchRequiredPresented = false

  private var workoutPlan: WorkoutPlan {
    let definition = IntervalWalkWorkoutMapper.make(plan)
    let warmup = definition.warmupSeconds.map {
      WorkoutStep(goal: .time($0, .seconds))
    }
    let intervals = IntervalBlock(
      steps: [
        IntervalStep(.work, goal: .time(definition.fastSeconds, .seconds)),
        IntervalStep(.recovery, goal: .time(definition.easySeconds, .seconds))
      ],
      iterations: definition.rounds
    )
    let cooldown = definition.cooldownSeconds.map {
      WorkoutStep(goal: .time($0, .seconds))
    }
    let workout = CustomWorkout(
      activity: .walking,
      location: .outdoor,
      displayName: definition.name,
      warmup: warmup,
      blocks: [intervals],
      cooldown: cooldown
    )
    return WorkoutPlan(.custom(workout), id: IntervalWalkFingerprint.identifier(plan))
  }

  private var hasChangedSinceLastSend: Bool {
    lastSentFingerprint != IntervalWalkFingerprint.make(plan)
  }

  var body: some View {
    Group {
      if lastSentFingerprint != nil && hasChangedSinceLastSend {
        Text("Changed since you last sent it")
          .font(.subheadline)
          .foregroundStyle(.secondary)
      }
      Button("Send to Watch", systemImage: "applewatch") {
        Task {
          guard await watchPairingClient.isPaired() else {
            isWatchRequiredPresented = true
            return
          }
          onSend()
          isPreviewPresented = true
        }
      }
      .workoutPreview(workoutPlan, isPresented: $isPreviewPresented)
      .alert("Apple Watch Required", isPresented: $isWatchRequiredPresented) {
        Button("OK", role: .cancel) {}
      } message: {
        Text("Pair an Apple Watch to preview and add this workout.")
      }
    }
  }
}

enum IntervalWalkFingerprint {
  static func make(_ plan: IntervalWalkPlan) -> String {
    SHA256.hash(data: data(for: plan)).map { String(format: "%02x", $0) }.joined()
  }

  static func identifier(_ plan: IntervalWalkPlan) -> UUID {
    let bytes = Array(SHA256.hash(data: data(for: plan)))
    return UUID(uuid: (
      bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
      bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]
    ))
  }

  private static func data(for plan: IntervalWalkPlan) -> Data {
    var data = Data()
    append(plan.name, to: &data)
    append(plan.warmupMinutes, to: &data)
    append(plan.fastMinutes, to: &data)
    append(plan.easyMinutes, to: &data)
    append(plan.rounds, to: &data)
    append(plan.cooldownMinutes, to: &data)
    append(plan.notes, to: &data)
    return data
  }

  private static func append(_ value: String?, to data: inout Data) {
    guard let value else {
      data.append(0)
      return
    }
    data.append(1)
    let bytes = Data(value.utf8)
    append(UInt64(bytes.count), to: &data)
    data.append(bytes)
  }

  private static func append(_ value: Double?, to data: inout Data) {
    guard let value else {
      data.append(0)
      return
    }
    data.append(1)
    append(value.bitPattern, to: &data)
  }

  private static func append(_ value: Double, to data: inout Data) {
    append(value.bitPattern, to: &data)
  }

  private static func append(_ value: Int, to data: inout Data) {
    append(UInt64(value), to: &data)
  }

  private static func append(_ value: UInt64, to data: inout Data) {
    var bigEndian = value.bigEndian
    withUnsafeBytes(of: &bigEndian) { data.append(contentsOf: $0) }
  }
}

extension SharedKey where Self == AppStorageKey<String?>.Default {
  /// The fingerprint of the interval walk last sent to the Watch. Program writes it; Next Workout reads it.
  static var lastSentIntervalWalkFingerprint: Self {
    Self[.appStorage("fitHappensLastSentIntervalWalkFingerprint"), default: nil]
  }
}

extension SharedKey where Self == AppStorageKey<String>.Default {
  /// Dismissed Health workouts. The storage key preserves earlier declined workouts.
  static var dismissedHealthWorkouts: Self {
    Self[.appStorage("fitHappensDeclinedHealthWorkouts"), default: ""]
  }
}
