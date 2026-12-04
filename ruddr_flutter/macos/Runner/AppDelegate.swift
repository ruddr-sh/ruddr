import Cocoa
import FlutterMacOS
import ServerLoginItem

@main
class AppDelegate: FlutterAppDelegate {
  // At launch, as the main menu's nib loads: the server the app carries,
  // registered as a login item unless you switched it off (S308).
  override func awakeFromNib() {
    super.awakeFromNib()
    ServerLoginItem.atLaunch()
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}
