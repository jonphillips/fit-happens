import ChatAccessKit
import Dependencies
import FitHappensCore
import Foundation
import LLMHandoffKit
import Observation
import OSLog

public struct ScaleReadingInboxRow: Identifiable, Equatable, Sendable {
  public var snapshot: ChatInboxSnapshot
  public var reading: ScaleReading
  public var id: URL { snapshot.url }

  public init(snapshot: ChatInboxSnapshot, reading: ScaleReading) {
    self.snapshot = snapshot
    self.reading = reading
  }

  public var pounds: Double {
    reading.pounds
  }
}

@MainActor
@Observable
public final class ScaleReadingsModel {
  private static let kind = ChatInboxItemKind(fileExtension: "fhreading", expiresUnclaimed: true, datesProcessedByClaim: true)
  private static let logger = Logger(subsystem: "com.jonphillips.fithappens", category: "scale-inbox")

  @ObservationIgnored @Dependency(\.date.now) private var now
  @ObservationIgnored @Dependency(\.calendar) private var calendar
  @ObservationIgnored @Dependency(\.chatAccessContainer) private var container
  @ObservationIgnored @Dependency(\.chatInboxFiles) private var files
  @ObservationIgnored @Dependency(\.chatInboxWatcher) private var makeWatcher
  @ObservationIgnored @Dependency(\.healthClient) private var healthClient
  @ObservationIgnored private var watcher: ChatInboxObservation?
  @ObservationIgnored private var watcherTask: Task<Void, Never>?
  @ObservationIgnored private var folder: ChatAccessFolder?
  @ObservationIgnored private var generation = 0
  @ObservationIgnored private var isProcessing = false
  private var snapshots: [ChatInboxSnapshot] = []
  private var claimed: Set<URL> = []
  public private(set) var rows: [ScaleReadingInboxRow] = []
  public private(set) var rowErrors: [URL: String] = [:]
  public private(set) var message: String?

  public init() {}

  isolated deinit {
    watcher?.stop()
    watcherTask?.cancel()
  }

  public func prepare() async {
    let currentGeneration = generation
    do {
      let folder = try await container.resolveAndCreateInbox()
      guard generation == currentGeneration else { return }
      self.folder = folder
      if watcher == nil {
        let watcher = makeWatcher(folder)
        self.watcher = watcher
        watcherTask = Task { [weak self] in
          for await snapshots in watcher.snapshots {
            guard let self else { return }
            self.receive(snapshots)
            await self.processReadings()
          }
        }
      }
      try await files.maintain(folder, [Self.kind], now)
      message = nil
      await processReadings()
    } catch {
      guard generation == currentGeneration else { return }
      Self.logger.error("Unable to prepare scale inbox: \(error.localizedDescription, privacy: .public)")
      message = error.localizedDescription
    }
  }

  public func answer(_ row: ScaleReadingInboxRow, isJon: Bool) async {
    guard !isProcessing, let folder else { return }
    isProcessing = true
    defer { isProcessing = false }
    do {
      if isJon {
        let (start, end) = weighDayBounds(for: row.reading.takenAt)
        let samples = try await healthClient.fitHappensBodyMassSamples(start, end)
        guard samples.isEmpty else {
          try await files.claim(folder, row.id, Self.kind)
          forget(row.id)
          isProcessing = false
          await processReadings()
          return
        }
        try await healthClient.saveScaleReading(row.reading)
      }
      try await files.claim(folder, row.id, Self.kind)
      forget(row.id)
      rowErrors[row.id] = nil
      isProcessing = false
      await processReadings()
    } catch HandoffInboxError.alreadyClaimed {
      forget(row.id)
      isProcessing = false
      await processReadings()
    } catch {
      Self.logger.error("Unable to answer scale reading: \(error.localizedDescription, privacy: .public)")
      rowErrors[row.id] = error.localizedDescription
      message = error.localizedDescription
    }
  }

