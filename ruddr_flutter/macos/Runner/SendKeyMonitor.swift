import Carbon.HIToolbox
import Cocoa
import FlutterMacOS
import WebKit

// ⌘+Enter inside a page's own view (navigation.md, *Keys for what's used
// most*; L356): the window reads it from the key itself, never from the
// page's script, which could send your notes without you. The web view's
// plugin comes from pub and stays as it is, so the app's own runner reads
// the key, as WebView2's host does on Windows (L355). A key a script
// raises is the page's own event and never comes here.

/// Reads each real ⌘+Enter pressed in the app's windows, before any view
/// has it, and takes it while a page's web view has the focus and the app
/// said that view takes it (`take` on `ruddr/send_key`): the page never
/// sees it then, and the app hears `pressed` with the view's id, once a
/// press, its repeats taken too. Any other view, a site's among them, and
/// a page with none of your notes waiting, keep the key.
final class SendKeyMonitor {
  private static var running: SendKeyMonitor?

  /// Starts reading the key, telling the app on [channel], the app's
  /// channel into its runner, which hands it each `take`
  /// (MainFlutterWindow).
  static func start(channel: FlutterMethodChannel) -> SendKeyMonitor {
    let monitor = SendKeyMonitor(channel: channel)
    running = monitor
    return monitor
  }

  private let channel: FlutterMethodChannel

  /// The views that take the key, by the ids the app's controllers give.
  private var taking = Set<String>()

  private var monitor: Any?

  private init(channel: FlutterMethodChannel) {
    self.channel = channel
    monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
      self?.heard(event) ?? event
    }
  }

  /// Has the view [arguments] names take the key from its page, or leave
  /// it to the page, as the app's `take` says.
  func take(_ arguments: Any?, result: FlutterResult) {
    guard let arguments = arguments as? [String: Any],
      let view = arguments["view"] as? String,
      let takes = arguments["takes"] as? Bool
    else {
      result(FlutterMethodNotImplemented)
      return
    }
    if takes {
      taking.insert(view)
    } else {
      taking.remove(view)
    }
    result(nil)
  }

  /// The event on to its window, or nothing once it's taken.
  private func heard(_ event: NSEvent) -> NSEvent? {
    guard Self.isSendKey(event),
      let view = Self.idOfWebView(focusedIn: event.window),
      taking.contains(view)
    else { return event }
    if !event.isARepeat {
      channel.invokeMethod("pressed", arguments: ["view": view])
    }
    return nil
  }

  /// Whether [event] is ⌘+Enter, ⌘ alone held: Return or the keypad's Enter.
  private static func isSendKey(_ event: NSEvent) -> Bool {
    let held = event.modifierFlags.intersection([.command, .shift, .option, .control])
    return held == .command
      && (event.keyCode == UInt16(kVK_Return) || event.keyCode == UInt16(kVK_ANSI_KeypadEnter))
  }

  /// The id of the web view with the focus in [window], the one its
  /// controller gives the app, if a web view has it: the plugin's
  /// `InAppWebView.id` (flutter_inappwebview_macos 1.1.2), the keeping's id
  /// for a view kept alive, as every page's is. The plugin keeps it
  /// internal, so it is read by its label.
  private static func idOfWebView(focusedIn window: NSWindow?) -> String? {
    var responder = window?.firstResponder as? NSView
    while let view = responder, !(view is WKWebView) {
      responder = view.superview
    }
    guard let webView = responder else { return nil }
    guard let id = Mirror(reflecting: webView).children.first(where: { $0.label == "id" })
    else { return nil }
    let value = Mirror(reflecting: id.value)
    if value.displayStyle != .optional { return "\(id.value)" }
    guard let some = value.children.first else { return nil }
    return "\(some.value)"
  }
}
