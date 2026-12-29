// The hand and the eye of day_mac.sh (A532), on GitHub's Mac alone: macOS's
// own clicks and keys, and what accessibility, and the picture of a window,
// say is there. What it shares with the drivers of the Mac's other checks is
// in ruddr_flutter/macos/drive.swift, built with it.
//
//   day shown <pid>                     what the window tells a screen reader
//   day read <pid>                      the words in its picture, and where
//   day find <pid> is|has <words>       where they are: x y width height
//   day press <pid> is|has|seen <words> a click there, `seen` by its picture; `right` last for that one
//   day box <pid>                       a click in the message box
//   day notice rest <words>             the pointer over a notice that has them
//   day notice acts                     all that Notification Center shows, and what each does
//   day plain <pid>                     as with no screen reader, till one asks
//   day window <pid>                    x y width height, and on or off the screen
//   day place <pid> <x> <y> <w> <h>     its window put there
//   day light <pid> close|minimize|zoom a click on that light
//   day menus <pid>                     its menus' items, and their keys
//   day click|move <x> <y>
//   day drag <x> <y> <to x> <to y>      slowly, held a second where it ends
//   day key <keys>                      as cmd+shift+n
//   day type <words>
//   day clip text|image|file <what>     as an app, a screenshot, Finder puts it
//   day clip read|kinds
//   day front                           the app in front
//   day dock [press]                    Ruddr's place in the Dock, its count
//   day notices | day notice press|has <words>
//   day modes | day mode <w> <h> <1|2>  the screen's sizes, its pixels a point
//
// What isn't there ends it with 1.
import ApplicationServices
import Cocoa
import Vision

setvbuf(stdout, nil, _IOLBF, 0)

let asked = Array(CommandLine.arguments.dropFirst())

func over(_ why: String) -> Never {
  print(why)
  exit(1)
}

func word(_ at: Int) -> String {
  guard at < asked.count else { over("day \(asked.first ?? ""): it needs more words") }
  return asked[at]
}

func number(_ at: Int) -> CGFloat {
  guard let read = Double(word(at)) else { over("day: \(word(at)) is no number") }
  return CGFloat(read)
}

// Its window.

/// The app's window as the window server has it: the largest, one on the
/// screen first.
func window(_ pid: Int) -> (id: CGWindowID, at: CGRect, shown: Bool)? {
  let all = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? []
  let its = all.compactMap { each -> (id: CGWindowID, at: CGRect, shown: Bool)? in
    guard each[kCGWindowOwnerPID as String] as? Int == pid,
      each[kCGWindowLayer as String] as? Int == 0,
      let id = each[kCGWindowNumber as String] as? CGWindowID,
      let bounds = each[kCGWindowBounds as String] as? NSDictionary,
      let at = CGRect(dictionaryRepresentation: bounds), at.width > 200, at.height > 200
    else { return nil }
    return (id, at, each[kCGWindowIsOnscreen as String] as? Bool ?? false)
  }
  let shown = its.filter(\.shown)
  return (shown.isEmpty ? its : shown).max { $0.at.width * $0.at.height < $1.at.width * $1.at.height }
}

func there(_ pid: Int) -> (id: CGWindowID, at: CGRect, shown: Bool) {
  guard let its = window(pid) else { over("no window of \(pid)") }
  return its
}

/// Something in a window: what it is, its words, and where it is.
struct Shown {
  let role: String
  let words: String
  let at: CGRect
}

