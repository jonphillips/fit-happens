import Charts
import FitHappensCore
import SwiftUI

struct ActivityScreen: View {
  @State private var model = ActivityScreenModel()
  @State private var path: [ActivityDestination] = []
  @State private var waistEntry: WaistEntryModel?
  @Environment(CompletionCorrectionsModel.self) private var correctionsModel
  var isActive: Bool
  @Environment(\.calendar) private var calendar
  @Environment(\.colorScheme) private var colorScheme

  var body: some View {
    NavigationStack(path: $path) {
      Group {
        if model.hasLoaded {
          activity
        } else {
          ProgressView()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
      }
      .navigationTitle("Activity")
      .navigationDestination(for: ActivityDestination.self) { destination in
        switch destination {
        case .history:
          CompletionHistoryScreen(model: correctionsModel, path: $path)
        case let .correctDate(completionID):
          CompletionDateCorrectionDestination(model: correctionsModel, completionID: completionID)
        }
      }
      .task { await activeScreenAppeared() }
      .onChange(of: isActive) { _, active in
        guard active else {
          return
        }
        Task { await activeScreenAppeared() }
      }
    }
    .sheet(item: $waistEntry) { entry in
      WaistEntrySheet(model: entry) { model.waistWasSaved($0) }
    }
  }

  private func activeScreenAppeared() async {
    guard isActive else {
      return
    }
    await model.screenAppeared(calendar: calendar)
  }

  private var activity: some View {
    List {
      HealthAccessSection(access: model.healthReadAccess) {
        Task { await model.connectToHealthButtonTapped(calendar: calendar) }
      }
      calendarSection
      ActiveCaloriesSection(model: model, calendar: calendar)
      bodyWeightSection
      progressionSection
      Section {
        NavigationLink(value: ActivityDestination.history) {
          Label("Fix a workout", systemImage: "calendar.badge.exclamationmark")
        }
      }
    }
  }

  private var calendarSection: some View {
    Section("Last four weeks") {
      calendarGrid
      if model.healthReadAccess == .ready, !model.hasHealthActivity {
        Text("Nothing from Health yet.")
          .font(.caption)
          .foregroundStyle(.secondary)
        Text("Check Settings → Health → Data Access & Devices → Fit Happens if you expected activity.")
          .font(.caption)
          .foregroundStyle(.secondary)
      }
      VStack(alignment: .leading, spacing: 6) {
        calendarKey
        calorieKey
      }
    }
  }

  private var bodyWeightSection: some View {
    Section("Body") {
      if let bodyMass = model.latestBodyMass {
        LabeledContent {
          Text("\(bodyMass.pounds.formatted(.number.precision(.fractionLength(0...1)))) lb")
        } label: {
          Text(bodyMass.date.formatted(date: .abbreviated, time: .omitted))
        }
      } else if model.healthReadAccess == .ready {
        Text("Nothing from Health yet.")
          .foregroundStyle(.secondary)
        Text("Check Settings → Health → Data Access & Devices → Fit Happens if you expected a reading.")
          .font(.caption)
          .foregroundStyle(.secondary)
      }
      if let waist = model.latestWaist {
        Button {
          waistEntry = WaistEntryModel(initialInches: waist.inches)
        } label: {
          LabeledContent("Waist · \(waist.date.formatted(date: .abbreviated, time: .omitted))") {
            Text("\(waist.inches.formatted(.number.precision(.fractionLength(0...2)))) in")
          }
        }
        .buttonStyle(.plain)
      } else if model.healthReadAccess == .ready {
        Button("Waist · Nothing from Health yet") {
          waistEntry = WaistEntryModel(initialInches: 36.0)
        }
        .foregroundStyle(.secondary)
      }
    }
  }

  private var progressionSection: some View {
    Section("Progression") {
      if model.orderedWeightedExercises.isEmpty {
        Text("No weighted exercises in the current program.")
          .foregroundStyle(.secondary)
      } else {
        Picker("Exercise", selection: Binding(model.$selectedExerciseKey)) {
          ForEach(model.orderedWeightedExercises, id: \.key) { exercise in
            Text(exercise.name).tag(Optional(exercise.key))
          }
        }
        if let progression = model.progression(calendar: calendar) {
          Text(progressionText(progression))
            .accessibilityIdentifier("activity.progression")
        }
      }
    }
  }

  private var calendarGrid: some View {
    let days = model.calendarDays(calendar: calendar)
    let symbols = calendar.veryShortStandaloneWeekdaySymbols
    let orderedSymbols = Array(symbols[(calendar.firstWeekday - 1)...]) + Array(symbols[..<(calendar.firstWeekday - 1)])
    let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)

    return LazyVGrid(columns: columns, spacing: 8) {
      ForEach(orderedSymbols, id: \.self) { symbol in
        Text(symbol)
          .font(.caption2.weight(.semibold))
          .foregroundStyle(.secondary)
          .frame(maxWidth: .infinity)
          .accessibilityHidden(true)
      }
      ForEach(days) { day in
        CalendarDayCell(day: day)
      }
    }
    .padding(.vertical, 4)
  }

