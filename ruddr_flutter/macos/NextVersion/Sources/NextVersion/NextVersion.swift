import Foundation
import Sparkle

/// Ruddr's next versions on a Mac (A409; platform.md, *How people get it*):
/// Sparkle looks for one as Ruddr starts, then every 6 hours, downloads it
/// and checks its signature, with no window of its own. The version then
/// waits for a click on Reopen, or for you to quit. Where it looks, how
/// often, and the key it checks with are the app's `Info.plist`'s.
@MainActor
public final class NextVersion {
  private let reopening: Reopening
  private let driver: Driver
  private let updater: SPUUpdater

  /// The next versions of [app]; [say] hears each one that waits for
  /// Reopen, and nil once it no longer does.
  public init(of app: Bundle = .main, say: @escaping (WaitingVersion?) -> Void) {
    reopening = Reopening(say: say)
    driver = Driver(reopening)
    updater = SPUUpdater(
      hostBundle: app, applicationBundle: app, userDriver: driver, delegate: driver)
  }

  /// Looks now, and from now on.
  public func look() throws {
    try updater.start()
    // Before its own round starts, which would wait for 6 hours since the
    // last look, by an earlier start of the app.
    updater.checkForUpdatesInBackground()
  }

  /// Puts in the version that waits, and opens it. macOS ends this app for
  /// it, so [stays] is heard only when it didn't go in.
  public func open(stays: @escaping () -> Void) {
    reopening.click(stays: stays)
  }
}

/// Sparkle's driver, whose only face is Reopen: what it would show in a
/// window of its own goes unshown, and each choice it would ask for is made.
/// macOS alone asks, for a password, where Ruddr's folder isn't yours to
/// change.
@MainActor
private final class Driver: NSObject, SPUUserDriver, SPUUpdaterDelegate {
  private let reopening: Reopening

  /// The version Sparkle asks about, from when it's found.
  private var found: SUAppcastItem?

  init(_ reopening: Reopening) {
    self.reopening = reopening
  }

  private func ready(_ item: SUAppcastItem, open: @escaping () -> Void) {
    reopening.ready(
      WaitingVersion(
        number: item.versionString, version: item.displayVersionString,
        brings: item.propertiesDictionary["ruddr:latest"] as? String),
      open: open)
  }

  // MARK: The way it goes: down with nothing shown

  /// It's down and checked, and goes in as you quit. True keeps it for a
  /// click too, which [open] answers.
  func updater(
    _ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem,
    immediateInstallationBlock open: @escaping () -> Void
  ) -> Bool {
    ready(item, open: open)
    return true
  }

  func updater(
    _ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: Error?
  ) {
    reopening.ended()
  }

  // MARK: The way it goes when macOS will ask for a password

  func showUpdateFound(
    with item: SUAppcastItem, state: SPUUserUpdateState,
    reply: @escaping (SPUUserUpdateChoice) -> Void
  ) {
    found = item
    if item.isInformationOnlyUpdate { return reply(.dismiss) }
    switch state.stage {
    case .notDownloaded:
      reply(.install)
    default:
      ready(item) { reply(.install) }
    }
  }

  func showReady(toInstallAndRelaunch reply: @escaping (SPUUserUpdateChoice) -> Void) {
    guard let found else { return reply(.dismiss) }
    ready(found) { reply(.install) }
  }

  func dismissUpdateInstallation() {
    found = nil
    reopening.ended()
  }

  // MARK: What it would show or ask

  func show(
    _ request: SPUUpdatePermissionRequest, reply: @escaping (SUUpdatePermissionResponse) -> Void
  ) {
    reply(SUUpdatePermissionResponse(automaticUpdateChecks: true, sendSystemProfile: false))
  }

  func showUpdateNotFoundWithError(_ error: Error, acknowledgement: @escaping () -> Void) {
    acknowledgement()
  }

  func showUpdaterError(_ error: Error, acknowledgement: @escaping () -> Void) {
    acknowledgement()
  }

  func showUpdateInstalledAndRelaunched(
    _ relaunched: Bool, acknowledgement: @escaping () -> Void
  ) {
    acknowledgement()
  }

  func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) {}
  func showUpdateReleaseNotes(with downloadData: SPUDownloadData) {}
  func showUpdateReleaseNotesFailedToDownloadWithError(_ error: Error) {}
  func showDownloadInitiated(cancellation: @escaping () -> Void) {}
  func showDownloadDidReceiveExpectedContentLength(_ expectedContentLength: UInt64) {}
  func showDownloadDidReceiveData(ofLength length: UInt64) {}
  func showDownloadDidStartExtractingUpdate() {}
  func showExtractionReceivedProgress(_ progress: Double) {}
  func showInstallingUpdate(
    withApplicationTerminated applicationTerminated: Bool,
    retryTerminatingApplication: @escaping () -> Void
  ) {}
}
