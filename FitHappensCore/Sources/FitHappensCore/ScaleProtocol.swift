import Foundation

public enum ScaleSex: String, Codable, Equatable, Sendable {
  case male
  case female

  var protocolValue: UInt8 { self == .male ? 1 : 2 }
}

public struct ScaleProfile: Codable, Equatable, Sendable {
  public var heightCentimeters: Double
  public var birthDate: Date
  public var sex: ScaleSex

  public init(heightCentimeters: Double, birthDate: Date, sex: ScaleSex) {
    self.heightCentimeters = heightCentimeters
    self.birthDate = birthDate
    self.sex = sex
  }

  /// The protocol run's synthetic profile keeps the scale in guest mode and is never attributed to Jon.
  public static let fallback = Self(
    heightCentimeters: 170,
    birthDate: Date(timeIntervalSince1970: 315_532_800),
    sex: .male
  )
}

public struct ScaleReading: Codable, Equatable, Identifiable, Sendable {
  public var version: Int
  public var id: UUID
  public var takenAt: Date
  public var kilograms: Double
  public var resistanceOhms: UInt16
  public var bodyFatPercent: Double?
  public var pounds: Double {
    Measurement(value: kilograms, unit: UnitMass.kilograms).converted(to: .pounds).value
  }
  public var bodyFatFraction: Double? { bodyFatPercent.map { $0 / 100 } }

  public init(
    version: Int = 1,
    id: UUID,
    takenAt: Date,
    kilograms: Double,
    resistanceOhms: UInt16,
    bodyFatPercent: Double?
  ) {
    self.version = version
    self.id = id
    self.takenAt = takenAt
    self.kilograms = kilograms
    self.resistanceOhms = resistanceOhms
    self.bodyFatPercent = bodyFatPercent
  }

  private enum CodingKeys: String, CodingKey { case version, id, takenAt, kilograms, resistanceOhms, bodyFatPercent }

  public init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    version = try values.decode(Int.self, forKey: .version)
    id = try values.decode(UUID.self, forKey: .id)
    let timestamp = try values.decode(String.self, forKey: .takenAt)
    guard let date = ISO8601DateFormatter().date(from: timestamp) else {
      throw DecodingError.dataCorruptedError(
        forKey: .takenAt, in: values, debugDescription: "Invalid ISO 8601 timestamp"
      )
    }
    takenAt = date
    kilograms = try values.decode(Double.self, forKey: .kilograms)
    resistanceOhms = try values.decode(UInt16.self, forKey: .resistanceOhms)
    bodyFatPercent = try values.decodeIfPresent(Double.self, forKey: .bodyFatPercent)
    guard version == 1, kilograms.isFinite, kilograms > 0,
      bodyFatPercent.map({ $0.isFinite && $0 > 0 }) ?? true
    else {
      throw DecodingError.dataCorruptedError(
        forKey: .kilograms, in: values, debugDescription: "Invalid scale reading values"
      )
    }
  }

  public func encode(to encoder: Encoder) throws {
    var values = encoder.container(keyedBy: CodingKeys.self)
    try values.encode(version, forKey: .version)
    try values.encode(id, forKey: .id)
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withColonSeparatorInTime, .withTimeZone]
    formatter.timeZone = .current
    try values.encode(formatter.string(from: takenAt), forKey: .takenAt)
    try values.encode(kilograms, forKey: .kilograms)
    try values.encode(resistanceOhms, forKey: .resistanceOhms)
    try values.encodeIfPresent(bodyFatPercent, forKey: .bodyFatPercent)
  }
}

public struct ScaleWeighIn: Equatable, Sendable {
  public var kilograms: Double
  public var resistanceOhms: UInt16
  public var bodyFatPercent: Double

  public init(kilograms: Double, resistanceOhms: UInt16, bodyFatPercent: Double) {
    self.kilograms = kilograms
    self.resistanceOhms = resistanceOhms
    self.bodyFatPercent = bodyFatPercent
  }
}

