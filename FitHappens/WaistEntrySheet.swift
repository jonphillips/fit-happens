import Dependencies
import FitHappensCore
import Sharing
import SwiftUI

enum WaistEntryError: Equatable {
  case denied
  case failed(String)
}

@MainActor
@Observable
final class WaistEntryModel: Identifiable {
  @ObservationIgnored @Dependency(\.healthClient) private var healthClient
  @ObservationIgnored @Dependency(\.date.now) private var now

  let id = UUID()
  var inches: Double
  private(set) var error: WaistEntryError?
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
    } catch HealthWriteError.denied {
      error = .denied
      return nil
    } catch {
      self.error = .failed(error.localizedDescription)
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
      WaistEntryControls(model: model)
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

struct WaistEntryControls: View {
  @Bindable var model: WaistEntryModel

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Button { model.inches = max(20, model.inches - 0.25) } label: {
          Label("Decrease waist", systemImage: "minus.circle").labelStyle(.iconOnly)
        }
        .accessibilityLabel("Decrease waist by 0.25 inches")
        .buttonStyle(.borderless)
        TextField("Waist in inches", value: $model.inches, format: .number.precision(.fractionLength(2)))
          .keyboardType(.decimalPad)
          .multilineTextAlignment(.center)
          .font(.largeTitle.monospacedDigit())
          .accessibilityLabel("Waist in inches")
        Button { model.inches = min(60, model.inches + 0.25) } label: {
          Label("Increase waist", systemImage: "plus.circle").labelStyle(.iconOnly)
        }
        .accessibilityLabel("Increase waist by 0.25 inches")
        .buttonStyle(.borderless)
      }
      if let error = model.error {
        switch error {
        case .denied:
          Text(
            "Fit Happens can't write to Health. Turn on Waist Circumference in Settings → Health → "
              + "Data Access & Devices → Fit Happens."
          )
            .font(.caption)
            .foregroundStyle(.red)
        case let .failed(message):
          Text(message).font(.caption).foregroundStyle(.red)
        }
      }
    }
  }
}

extension SharedKey where Self == AppStorageKey<String?>.Default {
  /// The `yyyy-MM-dd` Wednesday of the week whose waist check-in was skipped, on this phone only.
  static var waistSkippedWeek: Self {
    Self[.appStorage("waistSkippedWeek"), default: nil]
  }
}
