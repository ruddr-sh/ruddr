import Foundation
import XCTest

@testable import PushNote

/// notes.json: notes the app's own PushNote sealed, as the server seals
/// one, to a key made for the fixture alone, never the owner's
/// (test/phone/push_note_ios_test.dart holds it to the app).
private struct Fixture: Decodable {
  struct Sealed: Decodable {
    let note: String
    let fields: [String: String]
    let kept: Kept?
  }

  /// What the notification of a call's note keeps, posted at [posted].
  struct Kept: Decodable, Equatable {
    let NotificationId: Int
    let payload: String
  }

  let kinds: [String: String]
  let key: String
  let notes: [String: Sealed]

  static let here: Fixture = {
    let url = Bundle.module.url(forResource: "notes", withExtension: "json")!
    return try! JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url))
  }()

  func message(_ name: String) -> [AnyHashable: Any] {
    ["note": notes[name]!.note, "aps": ["alert": ["title": "Ruddr"], "mutable-content": 1]]
  }
}

/// When the push was posted, in these tests: 2026-12-21 03:00:00 UTC.
private let posted = Date(timeIntervalSince1970: 1_766_286_000)

final class PushNoteTests: XCTestCase {
  func testGivenANoteSealedToThePhonesKeyWhenOpenedThenItGivesTheFieldsSealed() {
    let fixture = Fixture.here

    let fields = PushNote.open(fixture.notes["words"]!.note, key: fixture.key)

    XCTAssertEqual(fields, fixture.notes["words"]!.fields)
  }

  func testGivenANoteCarryingItsCallsWordsWhenShownThenItsHeadingIsTheTitleAndItsTitleTheBody() {
    let fixture = Fixture.here

    let shown = PushNote.shown(userInfo: fixture.message("words"), key: fixture.key, posted: posted)

    XCTAssertEqual(shown.title, "Search · Decision")
    XCTAssertEqual(shown.body, "Which empty state ships first?")
  }

  func testGivenANoteWhoseTitleNamesJan5For2230UTCWhenShownTwoHoursEastOfUTCThenItsBodyNamesJan6() {
    let fixture = Fixture.here

    let shown = PushNote.shown(
      userInfo: fixture.message("day"), key: fixture.key, posted: posted,
      zone: TimeZone(secondsFromGMT: 2 * 3600)!)

    XCTAssertEqual(shown.body, "Log Claude in before Jan 6")
  }

  func testGivenANoteWhoseTitleNamesJan5For2230UTCWhenShownInUTCThenItsBodyNamesJan5AsSealed() {
    let fixture = Fixture.here

    let shown = PushNote.shown(
      userInfo: fixture.message("day"), key: fixture.key, posted: posted,
      zone: TimeZone(secondsFromGMT: 0)!)

    XCTAssertEqual(shown.body, "Log Claude in before Jan 5")
  }

  func testGivenANoteNamingItsCallsRow41WhenShownThenItGoesUnder41AndKeepsItsItemItsRowAndWhenItWasPosted() {
    let fixture = Fixture.here

    let shown = PushNote.shown(userInfo: fixture.message("words"), key: fixture.key, posted: posted)

    XCTAssertEqual(shown.id, 41)
    XCTAssertEqual(
      shown.payload,
      [
        "type": "decision", "chatId": "12", "decisionId": "7", "callId": "41",
        "posted": "1766286000000",
      ]
    )
  }

  func testGivenAChatsTwoFinishedTurnsPushedAtOnceWhenTwoExtensionsShowThemInTheSameSecondThenEachGoesUnderItsOwnCallsId() async {
    let fixture = Fixture.here

    async let first = PushNote.shown(
      userInfo: fixture.message("finished"), key: fixture.key, posted: posted)
    async let second = PushNote.shown(
      userInfo: fixture.message("finishedAgain"), key: fixture.key, posted: posted)
    let ids = await [first.id, second.id]

    XCTAssertEqual(ids, [42, 43])
  }

  func testGivenANoteOfASideThreadsAnswerWhenShownThenItKeepsTheThreadItsTapOpens() {
    let fixture = Fixture.here

    let shown = PushNote.shown(userInfo: fixture.message("thread"), key: fixture.key, posted: posted)

    XCTAssertEqual(
      shown.payload,
      [
        "type": "finished", "chatId": "12", "threadId": "9", "callId": "44",
        "posted": "1766286000000",
      ]
    )
  }

