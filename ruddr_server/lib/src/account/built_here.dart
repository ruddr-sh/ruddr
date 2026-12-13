import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../pairing/pairing.dart';

/// What you've built in Ruddr, as Cancel's lines on the site's plan page
/// count it (S419; payments.md, Your plan, on the web): the phones that stop
/// getting what needs you once a plan ends, alone, as nothing on the desk
/// ends with it (go-to-market/p1 A). The server writes it into the link's
/// fragment, which a browser never sends, so Ruddr's cloud never sees it.
final class BuiltHere {
  const BuiltHere({required this.phones});

  /// What [session]'s database holds now: [phones], every app paired on a
  /// phone ([Pairing.onPhone]).
  static Future<BuiltHere> count(Session session) async => BuiltHere(
    phones: await PairedDevice.db.count(
      session,
      where: (t) => t.platform.inSet({
        for (final platform in DevicePlatform.values)
          if (Pairing.onPhone(platform)) platform,
      }),
    ),
  );

  final int phones;

  /// [link] with these after its own part, in its fragment, as the site
  /// reads them: `&phones=…`.
  String after(String link) => '$link&phones=$phones';
}
