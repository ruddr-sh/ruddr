import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/kept_look.dart';
import 'package:ruddr_server/src/transcripts/said_words.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;
import 'support/fixtures.dart' show scratchFolder;

// The look through every chat's kept words (S836): it tells what it found as
// it goes, but never a part of a chat, however long it takes one.

/// Writes to [path] what one chat's words are kept as: [line] said [times]
/// times (mechanics only).
Future<int> keepSaid(String path, String line, {required int times}) async {
  final kept = StringBuffer();
  for (var said = 0; said < times; said++) {
    KeptSaid(
      words: line,
      kind: ChatFoundKind.agent,
      itemId: 'r$said',
      at: DateTime.utc(2026, 12, 23, 15).add(Duration(seconds: said)),
      source: 0,
      offset: said,
    ).writeTo(kept);
  }
  await File(path).writeAsString('$kept');
  return File(path).length();
}

void main() {
  test(
    'Given a chat that said "The tide is in." 400,000 times, '
    'when "tide" is looked for, '
    'then the chat is told once, with all of them.',
    () async {
      final path = '${(await scratchFolder()).path}/1.words';
      final size = await keepSaid(path, 'The tide is in.', times: 400000);
      final told = <LookTold>[];
      final over = Completer<String?>();

      KeptLook.start(
        (
          words: 'tide',
          chats: [(chatId: 1, path: path, size: size)],
          most: 1,
        ),
        told: (found, _) => told.addAll(found),
        over: over.complete,
      );
      await untilDone(over.future, 'the look to end');

      expect(
        [
          for (final chat in told)
            (chat.chatId, chat.count, chat.newest.single.said.itemId),
        ],
        [(1, 400000, 'r399999')],
      );
    },
  );
}
