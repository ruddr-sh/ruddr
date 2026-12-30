import Cocoa
import FlutterMacOS

/// Whether this Mac writes the time of day as 14:31, or 2:31 PM, as Language
/// & Region has it, of which Flutter's engine tells no change on a Mac
/// (`lib/src/shell/system_hours.dart`). On `ruddr/hours`, `twentyFour`
/// answers it, and tells the app as you change it.
final class SystemHours: NSObject {
  private let channel: FlutterMethodChannel

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "ruddr/hours", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "twentyFour":
        result(Self.twentyFour)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    NotificationCenter.default.addObserver(
      self, selector: #selector(changed),
      name: NSLocale.currentLocaleDidChangeNotification, object: nil)
  }

  /// An hour's own format has a mark for AM and PM in 12 hours alone.
  private static var twentyFour: Bool {
    let format = DateFormatter.dateFormat(
      fromTemplate: "j", options: 0, locale: .autoupdatingCurrent)
    return format?.contains("a") != true
  }

  /// Told on whichever thread changed it.
  @objc private func changed() {
    DispatchQueue.main.async { [channel] in
      channel.invokeMethod("twentyFour", arguments: Self.twentyFour)
    }
  }
}
