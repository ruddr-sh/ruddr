// Drives a real window of the app as you would, with macOS's own events, and
// says what each step did (A404; check_window.sh builds and starts it).
//
// It sees the app from outside: where its window stands, as the window
// server tells it (CGWindowList), and what the pasteboard gets. What only
// the app knows, it asks it (integration_test/mac_window.dart). What it
// shares with the calls' driver is in drive.swift.
import ApplicationServices
import Cocoa

setvbuf(stdout, nil, _IOLBF, 0)

/// The three lights, from the window's top left.
func lights(_ app: App) -> [CGRect] {
  let origin = app.at.origin
  return [kAXCloseButtonAttribute, kAXMinimizeButtonAttribute, kAXZoomButtonAttribute].map {
    light(app, $0).map { $0.offsetBy(dx: -origin.x, dy: -origin.y) } ?? .null
  }
}

func stand(_ lights: [CGRect]) -> String {
  lights.map { "x \($0.minX) to \($0.maxX), centred \($0.midY)" }.joined(separator: "; ")
}

/// Puts the window back at [home], where each step starts.
func putHome(_ app: App) {
  let running = AXUIElementCreateApplication(app.process.processIdentifier)
  guard app.at != home, let window = (value(running, kAXWindowsAttribute) as? [AXUIElement])?.first else { return }
  var at = home.origin
  var size = home.size
  // Its place again once it has its size: macOS keeps a window too large
  // for where it's put on the screen.
  AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, AXValueCreate(.cgPoint, &at)!)
  AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, AXValueCreate(.cgSize, &size)!)
  AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, AXValueCreate(.cgPoint, &at)!)
  if !until(4, { app.at == home }) { print("    the window is \(app.at), put at \(home)") }
  wait(0.5)
}

/// Drags the app's [spot], and says whether the window went along, as it
/// should when [moves]. Then the window is put back where it stood.
@discardableResult
func dragStep(_ app: App, _ step: String, _ spot: String, moves: Bool) -> Bool {
  guard let from = need(app.spots()[spot], step) else { return false }
  let before = app.at
  let away = CGVector(dx: 90, dy: 40)
  drag(from, by: away)
  let after = app.at
  let went = abs(after.minX - before.minX - away.dx) < 25 && abs(after.minY - before.minY - away.dy) < 15
  let ok = moves ? went : after == before
  say(ok, step, by(before, after))
  putHome(app)
  return ok
}

func start(_ setting: String) -> App {
  // Its Mac's double click, for it alone.
  let app = App(["-AppleActionOnDoubleClick", setting], mark: "A404 ")
  let ready = until(60) { app.words.contains("ready") && app.shown }
  say(ready, "the app starts, a double click set to \(setting)", "its window at \(app.at)")
  if !ready {
    picture("no-window")
    app.process.terminate()
    exit(1)
  }
  wait(2)
  putHome(app)
  return app
}

/// Gives the screen its largest size, until this ends: the runner's own has
/// no room around the app's window.
func enlarge() {
  let display = CGMainDisplayID()
  let modes = CGDisplayCopyAllDisplayModes(display, nil) as? [CGDisplayMode] ?? []
  let usable = modes.filter { $0.isUsableForDesktopGUI() }
  print("the screen's sizes: \(Set(usable.map { "\($0.width) × \($0.height)" }).sorted().joined(separator: ", "))")
  guard let largest = usable.max(by: { $0.width * $0.height < $1.width * $1.height }) else { return }
  let set = CGDisplaySetDisplayMode(display, largest, nil)
  if set != .success { print("it keeps its size: \(set.rawValue)") }
  wait(3)
}

print("may post events: \(AXIsProcessTrusted()) · may picture the screen: \(CGPreflightScreenCaptureAccess())")
enlarge()
let screen = NSScreen.main!
print("the screen: \(screen.frame.size), free \(screen.visibleFrame)")
/// Where the window stands as each step starts, from the screen's top left:
/// smaller than the free part, with room to drag it.
let home = CGRect(
  x: 40, y: screen.frame.height - screen.visibleFrame.maxY + 20,
  width: min(1280, screen.visibleFrame.width - 80), height: min(800, screen.visibleFrame.height - 80))

// 1. The lights, and the heads.

let app = start("Maximize")
picture("window")
let stood = lights(app)
say(
  !stood.contains(.null) && abs(stood[2].maxX - 79) < 6 && abs(stood[0].midY - 26) < 3,
  "the lights", stand(stood))

