import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  /// The notification you tapped to start the app is told here, before
  /// anything of it is drawn, whether the app posted it or RuddrPush showed it
  /// from a push: the window's first root asks for what it keeps (A614).
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    ShownNotifications.startedBy =
      connectionOptions.notificationResponse?.notification.request.content
      .userInfo["payload"] as? String
    super.scene(scene, willConnectTo: session, options: connectionOptions)
  }
}
