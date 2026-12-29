import Clibsodium
import Foundation

/// A call's push as an iPhone shows it (S551; SPEC §24): the note the
/// server sealed to this phone's note key, opened as the app's PushNote
/// opens one (ruddr_client/lib/push_note.dart), libsodium's sealed box
/// (`crypto_box_seal`), and the words it carries, the call's heading and
/// its title as Android's notification shows them.
public enum PushNote {
  /// The fields [note] sealed, opened with the note key [key] keeps: the
  /// private half, unpadded base64url, as the app's `NoteKeyPair.text`
  /// writes it. Nil for a note sealed to another key, one changed on its
  /// way, or text that isn't a note or a key.
  public static func open(_ note: String, key: String) -> [String: String]? {
    guard sodium_init() >= 0,
      let sealed = bytes(of: note), sealed.count >= Int(crypto_box_sealbytes()),
      let secret = bytes(of: key), secret.count == Int(crypto_box_secretkeybytes())
    else { return nil }
    var publicKey = [UInt8](repeating: 0, count: Int(crypto_box_publickeybytes()))
    guard crypto_scalarmult_base(&publicKey, secret) == 0 else { return nil }
    var plain = [UInt8](repeating: 0, count: sealed.count - Int(crypto_box_sealbytes()))
    guard
      crypto_box_seal_open(&plain, sealed, UInt64(sealed.count), publicKey, secret) == 0,
      let object = try? JSONSerialization.jsonObject(with: Data(plain)),
      let fields = object as? [String: Any]
    else { return nil }
    var strings = [String: String]()
    for (name, value) in fields {
      // What a note seals is strings alone, as its push's data.
      guard let string = value as? String else { return nil }
      strings[name] = string
    }
    return strings
  }

  /// What a push whose message carried [userInfo] shows, its note opened
  /// with [key], posted at [posted]: its call's heading over its title, a
  /// day it names being the one in [zone] ([inYourDay]), as Android's
  /// notification of it, when the note carries them, else its
  /// kind alone, as Android's (push.dart, pushedWords); or, for a
  /// note that doesn't open, a gone's, one of a kind the app doesn't know,
  /// one of no chat but the disk's (S749), or no key, [Shown.placeholder].
  public static func shown(
    userInfo: [AnyHashable: Any], key: String?, posted: Date, zone: TimeZone = .current
  ) -> Shown {
    guard let note = userInfo["note"] as? String, let key,
      let fields = open(note, key: key),
      fields["gone"] != "1",
      let type = fields["type"], let kind = kinds[type]
    else { return .placeholder }
    let chat = fields["chatId"].flatMap { Int($0) == nil ? nil : $0 }
    guard chat != nil || type == "disk" else { return .placeholder }
    let heading = fields["heading"].flatMap { $0.isEmpty ? nil : $0 }
    let millis = Int64((posted.timeIntervalSince1970 * 1000).rounded(.down))
    // As the app's payloadOf keeps a call's notification: its item's data
    // and when it was posted, which `showing()`, its take-down and its tap
    // read back (push.dart).
    var kept = ["type": type, "posted": "\(millis)"]
    if let chat { kept["chatId"] = chat }
    if let decision = fields["decisionId"] { kept["decisionId"] = decision }
    if let approval = fields["approvalId"], !approval.isEmpty { kept["approvalId"] = approval }
    // The side thread whose answer it is, which its tap opens (S834).
    if let thread = fields["threadId"] { kept["threadId"] = thread }
    // Its call's own row on the server, which no other call has, however
    // many pushes come at once: as the app's own post takes it (push.dart,
    // CallNotifications.post; S564). A server from before it names none:
    // then the second the push came.
    let call = fields["callId"].flatMap { Int($0) }
    if let call { kept["callId"] = "\(call)" }
    return Shown(
      title: heading ?? kind,
      body: heading == nil ? "" : inYourDay(fields, zone: zone),
      id: call ?? Int(millis / 1000 % 0x7fff_ffff),
      payload: kept
    )
  }

  /// The title [fields] hold, with the day it names by the clock of the
  /// server's machine, `said`, as that day is in [zone] (S846): `saidAt` is
  /// its instant, in milliseconds, as Android's reads it (push.dart,
  /// pushedWords). As it is where it names none.
  static func inYourDay(_ fields: [String: String], zone: TimeZone) -> String {
    let title = fields["title"] ?? ""
    guard let said = fields["said"], let millis = fields["saidAt"].flatMap({ Int64($0) })
    else { return title }
    let date = DateFormatter()
    date.locale = Locale(identifier: "en_US_POSIX")
    date.timeZone = zone
    date.dateFormat = "MMM d"
    let day = date.string(from: Date(timeIntervalSince1970: Double(millis) / 1000))
    return title.replacingOccurrences(of: said, with: day)
  }

  /// Each kind of call by its push's `type`, in the words the app's
  /// `kindOf` gives it before its decision is read (model/call.dart), as
  /// notes.json holds them, which the app's tests hold to `kindOf`.
  static let kinds = [
    "decision": "Decision",
    "finished": "Finished",
    "approval": "Allow?",
    "stopped": "Stopped",
    "reply": "Reply",
    "review": "Review",
    "github": "GitHub",
    "disk": "Your PC's disk",
  ]

  /// [text]'s bytes, unpadded base64url as the app writes a note and a
  /// key; nil for text that isn't.
  static func bytes(of text: String) -> [UInt8]? {
    var standard = text.replacingOccurrences(of: "-", with: "+")
      .replacingOccurrences(of: "_", with: "/")
    standard += String(repeating: "=", count: (4 - standard.count % 4) % 4)
    return Data(base64Encoded: standard).map { [UInt8]($0) }
  }
}

/// A call's notification on an iPhone: its [title] and [body], and what the
/// app keeps of it, its [id] and its [payload], under the keys of the
/// calls' notifications the app posts itself (flutter_local_notifications'
/// `NotificationId` and `payload`), so that the app lists it among them,
/// takes it down and opens it as one of its own.
public struct Shown: Equatable {
  public let title: String
  public let body: String
  public let id: Int?
  public let payload: [String: String]?

  /// What a push shows when its note doesn't open: Ruddr's name alone,
  /// never the note it carried.
  public static let placeholder = Shown(title: "Ruddr", body: "", id: nil, payload: nil)

  /// What the notification's userInfo gains: its id and its payload, as
  /// JSON text, as the app's own notifications keep them.
  public var kept: [String: Any] {
    guard let id, let payload,
      let data = try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]),
      let text = String(data: data, encoding: .utf8)
    else { return [:] }
    return ["NotificationId": id, "payload": text]
  }
}
