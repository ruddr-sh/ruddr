import 'dart:async';

import 'package:serverpod/serverpod.dart';

import '../../integration/test_tools/serverpod_test_tools.dart';

/// A service's database sessions from [builder], as `withSession` gives
/// them, held from [hold] on: each action waits until [release], and
/// [held] tells one waits. A test forces what comes while a write is under
/// way with it.
final class HeldSessions {
  HeldSessions(this.builder);

  final TestSessionBuilder builder;
  final _held = Completer<void>();
  final _released = Completer<void>();
  var _holding = false;

  /// Done once an action waits.
  Future<void> get held => _held.future;

  /// Holds the actions from now on.
  void hold() => _holding = true;

  /// Lets every action go, those waiting and those after.
  void release() {
    if (!_released.isCompleted) _released.complete();
  }

  /// Runs [action] with a session, once released when held.
  Future<T> call<T>(Future<T> Function(Session session) action) async {
    if (_holding && !_released.isCompleted) {
      if (!_held.isCompleted) _held.complete();
      await _released.future;
    }
    return action(builder.build());
  }
}