  public func processReadings() async {
    guard !isProcessing, let folder else { return }
    isProcessing = true
    defer { isProcessing = false }

    let current = snapshots.filter {
      $0.url.pathExtension == Self.kind.fileExtension && $0.isCurrent && !claimed.contains($0.url)
    }
    var decoded: [ScaleReadingInboxRow] = []
    for snapshot in current {
      do {
        let text = try await files.read(snapshot.url)
        let reading = try JSONDecoder().decode(ScaleReading.self, from: Data(text.utf8))
        decoded.append(ScaleReadingInboxRow(snapshot: snapshot, reading: reading))
        rowErrors[snapshot.url] = nil
      } catch {
        Self.logger.error("Unable to read scale reading: \(error.localizedDescription, privacy: .public)")
        rowErrors[snapshot.url] = error.localizedDescription
      }
    }
    decoded.sort { $0.reading.takenAt < $1.reading.takenAt }

    let latestBodyMass: HealthBodyMass?
    do {
      latestBodyMass = try await healthClient.latestBodyMass()
    } catch {
      Self.logger.error("Unable to read latest body mass: \(error.localizedDescription, privacy: .public)")
      message = error.localizedDescription
      rows = []
      return
    }

    var comparisonBodyMassPounds = latestBodyMass?.pounds
    var samplesByDay: [Date: [HealthBodyMass]] = [:]
    var pendingDays: Set<Date> = []
    var failedDays: Set<Date> = []
    var pendingRows: [ScaleReadingInboxRow] = []
    for row in decoded {
      let day = ScaleAttribution.weighDay(of: row.reading.takenAt, calendar: calendar)
      if failedDays.contains(day) { continue }
      do {
        if samplesByDay[day] == nil {
          let (start, end) = weighDayBounds(for: row.reading.takenAt)
          samplesByDay[day] = try await healthClient.fitHappensBodyMassSamples(start, end)
        }
        let readingPounds = row.pounds
        let decision = ScaleAttribution.decide(
          readingPounds: readingPounds,
          latestBodyMassPounds: comparisonBodyMassPounds,
          dayHasSample: !(samplesByDay[day]?.isEmpty ?? true),
          dayHasPendingAsk: pendingDays.contains(day)
        )
        switch decision {
        case .write:
          do {
            try await healthClient.saveScaleReading(row.reading)
            comparisonBodyMassPounds = readingPounds
            try await files.claim(folder, row.id, Self.kind)
            forget(row.id)
            samplesByDay[day, default: []].append(HealthBodyMass(pounds: readingPounds, date: row.reading.takenAt))
          } catch {
            Self.logger.error("Unable to save scale reading: \(error.localizedDescription, privacy: .public)")
            rowErrors[row.id] = error.localizedDescription
            message = error.localizedDescription
            failedDays.insert(day)
          }
        case .discard:
          try await files.claim(folder, row.id, Self.kind)
          forget(row.id)
        case .ask:
          pendingDays.insert(day)
          pendingRows.append(row)
        case .wait:
          break
        }
      } catch {
        Self.logger.error("Unable to process scale reading: \(error.localizedDescription, privacy: .public)")
        rowErrors[row.id] = error.localizedDescription
        message = error.localizedDescription
        failedDays.insert(day)
      }
    }
    rows = pendingRows
    message = rowErrors.values.first
  }

  private func receive(_ values: [ChatInboxSnapshot]) {
    claimed.formIntersection(Set(values.map(\.url)))
    snapshots = values
    rows = rows.filter { row in values.contains(where: { $0.url == row.id }) }
  }

  private func forget(_ url: URL) {
    claimed.insert(url)
    rows.removeAll { $0.id == url }
    snapshots.removeAll { $0.url == url }
    rowErrors[url] = nil
  }

  private func weighDayBounds(for date: Date) -> (Date, Date) {
    let start = ScaleAttribution.weighDay(of: date, calendar: calendar)
    let end = calendar.date(byAdding: .day, value: 1, to: start)
      ?? start.addingTimeInterval(24 * 60 * 60)
    return (start, end)
  }
}
