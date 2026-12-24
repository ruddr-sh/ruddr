import XCTest

@testable import NextVersion

/// What Reopen shows of a version Sparkle brings (A409; platform.md, *How
/// people get it*: "Each downloads by itself, then Reopen turns gold"): from
/// when it's down and checked, until it's in or can't go in.
@MainActor
final class ReopeningTests: XCTestCase {
  private let next = WaitingVersion(number: "2480", version: "1.1.0", brings: "{}")

  /// What Reopen heard, in order.
  private var heard: [WaitingVersion?] = []
  private var opened = 0
  private var stayed = 0
  private lazy var reopening = Reopening { [unowned self] in heard.append($0) }

  private func ready() { reopening.ready(next) { self.opened += 1 } }
  private func click() { reopening.click { self.stayed += 1 } }

  func test_givenNoVersionFound_whenSparkleEndsItsLook_thenReopenHearsNothing() {
    reopening.ended()

    XCTAssertEqual(heard, [])
  }

  func test_givenAVersionThatWaits_whenYouHaveNotClicked_thenReopenHearsItAndItStaysShut() {
    ready()

    XCTAssertEqual(heard, [next])
    XCTAssertEqual(opened, 0)
  }

  func test_givenAVersionThatWaits_whenYouClickReopen_thenItOpensOnce() {
    ready()

    click()

    XCTAssertEqual(opened, 1)
    XCTAssertEqual(stayed, 0)
  }

  func test_givenAVersionYouClickedForThatMacOSAskedAPasswordFor_whenItsReadyAgain_thenItOpensWithNoSecondClick() {
    ready()
    click()

    ready()

    XCTAssertEqual(opened, 2)
    XCTAssertEqual(heard, [next])
  }

  func test_givenAVersionYouClickedFor_whenItCannotGoIn_thenItWaitsNoMoreAndThisOneStays() {
    ready()
    click()

    reopening.ended()

    XCTAssertEqual(heard, [next, nil])
    XCTAssertEqual(stayed, 1)
  }

  func test_givenAVersionThatWaits_whenSparkleGivesItUp_thenItWaitsNoMore() {
    ready()

    reopening.ended()

    XCTAssertEqual(heard, [next, nil])
  }

  func test_givenAVersionThatCouldNotGoIn_whenTheNextLookBringsItAgain_thenReopenHearsItAgain() {
    ready()
    click()
    reopening.ended()

    ready()

    XCTAssertEqual(heard, [next, nil, next])
    XCTAssertEqual(opened, 1)
  }

  func test_givenNoVersionThatWaits_whenReopenIsClicked_thenThisOneStays() {
    click()

    XCTAssertEqual(stayed, 1)
  }
}
