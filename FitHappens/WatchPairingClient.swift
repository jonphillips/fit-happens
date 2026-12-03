import Dependencies
import WatchConnectivity

struct WatchPairingClient: Sendable {
  var isPaired: @Sendable () async -> Bool
}

private enum WatchPairingClientKey: TestDependencyKey {
  static var testValue: WatchPairingClient {
    WatchPairingClient(isPaired: { false })
  }

  static var previewValue: WatchPairingClient {
    WatchPairingClient(isPaired: { true })
  }
}

extension WatchPairingClientKey: DependencyKey {
  static var liveValue: WatchPairingClient {
    let pairing = LiveWatchPairing()
    return WatchPairingClient(isPaired: { await pairing.isPaired() })
  }
}

extension DependencyValues {
  var watchPairingClient: WatchPairingClient {
    get { self[WatchPairingClientKey.self] }
    set { self[WatchPairingClientKey.self] = newValue }
  }
}

private actor LiveWatchPairing {
  private let session = WCSession.default
  private var delegate: WatchConnectivityDelegate?
  private var activationWaiters: [CheckedContinuation<Bool, Never>] = []
  private var isActivating = false

  func isPaired() async -> Bool {
    guard WCSession.isSupported() else {
      return false
    }
    if session.activationState == .activated {
      return session.isPaired
    }
    return await withCheckedContinuation { continuation in
      activationWaiters.append(continuation)
      guard !isActivating else {
        return
      }
      isActivating = true
      let delegate = WatchConnectivityDelegate(pairing: self)
      self.delegate = delegate
      session.delegate = delegate
      session.activate()
    }
  }

  func activationDidComplete(isActivated: Bool) {
    isActivating = false
    let paired = isActivated && session.isPaired
    let waiters = activationWaiters
    activationWaiters = []
    for waiter in waiters {
      waiter.resume(returning: paired)
    }
  }

  func activateAfterDeactivation() {
    isActivating = true
    session.activate()
  }
}

private final class WatchConnectivityDelegate: NSObject, WCSessionDelegate {
  private let pairing: LiveWatchPairing

  init(pairing: LiveWatchPairing) {
    self.pairing = pairing
  }

  func session(
    _ session: WCSession,
    activationDidCompleteWith activationState: WCSessionActivationState,
    error: Error?
  ) {
    let isActivated = error == nil && activationState == .activated
    let pairing = pairing
    Task {
      await pairing.activationDidComplete(isActivated: isActivated)
    }
  }

  func sessionDidBecomeInactive(_ session: WCSession) {}

  func sessionDidDeactivate(_ session: WCSession) {
    let pairing = pairing
    Task {
      await pairing.activateAfterDeactivation()
    }
  }
}
