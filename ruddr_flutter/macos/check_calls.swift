// Drives a Mac's own notifications as you would, and says what each step
// did (A405; check_calls.sh builds and starts it): macOS's question whether
// Ruddr may notify, a call's banner, a click on it, and its leaving once
// you answered.
//
// What macOS shows of them is in Notification Center's own windows, which it
// reads and presses by accessibility. What only the app knows, it asks it
// (integration_test/system_calls.dart).
import ApplicationServices
import Cocoa

setvbuf(stdout, nil, _IOLBF, 0)

/// Notification Center, which asks macOS's question and shows each banner.
var center: NSRunningApplication? {
  NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.notificationcenterui")
    .first
}

/// Everything Notification Center has on the screen, each before what's in
/// it.
func notices() -> [AXUIElement] {
  guard let center else { return [] }
  var all: [AXUIElement] = []
  func visit(_ element: AXUIElement) {
    all.append(element)
    for child in value(element, kAXChildrenAttribute) as? [AXUIElement] ?? [] { visit(child) }
  }
  visit(AXUIElementCreateApplication(center.processIdentifier))
  return all
}

/// The words on [element] itself.
func words(_ element: AXUIElement) -> String {
  [kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute].compactMap {
    value(element, $0) as? String
  }.joined(separator: " · ")
}

/// The innermost thing Notification Center shows that says [text].
func notice(_ text: String) -> AXUIElement? { notices().last { words($0).contains(text) } }

/// What [element] does, by the name it gives each: a notification's own
/// buttons are its actions until the pointer rests on it.
func actions(_ element: AXUIElement) -> [(name: String, says: String)] {
  var names: CFArray?
  AXUIElementCopyActionNames(element, &names)
  return (names as? [String] ?? []).map { name in
    var says: CFString?
    AXUIElementCopyActionDescription(element, name as CFString, &says)
    return (name, says as String? ?? "")
  }
}

/// Presses what says exactly [text] in Notification Center: an action, or a
/// button.
func pressNotice(_ text: String) -> Bool {
  for element in notices() {
    if let action = actions(element).first(where: { $0.says == text }) {
      return AXUIElementPerformAction(element, action.name as CFString) == .success
    }
    if words(element).components(separatedBy: " · ").contains(text) {
      click(middle(frame(element)))
      return true
    }
  }
  return false
}

/// Keeps what Notification Center shows, for a step that didn't find what it
/// presses.
func keepNotices(_ name: String) {
  let lines = notices().map {
    "\(value($0, kAXRoleAttribute) as? String ?? "?") [\(words($0))] \(actions($0).map(\.says)) \(frame($0))"
  }
  try? lines.joined(separator: "\n").write(
    to: folder.appendingPathComponent("\(name).txt"), atomically: true, encoding: .utf8)
}

/// Brings Finder in front of the app, and says whether the app knows. The
/// pointer moves first, as it does with somebody at the Mac: nobody has
/// touched a runner since it started.
func behind(_ app: App, _ step: String) {
  move(CGPoint(x: 400, y: 400))
  move(CGPoint(x: 420, y: 420))
  NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first?.activate()
  let told = until(10) { app.state().contains("front=false") }
  say(told, step, app.state())
}

/// The check's title, as its notification says it over nothing else.
let title = "Observações screen"

print("may post events: \(AXIsProcessTrusted()) · may picture the screen: \(CGPreflightScreenCaptureAccess())")
let runs = until(30) { center != nil }
say(runs, "Notification Center runs", runs ? "it's on" : "it's off, so macOS can show nothing")
if !runs { exit(1) }
let app = App(mark: "A405 ")
let ready = until(60) { app.words.contains("ready") && app.shown }
say(ready, "the app starts", "its window at \(app.at)")
if !ready {
  picture("no-window")
  app.process.terminate()
  exit(1)
}
wait(3)

// 1. macOS's question: none as the app starts, one as the first call comes.

let early = notice("Ruddr") != nil
picture("started")
say(!early, "no question as Ruddr starts", early ? "macOS asks already" : "macOS asks nothing")
behind(app, "Finder in front")
_ = app.ask("call")
let asked = until(15) { notice("Ruddr") != nil }
picture("asked")
keepNotices("asked")
say(asked && notice(title) == nil, "the first call has macOS ask", asked ? "it asks" : "it asks nothing")

// 2. Allowed, the call that asked shows.

var allowed = pressNotice("Allow")
if !allowed, pressNotice("Options") {
  wait(1)
  picture("options")
  keepNotices("options")
  allowed = pressNotice("Allow")
}
say(allowed, "Allow is pressed", allowed ? "pressed" : "there is none to press; asked.txt says what there is")
let came = until(15) { notice(title) != nil }
picture("banner")
keepNotices("banner")
say(
  came && notice("Ready to check") != nil, "the call that asked shows",
  notice(title).map { "it says \(words($0))" } ?? "nothing shows")

// 3. A click on it.

if let banner = need(notice(title), "a click on the banner") {
  let before = app.state()
  click(middle(frame(banner)))
  let opened = until(10) { app.state().contains("chat=the-check check=open front=true") }
  picture("opened")
  say(
    opened && before.contains("chat=another") && app.shown, "a click on the banner",
    "from \(before) to \(app.state())")
}

// 4. A second call, which leaves once it's answered elsewhere, with no
// second question.

behind(app, "Finder in front again")
_ = app.ask("call")
let again = until(15) { notice(title) != nil }
picture("again")
say(again, "a second call shows, unasked", again ? "it shows" : "nothing shows")
_ = app.ask("answer")
let left = until(10) { notice(title) == nil }
picture("answered")
say(again && left, "answered elsewhere, it leaves", left ? "it's gone" : "it's still there")

app.process.terminate()
print(failed == 0 ? "every step ok" : "\(failed) NO")
exit(failed == 0 ? 0 : 1)
