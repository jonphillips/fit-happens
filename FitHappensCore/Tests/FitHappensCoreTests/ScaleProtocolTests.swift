import FitHappensCore
import Foundation
import Testing

@Suite struct ScaleProtocolTests {
  private let timeZone = TimeZone(identifier: "America/New_York")!
  private let powerOn = Self.bytes("55 aa 11 00 0a 01 02 01 00 00 00 00 00 00 00 1e")
  private let powerOff = Self.bytes("55 aa 11 00 0a 00 02 01 00 00 00 00 00 00 00 1d")

  @Test func handshakeSendsFourAllowedFramesOncePerPowerOn() throws {
    let now = try #require(ISO8601DateFormatter().date(from: "2026-12-11T12:00:00Z"))
    var session = ScaleProtocolSession(profile: .fallback, lastWeightKilograms: 70, isJonProfile: false)

    let first = session.receive(powerOn, now: now, timeZone: timeZone)
    #expect(first.writes.count == 4)
    #expect(first.writes.allSatisfy(ScaleProtocol.allowedWrite))
    #expect(first.writes[0] == frame(0x91, [1]))
    let seconds = UInt64(now.timeIntervalSince1970)
    let clockBytes = (0..<6).reversed().map { UInt8((seconds >> ($0 * 8)) & 0xFF) }
    #expect(first.writes[1] == frame(0x97, [1] + clockBytes + [1, 5]))
    #expect(first.writes[2] == frame(
      0x96, [0x19, 0x07, 0xBC, 1, 1, 6, 0xA4, 0, 0, 0x1B, 0x58, 0xAA, 0xFF, 5]
    ))
    #expect(first.writes[3] == frame(0x90, [2, 0, 0, 0]))
    #expect(session.receive(powerOn, now: now, timeZone: timeZone).writes.isEmpty)
    for reply in [frame(0x17, [1, 1]), frame(0x16, [9]), frame(0x10, [1])] {
      #expect(session.receive(reply, now: now, timeZone: timeZone).writes.isEmpty)
    }
    #expect(session.receive(frame(0x14, [0, 0, 0, 0x0E, 0x33, 0, 0]), now: now, timeZone: timeZone).weighIn == nil)

    _ = session.receive(powerOff, now: now, timeZone: timeZone)
    #expect(session.receive(powerOn, now: now, timeZone: timeZone).writes.count == 4)
  }

  @Test func resultFinishesOnceAndIgnoresBadSlotOrNonFinalStatus() throws {
    let now = try #require(ISO8601DateFormatter().date(from: "2026-12-11T12:00:00Z"))
    var session = ScaleProtocolSession(profile: .fallback, lastWeightKilograms: 70, isJonProfile: false)
    _ = session.receive(powerOn, now: now, timeZone: timeZone)
    let final = frame(0x18, [1, 1, 9, 0, 0, 0x0E, 0x01, 0, 0, 0, 0x7C, 0, 0xBA])
    let nonFinal = frame(0x18, [0, 1, 9, 0, 0, 0x0E, 0x01, 0, 0, 0, 0x7C, 0, 0xBA])
    let wrongSlot = frame(0x18, [1, 1, 0, 0, 0, 0x0E, 0x01, 0, 0, 0, 0x7C, 0, 0xBA])
    #expect(session.receive(nonFinal, now: now, timeZone: timeZone).weighIn == nil)
    #expect(session.receive(wrongSlot, now: now, timeZone: timeZone).weighIn == nil)
    #expect(session.receive(final, now: now, timeZone: timeZone).weighIn == ScaleWeighIn(
      kilograms: 35.85, resistanceOhms: 0, bodyFatPercent: 0
    ))
    #expect(session.receive(final, now: now, timeZone: timeZone).weighIn == nil)
  }

  @Test func onlyTheFourExactWriteShapesAreAllowed() {
    let allowed = [
      frame(0x91, [1]), frame(0x97, [1, 0, 0, 0, 0, 0, 0, 0, 0]),
      frame(0x96, [0x19, 0x07, 0xBC, 1, 1, 6, 0xA4, 0, 0, 0x1B, 0x58, 0xAA, 0xFF, 5]),
      frame(0x90, [2, 0, 0, 0])
    ]
    #expect(allowed.allSatisfy(ScaleProtocol.allowedWrite))
    #expect(!ScaleProtocol.allowedWrite(frame(0x90, [2, 0, 1, 0])))
    #expect(!ScaleProtocol.allowedWrite(frame(0x96, [0x19, 0x07, 0xBC, 1, 1, 6, 0xA4, 0, 0, 0x1B, 0x58, 0xAA, 0, 5])))
    #expect(!ScaleProtocol.allowedWrite(frame(0x91, [0])))
    #expect(!ScaleProtocol.allowedWrite(frame(0x92, [1])))
    var badChecksum = allowed[0]
    badChecksum[badChecksum.index(before: badChecksum.endIndex)] ^= 1
    #expect(!ScaleProtocol.allowedWrite(badChecksum))
  }

  @Test func bodyFatRequiresJonProfileAndPositiveResistanceAndResult() throws {
    let now = try #require(ISO8601DateFormatter().date(from: "2026-12-11T12:00:00Z"))
    let powered = frame(0x18, [1, 1, 9, 0, 0, 0x0E, 0x01, 0x01, 0x2C, 0, 0, 0, 0xD6])
    var jonSession = ScaleProtocolSession(profile: .fallback, lastWeightKilograms: 70, isJonProfile: true)
    _ = jonSession.receive(powerOn, now: now, timeZone: timeZone)
    #expect(jonSession.receive(powered, now: now, timeZone: timeZone).weighIn?.bodyFatPercent == 21.4)

    var fallback = ScaleProtocolSession(profile: .fallback, lastWeightKilograms: 70, isJonProfile: false)
    _ = fallback.receive(powerOn, now: now, timeZone: timeZone)
    #expect(fallback.receive(powered, now: now, timeZone: timeZone).weighIn?.bodyFatPercent == 0)

    let noResistance = frame(0x18, [1, 1, 9, 0, 0, 0x0E, 0x01, 0, 0, 0, 0, 0, 0xD6])
    var sockSession = ScaleProtocolSession(profile: .fallback, lastWeightKilograms: 70, isJonProfile: true)
    _ = sockSession.receive(powerOn, now: now, timeZone: timeZone)
    #expect(sockSession.receive(noResistance, now: now, timeZone: timeZone).weighIn?.bodyFatPercent == 0)

    let noBodyFat = frame(0x18, [1, 1, 9, 0, 0, 0x0E, 0x01, 1, 0x2C, 0, 0, 0, 0])
    var noFatSession = ScaleProtocolSession(profile: .fallback, lastWeightKilograms: 70, isJonProfile: true)
    _ = noFatSession.receive(powerOn, now: now, timeZone: timeZone)
    #expect(noFatSession.receive(noBodyFat, now: now, timeZone: timeZone).weighIn?.bodyFatPercent == 0)
  }

  @Test func scaleReadingRoundTripsWithOffsetTimestampAndOptionalBodyFat() throws {
    let takenAt = try #require(ISO8601DateFormatter().date(from: "2026-12-11T06:42:00-05:00"))
    let reading = ScaleReading(
      id: UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")!, takenAt: takenAt,
      kilograms: 83.19, resistanceOhms: 512, bodyFatPercent: 21.4
    )
    let data = try JSONEncoder().encode(reading)
    let json = String(decoding: data, as: UTF8.self)
    #expect(json.contains("takenAt"))
    #expect(json.contains("-05:00"))
    #expect(try JSONDecoder().decode(ScaleReading.self, from: data) == reading)
    #expect(abs(reading.pounds - 183.4) < 0.1)
    #expect(abs((reading.bodyFatFraction ?? 0) - 0.214) < 0.001)

    let withoutFat = ScaleReading(
      id: reading.id, takenAt: takenAt, kilograms: 83.19, resistanceOhms: 0, bodyFatPercent: nil
    )
    let noFatJSON = String(decoding: try JSONEncoder().encode(withoutFat), as: UTF8.self)
    #expect(!noFatJSON.contains("bodyFatPercent"))
    #expect(withoutFat.bodyFatFraction == nil)
  }

  private func frame(_ command: UInt8, _ payload: [UInt8]) -> Data {
    var bytes: [UInt8] = [0x55, 0xAA, command, 0, UInt8(payload.count)] + payload
    bytes.append(UInt8(bytes.reduce(0) { ($0 + Int($1)) & 0xFF }))
    return Data(bytes)
  }

  private static func bytes(_ string: String) -> Data {
    Data(string.split(separator: " ").compactMap { UInt8($0, radix: 16) })
  }
}

