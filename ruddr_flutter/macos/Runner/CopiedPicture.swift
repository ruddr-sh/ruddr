import Cocoa
import FlutterMacOS

/// Whether what you copied is a picture, for a box's menu to offer Paste
/// (`lib/src/shell/composer_images.dart`; A644): on `ruddr/clipboard`,
/// `holdsPicture` answers it by the kind of what's there, reading none of it.
enum CopiedPicture {
  static func start(on messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "ruddr/clipboard", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "holdsPicture":
        result(NSPasteboard.general.canReadObject(forClasses: [NSImage.self], options: nil))
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
