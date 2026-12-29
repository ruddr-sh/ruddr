import Cocoa
import FlutterMacOS

/// Whether this Mac asks for less motion, its Reduce motion under
/// Accessibility, which Flutter's engine doesn't say on a Mac
/// (`lib/src/theme/reduced_motion.dart`). On `ruddr/motion`, `reduced`
/// answers it, and tells the app as you change it.
final class SystemMotion: NSObject {
  private let channel: FlutterMethodChannel

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "ruddr/motion", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "reduced":
        result(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    // The workspace's own center tells of it, and of its other display options.
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(changed),
      name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
  }

  @objc private func changed() {
    channel.invokeMethod(
      "reduced", arguments: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
  }
}