@Suite struct ScaleAttributionTests {
  private var calendar: Calendar {
    var value = Calendar(identifier: .gregorian)
    value.timeZone = TimeZone(identifier: "America/New_York")!
    return value
  }

  @Test func weighDayUsesFourAmBoundaryAcrossDst() throws {
    let before = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 8, hour: 3, minute: 59)))
    let boundary = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 8, hour: 4)))
    let beforeDay = calendar.dateComponents([.day], from: ScaleAttribution.weighDay(of: before, calendar: calendar)).day
    let boundaryWeighDay = ScaleAttribution.weighDay(of: boundary, calendar: calendar)
    let boundaryDay = calendar.dateComponents([.day], from: boundaryWeighDay).day
    #expect(beforeDay == 7)
    #expect(boundaryDay == 8)
  }

  @Test func attributionFollowsPriorityAndInclusiveBands() {
    #expect(decide(180, latest: nil, sample: true) == .discard)
    #expect(decide(180, latest: 180, pending: true) == .wait)
    #expect(decide(180, latest: nil) == .ask)
    #expect(decide(183, latest: 180) == .write)
    #expect(decide(188, latest: 180) == .ask)
    #expect(decide(188.01, latest: 180) == .discard)
    #expect(decide(177, latest: 180) == .write)
    #expect(decide(172, latest: 180) == .ask)
    #expect(decide(171.99, latest: 180) == .discard)
  }

  @Test func earlierAskHoldsLaterReadingAndAnswerReleasesIt() {
    #expect(decide(188, latest: 180) == .ask)
    #expect(decide(181, latest: 180, pending: true) == .wait)
    #expect(decide(181, latest: 180, sample: true) == .discard)
    #expect(decide(181, latest: 180) == .write)
    #expect(decide(188, latest: 180) == .ask)
  }

  private func decide(
    _ readingPounds: Double,
    latest: Double?,
    sample: Bool = false,
    pending: Bool = false
  ) -> ScaleAttributionDecision {
    ScaleAttribution.decide(
      readingPounds: readingPounds,
      latestBodyMassPounds: latest,
      dayHasSample: sample,
      dayHasPendingAsk: pending
    )
  }
}
