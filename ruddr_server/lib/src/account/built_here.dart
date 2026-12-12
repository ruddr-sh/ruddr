import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../pairing/pairing.dart';

/// What you've built in Ruddr, as Cancel's lines on the site's plan page
/// count it (S419; payments.md, Your plan, on the web): what stays open to
/// read once a plan ends, and the phones that stop getting what needs you.
/// The server writes it into the link's fragment, which a browser never
/// sends, so Ruddr's cloud never sees it.
final class BuiltHere {
  const BuiltHere({
    required this.chats,
    required this.decisions,
    required this.pages,
    required this.phones,
  });

  /// What [session]'s database holds now:
  ///
  /// - [chats]: every chat not deleted, archived ones too;
  /// - [decisions]: every decision, withdrawn ones too;
  /// - [pages]: every page its agent hasn't dropped;
  /// - [phones]: every app paired on a phone ([Pairing.onPhone]).
  static Future<BuiltHere> count(Session session) async => BuiltHere(
    chats: await Chat.db.count(
      session,
      where: (t) => t.deletedAt.equals(null),
    ),
    decisions: await Decision.db.count(session),
    pages: await Page.db.count(
      session,
      where: (t) => t.droppedAt.equals(null),
    ),
    phones: await PairedDevice.db.count(
      session,
      where: (t) => t.platform.inSet({
        for (final platform in DevicePlatform.values)
          if (Pairing.onPhone(platform)) platform,
      }),
    ),
  );

  final int chats;
  final int decisions;
  final int pages;
  final int phones;

  /// [link] with these after its own part, in its fragment, as the site
  /// reads them: `&chats=…&decisions=…&pages=…&phones=…`.
  String after(String link) =>
      '$link&chats=$chats&decisions=$decisions&pages=$pages&phones=$phones';
}
