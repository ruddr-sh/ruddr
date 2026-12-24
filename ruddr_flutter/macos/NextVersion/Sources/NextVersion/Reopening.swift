import Foundation

/// A version that waits for Reopen: down, its signature checked.
public struct WaitingVersion: Equatable {
  /// Its build's number, as `CFBundleVersion` has it, which no other has.
  public let number: String

  /// Its version, as `1.1.0`.
  public let version: String

  /// What it brings, as its release's latest.json says it, which its entry
  /// in the feed holds; none for an entry without it.
  public let brings: String?

  public init(number: String, version: String, brings: String?) {
    self.number = number
    self.version = version
    self.brings = brings
  }
}

/// What Reopen shows of Sparkle's work, and all it shows (platform.md, *How
/// people get it*): the version that waits, from when it can go in, and
/// none again once it can't. A click has it put in and opened.
@MainActor
final class Reopening {
  private let say: (WaitingVersion?) -> Void
  private var open: (() -> Void)?
  private var stays: (() -> Void)?

  /// [say] hears each version that waits, and nil as one no longer does.
  init(say: @escaping (WaitingVersion?) -> Void) {
    self.say = say
  }

  /// [version] can go in: [open] puts it in and opens it. One you clicked
  /// for already, as when macOS asked for your password first, goes in now.
  func ready(_ version: WaitingVersion, open: @escaping () -> Void) {
    if stays != nil { return open() }
    self.open = open
    say(version)
  }

  /// A click on Reopen. macOS ends this app as the version goes in, so
  /// [stays] is heard only when it didn't.
  func click(stays: @escaping () -> Void) {
    guard let open else { return stays() }
    self.stays = stays
    open()
  }

  /// Sparkle is done with the version, and it isn't in: nothing says so, and
  /// the next look tries again.
  func ended() {
    let waited = open != nil
    open = nil
    if waited { say(nil) }
    let stays = stays
    self.stays = nil
    stays?()
  }
}
