import SwiftUI

@main
struct FitHappensScaleListenerApp: App {
  private let listener: ScaleBluetoothListener

  init() {
    listener = ScaleBluetoothListener()
  }

  var body: some Scene {
    Settings { EmptyView() }
  }
}
