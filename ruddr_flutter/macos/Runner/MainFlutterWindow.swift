import Cocoa
import FlutterMacOS
import ServerLoginItem
import UserNotifications
import window_manager

class MainFlutterWindow: NSWindow {
  private var head: WindowHead?
  private var motion: SystemMotion?
  private var hours: SystemHours?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    hearApp(on: flutterViewController.engine.binaryMessenger)
    head = WindowHead(of: self, messenger: flutterViewController.engine.binaryMessenger)
    motion = SystemMotion(messenger: flutterViewController.engine.binaryMessenger)
    hours = SystemHours(messenger: flutterViewController.engine.binaryMessenger)
    NextVersionChannel.start(on: flutterViewController.engine.binaryMessenger)
    CopiedPicture.start(on: flutterViewController.engine.binaryMessenger)

    keepsItsPlace()

    super.awakeFromNib()
  }

  /// Where the window stood as it went into full screen, and while it leaves
  /// it, where it goes back to.
  private var stood: NSRect?
  private var goesBack: NSRect?

  // macOS gives a window that leaves full screen the frame it first showed
  // at, or the last one dragged by hand. One the app or a window tool gave it
  // since is lost, here for its file's 800 by 600 and its head (A540; seen on
  // 26.7, where a plain NSWindow of AppKit's does the same). macOS sets that
  // frame through here as the window leaves, so the window's own goes in its
  // place, before anything is drawn at the other.
  private func keepsItsPlace() {
    hear(NSWindow.willEnterFullScreenNotification) { window in
      window.stood = window.frame
    }
    hear(NSWindow.willExitFullScreenNotification) { window in
      window.goesBack = window.stood.flatMap(window.onAScreen)
    }
    hear(NSWindow.didExitFullScreenNotification) { window in
      window.goesBack = nil
    }
  }

  private func hear(_ name: Notification.Name, _ does: @escaping (MainFlutterWindow) -> Void) {
    NotificationCenter.default.addObserver(forName: name, object: self, queue: nil) { [weak self] _ in
      if let self { does(self) }
    }
  }

  /// [frame] where a screen still shows some of it, moved in from under its
  /// menu bar; none where its screen is gone, which leaves it to macOS.
  private func onAScreen(_ frame: NSRect) -> NSRect? {
    guard let screen = NSScreen.screens.first(where: { $0.frame.intersects(frame) }) else { return nil }
    return constrainFrameRect(frame, to: screen)
  }

  override func setFrame(_ frameRect: NSRect, display flag: Bool) {
    super.setFrame(goesBack ?? frameRect, display: flag)
  }

  // The window stays hidden for the app to show, where it opens, once its
  // first frame is drawn (window_manager's way).
  override public func order(_ place: NSWindow.OrderingMode, relativeTo otherWin: Int) {
    super.order(place, relativeTo: otherWin)
    hiddenWindowAtLaunch()
  }

  /// The app's first channel into its runner, `ruddr/send_key`, named for its
  /// first use: `take`, whether a page's own view takes ⌘+Enter, read from
  /// the key itself (SendKeyMonitor; L356); `theme`, the window's theme
  /// (A374); `registerServer`, the login item of the server the app carries,
  /// which the app asks for once it's in its place, and again as that server
  /// doesn't answer, told how the item stands (ServerLoginItem; S308, A539);
  /// `openLoginItems`, where you switch it off and on; `notifies`, whether
  /// macOS shows Ruddr's notifications (A599);
  /// and `open` and `quit`, the Ruddr in Applications (InstalledCopy; A408).
  private func hearApp(on messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "ruddr/send_key", binaryMessenger: messenger)
    let sendKey = SendKeyMonitor.start(channel: channel)
    channel.setMethodCallHandler { [weak self] call, result in
      switch (call.method, self) {
      case ("take", _):
        sendKey.take(call.arguments, result: result)
      case ("theme", let window?):
        window.takeTheme(call.arguments, result: result)
      case ("registerServer", _):
        result(ServerLoginItem.atLaunch(anew: call.arguments as? Bool ?? false).word)
      case ("openLoginItems", _):
        ServerLoginItem.openLoginItems()
        result(nil)
      case ("notifies", _):
        Self.notifies { notifies in result(notifies) }
      case ("open", _):
        InstalledCopy.open(call.arguments, result: result)
      case ("quit", _):
        InstalledCopy.quit(call.arguments, result: result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  /// Whether macOS shows Ruddr's notifications, as System Settings has it:
  /// with its switch on, as a banner or an alert, on the lock screen or in
  /// Notification Center; none until macOS asked you.
  private static func notifies(_ told: @escaping (Bool?) -> Void) {
    UNUserNotificationCenter.current().getNotificationSettings { settings in
      let shown = [
        settings.alertSetting, settings.lockScreenSetting, settings.notificationCenterSetting,
      ].contains(.enabled)
      let notifies: Bool?
      switch settings.authorizationStatus {
      case .notDetermined: notifies = nil
      case .denied: notifies = false
      default: notifies = shown
      }
      DispatchQueue.main.async { told(notifies) }
    }
  }

  /// Takes the appearance of the theme the app keeps, [theme] its name, as
  /// the app starts and at each turn (navigation.md, *Ctrl+Shift+L turns
  /// the theme*): aqua for its Light, darkAqua for its Dark, and the
  /// system's under its Auto. A WKWebView reads its pages'
  /// `prefers-color-scheme` from its window's appearance alone, so a page's
  /// and a site's view then draw in the app's theme, not the system's.
  private func takeTheme(_ theme: Any?, result: FlutterResult) {
    switch theme as? String {
    case "light":
      appearance = NSAppearance(named: .aqua)
    case "dark":
      appearance = NSAppearance(named: .darkAqua)
    case "auto":
      appearance = nil
    default:
      result(FlutterMethodNotImplemented)
      return
    }
    result(nil)
  }
}
