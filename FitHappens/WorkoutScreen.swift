import FitHappensCore
import FitHappensInboxKit
import SwiftUI

struct WorkoutScreen: View {
  @State private var model = WorkoutScreenModel()
  @State private var showingLastDone = false
  @Environment(CompletionCorrectionsModel.self) private var correctionsModel
  @Environment(ScaleReadingsModel.self) private var scaleReadingsModel
  @Binding var selectedTab: AppTab
  @Environment(\.scenePhase) private var scenePhase

  var body: some View {
    NavigationStack {
      mainContent
        .navigationTitle("Next Workout")
        .sheet(isPresented: $showingLastDone) {
          LatestCompletionCorrectionScreen(model: correctionsModel)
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
        .onChange(of: selectedTab) { _, tab in
          guard tab == .workout else {
            return
          }
          Task { await model.refreshLatestWaist() }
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
        scaleReadingSection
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
      scaleReadingSection
      WorkoutSummaryRow(overview: overview) { showingLastDone = true }

      if model.isWaistDue {
        Section("Waist this week") {
          if let waistEntryModel = model.waistEntryModel {
            WaistEntryControls(model: waistEntryModel)
            Button("Save", systemImage: "checkmark.circle.fill") {
              Task { await model.waistSaveButtonTapped() }
            }
            .disabled(!waistEntryModel.canSave)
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

  @ViewBuilder
  private var scaleReadingSection: some View {
    if !scaleReadingsModel.rows.isEmpty {
      Section("Is this you?") {
        ForEach(scaleReadingsModel.rows) { row in
          VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
              Text("\(row.pounds, format: .number.precision(.fractionLength(1))) lb")
              Text("·")
              Text(row.reading.takenAt, format: .dateTime.month().day().hour().minute())
            }
            .font(.headline)
            HStack {
              Button("Yes") { Task { await scaleReadingsModel.answer(row, isJon: true) } }
                .buttonStyle(.borderedProminent)
              Button("No", role: .destructive) { Task { await scaleReadingsModel.answer(row, isJon: false) } }
                .buttonStyle(.bordered)
            }
            if let error = scaleReadingsModel.rowErrors[row.id] {
              Text(error).font(.caption).foregroundStyle(.red)
            }
          }
          .padding(.vertical, 4)
        }
        if let message = scaleReadingsModel.message {
          Text(message).font(.caption).foregroundStyle(.secondary)
        }
      }
    }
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
        if let lastCompletion = overview.lastCompletion {
          Button(action: lastDoneTapped) {
            let date = lastCompletion.completedAt.formatted(.dateTime.month().day().year())
            Text("Last done: Workout \(lastCompletion.workoutKey), \(date)")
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