dragStep(app, "a drag on the list's head's empty part", "list-empty", moves: true)
dragStep(app, "a drag on the list's +", "list-plus", moves: false)
picture("after-drags")
if let plus = need(app.spots()["list-plus"], "a press on the list's +") {
  let before = app.at
  click(plus)
  let state = app.state()
  say(state.contains("new=true") && app.at == before, "a press on the list's +", "\(state); \(by(before, app.at))")
  picture("plus-pressed")
}

// 2. A page's head, and its first line, half under the title bar.

for (name, ask, button, then) in [
  ("beside its chat", "dock", "Expand", "page=whole"),
  ("given the window", "whole", "Collapse", "page=docked"),
] {
  _ = app.ask("chat")
  _ = app.ask(ask)
  wait(4)
  picture("page-\(ask)")
  dragStep(app, "a drag on the empty part of the head of a page \(name)", "page-empty", moves: true)
  dragStep(app, "a drag on its \(button)", "page-button", moves: false)
  if let line = need(app.spots()["page-line"], "a drag along its first line") {
    NSPasteboard.general.clearContents()
    let before = app.at
    // Past the window's edge, where macOS resizes it.
    let from = CGPoint(x: line.x + 12, y: line.y + 8)
    drag(from, by: CGVector(dx: 260, dy: 2))
    picture("page-\(ask)-line")
    press(8, .maskCommand)  // ⌘C
    let words = NSPasteboard.general.string(forType: .string) ?? ""
    say(
      app.at == before && words.contains("first line"), "a drag along its first line",
      "it copied “\(words)”; \(by(before, app.at))")
  }
  if let at = need(app.spots()["page-button"], "a press on its \(button)") {
    let was = app.state()
    let before = app.at
    click(at)
    let state = app.state()
    say(
      app.at == before && !was.contains(then) && state.contains(then), "a press on its \(button)",
      "from \(was) to \(state); \(by(before, app.at))")
    picture("page-\(ask)-pressed")
  }
}

// 3. A double click, set to Zoom, then below to the others.

_ = app.ask("chat")
wait(1)
let small = app.at
if let empty = need(app.spots()["list-empty"], "a double click on the list's head, set to Zoom") {
  doubleClick(empty)
  let large = app.at
  say(
    large.width > small.width && large.height > small.height, "a double click on the list's head, set to Zoom",
    "from \(small.size) to \(large.size)")
  picture("zoomed")
  if let again = need(app.spots()["list-empty"], "a second one") {
    doubleClick(again)
    say(large != small && app.at == small, "a second one", "back to \(app.at)")
  }
}
if let plus = need(app.spots()["list-plus"], "a double click on the list's +") {
  let before = app.at
  doubleClick(plus)
  say(app.at == before, "a double click on the list's +", by(before, app.at))
}

// 4. The yellow light and the green one, and full screen.

if let yellow = need(light(app, kAXMinimizeButtonAttribute), "the yellow light") {
  click(middle(yellow))
  let gone = until(4) { !app.shown }
  picture("minimized")
  say(gone, "the yellow light", gone ? "the window went to the Dock" : "the window is still there")
  let pressed = pressDock()
  say(gone && pressed && until(4) { app.shown }, "the Dock's click on it", pressed ? "the window is \(app.shown ? "back" : "gone")" : "Ruddr isn't in the Dock")
}
if let green = need(light(app, kAXZoomButtonAttribute), "the green light") {
  let before = app.at
  let reach = "lights " + (app.state().split(separator: " ").first { $0.hasPrefix("lights=") }?.dropFirst(7) ?? "?")
  let heard = app.words.count
  click(middle(green))
  let full = until(8) { app.at.size == screen.frame.size && app.words.contains("lights 0.0") }
  wait(2)
  picture("full-screen")
  say(full, "the green light", "the window is \(app.at.size) of \(screen.frame.size); \(app.state())")
  // A strip of a toolbar's over the app's head would take this press.
  _ = app.ask("chat")
  if let plus = need(app.spots()["list-plus"], "in full screen, a press on the list's +") {
    click(plus)
    let state = app.state()
    say(state.contains("new=true"), "in full screen, a press on the list's +", state)
  }
  if let head = need(app.spots()["list-empty"], "a double click there") {
    doubleClick(head)
    say(app.at.size == screen.frame.size, "a double click there", "the window is \(app.at.size)")
  }
  press(3, [.maskCommand, .maskControl])  // ⌃⌘F
  let back = until(8) { app.at == before && app.words.last { $0.hasPrefix("lights") } != "lights 0.0" }
  wait(2)
  picture("after-full-screen")
  say(full && back, "leaving it", "the window is \(app.at), was \(before); \(app.state())")
  let now = lights(app)
  say(!now.contains(.null) && now == stood, "the lights after it, where they stood", stand(now))
  let told = app.words.dropFirst(heard).filter { $0.hasPrefix("lights") }
  say(
    told == ["lights 0.0", reach], "the name after it, back in one move",
    "from \(reach), the app was told \(told.joined(separator: ", then "))")
  dragStep(app, "then a drag on the list's +", "list-plus", moves: false)
  dragStep(app, "then a drag on the list's head's empty part", "list-empty", moves: true)
}

