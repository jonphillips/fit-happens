import Dependencies
import FitHappensCore
import Sharing
import SwiftUI

@MainActor
@Observable
final class WaistEntryModel: Identifiable {
  @ObservationIgnored @Dependency(\.healthClient) private var healthClient
  @ObservationIgnored @Dependency(\.date.now) private var now

  let id = UUID()
  var inches: Double
  private(set) var error: String?
  private(set) var isSaving = false

  init(initialInches: Double) {
    self.inches = initialInches
  }

  var canSave: Bool { !isSaving && (20...60).contains(inches) }

  func saveButtonTapped() async -> HealthWaist? {
    guard canSave else {
      return nil
    }
    let savedAt = now
    isSaving = true
    defer { isSaving = false }
    do {
      try await healthClient.saveWaist(inches, savedAt)
      error = nil
      return HealthWaist(inches: inches, date: savedAt)
    } catch {
      self.error = error.localizedDescription
      return nil
    }
  }
}

struct WaistEntrySheet: View {
  @Bindable var model: WaistEntryModel
  var onSave: (HealthWaist) -> Void
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack {
      Form { entrySection }
      .navigationTitle("Waist")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
        ToolbarItem(placement: .confirmationAction) { saveButton }
      }
    }
  }

  private var entrySection: some View {
    Section {
      HStack {
        Button { model.inches = max(20, model.inches - 0.25) } label: {
          Label("Decrease waist", systemImage: "minus.circle").labelStyle(.iconOnly)
        }
        .accessibilityLabel("Decrease waist by 0.25 inches")
        TextField("Waist in inches", value: $model.inches, format: .number.precision(.fractionLength(2)))
          .keyboardType(.decimalPad)
          .multilineTextAlignment(.center)
          .accessibilityLabel("Waist in inches")
        Button { model.inches = min(60, model.inches + 0.25) } label: {
          Label("Increase waist", systemImage: "plus.circle").labelStyle(.iconOnly)
        }
        .accessibilityLabel("Increase waist by 0.25 inches")
      }
      if let error = model.error {
        Text(error).foregroundStyle(.red)
        Text(
          "Fit Happens can't write to Health. Turn on Waist Circumference in Settings → Health → "
            + "Data Access & Devices → Fit Happens."
        )
          .font(.caption)
      }
    } header: {
      Text("Waist this week")
    } footer: {
      Text("Enter 20–60 inches. The measurement is saved to Apple Health.")
    }
  }

  private var saveButton: some View {
    Button("Save") {
      Task {
        if let saved = await model.saveButtonTapped() {
          onSave(saved)
          dismiss()
        }
      }
    }
    .disabled(!model.canSave)
  }
}

extension SharedKey where Self == AppStorageKey<String?>.Default {
  /// The `yyyy-MM-dd` Wednesday of the week whose waist check-in was skipped, on this phone only.
  static var waistSkippedWeek: Self {
    Self[.appStorage("waistSkippedWeek"), default: nil]
  }
}
