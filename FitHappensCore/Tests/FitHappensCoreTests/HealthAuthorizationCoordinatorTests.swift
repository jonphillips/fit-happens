import FitHappensCore
import Foundation
import Testing

@Suite
struct HealthAuthorizationCoordinatorTests {
  @Test
  func answersUnnecessaryWithoutRequesting() async throws {
    let requests = CallCounter()
    let coordinator = HealthAuthorizationCoordinator(
      requestStatus: { .unnecessary },
      requestAuthorization: { await requests.increment() }
    )

    #expect(try await coordinator.requestReadAccess() == .ready)
    #expect(await requests.value == 0)
  }

  @Test
  func remainsNeedsRequestWhenStatusDoesNotChange() async throws {
    let statusChecks = CallCounter()
    let requests = CallCounter()
    let coordinator = HealthAuthorizationCoordinator(
      requestStatus: {
        await statusChecks.increment()
        return .shouldRequest
      },
      requestAuthorization: { await requests.increment() }
    )

    #expect(try await coordinator.requestReadAccess() == .needsRequest)
    #expect(await statusChecks.value == 2)
    #expect(await requests.value == 1)
  }

  @Test
  func repeatsRequestOnEachActivationUntilAnswered() async throws {
    let statusChecks = CallCounter()
    let requests = CallCounter()
    let coordinator = HealthAuthorizationCoordinator(
      requestStatus: {
        await statusChecks.increment()
        return .shouldRequest
      },
      requestAuthorization: { await requests.increment() }
    )

    #expect(try await coordinator.requestReadAccess() == .needsRequest)
    #expect(try await coordinator.requestReadAccess() == .needsRequest)
    #expect(await statusChecks.value == 4)
    #expect(await requests.value == 2)
  }

  @Test
  func propagatesCancellationFromRequest() async {
    let coordinator = HealthAuthorizationCoordinator(
      requestStatus: { .shouldRequest },
      requestAuthorization: { throw CancellationError() }
    )

    do {
      _ = try await coordinator.requestReadAccess()
      Issue.record("Expected CancellationError")
    } catch is CancellationError {
      // Expected.
    } catch {
      Issue.record("Expected CancellationError, received \(error)")
    }
  }

  @Test
  func reportsRequestFailureWithItsDescription() async throws {
    let coordinator = HealthAuthorizationCoordinator(
      requestStatus: { .shouldRequest },
      requestAuthorization: { throw TestFailure.denied }
    )

    #expect(try await coordinator.requestReadAccess() == .failed("The request failed."))
  }

  @Test
  func overlappingCallsShareOneRequest() async throws {
    let gate = RequestGate()
    let statusChecks = StatusSequence()
    let coordinator = HealthAuthorizationCoordinator(
      requestStatus: { await statusChecks.next() },
      requestAuthorization: { _ = await gate.holdRequest() }
    )

    let first = Task { try await coordinator.requestReadAccess() }
    await gate.waitForRequestCount(1)
    let second = Task { try await coordinator.requestReadAccess() }
    await Task.yield()
    await gate.releaseRequest(1)
    #expect(try await first.value == .ready)
    #expect(try await second.value == .ready)
    #expect(await gate.requestCount == 1)
    #expect(await statusChecks.value == 2)
  }

  @Test
  func connectStartsANewRequestAndDiscardsTheStaleAnswer() async throws {
    let gate = RequestGate()
    let statusChecks = OrderedStatusSequence()
    let coordinator = HealthAuthorizationCoordinator(
      requestStatus: { await statusChecks.next() },
      requestAuthorization: { _ = await gate.holdRequest() }
    )

    let first = Task { try await coordinator.requestReadAccess() }
    await gate.waitForRequestCount(1)
    let second = Task { try await coordinator.requestReadAccess(triggeredBy: .connectButton) }
    await gate.waitForRequestCount(2)

    await gate.releaseRequest(2)
    #expect(try await second.value == .ready)
    await gate.releaseRequest(1)
    #expect(try await first.value == .ready)
    #expect(await gate.requestCount == 2)
  }

  @Test
  func staleRequestThrowReturnsTheNewerAnswer() async throws {
    let gate = RequestGate()
    let statusChecks = OrderedStatusSequence()
    let coordinator = HealthAuthorizationCoordinator(
      requestStatus: { await statusChecks.next() },
      requestAuthorization: {
        if await gate.holdRequest() == 1 {
          throw CancellationError()
        }
      }
    )

    let first = Task { try await coordinator.requestReadAccess() }
    await gate.waitForRequestCount(1)
    let second = Task { try await coordinator.requestReadAccess(triggeredBy: .connectButton) }
    await gate.waitForRequestCount(2)

    await gate.releaseRequest(2)
    #expect(try await second.value == .ready)
    await gate.releaseRequest(1)
    #expect(try await first.value == .ready)
  }
}

private actor CallCounter {
  private(set) var value = 0

  func increment() {
    value += 1
  }
}

private actor StatusSequence {
  private(set) var value = 0

  func next() -> HealthAuthorizationRequestStatus {
    value += 1
    return value == 1 ? .shouldRequest : .unnecessary
  }
}

private actor OrderedStatusSequence {
  private var index = 0

  func next() -> HealthAuthorizationRequestStatus {
    index += 1
    return switch index {
    case 1, 2, 4: .shouldRequest
    case 3: .unnecessary
    default: .unknown
    }
  }
}

private actor RequestGate {
  private(set) var requestCount = 0
  private var startWaiters: [(Int, CheckedContinuation<Void, Never>)] = []
  private var releaseWaiters: [Int: CheckedContinuation<Void, Never>] = [:]

  func holdRequest() async -> Int {
    requestCount += 1
    let count = requestCount
    let ready = startWaiters.filter { $0.0 <= count }
    startWaiters.removeAll { $0.0 <= count }
    ready.forEach { $0.1.resume() }
    await withCheckedContinuation { releaseWaiters[count] = $0 }
    return count
  }

  func waitForRequestCount(_ count: Int) async {
    guard requestCount < count else {
      return
    }
    await withCheckedContinuation { startWaiters.append((count, $0)) }
  }

  func releaseRequest(_ count: Int) {
    releaseWaiters.removeValue(forKey: count)?.resume()
  }
}

private enum TestFailure: Error, LocalizedError {
  case denied

  var errorDescription: String? { "The request failed." }
}
