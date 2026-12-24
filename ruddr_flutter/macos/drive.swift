// What the drivers of a real window share (check_window.swift, A404;
// check_calls.swift, A405): the app they start and what it says, macOS's own
// events, and what accessibility tells of another app. Each driver says what
// each of its steps saw.
import ApplicationServices
import Cocoa

let bundle = URL(fileURLWithPath: CommandLine.arguments[1]).standardizedFileURL
let folder = URL(fileURLWithPath: CommandLine.arguments[2])
var failed = 0
var pictures = 0

func say(_ ok: Bool, _ step: String, _ saw: String) {
  if !ok { failed += 1 }
  print("\(ok ? "ok" : "NO")  \(step): \(saw)")
}

func wait(_ seconds: Double) { RunLoop.current.run(until: Date(timeIntervalSinceNow: seconds)) }

/// Whether [is_] comes true within [seconds].
func until(_ seconds: Double, _ is_: () -> Bool) -> Bool {
  let end = Date(timeIntervalSinceNow: seconds)
  while Date() < end {
    if is_() { return true }
    wait(0.1)
  }
  return is_()
}

func picture(_ name: String) {
  pictures += 1
  let file = folder.appendingPathComponent(String(format: "%02d-%@.png", pictures, name))
  let shot = Process()
  shot.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
  shot.arguments = ["-x", file.path]
  try? shot.run()
  shot.waitUntilExit()
}

// The app, and what it says.

final class App {
  let process = Process()
  private let input = Pipe()
  private let output = Pipe()
  private let lock = NSLock()
  private var heard: [String] = []
  private var rest = ""

  /// What starts each line the app says to the driver.
  private let mark: String

  /// The app started with [arguments], which says its lines after [mark].
  init(_ arguments: [String] = [], mark: String) {
    self.mark = mark
    process.executableURL = bundle.appendingPathComponent("Contents/MacOS/Ruddr")
    process.arguments = arguments
    process.standardInput = input
    process.standardOutput = output
    process.standardError = FileHandle.nullDevice
    let log = folder.appendingPathComponent("app.log")
    if !FileManager.default.fileExists(atPath: log.path) {
      FileManager.default.createFile(atPath: log.path, contents: nil)
    }
    let kept = try! FileHandle(forWritingTo: log)
    kept.seekToEndOfFile()
    output.fileHandleForReading.readabilityHandler = { [weak self] from in
      let data = from.availableData
      kept.write(data)
      self?.hear(String(decoding: data, as: UTF8.self))
    }
    try! process.run()
  }

  private func hear(_ text: String) {
    lock.lock()
    defer { lock.unlock() }
    rest += text
    var lines = rest.components(separatedBy: "\n")
    rest = lines.removeLast()
    for line in lines {
      if let at = line.range(of: mark) { heard.append(String(line[at.upperBound...])) }
    }
  }

  var words: [String] {
    lock.lock()
    defer { lock.unlock() }
    return heard
  }

  func send(_ line: String) { input.fileHandleForWriting.write(Data((line + "\n").utf8)) }

  /// What the app says from [line] on, up to the word that ends its answer.
  func ask(_ line: String, end: String = "done") -> [String] {
    let before = words.count
    send(line)
    _ = until(10) { self.words.dropFirst(before).contains { $0.hasPrefix(end) } }
    return Array(words.dropFirst(before))
  }

  /// Its window as the window server has it: where, and whether it's on the
  /// screen.
  var window: (at: CGRect, shown: Bool)? {
    let all = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? []
    let mine = all.compactMap { each -> (CGRect, Bool)? in
      guard each[kCGWindowOwnerPID as String] as? Int32 == process.processIdentifier,
        each[kCGWindowLayer as String] as? Int == 0,
        let bounds = each[kCGWindowBounds as String],
        let at = CGRect(dictionaryRepresentation: bounds as! CFDictionary),
        at.width > 300, at.height > 300
      else { return nil }
      return (at, each[kCGWindowIsOnscreen as String] as? Bool ?? false)
    }
    return mine.first { $0.1 } ?? mine.first
  }

  var at: CGRect { window?.at ?? .null }
  var shown: Bool { window?.shown ?? false }

  /// Where the app says each thing is, on the screen.
  func spots() -> [String: CGPoint] {
    var spots: [String: CGPoint] = [:]
    let origin = at.origin
    for line in ask("where") {
      let words = line.split(separator: " ")
      if words.count == 4, words[0] == "at", let x = Double(words[2]), let y = Double(words[3]) {
        spots[String(words[1])] = CGPoint(x: origin.x + x, y: origin.y + y)
      }
    }
    return spots
  }

  func state() -> String {
    ask("state", end: "state").first { $0.hasPrefix("state") } ?? "nothing said"
  }
}

// The system's own events.