public enum ScaleProtocol {
  public static func frames(
    forPowerOnFrame powerOn: Data,
    profile: ScaleProfile,
    lastWeightKilograms: Double,
    now: Date,
    timeZone: TimeZone
  ) -> [Data]? {
    guard let parsed = parse(powerOn), parsed.command == 0x11, parsed.payload.count == 10,
      parsed.payload[0] == 1,
      lastWeightKilograms.isFinite, lastWeightKilograms > 0,
      lastWeightKilograms * 100 <= Double(UInt32.max),
      profile.heightCentimeters.isFinite, profile.heightCentimeters > 0,
      profile.heightCentimeters * 10 <= Double(UInt16.max)
    else { return nil }

    let unit = parsed.payload[1]
    let offset = timeZone.secondsFromGMT(for: now)
    let sign: UInt8 = offset < 0 ? 1 : 0
    let hours = UInt8(min(abs(offset) / 3600, 23))
    let seconds = UInt64(max(0, now.timeIntervalSince1970))
    let birth = Calendar(identifier: .gregorian).dateComponents(
      in: .gmt, from: profile.birthDate
    )
    guard let year = birth.year, let month = birth.month, let day = birth.day
    else { return nil }
    let heightTenths = UInt16((profile.heightCentimeters * 10).rounded())
    let lastWeight = UInt32((lastWeightKilograms * 100).rounded())
    let clockPayload = [UInt8(1)] + bytes48(seconds) + [sign, hours]
    let profilePayload = [UInt8((profile.sex.protocolValue << 4) | 9)]
      + bytes16(UInt16(year)) + [UInt8(month), UInt8(day)]
      + bytes16(heightTenths) + bytes32(lastWeight) + [0xAA, 0xFF, 0x05]
    return [
      frame(command: 0x91, payload: [1]),
      frame(command: 0x97, payload: clockPayload),
      frame(command: 0x96, payload: profilePayload),
      frame(command: 0x90, payload: [unit, 0, 0, 0])
    ]
  }

  public static func allowedWrite(_ frame: Data) -> Bool {
    guard let parsed = parse(frame) else {
      return false
    }
    return switch (parsed.command, Array(parsed.payload)) {
    case (0x91, [1]): true
    case (0x97, let payload) where payload.count == 9 && payload[0] == 1 && payload[7] <= 1 && payload[8] <= 23: true
    case (0x96, let payload) where payload.count == 14 && (payload[0] >> 4 == 1 || payload[0] >> 4 == 2)
      && payload[0] & 0x0F == 9 && read16(payload, 5) > 0 && read32(payload, 7) > 0
      && payload[11] == 0xAA && payload[12] == 0xFF && payload[13] == 0x05: true
    case (0x90, let payload) where payload.count == 4 && (1...4).contains(payload[0])
      && payload[1] == 0 && payload[2] == 0 && payload[3] == 0: true
    default: false
    }
  }

  public static func parseIncoming(_ frame: Data) -> Incoming? {
    guard let parsed = parse(frame) else {
      return nil
    }
    let payload = Array(parsed.payload)
    switch parsed.command {
    case 0x11 where payload.count == 10 && payload[0] <= 1:
      return .power(isOn: payload[0] == 1, displayUnit: payload[1])
    case 0x14 where payload.count == 7:
      return .liveWeight
    case 0x18 where payload.count == 13:
      let weight = read32(payload, 3)
      return .result(
        status: payload[0], slot: payload[2], kilograms: Double(weight) / 100,
        resistanceOhms: read16(payload, 7), bodyFatPercent: Double(read16(payload, 11)) / 10
      )
    default:
      return nil
    }
  }

  public enum Incoming: Equatable, Sendable {
    case power(isOn: Bool, displayUnit: UInt8)
    case liveWeight
    case result(status: UInt8, slot: UInt8, kilograms: Double, resistanceOhms: UInt16, bodyFatPercent: Double)
  }

  private struct ParsedFrame {
    var command: UInt8
    var payload: Data
  }

  private static func parse(_ data: Data) -> ParsedFrame? {
    let bytes = Array(data)
    guard bytes.count >= 6, bytes[0] == 0x55, bytes[1] == 0xAA else {
      return nil
    }
    let length = Int(read16(bytes, 3))
    guard bytes.count == length + 6,
      UInt8(bytes.dropLast().reduce(0) { ($0 + Int($1)) & 0xFF }) == bytes.last
    else { return nil }
    return ParsedFrame(command: bytes[2], payload: Data(bytes[5..<(5 + length)]))
  }

  private static func frame(command: UInt8, payload: [UInt8]) -> Data {
    let length = UInt16(payload.count)
    var bytes: [UInt8] = [0x55, 0xAA, command] + bytes16(length) + payload
    bytes.append(UInt8(bytes.reduce(0) { ($0 + Int($1)) & 0xFF }))
    return Data(bytes)
  }

