import 'dart:async';

import 'package:ruddr_flutter/src/backend/reach.dart';
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show newSendId;
import 'package:ruddr_flutter/src/shell/sent_once.dart';

/// Gives [call] to the server as a send of yours goes ([sendInTurn]), with
/// none before it and never taken back, under one id of its own.
Future<T> sendUnderId<T>(
  Reach reach,
  Future<T> Function(String sendId) call, {
  required bool Function() again,
}) async {
  final id = newSendId();
  return (await sendInTurn(
    reach,
    () => call(id),
    turn: null,
    ended: Completer<void>().future,
    again: again,
    waits: () {},
  ))!.made;
}
