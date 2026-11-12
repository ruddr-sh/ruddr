import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// What the server is and what changed in it (S90; the changelog,
/// design/changelog/index.html): its build and its changes, as its install
/// baked them. Read by the app and by an agent alike: it takes no token
/// and speaks for no one, and nothing is fetched from outside.
class ChangesEndpoint extends Endpoint {
  /// The server's build, the commit it was installed from, and its
  /// changes, the entries of `changelog.d` that landed with the server or
  /// the client, the newest landing first. A bundle built without git, or
  /// one whose baked file can't be read, answers with its build empty and
  /// no changes.
  Future<ServerChanges> list(Session session) => RuddrServices.changes.read();
}
