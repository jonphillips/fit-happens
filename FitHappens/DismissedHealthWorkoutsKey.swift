import Sharing

extension SharedKey where Self == AppStorageKey<String>.Default {
  /// Dismissed Health workouts (`HealthWorkoutDismissals`). The storage key keeps earlier declines.
  static var dismissedHealthWorkouts: Self {
    Self[.appStorage("fitHappensDeclinedHealthWorkouts"), default: ""]
  }
}