  private var calendarKey: some View {
    HStack(spacing: 12) {
      keyItem("dumbbell.fill", label: "Strength")
      keyItem("figure.walk", label: "Walk")
      Label {
        Text("Both")
      } icon: {
        HStack(spacing: 2) {
          Image(systemName: "dumbbell.fill")
          Image(systemName: "figure.walk")
        }
      }
    }
    .font(.caption)
    .foregroundStyle(.secondary)
    .padding(.top, 8)
  }

  private var calorieKey: some View {
    HStack(spacing: 6) {
      Text("Less").accessibilityHidden(true)
      ForEach(1...4, id: \.self) { bucket in
        RoundedRectangle(cornerRadius: 3)
          .fill(ActiveCaloriesStyle.fill(bucket: bucket, colorScheme: colorScheme))
          .frame(width: 16, height: 12)
          .accessibilityLabel(ActiveCaloriesStyle.bucketLabel(bucket))
      }
      Text("More").accessibilityHidden(true)
    }
    .font(.caption)
    .foregroundStyle(.secondary)
    .accessibilityElement(children: .contain)
  }

  private func keyItem(_ symbol: String, label: String) -> some View {
    Label(label, systemImage: symbol)
  }

  private func progressionText(_ progression: ExerciseProgression) -> String {
    let current = progression.currentPounds.formatted(.number.precision(.fractionLength(0...1)))
    guard let previous = progression.previousPounds, let previousDate = progression.previousDate else {
      return "\(progression.exerciseName) \(current) lb"
    }
    let change = (progression.currentPounds - previous).formatted(
      .number.sign(strategy: .always()).precision(.fractionLength(0...1))
    )
    let date = previousDate.formatted(.dateTime.month(.abbreviated).day())
    return "\(progression.exerciseName) \(current) lb · \(change) lb since \(date)"
  }
}

private struct ActiveCaloriesSection: View {
  var model: ActivityScreenModel
  var calendar: Calendar
  @Environment(\.colorScheme) private var colorScheme
  @GestureState private var isSelecting = false
  @State private var selectedDate: Date?

  var body: some View {
    let days = model.activeCaloriesDays(calendar: calendar)
    Section("Active calories") {
      if days.contains(where: { $0.calories != nil }) {
        caloriesChart(days: days)
      } else {
        Text("No active calories in Health for these weeks")
          .foregroundStyle(.secondary)
      }
      if let summary = model.weeklySummary(calendar: calendar) {
        weeklySummary(summary)
      }
    }
  }

