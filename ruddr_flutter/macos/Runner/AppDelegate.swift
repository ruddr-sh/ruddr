import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  /// Keeps macOS from slowing the app while no window of it shows (App
  /// Nap), as long as it runs: your agents' calls come then too. The Mac
  /// itself still sleeps when it would.
  private let awake = ProcessInfo.processInfo.beginActivity(
    options: .userInitiatedAllowingIdleSystemSleep,
    reason: "Your agents' calls come with the window closed.")

  /// The red light closes the window and leaves Ruddr in the Dock
  /// (platform.md, *A Mac's window*); ⌘Q quits. The window is kept, with
  /// all it shows (MainMenu.xib keeps it, `releasedWhenClosed` off).
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return false
  }

  /// The Dock's click, or opening Ruddr again, brings a closed window back
  /// where it was. AppKit itself brings a minimized one.
  override func applicationShouldHandleReopen(
    _ sender: NSApplication, hasVisibleWindows flag: Bool
  ) -> Bool {
    if let window = mainFlutterWindow, !window.isVisible, !window.isMiniaturized {
      window.makeKeyAndOrderFront(nil)
    }
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}
