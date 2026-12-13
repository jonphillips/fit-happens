import ServiceManagement
import SwiftUI
import OSLog

private let serviceLogger = Logger(subsystem: "com.jonphillips.fithappens.scalelistener", category: "service")

@main
struct FitHappensScaleListenerApp: App {
  private let listener: ScaleBluetoothListener?

  init() {
    if CommandLine.arguments.contains("--listen") {
      listener = ScaleBluetoothListener()
    } else {
      listener = nil
      Task { await Self.runCommand() }
    }
  }

  var body: some Scene {
    Settings { EmptyView() }
  }

  private static func runCommand() async {
    let service = SMAppService.agent(plistName: "FitHappensScaleListener.plist")
    do {
      if CommandLine.arguments.contains("--unregister") {
        try await service.unregister()
      } else if CommandLine.arguments.count == 1 {
        if service.status != .enabled { try service.register() }
        if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
      } else {
        let message = "Usage: Fit Happens Scale Listener [--listen|--unregister]"
        serviceLogger.error("\(message, privacy: .public)")
        print(message)
        exit(EXIT_FAILURE)
      }
      reportStatus(service.status)
      exit(EXIT_SUCCESS)
    } catch {
      let message = "Could not update login item: \(error.localizedDescription)"
      serviceLogger.error("\(message, privacy: .public)")
      print(message)
      exit(EXIT_FAILURE)
    }
  }

  private static func reportStatus(_ status: SMAppService.Status) {
    let statusName: String
    switch status {
    case .notRegistered: statusName = "notRegistered"
    case .enabled: statusName = "enabled"
    case .requiresApproval: statusName = "requiresApproval"
    case .notFound: statusName = "notFound"
    @unknown default: statusName = "unknown"
    }
    let message = "Scale listener agent status: \(statusName)"
    serviceLogger.notice("\(message, privacy: .public)")
    print(message)
  }
}
