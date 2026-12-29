import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';

import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';

/// [chatId]'s messages waiting for its agent on disk, oldest first: their
/// text and where each is (SPEC §21).
Future<List<(String, HeldState)>> heldOnDisk(
  TestSessionBuilder sessionBuilder,
  int chatId,
) async => [
  for (final message in await HeldMessage.db.find(
    sessionBuilder.build(),
    where: (t) => t.chatId.equals(chatId),
    orderBy: (t) => t.id,
  ))
    (message.text, message.state),
];

/// Waits until [chatId]'s messages on disk are [held], checking every
/// 10 ms, for up to [hangAfter].
Future<void> untilHeld(
  TestSessionBuilder sessionBuilder,
  int chatId,
  List<(String, HeldState)> held,
) async {
  final deadline = DateTime.now().add(hangAfter);
  while (!_same(await heldOnDisk(sessionBuilder, chatId), held)) {
    if (DateTime.now().isAfter(deadline)) {
      throw TimeoutException('the held messages never were $held');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

bool _same(List<(String, HeldState)> a, List<(String, HeldState)> b) =>
    a.length == b.length &&
    [for (var i = 0; i < a.length; i++) a[i] == b[i]].every((same) => same);

/// Lets go of what the scenarios before hold, whose chats' looks for words
/// with no sure answer (S750) a scenario's own would else be one of. Call it
/// before the scenario's server starts (mechanics only).
Future<void> noEarlierHeld(TestSessionBuilder builder) async {
  await HeldMessage.db.deleteWhere(
    builder.build(),
    where: (t) => t.id.notEquals(null),
  );
}
