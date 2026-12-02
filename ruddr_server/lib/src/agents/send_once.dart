import 'dart:async';

import '../generated/protocol.dart';
import 'agent_service.dart' show WithSession;

/// Each message of yours the app sends with its id, typed once (S301;
/// startup.md, *A message is on its way until a caught-up server confirms
/// or refuses it*): its first send goes as ever, and one of the same id
/// after it, as the app sends again when the first's answer was lost to a
/// restart, types nothing and is answered as the first was. The ids are
/// kept in the database ([SentMessage]), so a restart forgets none, for
/// [keep]. A send the server refused leaves no id behind: it typed
/// nothing, and the next of that id goes as a first. One that may have
/// been typed keeps its id, and is answered as typed: one whose answer hc
/// lost ([SendAttempt.mayHaveGone]), and one a stopped server left going.
/// It stays on its way in the app until its copy comes or doesn't.
final class SendOnce {
  SendOnce({
    required this.withSession,
    required this.now,
    this.keep = const Duration(days: 1),
  });

  final WithSession withSession;

  /// What it tells time by.
  final DateTime Function() now;

  /// How long an id is kept.
  final Duration keep;

  /// The last send of each id going, which the next of that id waits for.
  final _going = <String, Future<void>>{};

  /// Lets go of the ids older than [keep].
  Future<void> start() async {
    final before = now().toUtc().subtract(keep);
    await withSession(
      (session) =>
          SentMessage.db.deleteWhere(session, where: (t) => t.at < before),
    );
  }

  /// Sends chat [chatId]'s message through [first], once for [sendId]: a
  /// send of an id sent before answers what [again] makes of the first's
  /// record, and types nothing. With no id, it sends as ever. [first]
  /// tells its [SendAttempt] whether the message may have been typed.
  /// [waitsOf] says whether an answer waits, kept for the next of its id.
  Future<T> send<T>(
    String? sendId,
    int chatId,
    Future<T> Function(SendAttempt attempt) first, {
    required FutureOr<T> Function(SentMessage sent) again,
    bool? Function(T answer)? waitsOf,
  }) async {
    final attempt = SendAttempt();
    if (sendId == null) return first(attempt);
    final before = _going[sendId] ?? Future<void>.value();
    final done = Completer<void>();
    _going[sendId] = done.future;
    try {
      await before;
      final kept = await withSession(
        (session) => SentMessage.db.findFirstRow(
          session,
          where: (t) => t.sendId.equals(sendId),
        ),
      );
      if (kept != null) return await again(kept);
      // Kept before it goes: a server that stops while it goes leaves it,
      // and a send of it again types nothing.
      final row = await withSession(
        (session) => SentMessage.db.insertRow(
          session,
          SentMessage(sendId: sendId, chatId: chatId, at: now().toUtc()),
        ),
      );
      final T answer;
      try {
        answer = await first(attempt);
      } on Object {
        // Refused, nothing went: the next of its id goes as a first. One
        // whose answer was lost keeps its id, typed or not: a send of it
        // again types nothing.
        if (!attempt.mayHaveGone) {
          await withSession(
            (session) => SentMessage.db.deleteRow(session, row),
          );
        }
        rethrow;
      }
      if (waitsOf?.call(answer) ?? false) {
        await withSession(
          (session) =>
              SentMessage.db.updateRow(session, row.copyWith(waits: true)),
        );
      }
      return answer;
    } finally {
      if (identical(_going[sendId], done.future)) {
        unawaited(_going.remove(sendId));
      }
      done.complete();
    }
  }
}

/// One send of a message of yours, as far as the server can tell whether
/// it reached its agent (S301; [SendOnce]).
final class SendAttempt {
  /// Whether hc may have typed it: true from the moment the server asks hc
  /// to, until hc refuses it or the ask never left the server. A send that
  /// fails with this false went nowhere.
  bool mayHaveGone = false;
}