  private func caloriesChart(days: [ActiveCaloriesDay]) -> some View {
    Chart {
      ForEach(days) { day in
        if let calories = day.calories {
          BarMark(
            x: .value("Date", day.date, unit: .day), y: .value("Calories", calories), width: .ratio(0.62)
          )
            .foregroundStyle(chartBlue)
            .opacity(calendar.isDate(day.date, inSameDayAs: model.now) ? 0.45 : 1)
            .cornerRadius(4)
            .accessibilityLabel(barAccessibilityLabel(day: day, calories: calories))
        }
        if let average = day.sevenDayAverage {
          LineMark(
            x: .value("Date", day.date, unit: .day), y: .value("7-day average", average),
            series: .value("Series", "7-day average")
          )
          .foregroundStyle(.secondary)
          .lineStyle(StrokeStyle(lineWidth: 2))
          if day.id == days.last(where: { $0.sevenDayAverage != nil })?.id {
            PointMark(x: .value("Date", day.date, unit: .day), y: .value("7-day average", average))
              .foregroundStyle(.clear)
              .annotation(position: .trailing) {
                Text("7-day avg").font(.caption2).foregroundStyle(.secondary)
              }
          }
        }
      }
      selectionMark(days: days)
    }
    .chartYScale(domain: .automatic(includesZero: true))
    .chartYAxis {
      AxisMarks(position: .leading) { value in
        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5)).foregroundStyle(.quaternary)
        AxisValueLabel {
          if let calories = value.as(Double.self) {
            Text(calories.formatted(.number.precision(.fractionLength(0))))
          }
        }
      }
    }
    .chartXAxis {
      AxisMarks(values: .stride(by: .weekOfYear, calendar: calendar)) { _ in
        AxisValueLabel(format: .dateTime.month(.abbreviated).day())
      }
    }
    .chartXSelection(value: $selectedDate)
    .chartGesture { proxy in selectionGesture(proxy) }
    .onChange(of: isSelecting) { _, selecting in if !selecting { selectedDate = nil } }
    .frame(height: 210)
    .accessibilityLabel("Daily active calories with a seven-day average")
  }

  @ChartContentBuilder
  private func selectionMark(days: [ActiveCaloriesDay]) -> some ChartContent {
    if let selectedDate,
       let day = days.first(where: { calendar.isDate($0.date, inSameDayAs: selectedDate) }),
       let calories = day.calories {
      RuleMark(x: .value("Selected date", day.date, unit: .day))
        .foregroundStyle(.tertiary)
        .annotation(
          position: .top, alignment: .leading, spacing: 0,
          overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))
        ) {
          selectionCallout(day: day, calories: calories)
        }
    }
  }

  private func selectionGesture(_ proxy: ChartProxy) -> some Gesture {
    LongPressGesture(minimumDuration: 0.25)
      .sequenced(before: DragGesture(minimumDistance: 0))
      .updating($isSelecting) { _, state, _ in state = true }
      .onChanged { value in
        if case let .second(true, drag?) = value {
          proxy.selectXValue(at: drag.location.x)
        }
      }
  }

  private func selectionCallout(day: ActiveCaloriesDay, calories: Double) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(day.date.formatted(date: .abbreviated, time: .omitted)).font(.caption.weight(.semibold))
      let dayCalories = calories.formatted(.number.precision(.fractionLength(0)))
      Text("\(dayCalories) kcal\(calendar.isDate(day.date, inSameDayAs: model.now) ? " so far" : "")")
      if let average = day.sevenDayAverage {
        Text("7-day avg \(average.formatted(.number.precision(.fractionLength(0)))) kcal")
      }
    }
    .font(.caption2)
    .padding(6)
    .background(Color(uiColor: .systemGroupedBackground), in: RoundedRectangle(cornerRadius: 6))
  }

  @ViewBuilder
  private func weeklySummary(_ summary: ActivityWeeklySummary) -> some View {
    let miles = summary.walkingMiles.formatted(.number.precision(.fractionLength(1)))
    VStack(alignment: .leading, spacing: 2) {
      if let activeCalories = summary.activeCalories {
        let calories = activeCalories.formatted(.number.precision(.fractionLength(0)))
        Text("This week: \(calories) kcal · \(summary.strengthSessions) strength · \(miles) mi")
      } else {
        Text("This week: \(summary.strengthSessions) strength · \(miles) mi")
      }
      if let change = summary.calorieChangePercent {
        let comparison: String = if change == 0 {
          "Same as last week"
        } else {
          "\(change > 0 ? "Up" : "Down") \(abs(change))% on the same days last week"
        }
        let symbol = change > 0 ? "arrow.up" : change < 0 ? "arrow.down" : "equal"
        Label(comparison, systemImage: symbol)
          .font(.caption)
          .foregroundStyle(.secondary)
      }
    }
    .font(.subheadline)
    .accessibilityElement(children: .combine)
  }

  private var chartBlue: Color {
    ActiveCaloriesStyle.fill(bucket: 3, colorScheme: colorScheme)
  }

  private func barAccessibilityLabel(day: ActiveCaloriesDay, calories: Double) -> String {
    let date = day.date.formatted(date: .complete, time: .omitted)
    let value = calories.formatted(.number.precision(.fractionLength(0)))
    return "\(date), \(value) active calories"
  }
}