/// What the app tells a screen reader, each before what's in it. Flutter
/// tells nothing until a reader says it's there, as this does.
func told(_ pid: Int) -> [Shown] {
  let app = AXUIElementCreateApplication(pid_t(pid))
  AXUIElementSetMessagingTimeout(app, 5)
  AXUIElementSetAttributeValue(app, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
  func all() -> [Shown] {
    var found: [Shown] = []
    func visit(_ element: AXUIElement, _ depth: Int) {
      let words = [kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute, kAXHelpAttribute]
        .compactMap { value(element, $0) as? String }.filter { !$0.isEmpty }
      let role = value(element, kAXRoleAttribute) as? String ?? "?"
      if !words.isEmpty || role == kAXTextAreaRole || role == kAXTextFieldRole {
        found.append(Shown(role: role, words: words.joined(separator: " · "), at: frame(element)))
      }
      guard depth < 60 else { return }
      for child in value(element, kAXChildrenAttribute) as? [AXUIElement] ?? [] { visit(child, depth + 1) }
    }
    for window in value(app, kAXWindowsAttribute) as? [AXUIElement] ?? [] { visit(window, 0) }
    return found
  }
  var found = all()
  // The first ask turns it on, and its tree comes a moment later.
  for _ in 0..<10 where found.count < 6 {
    wait(0.3)
    found = all()
  }
  return found
}

/// Has the app go on as with no screen reader there. With one, macOS moves and
/// sizes a window over time, so what's set next cuts the last short, which
/// nobody without one meets.
func plain(_ pid: Int) {
  AXUIElementSetAttributeValue(
    AXUIElementCreateApplication(pid_t(pid)), "AXEnhancedUserInterface" as CFString, kCFBooleanFalse)
  wait(0.5)
}

/// The words in the window's picture, as macOS reads them.
///
/// With [part], those words alone, wherever a line has them.
func read(_ pid: Int, part: String? = nil) -> [Shown] {
  let its = there(pid)
  return read(["-o", "-l", "\(its.id)"], over: its.at, part: part)
}

/// The words in the picture `screencapture` takes with [taking], which is of
/// [over], in the screen's points.
func read(_ taking: [String], over its: CGRect, part: String?) -> [Shown] {
  let file = NSTemporaryDirectory() + "day-window-\(ProcessInfo.processInfo.processIdentifier).png"
  let shot = Process()
  shot.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
  shot.arguments = ["-x"] + taking + [file]
  try? shot.run()
  shot.waitUntilExit()
  guard let image = NSImage(contentsOfFile: file)?.cgImage(forProposedRect: nil, context: nil, hints: nil)
  else { over("no picture of it") }
  let request = VNRecognizeTextRequest()
  request.recognitionLevel = .accurate
  request.usesLanguageCorrection = false
  try? VNImageRequestHandler(cgImage: image).perform([request])
  return (request.results ?? []).compactMap { line in
    guard let text = line.topCandidates(1).first else { return nil }
    var box = line.boundingBox
    if let part {
      guard let range = text.string.range(of: part), let its = try? text.boundingBox(for: range)
      else { return nil }
      box = its.boundingBox
    }
    return Shown(
      role: "picture", words: part ?? text.string,
      at: CGRect(
        x: its.minX + box.minX * its.width, y: its.minY + (1 - box.maxY) * its.height,
        width: box.width * its.width, height: box.height * its.height))
  }
}

/// Where [words] are in the window: what a screen reader hears first, the
/// smallest thing that says them and, of equals, the lowest; else in its
/// picture, the lowest.
/// [how] `seen`, those words alone in its picture, the lowest.
func find(_ pid: Int, _ how: String, _ words: String) -> Shown? {
  if how == "seen" { return read(pid, part: words).max { $0.at.minY < $1.at.minY } }
  let window = there(pid).at
  func says(_ each: Shown) -> Bool {
    let parts = each.words.components(separatedBy: " · ").map {
      $0.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    return how == "is" ? parts.contains(words) : each.words.contains(words)
  }
  let heard = told(pid).filter {
    // What's scrolled away is told as a sliver at the edge.
    says($0) && $0.at.width > 0 && $0.at.height > 6 && window.contains(middle($0.at))
  }
  func area(_ each: Shown) -> CGFloat { each.at.width * each.at.height }
  if let least = heard.map(area).min() {
    return heard.filter { area($0) < least * 1.1 + 1 }.max { $0.at.minY < $1.at.minY }
  }
  return read(pid).filter(says).max { $0.at.minY < $1.at.minY }
}

func line(_ of: CGRect) -> String {
  "\(Int(of.minX)) \(Int(of.minY)) \(Int(of.width)) \(Int(of.height))"
}

func tell(_ all: [Shown]) {
  for each in all { print("\(line(each.at))\t\(each.role)\t\(each.words.replacingOccurrences(of: "\n", with: " / "))") }
}

// The keys, by a US keyboard's places, as a runner's has.

let places: [String: CGKeyCode] = [
  "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9, "b": 11, "q": 12,
  "w": 13, "e": 14, "r": 15, "y": 16, "t": 17, "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23,
  "=": 24, "9": 25, "7": 26, "-": 27, "8": 28, "0": 29, "]": 30, "o": 31, "u": 32, "[": 33, "i": 34,
  "p": 35, "return": 36, "l": 37, "j": 38, "'": 39, "k": 40, ";": 41, "\\": 42, ",": 43, "/": 44,
  "n": 45, "m": 46, ".": 47, "tab": 48, "space": 49, " ": 49, "`": 50, "delete": 51, "escape": 53,
  "left": 123, "right": 124, "down": 125, "up": 126,
]
let shifted: [Character: String] = [
  "!": "1", "@": "2", "#": "3", "$": "4", "%": "5", "^": "6", "&": "7", "*": "8", "(": "9", ")": "0",
  "_": "-", "+": "=", "{": "[", "}": "]", ":": ";", "\"": "'", "|": "\\", "<": ",", ">": ".", "?": "/",
  "~": "`",
]
// Each with the bit that says it's the left one, as a keyboard's own key has:
// Flutter reads a held key from that bit alone, so without it no ⌘ is held.
let held: [String: (flag: CGEventFlags, key: CGKeyCode)] = [
  "cmd": ([.maskCommand, CGEventFlags(rawValue: 0x8)], 55),
  "shift": ([.maskShift, CGEventFlags(rawValue: 0x2)], 56),
  "opt": ([.maskAlternate, CGEventFlags(rawValue: 0x20)], 58),
  "ctrl": ([.maskControl, CGEventFlags(rawValue: 0x1)], 59),
]

/// Presses [key] with [with] held down first and let go after, as a hand
/// does.
func strike(_ key: CGKeyCode, _ with: [String]) {
  let source = CGEventSource(stateID: .hidSystemState)
  var now = CGEventFlags()
  func one(_ key: CGKeyCode, _ down: Bool) {
    guard let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: down) else { return }
    event.flags = now
    event.post(tap: .cghidEventTap)
    usleep(20_000)
  }
  for each in with.compactMap({ held[$0] }) {
    now.insert(each.flag)
    one(each.key, true)
  }
  one(key, true)
  one(key, false)
  for each in with.reversed().compactMap({ held[$0] }) {
    now.remove(each.flag)
    one(each.key, false)
  }
}

func keys(_ named: String) {
  let parts = named.split(separator: "+").map(String.init)
  guard let last = parts.last, let key = places[last], parts.dropLast().allSatisfy({ held[$0] != nil })
  else { over("day key: no such keys, \(named)") }
  strike(key, Array(parts.dropLast()))
  wait(0.4)
}

func writes(_ words: String) {
  for character in words {
    let own = String(character)
    if let key = places[own] {
      strike(key, [])
    } else if let key = places[own.lowercased()] {
      strike(key, ["shift"])
    } else if let base = shifted[character], let key = places[base] {
      strike(key, ["shift"])
    } else {
      over("day type: no key of a US keyboard types \(character)")
    }
  }
  wait(0.4)
}

// Notification Center, which asks macOS's questions and shows each banner.

func notices() -> [AXUIElement] {
  guard
    let center = NSRunningApplication.runningApplications(
      withBundleIdentifier: "com.apple.notificationcenterui"
    ).first
  else { return [] }
  var all: [AXUIElement] = []
  func visit(_ element: AXUIElement) {
    // Its menus name the apps lately open, Ruddr among them.
    if value(element, kAXRoleAttribute) as? String == kAXMenuBarRole { return }
    all.append(element)
    for child in value(element, kAXChildrenAttribute) as? [AXUIElement] ?? [] { visit(child) }
  }
  visit(AXUIElementCreateApplication(center.processIdentifier))
  return all
}

func words(_ element: AXUIElement) -> String {
  [kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute]
    .compactMap { value(element, $0) as? String }.filter { !$0.isEmpty }.joined(separator: " · ")
}

/// Presses what says [text] there: a notification's own button is an action
/// of it until the pointer rests on it.
func pressNotice(_ text: String) -> Bool {
  for element in notices() {
    var names: CFArray?
    AXUIElementCopyActionNames(element, &names)
    for name in names as? [String] ?? [] {
      var says: CFString?
      AXUIElementCopyActionDescription(element, name as CFString, &says)
      if says as String? == text {
        print("\(text), an action of “\(words(element))”")
        return AXUIElementPerformAction(element, name as CFString) == .success
      }
    }
  }
  guard let last = notices().last(where: { words($0).contains(text) }) else { return false }
  print("a click on “\(words(last))” at \(line(frame(last)))")
  click(middle(frame(last)))
  return true
}

/// What [element] does, by the name it gives each.
func actions(_ element: AXUIElement) -> [String] {
  var names: CFArray?
  AXUIElementCopyActionNames(element, &names)
  return (names as? [String] ?? []).map { name in
    var says: CFString?
    AXUIElementCopyActionDescription(element, name as CFString, &says)
    return says as String? ?? name
  }
}

/// Presses [text] where macOS's notices are drawn, at the screen's right, as
/// its picture has it: a line that says it alone, else one that has it.
func pressDrawn(_ text: String) -> Bool {
  let screen = CGDisplayBounds(CGMainDisplayID())
  let there = read([], over: screen, part: nil).filter { $0.at.minX > screen.maxX - 400 }
  guard
    let line = there.last(where: { $0.words.trimmingCharacters(in: .whitespaces) == text })
      ?? read([], over: screen, part: text).last(where: { $0.at.minX > screen.maxX - 400 })
  else { return false }
  let told = "\(Int(line.at.minX)) \(Int(line.at.minY))"
  print("a click on “\(line.words)” as drawn, at \(told)")
  click(middle(line.at))
  return true
}

/// Ruddr's places in the Dock.
func docked() -> [AXUIElement] {
  guard let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first
  else { return [] }
  let lists = value(AXUIElementCreateApplication(dock.processIdentifier), kAXChildrenAttribute)
  return (lists as? [AXUIElement] ?? []).flatMap { value($0, kAXChildrenAttribute) as? [AXUIElement] ?? [] }
    .filter { value($0, kAXTitleAttribute) as? String == "Ruddr" }
}

func modes() -> [CGDisplayMode] {
  let every = [kCGDisplayShowDuplicateLowResolutionModes as String: true] as CFDictionary
  return (CGDisplayCopyAllDisplayModes(CGMainDisplayID(), every) as? [CGDisplayMode] ?? [])
    .filter { $0.isUsableForDesktopGUI() }
}

func pixels(_ of: CGDisplayMode) -> Int { of.width == 0 ? 1 : of.pixelWidth / of.width }

/// A menu's items, each with its keys, under [path].
func menu(_ element: AXUIElement, _ path: String) {
  for item in value(element, kAXChildrenAttribute) as? [AXUIElement] ?? [] {
    let title = value(item, kAXTitleAttribute) as? String ?? ""
    let its = title.isEmpty ? path : (path.isEmpty ? title : "\(path) > \(title)")
    if let key = value(item, kAXMenuItemCmdCharAttribute) as? String, !key.isEmpty {
      let with = value(item, kAXMenuItemCmdModifiersAttribute) as? Int ?? 0
      let names = (with & 4 != 0 ? "⌃" : "") + (with & 2 != 0 ? "⌥" : "") + (with & 1 != 0 ? "⇧" : "")
        + (with & 8 == 0 ? "⌘" : "")
      let on = value(item, kAXEnabledAttribute) as? Bool ?? true
      print("\(its)\t\(names)\(key)\(on ? "" : "\toff")")
    }
    menu(item, its)
  }
}

switch word(0) {
case "shown": tell(told(Int(number(1))))
case "read": tell(read(Int(number(1))))
case "find", "press":
  let pid = Int(number(1))
  guard let found = find(pid, word(2), word(3)) else { over("“\(word(3))” isn't in the window") }
  print("\(line(found.at)) \(found.role)")
  if word(0) == "press" {
    let at = middle(found.at)
    if asked.last == "right" {
      move(at)
      for type in [CGEventType.rightMouseDown, .rightMouseUp] {
        CGEvent(
          mouseEventSource: CGEventSource(stateID: .hidSystemState), mouseType: type,
          mouseCursorPosition: at, mouseButton: .right)?.post(tap: .cghidEventTap)
        wait(0.1)
      }
    } else {
      click(at)
    }
  }
case "box":
  let pid = Int(number(1))
  let all = told(pid)
  let fields = all.filter { [kAXTextAreaRole, kAXTextFieldRole].contains($0.role) && $0.at.width > 80 }
  if let clip = all.filter({ $0.words.contains("Attach an image") }).max(by: { $0.at.minY < $1.at.minY }) {
    // Its own field, the lowest over its clip; else the line over the clip.
    let own = fields.filter { $0.at.minY <= clip.at.maxY && clip.at.minY - $0.at.maxY < 80 }
      .max { $0.at.minY < $1.at.minY }
    let at = own.map { middle($0.at) } ?? CGPoint(x: clip.at.minX + 120, y: clip.at.minY - 20)
    print("\(Int(at.x)) \(Int(at.y))\(own == nil ? " by its clip" : "")")
    click(at)
  } else {
    over("no message box in the window")
  }
case "window":
  let its = there(Int(number(1)))
  print("\(line(its.at)) \(its.shown ? "on" : "off")")
case "plain": plain(Int(number(1)))
case "place":
  plain(Int(number(1)))
  let app = AXUIElementCreateApplication(pid_t(number(1)))
  guard let its = (value(app, kAXWindowsAttribute) as? [AXUIElement])?.first else { over("no window") }
  var at = CGPoint(x: number(2), y: number(3))
  var size = CGSize(width: number(4), height: number(5))
  AXUIElementSetAttributeValue(its, kAXPositionAttribute as CFString, AXValueCreate(.cgPoint, &at)!)
  AXUIElementSetAttributeValue(its, kAXSizeAttribute as CFString, AXValueCreate(.cgSize, &size)!)
  AXUIElementSetAttributeValue(its, kAXPositionAttribute as CFString, AXValueCreate(.cgPoint, &at)!)
  wait(1)
  print(line(frame(its)))
case "light":
  let names = [
    "close": kAXCloseButtonAttribute, "minimize": kAXMinimizeButtonAttribute, "zoom": kAXZoomButtonAttribute,
  ]
  let app = AXUIElementCreateApplication(pid_t(number(1)))
  guard let name = names[word(2)],
    let button = (value(app, kAXWindowsAttribute) as? [AXUIElement] ?? []).compactMap({ value($0, name) }).first
  else { over("no such light") }
  let at = frame(button as! AXUIElement)
  print(line(at))
  click(middle(at))
case "menus":
  if let bar = value(AXUIElementCreateApplication(pid_t(number(1))), kAXMenuBarAttribute) {
    menu(bar as! AXUIElement, "")
  }
case "click": click(CGPoint(x: number(1), y: number(2)))
case "move": move(CGPoint(x: number(1), y: number(2)))
case "drag":
  let from = CGPoint(x: number(1), y: number(2))
  let to = CGPoint(x: number(3), y: number(4))
  move(from)
  post(.leftMouseDown, from)
  wait(0.4)
  for step in 1...40 {
    let part = CGFloat(step) / 40
    post(.leftMouseDragged, CGPoint(x: from.x + (to.x - from.x) * part, y: from.y + (to.y - from.y) * part))
  }
  // Long enough for a picture of it held there.
  wait(4)
  post(.leftMouseUp, to)
  wait(1)
case "key": keys(word(1))
case "type": writes(word(1))
case "clip":
  let board = NSPasteboard.general
  switch word(1) {
  case "read":
    guard let words = board.string(forType: .string) else { over("no words on the clipboard") }
    print(words)
  case "kinds": print((board.types ?? []).map(\.rawValue).joined(separator: ", "))
  case "text":
    board.clearContents()
    board.setString(word(2), forType: .string)
  case "image":
    guard let data = FileManager.default.contents(atPath: word(2)),
      let tiff = NSBitmapImageRep(data: data)?.tiffRepresentation
    else { over("no such picture") }
    board.clearContents()
    board.declareTypes([.png, .tiff], owner: nil)
    board.setData(data, forType: .png)
    board.setData(tiff, forType: .tiff)
  case "file":
    board.clearContents()
    board.writeObjects([URL(fileURLWithPath: word(2)) as NSURL])
  default: over("day clip: text, image, file, read or kinds")
  }
case "front":
  let front = NSWorkspace.shared.frontmostApplication
  print("\(front?.processIdentifier ?? 0) \(front?.localizedName ?? "none")")
case "dock":
  let its = docked()
  if its.isEmpty { over("Ruddr isn't in the Dock") }
  for each in its {
    print("\(line(frame(each))) running=\(value(each, "AXIsApplicationRunning") ?? "?" as AnyObject) count=\(value(each, "AXStatusLabel") ?? "none" as AnyObject)")
  }
  if asked.count > 1 { exit(pressDock() ? 0 : 1) }
case "notices":
  for each in notices() where !words(each).isEmpty { print("\(line(frame(each)))\t\(words(each))") }
case "notice":
  switch word(1) {
  case "press": exit(pressNotice(word(2)) || pressDrawn(word(2)) ? 0 : 1)
  case "rest":
    guard let one = notices().last(where: { words($0).contains(word(2)) }) else { exit(1) }
    // Somebody's pointer moves over it, and rests.
    move(CGPoint(x: frame(one).minX + 8, y: frame(one).midY))
    move(middle(frame(one)))
    wait(1.5)
    exit(0)
  case "acts":
    for each in notices() where !words(each).isEmpty || !actions(each).isEmpty {
      print("\(value(each, kAXRoleAttribute) as? String ?? "?") [\(words(each))] \(actions(each)) \(line(frame(each)))")
    }
    exit(0)
  default: break
  }
  exit(notices().contains { words($0).contains(word(2)) } ? 0 : 1)
case "modes":
  print(Set(modes().map { "\($0.width)x\($0.height) at \(pixels($0))" }).sorted().joined(separator: ", "))
case "mode":
  guard
    let mode = modes().first(where: {
      $0.width == Int(number(1)) && $0.height == Int(number(2)) && pixels($0) == Int(number(3))
    })
  else { over("the screen has no such size") }
  var change: CGDisplayConfigRef?
  CGBeginDisplayConfiguration(&change)
  CGConfigureDisplayWithDisplayMode(change, CGMainDisplayID(), mode, nil)
  // It stands after this ends, until the session does.
  exit(CGCompleteDisplayConfiguration(change, .forSession) == .success ? 0 : 1)
default: over("day: it knows no “\(word(0))”")
}
