import Cocoa
import FlutterMacOS
import window_manager

// The window's head on a Mac (platform.md, *A Mac's window*; design page
// 105; A404). The app draws under the title bar, up to the window's top,
// and macOS puts its own three lights over the head at the top left,
// where it puts them in any window with a unified toolbar.

/// Dresses the app's window with an empty unified toolbar, whose height
/// centres the lights on the app's head, and answers the app on
/// `ruddr/window` (`lib/src/shell/mac_window.dart`): `lights`, how far they
/// reach, which it also tells as full screen takes them away and brings
/// them back, and `doubleClick`. The toolbar stays through full screen: one
/// taken away as it starts and given back as it ends left the lights where
/// a plain title bar has them (macOS 26.7; A442).
final class WindowHead: NSObject {
  private unowned let window: NSWindow
  private let channel: FlutterMethodChannel

  /// Dresses [window], whose view the app draws in is already its content.
  init(of window: NSWindow, messenger: FlutterBinaryMessenger) {
    self.window = window
    channel = FlutterMethodChannel(name: "ruddr/window", binaryMessenger: messenger)
    super.init()
    let toolbar = NSToolbar(identifier: "sh.ruddr.head")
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

  /// How far they reached as the window went into full screen, which is
  /// where they come back.
  private var reached = 0.0

  private var reach: Double {
    guard let zoom = window.standardWindowButton(.zoomButton) else { return 0 }
    window.layoutIfNeeded()
    return Double(zoom.convert(zoom.bounds, to: nil).maxX)
  }

  @objc private func willEnterFullScreen() {
    reached = reach
  }

  /// The lights come back as the window leaves full screen, so what follows
  /// them moves with it.
  @objc private func willExitFullScreen() {
    channel.invokeMethod("lights", arguments: reached)
  }

  @objc private func tellLights() {
    channel.invokeMethod("lights", arguments: lights)
  }

  /// Does what a double click on a title bar does on this Mac, as its
  /// Desktop & Dock settings say: Minimize, Fill (macOS 15 and later), Zoom
  /// or nothing. AppKit says which, by names that aren't public, as its Fill
  /// isn't; Firefox goes by the same ones. Its title bar can't be handed the
  /// click instead: it takes one of ours on macOS 27, not on 26. Nothing in
  /// full screen, where no title bar shows.
  private func doubleClick() {
    guard !isFullScreen else { return }
    let fill = NSSelectorFromString("_zoomFill:")
    if says("_shouldMiniaturizeOnDoubleClick") {
      window.performMiniaturize(nil)
    } else if says("_shouldFillOnDoubleClick"), window.responds(to: fill) {
      window.perform(fill, with: nil)
    } else if says("_shouldZoomOnDoubleClick") {
      window.performZoom(nil)
    }
  }

  /// AppKit's yes to [question], one of `NSWindow`'s own; no where this
  /// macOS doesn't have it.
  private func says(_ question: String) -> Bool {
    let windows = NSWindow.self as AnyObject
    guard windows.responds(to: NSSelectorFromString(question)) else { return false }
    return windows.value(forKey: question) as? Bool ?? false
  }
}

extension WindowManager {
  /// Has macOS hide the head's toolbar with the menu bar in full screen,
  /// where it would be a strip over the app's own head. Only the window's
  /// delegate is asked, and window_manager is it.
  @objc(window:willUseFullScreenPresentationOptions:)
  public func window(
    _ window: NSWindow,
    willUseFullScreenPresentationOptions proposedOptions: NSApplication.PresentationOptions
  ) -> NSApplication.PresentationOptions {
    proposedOptions.union(.autoHideToolbar)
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