private struct CalendarDayCell: View {
  var day: ActivityDay
  @Environment(\.colorScheme) private var colorScheme
  @ScaledMetric(relativeTo: .caption2) private var markerSize = 8

  var body: some View {
    VStack(spacing: 2) {
      Text(day.date.formatted(.dateTime.day()))
        .font(.caption2)
        .foregroundStyle(day.isFuture ? AnyShapeStyle(.tertiary) : AnyShapeStyle(dayTextColor))
      if day.isFuture {
        Color.clear.frame(height: markerSize)
      } else {
        HStack(spacing: 1) {
          if day.training == .strength || day.training == .both {
            Image(systemName: "dumbbell.fill")
          }
          if day.training == .walking || day.training == .both {
            Image(systemName: "figure.walk")
          }
          if day.training == .neither {
            Circle().fill(.quaternary).frame(width: markerSize * 0.375, height: markerSize * 0.375)
          }
        }
        .font(.system(size: markerSize, weight: .medium))
        .foregroundStyle(dayTextColor)
        if let miles = day.walkingMiles {
          Text("\(miles.formatted(.number.precision(.fractionLength(1)))) mi")
            .font(.caption2.weight(.medium))
            .lineLimit(1)
            .foregroundStyle(dayTextColor)
        } else {
          Color.clear.frame(height: markerSize)
        }
      }
    }
    .frame(maxWidth: .infinity)
    .padding(.vertical, 3)
    .background {
      if !day.isFuture, day.activeCaloriesBucket > 0 {
        RoundedRectangle(cornerRadius: 8)
          .fill(calorieFill)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(accessibilityDescription)
  }

  private var accessibilityDescription: String {
    let date = day.date.formatted(date: .complete, time: .omitted)
    if day.isFuture {
      return "\(date), future date"
    }
    let activity: String = switch day.training {
    case .neither: "No recorded activity"
    case .strength: "Strength workout"
    case .walking: "Walk"
    case .both: "Strength workout and walk"
    }
    let calories = day.activeCalories.map { "\($0.formatted(.number.precision(.fractionLength(0)))) active calories" }
    guard let miles = day.walkingMiles else {
      return [date, activity, calories].compactMap { $0 }.joined(separator: ", ")
    }
    return [date, activity, "\(miles.formatted(.number.precision(.fractionLength(1)))) miles walked", calories]
      .compactMap { $0 }.joined(separator: ", ")
  }

  private var dayTextColor: Color {
    guard day.activeCaloriesBucket > 0 else {
      return .primary
    }
    if colorScheme == .dark {
      return day.activeCaloriesBucket <= 2 ? .white : .black
    }
    return day.activeCaloriesBucket >= 3 ? .white : .primary
  }

  private var calorieFill: Color {
    ActiveCaloriesStyle.fill(bucket: day.activeCaloriesBucket, colorScheme: colorScheme)
  }
}

private extension ActivityDay {
  var activeCaloriesBucket: Int { ActivityProjection.activeCaloriesBucket(activeCalories) }
}

private extension Color {
  init(hex: Int) {
    self.init(
      .sRGB,
      red: Double((hex >> 16) & 0xFF) / 255,
      green: Double((hex >> 8) & 0xFF) / 255,
      blue: Double(hex & 0xFF) / 255,
      opacity: 1
    )
  }
}

private enum ActiveCaloriesStyle {
  static func fill(bucket: Int, colorScheme: ColorScheme) -> Color {
    let palette: [Int] = colorScheme == .dark
      ? [0x0F4A96, 0x2370CD, 0x519CED, 0x9DC8F7]
      : [0xB6D5F8, 0x6AABF1, 0x2370CD, 0x1757AC]
    return Color(hex: palette[bucket - 1])
  }

  static func bucketLabel(_ bucket: Int) -> String {
    let edges = ActivityProjection.activeCaloriesBucketEdges.map(Int.init)
    guard bucket > 0, bucket <= edges.count + 1 else {
      return "No calories"
    }
    if bucket == 1 {
      return "Under \(edges[0]) calories"
    }
    let lower = edges[bucket - 2]
    guard bucket <= edges.count else {
      return "\(lower) or more calories"
    }
    return "\(lower) to \(edges[bucket - 1] - 1) calories"
  }
}
