import 'package:serverpod/serverpod.dart' show Session;

import '../generated/protocol.dart';

/// Runs [action] in a database session.
typedef WithLimitSession =
    Future<T> Function<T>(Future<T> Function(Session session) action);

/// What ran out of each subscription, and until when, as the server keeps
/// it (S219; SubscriptionLimit): one row per limit a chat met, with the
/// subscription, never the chat, so it outlives the chat's deletion. Read
/// back at the server's start, those whose time is still ahead; the rest
/// go then.
final class SubscriptionLimits {
  SubscriptionLimits({required this.withSession});

  final WithLimitSession withSession;

  /// The limits still ahead of [now], oldest first; those past it are
  /// removed.
  Future<List<SubscriptionLimit>> load(DateTime now) =>
      withSession((session) async {
        await SubscriptionLimit.db.deleteWhere(
          session,
          where: (t) => t.until <= now.toUtc(),
        );
        return SubscriptionLimit.db.find(session, orderBy: (t) => t.id);
      });

  /// Keeps [limit] as its report, found by its chat and its own time
  /// alone (S219; the coordinator's ruling on round 3): the same report
  /// kept again rewrites its row in place; any other report's row stands.
  Future<void> keep(SubscriptionLimit limit) => withSession(
    (session) => session.db.transaction((transaction) async {
      final chatId = limit.chatId;
      final at = limit.at.toUtc();
      final kept = await SubscriptionLimit.db.findFirstRow(
        session,
        where: (t) =>
            (chatId == null ? t.chatId.equals(null) : t.chatId.equals(chatId)) &
            t.at.equals(at),
        transaction: transaction,
      );
      if (kept == null) {
        await SubscriptionLimit.db.insertRow(
          session,
          limit,
          transaction: transaction,
        );
      } else {
        await SubscriptionLimit.db.updateRow(
          session,
          limit.copyWith(id: kept.id),
          transaction: transaction,
        );
      }
    }),
  );
}
