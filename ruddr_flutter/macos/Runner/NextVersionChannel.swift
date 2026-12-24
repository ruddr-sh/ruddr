import FlutterMacOS
import NextVersion

/// Ruddr's next version, as the app's Reopen asks for it (A409;
/// `lib/src/shell/mac_next_version.dart`): on `ruddr/next_version`, `look`
/// has Sparkle look now and from now on, which only an installed app asks
/// for; `waits` tells the app of the version that waits, or none; and `open`
/// puts it in and opens it, answered only when this app still runs, since
/// macOS ends it for the new one.
@MainActor
enum NextVersionChannel {
  private static var next: NextVersion?

  static func start(on messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "ruddr/next_version", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "look":
        let next = next ?? NextVersion { waits in
          channel.invokeMethod(
            "waits",
            arguments: waits.map {
              ["number": $0.number, "version": $0.version, "brings": $0.brings]
            })
        }
        Self.next = next
        do {
          try next.look()
          result(nil)
        } catch {
          result(FlutterError(code: "look", message: error.localizedDescription, details: nil))
        }
      case "open":
        guard let next else { return result(nil) }
        next.open { result(nil) }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
