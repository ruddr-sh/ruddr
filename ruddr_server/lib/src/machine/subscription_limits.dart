import 'package:serverpod/serverpod.dart' show Session;

import '../generated/protocol.dart';
import 'disk_writes.dart';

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
        await DiskWrites.atStart(
          () => SubscriptionLimit.db.deleteWhere(
            session,
            where: (t) => t.until <= now.toUtc(),
          ),
        );
        return SubscriptionLimit.db.find(
          session,
          where: (t) => t.until > now.toUtc(),
          orderBy: (t) => t.id,
        );
      });

  /// Keeps [limit] as its report, and gives it back as kept (L239;
  /// team/p21 A): a report with no id yet is a row of its own, written
  /// now; one with its id rewrites that row alone. Nothing finds a report
  /// by its chat or its time.
  Future<SubscriptionLimit> keep(SubscriptionLimit limit) => withSession(
    (session) => limit.id == null
        ? SubscriptionLimit.db.insertRow(session, limit)
        : SubscriptionLimit.db.updateRow(session, limit),
  );
}
