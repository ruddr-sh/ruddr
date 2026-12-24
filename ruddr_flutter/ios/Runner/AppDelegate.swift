import Flutter
import UIKit
import UserNotifications

/// The app's delegate on an iPhone (S548): the notification centre's too,
/// so that the calls' notifications the app posts show and open it as on
/// Android (calls.md, *A42's answers*), and the runner's own channels, the
/// local network's ask (LocalNetworkAsk), the calls' notifications'
/// take-down (ShownNotifications), the network's changes (NetworkChanges)
/// and the web views' way to the PC's localhost (LocalhostProxy, S552), on
/// the engine's.
@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "LocalNetworkAsk") {
      LocalNetworkAsk.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ShownNotifications") {
      ShownNotifications.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "NetworkChanges") {
      NetworkChanges.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "LocalhostProxy") {
      LocalhostProxy.register(with: registrar)
    }
  }
}
