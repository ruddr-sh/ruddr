import 'dart:async';

import 'package:serverpod/serverpod.dart' show Session;

import '../generated/protocol.dart';
import '../one_zone.dart';
import '../pairing/pairing.dart';
import '../serial.dart';
import '../timing/call_timing.dart';

/// Only the app speaks for the owner (SPEC §20, Only the app speaks for
/// you; D18): the calls that speak or answer for them, a message, keys, a
/// decision's answer, a note or a write on a page, a question on the state,
/// an Allow, how and when a page's notes go and a waiting one's delete
/// (S81), your seeing a chat (S82), and a phone's push target (S269), are
/// taken only when they carry a paired app's token (S269; platform.md,
/// *Answering as you*), which no agent is ever given. That's the same on
/// every OS, with no process to read.
final class OwnerVoice {
  OwnerVoice({void Function(String message)? log}) : _log = log ?? ((_) {});

  final void Function(String message) _log;

  /// The refusal's words for a call that carries a key no paired app
  /// holds, as an agent's: what an agent uses instead.
  static const refusal =
      'that\'s the owner\'s voice: use `ruddr agent send chat:<n>`';

  /// The refusal's words for a call that carries no key at all: an app's
  /// from before pairing, as an agent's carries its chat's. For you.
  static const olderApp =
      'this app is older than its server: update it to answer as you';

  /// The one path of every call that writes in your voice (S155): refuses
  /// it when it carries no paired app's token ([check]), then runs
  /// [write], whose refusals all come before its reply, and replies once
  /// what it writes is stored. What it hands on with [afterReply], what
  /// can't refuse it, as summing a row again and telling its watchers, or
  /// following a main, runs after that reply, after what earlier calls
  /// handed on, in order; one that fails is logged.
  Future<T> speak<T>(Session session, Future<T> Function() write) async {
    await check(session);
    final after = _After(_log);
    try {
      return await runZoned(write, zoneValues: {_After.key: after});
    } finally {
      // What it stored before a later failure is told too.
      after.handOn();
    }
  }

  /// What [call] gives, once [session]'s call passes [check] (S446): a
  /// call of yours that isn't spoken in your voice, as a read, or a mark
  /// of what you saw.
  Future<T> checked<T>(Session session, FutureOr<T> Function() call) async {
    await check(session);
    return call();
  }

  /// What [open] opens, once [session]'s call passes [check] (S446): a
  /// watch of yours.
  Stream<T> checkedStream<T>(
    Session session,
    Stream<T> Function() open,
  ) async* {
    await check(session);
    yield* open();
  }

  /// Refuses [session]'s call unless it carries a paired app's token, as
  /// Serverpod's authentication found it ([Pairing.authenticate]): an
  /// agent's own, which its scope tells (S446), never passes. A call with
  /// no request and no key, as the server's own, comes from no process
  /// but the server's, and is taken.
  ///
  /// Throws [AgentException] `unauthorized`: with [olderApp] when the call
  /// carries no key, else with [refusal].
  Future<void> check(Session session) async {
    if (session.request == null && session.authenticated == null) return;
    if (await CallTiming.timed(
      CallPart.voice,
      () async => Pairing.appOf(session) != null,
    )) {
      return;
    }
    _log('refused a call in your voice that carries no paired app\'s token');
    throw AgentException(
      kind: AgentErrorKind.unauthorized,
      message: session.authenticationKey == null ? olderApp : refusal,
    );
  }

  /// Runs [job] after the reply of the call in your voice running now
  /// (S155; [speak]), in the turn of [serial] when given, as a service's
  /// lock; outside one, as for an agent's call, it runs now, and is done
  /// when the returned future is, in the turn the caller holds already.
  /// So does a job of work the call started that goes on after its reply,
  /// as a review following its branch: its reply went already.
  static Future<void> afterReply(
    FutureOr<void> Function() job, {
    Serial? serial,
  }) {
    final after = Zone.current[_After.key] as _After?;
    if (after == null || after.handed) return Future.sync(job);
    after.jobs.add(serial == null ? job : () => serial.run(() async => job()));
    return Future.value();
  }

  /// The reply of the call in your voice running now, while it hasn't
  /// gone ([speak]); null outside one, and once it has.
  static Future<void>? get _replying {
    final after = Zone.current[_After.key] as _After?;
    return after == null || after.handed ? null : after.replied;
  }
}

/// What a call in your voice hands on to run after its reply (S155).
final class _After {
  _After(this._log);

  static const key = #ruddr.afterReply;

  /// What the calls handed on, one after another, in the order they came.
  static final _queue = Serial('after replies');

  final void Function(String message) _log;
  final jobs = <FutureOr<void> Function()>[];

  /// Whether its call has replied: what its zone hands on from then, as
  /// work it started that goes on, runs at once.
  var handed = false;

  final _replied = Completer<void>();

  /// Done once its call's reply has gone.
  Future<void> get replied => _replied.future;

  /// Starts what was handed on once the reply has gone: on the event
  /// loop's next turn, outside the call's zone.
  void handOn() {
    handed = true;
    final due = [...jobs];
    jobs.clear();
    serverZone.run(() {
      Timer.run(() {
        _replied.complete();
        for (final job in due) {
          unawaited(
            _queue.run(() async {
              try {
                await job();
              } on Object catch (error, stack) {
                _log('could not finish after a reply: $error\n$stack');
              }
            }),
          );
        }
      });
    });
  }
}

/// What a service tells its watchers of its writes (S155), in the order
/// they were stored: a write in your voice tells once its call has replied
/// ([OwnerVoice.speak]); any other at once, unless what a write before it
/// tells still waits, and then after that. A watcher joining, its snapshot
/// read in the writes' turn, joins in the same order: it's told each write
/// its snapshot doesn't hold, and none it does.
final class ToldInOrder {
  ToldInOrder({void Function(String message)? log}) : _log = log ?? ((_) {});

  final void Function(String message) _log;
  Future<void> _last = Future.value();
  var _waiting = 0;

  /// Runs [tell] in its place in the order: now, or once what's before it
  /// was told and, in your voice, once its call has replied. One that
  /// fails later is logged.
  void tell(void Function() tell) {
    final replied = OwnerVoice._replying;
    if (replied == null && _waiting == 0) {
      tell();
      return;
    }
    _waiting++;
    final before = _last;
    _last = serverZone.run(() async {
      try {
        await before;
        await replied;
        tell();
      } on Object catch (error, stack) {
        _log('could not tell the watchers: $error\n$stack');
      } finally {
        _waiting--;
      }
    });
  }
}
