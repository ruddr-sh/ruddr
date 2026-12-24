import Cocoa
import FlutterMacOS

/// The Ruddr in an Applications folder, as the one you opened from elsewhere
/// installs it there (A408; `lib/src/shell/mac_install.dart`, which holds
/// the rules): opened in its place, and quit before a newer one takes it.
enum InstalledCopy {
  /// The Ruddrs that run from [app], a path, this one never among them.
  private static func running(from app: String) -> [NSRunningApplication] {
    let place = URL(fileURLWithPath: app).standardizedFileURL
    return NSRunningApplication.runningApplications(
      withBundleIdentifier: Bundle.main.bundleIdentifier ?? ""
    ).filter { $0 != .current && $0.bundleURL?.standardizedFileURL == place }
  }

  /// Opens the app at the path [arguments] names, in front: the one that
  /// runs from there, else a new one beside this one, which macOS would
  /// bring to the front in its place, being the same app to it.
  static func open(_ arguments: Any?, result: @escaping FlutterResult) {
    guard let app = arguments as? String else {
      return result(FlutterMethodNotImplemented)
    }
    if let there = running(from: app).first {
      if #available(macOS 14.0, *) { NSApp.yieldActivation(to: there) }
      there.activate(options: [.activateAllWindows])
      return result(nil)
    }
    let opening = NSWorkspace.OpenConfiguration()
    opening.createsNewApplicationInstance = true
    NSWorkspace.shared.openApplication(
      at: URL(fileURLWithPath: app), configuration: opening
    ) { _, error in
      DispatchQueue.main.async {
        result(error.map {
          FlutterError(code: "open", message: $0.localizedDescription, details: nil)
        })
      }
    }
  }

  /// Asks each one that runs from the `app` of [arguments] to quit, as ⌘Q
  /// does, and answers whether none runs from there within its `within`, in
  /// milliseconds.
  static func quit(_ arguments: Any?, result: @escaping FlutterResult) {
    guard let asked = arguments as? [String: Any], let app = asked["app"] as? String,
      let within = asked["within"] as? Int
    else {
      return result(FlutterMethodNotImplemented)
    }
    let end = Date(timeIntervalSinceNow: Double(within) / 1000)
    running(from: app).forEach { $0.terminate() }
    func look() {
      if running(from: app).isEmpty { return result(true) }
      if Date() >= end { return result(false) }
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.1, execute: look)
    }
    look()
  }
}
