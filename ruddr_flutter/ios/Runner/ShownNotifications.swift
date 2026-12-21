import Flutter
import UserNotifications

/// Takes a call's notification down by the id the app keeps it by (S551):
/// `ruddr/notifications`' `remove`, given that id. flutter_local_notifications
/// takes one down by its request's identifier, the id itself for one the
/// app posted, but a call's push shows under the identifier APNs gave it,
/// with the app's id among its keys (RuddrPush, PushNote's `Shown.kept`).
/// So each shown under that id goes, whichever posted it.
enum ShownNotifications {
  private static let channel = "ruddr/notifications"

  static func register(with registrar: FlutterPluginRegistrar) {
    FlutterMethodChannel(name: channel, binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in
        guard call.method == "remove", let id = call.arguments as? Int else {
          result(FlutterMethodNotImplemented)
          return
        }
        remove(id) { result(nil) }
      }
  }

  private static func remove(_ id: Int, then done: @escaping () -> Void) {
    let center = UNUserNotificationCenter.current()
    center.getDeliveredNotifications { shown in
      let ids = shown.compactMap { notification -> String? in
        let kept = notification.request.content.userInfo["NotificationId"]
        return (kept as? NSNumber)?.intValue == id ? notification.request.identifier : nil
      }
      center.removeDeliveredNotifications(withIdentifiers: ids)
      DispatchQueue.main.async(execute: done)
    }
  }
}
