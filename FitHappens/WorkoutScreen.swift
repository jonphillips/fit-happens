import FitHappensCore
import SwiftUI

struct WorkoutScreen: View {
  @State private var model = WorkoutScreenModel()
  @State private var showingLastDone = false
  @State private var waistEntry: WaistEntryModel?
  @Environment(CompletionCorrectionsModel.self) private var correctionsModel
  @Binding var selectedTab: AppTab
  @Environment(\.scenePhase) private var scenePhase

  var body: some View {
    NavigationStack {
      mainContent
        .navigationTitle("Next Workout")
        .sheet(isPresented: $showingLastDone) {
          LatestCompletionCorrectionScreen(model: correctionsModel)
        }
        .sheet(item: $waistEntry) { entry in
          WaistEntrySheet(model: entry) { model.waistWasSaved($0) }
        }
        .task {
          if scenePhase == .active {
            await model.screenAppeared()
          }
        }
        .onChange(of: scenePhase) { _, phase in
          guard phase == .active else {
            return
          }
          Task { await model.screenAppeared() }
        }
    }
  }

  @ViewBuilder
  private var mainContent: some View {
    if let overview = model.overview {
      workout(overview)
    } else {
      VStack(spacing: 12) {
        ContentUnavailableView(
          "No program yet",
          systemImage: "dumbbell",
          description: Text("Import a workout program to get started.")
        )
        Button("Import Program", systemImage: "doc.text") { selectedTab = .program }
          .buttonStyle(.borderedProminent)
        HealthAccessSection(access: model.healthReadAccess) {
          Task { await model.connectToHealthButtonTapped() }
        }
      }
    }
  }

  private func workout(_ overview: WorkoutOverview) -> some View {
    List {
      WorkoutSummaryRow(overview: overview) { showingLastDone = true }

      if model.isWaistDue {
        Section("Waist this week") {
          LabeledContent("Last measurement") {
            Text(lastWaistDescription)
          }
          Button("Save waist measurement", systemImage: "ruler") {
            waistEntry = WaistEntryModel(initialInches: model.latestWaist?.inches ?? 36.0)
          }
          Button("Not this week", role: .cancel) { model.skipWaistThisWeek() }
        }
      }

      HealthAccessSection(access: model.healthReadAccess) {
        Task { await model.connectToHealthButtonTapped() }
      }

      Section("Exercises") {
        ForEach(Array(overview.exercises.enumerated()), id: \.element.id) { index, exercise in
          ExerciseRow(
            index: index + 1,
            exercise: exercise,
            decrement: { model.loadStepperChanged(exercise, by: -1) },
            increment: { model.loadStepperChanged(exercise, by: 1) }
          )
        }
      }

      CompleteWorkoutRow(action: model.completeWorkoutButtonTapped)
      if let walk = overview.intervalWalk { intervalWalkSection(walk) }
    }
  }

  private var lastWaistDescription: String {
    model.latestWaist.map { "\($0.inches.formatted(.number.precision(.fractionLength(0...2)))) in" } ?? "36.00 in"
  }

  private func intervalWalkSection(_ walk: IntervalWalkOverview) -> some View {
    Section {
      IntervalWalkDetails(walk: walk)
    } header: {
      Text("Interval walk")
    } footer: {
      if !model.hasSentIntervalWalk {
        Text("Send it to your Watch from Program")
      }
    }
  }
}

struct HealthAccessSection: View {
  var access: HealthReadAccess?
  var connect: () -> Void

  @ViewBuilder
  var body: some View {
    switch access {
    case .needsRequest:
      Section {
        Button("Connect to Health", systemImage: "heart.text.square", action: connect)
      }
    case .waiting:
      Section {
        VStack(alignment: .leading, spacing: 8) {
          Text("Waiting for Health…")
            .font(.headline)
          Text("If no Health prompt appears, restart your iPhone.")
            .foregroundStyle(.secondary)
          Button("Connect to Health", systemImage: "heart.text.square", action: connect)
        }
      }
    case let .failed(message):
      Section {
        VStack(alignment: .leading, spacing: 4) {
          Text("Couldn’t read Health")
            .font(.headline)
          Text(message)
            .foregroundStyle(.secondary)
        }
      }
    case .ready, .none:
      EmptyView()
    }
  }
}

private struct WorkoutSummaryRow: View {
  var overview: WorkoutOverview
  var lastDoneTapped: () -> Void

  var body: some View {
    Section {
      VStack(alignment: .leading, spacing: 6) {
        Text("Workout \(overview.workoutKey)")
          .font(.largeTitle.bold())
        if let lastCompletedAt = overview.lastCompletedAt {
          Button(action: lastDoneTapped) {
            Text("Last done \(lastCompletedAt, format: .dateTime.month().day().year())")
              .foregroundStyle(.secondary)
          }
          .buttonStyle(.plain)
        } else {
          Text("No workouts completed yet")
            .foregroundStyle(.secondary)
        }
      }
      .padding(.vertical, 8)
    }
  }
}

private struct CompleteWorkoutRow: View {
  var action: () -> Void

  var body: some View {
    Section {
      Button("Complete Workout", systemImage: "checkmark.circle.fill", action: action)
        .font(.headline)
        .frame(maxWidth: .infinity, alignment: .center)
    }
  }
}

private struct ExerciseRow: View {
  var index: Int
  var exercise: WorkoutOverviewExercise
  var decrement: () -> Void
  var increment: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .firstTextBaseline) {
        Text("\(index). \(exercise.name)")
          .font(.headline)
        Spacer(minLength: 8)
        Text(exercise.prescription)
          .foregroundStyle(.secondary)
      }
      if exercise.loadKind == .weight {
        WeightControl(exercise: exercise, decrement: decrement, increment: increment)
      } else {
        Text("Bodyweight")
          .foregroundStyle(.secondary)
      }
    }
    .padding(.vertical, 6)
  }
}

private struct WeightControl: View {
  var exercise: WorkoutOverviewExercise
  var decrement: () -> Void
  var increment: () -> Void

  var body: some View {
    if let load = exercise.loadPounds {
      HStack {
        Text(load, format: .number.precision(.fractionLength(0...2)))
          .font(.title3.monospacedDigit())
        Text("lb\(exercise.loadLabel.map { " \($0)" } ?? "")")
          .foregroundStyle(.secondary)
        Spacer()
        Button(action: decrement) {
          Label("Decrease weight", systemImage: "minus.circle")
            .labelStyle(.iconOnly)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(.rect)
        }
          .buttonStyle(.borderless)
          .disabled(load <= 0)
        Button(action: increment) {
          Label("Increase weight", systemImage: "plus.circle")
            .labelStyle(.iconOnly)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(.rect)
        }
          .buttonStyle(.borderless)
      }
      .accessibilityElement(children: .contain)
    } else {
      Text("Weight not set")
        .foregroundStyle(.secondary)
    }
  }
}
