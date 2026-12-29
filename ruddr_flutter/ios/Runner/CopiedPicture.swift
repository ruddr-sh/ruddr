import Flutter
import UIKit

/// Whether what you copied is a picture, for a box's menu to offer Paste
/// (`lib/src/shell/composer_images.dart`; A644). An iPhone asks you before an
/// app reads what another copied, and never for the kind it is, which is all
/// that `holdsPicture` on `ruddr/clipboard` looks at.
final class CopiedPicture: NSObject, FlutterPlugin {
  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "ruddr/clipboard", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(CopiedPicture(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "holdsPicture":
      result(UIPasteboard.general.hasImages)
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
