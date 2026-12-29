import Foundation
import XCTest

/// The hand of a day with Ruddr on an iPhone (day_look.py): it stays in the
/// simulator, touches its screen, types, turns it, and reads what VoiceOver
/// would, as day_look.py asks over a socket on this Mac alone.
///
/// A line of JSON in, one out, until {"do": "end"} or the socket's end:
///
///   {"do": "tree", "app": "sh.ruddr.app"}    what it shows, a line each
///   {"do": "tap", "x": 1, "y": 2, "times": 1}
///   {"do": "press", "x": 1, "y": 2, "for": 0.8}
///   {"do": "drag", "from": [1, 2], "to": [3, 4], "hold": 0.05,
///    "speed": 800, "stay": 0}                points a second; `stay` before
///                                            it lets go
///   {"do": "type", "app": …, "words": "…"}   by the keyboard that's up
///   {"do": "home"}   {"do": "open", "app": …}   {"do": "state", "app": …}
///   {"do": "turn", "to": 1}                  1 upright, 3 and 4 on a side
///
/// A touch goes through the home screen's coordinates, so none waits for
/// Ruddr to rest, as XCUITest's own on the app would.
final class Hand: XCTestCase {
  private let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")

  override func setUp() {
    // What it can't do, it says; and goes on.
    continueAfterFailure = true
  }

  func testHand() throws {
    let port = UInt16(ProcessInfo.processInfo.environment["HAND_PORT"] ?? "") ?? 18850
    let listening = try listens(at: port)
    defer { close(listening) }
    print("hand: at \(port)")
    var going = true
    while going {
      let line = accept(listening, nil, nil)
      guard line >= 0 else { continue }
      var on: Int32 = 1
      setsockopt(line, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
      going = answers(line)
      close(line)
    }
  }

  private func listens(at port: UInt16) throws -> Int32 {
    let listening = socket(AF_INET, SOCK_STREAM, 0)
    var on: Int32 = 1
    setsockopt(listening, SOL_SOCKET, SO_REUSEADDR, &on, socklen_t(MemoryLayout<Int32>.size))
    var at = sockaddr_in()
    at.sin_family = sa_family_t(AF_INET)
    at.sin_port = port.bigEndian
    at.sin_addr.s_addr = inet_addr("127.0.0.1")
    let bound = withUnsafePointer(to: &at) {
      $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
        bind(listening, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
      }
    }
    guard bound == 0, listen(listening, 1) == 0 else {
      throw NSError(domain: "hand: nothing listens at \(port)", code: Int(errno))
    }
    return listening
  }

  /// Answers each line of one caller; false once it said to end.
  private func answers(_ line: Int32) -> Bool {
    var given = Data()
    var piece = [UInt8](repeating: 0, count: 65536)
    while true {
      while let end = given.firstIndex(of: 10) {
        let asked = given[given.startIndex..<end]
        given = Data(given[given.index(after: end)...])
        guard let what = (try? JSONSerialization.jsonObject(with: asked)) as? [String: Any] else {
          continue
        }
        if what["do"] as? String == "end" { return false }
        var said: [String: Any] = [:]
        let began = Date()
        do { said = try does(what) } catch { said = ["error": "\(error)"] }
        said["took"] = Date().timeIntervalSince(began)
        var out = (try? JSONSerialization.data(withJSONObject: said)) ?? Data("{}".utf8)
        out.append(10)
        out.withUnsafeBytes { all in
          var sent = 0
          while sent < all.count {
            let n = write(line, all.baseAddress! + sent, all.count - sent)
            if n <= 0 { break }
            sent += n
          }
        }
      }
      let got = read(line, &piece, piece.count)
      if got <= 0 { return true }
      given.append(contentsOf: piece[0..<got])
    }
  }

  private func at(_ x: Double, _ y: Double) -> XCUICoordinate {
    board.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y))
  }

  private func app(_ what: [String: Any]) -> XCUIApplication {
    XCUIApplication(bundleIdentifier: what["app"] as? String ?? "sh.ruddr.app")
  }

  private func number(_ value: Any?, _ other: Double = 0) -> Double {
    (value as? NSNumber)?.doubleValue ?? other
  }

  private func does(_ what: [String: Any]) throws -> [String: Any] {
    let x = number(what["x"]), y = number(what["y"])
    switch what["do"] as? String ?? "" {
    case "tree":
      var rows: [[String: Any]] = []
      lists(try app(what).snapshot(), under: 0, into: &rows)
      return ["rows": rows]
    case "tap":
      for _ in 0..<Int(number(what["times"], 1)) { at(x, y).tap() }
    case "press":
      at(x, y).press(forDuration: number(what["for"], 0.8))
    case "drag":
      let from = what["from"] as? [NSNumber] ?? [], to = what["to"] as? [NSNumber] ?? []
      guard from.count == 2, to.count == 2 else { return ["error": "a drag goes from [x, y] to [x, y]"] }
      at(from[0].doubleValue, from[1].doubleValue).press(
        forDuration: number(what["hold"], 0.05),
        thenDragTo: at(to[0].doubleValue, to[1].doubleValue),
        withVelocity: XCUIGestureVelocity(rawValue: CGFloat(number(what["speed"], 800))),
        thenHoldForDuration: number(what["stay"]))
    case "type":
      app(what).typeText(what["words"] as? String ?? "")
    case "home":
      XCUIDevice.shared.press(.home)
    case "open":
      app(what).activate()
    case "state":
      return ["state": app(what).state.rawValue]
    case "turn":
      XCUIDevice.shared.orientation = UIDeviceOrientation(rawValue: Int(number(what["to"], 1))) ?? .portrait
    default:
      return ["error": "nothing does \(what["do"] ?? "this")"]
    }
    return [:]
  }

  private func lists(_ one: XCUIElementSnapshot, under depth: Int, into rows: inout [[String: Any]]) {
    var row: [String: Any] = [
      "kind": one.elementType.rawValue, "depth": depth,
      "box": [one.frame.minX, one.frame.minY, one.frame.maxX, one.frame.maxY].map {
        $0.isFinite ? Double($0) : 0
      },
    ]
    if !one.label.isEmpty { row["label"] = one.label }
    if let value = one.value { row["value"] = "\(value)" }
    if !one.identifier.isEmpty { row["id"] = one.identifier }
    if !one.title.isEmpty { row["title"] = one.title }
    if let hint = one.placeholderValue, !hint.isEmpty { row["hint"] = hint }
    if !one.isEnabled { row["off"] = true }
    if one.isSelected { row["chosen"] = true }
    rows.append(row)
    for each in one.children { lists(each, under: depth + 1, into: &rows) }
  }
}
