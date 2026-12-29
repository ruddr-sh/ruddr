import Flutter
import Network

/// Tells the app, while it listens, each time the phone's network changes
/// (A435), as MainActivity's tells it on Android: another Wi-Fi, mobile data
/// in a Wi-Fi's place or a Wi-Fi in its, a tailnet coming up; and that it
/// has no network at all (L673), as the app starts to listen or since.
final class NetworkChanges: NSObject, FlutterStreamHandler {
  private static let channel = "ruddr/network"

  /// What it tells of a phone with no network; each change tells nil.
  private static let none = "none"

  private var monitor: NWPathMonitor?

  /// The channel holds the one that tells it.
  static func register(with registrar: FlutterPluginRegistrar) {
    FlutterEventChannel(name: channel, binaryMessenger: registrar.messenger())
      .setStreamHandler(NetworkChanges())
  }

  func onListen(
    withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    monitor?.cancel()
    let monitor = NWPathMonitor()
    // The first path iOS gives is where the phone stands as the app
    // listens, no change.
    var at: NWPath?
    monitor.pathUpdateHandler = { path in
      let was = at
      at = path
      if path.status == .unsatisfied {
        if was?.status != .unsatisfied { events(NetworkChanges.none) }
        return
      }
      guard let was, path != was, path.status == .satisfied else { return }
      events(nil)
    }
    monitor.start(queue: .main)
    self.monitor = monitor
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    monitor?.cancel()
    monitor = nil
    return nil
  }
}
