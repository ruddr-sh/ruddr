import 'dart:async';

import 'package:ruddr_server/src/hc/gateway.dart';
import 'package:ruddr_server/src/hc/mirror.dart';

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

/// Waits until [condition] holds, checking every 10 ms, for up to
/// [within].
Future<void> until(
  bool Function() condition, {
  Duration within = const Duration(seconds: 5),
}) async {
  final deadline = DateTime.now().add(within);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      throw TimeoutException('the condition never held');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}
