import 'dart:io';

import 'package:ruddr_server/src/chats/chat_marks.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../transcripts/support/fixtures.dart' show scratchFolder;

/// The mark of a chat's map (S643): a map that only grew comes from the
/// newest stretch the app holds on, and one that changed before it comes
/// whole; and the key a server keeps to make its marks with (S819). A
/// stretch's place is its cursor's number, and its messages are made up.
void main() {
  /// Three stretches of [first], 4 and [newest] messages, those of [then]
  /// after them, and a day that starts in each.
  ChatMap mapOf({int first = 4, int newest = 2, List<int> then = const []}) {
    final messages = [first, 4, newest, ...then];
    return ChatMap(
      first: 0,
      stretches: [
        for (final (index, count) in messages.indexed)
          MapStretch(
            cursor: index == messages.length - 1 ? null : 'cursor $index',
            from: DateTime.utc(2026, 12, 20 + index, 9),
            to: DateTime.utc(2026, 12, 20 + index, 10),
            messages: count,
            runs: 0,
            lines: 0,
          ),
      ],
      days: [
        for (var index = 0; index < messages.length; index++)
          MapDay(
            day: '2026-12-${20 + index}',
            stretch: index,
            itemId: 'p$index',
            at: DateTime.utc(2026, 12, 20 + index, 9),
          ),
      ],
    );
  }

  group('Given an app that holds a map of three stretches by its mark,', () {
    late MarkMaker maker;
    late MapMark held;

    setUp(() {
      maker = MarkMaker(key: MarkMaker.newKey(), cards: true);
      held = maker.map(7, mapOf()).map!;
    });

    test(
      'when its newest stretch grew and two more came, '
      'then what changed is told from its newest stretch on, with its days.',
      () {
        final now = mapOf(newest: 4, then: [4, 1]);

        final change = maker.grown(7, now, held);

        expect(
          [
            change?.first,
            change?.stretches.map((stretch) => stretch.messages),
            change?.days.map((day) => day.stretch),
          ],
          [
            2,
            [4, 4, 1],
            [2, 3, 4],
          ],
        );
      },
    );

    test(
      'when its first stretch counts one message more, '
      'then nothing says it only grew.',
      () {
        final now = mapOf(first: 5);

        expect(maker.grown(7, now, held), isNull);
      },
    );

    test(
      'when the map now is of one stretch, as of a chat whose record was cut, '
      'then nothing says it only grew.',
      () {
        final whole = mapOf();
        final now = whole.copyWith(
          stretches: [whole.stretches.first],
          days: [whole.days.first],
        );

        expect(maker.grown(7, now, held), isNull);
      },
    );
  });

  test(
    'Given a data folder whose marks\' key was left empty, as by a PC that went off as it was written, '
    'when the server takes its key there at two starts, '
    'then both take one key, made anew and kept (S819).',
    () async {
      final folder = await scratchFolder();
      await File('${folder.path}/${MarkMaker.keyFile}').writeAsString('');

      final first = await MarkMaker.keyAt(folder.path);
      final second = await MarkMaker.keyAt(folder.path);

      expect(
        [
          first.isEmpty,
          second,
          await File('${folder.path}/${MarkMaker.keyFile}').readAsString(),
        ],
        [false, first, first],
      );
    },
  );

  test(
    'Given a data folder that can\'t take the marks\' key, a folder of its name in its place, '
    'when the server takes its key there at two starts, '
    'then each start has a key of its own, and says why.',
    () async {
      final folder = await scratchFolder();
      final path = '${folder.path}/${MarkMaker.keyFile}';
      await Directory(path).create();
      final said = <String>[];

      final first = await MarkMaker.keyAt(folder.path, log: said.add);
      final second = await MarkMaker.keyAt(folder.path, log: said.add);

      expect(
        [first.isEmpty, second.isEmpty, first == second],
        [
          false,
          false,
          false,
        ],
      );
      expect(said, hasLength(2));
      expect(
        said,
        everyElement(startsWith('could not keep the marks\' key in $path: ')),
      );
    },
  );

  test(
    'Given the mark of a chat, its turn with two records, its state, its threads and its map in it, '
    'when the app gives it back as text, '
    'then it reads as it was made.',
    () {
      final maker = MarkMaker(key: MarkMaker.newKey(), cards: true);
      final empty = ChatState(blocks: [], units: []);
      final mark =
          ChatMark(
                turn: (
                  turn: 'a',
                  foot: 'b',
                  records: {maker.record(7, empty), maker.record(7, mapOf())},
                ),
              )
              .holding(maker.state(7, empty))
              .holding(maker.threads(7, []))
              .holding(maker.map(7, mapOf()));

      final read = ChatMark.read(mark.text);

      expect(
        [
          read.turn?.turn,
          read.turn?.foot,
          read.turn?.records,
          read.state,
          read.threads,
          read.map,
        ],
        [
          'a',
          'b',
          mark.turn!.records,
          mark.state,
          mark.threads,
          mark.map,
        ],
      );
    },
  );
}
