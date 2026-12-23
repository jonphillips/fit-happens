import ChatAccessKit
import Dependencies
import FitHappensCore
import Foundation
import LLMHandoffKit
import Synchronization
import Testing

import FitHappensInboxKit

@MainActor
struct ScaleReadingsModelTests {
  private struct State: Sendable {
    var contents: [URL: String]
    var saves: [ScaleReading] = []
    var claims: [URL] = []
  }

  private final class Recorder: @unchecked Sendable {
    let state: Mutex<State>

    init(contents: [URL: String]) {
      state = Mutex(State(contents: contents))
    }
  }

  @Test(.timeLimit(.minutes(1)))
  func borderlineReadingHoldsLaterInBandReadingOnSameWeighDay() async throws {
    let readings = [
      reading(pounds: 184, at: "2026-11-19T06:40:00Z"),
      reading(pounds: 181, at: "2026-11-19T07:10:00Z"),
    ]

    try await withScaleReadings(readings, startingWeight: 180) { model, recorder in
      await waitUntil { model.rows.count == 1 }
      #expect(model.rows.map(\.reading.id) == [readings[0].id])
      #expect(recorder.state.withLock { $0.saves.isEmpty })
    }
  }

  @Test(.timeLimit(.minutes(1)))
  func yesSavesOldestAndClaimsLaterSameDayReadingWithoutSavingIt() async throws {
    let readings = [
      reading(pounds: 184, at: "2026-11-19T06:40:00Z"),
      reading(pounds: 181, at: "2026-11-19T07:10:00Z"),
    ]

    try await withScaleReadings(readings, startingWeight: 180) { model, recorder in
      await waitUntil { model.rows.count == 1 }
      await model.answer(model.rows[0], isJon: true)
      await waitUntil { recorder.state.withLock { $0.claims.count == 2 } }
      #expect(recorder.state.withLock { $0.saves.map(\.id) } == [readings[0].id])
      #expect(recorder.state.withLock { $0.claims } == readings.map { url(for: $0) })
      #expect(model.rows.isEmpty)
    }
  }

  @Test(.timeLimit(.minutes(1)))
  func noClaimsOldestAndSavesLaterSameDayReading() async throws {
    let readings = [
      reading(pounds: 184, at: "2026-11-19T06:40:00Z"),
      reading(pounds: 181, at: "2026-11-19T07:10:00Z"),
    ]

    try await withScaleReadings(readings, startingWeight: 180) { model, recorder in
      await waitUntil { model.rows.count == 1 }
      await model.answer(model.rows[0], isJon: false)
      await waitUntil { recorder.state.withLock { $0.claims.count == 2 } }
      #expect(recorder.state.withLock { $0.saves.map(\.id) } == [readings[1].id])
      #expect(recorder.state.withLock { $0.claims } == readings.map { url(for: $0) })
      #expect(model.rows.isEmpty)
    }
  }

  @Test(.timeLimit(.minutes(1)))
  func automaticSaveMovesComparisonBandForNextWeighDay() async throws {
    let readings = [
      reading(pounds: 180, at: "2026-11-19T07:00:00Z"),
      reading(pounds: 182.5, at: "2026-11-20T07:00:00Z"),
    ]

    try await withScaleReadings(readings, startingWeight: 178) { model, recorder in
      await waitUntil { recorder.state.withLock { $0.claims.count == 2 } }
      #expect(recorder.state.withLock { $0.saves.map(\.id) } == readings.map(\.id))
      #expect(model.rows.isEmpty)
    }
  }

  @Test(.timeLimit(.minutes(1)))
  func readingFarFromJonsWeightIsClaimedWithoutAskingOrSaving() async throws {
    let readings = [reading(pounds: 130, at: "2026-11-19T06:40:00Z")]

    try await withScaleReadings(readings, startingWeight: 180) { model, recorder in
      await waitUntil { recorder.state.withLock { $0.claims.count == 1 } }
      #expect(recorder.state.withLock { $0.saves.isEmpty })
      #expect(model.rows.isEmpty)
    }
  }

  private func withScaleReadings(
    _ readings: [ScaleReading],
    startingWeight: Double,
    operation: @MainActor (ScaleReadingsModel, Recorder) async -> Void
  ) async throws {
    let contents = try Dictionary(uniqueKeysWithValues: readings.map { reading in
      (url(for: reading), try String(decoding: JSONEncoder().encode(reading), as: UTF8.self))
    })
    let recorder = Recorder(contents: contents)
    let folder = ChatAccessFolder(containerURL: FileManager.default.temporaryDirectory, isDevelopment: false)
    let (snapshots, continuation) = AsyncStream.makeStream(of: [ChatInboxSnapshot].self)

    await withDependencies {
      $0.date = .constant(.distantPast)
      var calendar = Calendar(identifier: .gregorian)
      calendar.timeZone = TimeZone(secondsFromGMT: 0)!
      $0.calendar = calendar
      $0.chatAccessContainer = .init(resolveFolder: { folder }, resolveAndCreateInbox: { folder })
      $0.chatInboxFiles = .init(
        read: { url in
          guard let content = recorder.state.withLock({ $0.contents[url] }) else {
            throw CocoaError(.fileReadNoSuchFile)
          }
          return content
        },
        claim: { _, url, _ in recorder.state.withLock { $0.claims.append(url) } },
        maintain: { _, _, _ in }
      )
      $0.chatInboxWatcher = { _ in ChatInboxObservation(snapshots: snapshots, stop: {}) }
      var healthClient = HealthClient.test
      healthClient.latestBodyMass = { HealthBodyMass(pounds: startingWeight, date: .distantPast) }
      healthClient.fitHappensBodyMassSamples = { start, end in
        recorder.state.withLock { state in
          state.saves.compactMap { reading in
            guard reading.takenAt >= start, reading.takenAt < end else { return nil }
            return HealthBodyMass(pounds: reading.pounds, date: reading.takenAt)
          }
        }
      }
      healthClient.saveScaleReading = { reading in recorder.state.withLock { $0.saves.append(reading) } }
      $0.healthClient = healthClient
    } operation: {
      let model = ScaleReadingsModel()
      defer { continuation.finish() }
      await model.prepare()
      continuation.yield(readings.map { reading in
        let url = url(for: reading)
        return ChatInboxSnapshot(url: url, name: url.lastPathComponent, isCurrent: true)
      })
      await operation(model, recorder)
    }
  }

  private func waitUntil(_ condition: @MainActor () -> Bool) async {
    while !condition() { await Task.yield() }
  }

  private func reading(pounds: Double, at timestamp: String) -> ScaleReading {
    let date = ISO8601DateFormatter().date(from: timestamp)!
    let kilograms = Measurement(value: pounds, unit: UnitMass.pounds).converted(to: .kilograms).value
    return ScaleReading(
      id: UUID(), takenAt: date, kilograms: kilograms, resistanceOhms: 500, bodyFatPercent: 20
    )
  }

  private func url(for reading: ScaleReading) -> URL {
    URL(fileURLWithPath: "/inbox/\(reading.id.uuidString).fhreading")
  }
}
