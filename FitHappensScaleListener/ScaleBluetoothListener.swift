import ChatAccessKit
import CoreBluetooth
import Dependencies
import FitHappensCore
import Foundation
import LLMHandoffKit
import OSLog

private let scaleLogger = Logger(subsystem: "com.jonphillips.fithappens.scalelistener", category: "scale")

final class ScaleBluetoothListener: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate {
  @Dependency(\.date.now) private var now
  @Dependency(\.uuid) private var uuid

  private let central: CBCentralManager
  private var peripheral: CBPeripheral?
  private var notifyCharacteristic: CBCharacteristic?
  private var writeCharacteristic: CBCharacteristic?
  private var session: ScaleProtocolSession?
  private var writes: [Data] = []
  private var lastWeightKilograms = 70.0

  override init() {
    // CoreBluetooth serializes every delegate callback onto this main queue.
    central = CBCentralManager(delegate: nil, queue: .main)
    super.init()
    central.delegate = self
  }

  func centralManagerDidUpdateState(_ central: CBCentralManager) {
    guard central.state == .poweredOn else {
      scaleLogger.error("Bluetooth is unavailable: state \(central.state.rawValue, privacy: .public)")
      return
    }
    scan()
  }

  func centralManager(
    _ central: CBCentralManager,
    didDiscover peripheral: CBPeripheral,
    advertisementData: [String: Any],
    rssi RSSI: NSNumber
  ) {
    let name = peripheral.name ?? advertisementData[CBAdvertisementDataLocalNameKey] as? String
    guard name == "ES-CS20M" else { return }
    central.stopScan()
    self.peripheral = peripheral
    peripheral.delegate = self
    central.connect(peripheral)
  }