  func testGivenANoteNamingNoRowAsAnEarlierServersWhenShownThenItGoesUnderTheSecondItWasPosted() {
    let fixture = Fixture.here

    let shown = PushNote.shown(userInfo: fixture.message("kindAlone"), key: fixture.key, posted: posted)

    XCTAssertEqual(shown.id, 1_766_286_000)
    XCTAssertEqual(
      shown.payload,
      ["type": "approval", "chatId": "31", "approvalId": "a-9", "posted": "1766286000000"]
    )
  }

  func testGivenTheDisksNoteOfNoChatWhenShownThenItsTwoLinesShowUnderItsOwnIdAndItKeepsNoChat() {
    let fixture = Fixture.here

    let shown = PushNote.shown(userInfo: fixture.message("disk"), key: fixture.key, posted: posted)

    XCTAssertEqual(
      shown,
      Shown(
        title: "Your PC's disk takes no writes",
        body: "Your agents stop where they are. Nothing you send is kept until it's back.",
        id: -3,
        payload: ["type": "disk", "callId": "-3", "posted": "1766286000000"]
      )
    )
  }

  func testGivenANoteWithNoWordsWhenShownThenItShowsItsKindAlone() {
    let fixture = Fixture.here

    let shown = PushNote.shown(userInfo: fixture.message("kindAlone"), key: fixture.key, posted: posted)

    XCTAssertEqual(shown.title, "Allow?")
    XCTAssertEqual(shown.body, "")
  }

  func testGivenANoteSealedForAnotherKeyWhenShownThenItShowsRuddrAloneAndKeepsNothing() {
    let fixture = Fixture.here

    let shown = PushNote.shown(userInfo: fixture.message("otherKey"), key: fixture.key, posted: posted)

    XCTAssertEqual(shown, .placeholder)
    XCTAssertEqual(shown.title, "Ruddr")
    XCTAssertTrue(shown.kept.isEmpty)
  }

  func testGivenAPhoneWithNoNoteKeyWhenAPushIsShownThenItShowsRuddrAlone() {
    let fixture = Fixture.here

    let shown = PushNote.shown(userInfo: fixture.message("words"), key: nil, posted: posted)

    XCTAssertEqual(shown, .placeholder)
  }

  func testGivenACallsGoneWhenShownThenItShowsRuddrAlone() {
    let fixture = Fixture.here

    let shown = PushNote.shown(userInfo: fixture.message("gone"), key: fixture.key, posted: posted)

    XCTAssertEqual(shown, .placeholder)
  }

  func testGivenANoteOfAKindTheAppDoesntKnowAsALaterServersWhenShownThenItShowsRuddrAloneAndKeepsNothing() {
    let fixture = Fixture.here

    let shown = PushNote.shown(userInfo: fixture.message("unknownKind"), key: fixture.key, posted: posted)

    XCTAssertEqual(shown, .placeholder)
    XCTAssertTrue(shown.kept.isEmpty)
  }

  func testGivenTheKindsTheAppNamesWhenTheExtensionNamesThemThenItNamesEachAsTheAppDoes() {
    let fixture = Fixture.here

    XCTAssertEqual(PushNote.kinds, fixture.kinds)
  }

  func testGivenTheCallsShownWhenWhatTheyKeepIsWrittenThenItIsTheAppsNotificationIdAndItsPayloadAsJSONAsTheAppsTestsReadThem() throws {
    let fixture = Fixture.here
    let names = ["words", "finished", "finishedAgain", "thread", "disk"]
    let shown = names.map {
      PushNote.shown(userInfo: fixture.message($0), key: fixture.key, posted: posted)
    }

    let written = shown.map(\.kept)

    XCTAssertEqual(
      written.map { $0["NotificationId"] as? Int },
      names.map { fixture.notes[$0]?.kept?.NotificationId }
    )
    XCTAssertEqual(
      written.map { $0["payload"] as? String },
      names.map { fixture.notes[$0]?.kept?.payload }
    )
  }
}
