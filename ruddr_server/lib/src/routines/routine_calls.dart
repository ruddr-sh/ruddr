import 'package:serverpod/protocol.dart' show FutureCallEntry;
import 'package:serverpod/serverpod.dart';

import '../agents/agent_service.dart' show WithSession;
import '../generated/serverpod.dart' show ServerpodFutureCallsGetter;
import '../server_clock.dart';
import '../services.dart';
import 'routines.dart';

/// The routines' times, as Serverpod's Future Calls tell them (S682;
/// routines.md, *Build notes*).
class RoutineCalls extends FutureCall {
  /// Routine [routineId]'s time [at] came ([Routines.timeCame]).
  Future<void> timeCame(Session session, int routineId, DateTime at) =>
      RuddrServices.routines.timeCame(routineId, at);
}

/// The routines' times, kept by [pod]'s Future Calls: one call for each,
/// at its next run, under an identifier of its own. Serverpod keeps it in
/// the database and looks for what came every 5 seconds.
final class RoutineFutureCalls implements RoutineTimes {
  RoutineFutureCalls(this.pod, {required this.withSession});

  final Serverpod pod;
  final WithSession withSession;

  static String _identifier(int routineId) => 'routine:$routineId';

  /// One the database refuses is told again a while later, a few times: a
  /// start after that settles it ([Routines.follow]).
  static const _again = FixedDelayRetryPolicy(
    maxAttempts: 10,
    delay: Duration(minutes: 1),
  );

  @override
  Future<void> ask(int routineId, DateTime at) async {
    await cancel(routineId);
    await pod.futureCalls
        .callAtTime(at, identifier: _identifier(routineId))
        .withRetryPolicy(_again)
        .routineCalls
        .timeCame(routineId, at);
  }

  /// Takes away the call yet to come alone, where Serverpod's own cancel
  /// takes one that runs too. That one is Serverpod's to take away, by its
  /// row's id, once it ran: gone before, its id could be the next call's, as
  /// SQLite gives a row the one after the highest left, and the next call
  /// would go in its place.
  @override
  Future<void> cancel(int routineId) => withSession(
    (session) => FutureCallEntry.db.deleteWhere(
      session,
      where: (t) =>
          t.identifier.equals(_identifier(routineId)) &
          (t.time > serverNow().toUtc()),
    ),
  );
}
