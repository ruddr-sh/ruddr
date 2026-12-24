import 'package:ruddr_server/src/chats/chat_marks.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

/// The mark of a chat's map (S643): a map that only grew comes from the
/// newest stretch the app holds on, and one that changed before it comes
/// whole. A stretch's place is its cursor's number, and its messages are
/// made up.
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
          read.turn?.records,
          read.state,
          read.threads,
          read.map,
        ],
        [
          'a',
          mark.turn!.records,
          mark.state,
          mark.threads,
          mark.map,
        ],
      );
    },
  );
}