  private static func bytes16(_ value: UInt16) -> [UInt8] { [UInt8(value >> 8), UInt8(value & 0xFF)] }
  private static func bytes32(_ value: UInt32) -> [UInt8] {
    [UInt8(value >> 24), UInt8((value >> 16) & 0xFF), UInt8((value >> 8) & 0xFF), UInt8(value & 0xFF)]
  }
  private static func bytes48(_ value: UInt64) -> [UInt8] {
    (0..<6).reversed().map { UInt8((value >> ($0 * 8)) & 0xFF) }
  }
  private static func read16(_ bytes: [UInt8], _ offset: Int) -> UInt16 {
    UInt16(bytes[offset]) << 8 | UInt16(bytes[offset + 1])
  }
  private static func read32(_ bytes: [UInt8], _ offset: Int) -> UInt32 {
    UInt32(bytes[offset]) << 24 | UInt32(bytes[offset + 1]) << 16
      | UInt32(bytes[offset + 2]) << 8 | UInt32(bytes[offset + 3])
  }
}

public struct ScaleProtocolSession: Sendable {
  public var profile: ScaleProfile
  public var lastWeightKilograms: Double
  public var isJonProfile: Bool
  public private(set) var didSendHandshake = false
  public private(set) var didFinishResult = false

  public init(profile: ScaleProfile, lastWeightKilograms: Double, isJonProfile: Bool) {
    self.profile = profile
    self.lastWeightKilograms = lastWeightKilograms
    self.isJonProfile = isJonProfile
  }

  public mutating func receive(
    _ frame: Data,
    now: Date,
    timeZone: TimeZone
  ) -> (writes: [Data], weighIn: ScaleWeighIn?) {
    guard let incoming = ScaleProtocol.parseIncoming(frame) else {
      return ([], nil)
    }
    switch incoming {
    case let .power(isOn, _):
      if !isOn {
        didSendHandshake = false
        didFinishResult = false
        return ([], nil)
      }
      guard !didSendHandshake,
        let writes = ScaleProtocol.frames(
          forPowerOnFrame: frame, profile: profile, lastWeightKilograms: lastWeightKilograms,
          now: now, timeZone: timeZone
        )
      else { return ([], nil) }
      didSendHandshake = true
      return (writes.filter(ScaleProtocol.allowedWrite), nil)
    case .liveWeight:
      return ([], nil)
    case let .result(status, slot, kilograms, resistance, bodyFat):
      guard didSendHandshake, !didFinishResult, status & 0x0F == 1, slot == 9, kilograms > 0 else {
        return ([], nil)
      }
      didFinishResult = true
      lastWeightKilograms = kilograms
      return ([], ScaleWeighIn(
        kilograms: kilograms,
        resistanceOhms: resistance,
        bodyFatPercent: isJonProfile && resistance > 0 && bodyFat > 0 ? bodyFat : 0
      ))
    }
  }
}

public enum ScaleAttributionDecision: Equatable, Sendable {
  case write
  case ask
  case discard
  case wait
}

public enum ScaleAttribution {
  // The brief starts with ±3 lb automatic and ±8 lb ask bands (ADR-0005 D4).
  public static let automaticBandPounds = 3.0
  public static let askBandPounds = 8.0

  public static func weighDay(of date: Date, calendar: Calendar) -> Date {
    let day = calendar.startOfDay(for: date)
    let boundary = calendar.date(bySettingHour: 4, minute: 0, second: 0, of: day) ?? day
    if date >= boundary {
      return boundary
    }
    let previousDay = calendar.date(byAdding: .day, value: -1, to: day) ?? day
    return calendar.date(bySettingHour: 4, minute: 0, second: 0, of: previousDay) ?? previousDay
  }

  public static func decide(
    readingPounds: Double,
    latestBodyMassPounds: Double?,
    dayHasSample: Bool,
    dayHasPendingAsk: Bool
  ) -> ScaleAttributionDecision {
    if dayHasSample {
      return .discard
    }
    if dayHasPendingAsk {
      return .wait
    }
    guard let latestBodyMassPounds else {
      return .ask
    }
    let difference = abs(readingPounds - latestBodyMassPounds)
    if difference <= automaticBandPounds {
      return .write
    }
    if difference <= askBandPounds {
      return .ask
    }
    return .discard
  }
}
