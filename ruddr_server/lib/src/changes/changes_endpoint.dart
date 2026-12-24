import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';
import '../pairing/pairing.dart' show Pairing;

/// What the server is and what changed in it (S90; the changelog,
/// design/changelog/index.html): its build and its changes, as its install
/// baked them. Read by the app, with its token (S446), and speaking for
/// no one; nothing is fetched from outside.
class ChangesEndpoint extends Endpoint {
  /// Yours alone (S446; SPEC §15): every call and stream takes a paired
  /// app's token, as Serverpod's dispatch checks it.
  @override
  Set<Scope> get requiredScopes => {Pairing.owner};

  /// The server's build, the commit it was installed from, and its
  /// changes, the entries of `changelog.d` that landed with the server or
  /// the client, the newest landing first. A bundle built without git, or
  /// one whose baked file can't be read, answers with its build empty and
  /// no changes.
  ///
  /// An app that holds the changes it was last told names them by the mark
  /// they came with, [held] (A461): while they stand, it's answered so, with
  /// none of them ([ServerChanges.asHeld]). One that names none gets them
  /// all.
  Future<ServerChanges> list(Session session, {String? held}) =>
      RuddrServices.changes.readFor(held);
}
