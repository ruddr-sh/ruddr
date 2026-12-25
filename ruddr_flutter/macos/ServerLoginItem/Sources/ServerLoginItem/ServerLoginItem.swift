import Foundation
import ServiceManagement
import os

/// What the app asks of its server's login item: Apple's ServiceManagement
/// for the LaunchAgent it carries, or a test's stand-in.
public protocol LoginItemService {
  /// Where the login item stands: registered and on, switched off in Login
  /// Items, or never registered, which macOS reports as not registered or
  /// as not found.
  var status: SMAppService.Status { get }

  /// Registers it, which shows macOS's "Background Items Added".
  func register() throws

  /// Takes it out, its job in launchd with it.
  func unregister() throws
}

extension SMAppService: LoginItemService {}

/// The server the Mac app carries, registered as a login item at the app's
/// launch (S308; platform.md, The app sets up its own server at its first
/// start): its LaunchAgent, `sh.ruddr.server.plist` in the app's
/// `Contents/Library/LaunchAgents`, which runs the server inside the app,
/// through Apple's ServiceManagement. It shows as Ruddr in Login Items,
/// where you can switch it off.
///
/// - One never registered is registered. macOS reports one as `notFound`
///   until its first registration, so that status registers too: whether
///   the app carries its server is its bundle's to say, never the status's.
/// - One on is left as it is, unless the app asks for it anew, as where
///   launchd has no job of it (A539): Ruddr's server takes its job out as
///   Ruddr goes in the Trash, and only an app can take the item out.
/// - One you switched off in Login Items stays off: the app never turns it
///   back on.
///
/// A build that carries no server, as a Debug build, registers nothing.
public enum ServerLoginItem {
  /// The LaunchAgent's file in the app's `Contents/Library/LaunchAgents`.
  public static let plistName = "sh.ruddr.server.plist"

  /// What the app's launch did with the login item.
  public enum Outcome: Equatable {
    /// It was never registered, and now is.
    case registered
    /// It was on already.
    case on
    /// You switched it off in Login Items, and it stays off.
    case switchedOff
    /// The app carries no server.
    case notCarried
    /// Registering it failed, in macOS's words.
    case failed(String)
    /// macOS gave a status this app doesn't know, its raw value here, and
    /// the app left the login item as it is.
    case unknown(Int)

    /// What the app is told (`lib/src/shell/server_service.dart`).
    public var word: String {
      switch self {
      case .registered: return "registered"
      case .on: return "on"
      case .switchedOff: return "switchedOff"
      case .notCarried: return "notCarried"
      case .failed: return "failed"
      case .unknown: return "unknown"
      }
    }
  }

  /// Sets up [service]'s login item, one the app carries, as the app's
  /// launch does: registers it only when it was never registered, or, asked
  /// for it [anew], when it's on.
  @discardableResult
  public static func setUp(_ service: any LoginItemService, anew: Bool = false) -> Outcome {
    func registered() -> Outcome {
      do {
        try service.register()
        return .registered
      } catch {
        return .failed(error.localizedDescription)
      }
    }
    let status = service.status
    switch status {
    case .notRegistered, .notFound:
      return registered()
    case .enabled where anew:
      // One that can't be taken out may still be registered.
      try? service.unregister()
      return registered()
    case .enabled:
      return .on
    case .requiresApproval:
      return .switchedOff
    @unknown default:
      return .unknown(status.rawValue)
    }
  }

  /// The app's launch, once it's in its place, as the app says it is
  /// (`lib/src/shell/mac_install.dart`; A408): one opened from a download
  /// runs from a copy that goes, and a server registered there with it.
  /// Sets up the server's login item, [anew] when asked, when [bundle], the
  /// app, carries the server, and logs what it did.
  @discardableResult
  public static func atLaunch(_ bundle: Bundle = .main, anew: Bool = false) -> Outcome {
    let plist = bundle.bundleURL
      .appendingPathComponent("Contents/Library/LaunchAgents")
      .appendingPathComponent(plistName)
    let outcome =
      FileManager.default.fileExists(atPath: plist.path)
      ? setUp(SMAppService.agent(plistName: plistName), anew: anew)
      : .notCarried
    Logger(subsystem: "sh.ruddr", category: "server")
      .info("The server's login item: \(String(describing: outcome), privacy: .public)")
    return outcome
  }

  /// Opens System Settings at Login Items.
  public static func openLoginItems() {
    SMAppService.openSystemSettingsLoginItems()
  }
}
