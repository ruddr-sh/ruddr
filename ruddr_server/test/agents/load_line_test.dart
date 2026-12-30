import 'package:ruddr_server/src/agents/load_line.dart';
import 'package:test/test.dart';

/// The sessions that come in with an agent load four at a time (S944;
/// agents.md, *Bring in*).
void main() {
  late LoadLine line;

  /// The chats a device shows, the one shown latest last.
  late List<int> shown;

  /// The chats that were given their turn after they waited for it, in order.
  late List<int> given;

  /// Chat [chatId] waits for its turn (mechanics only).
  void waits(int chatId) => line.turn(chatId).then((_) => given.add(chatId));

  setUp(() {
    shown = [];
    given = [];
    line = LoadLine(showsAt: (chatId) => shown.indexOf(chatId) + 1);
  });

  group('Given chats 1 to 4 loading,', () {
    setUp(() {
      for (final chatId in [1, 2, 3, 4]) {
        line.takes(chatId);
      }
    });

    test('when chat 5 asks for its turn, then it has none yet.', () {
      final takes = line.takes(5);

      expect((takes, line.loads(5)), (false, false));
    });

    test(
      'when chat 2 asks for its turn again, then it has the one it had.',
      () {
        final takes = line.takes(2);

        expect(takes, isTrue);
      },
    );

    test('when chat 2 leaves and chat 5 asks for its turn, '
        'then it has it at once.', () {
      line.leave(2);
      final takes = line.takes(5);

      expect(takes, isTrue);
    });
  });

  group(
    'Given chats 1 to 5 loading as the server started, and chats 7 and 6 waiting,',
    () {
      setUp(() {
        [1, 2, 3, 4, 5].forEach(line.counts);
        [7, 6].forEach(waits);
      });

      test('when chat 3 leaves, '
          'then none has its turn, four loading still.', () async {
        line.leave(3);
        await pumpEventQueue();

        expect(given, isEmpty);
      });

      test('when chats 3 and 1 leave, '
          'then the one brought in first has its turn, alone.', () async {
        line
          ..leave(3)
          ..leave(1);
        await pumpEventQueue();

        expect(given, [6]);
      });
    },
  );

  group(
    'Given chats 1 to 4 loading, and chats 7, 6 and 5 waiting, asked in that order,',
    () {
      setUp(() {
        for (final chatId in [1, 2, 3, 4]) {
          line.takes(chatId);
        }
        [7, 6, 5].forEach(waits);
      });

      test('when chat 3 leaves, '
          'then the one brought in first has its turn, alone.', () async {
        line.leave(3);
        await pumpEventQueue();

        expect(given, [5]);
      });

      test('when you open chat 6 and chat 3 leaves, '
          'then chat 6 has its turn, alone.', () async {
        shown = [6];
        line.leave(3);
        await pumpEventQueue();

        expect(given, [6]);
      });

      test('when you open chat 6, then chat 7, and chat 3 leaves, '
          'then chat 7, the last you opened, has its turn, alone.', () async {
        shown = [6, 7];
        line.leave(3);
        await pumpEventQueue();

        expect(given, [7]);
      });

      test('when chat 5 waits no more and chat 3 leaves, '
          'then chat 6 has its turn, alone.', () async {
        line
          ..leave(5)
          ..leave(3);
        await pumpEventQueue();

        expect(given, [6]);
      });

      test('when chat 3 leaves twice, then one alone has its turn.', () async {
        line
          ..leave(3)
          ..leave(3);
        await pumpEventQueue();

        expect(given, [5]);
      });
    },
  );
}