  func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
    scaleLogger.notice("Connected to ES-CS20M")
    peripheral.discoverServices([CBUUID(string: "1A10")])
  }

  func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
    logFailure("Connection failed", error: error)
    resetAndScan()
  }

  func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
    if error == nil || (error as? CBError)?.code == .peripheralDisconnected {
      scaleLogger.notice("Scale disconnected")
    } else {
      logFailure("Disconnected", error: error)
    }
    resetAndScan()
  }

  func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
    if let error { logFailure("Service discovery failed", error: error); return }
    guard let service = peripheral.services?.first(where: { $0.uuid == CBUUID(string: "1A10") }) else {
      scaleLogger.error("Scale service 1A10 was not found")
      central.cancelPeripheralConnection(peripheral)
      return
    }
    peripheral.discoverCharacteristics([CBUUID(string: "2A10"), CBUUID(string: "2A11")], for: service)
  }

  func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
    if let error { logFailure("Characteristic discovery failed", error: error); return }
    notifyCharacteristic = service.characteristics?.first { $0.uuid == CBUUID(string: "2A10") }
    writeCharacteristic = service.characteristics?.first { $0.uuid == CBUUID(string: "2A11") }
    guard let notifyCharacteristic, writeCharacteristic != nil else {
      scaleLogger.error("Scale notify or write characteristic was not found")
      central.cancelPeripheralConnection(peripheral)
      return
    }
    peripheral.setNotifyValue(true, for: notifyCharacteristic)
  }

  func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
    if let error { logFailure("Notification subscription failed", error: error); return }
    guard characteristic.isNotifying else {
      scaleLogger.error("Scale notifications were not enabled")
      central.cancelPeripheralConnection(peripheral)
      return
    }
  }

  func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
    if let error { logFailure("Scale notification failed", error: error); return }
    guard let value = characteristic.value else {
      scaleLogger.error("Scale sent an empty notification")
      return
    }
    if case .power(isOn: false, _) = ScaleProtocol.parseIncoming(value) {
      if session?.didFinishResult == false {
        scaleLogger.error("Scale powered off without a final result")
      }
      session = nil
      return
    }
    if case .power(isOn: true, _) = ScaleProtocol.parseIncoming(value), session == nil {
      let loadedProfile = Self.readProfile()
      session = ScaleProtocolSession(
        profile: loadedProfile ?? .fallback,
        lastWeightKilograms: lastWeightKilograms,
        isJonProfile: loadedProfile != nil
      )
    }
    guard var currentSession = session else { return }
    let response = currentSession.receive(value, now: now, timeZone: .current)
    session = currentSession
    if !response.writes.isEmpty {
      writes = response.writes
      writeNextFrame(to: peripheral)
    }
    if let weighIn = response.weighIn {
      lastWeightKilograms = weighIn.kilograms
      scaleLogger.notice("Scale result: \(weighIn.kilograms, privacy: .public) kg")
      stage(weighIn)
    }
  }

  func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
    if let error {
      logFailure("Scale frame write failed", error: error)
      writes = []
      return
    }
    writeNextFrame(to: peripheral)
  }

  private func writeNextFrame(to peripheral: CBPeripheral) {
    guard !writes.isEmpty else { return }
    let frame = writes.removeFirst()
    guard ScaleProtocol.allowedWrite(frame), let writeCharacteristic else {
      scaleLogger.error("Refused a frame outside the protocol allow-list")
      writes = []
      return
    }
    peripheral.writeValue(frame, for: writeCharacteristic, type: .withResponse)
  }

  private func scan() {
    guard central.state == .poweredOn, peripheral == nil else { return }
    central.scanForPeripherals(withServices: nil)
  }

  private func resetAndScan() {
    peripheral = nil
    notifyCharacteristic = nil
    writeCharacteristic = nil
    session = nil
    writes = []
    scan()
  }

  private func logFailure(_ message: String, error: Error?) {
    scaleLogger.error("\(message, privacy: .public): \(error?.localizedDescription ?? "unknown error", privacy: .public)")
  }

  private func stage(_ weighIn: ScaleWeighIn) {
    do {
      let folder = try ChatAccessHelperFolder.existing(
        containerIdentifier: "iCloud.com.jonphillips.fithappens", isDevelopment: false
      )
      let reading = ScaleReading(
        id: uuid(), takenAt: now, kilograms: weighIn.kilograms,
        resistanceOhms: weighIn.resistanceOhms,
        bodyFatPercent: weighIn.resistanceOhms > 0 && weighIn.bodyFatPercent > 0 ? weighIn.bodyFatPercent : nil
      )
      let encoder = JSONEncoder()
      encoder.outputFormatting = [.sortedKeys]
      let json = String(decoding: try encoder.encode(reading), as: UTF8.self)
      try HandoffInbox(root: folder.inboxURL, fileExtension: "fhreading").stage(json, slug: "reading", now: now)
      lastWeightKilograms = weighIn.kilograms
      scaleLogger.notice("Staged scale reading: \(weighIn.kilograms, privacy: .public) kg")
    } catch {
      logFailure("Could not stage scale reading", error: error)
    }
  }

  private static func readProfile() -> ScaleProfile? {
    struct ProfileFile: Decodable {
      var heightCentimeters: Double
      var birthDate: String
      var sex: ScaleSex
    }
    let url = FileManager.default.homeDirectoryForCurrentUser
      .appending(path: "Library/Application Support/FitHappensScaleListener/profile.json")
    do {
      let profile = try JSONDecoder().decode(ProfileFile.self, from: Data(contentsOf: url))
      let formatter = DateFormatter()
      formatter.locale = Locale(identifier: "en_US_POSIX")
      formatter.calendar = Calendar(identifier: .gregorian)
      formatter.timeZone = TimeZone(secondsFromGMT: 0)
      formatter.dateFormat = "yyyy-MM-dd"
      guard let birthDate = formatter.date(from: profile.birthDate),
        profile.heightCentimeters > 0,
        profile.heightCentimeters <= Double(UInt16.max) / 10
      else {
        scaleLogger.error("Profile is invalid; using the fallback profile")
        return nil
      }
      return ScaleProfile(heightCentimeters: profile.heightCentimeters, birthDate: birthDate, sex: profile.sex)
    } catch {
      scaleLogger.error("Profile unavailable; using fallback: \(error.localizedDescription, privacy: .public)")
      return nil
    }
  }
}