func post(_ type: CGEventType, _ at: CGPoint, clicks: Int64 = 1) {
  let event = CGEvent(
    mouseEventSource: CGEventSource(stateID: .hidSystemState), mouseType: type,
    mouseCursorPosition: at, mouseButton: .left)!
  event.setIntegerValueField(.mouseEventClickState, value: clicks)
  event.post(tap: .cghidEventTap)
  wait(0.03)
}

func move(_ to: CGPoint) {
  post(.mouseMoved, to)
  wait(0.3)
}

func click(_ at: CGPoint) {
  move(at)
  post(.leftMouseDown, at)
  post(.leftMouseUp, at)
  wait(1)
}

func doubleClick(_ at: CGPoint) {
  move(at)
  for clicks in [Int64(1), 2] {
    post(.leftMouseDown, at, clicks: clicks)
    post(.leftMouseUp, at, clicks: clicks)
  }
  wait(1.5)
}

func drag(_ from: CGPoint, by: CGVector) {
  move(from)
  post(.leftMouseDown, from)
  wait(0.1)
  for step in 1...20 {
    let part = CGFloat(step) / 20
    post(.leftMouseDragged, CGPoint(x: from.x + by.dx * part, y: from.y + by.dy * part))
  }
  wait(0.2)
  post(.leftMouseUp, CGPoint(x: from.x + by.dx, y: from.y + by.dy))
  wait(1)
}

let modifiers: [(flag: CGEventFlags, key: CGKeyCode)] = [(.maskControl, 59), (.maskCommand, 55)]

/// Presses [key] with the keys [flags] names, each held down first and let go
/// after, as a hand does. A key that only carries them leaves them held for
/// every click after it, and a ⌘+click on a page notes it.
func press(_ key: CGKeyCode, _ flags: CGEventFlags) {
  let held = modifiers.filter { flags.contains($0.flag) }
  var now = CGEventFlags()
  func strike(_ key: CGKeyCode, down: Bool) {
    let event = CGEvent(
      keyboardEventSource: CGEventSource(stateID: .hidSystemState), virtualKey: key, keyDown: down)!
    event.flags = now
    event.post(tap: .cghidEventTap)
    wait(0.05)
  }
  for each in held {
    now.insert(each.flag)
    strike(each.key, down: true)
  }
  strike(key, down: true)
  strike(key, down: false)
  for each in held.reversed() {
    now.remove(each.flag)
    strike(each.key, down: false)
  }
  let left = modifiers.filter { CGEventSource.flagsState(.hidSystemState).contains($0.flag) }
  if !left.isEmpty { say(false, "letting go of the keys", "\(left.count) still held") }
  wait(1)
}

// Its lights and its place in the Dock, by accessibility.

func value(_ of: AXUIElement, _ name: String) -> AnyObject? {
  var found: AnyObject?
  AXUIElementCopyAttributeValue(of, name as CFString, &found)
  return found
}

func frame(_ of: AXUIElement) -> CGRect {
  var at = CGPoint.zero
  var size = CGSize.zero
  if let place = value(of, kAXPositionAttribute) { AXValueGetValue(place as! AXValue, .cgPoint, &at) }
  if let room = value(of, kAXSizeAttribute) { AXValueGetValue(room as! AXValue, .cgSize, &size) }
  return CGRect(origin: at, size: size)
}

func light(_ app: App, _ name: String) -> CGRect? {
  let running = AXUIElementCreateApplication(app.process.processIdentifier)
  guard let windows = value(running, kAXWindowsAttribute) as? [AXUIElement] else { return nil }
  for window in windows {
    if let button = value(window, name) { return frame(button as! AXUIElement) }
  }
  return nil
}

func middle(_ of: CGRect) -> CGPoint { CGPoint(x: of.midX, y: of.midY) }

/// Presses the app's place in the Dock, as a click there does.
func pressDock() -> Bool {
  guard let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first,
    let lists = value(AXUIElementCreateApplication(dock.processIdentifier), kAXChildrenAttribute)
      as? [AXUIElement]
  else { return false }
  for list in lists {
    for item in value(list, kAXChildrenAttribute) as? [AXUIElement] ?? []
    where value(item, kAXTitleAttribute) as? String == "Ruddr" {
      let pressed = AXUIElementPerformAction(item, kAXPressAction as CFString) == .success
      wait(1.5)
      return pressed
    }
  }
  return false
}

func by(_ from: CGRect, _ to: CGRect) -> String {
  "the window went \(Int(to.minX - from.minX)), \(Int(to.minY - from.minY))"
}

/// [found], which [step] can't go on without: missing, the step is a NO.
func need<Found>(_ found: Found?, _ step: String) -> Found? {
  if found == nil { say(false, step, "what it presses isn't there") }
  return found
}
