import ServiceManagement
import XCTest

@testable import ServerLoginItem

/// The server's login item as the app's launch sets it up (S308): each of
/// its states, on a stand-in for ServiceManagement.
final class ServerLoginItemTests: XCTestCase {
  /// A login item in [status], which counts its registrations and refuses
  /// them with [refusal] when given one.
  final class StandIn: LoginItemService {
    var status: SMAppService.Status
    var registrations = 0
    var removals = 0
    let refusal: Error?

    init(_ status: SMAppService.Status, refusal: Error? = nil) {
      self.status = status
      self.refusal = refusal
    }

    func register() throws {
      registrations += 1
      if let refusal { throw refusal }
      status = .enabled
    }

    func unregister() throws {
      removals += 1
      status = .notRegistered
    }
  }

  struct Refusal: LocalizedError {
    var errorDescription: String? { "Operation not permitted" }
  }

  func test_givenAServerNeverRegistered_whenTheAppLaunches_thenItRegistersItOnce() {
    let item = StandIn(.notRegistered)

    let outcome = ServerLoginItem.setUp(item)

    XCTAssertEqual(outcome, .registered)
    XCTAssertEqual(item.registrations, 1)
  }

  func test_givenAServerNeverRegisteredThatMacOSReportsNotFound_whenTheAppLaunches_thenItRegistersItOnce() {
    let item = StandIn(.notFound)

    let outcome = ServerLoginItem.setUp(item)

    XCTAssertEqual(outcome, .registered)
    XCTAssertEqual(item.registrations, 1)
  }

  func test_givenAServerOnWithNoJobInLaunchd_whenTheAppAsksForItAnew_thenItIsTakenOutAndRegisteredOnce() {
    let item = StandIn(.enabled)

    let outcome = ServerLoginItem.setUp(item, anew: true)

    XCTAssertEqual(outcome, .registered)
    XCTAssertEqual(item.removals, 1)
    XCTAssertEqual(item.registrations, 1)
  }

  func test_givenAServerYouSwitchedOff_whenTheAppAsksForItAnew_thenItStaysOff() {
    let item = StandIn(.requiresApproval)

    let outcome = ServerLoginItem.setUp(item, anew: true)

    XCTAssertEqual(outcome, .switchedOff)
    XCTAssertEqual(item.removals, 0)
    XCTAssertEqual(item.registrations, 0)
  }

  func test_givenAStatusThisAppDoesNotKnow_whenTheAppLaunches_thenItLeavesItAsItIs() {
    let item = StandIn(SMAppService.Status(rawValue: 99)!)

    let outcome = ServerLoginItem.setUp(item)

    XCTAssertEqual(outcome, .unknown(99))
    XCTAssertEqual(item.registrations, 0)
  }

  func test_givenAServerOn_whenTheAppLaunches_thenItRegistersNothing() {
    let item = StandIn(.enabled)

    let outcome = ServerLoginItem.setUp(item)

    XCTAssertEqual(outcome, .on)
    XCTAssertEqual(item.registrations, 0)
  }

  func test_givenAServerYouSwitchedOffInLoginItems_whenTheAppLaunches_thenItStaysOff() {
    let item = StandIn(.requiresApproval)

    let outcome = ServerLoginItem.setUp(item)

    XCTAssertEqual(outcome, .switchedOff)
    XCTAssertEqual(item.registrations, 0)
  }

  func test_givenAServerNeverRegisteredThatMacOSRefuses_whenTheAppLaunches_thenItSaysWhy() {
    let item = StandIn(.notRegistered, refusal: Refusal())

    let outcome = ServerLoginItem.setUp(item)

    XCTAssertEqual(outcome, .failed("Operation not permitted"))
  }

  func test_givenAnAppThatCarriesNoServer_whenItLaunches_thenItRegistersNothing() {
    let app = Bundle(for: ServerLoginItemTests.self)

    let outcome = ServerLoginItem.atLaunch(app)

    XCTAssertEqual(outcome, .notCarried)
  }
}
