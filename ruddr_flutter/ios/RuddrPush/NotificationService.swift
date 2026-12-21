import PushNote
import Security
import UserNotifications

/// Ruddr's Notification Service Extension (S551; SPEC §24): each call's
/// push comes as an alert with `mutable-content`, its placeholder "Ruddr",
/// and its note, which the server sealed to this phone's note key. This
/// opens the note with the key the app keeps in the App Group's keychain
/// and shows the call as Android's notification does, even while the app
/// isn't running. A note it can't open, or a push it runs out of time on,
/// shows the placeholder, never the note.
final class NotificationService: UNNotificationServiceExtension {
  private var handler: ((UNNotificationContent) -> Void)?
  private var placeholder: UNNotificationContent?

  override func didReceive(
    _ request: UNNotificationRequest,
    withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void
  ) {
    handler = contentHandler
    placeholder = request.content
    guard let content = request.content.mutableCopy() as? UNMutableNotificationContent else {
      contentHandler(request.content)
      return
    }
    let posted = Date()
    // The ids the notifications showing go under, so that this one takes
    // another (PushNote.freeId).
    UNUserNotificationCenter.current().getDeliveredNotifications { showing in
      let taken = Set(
        showing.compactMap {
          ($0.request.content.userInfo["NotificationId"] as? NSNumber)?.intValue
        })
      let shown = PushNote.shown(
        userInfo: request.content.userInfo,
        key: NoteKey.read(),
        posted: posted,
        taken: taken
      )
      content.title = shown.title
      content.body = shown.body
      content.userInfo.merge(shown.kept) { _, kept in kept }
      self.deliver(content)
    }
  }

  /// Hands [content] to iOS, once: after the time ran out, the placeholder
  /// went instead.
  private func deliver(_ content: UNNotificationContent) {
    DispatchQueue.main.async {
      self.handler?(content)
      self.handler = nil
    }
  }

  override func serviceExtensionTimeWillExpire() {
    if let placeholder { deliver(placeholder) }
  }
}

/// The phone's note key as the app keeps it on an iPhone (token_keep.dart,
/// KeychainTokens): flutter_secure_storage's generic password, under its
/// service and the key's name, in the App Group's keychain, readable from
/// the phone's first unlock on.
enum NoteKey {
  static let group = "group.sh.ruddr.app"
  static let service = "flutter_secure_storage_service"
  static let account = "ruddr.note.key"

  /// The key's text, the private half as the app wrote it; nil while the
  /// app has made none, or the keychain can't be read.
  static func read() -> String? {
    let query: [CFString: Any] = [
      kSecClass: kSecClassGenericPassword,
      kSecAttrService: service,
      kSecAttrAccount: account,
      kSecAttrAccessGroup: group,
      kSecReturnData: true,
      kSecMatchLimit: kSecMatchLimitOne,
    ]
    var found: CFTypeRef?
    guard SecItemCopyMatching(query as CFDictionary, &found) == errSecSuccess,
      let data = found as? Data
    else { return nil }
    return String(data: data, encoding: .utf8)
  }
}
