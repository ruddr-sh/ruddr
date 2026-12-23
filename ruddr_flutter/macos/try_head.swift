// Tries, in windows of its own, the ways a window with an empty unified
// toolbar can go through full screen, and says how its lights stood through
// each (A442; check_window.sh runs it after the app's own check). The app
// has the first way (Runner/WindowHead.swift). It judges nothing: its lines
// are what another way would be chosen by, should the app's own fail.
import Cocoa

setvbuf(stdout, nil, _IOLBF, 0)
let folder = URL(fileURLWithPath: CommandLine.arguments[1])

enum Way: String, CaseIterable {
  case kept = "kept, hidden by macOS with the menu bar"
  case keptShown = "kept, as macOS shows it"
  case hiddenToTheEnd = "hidden, shown as full screen ends"
  case hiddenPastTheEnd = "hidden, shown once it has ended"
  case goneToTheEnd = "taken away, given back as full screen ends"
  case gonePastTheEnd = "taken away, given back once it has ended"
  case goneToTheStart = "taken away, given back once in full screen, hidden by macOS with the menu bar"
}

func wait(_ seconds: Double) { RunLoop.current.run(until: Date(timeIntervalSinceNow: seconds)) }

final class Try: NSObject, NSWindowDelegate {
  let way: Way
  let window: NSWindow
  private let toolbar = NSToolbar(identifier: "try.head")
  private(set) var inside = false
  private(set) var ended = false
  private var leaving: Date?
  private var stood: [String] = []

  init(_ way: Way) {
    self.way = way
    // As window_manager and WindowHead dress the app's.
    window = NSWindow(
      contentRect: NSRect(x: 80, y: 120, width: 760, height: 460),
      styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
      backing: .buffered, defer: false)
    super.init()
    window.isReleasedWhenClosed = false
    window.titleVisibility = .hidden
    window.titlebarAppearsTransparent = true
    window.toolbarStyle = .unified
    window.titlebarSeparatorStyle = .none
    window.toolbar = toolbar
    window.collectionBehavior = .fullScreenPrimary
    window.contentView?.wantsLayer = true
    window.contentView?.layer?.backgroundColor = NSColor.systemTeal.cgColor
    window.delegate = self
  }

  /// Where the lights stand from the window's top left: the first's left
  /// edge, the last's right, and their centre.
  var lights: String {
    guard let first = window.standardWindowButton(.closeButton),
      let last = window.standardWindowButton(.zoomButton)
    else { return "none" }
    let start = first.convert(first.bounds, to: nil)
    let end = last.convert(last.bounds, to: nil)
    let top = (first.window ?? window).frame.height - start.midY
    let away = first.window === window ? "" : " in \(first.window.map { "\(type(of: $0))" } ?? "no window")"
    return "x \(Int(start.minX.rounded())) to \(Int(end.maxX.rounded())), centred \(Int(top.rounded()))\(away)"
  }

  /// Notes where the lights stand on every frame from the end's start on,
  /// each place once.
  func watch() {
    guard let leaving else { return }
    let now = lights
    if stood.last?.hasSuffix(now) != true {
      stood.append("\(Int(Date().timeIntervalSince(leaving) * 1000)) ms: \(now)")
    }
  }

  var wayBack: String { stood.joined(separator: "; ") }

  func window(
    _ window: NSWindow, willUseFullScreenPresentationOptions options: NSApplication.PresentationOptions
  ) -> NSApplication.PresentationOptions {
    way == .kept || way == .goneToTheStart ? options.union(.autoHideToolbar) : options
  }

  func windowWillEnterFullScreen(_ notification: Notification) {
    switch way {
    case .kept, .keptShown: break
    case .hiddenToTheEnd, .hiddenPastTheEnd: toolbar.isVisible = false
    case .goneToTheEnd, .gonePastTheEnd, .goneToTheStart: window.toolbar = nil
    }
  }

  func windowDidEnterFullScreen(_ notification: Notification) {
    if way == .goneToTheStart { window.toolbar = toolbar }
    inside = true
  }

  func windowWillExitFullScreen(_ notification: Notification) {
    if way == .hiddenToTheEnd { toolbar.isVisible = true }
    if way == .goneToTheEnd { window.toolbar = toolbar }
    leaving = Date()
    watch()
  }

  func windowDidExitFullScreen(_ notification: Notification) {
    if way == .hiddenPastTheEnd { toolbar.isVisible = true }
    if way == .gonePastTheEnd { window.toolbar = toolbar }
    ended = true
  }
}

func until(_ seconds: Double, _ each: () -> Void = {}, _ is_: () -> Bool) -> Bool {
  let end = Date(timeIntervalSinceNow: seconds)
  while Date() < end {
    each()
    if is_() { return true }
    wait(1.0 / 60)
  }
  return is_()
}

func picture(_ name: String) {
  let shot = Process()
  shot.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
  shot.arguments = ["-x", folder.appendingPathComponent("\(name).png").path]
  try? shot.run()
  shot.waitUntilExit()
}

let app = NSApplication.shared
app.setActivationPolicy(.regular)
app.finishLaunching()
app.activate(ignoringOtherApps: true)

for (n, way) in Way.allCases.enumerated() {
  print("== \(way.rawValue)")
  let it = Try(way)
  it.window.makeKeyAndOrderFront(nil)
  wait(0.5)
  let before = it.lights
  print("before: \(before)")
  it.window.toggleFullScreen(nil)
  guard until(8, {}, { it.inside }) else {
    print("it never went into full screen")
    it.window.close()
    continue
  }
  wait(1)
  picture("way-\(n + 1)-inside")
  // macOS puts a toolbar it shows there in a window of its own.
  let strips = app.windows.filter { $0 !== it.window && $0.isVisible && $0.alphaValue > 0 }
  print("inside: lights \(it.lights); over it: \(strips.isEmpty ? "nothing" : strips.map { "\(type(of: $0)) \($0.frame)" }.joined(separator: ", "))")
  it.window.toggleFullScreen(nil)
  let left = until(8, it.watch) { it.ended }
  _ = until(1, it.watch) { false }
  print("coming back: \(it.wayBack)")
  print("after: \(it.lights)\(it.lights == before ? ", as before" : ", moved")\(left ? "" : "; it never left full screen")")
  picture("way-\(n + 1)-after")
  it.window.close()
  wait(0.3)
}
