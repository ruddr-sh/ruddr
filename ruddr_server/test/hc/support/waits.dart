import 'dart:async';

import 'package:command_server/src/hc/gateway.dart';
import 'package:command_server/src/hc/mirror.dart';

/// The gateway's next change of type [T] that passes [where]. Call it before
/// the action that causes the change: the changes are not replayed.
Future<T> next<T extends HcChange>(
  HcGateway gateway, [
  bool Function(T change)? where,
]) => gateway.changes
    .where((change) => change is T && (where?.call(change) ?? true))
    .cast<T>()
    .first
    .timeout(const Duration(seconds: 5));

/// Waits until [condition] holds, checking every 10 ms, for up to 5 s.
Future<void> until(bool Function() condition) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      throw TimeoutException('the condition never held');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}
