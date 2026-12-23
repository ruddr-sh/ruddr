import Cocoa
import FlutterMacOS

// The window's head on a Mac (platform.md, *A Mac's window*; design page
// 105; A404). The app draws under the title bar, up to the window's top,
// and macOS puts its own three lights over the head at the top left,
// where it puts them in any window with a unified toolbar.

/// Dresses the app's window with an empty unified toolbar, whose height
/// centres the lights on the app's head, and answers the app on
/// `ruddr/window` (`lib/src/shell/mac_window.dart`): `lights`, how far they
/// reach, which it also tells as full screen takes them away and brings
/// them back, and `doubleClick`.
final class WindowHead: NSObject {
  private unowned let window: NSWindow
  private let channel: FlutterMethodChannel
  private let toolbar = NSToolbar(identifier: "sh.ruddr.head")

  /// Dresses [window], whose view the app draws in is already its content.
  init(of window: NSWindow, messenger: FlutterBinaryMessenger) {
    self.window = window
    channel = FlutterMethodChannel(name: "ruddr/window", binaryMessenger: messenger)
    super.init()
    toolbar.allowsUserCustomization = false
    window.toolbarStyle = .unified
    window.titlebarSeparatorStyle = .none
    window.toolbar = toolbar
    if let content = window.contentView {
      let keep = HeadKeep(frame: content.bounds)
      keep.autoresizingMask = [.width, .height]
      content.addSubview(keep, positioned: .below, relativeTo: nil)
    }
    channel.setMethodCallHandler { [weak self] call, result in
      switch (call.method, self) {
      case ("lights", let head?):
        result(head.lights)
      case ("doubleClick", let head?):
        head.doubleClick()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    hear(NSWindow.willEnterFullScreenNotification, #selector(willEnterFullScreen))
    hear(NSWindow.didEnterFullScreenNotification, #selector(tellLights))
    hear(NSWindow.willExitFullScreenNotification, #selector(willExitFullScreen))
    hear(NSWindow.didExitFullScreenNotification, #selector(tellLights))
    // A window closed in full screen comes back out of it.
    hear(NSWindow.didBecomeKeyNotification, #selector(tellLights))
  }

  private func hear(_ name: Notification.Name, _ told: Selector) {
    NotificationCenter.default.addObserver(self, selector: told, name: name, object: window)
  }

  private var isFullScreen: Bool { window.styleMask.contains(.fullScreen) }

  /// How far from the window's left edge the last light reaches, where
  /// AppKit placed it; 0 in full screen, where it's with the menu bar.
  private var lights: Double {
    isFullScreen ? 0 : reach
  }

  private var reach: Double {
    guard let zoom = window.standardWindowButton(.zoomButton) else { return 0 }
    window.layoutIfNeeded()
    return Double(zoom.convert(zoom.bounds, to: nil).maxX)
  }

  /// In full screen an empty toolbar would be a strip of its own over the
  /// app's head, so the window has none there.
  @objc private func willEnterFullScreen() {
    window.toolbar = nil
  }

  /// The lights come back as the window leaves full screen, so what follows
  /// them moves with it.
  @objc private func willExitFullScreen() {
    window.toolbar = toolbar
    channel.invokeMethod("lights", arguments: reach)
  }

  @objc private func tellLights() {
    channel.invokeMethod("lights", arguments: lights)
  }

  /// What a double click on a title bar does on this Mac, as its Desktop &
  /// Dock settings say: the title bar's own view reads them, so it's handed
  /// the end of one, level with the lights, where it takes one. Nothing in
  /// full screen, where no title bar shows.
  private func doubleClick() {
    guard !isFullScreen,
      let close = window.standardWindowButton(.closeButton),
      let end = NSEvent.mouseEvent(
        with: .leftMouseUp,
        location: NSPoint(
          x: window.frame.width / 2,
          y: close.convert(close.bounds, to: nil).midY),
        modifierFlags: [],
        timestamp: ProcessInfo.processInfo.systemUptime,
        windowNumber: window.windowNumber,
        context: nil,
        eventNumber: 0,
        clickCount: 2,
        pressure: 0)
    else { return }
    close.superview?.mouseUp(with: end)
  }
}

/// An empty control as large as the window, under the app's own view, for
/// AppKit alone. macOS moves a window from anywhere under its title bar and
/// its toolbar but where a control stands, and asks no view of ours first:
/// the app's buttons there are none to it. With this one, only the app
/// moves the window, from an empty part of a head (`WindowDrag`). It draws
/// nothing and takes no press, no Tab, no focus and no accessibility
/// element.
private final class HeadKeep: NSControl {
  // Yes here and no when asked, both on purpose: with this false, macOS
  // drags the window by its top 66 again (measured on 27.0.1).
  override var acceptsFirstResponder: Bool { true }
  override func becomeFirstResponder() -> Bool { false }
  override var canBecomeKeyView: Bool { false }
  override func hitTest(_ point: NSPoint) -> NSView? { nil }
  override func isAccessibilityElement() -> Bool { false }
}
