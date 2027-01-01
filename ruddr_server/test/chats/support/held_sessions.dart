import 'dart:async';

import 'package:serverpod/serverpod.dart';

import '../../integration/test_tools/serverpod_test_tools.dart';

/// A service's database sessions from [builder], as `withSession` gives
/// them, held from [hold] on: each action waits until [release], or with
/// a pick only the first one asked while it holds, and [held] tells one
/// waits. A test forces what comes while a write is under way with it,
/// or one write that lands late (S216), or what comes once a read has its
/// answer and before its service took it (L576), or once its write is in the
/// database and before its service has it in memory (S781), one write's told by
/// what it gives (S978).
final class HeldSessions {
  HeldSessions(this.builder);

  final TestSessionBuilder builder;
  final _held = Completer<void>();
  final _released = Completer<void>();
  var _holding = false;
  bool Function()? _picks;
  var _answers = false;
  Future<bool> Function(Session session)? _wrote;
  bool Function(Object? answer)? _picksAnswer;
  var _running = 0;

  /// Done once an action waits.
  Future<void> get held => _held.future;

  /// How many actions are under way: asked, and not yet done.
  int get running => _running;

  /// Holds the actions from now on; with [picks], only the first one asked
  /// while it holds. With [answers], what's held is each one's answer: it
  /// runs, and its service gets what it gave at [release].
  void hold({bool Function()? picks, bool answers = false}) {
    _holding = true;
    _picks = picks;
    _answers = answers;
  }

  /// Holds, from now on, the answer of the action that left the database as
  /// [wrote] says, once it ran, and with it each one asked before [held] that finds
  /// it so, as nothing here tells which of them wrote it: the others go on.
  void holdOnceWritten(Future<bool> Function(Session session) wrote) =>
      _wrote = wrote;

  /// Holds, from now on, the first answer that [picks], once its action ran:
  /// the others go on.
  void holdAnswer(bool Function(Object? answer) picks) => _picksAnswer = picks;

  /// Lets every action go, those waiting and those after.
  void release() {
    if (!_released.isCompleted) _released.complete();
  }

  /// Runs [action] with a session, once released when held.
  Future<T> call<T>(Future<T> Function(Session session) action) async {
    _running++;
    try {
      if (_wrote case final wrote? when !_held.isCompleted) {
        final answer = await action(builder.build());
        if (await wrote(builder.build())) {
          if (!_held.isCompleted) _held.complete();
          await _released.future;
        }
        return answer;
      }
      if (_picksAnswer case final picks? when !_held.isCompleted) {
        final answer = await action(builder.build());
        if (!_held.isCompleted && picks(answer)) {
          _held.complete();
          await _released.future;
        }
        return answer;
      }
      final holds = _holding && !_released.isCompleted && _picked();
      final answer = holds && _answers ? await action(builder.build()) : null;
      if (holds) {
        if (!_held.isCompleted) _held.complete();
        await _released.future;
        if (_answers) return answer as T;
      }
      return await action(builder.build());
    } finally {
      _running--;
    }
  }

  /// Whether the action asked now is one held: any, or the first one asked
  /// while the pick holds.
  bool _picked() => switch (_picks) {
    null => true,
    final picks => !_held.isCompleted && picks(),
  };
}
