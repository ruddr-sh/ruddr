import Cocoa
import FlutterMacOS
import window_manager

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    // ⌘+Enter in a page's own view, read from the key itself (L356).
    SendKeyMonitor.start(messenger: flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
  }

  // The window stays hidden for the app to show, where it opens, once its
  // first frame is drawn (window_manager's way).
  override public func order(_ place: NSWindow.OrderingMode, relativeTo otherWin: Int) {
    super.order(place, relativeTo: otherWin)
    hiddenWindowAtLaunch()
  }
}