// 5. The red light, what still comes with the window closed, and the Dock.

/// Closes the window by its red light, and says whether it went and Ruddr
/// didn't.
func closeStep(_ app: App, _ step: String) -> Bool {
  guard app.shown, let red = need(light(app, kAXCloseButtonAttribute), step) else {
    if !app.shown { say(false, step, "no window was open") }
    return false
  }
  click(middle(red))
  let gone = until(4) { !app.shown }
  let state = app.state()
  let ok = gone && app.process.isRunning && state.contains("front=false")
  say(
    ok, step,
    "the window is \(gone ? "gone" : "still there"), Ruddr \(app.process.isRunning ? "runs on" : "ended"); \(state)")
  return ok
}

_ = app.ask("chat")
let open = app.state().split(separator: " ").first { $0.hasPrefix("chat=") } ?? "no chat"
let left = app.at
if closeStep(app, "the red light") {
  picture("closed")
  // App Nap takes an app some half a minute after its last window goes.
  let before = app.words.count
  for _ in 0..<60 {
    app.send("call \(Int(Date().timeIntervalSince1970 * 1000))")
    wait(1)
  }
  let late = app.words.dropFirst(before).filter { $0.hasPrefix("late ") }.compactMap { Int($0.dropFirst(5)) }
  say(
    late.count == 60 && (late.max() ?? .max) < 500, "a minute closed, the chat it showed calling each second",
    "\(late.count) of 60 would show, the latest \(late.max() ?? -1) ms after it was sent")
  let pressed = pressDock()
  let back = until(4) { app.shown }
  picture("back")
  let state = app.state()
  say(
    pressed && back && app.at == left && state.contains("\(open) "), "the Dock's click",
    "\(pressed ? "" : "Ruddr isn't in the Dock; ")the window is \(back ? "back at \(app.at), was \(left)" : "gone"); \(state)")
}

// 6. ⌘Q, with the window closed.

if closeStep(app, "the red light again, for ⌘Q") {
  NSRunningApplication(processIdentifier: app.process.processIdentifier)?.activate()
  wait(1)
  let ran = app.process.isRunning
  press(12, .maskCommand)  // ⌘Q
  let ended = until(8) { !app.process.isRunning }
  say(
    ran && ended && app.process.terminationStatus == 0, "⌘Q with the window closed",
    !ran ? "Ruddr had ended before the key" : ended ? "Ruddr ended, with \(app.process.terminationStatus)" : "Ruddr runs on")
} else {
  say(false, "⌘Q with the window closed", "the window wasn't closed, so the key wasn't pressed")
}
if app.process.isRunning { app.process.terminate() }

// 7. The other settings.

for (setting, word, right) in [
  ("Minimize", "went to the Dock", { (it: App, _: CGRect) in !it.shown && it.process.isRunning }),
  (
    "Fill", "filled the screen",
    { it, _ in
      let free = screen.visibleFrame.size
      return it.shown && it.at.width > free.width - 40 && it.at.height > free.height - 40
    }
  ),
  ("None", "stayed as it was", { it, before in it.shown && it.at == before }),
] as [(String, String, (App, CGRect) -> Bool)] {
  let it = start(setting)
  let step = "a double click on the list's head, set to \(setting)"
  if let empty = need(it.spots()["list-empty"], step) {
    let before = it.at
    doubleClick(empty)
    let ok = until(4) { right(it, before) }
    picture("double-click-\(setting.lowercased())")
    say(ok, step, ok ? "the window \(word)" : "the window is \(it.shown ? "at \(it.at), was \(before)" : "gone")")
  }
  it.process.terminate()
  it.process.waitUntilExit()
}

print(failed == 0 ? "every step ok" : "\(failed) NO")
exit(failed == 0 ? 0 : 1)
