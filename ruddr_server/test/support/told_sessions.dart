import 'package:serverpod/serverpod.dart' show InternalSession, Server, Session;
import 'package:serverpod_database/serverpod_database.dart'
    show LogQueryFunction;

import '../integration/test_tools/serverpod_test_tools.dart';

/// A service's database sessions from [builder], as `withSession` gives
/// them, each query they make told to [told], a batch of them once: what a
/// test counts of the work asked of the database, whatever the machine's
/// speed.
final class ToldSessions {
  ToldSessions(this.builder, this.told);

  final TestSessionBuilder builder;
  final void Function(String query) told;

  /// Runs [action] with a session, closed after it.
  Future<T> call<T>(Future<T> Function(Session session) action) async {
    final session = _ToldSession(builder.build().server, told);
    try {
      return await action(session);
    } finally {
      await session.close();
    }
  }
}

/// A session that tells each query it makes, a batch of them once.
final class _ToldSession extends InternalSession {
  _ToldSession(Server server, this._told)
    : super(server: server, enableLogging: false);

  final void Function(String query) _told;

  @override
  LogQueryFunction? get logQuery =>
      ({
        required query,
        required duration,
        required numRowsAffected,
        required error,
        required stackTrace,
      }) => _told(query);
}
