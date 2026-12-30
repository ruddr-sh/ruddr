import Flutter
import UIKit
import UserNotifications

/// The app's delegate on an iPhone (S548): the notification centre's too,
/// so that the calls' notifications the app posts show and open it as on
/// Android (calls.md, *A42's answers*), and the runner's own channels, the
/// local network's ask (LocalNetworkAsk), the calls' notifications'
/// take-down (ShownNotifications), the network's changes (NetworkChanges),
/// whether you copied a picture (CopiedPicture), how the iPhone writes the time
/// of day (SystemHours) and the web views' way to the PC's localhost
/// (LocalhostProxy, S552), on the engine's.
@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    keepOutOfBackups()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// Has the folders the app keeps what you sent in, while it waits for your
  /// computer (kept_sends.dart), and your chats as you last saw them
  /// (phone_copy.dart), stay out of the iPhone's backups (A515; A619).
  private func keepOutOfBackups() {
    let files = FileManager.default
    guard
      let support = files.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
    else { return }
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    for name in ["ruddr/unsent", "ruddr/chats"] {
      var folder = support.appendingPathComponent(name, isDirectory: true)
      try? files.createDirectory(at: folder, withIntermediateDirectories: true)
      try? folder.setResourceValues(values)
    }
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "KeyboardPull") {
      KeyboardPull.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "LocalNetworkAsk") {
      LocalNetworkAsk.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ShownNotifications") {
      ShownNotifications.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "NetworkChanges") {
      NetworkChanges.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "CopiedPicture") {
      CopiedPicture.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SystemHours") {
      SystemHours.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ScanCamera") {
      ScanCamera.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "LocalhostProxy") {
      LocalhostProxy.register(with: registrar)
    }
  }
}
