import 'dart:async';

import 'package:serverpod/serverpod.dart';

import '../../integration/test_tools/serverpod_test_tools.dart';

/// A service's database sessions from [builder], as `withSession` gives
/// them, held from [hold] on: each action waits until [release], or with
/// a pick only the first one asked while it holds, and [held] tells one
/// waits. A test forces what comes while a write is under way with it,
/// or one write that lands late (S216), or what comes once a read has its
/// answer and before its service took it (L576).
final class HeldSessions {
  HeldSessions(this.builder);

  final TestSessionBuilder builder;
  final _held = Completer<void>();
  final _released = Completer<void>();
  var _holding = false;
  bool Function()? _picks;
  var _answers = false;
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

  /// Lets every action go, those waiting and those after.
  void release() {
    if (!_released.isCompleted) _released.complete();
  }

  /// Runs [action] with a session, once released when held.
  Future<T> call<T>(Future<T> Function(Session session) action) async {
    _running++;
    try {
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
