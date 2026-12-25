import Cocoa
import FlutterMacOS
import ServerLoginItem
import window_manager

class MainFlutterWindow: NSWindow {
  private var head: WindowHead?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    hearApp(on: flutterViewController.engine.binaryMessenger)
    head = WindowHead(of: self, messenger: flutterViewController.engine.binaryMessenger)
    NextVersionChannel.start(on: flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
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
  /// `openLoginItems`, where you switch it off and on;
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
      case ("open", _):
        InstalledCopy.open(call.arguments, result: result)
      case ("quit", _):
        InstalledCopy.quit(call.arguments, result: result)
      default:
        result(FlutterMethodNotImplemented)
      }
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
